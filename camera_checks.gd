extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	physics_interpolation=false
	var a=load("res://Arena.tscn").instantiate()
	root.add_child(a)
	a.set_physics_process(false)
	a.banner=""
	a.corners()
	var cam=a.camera
	var failures=0
	var size=root.get_visible_rect().size
	for hz in [30,60,120]:
		for scale in [.9,1.,1.13]:
			for tick in range(8*hz):
				var t=float(tick)/hz
				var arm=Vector3.RIGHT.rotated(Vector3.UP,t*.8)*(.65+1.25*abs(sin(t)))
				var center=Vector3(0,0,1.3*sin(t*.71))
				a.player.position=center-arm
				a.cpu.position=center+arm
				for f in [a.player,a.cpu]: f.standing_scale=scale
				a.frame(1. if tick==0 else 1./hz)
				for f in [a.player,a.cpu]:
					for h in [0.,1.8*scale]:
						var pt=f.position+Vector3.UP*h
						var uv=cam.unproject_position(pt)/size
						if uv.x<.04 or uv.x>.96 or uv.y<.08 or uv.y>.94 or cam.is_position_behind(pt):
							failures+=1
	print("Camera sweep 5040 frames, framing failures ",failures)
	for f in [a.player,a.cpu]: f.standing_scale=1.
	a.corners()
	a.player.position=Vector3.LEFT*.55
	a.cpu.position=Vector3.RIGHT*.55
	a.face_opponent(1)
	a.frame(1)
	a.ground.shoot(a,1)
	var pitch=cam.rotation.x
	for tick in 95:
		a._physics_process(1./60)
		if abs(cam.rotation.x-pitch)>.09: failures+=1
		pitch=cam.rotation.x
		if tick in [30,90] and DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://dist/shot%d.png"%tick)
	print("Takedown pitch ",rad_to_deg(pitch)," failures ",failures)
	if pitch>-.55: failures+=1
	a.queue_free()
	for n in 8: await process_frame
	quit(int(failures>0))
