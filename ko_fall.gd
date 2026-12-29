extends RefCounted

const GRAVITY := Vector3(0.0, -9.8, 0.0)
const FIXED_STEP := 1.0 / 120.0
const SOLVE_PASSES := 8
const VERLET_DAMPING := 0.991
const FOOT_RELEASE_FADE := 0.10
const MAT_RADIUSES := {
	"pelvis": 0.115, "shoulders": 0.107, "head": 0.122,
	"shoulder_L": 0.055, "shoulder_R": 0.055,
	"elbow_L": 0.047, "elbow_R": 0.047,
	"wrist_L": 0.065, "wrist_R": 0.065,
	"hip_L": 0.055, "hip_R": 0.055,
	"knee_L": 0.055, "knee_R": 0.055,
	"ankle_L": 0.045, "ankle_R": 0.045
}

var mat_hit := false
var _points: Dictionary = {}
var _previous: Dictionary = {}
var _inverse_mass: Dictionary = {}
var _constraints: Array[Dictionary] = []
var _hinge_limits: Array[Dictionary] = []
var _foot_anchors: Dictionary = {}
var _floor_contacts: Dictionary = {}
var _reference_front := Vector3.FORWARD
var _reference_right := Vector3.RIGHT
var _elapsed := 0.0
var _step_remainder := 0.0
var _sleep_time := 0.0
var _active := false

func begin(body, local_impulse: Vector3) -> void:
	mat_hit = false
	_points.clear()
	_previous.clear()
	_inverse_mass.clear()
	_constraints.clear()
	_hinge_limits.clear()
	_foot_anchors.clear()
	_floor_contacts.clear()
	_elapsed = 0.0
	_step_remainder = 0.0
	_sleep_time = 0.0
	_active = true
	_reference_front = (body.chest.basis * Vector3.FORWARD).normalized()
	_reference_right = (body.chest.basis * Vector3.RIGHT).normalized()

	# Capture one continuous snapshot of the current guard/strike pose.
	_points["pelvis"] = body.hips.position
	_points["shoulders"] = body.chest.transform * Vector3(0.0, 0.488, 0.0)
	_points["head"] = body.head.position
	for i in 2:
		var side := float(i * 2 - 1)
		var suffix := "L" if side < 0.0 else "R"
		_points["shoulder_" + suffix] = body.chest.transform * Vector3(0.194 * side, 0.488, 0.0)
		_points["elbow_" + suffix] = body.arms[i][1].position
		_points["wrist_" + suffix] = body.arms[i][2].position
		_points["hip_" + suffix] = body.hips.transform * Vector3(0.098 * side, 0.0, 0.0)
		_points["knee_" + suffix] = body.legs[i][1].position
		_points["ankle_" + suffix] = body.legs[i][2].position

	# Inverse masses let the heavier trunk resist limb forces while hands and head react.
	_inverse_mass = {
		"pelvis": 0.58, "shoulders": 0.78, "head": 1.05,
		"shoulder_L": 0.92, "shoulder_R": 0.92,
		"elbow_L": 1.28, "elbow_R": 1.28,
		"wrist_L": 1.72, "wrist_R": 1.72,
		"hip_L": 0.74, "hip_R": 0.74,
		"knee_L": 1.12, "knee_R": 1.12,
		"ankle_L": 1.36, "ankle_R": 1.36
	}
	for key in _points:
		_previous[key] = _points[key]

	# Structural links preserve the articulated chains; soft diagonals brace the torso.
	_add_distance("pelvis", "shoulders", 0.96)
	_add_distance("shoulders", "head", 0.94)
	_add_distance("shoulder_L", "shoulders", 0.88)
	_add_distance("shoulder_R", "shoulders", 0.88)
	_add_distance("shoulder_L", "shoulder_R", 0.94)
	_add_distance("pelvis", "hip_L", 0.94)
	_add_distance("pelvis", "hip_R", 0.94)
	_add_distance("hip_L", "hip_R", 0.94)
	_add_distance("shoulder_L", "hip_R", 0.30)
	_add_distance("shoulder_R", "hip_L", 0.30)
	_add_distance("shoulder_L", "head", 0.42)
	_add_distance("shoulder_R", "head", 0.42)
	_add_distance("shoulder_L", "hip_L", 0.54)
	_add_distance("shoulder_R", "hip_R", 0.54)
	_add_distance("pelvis","head",0.30)
	for suffix in ["L", "R"]:
		_add_distance("shoulder_" + suffix, "elbow_" + suffix, 0.98)
		_add_distance("elbow_" + suffix, "wrist_" + suffix, 0.98)
		_add_distance("hip_" + suffix, "knee_" + suffix, 0.98)
		_add_distance("knee_" + suffix, "ankle_" + suffix, 0.98)
		_add_hinge_limit("shoulder_" + suffix, "wrist_" + suffix, 0.315, 0.269)
		_add_hinge_limit("hip_" + suffix, "ankle_" + suffix, 0.442, 0.410)

	var impulse := local_impulse
	if impulse.length_squared() < 0.01:
		impulse = Vector3(0.0, 0.0, 1.0)
	var input_speed := clampf(impulse.length(), 1.8, 4.2)
	impulse = impulse.normalized() * input_speed
	for key in _points:
		var mass_factor := _impact_weight(key)
		var velocity := impulse * mass_factor
		var outward=_reference_right*(-1.0 if key.ends_with("_L") else 1.0)
		if key.begins_with("wrist"):
			velocity+=outward*(1.15 if local_impulse.x*outward.x>0 else .78)
		elif key.begins_with("elbow"):
			velocity+=outward*.70
		if key in ["shoulders", "head", "shoulder_L", "shoulder_R"]:
			velocity += Vector3.UP * minf(0.22, input_speed * 0.045)
		_previous[key] = _points[key] - velocity * FIXED_STEP

	# Feet close to the floor brace the first part of the fall, then release independently.
	var pelvis: Vector3 = _points["pelvis"]
	var impulse_dir := impulse.normalized()
	for i in 2:
		var side := float(i * 2 - 1)
		var suffix := "L" if side < 0.0 else "R"
		var ankle_key := "ankle_" + suffix
		var ankle_world: Vector3 = body.to_global(_points[ankle_key])
		if ankle_world.y > 0.18:
			continue
		var leg_axis: Vector3 = (_points[ankle_key] - pelvis).normalized()
		var strain := absf(impulse_dir.dot(leg_axis))
		var release_at := 0.12 + (1.0 - strain) * 0.045 + float(i) * 0.012
		_foot_anchors[ankle_key] = {"world": ankle_world, "release": release_at}
	_apply_pose(body)

func step(body, dt: float) -> void:
	if not _active or _points.is_empty() or dt <= 0.0:
		return
	_step_remainder += minf(dt, 0.05)
	var iterations := 0
	while _step_remainder >= FIXED_STEP and iterations < 6:
		_simulate_substep(body, FIXED_STEP)
		_step_remainder -= FIXED_STEP
		iterations += 1
	_apply_pose(body)
	if mat_hit and _average_speed() < 0.018:
		_sleep_time += dt
		if _sleep_time >= 0.72:
			_active = false
	else:
		_sleep_time = 0.0

func _simulate_substep(body, dt: float) -> void:
	_elapsed += dt
	_floor_contacts.clear()
	var local_gravity: Vector3 = body.global_basis.inverse() * GRAVITY
	for key in _points:
		var current: Vector3 = _points[key]
		var velocity: Vector3 = (current - _previous[key]) * VERLET_DAMPING
		_previous[key] = current
		_points[key] = current + velocity + local_gravity * dt * dt

	for _pass in SOLVE_PASSES:
		for constraint in _constraints:
			_solve_distance(constraint)
		for limit in _hinge_limits:
			_solve_hinge_limit(limit)
		_apply_anti_fold_restraints()
		_apply_bend_preferences()
		_separate_limbs()
		_apply_foot_anchors(body)
		for key in _points:
			_project_floor(body, key)
	_project_floor_all(body)
	_project_velocities(body, dt)

func _add_distance(a: String, b: String, stiffness: float) -> void:
	_constraints.append({
		"a": a,
		"b": b,
		"length": _points[a].distance_to(_points[b]),
		"stiffness": stiffness
	})

func _add_hinge_limit(a: String, b: String, first_length: float, second_length: float) -> void:
	var min_distance := sqrt(maxf(0.001, first_length * first_length + second_length * second_length + 2.0 * first_length * second_length * cos(deg_to_rad(145.0))))
	_hinge_limits.append({
		"a": a,
		"b": b,
		"min": min_distance,
		"max": first_length + second_length - 0.002,
		"stiffness": 0.86
	})

func _solve_distance(constraint: Dictionary) -> void:
	var a: String = constraint["a"]
	var b: String = constraint["b"]
	var delta: Vector3 = _points[b] - _points[a]
	var distance := delta.length()
	if distance < 0.00001:
		return
	var total_mass := float(_inverse_mass[a]) + float(_inverse_mass[b])
	if total_mass <= 0.0:
		return
	var error := (distance - float(constraint["length"])) / distance
	var correction := delta * error * float(constraint["stiffness"])
	_points[a] += correction * (float(_inverse_mass[a]) / total_mass)
	_points[b] -= correction * (float(_inverse_mass[b]) / total_mass)

func _solve_hinge_limit(limit: Dictionary) -> void:
	var a: String = limit["a"]
	var b: String = limit["b"]
	var delta: Vector3 = _points[b] - _points[a]
	var distance := delta.length()
	if distance < 0.00001:
		return
	var target := distance
	if distance < float(limit["min"]):
		target = float(limit["min"])
	elif distance > float(limit["max"]):
		target = float(limit["max"])
	else:
		return
	var total_mass := float(_inverse_mass[a]) + float(_inverse_mass[b])
	if total_mass <= 0.0:
		return
	var correction := delta * ((distance - target) / distance) * float(limit["stiffness"])
	_points[a] += correction * (float(_inverse_mass[a]) / total_mass)
	_points[b] -= correction * (float(_inverse_mass[b]) / total_mass)

func _apply_bend_preferences() -> void:
	var torso_axis: Vector3 = (_points["shoulders"] - _points["pelvis"]).normalized()
	if torso_axis.length_squared() < 0.5:
		torso_axis = Vector3.UP
	var right: Vector3 = (_points["shoulder_R"] - _points["shoulder_L"]).slide(torso_axis).normalized()
	if right.length_squared() < 0.5:
		right = _reference_right.slide(torso_axis).normalized()
	if right.length_squared() < 0.5:
		right = Vector3.UP.slide(torso_axis).normalized()
	var front := torso_axis.cross(right).normalized()
	for suffix in ["L", "R"]:
		var knee_key: String = "knee_" + suffix
		var knee_mid: Vector3 = (_points["hip_" + suffix] + _points["ankle_" + suffix]) * 0.5
		var knee_bend: Vector3 = _points[knee_key] - knee_mid
		var knee_forward := knee_bend.dot(front)
		if knee_forward < 0.015:
			_points[knee_key] += front * minf(0.035, (0.015 - knee_forward) * 0.28)
		var elbow_key: String = "elbow_" + suffix
		var elbow_mid: Vector3 = (_points["shoulder_" + suffix] + _points["wrist_" + suffix]) * 0.5
		var elbow_bend: Vector3 = _points[elbow_key] - elbow_mid
		var elbow_forward := elbow_bend.dot(front)
		if elbow_forward < -0.005:
			_points[elbow_key] += front * minf(0.025, (-0.005 - elbow_forward) * 0.20)

func _separate_limbs():
	# Keep the two chains in their anatomical half-spaces. Use the horizontal
	# projection on the mat so a side fall can still settle under gravity.
	var axis: Vector3=(_points["shoulder_R"]-_points["shoulder_L"]).normalized()
	var flat=axis.slide(Vector3.UP)
	if flat.length_squared()<.12:
		flat=_reference_right.slide(Vector3.UP)
	flat=flat.normalized()
	if flat.dot(_reference_right)<0:
		flat=-flat
	var relax=smoothstep(.04,.48,_elapsed)
	var pelvis: Vector3=_points["pelvis"]
	var chest: Vector3=_points["shoulders"]
	for suffix in ["L","R"]:
		var side=flat*(-1 if suffix=="L" else 1)
		var near=side.dot(_reference_front)>0
		for joint in ["elbow","wrist","knee","ankle"]:
			var k=joint+"_"+suffix
			var arm=joint=="elbow" or joint=="wrist"
			var anchor=chest if arm else pelvis
			var spread=.135 if joint=="knee" else .18
			if arm:
				spread=(.29 if near else .33) if joint=="elbow" else (.31 if near else .44)
			var deficit=spread*relax-side.dot(_points[k]-anchor)
			if deficit>0:
				_points[k]+=side*minf(.005,deficit*.16)
			if arm:
				var closest=Geometry3D.get_closest_point_to_segment(_points[k],pelvis,chest)
				var delta: Vector3=_points[k]-closest
				if delta.length()<.22:
					_points[k]+=(delta+side*.04).normalized()*minf(.008,(.22-delta.length())*.5)
			else:
				# Limit folding a shin back through the thigh as the hips settle.
				var away: Vector3=(pelvis-chest).normalized()
				var ahead=away.dot(_points[k]-pelvis)
				var distance=.29 if joint=="knee" else .56
				if ahead<distance*relax:
					_points[k]+=away*minf(.004,(distance*relax-ahead)*.12)

func _apply_anti_fold_restraints() -> void:
	var trunk: Vector3 = _points["shoulders"] - _points["pelvis"]
	if trunk.length_squared() < 0.0001:
		return
	var axis := trunk.normalized()
	var neck: Vector3 = _points["head"] - _points["shoulders"]
	var neck_projection := neck.dot(axis)
	if neck_projection < 0.025:
		var correction := axis * (0.025 - neck_projection) * 0.36
		var total_mass := float(_inverse_mass["head"]) + float(_inverse_mass["shoulders"])
		_points["head"] += correction * (float(_inverse_mass["head"]) / total_mass)
		_points["shoulders"] -= correction * (float(_inverse_mass["shoulders"]) / total_mass)

func _apply_foot_anchors(body) -> void:
	var expired: Array[String] = []
	for key in _foot_anchors:
		var anchor: Dictionary = _foot_anchors[key]
		var age := _elapsed - float(anchor["release"])
		var weight := 1.0 if age <= 0.0 else clampf(1.0 - age / FOOT_RELEASE_FADE, 0.0, 1.0)
		if weight <= 0.0:
			expired.append(key)
			continue
		var target: Vector3 = body.to_local(anchor["world"])
		var correction: Vector3 = (target - _points[key]) * weight * 0.82
		_points[key] += correction
	for key in expired:
		_foot_anchors.erase(key)

func _project_floor_all(body) -> void:
	for key in _points:
		_project_floor(body, key)

func _project_floor(body, key: String) -> void:
	var world: Vector3 = body.to_global(_points[key])
	var radius := float(MAT_RADIUSES.get(key, 0.045))
	if world.length_squared()>14.5:
		for i in 8:
			var normal=Vector3.RIGHT.rotated(Vector3.UP,i*PI/4)
			world-=normal*maxf(0,world.dot(normal)-(4.15-radius))
		_points[key]=body.to_local(world)
	if world.y > radius:
		return
	_floor_contacts[key] = true
	if key in ["pelvis", "shoulders", "shoulder_L", "shoulder_R"]:
		mat_hit = true
	world.y = radius
	_points[key] = body.to_local(world)

func _project_velocities(body, dt: float) -> void:
	var velocities: Dictionary = {}
	for key in _points:
		velocities[key] = (_points[key] - _previous[key]) / dt
	# Remove only the radial velocity that would violate a solved distance constraint.
	for constraint in _constraints:
		_project_constraint_velocity(constraint, velocities)
	for limit in _hinge_limits:
		_project_hinge_velocity(limit, velocities)
	for key in _points:
		var velocity: Vector3 = velocities[key]
		if _foot_anchors.has(key):
			var anchor: Dictionary = _foot_anchors[key]
			var age := _elapsed - float(anchor["release"])
			var anchor_weight := 1.0 if age <= 0.0 else clampf(1.0 - age / FOOT_RELEASE_FADE, 0.0, 1.0)
			velocity *= 1.0 - anchor_weight * 0.92
		if _floor_contacts.has(key):
			var world_velocity: Vector3 = body.global_basis * velocity
			var vertical := world_velocity.dot(Vector3.UP)
			if vertical < 0.0:
				world_velocity -= Vector3.UP * vertical
			var horizontal := world_velocity - Vector3.UP * world_velocity.dot(Vector3.UP)
			world_velocity -= horizontal * (1.0 - exp(-10.0 * dt))
			velocity = body.global_basis.inverse() * world_velocity
		_previous[key] = _points[key] - velocity * dt

func _project_constraint_velocity(constraint: Dictionary, velocities: Dictionary) -> void:
	var a: String = constraint["a"]
	var b: String = constraint["b"]
	var delta: Vector3 = _points[b] - _points[a]
	if delta.length_squared() < 0.000001:
		return
	var normal := delta.normalized()
	var relative: Vector3 = velocities[b] - velocities[a]
	var radial := relative.dot(normal)
	var total_mass := float(_inverse_mass[a]) + float(_inverse_mass[b])
	if total_mass <= 0.0:
		return
	var projection_strength := float(constraint.get("stiffness", 1.0))
	velocities[a] += normal * radial * (float(_inverse_mass[a]) / total_mass) * projection_strength
	velocities[b] -= normal * radial * (float(_inverse_mass[b]) / total_mass) * projection_strength

func _project_hinge_velocity(limit: Dictionary, velocities: Dictionary) -> void:
	var a: String = limit["a"]
	var b: String = limit["b"]
	var delta: Vector3 = _points[b] - _points[a]
	var distance := delta.length()
	if distance < 0.00001:
		return
	var radial: float = (velocities[b] - velocities[a]).dot(delta / distance)
	var min_hit := distance <= float(limit["min"]) + 0.002 and radial < 0.0
	var max_hit := distance >= float(limit["max"]) - 0.002 and radial > 0.0
	if min_hit or max_hit:
		_project_constraint_velocity(limit, velocities)

func _impact_weight(key: String) -> float:
	match key:
		"pelvis": return 0.28
		"shoulders": return 0.92
		"head": return 1.02
		"shoulder_L", "shoulder_R": return 0.92
		"elbow_L", "elbow_R": return 0.72
		"wrist_L", "wrist_R": return 0.54
		"hip_L", "hip_R": return 0.28
		"knee_L", "knee_R": return 0.24
		"ankle_L", "ankle_R": return 0.16
	return 0.5

func _average_speed() -> float:
	var speed := 0.0
	for key in _points:
		speed += (_points[key] - _previous[key]).length() / FIXED_STEP
	return speed / maxf(1.0, float(_points.size()))

func _apply_pose(body) -> void:
	var torso_axis: Vector3 = (_points["shoulders"] - _points["pelvis"]).normalized()
	if torso_axis.length_squared() < 0.5:
		torso_axis = Vector3.UP
	var right: Vector3 = (_points["shoulder_R"] - _points["shoulder_L"]).slide(torso_axis).normalized()
	if right.length_squared() < 0.5:
		right = _reference_right.slide(torso_axis).normalized()
	if right.length_squared() < 0.5:
		right = Vector3.UP.slide(torso_axis).normalized()
	var front := torso_axis.cross(right).normalized()
	var back := right.cross(torso_axis).normalized()
	var torso_basis := Basis(right, torso_axis, back)
	var torso_rotation := torso_basis.get_rotation_quaternion()
	var pelvis: Vector3 = _points["pelvis"]
	body.hips.position = pelvis
	body.hips.basis = torso_basis
	body.chest.position = pelvis + torso_axis * 0.045
	body.chest.basis = torso_basis
	body.head.position = _points["head"]
	body.head.quaternion = torso_rotation

	for i in 2:
		var side := float(i * 2 - 1)
		var suffix := "L" if side < 0.0 else "R"
		var shoulder: Vector3 = _points["shoulder_" + suffix]
		var elbow: Vector3 = _points["elbow_" + suffix]
		var wrist: Vector3 = _points["wrist_" + suffix]
		var arm = body.arms[i]
		var arm_bend := elbow - (shoulder + wrist) * 0.5
		arm[0].position = shoulder
		arm[0].basis = _segment_basis(shoulder, elbow, arm_bend, false)
		arm[1].position = elbow
		arm[1].basis = _segment_basis(elbow, wrist, arm_bend, false)
		arm[2].position = wrist
		arm[2].basis = arm[1].basis * Basis(Vector3.UP, side * 0.8)

		var hip: Vector3 = _points["hip_" + suffix]
		var knee: Vector3 = _points["knee_" + suffix]
		var ankle: Vector3 = _points["ankle_" + suffix]
		var leg = body.legs[i]
		var leg_bend := knee - (hip + ankle) * 0.5
		leg[0].position = hip
		leg[0].basis = _segment_basis(hip, knee, leg_bend, true)
		leg[1].position = knee
		leg[1].basis = _segment_basis(knee, ankle, leg_bend, true)
		leg[2].position = ankle
		var up_local: Vector3 = body.global_basis.inverse() * Vector3.UP
		# Roll the toes off the canvas with the shin as the legs settle.
		var shin: Vector3 = (ankle-knee).normalized()
		var relax := smoothstep(.08,.72,_elapsed)*smoothstep(.2,.88,1.0-absf(shin.dot(up_local)))
		var forward := _reference_front.slide(up_local).normalized()
		var resting := (up_local*.8+right*side*.56+forward*.25).slide(shin).normalized()
		var toe := forward.lerp(resting,relax)
		toe+=up_local*maxf(0,-toe.dot(up_local))
		toe=toe.normalized()
		var heel := up_local.lerp(-shin,relax)
		var foot_right := toe.cross(heel).normalized()
		if foot_right.length_squared()>.9:
			leg[2].basis = Basis(foot_right, toe, foot_right.cross(toe))

	body.hand_pos = (_points["wrist_L"] + _points["wrist_R"]) * 0.5
	body.kick_pos = (_points["ankle_L"] + _points["ankle_R"]) * 0.5
	body.striking_point = body.hand_pos
	body.lower.follow(body)

func _segment_basis(start: Vector3, finish: Vector3, bend: Vector3, is_leg: bool) -> Basis:
	var axis := finish - start
	if axis.length_squared() < 0.000001:
		return Basis.IDENTITY
	axis = axis.normalized()
	var roll := bend.slide(axis)
	if roll.length_squared() < 0.0001:
		roll = _reference_front.slide(axis)
	if roll.length_squared() < 0.0001:
		roll = Vector3.UP.slide(axis)
	roll = roll.normalized()
	var hinge := axis.cross(roll).normalized() * (1.0 if is_leg else -1.0)
	return Basis(hinge, axis, hinge.cross(axis).normalized())
