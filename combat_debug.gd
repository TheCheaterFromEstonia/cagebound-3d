extends Control
# All positions come from the physics sample. F5/F6 hold the same pose for inspection.
const Fighter = preload("res://fighter.gd")
const BG = Color("091320f2")
const FG = Color("f0f6ff")
const DIM = Color("a8bcd1")
const BLUE = Color("6fc0ff")
const RED = Color("ff8888")
const LIVE = Color("ffda66")
const COLD = Color("63ded0")
const PHASES = ["IDLE","STARTUP","ACTIVE","RECOVERY"]
const ROWS = 4
var arena
var font: Font
var rig_debug = preload("res://rig_debug.gd").new()
var impacts = preload("res://impact_debug.gd").new()
var volumes := true
var sweeps := true
var joints := false
var markers := true
var panels := true
var break_on_hit := false
var page := 0

func setup(owner_arena):
	arena=owner_arena
	font=ThemeDB.fallback_font
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func handle_key(code):
	match code:
		KEY_1: volumes=not volumes
		KEY_2: sweeps=not sweeps
		KEY_3: joints=not joints
		KEY_4: markers=not markers
		KEY_5: panels=not panels
		KEY_6: break_on_hit=not break_on_hit
		KEY_BRACKETLEFT: page=maxi(0,page-1)
		KEY_BRACKETRIGHT: page=mini(page+1,pages()-1)
		KEY_BACKSPACE:
			arena.history.clear()
			page=0
		_: return false
	return true

func pages():
	return maxi(1,ceili(arena.history.size()/float(ROWS)))

func _process(_dt):
	if visible:
		queue_redraw()

func box(x,y,w,h,tint):
	draw_rect(Rect2(x,y,w,h),tint)

func label(x,y,words,tint=FG,pt=13,width=-1.0,alignment=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(font,Vector2(x,y),words,alignment,width,pt,tint)

func card(x,y,w,h,tint):
	box(x,y,w,h,BG)
	box(x,y,w,2,tint)

func _draw():
	if not arena or not arena.camera:
		return
	if joints:
		rig_debug.draw(self,arena,font)
	if volumes or sweeps:
		draw_volumes(arena.player,BLUE)
		draw_volumes(arena.cpu,RED)
	if markers:
		impacts.draw(self,arena,font,arena.history)
	var mid=size.x*.5
	var right=size.x-288
	if panels:
		fighter_card(14,arena.player,"P1",BLUE)
		fighter_card(right,arena.cpu,"CPU",RED)
		frametimes(mid-233)
		event_card(14)
		detail_card(right)
		var mode="FROZEN" if arena.frozen else ("1/4 SPEED" if arena.slow else "REAL TIME")
		var gap=arena.player.position.distance_to(arena.cpu.position)
		card(mid-233,14,466,62,COLD)
		label(mid-220,38,"FIGHT LAB   /   "+mode,COLD,14)
		label(mid-31,38,"TICK %d    %d Hz    %d FPS"%[arena.sim_tick,Engine.physics_ticks_per_second,Engine.get_frames_per_second()],FG,13,250,HORIZONTAL_ALIGNMENT_RIGHT)
		label(mid-220,61,"Spacing  %.2f m     |     physics frame  %d"%[gap,Engine.get_physics_frames()],DIM,12)
		label(mid+78,61,"Auto-freeze "+("ON" if break_on_hit else "OFF"),LIVE if break_on_hit else DIM,12)
	box(0,size.y-28,size.x,28,BG)
	label(16,size.y-10,"F3  Exit     F4  ¼ speed     F5  Freeze     F6  Step",FG,12)
	var options=[["1  Volumes",volumes],["2  Sweeps",sweeps],["3  Joints",joints],["4  Impacts",markers],["5  Panels",panels],["6  Freeze on hit",break_on_hit]]
	for i in options.size():
		var x=368+i*148
		box(x-6,size.y-23,132,19,Color("19394a") if options[i][1] else Color("162130"))
		label(x,size.y-10,options[i][0],COLD if options[i][1] else DIM,12)

func fighter_card(x,f,who,accent):
	card(x,104,274,238,accent)
	x+=12
	var move=Fighter.LABELS[f.attack] if f.attack>=0 else "STANCE"
	var state=PHASES[f.phase]
	if f.hp<=0:
		state="KO"
	elif f.attack>=0 and f.interrupt:
		state="INTERRUPTED"
	elif f.attack>=0 and f.landed and f.phase==Fighter.Phase.ACTIVE:
		state="CONNECTED"
	label(x,128,who+"   "+move,accent,14)
	label(x+136,128,state,LIVE if state=="ACTIVE" else FG,12,114,HORIZONTAL_ALIGNMENT_RIGHT)
	label(x,151,"HP %.1f    Energy %.1f    Guard %.1f"%[f.hp,f.energy,f.posture],FG,12)
	var guard=("LOW" if f.low_guard else "HIGH") if f.guard else "OPEN"
	label(x,172,"%s    Stun %d ms    %.2f m/s"%[guard,roundi(f.stun*1000),f.move_speed],DIM,12)
	box(x,185,250,10,Color("243547"))
	if f.attack>=0:
		var profile=Fighter.MOVES[f.attack]
		var total=profile[1]
		var begin=profile[3]*Fighter.ACTIVE_START
		var finish=profile[3]*Fighter.ACTIVE_END
		var scale_x=250.0/total
		box(x,185,begin*scale_x,10,BLUE)
		box(x+begin*scale_x,185,(finish-begin)*scale_x,10,LIVE)
		box(x+finish*scale_x,185,(total-finish)*scale_x,10,COLD)
		box(x+clampf(f.elapsed*scale_x,0,248),182,2,16,Color.WHITE)
		var hz=Engine.physics_ticks_per_second/f.speed_scale
		label(x,215,"Active F%d–%d    End F%d    ×%.2f"%[ceili(begin*hz),floori(finish*hz),ceili(total*hz),f.speed_scale],FG,12)
		label(x,235,"%.0f / %.0f ms    %s    Chain %d"%[f.elapsed*1000,total*1000,"BODY" if f.low else "HEAD",f.chain],DIM,12)
		label(x,256,"Peak %.2f m/s   •   %d probes"%[f.peak_speed,f.prev.size()],FG,12)
		var gap_text="No eligible sweep"
		if is_finite(f.min_gap):
			gap_text="Closest gap  %.1f cm"%(f.min_gap*100) if f.min_gap>0 else "Swept overlap  %.1f cm"%(-f.min_gap*100)
		label(x,276,gap_text,DIM,12)
	else:
		label(x,218,"Startup",BLUE,12)
		label(x+78,218,"Active",LIVE,12)
		label(x+151,218,"Recovery",COLD,12)
		label(x,246,"Waiting for a strike",DIM,13)
		label(x,271,"Combo link  %d ms"%roundi(f.chain_time*1000),DIM,12)
	box(x,289,250,1,Color("304358"))
	label(x,309,"BUFFER",DIM,11)
	var queued="Empty"
	if f.pending>=0:
		queued="%s   %d ms"%[Fighter.LABELS[f.pending],roundi(f.queue_timer*1000)]
	label(x+67,309,queued,FG,12)
	label(x,329,"Recoil %.1f°    Guard held %d ms"%[rad_to_deg(f.body.head_spring.length()),roundi(f.last_guard*1000)],DIM,12)

func event_card(x):
	card(x,352,274,233,LIVE)
	x+=12
	label(x,375,"EXCHANGES",LIVE,13)
	label(x+112,375,"[  ]   %d / %d"%( [page+1,pages()] ),DIM,12,138,HORIZONTAL_ALIGNMENT_RIGHT)
	if arena.history.is_empty():
		label(x,405,"Hits, blocks and misses appear here.",DIM,12)
	for row in ROWS:
		var index=page*ROWS+row
		if index>=arena.history.size():
			break
		var e=arena.history[index]
		var y=398+row*43
		label(x,y,"#%d   %s   %s"%[e.tick,e.attacker,e.move],BLUE if e.attacker=="P1" else RED,12)
		var result=e.result
		if e.has("point"):
			result+="   %s   −%.2f HP"%[e.zone,e.damage]
		elif is_finite(e.gap):
			result+="   %.1f cm short"%(maxf(0,e.gap)*100)
		else:
			result+="   Below speed threshold"
		label(x,y+17,result,FG,12)
	label(x,573,"Newest first    •    Backspace clears log",DIM,11)

func detail_card(x):
	card(x,352,274,233,COLD)
	x+=12
	label(x,375,"DETAIL   /   FIRST ROW",COLD,12)
	if not arena.history.is_empty():
		var e=arena.history[page*ROWS]
		label(x,398,"#%d   %s   %s"%[e.tick,e.move,e.result],FG,12)
		if e.has("point"):
			label(x,419,"Probe %d   %.2f m/s   %.0f%% of tick"%[e.probe+1,e.speed,e.fraction*100],FG,12)
			label(x,440,"Guard −%.1f    Stun %d ms"%[e.posture,roundi(e.stun*1000)],DIM,12)
			label(x,461,"Contact ×%.2f    Cue %s"%[e.power,e.cue],DIM,12)
		else:
			label(x,419,"Peak speed  %.2f m/s"%e.speed,FG,12)
			label(x,440,"Minimum speed  %.2f m/s"%Fighter.MIN_PROBE_SPEED,DIM,12)
			label(x,461,"No contact during the active window",DIM,12)
	else:
		label(x,403,"Enable 6 to stop on the contact tick.",DIM,12)
	box(x,479,250,1,Color("304358"))
	label(x,500,"BLUE / RED    Hurt volumes",FG,12)
	label(x,521,"GOLD    Active attack",LIVE,12)
	label(x,542,"TEAL    Inactive probe",COLD,12)
	label(x,563,"Line    Last physics sweep",DIM,12)

func draw_volumes(f,tint):
	var cam=arena.camera
	if volumes:
		var attacker=arena.cpu if f==arena.player else arena.player
		var zones=attacker.contact_targets(f)
		for i in zones.size():
			var p=zones[i]
			if cam.is_position_behind(p):
				continue
			ring(cam,p,Fighter.HURT_RADII[i],tint)
			var screen=cam.unproject_position(p)
			var protected_zone=f.guard and (f.low_guard==(i!=0))
			var title=arena.ZONES[i]+("  GUARD" if protected_zone else "")
			label(screen.x+5,screen.y-5,title,FG,10)
	if f.attack<0 or f.hp<=0:
		return
	var probes=f.probes()
	var color=LIVE if f.phase==Fighter.Phase.ACTIVE else COLD
	for i in probes.size():
		var p=probes[i]
		if cam.is_position_behind(p):
			continue
		if sweeps and f.sweep_from.size()==probes.size():
			var old=f.sweep_from[i]
			if not cam.is_position_behind(old):
				draw_line(cam.unproject_position(old),cam.unproject_position(p),color,2.0,true)
				draw_circle(cam.unproject_position(old),2.5,color)
		if volumes:
			ring(cam,p,f.probe_radius(),color)

func ring(cam,p,r,tint):
	var center=cam.unproject_position(p)
	var edge=cam.unproject_position(p+cam.global_basis.x*r)
	var radius=center.distance_to(edge)
	draw_circle(center,radius,Color(tint,.08))
	draw_arc(center,radius,0,TAU,36,tint,1.8,true)
	draw_circle(center,2.0,tint)

func frametimes(x):
	var frames=arena.meter.samples
	card(x,81,466,86,COLD)
	if frames.size()<2: return
	var peak=frames[0]
	var total=0.
	var points=PackedVector2Array()
	for i in frames.size():
		var ms=frames[i]
		peak=maxf(peak,ms)
		total+=ms
		points.append(Vector2(x+452-(frames.size()-1-i)*2.22,159-minf(50.,ms)))
	label(x+13,101,"FRAME TIME     %d frames     %.1f ms mean     %.1f ms peak"%[frames.size(),total/frames.size(),peak],FG,13)
	for threshold in [16.67,33.33]:
		var y=159-threshold
		box(x+54,y,400,1,Color("536579"))
		label(x+10,y+4,"%.1f"%threshold,DIM,11)
	draw_polyline(points,COLD,1.6,true)
	for i in frames.size():
		if frames[i]>50: draw_circle(points[i],2,LIVE)
