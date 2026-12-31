extends SceneTree
# Opt-in offscreen capture for comparing identical 60 Hz locomotion inputs.
# Godot -s tools/footwork_preview.gd -- before   (repeat with "after")
func _initialize():
	run.call_deferred()

func run():
	physics_interpolation=false
	seed(673)
	var scene=load("res://Arena.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.banner=""
	scene.hud.visible=false
	var f=scene.player
	var other=scene.cpu
	var cam=scene.camera
	var label=OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "preview"
	if label not in ["before","after","preview"]:
		quit(1)
		return
	var path="res://dist/gait-"+label
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	var sheet=Image.create(1440,810,false,Image.FORMAT_RGB8)
	await process_frame
	for row in 3:
		scene.corners()
		f.body.lower.shorts_material.albedo_color=Color("2e4675")
		other.body.lower.shorts_material.albedo_color=Color("eae8db")
		other.visible=row==2
		f.position=Vector3.LEFT*1.25
		other.position=Vector3.RIGHT*1.25
		f.breath=0.
		f.pose(0.,0.)
		other.pose(0.,0.)
		scene.angle=0
		scene.frame(1)
		for tick in 108:
			var dir=[Vector3.RIGHT,Vector3.BACK,Vector3(0.55,0,.84)][row]
			if tick>=53: dir=-dir
			if tick>=89: dir=Vector3.ZERO
			f.tick(1./60.,row==0)
			var start=f.position
			scene.advance(f,dir,1./60.)
			if row==2:
				scene.face_opponent(1./60.)
				scene.frame(1./60.)
				other.pose(1./60.,0.)
			else:
				var eye=Vector3(3.55,1.12,-.1) if row==0 else Vector3(0,1.12,-3.55)
				cam.position=f.to_global(eye)
				cam.look_at(f.to_global(Vector3(0,.92,-.10)))
				scene.venue.track(cam.position)
			f.pose(1./60.,start.distance_to(f.position)*60)
			if tick%2: continue
			await RenderingServer.frame_post_draw
			var pic=root.get_texture().get_image()
			var ticks=[6,12,18,24,30,36]
			if tick in ticks:
				var crop=pic.get_region(Rect2i(175 if row==2 else 320,0,640,720))
				crop.resize(240,270,Image.INTERPOLATE_LANCZOS)
				crop.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(crop,Rect2i(0,0,240,270),Vector2i(ticks.find(tick)*240,row*270))
			pic.resize(640,360,Image.INTERPOLATE_LANCZOS)
			pic.save_jpg(path+"/%03d.jpg"%[row*54+tick/2],.91)
	preload("res://capture_frame.gd").save(sheet,"footwork-"+label,scene.hud.build_tag.text)
	print("Locomotion ",label," ",scene.hud.build_tag.text)
	scene.queue_free()
	await create_timer(.24).timeout
	quit()
