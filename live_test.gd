extends Node
# Opt-in launcher smoke test, through the same window and input queue as a bout.
var arena
var checks := []
var failed := false

func key(code,down=true):
	var e=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)

func tap(code):
	key(code)
	key(code,false)

func wait_ticks(n):
	for i in n:
		await get_tree().physics_frame

func capture(label):
	await RenderingServer.frame_post_draw
	var pixels=get_viewport().get_texture().get_image()
	check(label+" capture", pixels.save_png("res://board/"+label+".png")==OK)

func check(label,passed):
	checks.append(label+" "+("PASS" if passed else "FAIL"))
	failed=failed or not passed

func _ready():
	arena=get_parent()
	run.call_deferred()

func run():
	await capture("boot")
	tap(KEY_ENTER)
	await wait_ticks(4)
	check("start",arena.banner=="")
	arena.brain.rng.seed=123
	var start=arena.player.position
	var t=Time.get_ticks_msec()
	key(KEY_D)
	await wait_ticks(17)
	key(KEY_D,false)
	await wait_ticks(7)
	var dist=arena.player.position.distance_to(start)
	check("move %.3f m in %d ms"%[dist,Time.get_ticks_msec()-t],dist>.4 and arena.player.travel.length()<.05)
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
	await wait_ticks(3)
	tap(KEY_F)
	await wait_ticks(4)
	check("Shift + F head kick",arena.player.attack==arena.Fighter.HEAD_KICK and not arena.player.guard)
	key(KEY_SHIFT,false)
	var file=FileAccess.open("res://board/playtest.log",FileAccess.WRITE)
	file.store_line("\n".join(checks))
	file.close()
	get_tree().quit(1 if failed else 0)
