/**
 * Resolve the numeric damage modifiers shared by player and opponent strikes.
 * State changes (counter windows, guard stamina/posture, stats) remain in the
 * engine so this helper stays deterministic and side-effect free.
 */
export function calculateStrikeDamage(
  baseDamage: number,
  wasCounter: boolean,
  wasBlocked: boolean,
  blockedChipRatio: number
): number {
  let damage = baseDamage;
  if (wasCounter) damage *= 1.24;
  if (wasBlocked) damage *= blockedChipRatio;
  return damage * 0.85;

}
