extends SceneTree

const Fighter = preload("res://fighter.gd")
const DT := 1.0 / 120.0
const RANGES := [0.79, 1.05, 1.15, 1.65]

var player
var cpu
var failures := 0
var checks := 0
var matrix := {}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_make_pair()
	_test_range_matrix()
	_test_guard_zones()
	_test_moving_tunnel()
	_test_one_hit_and_whiff()
	_test_interrupt()
	_test_head_kick()
	_test_approved_rules()
	print("COMBAT REGRESSION SUMMARY: %d checks, %d failures" % [checks, failures])
	print("PRE-FIX RANGE MATRIX: H=contact, M=miss; midrange rows are observations.")
	for key in matrix:
		print("  %s" % matrix[key])
	quit(1 if failures > 0 else 0)

func _make_pair() -> void:
	player = Fighter.new()
	cpu = Fighter.new()
	root.add_child(player)
	root.add_child(cpu)
	player.build(false)
	cpu.build(true)
	player.pose(0.0, 0.0)
	cpu.pose(0.0, 0.0)

func _reset_pair(distance: float, reverse: bool) -> void:
	for f in [player, cpu]:
		f.reset_exchange()
		f.hp = 100.0
		f.energy = 100.0
		f.posture = 100.0
		f.stun = 0.0
		f.guard = false
		f.low_guard = false
	player.position = Vector3.ZERO
	cpu.position = Vector3(0, 0, distance if reverse else -distance)
	player.opponent_distance = distance
	cpu.opponent_distance = distance
	player.look_at(cpu.position, Vector3.UP)
	cpu.look_at(player.position, Vector3.UP)
	player.pose(0.0, 0.0)
	cpu.pose(0.0, 0.0)

func _strike_result(move: int, distance: float, reverse: bool) -> Dictionary:
	_reset_pair(distance, reverse)
	var attacker = player
	var defender = cpu
	if not attacker.start(move):
		return {"hit": false, "whiff": false, "event": {}}
	var got_event := {}
	var saw_whiff := false
	for step in 160:
		attacker.tick(DT, false, false)
		defender.tick(DT, false, false)
		attacker.pose(DT, 0.0)
		defender.pose(DT, 0.0)
		var event: Dictionary = attacker.sample_contact(defender, DT)
		if not event.is_empty():
			attacker.landed = true
			defender.receive(event)
			got_event = event
			break
		saw_whiff = saw_whiff or attacker.whiff
		if attacker.attack < 0:
			break
	return {"hit": not got_event.is_empty(), "whiff": saw_whiff, "event": got_event}

func _test_range_matrix() -> void:
	var names: Array = Fighter.LABELS
	for reverse in [false, true]:
		for distance in RANGES:
			var cells := []
			for move in Fighter.MOVES.size():
				var result := _strike_result(move, distance, reverse)
				var token := "H"
				if result.hit:
					token = "H%d" % result.event.zone
				else:
					token = "M"
				cells.append("%s:%s" % [names[move], token])
				if is_equal_approx(distance, 0.79) and move < 4:
					_check(result.hit, "minimum-gap %s %s" % [names[move], "reverse" if reverse else "forward"], "expected punch contact at %.2fm" % distance)
				elif is_equal_approx(distance, 1.05):
					_check(result.hit, "all-move %s %s" % [names[move], "reverse" if reverse else "forward"], "expected contact at %.2fm" % distance)
				elif is_equal_approx(distance, 1.15) and move >= 4:
					_check(result.hit, "kick-range %s %s" % [names[move], "reverse" if reverse else "forward"], "expected kick contact at %.2fm" % distance)
				elif is_equal_approx(distance, 1.65):
					_check(not result.hit, "far %s %s" % [names[move], "reverse" if reverse else "forward"], "expected no contact at %.2fm" % distance)
			var direction := "CPU→PLAYER" if reverse else "PLAYER→CPU"
			matrix["%s / %.2fm" % [direction, distance]] = "%s / %.2fm  %s" % [direction, distance, "  ".join(cells)]

func _seeded_sweep(zone: int, low_guard: bool, moving_target: bool) -> Dictionary:
	_reset_pair(1.0, false)
	var attacker = player
	var defender = cpu
	attacker.start(0)
	attacker.elapsed = Fighter.MOVES[0][3] * 0.8
	attacker.phase = Fighter.Phase.ACTIVE
	attacker.pose(0.0, 0.0)
	defender.pose(0.0, 0.0)
	var probe: Vector3 = attacker.probes()[0]
	var target_points: Array = defender.targets()
	var destination := probe + Vector3(0.10, 0.0, 0.0)
	defender.position += destination - target_points[zone]
	defender.pose(0.0, 0.0)
	target_points = defender.targets()
	attacker.prev = [probe + Vector3(0.32, 0.0, 0.0)]
	attacker.last_targets = target_points.duplicate()
	if moving_target:
		for i in attacker.last_targets.size():
			attacker.last_targets[i] -= Vector3(0.10, 0.0, 0.0)
	defender.guard = true
	defender.low_guard = low_guard
	var event: Dictionary = attacker.sample_contact(defender, 1.0 / 60.0)
	return event

func _test_guard_zones() -> void:
	for zone in [0, 2]:
		for low_guard in [false, true]:
			var event := _seeded_sweep(zone, low_guard, false)
			var target_name := "HEAD" if zone == 0 else "BODY"
			var expected_block: bool = (zone == 0 and not low_guard) or (zone != 0 and low_guard)
			var actual_zone := int(event.zone) if not event.is_empty() else -1
			var actual_block := bool(event.blocked) if not event.is_empty() else false
			_check(not event.is_empty(), "%s sweep contact" % target_name, "seeded attack path must touch selected target")
			_check(actual_block == expected_block, "%s vs %s guard" % [target_name, "LOW" if low_guard else "HIGH"], "zone=%d blocked=%s expected=%s" % [actual_zone, actual_block, expected_block])
			_check(actual_zone == zone, "%s zone accuracy" % target_name, "selected zone=%d" % actual_zone)
			var response := str(cpu.receive(event)) if not event.is_empty() else "NO EVENT"
			var expected_response := "BLOCK" if expected_block else "JAB"
			_check(response == expected_response, "%s %s response" % [target_name, "LOW" if low_guard else "HIGH"], "response=%s expected=%s" % [response, expected_response])
			print("GUARD DATA: target=%s guard=%s zone=%d blocked=%s response=%s" % [target_name, "LOW" if low_guard else "HIGH", actual_zone, actual_block, response])

func _test_moving_tunnel() -> void:
	var event := _seeded_sweep(0, false, true)
	_check(not event.is_empty(), "seeded tunnelling sweep", "moving target crosses between sampled endpoints")
	if not event.is_empty():
		_check(int(event.zone) == 0, "moving target zone", "expected head zone 0, got %d" % int(event.zone))
		print("TUNNEL DATA: zone=%d blocked=%s power=%.3f point=%s" % [int(event.zone), bool(event.blocked), float(event.power), event.point])

func _test_one_hit_and_whiff() -> void:
	_reset_pair(0.79, false)
	player.start(0)
	var landed_event := {}
	for step in 100:
		player.tick(DT, false, false)
		cpu.tick(DT, false, false)
		player.pose(DT, 0.0)
		cpu.pose(DT, 0.0)
		var event: Dictionary = player.sample_contact(cpu, DT)
		if not event.is_empty():
			player.landed = true
			cpu.receive(event)
			landed_event = event
			break
	if landed_event.is_empty():
		_check(false, "one-hit setup", "close jab never contacted")
	else:
		var hp_after_hit: float = cpu.hp
		var second: Dictionary = player.sample_contact(cpu, DT)
		_check(second.is_empty(), "one hit per exchange", "second sample should be empty; got %s" % second)
		_check(is_equal_approx(cpu.hp, hp_after_hit), "one damage application", "hp should remain %.3f after repeat sample" % hp_after_hit)
		print("ONE HIT DATA: event=%s zone=%d hp_delta=%.3f repeat=%s" % [Fighter.LABELS[int(landed_event.move)], int(landed_event.zone), 100.0 - hp_after_hit, second])
	var long_result := _strike_result(0, 2.2, false)
	_check(not long_result.hit, "whiff outside reach", "expected no contact at 2.2m; hit=%s" % long_result.hit)
	_check(long_result.whiff, "whiff state emitted", "whiff signal observed=%s" % long_result.whiff)

func _test_interrupt() -> void:
	_reset_pair(0.8, false)
	player.start(1)
	var incoming := {"move": 1, "zone": 0, "blocked": false, "counter": true, "power": 1.0}
	var result: String = player.receive(incoming)
	_check(player.interrupt, "counter interrupts load", "interrupt flag=%s" % player.interrupt)
	_check(player.phase == Fighter.Phase.RECOVER, "interrupt recovery phase", "phase=%d" % player.phase)
	_check(result == "COUNTER", "counter event label", "receive returned %s" % result)
	print("INTERRUPT DATA: received=%s interrupt=%s phase=%d speed_scale=%.2f" % [result, player.interrupt, player.phase, player.speed_scale])

func _test_head_kick() -> void:
	for low in [false,true]:
		_reset_pair(1.05,false)
		player.tick(DT,true)
		player.request(Fighter.HEAD_KICK)
		player.tick(DT,true)
		_check(player.attack==Fighter.HEAD_KICK and not player.guard and not player.low,"Shift guard to high kick","failed to launch from guard")
		var contact := {}
		for i in 100:
			player.pose(DT,0.0)
			cpu.tick(DT,true,low)
			cpu.pose(DT,0.0)
			contact=player.sample_contact(cpu,DT)
			if not contact.is_empty():
				break
			player.tick(DT,true)
		_check(contact.get("zone",-1)==0,"head kick reaches head","missed head at 1.05m")
		_check(contact.get("blocked",low)!=low,"head kick guard height","unexpected guard result")
		player.landed=true
		var contact_u=player.body.last_u
		var unwound=true
		for i in 60:
			player.tick(DT,false)
			player.pose(DT,0.0)
			if player.body.last_u>contact_u+.0001 or not player.body.basis.is_equal_approx(Basis.IDENTITY):
				unwound=false
		_check(unwound and player.attack==-1,"recoil on contact","continued through a hit or block")
	_reset_pair(2.4,false)
	player.start(Fighter.HEAD_KICK)
	var rotation_sum=0.0
	var last_yaw=0.0
	var max_turn_step=0.0
	for i in 150:
		player.tick(DT,false)
		player.pose(DT,0.0)
		var change=angle_difference(last_yaw,player.body.rotation.y)
		rotation_sum+=change
		max_turn_step=maxf(max_turn_step,absf(change))
		last_yaw=player.body.rotation.y
	_check(absf(rotation_sum-TAU)<.01 and max_turn_step<.2,"full miss rotation","turn was %s rad, peak step %s" % [rotation_sum,max_turn_step])
	_check(player.body.transform.is_equal_approx(Transform3D.IDENTITY),"miss recovery","pose retained pivot offset")
	_reset_pair(1.05,false)
	player.energy=5
	player.request(Fighter.HEAD_KICK)
	player.tick(DT,true)
	_check(player.attack==-1 and player.guard,"exhausted high kick","guard should stay held")

func _test_approved_rules() -> void:
	var hit={"move":0,"zone":0,"blocked":true,"counter":false,"power":1.0}
	_reset_pair(1.0,false)
	cpu.last_guard=.14
	var response=cpu.receive(hit)
	_check(response=="BLOCK" and cpu.hp==100 and cpu.posture<100,"timed guard","expected posture loss only")
	cpu.last_guard=.15
	cpu.receive(hit)
	_check(is_equal_approx(cpu.hp,99.775),"held guard","expected normal chip")
	cpu.posture=1
	cpu.last_guard=.05
	response=cpu.receive(hit)
	_check(response=="GUARD BREAK" and cpu.stun>0 and cpu.hp<99,"broken timed guard","expected damage and stun")
	for rate in [60,120]:
		var dt=1.0/rate
		for side in [2,3]:
			for dir in [Vector3.FORWARD,Vector3.ZERO,Vector3.BACK]:
				_reset_pair(1.25,false)
				player.start(side)
				for step in int(rate*.2):
					player.tick(dt,false)
					player.position+=player.hook_step(dir)
					player.pose(dt,player.position.length())
				var distance=.12 if dir==Vector3.FORWARD else 0.0
				_check(absf(player.position.z+distance)<.0001,"hook step %d Hz" % rate,"direction %s displacement %s" % [dir,player.position])
		for early in [true,false]:
			_reset_pair(1.5,false)
			player.start(0)
			player.elapsed=Fighter.MOVES[0][1]-.1-(dt if early else 0)
			player.request(2)
			for tick in int(rate*.1)+1:
				player.tick(dt,false)
			_check(player.attack==(-1 if early else 2),"buffer %d Hz" % rate,"early %s attack %s" % [early,player.attack])
	_reset_pair(.83,true)
	player.start(2)
	player.tick(.12,false)
	_check(is_equal_approx(player.hook_step(Vector3.BACK).z,.04),"close hook","must respect minimum separation")

func _check(condition: bool, name: String, detail: String) -> void:
	checks += 1
	if condition:
		print("PASS  %s" % name)
	else:
		failures += 1
		print("FAIL  %s  /  %s" % [name, detail])
