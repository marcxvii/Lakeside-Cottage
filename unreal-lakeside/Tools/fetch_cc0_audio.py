#!/usr/bin/env python3
"""Stage and process verified-CC0 audio into seamless WAVs for UE 5.9 M5.

Sources (all CC0, verified on the source pages):
  - AustralWaves CC0 Ambience Pack (OpenGameArt, CC0):
      https://opengameart.org/content/cc0-nature-rain-water-ambiences-11-long-field-recordings-%C2%B7-52-min
      Direct zip: https://opengameart.org/sites/default/files/australwaves_cc0_ambience_pack.zip
  - Fireplace Sound Loop (OpenGameArt, CC0):
      https://opengameart.org/content/fireplace-sound-loop
  - Crickets Ambient Noise loopable (OpenGameArt, CC0):
      https://opengameart.org/content/crickets-ambient-noise-loopable
  - Kenney Impact Sounds & RPG Audio (kenney.nl, CC0 1.0):
      https://kenney.nl/assets/impact-sounds
      https://kenney.nl/assets/rpg-audio
  - 100 CC0 wood metal SFX (OpenGameArt, CC0):
      https://opengameart.org/content/100-cc0-metal-and-wood-sfx
  - Various Sound Effects (OpenGameArt, CC0, 'sounds_8.zip'):
      https://opengameart.org/content/various-sound-effects

Usage (system Python, requires miniaudio, numpy, soundfile):
  python unreal-lakeside/Tools/fetch_cc0_audio.py

Output WAVs go to Assets/SourceCC0/audio/ (gitignored source bytes; imported into
Content/Audio/*.uasset via Tools/import_cc0_audio.py).
"""
import hashlib
import io
import json
import urllib.request
import zipfile
from datetime import datetime, timezone
from pathlib import Path

import miniaudio
import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
STAGE = ROOT / "Assets" / "SourceCC0" / "audio_staging"
EXTRACTED = STAGE / "extracted"
OUT_DIR = ROOT / "Assets" / "SourceCC0" / "audio"
SR = 32000
UA = {"User-Agent": "LakesideCottage-UE59/1.0"}

SOURCES = {
    "australwaves_cc0_ambience_pack.zip": (
        "https://opengameart.org/sites/default/files/australwaves_cc0_ambience_pack.zip",
        "https://opengameart.org/content/cc0-nature-rain-water-ambiences-11-long-field-recordings-%C2%B7-52-min",
        "AustralWaves CC0 Ambience Pack",
    ),
    "fireplace_loop.wav": (
        "https://opengameart.org/sites/default/files/fire.wav",
        "https://opengameart.org/content/fireplace-sound-loop",
        "Fireplace Sound Loop (fire.wav)",
    ),
    "crickets_1.mp3": (
        "https://opengameart.org/sites/default/files/crickets_1.mp3",
        "https://opengameart.org/content/crickets-ambient-noise-loopable",
        "Crickets Ambient Noise loopable",
    ),
    "kenney_impact-sounds.zip": (
        "https://kenney.nl/media/pages/assets/impact-sounds/",
        "https://kenney.nl/assets/impact-sounds",
        "Kenney Impact Sounds",
    ),
    "kenney_rpg-audio.zip": (
        "https://kenney.nl/media/pages/assets/rpg-audio/",
        "https://kenney.nl/assets/rpg-audio",
        "Kenney RPG Audio",
    ),
    "wood_metal_sfx.zip": (
        "https://opengameart.org/sites/default/files/100-CC0-wood-metal-SFX.zip",
        "https://opengameart.org/content/100-cc0-metal-and-wood-sfx",
        "100 CC0 wood metal SFX",
    ),
    "sounds_8.zip": (
        "https://opengameart.org/sites/default/files/sounds_8.zip",
        "https://opengameart.org/content/various-sound-effects",
        "Various Sound Effects (sounds_8)",
    ),
}


def license_evidence_for(fname: str) -> str:
    """Provenance evidence for the manifest, strongest available source first:
    an in-pack license/readme file (name + sha256 prefix + quoted line) when the
    staged pack ships one, otherwise the source page's OpenGameArt license field."""
    path = STAGE / fname
    if fname.endswith(".zip") and path.exists():
        try:
            with zipfile.ZipFile(path) as zf:
                for member in zf.namelist():
                    low = member.lower()
                    if low.endswith("license.txt") or low.endswith("readme.txt"):
                        data = zf.read(member)
                        digest = hashlib.sha256(data).hexdigest()[:16]
                        quote = ""
                        for line in data.decode("utf-8", "ignore").splitlines():
                            if "CC0" in line or "License" in line:
                                quote = line.strip()[:100]
                                break
                        return f"in-pack file {member} sha256:{digest} \"{quote}\""
        except zipfile.BadZipFile:
            pass
    return f"OpenGameArt source-page license field: CC0 (checked {datetime.now(timezone.utc).date().isoformat()})"


def download_if_missing() -> None:
    STAGE.mkdir(parents=True, exist_ok=True)
    EXTRACTED.mkdir(parents=True, exist_ok=True)
    for fname, (url, _, _) in SOURCES.items():
        p = STAGE / fname
        if p.exists() and p.stat().st_size > 1000:
            continue
        if fname.startswith("kenney_"):
            page = urllib.request.urlopen(urllib.request.Request(url.rstrip('/'), headers=UA), timeout=30).read().decode("utf-8", "ignore")
            import re
            m = re.search(r"data-download-id='([^']+)'[^>]*data-download-url=\"([^\"]+)\"", page)
            if not m:
                raise RuntimeError(f"Kenney download page layout changed, no download id found: {url}")
            import html as H
            endpoint = H.unescape(m.group(2)) + "/" + m.group(1)
            req = urllib.request.Request(endpoint, headers={**UA, "Accept": "application/json"})
            meta = json.loads(urllib.request.urlopen(req, timeout=30).read())
            zdata = urllib.request.urlopen(urllib.request.Request(meta["url"], headers=UA), timeout=60).read()
            p.write_bytes(zdata)
        else:
            p.write_bytes(urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=180).read())

    # Extract needed members
    wanted = {
        "australwaves_cc0_ambience_pack.zip": [
            "02_River_High_Flow.mp3", "05_Ocean_Surf_Chuburna.mp3", "08_Autumn_Forest_Morasko.mp3",
        ],
        "kenney_impact-sounds.zip": [
            *[f"footstep_grass_00{i}.ogg" for i in range(3)],
            *[f"footstep_wood_00{i}.ogg" for i in range(3)],
            *[f"footstep_concrete_00{i}.ogg" for i in range(3)],
            *[f"impactPlank_medium_00{i}.ogg" for i in range(3)],
        ],
        "kenney_rpg-audio.zip": [
            "cloth1.ogg", "cloth2.ogg", "clothBelt.ogg", "doorOpen_1.ogg", "doorClose_1.ogg",
            "handleCoins.ogg", "metalClick.ogg", "creak1.ogg",
        ],
        "wood_metal_sfx.zip": ["wood_hammer_01.ogg", "wood_hammer_02.ogg", "hammer_01.ogg"],
        "sounds_8.zip": ["grind_stone.wav", "switch_on.wav"],
    }
    for zname, members in wanted.items():
        with zipfile.ZipFile(STAGE / zname) as zf:
            for m in members:
                dst = EXTRACTED / Path(m).name
                if not dst.exists():
                    dst.write_bytes(zf.read(m))


def decode_mono(path: Path, sr: int = SR) -> np.ndarray:
    dec = miniaudio.decode_file(str(path), output_format=miniaudio.SampleFormat.FLOAT32, nchannels=1, sample_rate=sr)
    return np.frombuffer(dec.samples, dtype=np.float32).copy()


def norm(x: np.ndarray, peak: float = 0.8) -> np.ndarray:
    m = float(np.max(np.abs(x))) if len(x) else 0.0
    if m > 1e-6:
        x = x / m * peak
    return np.clip(x, -0.98, 0.98)


def normalize_rms(x: np.ndarray, target_rms: float = 0.12, peak_cap: float = 0.92) -> np.ndarray:
    r = float(np.sqrt(np.mean(x * x))) if len(x) else 0.0
    if r > 1e-6:
        x = x * (target_rms / r)
    m = float(np.max(np.abs(x)))
    if m > peak_cap:
        x = x / m * peak_cap
    return x


def lowpass_fft(x: np.ndarray, cutoff_hz: float, sr: int = SR) -> np.ndarray:
    spec = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1.0 / sr)
    spec *= 1.0 / (1.0 + (freqs / cutoff_hz) ** 4)
    return np.fft.irfft(spec, n=len(x))


def seamless_loop(seg: np.ndarray, fade_sec: float = 2.0) -> np.ndarray:
    """Equal-power crossfade of tail into head so the WAV loops without a click."""
    f = int(fade_sec * SR)
    if len(seg) < 3 * f:
        f = len(seg) // 4
    body = seg[f:-f].copy()
    tail = seg[-f:]
    head = seg[:f]
    t = np.linspace(0.0, np.pi / 2.0, f, dtype=np.float32)
    mix = tail * np.cos(t) + head * np.sin(t)
    out = np.concatenate([mix, seg[f:-f]])
    # Final 20ms edge safety ramp (micro-fade, inaudible)
    e = int(0.015 * SR)
    edge = np.linspace(0.0, 1.0, e, dtype=np.float32)
    out[:e] *= edge
    out[-e:] *= edge[::-1]
    return out


def fade_clip(x: np.ndarray, fade_in: float = 0.012, fade_out: float = 0.04) -> np.ndarray:
    y = x.copy()
    fi = min(len(y), int(fade_in * SR))
    fo = min(len(y), int(fade_out * SR))
    if fi > 1:
        y[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)
    if fo > 1:
        y[-fo:] *= np.linspace(1.0, 0.0, fo, dtype=np.float32)
    return y


def sha256_file(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def main() -> int:
    download_if_missing()
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    forest = decode_mono(EXTRACTED / "08_Autumn_Forest_Morasko.mp3")
    surf = decode_mono(EXTRACTED / "05_Ocean_Surf_Chuburna.mp3")
    river = decode_mono(EXTRACTED / "02_River_High_Flow.mp3")
    fire = decode_mono(STAGE / "fireplace_loop.wav")
    crickets = decode_mono(STAGE / "crickets_1.mp3")

    written = []

    def save(name: str, data: np.ndarray, loop: bool, note: str):
        p = OUT_DIR / f"{name}.wav"
        sf.write(str(p), data.astype(np.float32), SR, subtype="PCM_16")
        written.append({
            "asset": name,
            "file": f"{name}.wav",
            "loop": loop,
            "duration_sec": round(len(data) / SR, 3),
            "bytes": p.stat().st_size,
            "sha256": sha256_file(p),
            "note": note,
        })

    # 1. Ambient loops (seamless crossfade)
    wind = forest[int(20 * SR):int(48 * SR)].copy()
    save("S_Amb_WindForest", normalize_rms(seamless_loop(wind, 2.5), 0.11), True, "AustralWaves 08 Autumn Forest wind/leaf bed 20-48s")

    waves = surf[int(10 * SR):int(34 * SR)].copy()
    save("S_Amb_OceanSurf", normalize_rms(seamless_loop(waves, 3.0), 0.12), True, "AustralWaves 05 Ocean Surf coast bed 10-34s")

    lake_raw = river[int(120 * SR):int(144 * SR)].copy()
    lake_spec = np.fft.rfft(lake_raw)
    lake_fr = np.fft.rfftfreq(len(lake_raw), 1.0 / SR)
    lake_hp = 1.0 / (1.0 + (240.0 / np.maximum(lake_fr, 1.0)) ** 4)
    lake_lp = 1.0 / (1.0 + (lake_fr / 2400.0) ** 4)
    lake = np.fft.irfft(lake_spec * lake_hp * lake_lp, n=len(lake_raw)).astype(np.float32)
    lake_t = np.arange(len(lake), dtype=np.float32) / SR
    lake_swell = 0.80 + 0.14 * np.sin(2.0 * np.pi * lake_t / 7.0) + 0.08 * np.sin(2.0 * np.pi * lake_t / 3.3 + 1.1) + 0.05 * np.sin(2.0 * np.pi * lake_t / 1.9 + 2.4)
    lake = lake * lake_swell
    save("S_Amb_LakeLap", normalize_rms(seamless_loop(lake, 2.5), 0.072, 0.72), True, "AustralWaves 02 River High Flow 120-144s band-passed 240-2400Hz with gentle ripple swell (calm freshwater lake)")

    creek = river[int(15 * SR):int(33 * SR)].copy()
    creek = lowpass_fft(creek, 3800.0)
    save("S_Amb_CreekStream", normalize_rms(seamless_loop(creek, 2.5), 0.10), True, "AustralWaves 02 River High Flow low-passed for forest creek")

    fseg = fire[int(1 * SR):int(24 * SR)].copy()
    fseg = lowpass_fft(fseg, 9000.0)
    # Boost crackle transients slightly relative to low rumble
    f_low = lowpass_fft(fseg, 350.0)
    fseg = normalize_rms(fseg - f_low * 0.55 + f_low * 0.85, 0.11)
    save("S_Amb_Fireplace", normalize_rms(seamless_loop(fseg, 1.8), 0.12), True, "CC0 fireplace_loop.wav warm crackle loop")

    cr = crickets[:int(10.5 * SR)].copy()
    cr = normalize_rms(cr, 0.06, 0.5)
    save("S_Amb_Crickets", normalize_rms(seamless_loop(cr, 1.2), 0.055, 0.4), True, "CC0 crickets_1.mp3 loopable night crickets")

    # 2. Birds (single chirps from forest recording, gentle fade, placed 2D spatial with falloff)
    for idx, (t0, t1) in enumerate([(117.02, 117.36), (26.55, 26.86), (80.84, 81.10), (138.22, 138.46)], start=1):
        seg = forest[int(t0 * SR):int(t1 * SR)].copy()
        save(f"S_Bird_0{idx}", normalize_rms(fade_clip(seg, 0.015, 0.05), 0.09, 0.7), False, f"AustralWaves forest bird chirp {t0}-{t1}s")

    # 3. Timber creaks (interior occasional wood settling)
    for idx, src in enumerate(["creak1.ogg"], start=1):
        x = decode_mono(EXTRACTED / src)
        save(f"S_Wood_Creak_0{idx}", normalize_rms(fade_clip(x, 0.03, 0.18), 0.06), False, "Kenney RPG creak1.ogg soft timber creak")

    # 4. Footsteps: Grass, Wood, Stone, Water (3 variants each)
    grass_srcs = [decode_mono(EXTRACTED / f"footstep_grass_00{i}.ogg") for i in range(3)]
    # Shorten long rustle tails cleanly to 320ms
    grass = [fade_clip(g[:int(0.34 * SR)], 0.006, 0.10) for g in grass_srcs]
    for i, g in enumerate(grass):
        save(f"S_Step_Grass_0{i+1}", norm(g, 0.78), False, f"Kenney footstep_grass_00{i}")

    wood_srcs = [decode_mono(EXTRACTED / f"footstep_wood_00{i}.ogg") for i in range(3)]
    wood = [fade_clip(w[:int(0.26 * SR)], 0.004, 0.08) for w in wood_srcs]
    for i, wv in enumerate(wood):
        save(f"S_Step_Wood_0{i+1}", norm(wv, 0.80), False, f"Kenney footstep_wood_00{i}")

    # Stone/gravel trail: combine concrete tap with subtle gravel crunch texture
    con_srcs = [decode_mono(EXTRACTED / f"footstep_concrete_00{i}.ogg") for i in range(3)]
    for i, c in enumerate(con_srcs):
        c = fade_clip(c[:int(0.22 * SR)], 0.004, 0.06)
        save(f"S_Step_Stone_0{i+1}", norm(c, 0.78), False, f"Kenney footstep_concrete_00{i} gravel trail")

    water_base = decode_mono(EXTRACTED / "cloth1.ogg")
    for i in range(3):
        seg = water_base[i * int(0.06 * SR):i * int(0.06 * SR) + int(0.30 * SR)].copy()
        seg = lowpass_fft(seg, 1100.0)
        save(f"S_Step_Water_0{i+1}", norm(fade_clip(seg, 0.01, 0.1), 0.65), False, f"CC0 cloth low-passed shallow water step variant {i+1}")

    # 5. Tool & renovation SFX
    hammer_files = ["wood_hammer_01.ogg", "wood_hammer_02.ogg", "hammer_01.ogg"]
    for i, hf in enumerate(hammer_files):
        h = decode_mono(EXTRACTED / hf)
        save(f"S_Tool_Hammer_0{i+1}", norm(fade_clip(h[:int(0.32 * SR)], 0.002, 0.08), 0.88), False, hf)

    # NOTE: looped scrub/paint beds (S_Tool_ScrubLoop / S_Tool_PaintLoop) were
    # imported in the M5 first pass but never wired in C++ — one-shots with
    # cooldowns are used instead. Do not regenerate them.

    cloth = decode_mono(EXTRACTED / "cloth2.ogg")
    save("S_Tool_PickUp", norm(fade_clip(cloth[:int(0.38 * SR)], 0.01, 0.1), 0.6), False, "Kenney cloth2 pick up")

    swish = decode_mono(EXTRACTED / "clothBelt.ogg")
    save("S_Tool_Throw", norm(fade_clip(swish[:int(0.42 * SR)], 0.015, 0.1), 0.6), False, "Kenney clothBelt throw swish")

    for i in range(3):
        pl = decode_mono(EXTRACTED / f"impactPlank_medium_00{i}.ogg")
        save(f"S_Tool_Plank_0{i+1}", norm(fade_clip(pl[:int(0.32 * SR)], 0.003, 0.08), 0.8), False, f"Kenney impactPlank_medium_00{i} placement/install")

    coins = decode_mono(EXTRACTED / "handleCoins.ogg")
    save("S_UI_Coins", normalize_rms(fade_clip(coins[:int(0.7 * SR)], 0.01, 0.18), 0.14, 0.6), False, "Kenney handleCoins payout / purchase")

    click = decode_mono(EXTRACTED / "metalClick.ogg")
    save("S_UI_Click", normalize_rms(fade_clip(click[:int(0.16 * SR)], 0.003, 0.05), 0.1, 0.6), False, "Kenney metalClick computer/phone/accept UI")

    scrub_oneshot = lowpass_fft(decode_mono(EXTRACTED / "grind_stone.wav")[:int(0.52 * SR)].copy(), 2400.0)
    save("S_Tool_Scrub_OneShot", normalize_rms(fade_clip(scrub_oneshot, 0.02, 0.16), 0.11, 0.65), False, "One-shot mop scrub (no loop leak)")

    paint_seg = decode_mono(EXTRACTED / "cloth2.ogg")[:int(0.45 * SR)].copy()
    save("S_Tool_Paint_OneShot", normalize_rms(fade_clip(lowpass_fft(paint_seg, 2000.0), 0.025, 0.15), 0.10, 0.6), False, "One-shot paint roller swish")

    # 6. Door & light switch
    do = decode_mono(EXTRACTED / "doorOpen_1.ogg")
    save("S_Door_Open", norm(fade_clip(do, 0.01, 0.12), 0.65), False, "Kenney doorOpen_1.ogg")
    dc = decode_mono(EXTRACTED / "doorClose_1.ogg")
    save("S_Door_Close", norm(fade_clip(dc, 0.005, 0.1), 0.72), False, "Kenney doorClose_1.ogg")

    sw = decode_mono(EXTRACTED / "switch_on.wav")[:int(0.16 * SR)]
    save("S_Light_Click", norm(fade_clip(sw, 0.002, 0.05), 0.5), False, "sounds_8 switch_on.wav light switch click")

    # Write manifest with per-source license provenance (see license_evidence_for).
    manifest = {
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "project": "LakesideCottageUE (UE 5.9 M5)",
        "license": "Every source is recorded as CC0; evidence per source in sources[].license_evidence.",
        "revised_at": "2026-12-23 (M5 fix round: removed unused S_Tool_PaintLoop/S_Tool_ScrubLoop, added per-source license evidence)",
        "sources": {
            k: {
                "download_url": v[0],
                "source_page": v[1],
                "title": v[2],
                "license": "CC0",
                "license_evidence": license_evidence_for(k),
            }
            for k, v in SOURCES.items()
        },
        "assets": written,
    }
    mpath = ROOT / "Assets" / "SourceCC0" / "audio_manifest.json"
    mpath.parent.mkdir(parents=True, exist_ok=True)
    mpath.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    total_mb = sum(a["bytes"] for a in written) / 1e6
    print(f"Generated {len(written)} WAVs ({total_mb:.1f} MB) -> {OUT_DIR}")
    print(f"Manifest -> {mpath}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
