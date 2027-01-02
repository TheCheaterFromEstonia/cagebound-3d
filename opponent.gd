extends RefCounted

## Decision policy for Leo Varga. The arena controller supplies fighters in
## world coordinates and applies the returned movement vector as direction.
const MOVES = preload("res://fighter.gd").MOVES
const APOTHEM := 4.2
const EDGE_MARGIN := 0.62

# Exhibition keeps the original neutral policy. Career styles follow Content.STYLES.
var style=-1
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
var extend_combo := false
var kick_wait := 0.
var press_inside := false
var reset_left := 0.
var aim_range := 1.16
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
	kick_wait-=dt
	reset_left-=dt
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
			reaction_left = rng.randf_range(.095,.22)
			responds = rng.randf()<(.81 if style==3 else .65)
			defend_low = player.low if rng.randf()<.75 else not player.low
		last_player_attack = player.attack

	# Give the human time to commit; guarding costs stamina regeneration.
	var player_attacking: bool = player.attack >= 0
	var threat := player_attacking and distance <= 2.15
	if threat and reaction_left <= 0.0 and (cpu.attack < 0 or cpu.can_cover_kick()) and cpu.stun <= 0.0:
		block=responds and player.phase!=3

	# Commit to an entry. Rolling each frame while only kicks are reachable
	# made a kick practically inevitable before the first jab.
	if cpu.rocked>0 or cpu.energy<16:
		if blitz_timer>0: end_blitz()
		extend_combo=false
		choice_left=.18
		move=-toward*.60+side*.42 if distance<1.6 else side*.36
		return {"move":move,"block":block and cpu.rocked<=0,"strike":-1,"low":false,"defend_low":defend_low}
	if cpu.stun>0:
		extend_combo=false
		reset_left=.26
	if cpu.attack<0 and cpu.stun<=0:
		if reset_left>0:
			move=side*.45-toward*clampf((1.55-distance)*1.8,0.,.75)
		elif distance>aim_range+.025:
			move=toward*clampf((distance-aim_range)*1.6,.33,1.)
		elif distance<aim_range-.1:
			move=-toward*.24+side*.2
		else:
			move=side*.25
	elif cpu.attack in [0,1] and press_inside and distance>1.0 and cpu.stun<=0:
		move=toward*.29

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
	# Buffer one hand at a time through the same graph as the player.
	var follow=(0 if distance>1.10 else 1) if cpu.attack==0 else 2
	if cpu.attack==2: follow=1
	if distance<1.24 and (blitz_timer>0 or extend_combo) and cpu.energy>=MOVES[follow][2]+8 and cpu.can_buffer(follow):
		strike=follow
		choice_left=MOVES[follow][1]+(.12 if blitz_timer>0 else rng.randf_range(1.70,3.05))
		extend_combo=cpu.chain<2 and rng.randf()<.34
		press_inside=follow==1
		reset_left=MOVES[follow][1]+rng.randf_range(.86,1.45)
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

	if cpu.attack<0 and cpu.stun<=0 and not block and choice_left<=0 and distance<=1.50:
		if kick_wait<=0 and distance>=1.13:
			kick_wait=rng.randf_range(4.5,7.0)*(.72 if style==1 else 1.)
			if cpu.energy>42 and rng.randf()<([.09,.77,.24,.31,.20,.30][style] if style>=0 else .46):
				strike=5 if rng.randf()<.50 else (4 if distance<1.36 else 6)
		if strike<0 and distance<=aim_range+.08:
			var roll=rng.randf()
			if style==3 and player.attack>=0 and cpu.energy>=29:
				strike=1
			elif cpu.energy<29:
				strike=0
			elif distance<=1.055:
				strike=2 if roll<.40 else (3 if roll<.72 else (0 if roll<.9 else 1))
			else:
				strike=0 if roll<.82 else 1
			if strike==previous_strike and strike in [2,3]:
				strike=5-strike
		if strike>=0:
			previous_strike=strike
			extend_combo=strike<4 and cpu.energy>38 and rng.randf()<(.61 if style in [0,4] else .36)
			press_inside=strike==0 and extend_combo
			aim_range=.97 if rng.randf()<([.55,.18,.78,.28,.84,.64][style] if style>=0 else .48) else 1.16
			choice_left=MOVES[strike][1]+rng.randf_range(1.55,2.98)*(.73 if style==4 else 1.)
			reset_left=MOVES[strike][1]+rng.randf_range(.80,1.43)

	return {"move": move, "block": block, "strike": strike, "low":strike>=0 and rng.randf()<.24, "defend_low":defend_low}


func end_blitz():
	blitz_timer=0
	blitz_cooldown=rng.randf_range(20,34)
	choice_left=.48
