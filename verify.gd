extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	physics_interpolation=false
	var scene = load("res://Arena.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	await process_frame
	if DisplayServer.get_name() != "headless":
		for i in 5:
			await RenderingServer.frame_post_draw
		preload("res://capture_frame.gd").save(root.get_texture().get_image(),"intro",scene.hud.build_tag.text)
	var key = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ENTER
	scene._input(key)
	scene.brain.rng.seed = 123
	scene.frame(1)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		preload("res://capture_frame.gd").save(root.get_texture().get_image(),"fight",scene.hud.build_tag.text)
	for i in 600:
		scene._physics_process(1.0/60)
	print("Player health after 10s: ",scene.player.hp)
	if scene.player.hp>=100:
		quit(1)
		return
	for i in 3:
		scene.seconds = .001
		scene._physics_process(.016)
		print(scene.banner)
		scene._input(key)
	scene.cpu.hp = 1
	scene.cpu.position = scene.player.position+Vector3.RIGHT
	scene.player.start(0)
	for i in 12:
		scene._physics_process(1.0/60)
	print(scene.banner)
	var ok=scene.ended and scene.cpu.hp<=0
	for i in 150:
		scene._physics_process(1.0/60)
	print("KO head height: ",scene.cpu.body.head.global_position.y)
	ok=ok and scene.cpu.body.head.global_position.y<.24
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		preload("res://capture_frame.gd").save(root.get_texture().get_image(),"ko",scene.hud.build_tag.text)
	scene._input(key)
	ok=ok and scene.cpu.hp==100 and scene.cpu.body.head.global_position.y>1.4 and scene.banner==""
	print("KO, floor and rematch: ",ok)
	print("Maximum joint length error: ",scene.player.body.max_error)
	scene.queue_free()
	for i in 6:
		await process_frame
	quit(0 if ok else 1)
