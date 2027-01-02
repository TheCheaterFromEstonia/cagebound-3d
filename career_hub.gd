extends RefCounted

const World=preload("res://career.gd")
const C=preload("res://career_content.gd")
const ACCENT=Color("ff8592")
const GREEN=Color("80e4b7")
const INK=Color("33344b")
const TABS=["Office","Rankings","Gym","Feed","Rivalries","Fighter","Saves","Home"]
var m
var c
var p
var d
var tab="Saves"
var draft={}
var division=3
var deleting=0
var target_slot=0
var name_field
var confirm=false
var offset=0
var browse=-1
var tier=-1
var pick=0

func go(where="Office",note=""):
	deleting=0
	confirm=false
	offset=0
	tab=where
	if where=="Rankings":
		browse=c.d.division
		tier=c.d.league
	if where=="Rivalries":
		pick=c.rival_id() if c.rival_id()!=c.NONE else c.d.league*11+9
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
	if tab in ["Create","Edit"]:
		creator()
		return
	if c.slot:
		var stats=[["star","%d OVR"%c.overall(-1),m.GOLD],["rank","%d-%d-%d"%[c.wins,c.losses,c.draws],m.BLUE],["bolt","%d fans"%d.fans,m.VIOLET],["cash","$%d"%c.cash,m.LIME]]
		for i in stats.size():
			var x=340+177*i
			var stat=stats[i]
			m.icon(p,stat[0],x,56,28,stat[2])
			line(stat[1],x+36,54,134,19,m.WHITE,true)
		var x=64
		for i in [7,0,1,2,3,4,5,6]:
			var active=tab==TABS[i] or (tab=="Train" and i==2) or (tab=="Press" and i==0)
			var label=TABS[i].to_upper() if i!=0 else ("OFFERS" if d.contract.is_empty() and d.event<0 else ("CAMP" if d.event<0 else "EVENT"))
			var nav=m.button(p,"Tab"+str(i),x,117,140,45,m.TILE if active else Color.TRANSPARENT,go.bind(TABS[i]),label,15)
			if active: nav.add_theme_color_override("font_color",m.LIME)
			m.panel(p,x,162,140,3,m.LIME if active else INK,0)
			x+=145
		m.message.text="Slot %d    /    Autosaved %s    /    Week %d    /    %d fans"%[c.slot,d.saved,d.week,d.fans]
		if c.recovered: m.message.text="Recovered from backup. Use Saves to save this copy."
		if c.error!="": m.message.text=c.error
	match tab:
		"Saves": slots()
		"Home": dashboard()
		"Office": office()
		"Rankings": rankings()
		"Gym": gyms()
		"Fighter": fighter()
		"Feed": feed()
		"Train": free_train()
		"Press": press()
		"Rivalries": rivals()

	if c.error!="": m.message.text=c.error

func ask_delete(n):
	deleting=n
	m.show_page("career")

func erase(n):
	if n!=deleting or n not in [1,2,3]: return
	var active=c.slot==n
	if not c.delete_slot(n):
		go("Saves","Could not delete the slot. Check file permissions.")
		return
	if active:
		m.career=World.new(c.folder)
		m.get_tree().remove_meta("career_session")
	go("Saves","Deleted slot %d."%n)

func slots():
	if deleting:
		var file=World.new(c.folder)
		var who=file.d.player.name if file.load_slot(deleting) else "Unreadable career"
		m.panel(p,235,219,810,327)
		line("Delete slot %d?"%deleting,272,246,712,36,m.WHITE,true)
		line(who,272,317,702,25,ACCENT,true)
		line("This permanently removes the career and its backup.",272,376,717,19)
		btn("CancelDelete","Keep career",272,450,339,go.bind("Saves")).grab_focus()
		btn("ConfirmDelete","Delete slot %d"%deleting,639,450,360,erase.bind(deleting),true)
		return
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
		m.poster(p,x,255,370,350,m.DARK,[Color("234268"),Color("572685"),Color("82334e")][i],.23*i)
		m.panel(p,x,255,370,5,[m.BLUE,m.VIOLET,m.PEACH][i],0)
		if read:
			m.broadcast.portrait(m,p,file.d.player,Rect2(x+227,326,143,155),file.shorts_index,false,true)
			m.wash(p,x+227,422,143,59,Color("14132100"),Color("141321ee"))
		else: m.icon(p,"plus",x+263,321,77,Color("ffffff33"))
		line("0%d    /    %s"%[n,"BACKUP" if file.recovered else ("CAREER" if present else "AVAILABLE")],x+25,280,318,15,ACCENT,true)
		line(file.d.player.name if read else ("Unreadable file" if present else "New fighter"),x+25,330,224,21 if read and file.d.player.name.length()>13 else 25,m.WHITE,true)
		if present:
			btn("Delete"+str(n),"Delete",x+245,273,98,ask_delete.bind(n),false,36)
		if read:
			line(file.division_name()+"   /   "+file.promotion().mark,x+25,388,220,16)
			line(file.record_text(),x+25,424,219,16)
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
		division=3
		draft={"age":24,"country":0,"dye":0,"beard":2,"kit":0,"name":"Alex Stone","cm":177,"hair":1,"skin":3,"style":0,"form":[]}
		go("Create")

func activate(file):
	m.career=file
	m.get_tree().set_meta("career_session",file)
	go("Home")

func edit_style():
	draft=d.player.duplicate(true)
	draft.kit=c.shorts_index
	division=d.division
	target_slot=c.slot
	go("Edit")

func apply_style():
	for key in ["beard","hair","skin","dye"]:
		d.player[key]=draft[key]
	c.shorts_index=draft.kit
	c._save()
	go("Fighter","Appearance saved." if not c.error else c.error)

func creator():
	var middle=C.HEIGHTS[division]
	m.panel(p,64,123,620,510)
	m.panel(p,64,123,620,4,m.VIOLET,0)
	line("FIGHTER PROFILE     /     SLOT 0%d"%target_slot,86,139,540,15,ACCENT,true)
	name_field=m.add_at(p,LineEdit.new(),86,179,574,46)
	name_field.mouse_filter=Control.MOUSE_FILTER_STOP
	name_field.editable=tab!="Edit"
	name_field.max_length=20
	name_field.add_theme_font_size_override("font_size",24)
	name_field.text=draft.name
	name_field.placeholder_text="Fighter name"
	name_field.text_changed.connect(func(value): draft.name=value)
	var values=[C.DIVISIONS[division],"%d cm"%draft.cm,C.STYLES[draft.style],C.HAIR[draft.hair],"Tone "+str(1+draft.skin),C.BEARDS[draft.beard],C.HAIR_COLORS[draft.dye],C.COUNTRIES[draft.country],str(draft.age),c.SHORTS[draft.kit][0]]
	for i in values.size():
		var y=233+78*(i%5)
		var x=86+297*(i/5)
		line(["DIVISION","HEIGHT","BASE STYLE","HAIR","SKIN","FACIAL HAIR","HAIR COLOR","REPRESENTING","AGE","SHORTS"][i],x,y,210,14,m.MUTED,true)
		var fixed=tab=="Edit" and i in [0,1,2,7,8]
		if not fixed: btn("Prev"+str(i),"<",x,y+24,36,cycle.bind(i,-1),false,39)
		m.text(p,values[i],x+38,y+31,200,17,m.WHITE,true,HORIZONTAL_ALIGNMENT_CENTER)
		if not fixed: btn("Next"+str(i),">",x+240,y+24,36,cycle.bind(i,1),false,39)
		if i in [4,9]:
			m.panel(p,x+233,y+2,43,15,Color(C.SKIN[draft.skin] if i==4 else c.SHORTS[draft.kit][1]),2)
	preview(draft,705,123,511,394,draft.kit)
	line("%d LB     /     %s"%[C.LIMITS[division],C.DIVISIONS[division].to_upper()],726,143,459,17,m.WHITE,true)
	if tab=="Edit":
		btn("ApplyStyle","Save appearance",705,529,511,apply_style,true,52)
		btn("CancelStyle","Discard changes",705,591,511,go.bind("Fighter"),false,42)
		m.message.text="Change your hair, facial hair, skin or shorts. Your record and skills stay the same."
		return
	btn("Create","Start career     /     $250",705,529,511,create.bind(false),true,52)
	if c.legacy:
		btn("Import","Import original record, cash and conditioning",705,591,511,create.bind(true),false,42)
	else:
		btn("Slots","Change slot",705,591,511,go.bind("Saves"),false,42)
	var focus=C.STATS[C.AFFINITY[draft.style]]
	m.message.text="%s   /   %s +3   /   Suggested height %d cm"%[C.STYLES[draft.style],focus,middle]

func cycle(row,direction):
	if row==0:
		division=posmod(division+direction,C.DIVISIONS.size())
		draft.cm=C.HEIGHTS[division]
	elif row==1:
		draft.cm=C.HEIGHTS[division]+posmod(draft.cm-C.HEIGHTS[division]+6+direction,13)-6
	elif row==8: draft.age=18+posmod(draft.age-18+direction,23)
	else:
		var key=["style","hair","skin","beard","dye","country","age","kit"][row-2]
		var count=[C.STYLES,C.HAIR,C.SKIN,C.BEARDS,C.DYES,C.COUNTRIES,[],c.SHORTS][row-2].size()
		draft[key]=posmod(draft[key]+direction,count)
	go(tab)

func create(legacy):
	draft.name=draft.name.strip_edges()
	if draft.name.is_empty():
		m.message.text="Enter a fighter name."
		return
	var file=World.new(c.folder)
	if file.create(target_slot,draft.duplicate(true),division,legacy) or file.slot!=0: activate(file)
	else: go("Saves","Slot already in use.")

func preview(profile,x,y,w,h,kit,portrait=false):
	m.poster(p,x,y,w,h,Color("221d46"),Color("8545e5") if not profile.has("w") else Color("c12058"),.24)
	var width=mini(w,h)
	m.icon(p,"cage",x+(w-width)*.5,y,width,Color("ffffff19"),Color("160e210f"),-.13)
	return m.broadcast.portrait(m,p,profile,Rect2(x,y,w,h),kit,profile.has("w"),portrait)

func dashboard():
	var foe=c.opponent_name()
	var gym=C.GYMS[d.gym]
	var offer=d.contract.is_empty()
	var tile_title="EVENT" if d.event>=0 else ("FIGHT OFFERS" if offer else ("FIGHT NIGHT" if c.ready() else "TRAINING CAMP"))
	var detail="2 contracts to review" if offer else ("vs "+foe if c.ready() else "%d blocks left"%d.sessions)
	if d.event>=0: detail=C.EVENTS[d.event][0]
	m.poster(p,821,188,395,428,Color("282240"),Color("dd214e"),.42)
	m.icon(p,"cage",828,207,365,Color("ffffff19"),Color("14112113"),-.15)
	m.broadcast.portrait(m,p,d.player,Rect2(823,188,390,428),c.shorts_index,false,true)
	m.wash(p,821,433,395,183,Color("09091200"),Color("0c0b13ff"))
	m.text(p,c.division_name().to_upper(),837,507,362,14,m.LIME,true,HORIZONTAL_ALIGNMENT_CENTER)
	m.big(p,d.player.name.to_upper(),831,531,375,37 if d.player.name.length()<16 else 29,m.WHITE,HORIZONTAL_ALIGNMENT_CENTER)
	var card=m.tile(p,"NextAction",64,188,408,197,go.bind("Office"),Color("970738"),Color("ff643a"),.24)
	m.icon(card,"glove",255,43,143,Color("ffb880"),Color("981133"),.2)
	m.text(card,"WEEK %02d    /    %s"%[d.week,c.promotion().mark],21,17,294,16,Color("ffdebd"),true)
	m.big(card,tile_title,18,47,265,38)
	m.text(card,detail,21,111,279,17,m.WHITE,true)
	m.arrow(card,22,157)
	card.grab_focus()
	var rank=m.tile(p,"Ladder",487,188,318,197,go.bind("Rankings"),Color("5023ad"),Color("9464fc"),.1)
	m.icon(rank,"belt",138,12,164,m.GOLD,Color("260d4e"),-.26)
	m.text(rank,"RANK",20,18,150,17,m.WHITE,true)
	m.big(rank,"C" if c.rank_of(-1)==0 else c.rank_label(-1),17,43,138,68)
	m.text(rank,c.league(),20,152,285,17,m.WHITE,true)
	var items=[
		["Gym","gym","MY GYM",gym[0],m.BLUE,Color("134559")],
		["Feed","bolt","FEED",d.posts[0].topic,m.LIME,Color("324634")],
		["Rivalries","rival","RIVALS",c.fighter_name(c.rival_id()) if c.rival_id()!=c.NONE else "Pick a rival",m.PEACH,Color("59233a")]]
	for i in 3:
		var item=items[i]
		var b=m.tile(p,"Jump"+str(i),64+i*252,401,237,139,go.bind(item[0]),Color("181925"),item[5],.14*i)
		m.icon(b,item[1],145,14,77,item[4],item[5],-.16)
		m.text(b,item[2],16,22,155,16,item[4],true)
		var caption=m.text(b,item[3],16,92,204,17,m.WHITE,true)
		caption.clip_text=true
		caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	btn("GoFighter","Fighter progress",64,555,174,go.bind("Fighter"),false,61)
	btn("GoSaves","Saves",248,555,107,go.bind("Saves"),false,61)
	var x=365
	for tier_id in 3:
		if tier_id==d.league: continue
		var league=c.PROMOTIONS[tier_id]
		var locked=tier_id>c.unlocked()
		var label="Sign with "+league.mark
		var reason=""
		if locked: reason="%d wins"%league.wins
		elif d.event>=0: reason="Event pending"
		elif d.contract: reason="In camp"
		elif c.rank_of(-1)==0: reason="Vacate belt"
		elif d.guarantees[d.league]==c.USER: reason="Title bout due"
		if reason: label=league.mark+"  /  "+reason
		var b=btn("League"+str(tier_id),label,x,555,215,action.bind(c.change_league.bind(tier_id),"Home"),not reason and tier_id>d.league,61)
		b.disabled=not reason.is_empty()
		x+=225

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
			m.poster(p,x,300,566,285,m.DARK,Color("1c79b6" if i==0 else "c33053"),.2+i*.14)
			m.broadcast.portrait(m,p,foe,Rect2(x+349,300,213,215),foe.kit,true,true)
			m.wash(p,x,443,566,142,Color("11121b00"),m.DARK)
			m.panel(p,x,300,566,4,m.BLUE if i==0 else m.PEACH,0)
			line(offer.stake.to_upper()+"    /    "+("FULL CAMP" if i==0 else "SHORT NOTICE"),x+24,320,505,15,m.BLUE if i==0 else m.PEACH,true)
			line(foe.name,x+24,348,326,25,m.WHITE,true)
			line(c.rank_label(offer.id)+"    /    %d OVR"%c.overall(offer.id),x+24,387,320,17,m.GOLD,true)
			line("%s   /   %d cm   /   %d-%d"%[C.STYLES[foe.style],foe.cm,foe.w,foe.l],x+24,418,345,16,m.MUTED)
			var blocks="3 blocks" if offer.weeks==6 else "1 block"
			line("%d weeks   /   %s   /   $%d to win"%[offer.weeks,blocks,offer.purse],x+24,456,345,16)
			var b=btn("Book"+str(i),"Accept   /   "+offer.stake,x+24,507,518,action.bind(c.book.bind(i)),true,54)
			if i==0: b.grab_focus()
		line("Loss pays 45%   /   Draw pays 60%   /   An eliminator win guarantees the next title shot.",64,603,1152,17,m.MUTED)

func action(fn,where="Office"):
	if fn.call(): go(where)
	else: m.message.text=c.error if c.error else "Unavailable. Check your balance, contract or title obligations."

func camp():
	var foe=d.roster[d.contract.id]
	var gym=C.GYMS[d.coach]
	m.poster(p,64,244,465,377,Color("141625"),Color("59214e"),.13)
	m.icon(p,"glove",394,254,104,Color("ffffff24"),Color("23122530"),.3)
	line(d.contract.stake.to_upper()+"   /   $%d TO WIN"%d.contract.purse,88,269,420,15,ACCENT,true)
	line("vs "+foe.name,88,310,413,28,m.WHITE,true)
	line("%s   /   %d cm   /   %d OVR"%[C.STYLES[foe.style],foe.cm,c.overall(d.contract.id)],88,362,406,19)
	line(gym[0]+"   /   "+gym[1],88,423,415,18,m.MUTED)
	line("Fatigue %d%%   /   Stamina %+.1f%%"%[d.fatigue,c.stamina_bonus()*100],88,464,411)
	if d.press:
		btn("Press","Press conference   /   %d left"%d.press.size(),88,543,413,go.bind("Press"))
	else: line("Media day complete",88,551,408,18,GREEN,true)
	m.panel(p,88,503,402,8,INK,4)
	if d.fatigue: m.panel(p,88,503,402*d.fatigue/100.,8,m.PEACH,4)
	if c.ready():
		preview(foe,555,244,661,292,c.contrast_kit(c.shorts_index,foe.kit))
		btn("Fight","Tale of the tape    /    "+c.promotion().mark,555,553,661,m.show_page.bind("tape"),true,68).grab_focus()
	else:
		line("Camp    /    1 block left" if d.sessions==1 else "Camp    /    %d blocks left"%d.sessions,558,242,642,28,m.WHITE,true)
		training()
	m.message.text=d.log[0]

func training():
	for row in 5:
		var i=[0,1,3,2,4][row]
		var y=295+row*66
		var rest=i==4
		var label="Rest" if rest else C.DRILLS[i]
		var extra="Reduce fatigue" if rest else C.STATS[i]
		var coach=d.coach if d.contract else d.gym
		var boost=C.COACH_XP[coach] if i==C.GYMS[coach][2] else 0
		if not rest:
			extra+="  %d"%d.skills[i]
			if d.skills[i]<100: extra+="   %d/%d XP"%[d.xp[i],c.xp_cost(d.skills[i])]
		var accent=[m.PEACH,m.BLUE,m.LIME,m.GOLD,m.VIOLET][i]
		m.poster(p,555,y,275,54,m.TILE,accent.darkened(.78),i*.15)
		m.icon(p,["glove","rival","bolt","gym","plus"][i],567,y+9,36,accent,m.DARK)
		line(extra,618,y+15,207,16,accent,true)
		btn("Drill"+str(i),label,838,y,378 if rest else 217,start_drill.bind(i),boost>0,54)
		if not rest:
			var need=c.requirement(i)
			var sim=btn("Sim"+str(i),need if need else "Sim  /  +%d XP"%mini(2+boost,(80-d.skills[i])*5-d.xp[i]),1067,y,149,action.bind(c.train_session.bind(4 if i==3 else i,2),tab),false,54)
			sim.disabled=not need.is_empty()
			if need: sim.add_theme_color_override("font_disabled_color",m.GOLD)

func free_train():
	if d.contract or d.event>=0:
		office()
		return
	m.poster(p,64,197,465,422,Color("141625"),Color("342663"),.15)
	m.icon(p,"gym",363,220,123,m.BLUE,m.DARK)
	m.big(p,"OPEN GYM",88,222,286,42)
	line(C.GYMS[d.gym][0],88,299,264,22,m.BLUE,true)
	line("Coach "+C.GYMS[d.gym][1],88,341,389,18)
	line("Fatigue   /   %d%%"%d.fatigue,88,390,365,19,m.GOLD,true)
	line("Two weeks per session. Offers and",88,451,403,18)
	line("rankings update while you train.",88,478,403,18)
	btn("ToOffers","Review fight offers",88,542,416,go.bind("Office"))
	line("Training    /    Week %02d"%d.week,558,222,620,28,m.WHITE,true)
	training()
	m.message.text=d.log[0]

func press():
	if not d.press or not d.contract:
		office()
		return
	var lines=c.Press.lines(c)
	m.poster(p,64,192,1152,225,Color("151532"),Color("91355b"),.44)
	m.broadcast.portrait(m,p,d.player,Rect2(927,192,262,225),c.shorts_index,false,true)
	line("MEDIA DAY    /    "+c.promotion().mark+"    /    %d OF 3"%(4-d.press.size()),91,213,796,16,m.GOLD,true)
	line(["Nora Kaye    /    Fight Desk","Max Kim    /    The Clinch","Indra Mora    /    Canvas TV"][3-d.press.size()],91,260,796,20,m.WHITE,true)
	var q=line(lines[0],91,308,831,25,m.WHITE,true)
	q.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	q.size.y=84
	for i in 3:
		var y=438+i*64
		btn("Answer"+str(i),lines[i+1],64,y,858,reply.bind(i),false,53)
		line(["+30 fans    /    -3 fatigue","+60 fans    /    +3 fatigue","+40 fans"][i],953,y+14,258,16,[m.BLUE,m.PEACH,m.LIME][i],true)
	m.message.text="Your replies go on the feed. Leave via Camp to skip the remaining questions."

func reply(i):
	if c.answer(i): go("Press" if d.press else "Office")

func event_card():
	var ev=C.EVENTS[d.event]
	line(d.history[0],65,234,1150,20,GREEN,true)
	m.poster(p,64,286,1152,323,Color("161624"),Color("562566"),.32)
	m.panel(p,64,286,1152,4,m.VIOLET,0)
	line(ev[0],94,310,716,34,m.WHITE,true)
	var foe=d.roster[d.last]
	line("%s    /    Heat %d of 10"%[foe.name,foe.heat] if d.last==c.rival_id() else foe.name,817,325,360,17,ACCENT,true)
	line(ev[1],94,378,1070,20,m.MUTED)
	for i in 2:
		var a=ev[2+i]
		var x=94+i*558
		btn("Event"+str(i),a[0],x,454,530,action.bind(c.settle.bind(i)),i==0,62)
		line("$%+d   /   %+d fans   /   %+d fatigue"%[a[1],a[2],a[3]]+("   /   %+d heat"%a[4] if d.last==c.rival_id() else ""),x,538,531,17,m.MUTED)

func browse_by(delta,level):
	browse=posmod(browse+delta,8)
	tier=level
	confirm=false
	m.show_page("career")

func rankings():
	var group=c.Circuit.group(d,browse)
	var ranks=group.ladders[tier].duplicate()
	if tier!=d.league: ranks.erase(-1)
	btn("DivPrev","<",64,183,45,browse_by.bind(-1,tier),false,40)
	m.text(p,C.DIVISIONS[browse].to_upper()+"   /   %d LB"%C.LIMITS[browse],116,188,353,19,m.WHITE,true,HORIZONTAL_ALIGNMENT_CENTER)
	btn("DivNext",">",475,183,45,browse_by.bind(1,tier),false,40)
	for i in 3:
		btn("View"+str(i),c.PROMOTIONS[i].mark,534+i*86,183,79,browse_by.bind(0,i),tier==i,40)
	for r in ranks.size():
		var id=ranks[r]
		var f=d.player if id==-1 else group.roster[id]
		var y=238+32*r
		var color=GREEN if id==-1 else (m.GOLD if r==0 else m.WHITE)
		if r%2==0: m.panel(p,64,y-2,720,32,m.TILE,6)
		line("C" if r==0 else str(r),80,y,43,17,color,true)
		line(f.name,130,y,227,17,color,true)
		line(C.STYLES[f.style],364,y,183,17,m.MUTED)
		line("%d OVR"%(c.overall(-1) if id==-1 else c.Circuit.rating(group,id)),552,y,105,17,m.GOLD,true)
		line("%d-%d"%([c.wins,c.losses] if id==-1 else [f.w,f.l]),665,y,110,17,color)
	m.poster(p,808,183,408,438,m.DARK,Color("48278d"),.18)
	line(c.PROMOTIONS[tier].name,829,201,363,23,m.WHITE,true)
	line("LATEST RESULTS",829,256,353,15,m.BLUE,true)
	var y=298
	for item in d.results:
		if item[0]!=browse or item[1]!=tier: continue
		line("W%d    /    "%item[2]+item[3].get_slice("  /  ",1),829,y,361,14,m.GOLD,true)
		line(item[3].get_slice("  /  ",0),829,y+22,366,16,m.WHITE,true)
		y+=71
		if y>484: break
	if y==298: line("First card in week 2",829,y,353,18,m.MUTED)
	if tier==d.league and c.rank_of(-1)==0 and not d.contract and d.event<0 and browse==d.division:
		btn("Vacate","Confirm vacating title" if confirm else "Vacate belt",829,550,365,vacate,confirm)
	else:
		var next=c.Circuit.next_up(group,tier)
		line("Next up    /    "+(d.player.name if next==-1 else group.roster[next].name),829,556,361,18,m.LIME,true)
	m.message.text="Week %d     /     %d simulated bouts     /     Viewing a ladder keeps your current contract."%[d.week,d.bouts]

func vacate():
	if confirm: action(c.vacate,"Rankings")
	else:
		confirm=true
		m.show_page("career")

func gyms():
	line("Your corner",64,180,258,27,m.WHITE,true)
	if not d.contract and d.event<0: btn("OpenGym","Train now",980,181,236,go.bind("Train"),true,43)
	line("Fees apply when you sign a fight. Coaches add XP on a successful drill.",311,191,662,16,m.MUTED)
	for i in 6:
		var gym=C.GYMS[i]
		var x=64+(i%3)*390
		var y=238+(i/3)*205
		var accent=[m.PEACH,m.BLUE,m.LIME,m.GOLD][gym[2]]
		m.poster(p,x,y,371,190,m.DARK,accent.darkened(.66),.11*i)
		m.icon(p,["glove","rival","bolt","gym"][gym[2]],267+x,y+13,86,accent,m.DARK,-.15)
		line(gym[0],x+20,y+14,260,22,m.WHITE,true)
		line("Coach "+gym[1]+"   /   $%d"%gym[3],x+20,y+55,328,16,m.MUTED)
		line(C.DRILLS[gym[2]]+"   +%d XP"%C.COACH_XP[i],x+20,y+88,321,17,GREEN)
		var b=btn("Gym"+str(i),"Current gym" if d.gym==i else "Join",x+20,y+127,331,action.bind(c.join_gym.bind(i),"Gym"),d.gym==i,44)
		b.disabled=d.gym==i or not d.contract.is_empty()
	if not d.contract.is_empty(): m.message.text="Your corner is booked until the end of this fight."

func fighter():
	preview(d.player,64,185,550,446,c.shorts_index)
	line(d.player.name,649,193,545,36,m.WHITE,true)
	line("%s    /    %d cm    /    %s"%[c.division_name(),d.player.cm,C.STYLES[d.player.style]],650,254,569,18,m.MUTED)
	for row in 4:
		var i=[0,1,3,2][row]
		var y=310+row*47
		line(C.STATS[i],650,y,167)
		var accent=[m.PEACH,m.BLUE,m.LIME,m.GOLD][i]
		m.panel(p,826,y+8,280,11,INK,5)
		if d.skills[i]: m.panel(p,826,y+8,280*d.skills[i]/100.,11,accent,5)
		line("%d / 100"%d.skills[i],1120,y,104,16)
	line("Title wins    /    HFL  %d    •    NC  %d    •    APEX  %d"%d.belts,650,467,555,16,m.GOLD,true)
	btn("EditStyle","Edit appearance",81,556,165,edit_style,true,52)
	btn("Sponsor","Kit sponsor   /   "+C.SPONSORS[d.player.get("sponsor",0)]+"     >",650,498,560,change_sponsor)
	m.message.text="80+ needs 3/5    •    90+ needs 4/5    •    95+ needs 5/5 and one Apex win per point    •    Apex wins  %d"%d.apex_wins
	btn("KitPrev","<",650,569,65,action.bind(c.select_shorts.bind(-1),"Fighter"))
	line("Shorts    /    "+c.SHORTS[c.shorts_index][0],765,578,342,21,m.WHITE,true)
	btn("KitNext",">",1150,569,65,action.bind(c.select_shorts.bind(1),"Fighter"))

func change_sponsor():
	d.player.sponsor=(d.player.get("sponsor",0)+1)%C.SPONSORS.size()
	c._save()
	go("Fighter")

func feed():
	line("RINGSIDE",64,180,302,28,m.WHITE,true)
	line("Week %02d    /    All promotions"%d.week,337,190,424,17,m.MUTED)
	if offset: btn("Newer","Newer",949,182,124,turn.bind(-3),false,40)
	if offset+3<d.posts.size(): btn("Older","Older",1087,182,128,turn.bind(3),false,40)
	for i in 3:
		var j=offset+i
		if j>=d.posts.size(): break
		var post=d.posts[j]
		var x=64+391*i
		var color=[m.PEACH,m.BLUE,m.VIOLET][post.league]
		var group=c.Circuit.group(d,post.division)
		var who=d.player if post.id==-1 else group.roster[post.id]
		m.poster(p,x,243,370,208,m.DARK,color.darkened(.22),j*.18)
		m.panel(p,x,451,370,177,m.TILE,0)
		m.broadcast.portrait(m,p,who,Rect2(x+144,243,226,208),c.shorts_index if post.id==-1 else who.kit,true,true)
		var account=who.name.to_lower().replace(" ","") if post.topic in ["Callout","Press room","Around camp"] else c.PROMOTIONS[post.league].mark.to_lower()+"fight"
		line("@"+account,x+17,257,174,16,color,true)
		line("W%02d"%post.week,x+17,294,125,14,m.WHITE,true)
		m.wash(p,x,353,370,98,Color("11121b00"),m.DARK)
		m.big(p,post.topic.to_upper(),x+16,395,336,31)
		var body=line(post.body,x+16,460,339,16,m.WHITE,true)
		body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		body.size.y=99
		line(C.DIVISIONS[post.division],x+16,576,186,16,m.MUTED)
		btn("Like"+str(i),("Liked" if post.liked else "Like")+"   %d"%(post.hearts+int(post.liked)),x+209,565,145,heart.bind(j),post.liked,44)
	m.message.text="Follow results, callouts and interviews as the season unfolds."

func heart(j):
	if c.like(j): m.show_page("career")

func pages(count):
	if offset: btn("Newer","Newer",961,181,120,turn.bind(-8),false,44)
	if offset+8<count: btn("Older","Older",1096,181,120,turn.bind(8),false,44)

func turn(step):
	offset+=step
	m.show_page("career")

func cycle_pick(step):
	pick=d.league*11+posmod(pick+step,11)
	m.show_page("career")

func rivals():
	var foe=d.roster[pick]
	m.poster(p,64,190,492,435,Color("241327"),Color("c12c51"),.24)
	m.broadcast.portrait(m,p,foe,Rect2(150,190,319,284),foe.kit,true,true)
	m.wash(p,64,348,492,156,Color("14091100"),Color("170918"))
	btn("RivalPrev","<",80,297,45,cycle_pick.bind(-1))
	btn("RivalNext",">",496,297,45,cycle_pick.bind(1))
	line(foe.name,88,412,430,26,m.WHITE,true)
	line(c.rank_label(pick)+"   /   "+C.STYLES[foe.style]+"   /   %d OVR"%c.overall(pick),88,459,444,17,m.GOLD,true)
	line("Series  %d-%d-%d"%foe.series+"     /     Heat  %d of 10"%foe.heat,88,500,441,17)
	var selected=pick==c.rival_id()
	btn("ChooseRival","End rivalry" if selected else ("Replace rival" if c.rival_id()!=c.NONE else "Call out "+foe.name),88,555,444,action.bind(c.choose_rival.bind(c.NONE if selected else pick),"Rivalries"),not selected)
	line("Fight history",592,183,336,26,m.WHITE,true)
	for i in 8:
		if i+offset<d.history.size(): line(d.history[i+offset],592,241+43*i,615,16,m.MUTED)
	if not d.history: line("Your first result will appear here.",592,248,612,18,m.MUTED)
	pages(d.history.size())
	m.message.text="One rival per promotion. Callouts can bring a rematch when you are within four ranks."

func start_drill(index):
	if index==4:
		action(c.train_session.bind(3,0),tab)
		return
	if m.starting or d.event>=0 or (d.contract and d.sessions<=0): return
	m.starting=true
	var tree=m.get_tree()
	tree.set_meta("camp_drill",index)
	tree.set_meta("bout_mode","training")
	if tree.change_scene_to_file("res://Arena.tscn")!=OK:
		tree.remove_meta("camp_drill")
		tree.remove_meta("bout_mode")
		m.starting=false
		m.message.text="Could not open training."
