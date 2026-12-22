"""Generate soft, seamlessly loopable procedural WAV ambience & footsteps for style-lakeside.

Uses pure Python stdlib (wave, struct, math, random) - no external dependencies required.
Outputs 44.1 kHz, 16-bit mono WAV files into ../audio/.
"""

from __future__ import annotations

import math
import os
import random
import struct
import wave

SAMPLE_RATE = 44100


def _write_wav(path: str, samples: list[float]) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    peak = max((abs(s) for s in samples), default=1.0)
    if peak > 0.96:
        scale = 0.92 / peak
        samples = [s * scale for s in samples]
    data = bytearray()
    for s in samples:
        clamped = max(-1.0, min(1.0, s))
        data.extend(struct.pack("<h", int(clamped * 32767.0)))
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(bytes(data))


def _make_seamless_loop(samples: list[float], fade_samples: int) -> list[float]:
    n = len(samples)
    if fade_samples <= 0 or fade_samples * 2 >= n:
        return samples
    out = list(samples)
    for i in range(fade_samples):
        t = i / float(fade_samples)
        # Equal-power crossfade tail into head
        w_in = math.sin(t * math.pi * 0.5)
        w_out = math.cos(t * math.pi * 0.5)
        out[i] = samples[i] * w_in + samples[n - fade_samples + i] * w_out
    return out[: n - fade_samples]


def _pink_noise(rng: random.Random, count: int) -> list[float]:
    # Paul Kellet refined pink noise filter
    b0 = b1 = b2 = b3 = b4 = b5 = b6 = 0.0
    out: list[float] = []
    for _ in range(count):
        white = rng.uniform(-1.0, 1.0)
        b0 = 0.99886 * b0 + white * 0.0555179
        b1 = 0.99332 * b1 + white * 0.0750759
        b2 = 0.96900 * b2 + white * 0.1538520
        b3 = 0.86650 * b3 + white * 0.3104856
        b4 = 0.55000 * b4 + white * 0.5329522
        b5 = -0.7616 * b5 - white * 0.0168980
        val = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.08
        b6 = white * 0.115926
        out.append(val)
    return out


def _one_pole_lp(samples: list[float], cutoff_hz: float) -> list[float]:
    rc = 1.0 / (2.0 * math.pi * cutoff_hz)
    dt = 1.0 / SAMPLE_RATE
    alpha = dt / (rc + dt)
    y = 0.0
    out: list[float] = []
    for x in samples:
        y += alpha * (x - y)
        out.append(y)
    return out


def _one_pole_hp(samples: list[float], cutoff_hz: float) -> list[float]:
    lp = _one_pole_lp(samples, cutoff_hz)
    return [x - l for x, l in zip(samples, lp)]


def generate_wind(path: str) -> None:
    rng = random.Random(101)
    seconds = 10.0
    fade = int(SAMPLE_RATE * 1.2)
    n = int(SAMPLE_RATE * seconds) + fade
    pink = _pink_noise(rng, n)
    # Soft dual-band pine-needle wind (warm rumble + gentle airy sigh)
    low = _one_pole_lp(pink, 240.0)
    mid = _one_pole_lp(_one_pole_hp(pink, 140.0), 680.0)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        gust_a = 0.62 + 0.38 * math.sin(t * 2.0 * math.pi / 9.4 + 0.4)
        gust_b = 0.72 + 0.28 * math.sin(t * 2.0 * math.pi / 5.7 + 1.9)
        sigh = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * 2.0 * math.pi / 7.3)) ** 2
        val = low[i] * 1.15 * gust_a + mid[i] * 0.48 * gust_b * sigh
        out.append(val)
    loop = _make_seamless_loop(out, fade)
    # Gentle target amplitude
    peak = max(abs(x) for x in loop) or 1.0
    loop = [x / peak * 0.42 for x in loop]
    _write_wav(path, loop)


def generate_lake_shore(path: str) -> None:
    rng = random.Random(202)
    seconds = 12.0
    fade = int(SAMPLE_RATE * 1.5)
    n = int(SAMPLE_RATE * seconds) + fade
    pink = _pink_noise(rng, n)
    low_body = _one_pole_lp(pink, 320.0)
    foam = _one_pole_lp(_one_pole_hp(pink, 380.0), 1900.0)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        # Slow organic lapping waves (~4.2s and ~6.5s cycles)
        w1 = (0.5 + 0.5 * math.sin(t * 2.0 * math.pi / 4.2)) ** 2.2
        w2 = (0.5 + 0.5 * math.sin(t * 2.0 * math.pi / 6.7 + 2.1)) ** 2.6
        wave_env = 0.16 + 0.62 * w1 + 0.36 * w2
        foam_env = 0.08 + 0.85 * (w1 ** 1.6) + 0.42 * (w2 ** 1.8)
        out.append(low_body[i] * 0.95 * wave_env + foam[i] * 0.28 * foam_env)
    loop = _make_seamless_loop(out, fade)
    peak = max(abs(x) for x in loop) or 1.0
    loop = [x / peak * 0.36 for x in loop]
    _write_wav(path, loop)


def generate_hearth_warm(path: str) -> None:
    rng = random.Random(303)
    seconds = 10.0
    fade = int(SAMPLE_RATE * 1.0)
    n = int(SAMPLE_RATE * seconds) + fade
    pink = _pink_noise(rng, n)
    # Very warm low chimney draft rumble
    rumble = _one_pole_lp(pink, 175.0)
    # Soft crackles & pops (never sharp or piercing)
    pops = [0.0] * n
    pos = int(SAMPLE_RATE * 0.15)
    while pos < n - int(SAMPLE_RATE * 0.12):
        burst_len = rng.randint(18, 95)
        amp = rng.uniform(0.10, 0.42)
        if rng.random() < 0.28:
            amp *= 1.65
        for j in range(burst_len):
            if pos + j >= n:
                break
            env = math.exp(-j / (burst_len * 0.26))
            pops[pos + j] += rng.uniform(-1.0, 1.0) * env * amp
        pos += rng.randint(int(SAMPLE_RATE * 0.09), int(SAMPLE_RATE * 0.85))
    soft_pops = _one_pole_lp(_one_pole_hp(pops, 550.0), 3400.0)
    # Gentle secondary ember hiss
    hiss = _one_pole_lp(_one_pole_hp(pink, 1100.0), 2800.0)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        breath = 0.78 + 0.22 * math.sin(t * 2.0 * math.pi / 4.8 + 0.6)
        out.append(rumble[i] * 0.58 * breath + hiss[i] * 0.10 * breath + soft_pops[i] * 0.72)
    loop = _make_seamless_loop(out, fade)
    peak = max(abs(x) for x in loop) or 1.0
    loop = [x / peak * 0.40 for x in loop]
    _write_wav(path, loop)


def generate_step_wood(path: str) -> None:
    rng = random.Random(404)
    dur = 0.22
    n = int(SAMPLE_RATE * dur)
    noise = _pink_noise(rng, n)
    thud = _one_pole_lp(noise, 420.0)
    tap = _one_pole_lp(_one_pole_hp(noise, 320.0), 1500.0)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        # Hollow wood board resonance (~115 Hz + ~210 Hz, fast decay)
        body = (
            math.sin(2.0 * math.pi * 112.0 * t) * 0.52
            + math.sin(2.0 * math.pi * 204.0 * t) * 0.24
        ) * math.exp(-t * 28.0)
        heel_env = math.exp(-t * 36.0)
        scuff_env = math.exp(-max(0.0, t - 0.015) * 42.0) * min(1.0, t / 0.012)
        val = body * 0.48 + thud[i] * 1.1 * heel_env + tap[i] * 0.35 * scuff_env
        out.append(val)
    peak = max(abs(x) for x in out) or 1.0
    out = [x / peak * 0.46 for x in out]
    _write_wav(path, out)


def generate_step_ground(path: str) -> None:
    rng = random.Random(505)
    dur = 0.24
    n = int(SAMPLE_RATE * dur)
    noise = _pink_noise(rng, n)
    crunch = _one_pole_lp(_one_pole_hp(noise, 240.0), 1800.0)
    soil = _one_pole_lp(noise, 260.0)
    out: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        attack = min(1.0, t / 0.022)
        env = attack * math.exp(-max(0.0, t - 0.022) * 18.0)
        grain = 0.68 + 0.32 * math.sin(t * 2.0 * math.pi * 34.0)
        out.append(soil[i] * 0.92 * env + crunch[i] * 0.52 * env * grain)
    peak = max(abs(x) for x in out) or 1.0
    out = [x / peak * 0.38 for x in out]
    _write_wav(path, out)


def main() -> None:
    audio_dir = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", "audio"))
    generate_wind(os.path.join(audio_dir, "wind_loop.wav"))
    generate_lake_shore(os.path.join(audio_dir, "lake_shore_loop.wav"))
    generate_hearth_warm(os.path.join(audio_dir, "hearth_warm_loop.wav"))
    generate_step_wood(os.path.join(audio_dir, "step_wood.wav"))
    generate_step_ground(os.path.join(audio_dir, "step_ground.wav"))
    for name in ("wind_loop.wav", "lake_shore_loop.wav", "hearth_warm_loop.wav", "step_wood.wav", "step_ground.wav"):
        full = os.path.join(audio_dir, name)
        print(f"Generated {name}: {os.path.getsize(full):,} bytes")


if __name__ == "__main__":
    main()
