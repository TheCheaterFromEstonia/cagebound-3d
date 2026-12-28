import { clamp, randRange } from '../math';
import type { BloodStain3D, HitParticle3D, StrikeTrail3D, Vec3 } from '../types';

export const MAX_BLOOD_STAINS = 34;

export function spawnBloodStain3D(
  bloodStains: BloodStain3D[],
  pos: Vec3,
  headless = false
): void {
  if (headless) return;
  const x = clamp(pos.x + randRange(-0.25, 0.25), -3.8, 3.8);
  const z = clamp(pos.z + randRange(-0.25, 0.25), -3.8, 3.8);
  const radius = randRange(0.06, 0.12);

  for (const existing of bloodStains) {
    if (Math.hypot(existing.x - x, existing.z - z) <= existing.radius + radius + 0.08) {
      existing.radius = Math.min(0.36, Math.hypot(existing.radius, radius * 0.85));
      existing.x = (existing.x + x) * 0.5;
      existing.z = (existing.z + z) * 0.5;
      existing.alpha = Math.min(0.72, existing.alpha + 0.08);
      return;
    }
  }
  if (bloodStains.length >= MAX_BLOOD_STAINS) bloodStains.shift();
  bloodStains.push({ x, z, radius, alpha: randRange(0.45, 0.62) });
}

export function spawnBloodBurst3D(
  particles: HitParticle3D[],
  bloodStains: BloodStain3D[],
  origin: Vec3,
  dir: { x: number; z: number },
  matPos: Vec3,
  headless = false
): void {
  if (headless) return;
  for (let i = 0; i < 6; i++) {
    const spread = randRange(-0.8, 0.8);
    const baseAng = Math.atan2(dir.z, dir.x) + spread;
    const spd = randRange(1.2, 2.8);
    particles.push({
      x: origin.x,
      y: origin.y,
      z: origin.z,
      vx: Math.cos(baseAng) * spd,
      vy: randRange(0.6, 1.9),
      vz: Math.sin(baseAng) * spd,
      life: 0.38,
      maxLife: 0.38,
      size: randRange(0.025, 0.048),
      color: '#a81c28',
      isBlood: true,
    });
  }
  spawnBloodStain3D(bloodStains, matPos, headless);
}

export function spawnParticles3D(
  particles: HitParticle3D[],
  origin: Vec3,
  dir: { x: number; z: number },
  color: string,
  amount: number,
  speedScale: number,
  headless = false
): void {
  if (headless) return;
  const baseAng = Math.atan2(dir.z, dir.x);
  for (let i = 0; i < amount; i++) {
    const ang = baseAng + randRange(-0.9, 0.9);
    const spd = randRange(1.3, 3.1) * speedScale;
    const maxLife = randRange(0.18, 0.32);
    particles.push({
      x: origin.x,
      y: origin.y,
      z: origin.z,
      vx: Math.cos(ang) * spd,
      vy: randRange(0.5, 1.8),
      vz: Math.sin(ang) * spd,
      life: maxLife,
      maxLife,
      size: randRange(0.022, 0.045),
      color,
      isBlood: false,
    });
  }
}

export function stepParticlesAndTrails(
  particles: HitParticle3D[],
  strikeTrails: StrikeTrail3D[],
  dt: number,
  headless = false
): void {
  if (headless) return;
  for (let i = particles.length - 1; i >= 0; i--) {
    const p = particles[i];
    p.life -= dt;
    if (p.life <= 0) {
      particles.splice(i, 1);
      continue;
    }
    p.vy -= (p.isBlood ? 9.8 : 6.2) * dt;
    p.x += p.vx * dt;
    p.y = Math.max(0.02, p.y + p.vy * dt);
    p.z += p.vz * dt;
  }

  for (let i = strikeTrails.length - 1; i >= 0; i--) {
    strikeTrails[i].alpha -= dt * 4.2;
    if (strikeTrails[i].alpha <= 0) {
      strikeTrails.splice(i, 1);
    }
  }
}
