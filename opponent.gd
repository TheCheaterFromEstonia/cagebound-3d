extends RefCounted

## Decision policy for Leo Varga. The arena controller supplies fighters in
## world coordinates and applies the returned movement vector as direction.
const MOVES = preload("res://fighter.gd").MOVES
const APOTHEM := 4.2
const EDGE_MARGIN := 0.62

var blitz_timer := 0.0
var blitz_cooldown := 0.0
var blitz_index := 0
var elapsed := 0.0
var reaction_left := 0.0
var choice_left := 0.0
var preferred_side := 1.0
var defend_low := false
var responds := false
var last_player_attack := -1
var combo_count := 0
var previous_strike := -1
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.randomize()
	blitz_cooldown=rng.randf_range(18,34)
	reaction_left = rng.randf_range(0.28, 0.48)
	choice_left = rng.randf_range(0.25, 0.55)
	preferred_side = -1.0 if rng.randf() < 0.5 else 1.0

func decide(dt: float, cpu, player) -> Dictionary:
	elapsed += dt
	reaction_left = maxf(0.0, reaction_left - dt)
	choice_left -= dt
	var delta: Vector3 = player.position - cpu.position
	delta.y = 0.0
	var distance := delta.length()
	var toward := delta.normalized() if distance > 0.001 else Vector3.FORWARD
	var side := Vector3(-toward.z, 0.0, toward.x) * preferred_side
	var move := Vector3.ZERO
	var block := false
	var strike := -1

	if player.attack != last_player_attack:
		if player.attack >= 0:
			reaction_left = rng.randf_range(0.14, 0.31)
			responds = rng.randf()<.59
			defend_low = player.low if rng.randf()<.68 else not player.low
		last_player_attack = player.attack

	# Give the human time to commit; guarding costs stamina regeneration.
	var player_attacking: bool = player.attack >= 0
	var threat := player_attacking and distance <= 2.15
	if threat and reaction_left <= 0.0 and cpu.attack < 0 and cpu.stun <= 0.0:
		block=responds and player.phase!=3

	# Stay in useful range, circle while waiting, and step out against a kick.
	if cpu.attack < 0 and cpu.stun <= 0.0:
		if distance > 1.07:
			move += toward * clampf((distance - 1.1) * 0.9, 0.25, 1.0)
		elif distance < .91:
			move -= toward * 0.45
		else:
			move += side * (0.32 if player_attacking else 0.20)
		if block and distance > 1.15:
			move -= toward * 0.28

	# Keep inside the octagon's square bounds with an inward corrective vector.
	var p: Vector3 = cpu.position
	var edge_x := APOTHEM - EDGE_MARGIN - absf(p.x)
	var edge_z := APOTHEM - EDGE_MARGIN - absf(p.z)
	if edge_x < 0.65:
		move.x += -signf(p.x) * (0.65 - edge_x) * 1.4
	if edge_z < 0.65:
		move.z += -signf(p.z) * (0.65 - edge_z) * 1.4
	if move.length() > 1.0:
		move = move.normalized()

	blitz_cooldown-=dt
	if blitz_timer<=0 and blitz_cooldown<=0 and cpu.energy>=68 and cpu.stun<=0 and cpu.attack<0:
		blitz_timer=3.5
		blitz_index=0
		choice_left=0
	# Queue through Fighter.request just as a key press would.
	var follow=(0 if distance>1.10 else 1) if cpu.attack==0 else 2
	if distance<1.24 and cpu.pending<0 and (blitz_timer>0 or combo_count in [1,2]) and cpu.energy>=MOVES[follow][2]+8 and cpu.can_buffer(follow):
		strike=follow
		choice_left=MOVES[follow][1]+.15
	if blitz_timer>0:
		blitz_timer-=dt
		if cpu.stun>0 or cpu.energy<24 or blitz_timer<=0:
			end_blitz()
		else:
			move=toward*clampf((distance-.88)*3.2,0,1)
			if distance<1.24 and cpu.attack<0 and choice_left<=0:
				strike=[0,1,2,1,0,3][blitz_index%6]
				blitz_index+=1
				choice_left=MOVES[strike][1]+.025
			return {"move":move,"block":false,"strike":strike,"low":blitz_index==4,"defend_low":false}

	# Use quick, low-cost hands often; mix in hooks and kicks, with stamina reserve.
	if cpu.attack < 0 and cpu.stun <= 0.0 and not block and distance <= 1.52 and choice_left <= 0.0:
		var available: Array[int] = []
		for i in MOVES.size():
			if cpu.energy >= MOVES[i][2] + 8.0 and distance <= MOVES[i][4] and (i<4 or distance>1.08):
				available.append(i)
		if not available.is_empty():
			var weights := [3.1, 2.3, 1.35, 1.45, 0.60, 0.50, 0.18]
			if distance > 1.27:
				weights[4] = 1.65
				weights[5] = 1.35
			if cpu.energy < 42.0:
				weights[0] = 4.2
				weights[3] *= 0.45
				weights[5] *= 0.35
			var total := 0.0
			for i in available:
				var w: float = weights[i]
				if i == previous_strike:
					w *= 0.35
				total += w
			var roll := rng.randf() * total
			for i in available:
				var w: float = weights[i] * (0.35 if i == previous_strike else 1.0)
				roll -= w
				if roll <= 0.0:
					strike = i
					break
			if strike >= 0:
				previous_strike = strike
				combo_count += 1
				choice_left = MOVES[strike][1] + (rng.randf_range(0.05, 0.18) if combo_count < 3 and cpu.energy > 48.0 else rng.randf_range(0.65, 1.05))
				if combo_count >= 3:
					combo_count = 0
		else:
			choice_left = 0.25

	return {"move": move, "block": block, "strike": strike, "low":strike>=0 and rng.randf()<.24, "defend_low":defend_low}


func end_blitz():
	blitz_timer=0
	blitz_cooldown=rng.randf_range(20,34)
	choice_left=.48
