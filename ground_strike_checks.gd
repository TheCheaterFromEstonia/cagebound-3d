extends SceneTree
var arena
var g
var failures=0

func _initialize():
	run.call_deferred()

func run():
	physics_interpolation=false
	arena=load("res://Arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	g=arena.ground
	for hz in [30,60,120]:
		var peak=Vector2.ZERO
		var worst=["",""]
		var misses=[]
		var count=0
		for pos in 6:
			for side in [1,-1]:
				if side<0 and pos>=g.TURTLE: continue
				for posture in [false,true]:
					if posture and pos>=g.TURTLE: continue
					for heavy in [false,true]:
						arena.corners()
						g.top=side
						g.stage=pos
						g.heading=Basis.IDENTITY
						g.anchor=Vector3.ZERO
						g.state=g.DOWN
						g.save_pose(arena)
						g.transition=1.
						g.raised=posture
						g.posture_amount=float(posture)
						g.cpu_wait=20
						arena.cpu.hp=100
						g.POSE.down(arena,g)
						var arm=arena.player.body.arms[int(heavy)]
						var old=[arm[1].position,arm[2].position]
						g.punch(arena,1,heavy)
						var label="%d/%d/%d/%d"%[pos,side,int(posture),int(heavy)]
						var hits=0
						for tick in ceili(hz*.75):
							var before=arena.cpu.hp
							g.step(arena,1./hz)
							if arena.cpu.hp<before: hits+=1
							for j in 2:
								var pt=arm[j+1].position
								var speed=pt.distance_to(old[j])*hz
								if speed>peak[j]:
									peak[j]=speed
									worst[j]=label+" t "+str(tick)
								old[j]=pt
								if not pt.is_finite(): failures+=1
						var expected=0 if side<0 and posture else 1
						if hits!=expected: misses.append(label+' hits '+str(hits))
						count+=1
		print(hz," Hz / ",count," punches / peak elbow, hand m/s ",peak," ",worst," / unexpected outcomes ",misses)
		if peak.x>7.5 or peak.y>10 or misses: failures+=1
	arena.queue_free()
	await process_frame
	quit(int(failures>0))
