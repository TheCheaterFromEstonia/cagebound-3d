extends RefCounted

const PLAYER_COLOR := Color("65b7ff")
const CPU_COLOR := Color("ff696f")
const BONE_WIDTH := 2.0
const JOINT_RADIUS := 3.2
const FOOT_RADIUS := 4.0
const MIN_ALIGNMENT := .97

func draw(control: Control, arena, font: Font) -> void:
	if arena == null or arena.camera == null:
		return
	_draw_fighter(control, arena.camera, font, arena.player, PLAYER_COLOR, "PLAYER")
	_draw_fighter(control, arena.camera, font, arena.cpu, CPU_COLOR, "CPU")

func _draw_fighter(control: Control, camera: Camera3D, font: Font, fighter, accent: Color, label: String) -> void:
	if fighter == null or fighter.body == null:
		return
	var body = fighter.body
	var hips: Vector3 = body.hips.global_position
	var chest: Vector3 = body.chest.global_position
	var head: Vector3 = body.head.global_position
	var shoulder_mid: Vector3 = body.chest.to_global(Vector3(0.0, 0.488, 0.0))
	_draw_link(control, camera, hips, shoulder_mid, accent, BONE_WIDTH + 0.4)
	_draw_link(control, camera, chest, head, accent.lightened(0.16), BONE_WIDTH)
	_draw_link(control, camera, shoulder_mid, head, accent.lightened(0.25), BONE_WIDTH)
	_draw_joint(control, camera, hips, accent, JOINT_RADIUS + 0.7)
	_draw_joint(control, camera, chest, accent, JOINT_RADIUS)
	_draw_joint(control, camera, head, accent.lightened(0.22), JOINT_RADIUS + 1.0)
	_draw_tag(control, camera, font, chest + Vector3.UP * 0.10, label, accent)

	var planted_legs: Array[int] = [0, 1]
	if fighter.hp<=0:
		planted_legs.clear()
	elif fighter.attack >= 4:
		planted_legs = [1 - fighter.limb_index(fighter.attack)]
	elif body.swing_leg in [0, 1]:
		planted_legs.erase(int(body.swing_leg))
	for side_index in 2:
		var side := float(side_index * 2 - 1)
		var side_name := "L" if side < 0.0 else "R"
		var shoulder: Vector3 = body.chest.to_global(Vector3(0.194 * side, 0.488, 0.0))
		var elbow: Vector3 = body.arms[side_index][1].global_position
		var wrist: Vector3 = body.arms[side_index][2].global_position
		_draw_link(control, camera, shoulder, elbow, accent, BONE_WIDTH)
		_draw_link(control, camera, elbow, wrist, accent.lightened(0.12), BONE_WIDTH)
		_draw_joint(control, camera, shoulder, accent, JOINT_RADIUS)
		_draw_joint(control, camera, elbow, accent.lightened(0.18), JOINT_RADIUS + 0.5)
		_draw_joint(control, camera, wrist, accent, JOINT_RADIUS)
		_draw_bend_arrow(control, camera, elbow, _bend_offset(shoulder, elbow, wrist), accent.lightened(0.28))
		_draw_flexion(control, camera, font, elbow, shoulder, wrist, "EL " + side_name, accent.lightened(0.27))

		var hip: Vector3 = body.hips.to_global(Vector3(0.098 * side, 0.0, 0.0))
		var knee: Vector3 = body.legs[side_index][1].global_position
		var ankle: Vector3 = body.legs[side_index][2].global_position
		var toe: Vector3 = body.legs[side_index][2].to_global(Vector3(0.0, 0.178, 0.0))
		var leg_color := accent.lightened(0.10) if side_index == 0 else accent.darkened(0.05)
		_draw_link(control, camera, hip, knee, leg_color, BONE_WIDTH + 0.25)
		_draw_link(control, camera, knee, ankle, leg_color.lightened(0.13), BONE_WIDTH)
		_draw_arrow(control, camera, ankle, toe, Color(0.90, 0.93, 1.0, 0.90), BONE_WIDTH + 0.6)
		_draw_joint(control, camera, hip, leg_color, JOINT_RADIUS)
		_draw_joint(control, camera, knee, leg_color.lightened(0.18), JOINT_RADIUS + 1.0)
		_draw_joint(control, camera, ankle, Color("e4e9f1"), JOINT_RADIUS)
		_draw_joint(control, camera, toe, Color("fff0bb"), FOOT_RADIUS)
		_draw_bend_arrow(control, camera, knee, _bend_offset(hip, knee, ankle), Color("ffe39a"))
		_draw_flexion(control, camera, font, knee, hip, ankle, "KNEE " + side_name, Color("fff0bb"))
		if side_index in planted_legs:
			_draw_planted_alignment(control, camera, font, hip, knee, ankle, toe, side_name)

func _bend_offset(start: Vector3, joint: Vector3, finish: Vector3) -> Vector3:
	var midpoint := (start + finish) * 0.5
	var bend := joint - midpoint
	if bend.length_squared() < 0.0004:
		return Vector3.ZERO
	return bend.normalized() * 0.16

func _draw_bend_arrow(control: Control, camera: Camera3D, joint: Vector3, bend: Vector3, color: Color) -> void:
	if bend.length_squared() < 0.0001:
		return
	_draw_arrow(control, camera, joint, joint + bend, color, 1.5)

func _draw_flexion(control: Control, camera: Camera3D, font: Font, joint: Vector3, start: Vector3, finish: Vector3, prefix: String, color: Color) -> void:
	var a := (start - joint).normalized()
	var b := (finish - joint).normalized()
	if a.length_squared() < 0.5 or b.length_squared() < 0.5:
		return
	var interior := rad_to_deg(acos(clampf(a.dot(b), -1.0, 1.0)))
	var flexion := 180.0 - interior
	_draw_label(control, camera, font, joint + Vector3.UP * 0.055, "%s  %.0f°" % [prefix, flexion], color, 10)

func _draw_planted_alignment(control, camera, font, hip: Vector3, knee: Vector3, ankle: Vector3, toe: Vector3, side_name: String):
	var axis=hip.direction_to(ankle)
	var toe_heading=(toe-ankle).slide(Vector3.UP).normalized()
	var expected=toe_heading.slide(axis).normalized()
	var actual=(knee-hip).slide(axis)
	if actual.length()<.04 or expected.dot(actual.normalized())<MIN_ALIGNMENT:
		_draw_arrow(control,camera,knee,knee+expected*.18,Color("ff535e"),2.0)
		_draw_label(control,camera,font,knee+Vector3.UP*.11,"CHECK KNEE "+side_name,Color("ff535e"),11)

func _draw_link(control: Control, camera: Camera3D, from: Vector3, to: Vector3, color: Color, width: float) -> void:
	if camera.is_position_behind(from) or camera.is_position_behind(to):
		return
	var a := camera.unproject_position(from)
	var b := camera.unproject_position(to)
	control.draw_line(a, b, color, width, true)

func _draw_arrow(control: Control, camera: Camera3D, from: Vector3, to: Vector3, color: Color, width: float) -> void:
	if camera.is_position_behind(from) or camera.is_position_behind(to):
		return
	var a := camera.unproject_position(from)
	var b := camera.unproject_position(to)
	var delta := b - a
	var length := delta.length()
	if length < 2.0:
		return
	control.draw_line(a, b, color, width, true)
	var direction := delta / length
	var normal := Vector2(-direction.y, direction.x)
	var head_size := clampf(length * 0.30, 4.0, 8.0)
	var base := b - direction * head_size
	control.draw_colored_polygon(PackedVector2Array([b, base + normal * head_size * 0.55, base - normal * head_size * 0.55]), color)

func _draw_joint(control: Control, camera: Camera3D, world: Vector3, color: Color, radius: float) -> void:
	if camera.is_position_behind(world):
		return
	var point := camera.unproject_position(world)
	if not _on_screen(control, point):
		return
	control.draw_circle(point, radius + 1.0, Color(0.025, 0.035, 0.05, 0.88))
	control.draw_circle(point, radius, color)
	control.draw_circle(point, 1.0, Color(1.0, 1.0, 1.0, 0.9))

func _draw_label(control: Control, camera: Camera3D, font: Font, world: Vector3, text: String, color: Color, font_size: int) -> void:
	if camera.is_position_behind(world):
		return
	var point := camera.unproject_position(world)
	if not _on_screen(control, point):
		return
	control.draw_string(font, point + Vector2(6.0, -4.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(0.02, 0.025, 0.035, 0.9))
	control.draw_string(font, point + Vector2(5.0, -5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)

func _draw_tag(control: Control, camera: Camera3D, font: Font, world: Vector3, text: String, color: Color) -> void:
	_draw_label(control, camera, font, world, "RIG  " + text, color.lightened(0.24), 11)

func _on_screen(control: Control, point: Vector2) -> bool:
	return point.x >= -4.0 and point.x <= control.size.x + 4.0 and point.y >= -4.0 and point.y <= control.size.y + 4.0


