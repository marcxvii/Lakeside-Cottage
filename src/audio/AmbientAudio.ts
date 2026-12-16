import type { WeatherType } from '../world/BiomeConfig';

export class AmbientAudio {
  private ctx: AudioContext | null = null;
  private masterGain: GainNode | null = null;
  private exteriorFilter: BiquadFilterNode | null = null;
  private windGain: GainNode | null = null;
  private rainGain: GainNode | null = null;
  private streamGain: GainNode | null = null;
  private windModOsc: OscillatorNode | null = null;
  private streamModOsc: OscillatorNode | null = null;
  private started = false;

  public start(): void {
    if (this.started) {
      if (this.ctx && this.ctx.state === 'suspended') {
        void this.ctx.resume();
      }
      return;
    }

    const AudioCtx =
      window.AudioContext ||
      (window as unknown as { webkitAudioContext: typeof AudioContext })
        .webkitAudioContext;
    if (!AudioCtx) return;

    this.ctx = new AudioCtx();
    this.started = true;

    this.masterGain = this.ctx.createGain();
    this.masterGain.gain.value = 0.72;
    this.masterGain.connect(this.ctx.destination);

    // Main low-pass filter that muffles exterior wind, rain & creek when sheltered indoors
    this.exteriorFilter = this.ctx.createBiquadFilter();
    this.exteriorFilter.type = 'lowpass';
    this.exteriorFilter.frequency.value = 12000;
    this.exteriorFilter.Q.value = 0.85;
    this.exteriorFilter.connect(this.masterGain);

    this.setupWindLayer();
    this.setupRainLayer();
    this.setupStreamLayer();
  }

  private createNoiseBuffer(seconds: number, pink: boolean): AudioBuffer {
    const ctx = this.ctx!;
    const length = ctx.sampleRate * seconds;
    const buffer = ctx.createBuffer(1, length, ctx.sampleRate);
    const data = buffer.getChannelData(0);

    if (!pink) {
      for (let i = 0; i < length; i++) {
        data[i] = Math.random() * 2 - 1;
      }
      return buffer;
    }

    let b0 = 0;
    let b1 = 0;
    let b2 = 0;
    let b3 = 0;
    let b4 = 0;
    let b5 = 0;
    let b6 = 0;
    for (let i = 0; i < length; i++) {
      const white = Math.random() * 2 - 1;
      b0 = 0.99886 * b0 + white * 0.0555179;
      b1 = 0.99332 * b1 + white * 0.0750759;
      b2 = 0.969 * b2 + white * 0.153852;
      b3 = 0.8665 * b3 + white * 0.3104856;
      b4 = 0.55 * b4 + white * 0.5329522;
      b5 = -0.7616 * b5 - white * 0.016898;
      data[i] = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.05;
      b6 = white * 0.115926;
    }
    return buffer;
  }

  private setupWindLayer(): void {
    const ctx = this.ctx!;
    const source = ctx.createBufferSource();
    source.buffer = this.createNoiseBuffer(4, true);
    source.loop = true;

    const band = ctx.createBiquadFilter();
    band.type = 'bandpass';
    band.frequency.value = 320;
    band.Q.value = 1.5;

    const lfo = ctx.createOscillator();
    lfo.frequency.value = 0.12;
    const lfoGain = ctx.createGain();
    lfoGain.gain.value = 115;
    lfo.connect(lfoGain);
    lfoGain.connect(band.frequency);
    lfo.start();
    this.windModOsc = lfo;

    this.windGain = ctx.createGain();
    this.windGain.gain.value = 0.22;

    source.connect(band);
    band.connect(this.windGain);
    this.windGain.connect(this.exteriorFilter!);
    source.start();
  }

  private setupRainLayer(): void {
    const ctx = this.ctx!;
    const source = ctx.createBufferSource();
    source.buffer = this.createNoiseBuffer(3, false);
    source.loop = true;

    const highpass = ctx.createBiquadFilter();
    highpass.type = 'highpass';
    highpass.frequency.value = 780;

    const shelf = ctx.createBiquadFilter();
    shelf.type = 'lowpass';
    shelf.frequency.value = 6200;

    this.rainGain = ctx.createGain();
    this.rainGain.gain.value = 0.0001;

    source.connect(highpass);
    highpass.connect(shelf);
    shelf.connect(this.rainGain);
    this.rainGain.connect(this.exteriorFilter!);
    source.start();
  }

  private setupStreamLayer(): void {
    const ctx = this.ctx!;
    const source = ctx.createBufferSource();
    source.buffer = this.createNoiseBuffer(4, true);
    source.loop = true;

    const band = ctx.createBiquadFilter();
    band.type = 'bandpass';
    band.frequency.value = 920;
    band.Q.value = 1.1;

    // Gentle babbling brook modulation
    const lfo = ctx.createOscillator();
    lfo.frequency.value = 0.42;
    const lfoGain = ctx.createGain();
    lfoGain.gain.value = 260;
    lfo.connect(lfoGain);
    lfoGain.connect(band.frequency);
    lfo.start();
    this.streamModOsc = lfo;

    this.streamGain = ctx.createGain();
    this.streamGain.gain.value = 0.0001;

    source.connect(band);
    band.connect(this.streamGain);
    this.streamGain.connect(this.exteriorFilter!);
    source.start();
  }

  public updateAcoustics(
    isSheltered: boolean,
    isPartiallySheltered: boolean,
    weather: WeatherType,
    hasStream: boolean
  ): void {
    if (
      !this.ctx ||
      !this.exteriorFilter ||
      !this.windGain ||
      !this.rainGain ||
      !this.streamGain
    ) {
      return;
    }

    const now = this.ctx.currentTime;
    const targetCutoff = isSheltered
      ? 350
      : isPartiallySheltered
        ? 1800
        : 12000;

    // Snowfall & clear days have a softer, more serene breeze
    const weatherWindBase =
      weather === 'rain' ? 0.32 : weather === 'snow' ? 0.17 : 0.2;
    const targetWind = isSheltered
      ? weatherWindBase * 0.55
      : isPartiallySheltered
        ? weatherWindBase * 0.8
        : weatherWindBase;

    const targetRain =
      weather !== 'rain'
        ? 0.0001
        : isSheltered
          ? 0.13
          : isPartiallySheltered
            ? 0.17
            : 0.21;

    const targetStream = !hasStream
      ? 0.0001
      : isSheltered
        ? 0.09
        : isPartiallySheltered
          ? 0.14
          : 0.18;

    this.exteriorFilter.frequency.setTargetAtTime(targetCutoff, now, 0.22);
    this.windGain.gain.setTargetAtTime(targetWind, now, 0.25);
    this.rainGain.gain.setTargetAtTime(targetRain, now, 0.25);
    this.streamGain.gain.setTargetAtTime(targetStream, now, 0.25);
  }

  public playDoorCreak(opening: boolean): void {
    if (!this.ctx || !this.masterGain) return;
    const ctx = this.ctx;
    const now = ctx.currentTime;

    const osc = ctx.createOscillator();
    osc.type = 'sawtooth';
    osc.frequency.setValueAtTime(opening ? 135 : 195, now);
    osc.frequency.exponentialRampToValueAtTime(opening ? 215 : 118, now + 0.34);

    const filter = ctx.createBiquadFilter();
    filter.type = 'bandpass';
    filter.frequency.setValueAtTime(420, now);
    filter.Q.value = 5.5;

    const gain = ctx.createGain();
    gain.gain.setValueAtTime(0.001, now);
    gain.gain.linearRampToValueAtTime(0.085, now + 0.07);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.38);

    osc.connect(filter);
    filter.connect(gain);
    gain.connect(this.masterGain);
    osc.start(now);
    osc.stop(now + 0.4);

    if (!opening) {
      const click = ctx.createOscillator();
      click.type = 'triangle';
      click.frequency.setValueAtTime(110, now + 0.32);
      click.frequency.exponentialRampToValueAtTime(42, now + 0.41);

      const clickGain = ctx.createGain();
      clickGain.gain.setValueAtTime(0.001, now + 0.32);
      clickGain.gain.linearRampToValueAtTime(0.16, now + 0.33);
      clickGain.gain.exponentialRampToValueAtTime(0.001, now + 0.43);

      click.connect(clickGain);
      clickGain.connect(this.masterGain);
      click.start(now + 0.32);
      click.stop(now + 0.45);
    }
  }

  public playPickup(): void {
    if (!this.ctx || !this.masterGain) return;
    const ctx = this.ctx;
    const now = ctx.currentTime;

    const notes = [440, 587.33];
    notes.forEach((freq, idx) => {
      const osc = ctx.createOscillator();
      osc.type = 'triangle';
      osc.frequency.setValueAtTime(freq, now + idx * 0.065);

      const gain = ctx.createGain();
      gain.gain.setValueAtTime(0.001, now + idx * 0.065);
      gain.gain.linearRampToValueAtTime(0.11, now + idx * 0.065 + 0.015);
      gain.gain.exponentialRampToValueAtTime(0.001, now + idx * 0.065 + 0.22);

      osc.connect(gain);
      gain.connect(this.masterGain!);
      osc.start(now + idx * 0.065);
      osc.stop(now + idx * 0.065 + 0.24);
    });
  }

  public playBuild(): void {
    if (!this.ctx || !this.masterGain) return;
    const ctx = this.ctx;
    const now = ctx.currentTime;

    [0, 0.14].forEach((offset) => {
      const osc = ctx.createOscillator();
      osc.type = 'triangle';
      osc.frequency.setValueAtTime(145, now + offset);
      osc.frequency.exponentialRampToValueAtTime(52, now + offset + 0.11);

      const gain = ctx.createGain();
      gain.gain.setValueAtTime(0.2, now + offset);
      gain.gain.exponentialRampToValueAtTime(0.001, now + offset + 0.13);

      osc.connect(gain);
      gain.connect(this.masterGain!);
      osc.start(now + offset);
      osc.stop(now + offset + 0.14);
    });

    [293.66, 369.99, 440, 587.33].forEach((freq, idx) => {
      const osc = ctx.createOscillator();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(freq, now + 0.26 + idx * 0.04);

      const gain = ctx.createGain();
      gain.gain.setValueAtTime(0.001, now + 0.26 + idx * 0.04);
      gain.gain.linearRampToValueAtTime(0.065, now + 0.3 + idx * 0.04);
      gain.gain.exponentialRampToValueAtTime(0.001, now + 0.95 + idx * 0.04);

      osc.connect(gain);
      gain.connect(this.masterGain!);
      osc.start(now + 0.26 + idx * 0.04);
      osc.stop(now + 1.0 + idx * 0.04);
    });
  }

  public dispose(): void {
    this.windModOsc?.stop();
    this.streamModOsc?.stop();
    if (this.ctx) {
      void this.ctx.close();
    }
  }
}
