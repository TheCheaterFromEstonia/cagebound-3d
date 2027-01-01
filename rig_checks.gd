extends SceneTree

const DT := 1.0 / 60.0
const IDLE_FRAMES := 60
const ATTACK_ORDER := [5, 6, 0, 1, 2, 3, 4]

var fighter
var previous_dirs: Dictionary = {}
var previous_rotations: Dictionary = {}
var previous_bends: Dictionary = {}
var frame_index := 0
var attack_name := "setup"
var report := {}
var bad_plants := 0
var worst_tracking := 1.0

var soles := [PackedVector3Array(),PackedVector3Array()]
var low := INF
var high := -INF

func check_legs() -> bool:
	var state := GLTFState.new()
	var doc := GLTFDocument.new()
	if doc.append_from_file("res://legs.glb",state)!=OK:
		return false
	var scene := doc.generate_scene(state)
	if scene==null:
		return false
	var rigs := scene.find_children("*","Skeleton3D",true,false)
	var valid: bool = rigs.size()==1 and rigs[0].get_bone_count()==6
	var lower = fighter.body.lower
	var legs = lower.get_node("legs")
	if legs.mesh.get_surface_count()!=2 or legs.get_surface_override_material(0)==legs.get_surface_override_material(1):
		valid = false
	for surface in legs.mesh.get_surface_count():
		valid = check_surface(legs,surface) and valid
	scene.free()
	print("Blender legs: ",valid," sole samples ",soles[0].size(),"/",soles[1].size())
	return valid and not soles[0].is_empty() and not soles[1].is_empty()

func check_surface(legs: MeshInstance3D,surface: int) -> bool:
	var valid := true
	var arrays = legs.mesh.surface_get_arrays(surface)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	for i in positions.size():
		var p := positions[i]
		var side := int(p.x>0)
		var total := 0.
		for j in 4:
			var k := i*4+j
			if weights[k]<=0: continue
			var index: int = legs.skin.get_bind_bone(joints[k])
			if index%2!=side and index>=8: valid=false
			if index<8 and int((index-4)/2)!=side: valid=false
			total+=weights[k]
		if absf(total-1.)>.001: valid=false
		if p.y<-.889:
			var bind := joints[i*4]
			if weights[i*4]<.999 or legs.skin.get_bind_bone(bind)!=8+side: valid=false
			soles[side].append(legs.skin.get_bind_pose(bind)*p)
	return valid

func sole_height(side: int) -> float:
	var pose: Transform3D = fighter.body.lower.get_bone_pose(8+side)
	var h := INF
	for p in soles[side]:
		h=minf(h,(pose*p).y)
	return h

func _initialize() -> void:
	call_deferred("_run")

func check_athlete() -> bool:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file("res://athlete.glb",state)!=OK:
		return false
	var scene := doc.generate_scene(state)
	if scene==null:
		return false
	var rigs := scene.find_children("*","Skeleton3D",true,false)
	var valid := rigs.size()==1
	if valid:
		var rig: Skeleton3D = rigs[0]
		valid = rig.get_bone_count()==15
		for bone in ["hips","spine","head","arm","forearm","hand","thigh","calf","foot"]:
			for suffix in ([""] if bone in ["hips","spine","head"] else [".L",".R"]):
				valid = valid and rig.find_bone(bone+suffix)>=0
	var pieces := scene.find_children("*","MeshInstance3D",true,false)
	valid = valid and pieces.size()==5
	print("Athlete rig and five upper body pieces: ",valid)
	scene.free()
	return valid

func _run() -> void:
	if not check_athlete():
		push_error("Unexpected athlete export")
		quit(1)
		return
	fighter = load("res://fighter.gd").new()
	root.add_child(fighter)
	fighter.build(true)
	if not check_legs():
		quit(1)
		return
	fighter.body.animate(fighter, DT, 0.0)
	var setup := _sample_pose()
	previous_dirs = setup.directions
	previous_rotations = setup.rotations
	previous_bends = setup.bends
	for attack_id in ATTACK_ORDER:
		attack_name = fighter.LABELS[attack_id]
		var attack_stats := _new_stats()
		if not fighter.start(attack_id):
			print("START FAILED %s energy=%.1f attack=%d" % [attack_name, fighter.energy, fighter.attack])
			continue
		var active_frames := int(ceil(fighter.MOVES[attack_id][1] / DT))
		for sample in range(active_frames + IDLE_FRAMES):
			fighter.tick(DT, false, false)
			fighter.body.animate(fighter, DT, 0.0)
			_sample_frame(attack_stats)
			frame_index += 1
		print(_format_stats(attack_stats))
	print("TOTAL frames=%d support_ankle_y=[%.3f, %.3f]m max_joint_error=%.3fm pole_inversions=%d" % [frame_index, report.get("support_min", 999.0), report.get("support_max", -999.0), report.get("joint_error", 0.0), report.get("inversions", 0)])
	print("Planted knee tracking: minimum dot %.4f, invalid samples %d" % [worst_tracking,bad_plants])
	print("Lowest sole vertex across both feet: ",low," to ",high," m")
	quit(1 if low<-.002 or high>.003 or bad_plants>0 or report.get("inversions",0)>0 or report.get("joint_error",0.0)>.0001 else 0)

func _new_stats() -> Dictionary:
	return {
		"bone_step": 0.0, "bone_where": "", "bone_frame": 0, "rot_step": 0.0, "rot_where": "", "rot_frame": 0,
		"joint_error": 0.0, "joint_where": "", "support_min": 999.0,
		"support_max": -999.0, "inversions": 0
	}

func _sample_frame(stats: Dictionary) -> void:
	var pose := _sample_pose()
	for dir_key in pose.directions:
		if previous_dirs.has(dir_key):
			var dir_step := rad_to_deg(acos(clampf(previous_dirs[dir_key].dot(pose.directions[dir_key]), -1.0, 1.0)))
			if dir_step > stats.bone_step:
				stats.bone_step = dir_step
				stats.bone_where = dir_key + ("/idle" if fighter.attack < 0 else "/active")
				stats.bone_frame = frame_index
	for rot_key in pose.rotations:
		if previous_rotations.has(rot_key):
			var rotation_step := rad_to_deg(previous_rotations[rot_key].angle_to(pose.rotations[rot_key]))
			if rotation_step > stats.rot_step:
				stats.rot_step = rotation_step
				stats.rot_where = rot_key + ("/idle" if fighter.attack < 0 else "/active")
				stats.rot_frame = frame_index
	for bend_key in pose.bends:
		if previous_bends.has(bend_key):
			var old_bend: Vector3 = previous_bends[bend_key]
			var new_bend: Vector3 = pose.bends[bend_key]
			if old_bend.length() > 0.025 and new_bend.length() > 0.025 and old_bend.dot(new_bend) < -0.015:
				stats.inversions += 1
				report["inversions"] = int(report.get("inversions", 0)) + 1
	for item in pose.lengths:
		if item.error > stats.joint_error:
			stats.joint_error = item.error
			stats.joint_where = item.name
		if item.error > float(report.get("joint_error", 0.0)):
			report["joint_error"] = item.error
	# The future support foot takes a setup step before the kick lifts.
	# Check both rendered soles so the grounded foot can change during setup.
	var grounded := minf(sole_height(0),sole_height(1))
	low=minf(low,grounded)
	high=maxf(high,grounded)
	var support_indices: Array[int] = [0, 1]
	if fighter.attack >= 4:
		support_indices = [1 - fighter.limb_index(fighter.attack)]
	for leg_index in support_indices:
		var limb=fighter.body.legs[leg_index]
		var height: float = limb[2].position.y
		var axis: Vector3 = limb[0].position.direction_to(limb[2].position)
		var toes: Vector3 = limb[2].basis.y.slide(Vector3.UP).normalized()
		var bend: Vector3 = (limb[1].position-limb[0].position).slide(axis)
		var alignment: float = bend.normalized().dot(toes.slide(axis).normalized())
		worst_tracking=minf(worst_tracking,alignment)
		if alignment<.97 or bend.length()<.04:
			bad_plants+=1
		stats.support_min = minf(stats.support_min, height)
		stats.support_max = maxf(stats.support_max, height)
		report["support_min"] = minf(float(report.get("support_min", 999.0)), height)
		report["support_max"] = maxf(float(report.get("support_max", -999.0)), height)
	previous_dirs = pose.directions
	previous_rotations = pose.rotations
	previous_bends = pose.bends
func _sample_pose() -> Dictionary:
	var body = fighter.body
	var directions := {}
	var rotations := {}
	var bends := {}
	var lengths: Array[Dictionary] = []
	rotations["hips"] = body.hips.quaternion
	rotations["chest"] = body.chest.quaternion
	rotations["head"] = body.head.quaternion
	for i in 2:
		var side := float(i * 2 - 1)
		var label := "L" if side < 0.0 else "R"
		var shoulder: Vector3 = body.arms[i][0].position
		var elbow: Vector3 = body.arms[i][1].position
		var wrist: Vector3 = body.arms[i][2].position
		var hip: Vector3 = body.hips.transform * Vector3(0.098 * side, 0.0, 0.0)
		var knee: Vector3 = body.legs[i][1].position
		var ankle: Vector3 = body.legs[i][2].position
		var arm_upper := "arm_%s_upper" % label
		var arm_lower := "arm_%s_forearm" % label
		var leg_upper := "leg_%s_thigh" % label
		var leg_lower := "leg_%s_calf" % label
		directions[arm_upper] = (elbow - shoulder).normalized()
		directions[arm_lower] = (wrist - elbow).normalized()
		directions[leg_upper] = (knee - hip).normalized()
		directions[leg_lower] = (ankle - knee).normalized()
		rotations[arm_upper] = body.arms[i][0].quaternion
		rotations[arm_lower] = body.arms[i][1].quaternion
		rotations["arm_%s_glove" % label] = body.arms[i][2].quaternion
		rotations[leg_upper] = body.legs[i][0].quaternion
		rotations[leg_lower] = body.legs[i][1].quaternion
		rotations["leg_%s_foot" % label] = body.legs[i][2].quaternion
		bends["elbow_%s" % label] = _bend_vector(shoulder, elbow, wrist)
		bends["knee_%s" % label] = _bend_vector(hip, knee, ankle)
		lengths.append(_length_error("%s upper arm" % label, shoulder, elbow, 0.315))
		lengths.append(_length_error("%s forearm" % label, elbow, wrist, 0.269))
		lengths.append(_length_error("%s thigh" % label, hip, knee, 0.442))
		lengths.append(_length_error("%s calf" % label, knee, ankle, 0.410))
	return {"directions": directions, "rotations": rotations, "bends": bends, "lengths": lengths}

func _bend_vector(start: Vector3, joint: Vector3, finish: Vector3) -> Vector3:
	return joint - (start + finish) * 0.5

func _length_error(label: String, a: Vector3, b: Vector3, expected: float) -> Dictionary:
	return {"name": label, "error": absf(a.distance_to(b) - expected)}

func _format_stats(stats: Dictionary) -> String:
	return "%s bone_step=%.1fdeg@%s#%d rotation_step=%.1fdeg@%s#%d max_joint_error=%.3fm@%s support_ankle_y=[%.3f,%.3f]m pole_inversions=%d" % [
		attack_name, stats.bone_step, stats.bone_where, stats.bone_frame, stats.rot_step, stats.rot_where, stats.rot_frame,
		stats.joint_error, stats.joint_where, stats.support_min, stats.support_max, stats.inversions
	]




