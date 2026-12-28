extends SceneTree
func _initialize():
	run.call_deferred()

var capture_build = ""
func capture(label):
	if DisplayServer.get_name()!="headless":
		for i in 2:
			await RenderingServer.frame_post_draw
		preload("res://capture_frame.gd").save(root.get_texture().get_image(),label,capture_build)

func run():
	physics_interpolation=false
	var scene = load("res://Arena.tscn").instantiate()
	root.add_child(scene)
	capture_build = scene.hud.build_tag.text
	scene.set_physics_process(false)
	var f=scene.player
	var b=f.body
	scene.hud.visible=false
	scene.cpu.visible=false
	scene.venue.track(Vector3(0,0,6))
	await process_frame
	var cam=scene.camera
	for view in ["front","side","portrait"]:
		var eye=Vector3(0,1.05,-3.3) if view=="front" else Vector3(3.3,1.05,0)
		var focus=Vector3.UP*.94
		if view=="portrait":
			eye=Vector3(.58,1.77,-.72)
			focus=Vector3(0,1.57,-.15)
		cam.position=f.to_global(eye)
		cam.look_at(f.to_global(focus))
		await capture(view)
	scene.hud.visible=true
	scene.cpu.visible=true
	scene.banner=""
	scene.player.position.x=-.55
	scene.cpu.position.x=.55
	scene.frame(1)
	if DisplayServer.get_name()!="headless":
		await kick_sheet(scene)
	var fail=false
	var rest=b.arms[0][2].position
	for id in f.MOVES.size():
		f.opponent_distance=1.1
		f.energy=100
		f.start(id)
		for j in 121:
			f.elapsed=j*f.MOVES[id][1]/120
			f.pose(0,0)
			if not b.striking_point.is_finite() or b.max_error>.0001:
				fail=true
			if id>=4 and b.legs[1-f.limb_index(id)][2].position.y>.101:
				fail=true
		f.elapsed=f.MOVES[id][3]
		f.pose(0,0)
		print("Contact ",id,": ",b.striking_point)
		await capture("strike"+str(id))
		f.attack=-1
		f.pose(0,0)
		if b.arms[0][2].position.distance_to(rest)>.0001:
			fail=true
	print("Pose errors: ",fail," maximum bone error ",b.max_error)
	scene.queue_free()
	for j in 6:
		await process_frame
	quit(1 if fail else 0)

func kick_sheet(scene):
	var f=scene.player
	var camera=scene.camera
	var sheet=Image.create(1200,675,false,Image.FORMAT_RGB8)
	var saved=camera.transform
	scene.hud.visible=false
	f.opponent_distance=1.1
	f.start(5)
	for row in 3:
		scene.cpu.visible=row==2
		if row==2:
			camera.transform=saved
		else:
			var eye=Vector3(0,1.05,-3.6) if row==0 else Vector3(3.6,1.05,-.3)
			camera.position=f.to_global(eye)
			camera.look_at(f.to_global(Vector3(0,.94,-.3)))
		var col=0
		for tick in [0,11,17,23,36,59]:
			f.elapsed=tick/60.0
			f.pose(0,0)
			await RenderingServer.frame_post_draw
			var pic=root.get_texture().get_image().get_region(Rect2i(320,0,640,720))
			pic.resize(200,225,Image.INTERPOLATE_LANCZOS)
			pic.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(pic,Rect2i(0,0,200,225),Vector2i(col*200,row*225))
			col+=1
	sheet.save_png("res://board/roundhouse.png")
	scene.hud.visible=true
	f.reset_exchange()
	f.pose(0,0)
