extends Node
# Opt-in launcher smoke test, through the same window and input queue as a bout.
var arena
var checks := []
var failed := false
var output = "res://board/" if OS.has_feature("editor") else "user://playtest/"

func key(code,down=true):
	var e=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	e.shift_pressed=down if code==KEY_SHIFT else Input.is_key_pressed(KEY_SHIFT)
	Input.parse_input_event(e)

func tap(code):
	key(code)
	key(code,false)
	Input.flush_buffered_events()

func wait_ticks(n):
	for i in n:
		await get_tree().physics_frame

func capture(label):
	await RenderingServer.frame_post_draw
	var pixels=get_viewport().get_texture().get_image()
	check(label+" capture", pixels.save_png(output+label+".png")==OK)

func check(label,passed):
	checks.append(label+" "+("PASS" if passed else "FAIL"))
	failed=failed or not passed

func _ready():
	arena=get_parent()
	run.call_deferred()

func run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	check("build ID", arena.hud.build_tag.text.contains(" · "))
	check("broadcast font", arena.hud.scorebug.face.get_font_name()=="Chakra Petch")
	check("crowd takes", arena.audio.takes.size()==4)
	check("impact clips", not arena.audio._variants.get("punch",[]).is_empty())
	await capture("boot")
	if arena.banner!="": tap(KEY_ENTER)
	await wait_ticks(4)
	check("start",arena.banner=="")
	arena.brain.rng.seed=123
	var start=arena.player.position
	var t=Time.get_ticks_msec()
	# Deliver both edges on the intended physics tick, even when a
	# slow render frame batches several ticks together.
	key(KEY_D)
	Input.flush_buffered_events()
	await wait_ticks(17)
	key(KEY_D,false)
	Input.flush_buffered_events()
	await wait_ticks(7)
	var dist=arena.player.position.distance_to(start)
	check("move %.3f m in %d ms, end speed %.3f m/s"%[dist,Time.get_ticks_msec()-t,arena.player.travel.length()],dist>.4 and arena.player.travel.length()<.05)
	await capture("play")
	tap(KEY_F3)
	tap(KEY_F)
	await wait_ticks(17)
	check("kick",arena.player.attack==5)
	tap(KEY_F5)
	await wait_ticks(3)
	var before=arena.sim_tick
	await wait_ticks(4)
	check("freeze",arena.frozen and arena.sim_tick==before)
	tap(KEY_F6)
	await wait_ticks(4)
	check("step",arena.sim_tick==before+1)
	await capture("debug")
	tap(KEY_F5)
	tap(KEY_F4)
	await wait_ticks(4)
	before=arena.sim_tick
	await wait_ticks(20)
	check("quarter speed",arena.sim_tick==before+5)
	tap(KEY_F3)
	await wait_ticks(50)
	check("recovery",arena.player.attack<0 and not arena.slow and not arena.frozen)
	await capture("exchange")
	arena.corners()
	key(KEY_SHIFT)
	Input.flush_buffered_events()
	await wait_ticks(3)
	check("Shift guard",arena.player.guard and Input.is_key_pressed(KEY_SHIFT))
	tap(KEY_F)
	await wait_ticks(4)
	check("Shift + F head kick (attack %d)" % arena.player.attack,arena.player.attack==arena.Fighter.HEAD_KICK and not arena.player.guard)
	key(KEY_SHIFT,false)
	Input.flush_buffered_events()
	arena.corners()
	arena.cpu.position=arena.player.position+Vector3.RIGHT*1.3
	arena.cpu.energy=12
	arena.face_opponent(1)
	tap(KEY_T)
	await wait_ticks(28)
	var g=arena.ground
	check("double leg entry",g.state==g.SHOT and g.top==1 and arena.player.body.hips.position.y<.59)
	await capture("penetration")
	await wait_ticks(49)
	var bottom=arena.cpu.body
	check("ground guard",g.state==g.DOWN and bottom.head.position.y<.21 and bottom.chest.to_local(bottom.head.global_position).y>.68)
	await capture("guard")
	await wait_ticks(277)
	check("CPU transition cue",g.attempt==-1 and g.window>=1.5)
	await capture("counter")
	tap(KEY_A if g.direction==KEY_W else KEY_W)
	await wait_ticks(49)
	tap(g.direction)
	check("retry counter",g.attempt==0 and g.initiative>0 and g.stage==g.GUARD)
	await wait_ticks(12)
	g.cpu_wait=20
	tap(KEY_S)
	await wait_ticks(95)
	check("voluntary stand-up",not g.active())
	arena.corners()
	arena.cpu.position=arena.player.position+Vector3.RIGHT*1.3
	arena.cpu.energy=12
	arena.face_opponent(1)
	tap(KEY_T)
	await wait_ticks(80)
	for pos in [g.SIDE,g.BACK]:
		g.cpu_wait=20
		arena.cpu.energy=0
		tap(KEY_A)
		await wait_ticks(111)
		check("transition to "+g.POSITIONS[pos],g.stage==pos and g.top==1 and g.moving<=0)
	g.cpu_wait=20
	tap(KEY_G)
	check("rear naked choke entry",g.sub==1 and g.stage==g.BACK)
	for code in [KEY_A,KEY_W,KEY_D]:
		await wait_ticks(26)
		if code==KEY_D: await capture("rnc")
		tap(code)
	await wait_ticks(36)
	check("submission finish",arena.ended and g.winner==1 and g.finish_hold=="REAR NAKED CHOKE")
	var file=FileAccess.open(output+"playtest.log",FileAccess.WRITE)
	file.store_line("\n".join(checks))
	file.close()
	get_tree().quit(1 if failed else 0)
