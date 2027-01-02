extends RefCounted

const World=preload("res://career.gd")
const C=preload("res://career_content.gd")
const ACCENT=Color("ff687b")
const GREEN=Color("80e4b7")
const INK=Color("303139")
const TABS=["Office","Rankings","Gym","Money","Rivalries","Fighter","Saves"]
var m
var c
var p
var d
var tab="Saves"
var draft={}
var division=1
var target_slot=0
var name_field
var drill=-1
var reps=0
var score=0
var elapsed=0.
var cue=0
var marker
var prompt
var tally
var last_result=""
var early=false
var confirm=false
var offset=0

func go(where="Office",note=""):
	drill=-1
	confirm=false
	offset=0
	tab=where
	m.show_page("career")
	if c.error!="": m.message.text=c.error
	elif note!="": m.message.text=note

func line(s,x,y,w,size=18,color=Color.WHITE,bold=false):
	var l=m.text(p,s,x,y,w,size,color,bold)
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text=true
	return l

func btn(id,caption,x,y,w,action,hot=false,h=48):
	return m.button(p,id,x,y,w,h,m.RED if hot else INK,action,caption,17)

func draw(menu):
	m=menu
	p=m.screen
	c=m.career
	d=c.d
	if tab=="Create":
		creator()
		return
	if c.slot:
		line("%s    /    %s    /    %d-%d-%d    /    $%d"%[d.player.name,c.promotion().mark,c.wins,c.losses,c.draws,c.cash],327,54,718,21,m.WHITE,true)
		if drill>=0:
			practice()
			return
		for i in TABS.size():
			btn("Tab"+str(i),TABS[i],64+i*166,118,155,go.bind(TABS[i]),tab==TABS[i],42)
		m.message.text="Slot %d    /    Autosaved %s    /    Week %d    /    %d fans"%[c.slot,d.saved,d.week,d.fans]
		if c.recovered: m.message.text="Recovered from backup. Use Saves to save this copy."
		if c.error!="": m.message.text=c.error
	match tab:
		"Saves": slots()
		"Office": office()
		"Rankings": rankings()
		"Gym": gyms()
		"Fighter": fighter()
		"Money": money()
		"Rivalries": rivals()

	if c.error!="": m.message.text=c.error

func slots():
	line("Career files",64,188,500,32,m.WHITE,true)
	if c.slot:
		btn("Save","Save slot %d now"%c.slot,1000,186,215,manual,true)
		line("Files    /    %APPDATA%\\Godot\\app_userdata\\CAGEBOUND\\careers",332,201,660,16,m.MUTED)
	else:
		m.message.text="Each fighter has a separate autosave and backup. Your original record stays untouched."
	for i in 3:
		var n=i+1
		var x=64+391*i
		var file=World.new(c.folder)
		var present=file.exists(n)
		var read=present and file.load_slot(n)
		m.panel(p,x,255,370,350)
		line("0%d    /    %s"%[n,"BACKUP" if file.recovered else ("CAREER" if present else "AVAILABLE")],x+25,280,318,15,ACCENT,true)
		line(file.d.player.name if read else ("Unreadable file" if present else "New fighter"),x+25,330,320,29,m.WHITE,true)
		if read:
			line(file.division_name()+"   /   "+file.promotion().mark,x+25,388,315)
			line(file.record_text(),x+25,424,319)
			line(file.d.saved,x+25,467,315,16,m.MUTED)
		elif present:
			line("No readable backup. File kept.",x+25,401,320,17,m.MUTED)
			continue
		else:
			line("Build your fighter and sign with",x+25,397,320,17,m.MUTED)
			line("Harbor Fight League.",x+25,427,320,17,m.MUTED)
		var b=btn("Slot"+str(n),"Continue" if read else "Create fighter",x+25,525,320,select.bind(n),read or i==0,55)
		if i==0 and not c.slot: b.grab_focus()

func manual():
	c._save()
	go("Saves","Saved to "+c.file_name(c.slot))

func select(n):
	if c.error!="":
		m.message.text=c.error
		return
	var file=World.new(c.folder)
	if file.exists(n):
		if file.load_slot(n): activate(file)
		else: m.message.text=file.error
	else:
		target_slot=n
		division=1
		draft={"name":"Alex Stone","cm":177,"hair":1,"skin":3,"style":0,"form":[]}
		go("Create")

func activate(file):
	m.career=file
	m.get_tree().set_meta("career_session",file)
	go()

func creator():
	m.panel(p,64,145,560,475)
	line("SLOT 0%d   /   NEW FIGHTER"%target_slot,92,168,470,16,ACCENT,true)
	name_field=m.add_at(p,LineEdit.new(),92,207,505,52)
	name_field.mouse_filter=Control.MOUSE_FILTER_STOP
	name_field.max_length=20
	name_field.add_theme_font_size_override("font_size",24)
	name_field.text=draft.name
	name_field.placeholder_text="Fighter name"
	name_field.text_changed.connect(func(value): draft.name=value)
	var values=[C.DIVISIONS[division],"%d cm"%draft.cm,C.STYLES[draft.style],C.HAIR[draft.hair],"Tone "+str(1+draft.skin)]
	for i in 5:
		var y=277+53*i
		line(["Division","Height","Base style","Hair","Skin"][i],94,y+6,150,17,m.MUTED)
		btn("Prev"+str(i),"<",253,y,46,cycle.bind(i,-1),false,40)
		m.text(p,values[i],301,y+6,247,18,m.WHITE,true,HORIZONTAL_ALIGNMENT_CENTER)
		btn("Next"+str(i),">",550,y,46,cycle.bind(i,1),false,40)
	m.panel(p,201,497,32,24,Color(C.SKIN[draft.skin]),6)
	btn("Create","Start fresh    /    $250",92,551,505,create.bind(false),true)
	preview(draft,650,145,566,410,0)
	if c.legacy:
		btn("Import","Import original record, cash and conditioning",650,569,566,create.bind(true))
		btn("Slots","Change slot",852,48,184,go.bind("Saves"))
	else:
		btn("Slots","Choose a different slot",650,569,566,go.bind("Saves"))
	var head_start=["Punch power","Guard strength","Stamina"][C.AFFINITY[draft.style]]
	m.message.text="%s   /   %s +3 XP   /   All moves stay available."%[C.STYLES[draft.style],head_start]

func cycle(row,direction):
	var mid=[170,177,183]
	if row==0:
		division=posmod(division+direction,3)
		draft.cm=mid[division]
	elif row==1:
		draft.cm=mid[division]+posmod(draft.cm-mid[division]+6+direction,13)-6
	else:
		var key=["style","hair","skin"][row-2]
		draft[key]=posmod(draft[key]+direction,6)
	go("Create")

func create(legacy):
	draft.name=draft.name.strip_edges()
	if draft.name.is_empty():
		m.message.text="Enter a fighter name."
		return
	var file=World.new(c.folder)
	if file.create(target_slot,draft.duplicate(true),division,legacy) or file.slot!=0: activate(file)
	else: go("Saves","Slot already in use.")

func preview(profile,x,y,w,h,kit,portrait=false):
	m.panel(p,x,y,w,h)
	var container=m.add_at(p,SubViewportContainer.new(),x,y,w,h)
	var view=SubViewport.new()
	view.size=Vector2i(w,h)
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_2X
	view.transparent_bg=true
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	container.add_child(view)
	var f=preload("res://fighter.gd").new()
	view.add_child(f)
	f.body.profile=profile
	if not f.build(profile.has('kit')): return
	if not portrait: f.scale=Vector3.ONE*profile.cm/177.
	f.body.lower.shorts_material.albedo_color=Color(c.SHORTS[kit][1])
	f.rotation.y=-.47
	f.pose(0.,0.)
	var camera=Camera3D.new()
	view.add_child(camera)
	camera.position=Vector3(0,1.3,-2.36)
	camera.look_at(Vector3(0,1.27,0))
	camera.fov=33
	if portrait:
		camera.position=Vector3(0,1.52,-1.47)
		camera.look_at(Vector3(0,1.42,0))
		camera.fov=32
	for i in 2:
		var light=DirectionalLight3D.new()
		view.add_child(light)
		light.rotation=Vector3(-.6,2.4 if i==0 else -1.6,0)
		light.light_energy=1.6 if i==0 else .7

func office():
	var gym=C.GYMS[d.gym]
	line("%s   /   %s   /   %s"%[c.league(),c.division_name(),c.rank_label(-1)],64,181,855,23,m.WHITE,true)
	line("WEEK %02d    /    %d FANS"%[d.week,d.fans],955,188,260,16,m.MUTED,true)
	if d.event>=0:
		event_card()
	elif not d.contract.is_empty():
		camp()
	else:
		line("Choose a fight",64,231,600,34,m.WHITE,true)
		line("%s   /   $%d per camp"%[gym[0],gym[3]],775,243,440,18,m.MUTED)
		for i in 2:
			var offer=d.offers[i]
			var foe=d.roster[offer.id]
			var x=64+i*585
			m.panel(p,x,300,566,285)
			preview(foe,x+381,311,172,184,foe.kit,true)
			m.wash(p,x+381,455,172,40,Color(m.TILE,0),m.TILE)
			line(offer.stake.to_upper()+"    /    "+("FULL CAMP" if i==0 else "SHORT NOTICE"),x+24,320,505,15,ACCENT,true)
			line(c.rank_label(offer.id)+"   "+foe.name,x+24,351,362,27,m.WHITE,true)
			line("%s    /    %d cm    /    %d-%d"%[C.STYLES[foe.style],foe.cm,foe.w,foe.l],x+24,403,378,17,m.MUTED)
			var blocks="3 blocks" if offer.weeks==6 else "1 block"
			line("%d weeks   /   %s   /   $%d to win"%[offer.weeks,blocks,offer.purse],x+24,447,377,18)
			var b=btn("Book"+str(i),"Accept   /   "+offer.stake,x+24,507,518,action.bind(c.book.bind(i)),true,54)
			if i==0: b.grab_focus()
		line("Loss pays 45%   /   Draw pays 60%   /   An eliminator win guarantees the next title shot.",64,603,1152,17,m.MUTED)

func action(fn,where="Office"):
	if fn.call(): go(where)
	else: m.message.text=c.error if c.error else "Unavailable. Check your balance, contract or title obligations."

func camp():
	var foe=d.roster[d.contract.id]
	var gym=C.GYMS[d.coach]
	m.panel(p,64,244,465,377)
	line(d.contract.stake.to_upper()+"   /   $%d TO WIN"%d.contract.purse,88,269,420,15,ACCENT,true)
	line("vs "+foe.name,88,310,415,31,m.WHITE,true)
	line("%s   /   %d cm"%[C.STYLES[foe.style],foe.cm],88,362,406,19)
	line(gym[0]+"   /   "+gym[1],88,423,415,18,m.MUTED)
	line("Fatigue %d%%   /   Stamina %+.1f%%"%[d.fatigue,c.stamina_bonus()*100],88,464,411)
	line("Shorts    /    "+c.SHORTS[c.shorts_index][0],88,545,409,18)
	m.panel(p,427,545,72,29,Color(c.SHORTS[c.shorts_index][1]),7)
	if c.ready():
		preview(foe,555,244,661,292,foe.kit)
		btn("Fight","Fight now    /    "+c.promotion().mark,555,553,661,m.start.bind(true),true,68).grab_focus()
	else:
		line("Camp    /    1 block left" if d.sessions==1 else "Camp    /    %d blocks left"%d.sessions,558,242,642,28,m.WHITE,true)
		for i in 4:
			var y=306+i*79
			var label=C.DRILLS[i] if i<3 else "Rest"
			var extra=["Punch power","Guard strength","Stamina","Reduce fatigue"][i]
			if i==gym[2]: extra+="   + coach"
			line(extra,570,y+17,285,17,m.MUTED)
			btn("Drill"+str(i),label,870,y,346,start_drill.bind(i),i==gym[2],62)
	m.message.text=d.log[0]

func event_card():
	var ev=C.EVENTS[d.event]
	line(d.history[0],65,234,1150,20,GREEN,true)
	m.panel(p,64,286,1152,323)
	line(ev[0],94,310,716,34,m.WHITE,true)
	var foe=d.roster[d.last]
	line("%s    /    Heat %d of 10"%[foe.name,foe.heat],817,325,360,17,ACCENT,true)
	line(ev[1],94,378,1070,20,m.MUTED)
	for i in 2:
		var a=ev[2+i]
		var x=94+i*558
		btn("Event"+str(i),a[0],x,454,530,action.bind(c.settle.bind(i)),i==0,62)
		line("$%+d   /   %+d fans   /   %+d fatigue   /   %+d heat"%[a[1],a[2],a[3],a[4]],x,538,531,17,m.MUTED)

func rankings():
	line(c.league()+"   /   "+c.division_name(),64,182,740,25,m.WHITE,true)
	for r in 12:
		var id=c.ladder()[r]
		var f=d.player if id==-1 else d.roster[id]
		var y=237+32*r
		var color=GREEN if id==-1 else (Color("ffcc67") if r==0 else m.WHITE)
		if r%2==0: m.panel(p,64,y-2,717,32,m.TILE,6)
		line("C" if r==0 else str(r),80,y,43,17,color,true)
		line(f.name,130,y,227,17,color,true)
		line(C.STYLES[f.style],364,y,183,17,m.MUTED)
		line("%d cm"%f.cm,552,y,97,17,m.MUTED)
		line("%d-%d"%([c.wins,c.losses] if id==-1 else [f.w,f.l]),665,y,110,17,color)
	m.panel(p,803,187,413,433)
	line("Promotions",826,210,355,25,m.WHITE,true)
	for i in 3:
		var league=c.PROMOTIONS[i]
		var label=league.name if i<=c.unlocked() else "%s    /    %d wins needed"%[league.mark,league.wins]
		var b=btn("League"+str(i),label,826,264+i*63,367,action.bind(c.change_league.bind(i),"Rankings"),i==d.league)
		b.disabled=i==d.league or i>c.unlocked()
	line("Next in line",826,461,352,17,m.MUTED)
	line(c.fighter_name(c.title_pick()),826,491,362,22,m.WHITE,true)
	if c.rank_of(-1)==0 and d.contract.is_empty() and d.event<0:
		btn("Vacate","Confirm vacating title" if confirm else "Vacate belt",826,550,367,vacate,confirm)
	else:
		line("Switch between camps after events.",826,558,366,16,m.MUTED)

func vacate():
	if confirm: action(c.vacate,"Rankings")
	else:
		confirm=true
		m.show_page("career")

func gyms():
	line("Choose your corner",64,180,609,27,m.WHITE,true)
	line("Fees apply when you sign a fight. Coaches add XP on a successful drill.",555,191,660,16,m.MUTED)
	for i in 6:
		var gym=C.GYMS[i]
		var x=64+(i%3)*390
		var y=238+(i/3)*205
		m.panel(p,x,y,371,190)
		line(gym[0],x+20,y+14,325,23,m.WHITE,true)
		line("Coach "+gym[1]+"   /   $%d"%gym[3],x+20,y+55,328,16,m.MUTED)
		line(C.DRILLS[gym[2]]+"   +%d XP"%C.COACH_XP[i],x+20,y+88,321,17,GREEN)
		var b=btn("Gym"+str(i),"Current gym" if d.gym==i else "Join",x+20,y+127,331,action.bind(c.join_gym.bind(i),"Gym"),d.gym==i,44)
		b.disabled=d.gym==i or not d.contract.is_empty()
	if not d.contract.is_empty(): m.message.text="Your corner is booked until the end of this fight."

func fighter():
	preview(d.player,64,185,550,446,c.shorts_index)
	line(d.player.name,649,193,545,36,m.WHITE,true)
	line("%s    /    %d cm    /    %s"%[c.division_name(),d.player.cm,C.STYLES[d.player.style]],650,254,569,18,m.MUTED)
	for i in 3:
		var y=320+i*58
		line(["Punch power","Guard strength","Stamina"][i],650,y,167)
		m.panel(p,826,y+8,280,11,INK,5)
		if d.skills[i]: m.panel(p,826,y+8,280*d.skills[i]/30.,11,m.RED,5)
		line("%d / 30"%d.skills[i],1120,y,95,16)
	line("Title wins     HFL  %d     /     NC  %d     /     APEX  %d"%d.belts,650,505,556,18,GREEN)
	btn("KitPrev","<",650,569,65,action.bind(c.select_shorts.bind(-1),"Fighter"))
	line("Shorts    /    "+c.SHORTS[c.shorts_index][0],765,578,342,21,m.WHITE,true)
	btn("KitNext",">",1150,569,65,action.bind(c.select_shorts.bind(1),"Fighter"))

func money():
	line("Balance   $%d     /     Career purses   $%d"%[c.cash,c.total_purse],64,185,1050,26,m.WHITE,true)
	m.panel(p,64,252,569,366)
	m.panel(p,647,252,569,366)
	line("Transactions",87,270,515,22,m.WHITE,true)
	line("News",670,270,515,22,m.WHITE,true)
	if d.ledger.is_empty(): line("Camp fees and purses will appear here.",87,326,513,17,m.MUTED)
	for i in 8:
		var k=i+offset
		var y=321+i*36
		if k<d.ledger.size():
			var item=d.ledger[k]
			line("W%d   %s"%[item[0],item[1]],87,y,347,16)
			line("$%+d"%item[2],438,y,95,16,GREEN if item[2]>0 else ACCENT)
			line("$%d"%item[3],528,y,94,16,m.MUTED)
		if k<d.log.size(): line(d.log[k],670,y,529,16,m.MUTED)
	pages(maxi(d.ledger.size(),d.log.size()))

func pages(count):
	if offset: btn("Newer","Newer",961,181,120,turn.bind(-8),false,44)
	if offset+8<count: btn("Older","Older",1096,181,120,turn.bind(8),false,44)

func turn(step):
	offset+=step
	m.show_page("career")

func rivals():
	line("Rivalries    /    "+c.promotion().mark,64,184,577,27,m.WHITE,true)
	var ids=c.ladder().duplicate()
	ids.erase(-1)
	ids.sort_custom(func(a,b): return d.roster[a].heat>d.roster[b].heat)
	m.panel(p,64,246,525,375)
	line("Rival",87,266,215,18,ACCENT,true)
	line("Series",318,266,127,18,ACCENT,true)
	line("Heat",462,266,117,18,ACCENT,true)
	if c.rival_id()==c.NONE: line("Fight to start a rivalry.",87,330,410,18,m.MUTED)
	for i in 8:
		var foe=d.roster[ids[i]]
		if foe.heat==0: break
		line(foe.name,87,312+i*38,215)
		line("%d-%d-%d"%foe.series,318,312+i*38,127)
		line("%d / 10"%foe.heat,462,312+i*38,117,18,ACCENT,true)
	line("Fight history",628,249,563,23,m.WHITE,true)
	for i in 8:
		if i+offset<d.history.size(): line(d.history[i+offset],628,311+38*i,586,17,m.MUTED)
	pages(d.history.size())
	m.message.text="Rivalry heat raises the purse and can put a rematch on the table."

func start_drill(i):
	if i==3:
		action(c.train_session.bind(3,0))
		return
	drill=i
	reps=0
	score=0
	last_result=""
	reset_cue()
	m.show_page("career")

func reset_cue():
	elapsed=0.
	early=false
	cue=randi_range(0,2)

func practice():
	var gym=C.GYMS[d.coach]
	line(C.DRILLS[drill],85,151,563,39,m.WHITE,true)
	line("Coach "+gym[1]+"    /    "+gym[4],85,218,1102,19,m.MUTED)
	m.panel(p,85,275,1110,324)
	prompt=line("",126,309,1034,27,m.WHITE,true)
	prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	m.panel(p,235,405,810,8,INK,4)
	if drill==0: m.panel(p,560,389,160,40,GREEN,8)
	marker=m.panel(p,235,382,16,54,m.RED,6)
	if drill==1:
		for i in 3:
			btn("Read"+str(i),["A    Left","W    Center","D    Right"][i],268+i*256,483,233,respond.bind(i),true,67)
	else:
		btn("Tap","Space    /    "+("Punch" if drill==0 else "Jump"),416,483,448,respond.bind(0),true,67)
	tally=line("",815,167,380,21,GREEN,true)
	m.message.text=["Punch once as the marker passes through green.","Match the cue before the timer runs out.","Jump once on each beat as the marker reaches the right edge."][drill]
	tick(0.)

func duration():
	return [1.68-reps*.13,1.9-reps*.09,.94][drill]

func tick(dt):
	if drill<0: return
	elapsed+=dt
	var t=elapsed/duration()
	if t>=1.:
		finish_rep(false)
		return
	marker.position.x=227+810*t
	tally.text="Rep %d / 5     •     Score %d     %s"%[reps+1,score,last_result]
	if drill==0: prompt.text="Hit the green zone"
	elif drill==1: prompt.text="Read the hips…" if t<.33 else ["LEFT    /    A","CENTER    /    W","RIGHT    /    D"][cue]
	else: prompt.text="JUMP" if t>=.77 else "Wait for the beat…"

func key(code):
	if drill<0: return false
	if drill==1 and code in [KEY_A,KEY_W,KEY_D]:
		respond([KEY_A,KEY_W,KEY_D].find(code))
	elif drill!=1 and code==KEY_SPACE: respond(0)
	else: return false
	return true

func respond(value):
	if drill<0: return
	var t=elapsed/duration()
	if drill==2 and t<.77:
		early=true
		last_result="Early"
		return
	finish_rep([absf(t-.5)<=.10,t>=.33 and value==cue,not early][drill])

func finish_rep(correct):
	if correct: score+=1
	last_result="Clean" if correct else "Miss"
	reps+=1
	if reps>=5:
		var completed=drill
		drill=-1
		action(c.train_session.bind(completed,score))
	else: reset_cue()
