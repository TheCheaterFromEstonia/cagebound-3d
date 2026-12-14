export type SoundEffectType =
  | 'jab'
  | 'cross'
  | 'kick'
  | 'impact'
  | 'heavyImpact'
  | 'block'
  | 'takedown'
  | 'matSlam'
  | 'bell';

const VARIANTS_PER_SFX = 6;

function seededNoise(): number {
  return Math.random() * 2 - 1;
}

class CageboundAudioEngine {
  private ctx: AudioContext | null = null;
  private masterGain: GainNode | null = null;
  private sfxPools: Partial<Record<SoundEffectType, AudioBuffer[]>> = {};
  private lastSfxIdx: Partial<Record<SoundEffectType, number>> = {};
  private crowdBuffers: AudioBuffer[] = [];
  private lastCrowdIndex = -1;
  private lastCrowdTime = 0;
  private enabled = true;

  public setEnabled(enabled: boolean): void {
    this.enabled = enabled;
    if (this.masterGain && this.ctx) {
      this.masterGain.gain.setTargetAtTime(enabled ? 0.88 : 0.0, this.ctx.currentTime, 0.03);
    }
  }

  public unlock(): void {
    if (typeof window === 'undefined') return;
    if (!this.ctx) {
      const AudioCtx =
        window.AudioContext ||
        (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
      if (!AudioCtx) return;
      this.ctx = new AudioCtx();
      this.masterGain = this.ctx.createGain();
      this.masterGain.gain.value = this.enabled ? 0.88 : 0.0;
      this.masterGain.connect(this.ctx.destination);
      this.buildBuffers();
    }
    if (this.ctx && this.ctx.state === 'suspended') {
      this.ctx.resume().catch(() => {});
    }
  }

  private buildBuffers(): void {
    if (!this.ctx) return;

    this.sfxPools.jab = Array.from({ length: VARIANTS_PER_SFX }, (_, i) =>
      this.synthesizeWhoosh(1550 + i * 75, 520, 0.095, 0.34)
    );
    this.sfxPools.cross = Array.from({ length: VARIANTS_PER_SFX }, (_, i) =>
      this.synthesizeWhoosh(1020 + i * 55, 280, 0.135, 0.44)
    );
    this.sfxPools.kick = Array.from({ length: VARIANTS_PER_SFX }, (_, i) =>
      this.synthesizeWhoosh(690 + i * 40, 155, 0.175, 0.54)
    );
    this.sfxPools.impact = Array.from({ length: VARIANTS_PER_SFX }, (_, i) =>
      this.synthesizeStrikeImpact(false, i)
    );
    this.sfxPools.heavyImpact = Array.from({ length: VARIANTS_PER_SFX }, (_, i) =>
      this.synthesizeStrikeImpact(true, i)
    );
    this.sfxPools.block = Array.from({ length: VARIANTS_PER_SFX }, (_, i) =>
      this.synthesizeBlockThud(i)
    );
    this.sfxPools.takedown = Array.from({ length: VARIANTS_PER_SFX }, (_, i) =>
      this.synthesizeTakedownShoot(i)
    );
    this.sfxPools.matSlam = Array.from({ length: VARIANTS_PER_SFX }, (_, i) =>
      this.synthesizeMatSlam(i)
    );
    this.sfxPools.bell = [this.synthesizeBell()];

    for (let i = 0; i < 6; i++) {
      this.crowdBuffers.push(this.synthesizeArenaCrowdRoar(i));
    }
  }

  /**
   * Turbulent air-cut whoosh (zero sine oscillator chirps).
   */
  private synthesizeWhoosh(
    startCutoff: number,
    endCutoff: number,
    duration: number,
    volume: number
  ): AudioBuffer {
    const ctx = this.ctx!;
    const sr = ctx.sampleRate;
    const count = Math.floor(sr * duration);
    const buffer = ctx.createBuffer(1, count, sr);
    const data = buffer.getChannelData(0);

    let lp = 0;
    let bp = 0;
    let prev = 0;

    for (let i = 0; i < count; i++) {
      const p = i / Math.max(1, count - 1);
      // Fast rush peaking around 35% of strike
      const env = Math.sin(Math.pow(p, 0.65) * Math.PI) * (1 - p * 0.25);
      const cutoff = startCutoff + (endCutoff - startCutoff) * Math.pow(p, 0.8);
      const alpha = Math.min(0.92, (2 * Math.PI * cutoff) / sr);

      const white = seededNoise();
      const pinkApprox = (prev = prev * 0.68 + white * 0.32);
      lp += (pinkApprox - lp) * alpha;
      const hp = pinkApprox - lp * 0.55;
      bp += (hp - bp) * Math.min(0.9, alpha * 1.45);

      data[i] = Math.tanh(bp * 2.2) * env * volume;
    }
    return buffer;
  }

  /**
   * Multi-band realistic MMA leather-on-skin slap + damped chest/rib thud.
   */
  private synthesizeStrikeImpact(heavy: boolean, variant: number): AudioBuffer {
    const ctx = this.ctx!;
    const sr = ctx.sampleRate;
    const duration = heavy ? 0.23 : 0.145;
    const count = Math.floor(sr * duration);
    const buffer = ctx.createBuffer(1, count, sr);
    const data = buffer.getChannelData(0);

    const subStart = (heavy ? 128 : 148) + variant * 6;
    const subEnd = heavy ? 44 : 58;
    const slapCenter = (heavy ? 1250 : 1550) + (variant - 2.5) * 140;
    const slapAlpha = Math.min(0.95, (2 * Math.PI * slapCenter) / sr);
    const bodyAlpha = Math.min(0.95, (2 * Math.PI * (240 + variant * 18)) / sr);

    let subPhase = 0;
    let slapLp = 0;
    let slapHpPrev = 0;
    let bodyLp = 0;

    for (let i = 0; i < count; i++) {
      const t = i / sr;
      const p = i / Math.max(1, count - 1);

      // 1. Sub-bass chest/mat thump: rapid drop (<18ms) so it thuds instead of chirping
      const subFreq = subEnd + (subStart - subEnd) * Math.exp(-t * 145);
      subPhase += (2 * Math.PI * subFreq) / sr;
      const subEnv = Math.exp(-t * (heavy ? 17 : 26));
      const sub = Math.sin(subPhase) * subEnv * (heavy ? 0.85 : 0.62);

      // 2. Crisp leather-on-skin slap burst (12-26ms)
      const n = seededNoise();
      const hp = n - slapHpPrev * 0.72;
      slapHpPrev = n;
      slapLp += (hp - slapLp) * slapAlpha;
      const slapEnv = Math.exp(-t * (heavy ? 58 : 82)) * Math.min(1, t * 450);
      const slap = slapLp * slapEnv * (heavy ? 1.1 : 0.95);

      // 3. Mid-low rib/flesh resonance + octagon room tail
      bodyLp += (n - bodyLp) * bodyAlpha;
      const bodyEnv = Math.exp(-t * (heavy ? 24 : 38));
      const body = bodyLp * bodyEnv * (heavy ? 0.65 : 0.45);

      const mix = (sub + slap + body) * (1 - p * 0.15);
      data[i] = Math.tanh(mix * (heavy ? 1.55 : 1.32)) * (heavy ? 0.94 : 0.8);
    }
    return buffer;
  }

  /**
   * Muffled glove/forearm guard block absorption.
   */
  private synthesizeBlockThud(variant: number): AudioBuffer {
    const ctx = this.ctx!;
    const sr = ctx.sampleRate;
    const duration = 0.095;
    const count = Math.floor(sr * duration);
    const buffer = ctx.createBuffer(1, count, sr);
    const data = buffer.getChannelData(0);

    const fStart = 175 + variant * 10;
    const lpAlpha = Math.min(0.9, (2 * Math.PI * (520 + variant * 40)) / sr);
    let phase = 0;
    let lp = 0;

    for (let i = 0; i < count; i++) {
      const t = i / sr;
      const freq = 66 + (fStart - 66) * Math.exp(-t * 160);
      phase += (2 * Math.PI * freq) / sr;
      const thud = Math.sin(phase) * Math.exp(-t * 42) * 0.48;

      lp += (seededNoise() - lp) * lpAlpha;
      const pad = lp * Math.exp(-t * 68) * 0.68;

      data[i] = Math.tanh((thud + pad) * 1.35) * 0.68;
    }
    return buffer;
  }

  /**
   * Double-leg level change foot-drive & cloth friction rush.
   */
  private synthesizeTakedownShoot(variant: number): AudioBuffer {
    const ctx = this.ctx!;
    const sr = ctx.sampleRate;
    const duration = 0.21;
    const count = Math.floor(sr * duration);
    const buffer = ctx.createBuffer(1, count, sr);
    const data = buffer.getChannelData(0);

    const alpha = Math.min(0.9, (2 * Math.PI * (640 + variant * 45)) / sr);
    let lp = 0;
    let stompPhase = 0;

    for (let i = 0; i < count; i++) {
      const t = i / sr;
      const p = i / Math.max(1, count - 1);

      // Penetration step canvas scuff + cloth rush
      lp += (seededNoise() - lp) * alpha;
      const rushEnv = Math.sin(Math.pow(p, 0.7) * Math.PI) * 0.52;

      // Crisp sneaker-less bare-foot mat stomp around 25ms
      const dtStomp = Math.max(0, t - 0.02);
      stompPhase += (2 * Math.PI * (85 + 65 * Math.exp(-dtStomp * 120))) / sr;
      const stomp =
        t >= 0.02 ? Math.sin(stompPhase) * Math.exp(-dtStomp * 38) * 0.42 : 0;

      data[i] = Math.tanh((lp * rushEnv + stomp) * 1.3) * 0.72;
    }
    return buffer;
  }

  /**
   * Heavy double-body octagon canvas mat slam resonance.
   */
  private synthesizeMatSlam(variant: number): AudioBuffer {
    const ctx = this.ctx!;
    const sr = ctx.sampleRate;
    const duration = 0.31;
    const count = Math.floor(sr * duration);
    const buffer = ctx.createBuffer(1, count, sr);
    const data = buffer.getChannelData(0);

    let ph1 = 0;
    let ph2 = 0;
    let lpMat = 0;
    const matAlpha = Math.min(0.92, (2 * Math.PI * (420 + variant * 35)) / sr);

    for (let i = 0; i < count; i++) {
      const t = i / sr;

      // Primary raised wood/foam octagon boom
      const f1 = 36 + (96 + variant * 5) * Math.exp(-t * 95);
      ph1 += (2 * Math.PI * f1) / sr;
      const hit1 = Math.sin(ph1) * Math.exp(-t * 14) * 0.85;

      // Secondary shoulder/hip bounce ~42ms later
      const t2 = Math.max(0, t - 0.042);
      const f2 = 42 + 65 * Math.exp(-t2 * 110);
      ph2 += (2 * Math.PI * f2) / sr;
      const hit2 = t >= 0.042 ? Math.sin(ph2) * Math.exp(-t2 * 22) * 0.46 : 0;

      // Vinyl canvas slap texture
      lpMat += (seededNoise() - lpMat) * matAlpha;
      const slap = lpMat * Math.exp(-t * 34) * 0.75;

      data[i] = Math.tanh((hit1 + hit2 + slap) * 1.4) * 0.92;
    }
    return buffer;
  }

  private synthesizeBell(): AudioBuffer {
    const ctx = this.ctx!;
    const sr = ctx.sampleRate;
    const duration = 1.35;
    const count = Math.floor(sr * duration);
    const buffer = ctx.createBuffer(1, count, sr);
    const data = buffer.getChannelData(0);

    const freqs = [840, 1266, 2044, 2912, 4110];
    const amps = [0.42, 0.25, 0.16, 0.1, 0.06];
    for (let i = 0; i < count; i++) {
      const t = i / sr;
      const env = Math.exp(-t * 2.8);
      let sample = 0;
      for (let f = 0; f < freqs.length; f++) {
        sample += Math.sin(2 * Math.PI * freqs[f] * t) * amps[f] * Math.exp(-t * f * 0.45);
      }
      const clapper = Math.exp(-t * 95) * seededNoise() * 0.18;
      data[i] = Math.tanh((sample * env + clapper) * 1.1) * 0.56;
    }
    return buffer;
  }

  /**
   * Natural stereo arena crowd swell using multi-band pink-noise formants + dense applause
   * (zero individual robotic sine-wave voices).
   */
  private synthesizeArenaCrowdRoar(variant: number): AudioBuffer {
    const ctx = this.ctx!;
    const sr = ctx.sampleRate;
    const duration = 2.3 + (variant % 3) * 0.25;
    const count = Math.floor(sr * duration);
    const buffer = ctx.createBuffer(2, count, sr);
    const left = buffer.getChannelData(0);
    const right = buffer.getChannelData(1);

    // Dense staggered applause bursts across stereo field
    const clapL = new Float32Array(count);
    const clapR = new Float32Array(count);
    for (let c = 0; c < 68; c++) {
      const start = Math.floor(sr * (0.08 + Math.random() * (duration - 0.22)));
      const len = Math.floor(sr * (0.014 + Math.random() * 0.022));
      const pan = Math.random();
      const lvl = 0.09 + Math.random() * 0.14;
      for (let s = 0; s < len; s++) {
        const idx = start + s;
        if (idx >= count) break;
        const decay = Math.exp((-s / sr) * 115);
        const snap = seededNoise() * decay * lvl;
        clapL[idx] += snap * Math.sqrt(1 - pan);
        clapR[idx] += snap * Math.sqrt(pan);
      }
    }

    // Formant-filtered broadband pink noise (simulates hundreds of voices roaring)
    const fLowAlpha = (2 * Math.PI * 240) / sr;
    const fBodyAlpha = (2 * Math.PI * (760 + variant * 35)) / sr;
    const fUpperAlpha = (2 * Math.PI * (1650 + variant * 60)) / sr;

    let pinkL = 0;
    let pinkR = 0;
    let lowL = 0;
    let lowR = 0;
    let bodyL = 0;
    let bodyR = 0;
    let upperL = 0;
    let upperR = 0;

    for (let i = 0; i < count; i++) {
      const p = i / Math.max(1, count - 1);
      // Natural reaction swell: fast crowd pop at 0.22 then lingering echo fade
      const swell = Math.sin(Math.pow(p, 0.55) * Math.PI) * (0.78 + 0.22 * Math.sin(p * 11));

      pinkL = pinkL * 0.82 + seededNoise() * 0.18 + clapL[i] * 0.48;
      pinkR = pinkR * 0.82 + seededNoise() * 0.18 + clapR[i] * 0.48;

      lowL += (pinkL - lowL) * fLowAlpha;
      lowR += (pinkR - lowR) * fLowAlpha;
      bodyL += (pinkL - bodyL) * fBodyAlpha;
      bodyR += (pinkR - bodyR) * fBodyAlpha;
      upperL += (pinkL - upperL) * fUpperAlpha;
      upperR += (pinkR - upperR) * fUpperAlpha;

      const roarL = (bodyL - lowL) * 1.1 + (upperL - bodyL) * 0.65;
      const roarR = (bodyR - lowR) * 1.1 + (upperR - bodyR) * 0.65;

      left[i] = Math.tanh(roarL * swell * 1.8) * 0.85;
      right[i] = Math.tanh(roarR * swell * 1.8) * 0.85;
    }
    return buffer;
  }

  public playSfx(type: SoundEffectType, pitch = 1.0): void {
    if (!this.enabled) return;
    this.unlock();
    if (!this.ctx || !this.masterGain) return;
    const pool = this.sfxPools[type];
    if (!pool || pool.length === 0) return;

    let idx = Math.floor(Math.random() * pool.length);
    if (pool.length > 1 && idx === this.lastSfxIdx[type]) {
      idx = (idx + 1) % pool.length;
    }
    this.lastSfxIdx[type] = idx;

    const source = this.ctx.createBufferSource();
    source.buffer = pool[idx];
    source.playbackRate.value = pitch * (0.96 + Math.random() * 0.08);

    const gain = this.ctx.createGain();
    gain.gain.value =
      type === 'bell' ? 0.44 : type === 'matSlam' || type === 'heavyImpact' ? 0.76 : 0.66;
    source.connect(gain);
    gain.connect(this.masterGain);
    source.start();
  }

  public playCrowdCheer(intensity: number): void {
    if (!this.enabled || this.crowdBuffers.length === 0) return;
    this.unlock();
    if (!this.ctx || !this.masterGain) return;

    const now = this.ctx.currentTime;
    if (now - this.lastCrowdTime < 0.85 && intensity < 0.8) return;
    this.lastCrowdTime = now;

    let idx = Math.floor(Math.random() * this.crowdBuffers.length);
    if (idx === this.lastCrowdIndex && this.crowdBuffers.length > 1) {
      idx = (idx + 1) % this.crowdBuffers.length;
    }
    this.lastCrowdIndex = idx;

    const source = this.ctx.createBufferSource();
    source.buffer = this.crowdBuffers[idx];
    source.playbackRate.value = 0.94 + Math.random() * 0.12;

    const gain = this.ctx.createGain();
    const clamped = Math.max(0.15, Math.min(1.0, intensity));
    gain.gain.value = 0.2 + clamped * 0.36;
    source.connect(gain);
    gain.connect(this.masterGain);
    source.start();
  }
}

export const audioEngine = new CageboundAudioEngine();
