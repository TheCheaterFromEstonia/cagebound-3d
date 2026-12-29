extends SceneTree
# Deterministic paired captures. Run with a graphics driver offscreen.
func _initialize():
	run.call_deferred()

func run():
	physics_interpolation=false
	var scene=load("res://Arena.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.banner=""
	scene.hud.visible=false
	var f=scene.player
	var other=scene.cpu
	var camera=scene.camera
	await process_frame
	for action in ["transfer","replant","lead-hook","rear-hook"]:
		var kick=action=="replant"
		var hook=action.ends_with("hook")
		var sheet=Image.create(1440,810,false,Image.FORMAT_RGB8)
		scene.corners()
		scene.hud.visible=false
		f.body.lower.shorts_material.albedo_color=Color("202733")
		other.body.lower.shorts_material.albedo_color=Color("f7f5eb")
		f.position=Vector3.LEFT*.55
		other.position=Vector3.RIGHT*.55
		scene.face_opponent(1)
		scene.frame(1)
		var game_view=camera.transform
		f.opponent_distance=1.1
		f.pose(0,0)
		other.pose(0,0)
		f.start(2 if action=="lead-hook" else 3 if hook else 5 if kick else 0)
		var ticks=[10,16,21,26,34,41] if not kick else [8,17,23,29,36,47]
		if hook: ticks=[1,4,7,10,13,20]
		var col=0
		for tick in range(1, ticks[-1]+1):
			if not kick and f.attack in [0,1] and f.can_buffer(f.attack+1):
				f.request(f.attack+1)
			f.tick(1./60,kick and tick>20)
			f.pose(1./60,0)
			var event=f.sample_contact(other,1./60)
			f.stop_at_surface(other,event)
			if not event.is_empty(): f.landed=true
			if tick not in ticks: continue
			for row in 3:
				other.visible=row==2
				if row==2:
					camera.transform=game_view
				else:
					camera.position=f.to_global(Vector3(0,1.05,-3.4) if row==0 else Vector3(3.4,1.05,-.25))
					camera.look_at(f.to_global(Vector3(0,.92,-.22)))
				await RenderingServer.frame_post_draw
				var pic=root.get_texture().get_image().get_region(Rect2i(320,0,640,720))
				pic.resize(240,270,Image.INTERPOLATE_LANCZOS)
				pic.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(pic,Rect2i(0,0,240,270),Vector2i(col*240,row*270))
			col+=1
		var stage=action
		var label=OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "preview"
		print(stage, " ", label)
		preload("res://capture_frame.gd").save(sheet,stage+"-"+label,scene.hud.build_tag.text)
	scene.queue_free()
	for i in 6: await process_frame
	quit()
