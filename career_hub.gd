extends RefCounted

const World=preload("res://career.gd")
const C=preload("res://career_content.gd")
const ACCENT=Color("ff8592")
const GREEN=Color("80e4b7")
const INK=Color("33344b")
const TABS=["Office","Rankings","Gym","Money","Rivalries","Fighter","Saves","Home"]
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

func go(where="Office",note=""):
	deleting=0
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
			var active=tab==TABS[i]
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
		"Money": money()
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
	var focus=["Punch power","Guard strength","Stamina"][C.AFFINITY[draft.style]]
	m.message.text="%s   /   %s +3 XP   /   Suggested height %d cm"%[C.STYLES[draft.style],focus,middle]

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
		["Money","cash","EARNINGS","$%d"%c.total_purse,m.LIME,Color("324634")],
		["Rivalries","rival","RIVALS",c.fighter_name(c.rival_id()) if c.rival_id()!=c.NONE else "No history yet",m.PEACH,Color("59233a")]]
	for i in 3:
		var item=items[i]
		var b=m.tile(p,"Jump"+str(i),64+i*252,401,237,139,go.bind(item[0]),Color("181925"),item[5],.14*i)
		m.icon(b,item[1],145,14,77,item[4],item[5],-.16)
		m.text(b,item[2],16,22,155,16,item[4],true)
		m.text(b,item[3],16,92,211,18,m.WHITE,true)
	var bottom=m.button(p,"GoFighter",64,555,363,61,m.TILE,go.bind("Fighter"))
	m.icon(bottom,"bolt",20,13,35,m.GOLD)
	m.text(bottom,"FIGHTER PROGRESS",69,16,285,18,m.WHITE,true)
	m.button(p,"GoSaves",442,555,363,61,m.TILE,go.bind("Saves"),"MANAGE SAVES",18)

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
			line(c.rank_label(offer.id)+"   "+foe.name,x+24,350,291,25,m.WHITE,true)
			line("%d OVR"%c.overall(offer.id),x+295,357,95,18,Color("f7c568"),true)
			line("%s    /    %d cm    /    %d-%d"%[C.STYLES[foe.style],foe.cm,foe.w,foe.l],x+24,403,378,17,m.MUTED)
			var blocks="3 blocks" if offer.weeks==6 else "1 block"
			line("%d weeks   /   %s   /   $%d to win"%[offer.weeks,blocks,offer.purse],x+24,447,377,17)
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
	line("Shorts    /    "+c.SHORTS[c.shorts_index][0],88,545,409,18)
	m.panel(p,427,545,72,29,Color(c.SHORTS[c.shorts_index][1]),7)
	m.panel(p,88,503,402,8,INK,4)
	if d.fatigue: m.panel(p,88,503,402*d.fatigue/100.,8,m.PEACH,4)
	if c.ready():
		preview(foe,555,244,661,292,c.contrast_kit(c.shorts_index,foe.kit))
		btn("Fight","Tale of the tape    /    "+c.promotion().mark,555,553,661,m.show_page.bind("tape"),true,68).grab_focus()
	else:
		line("Camp    /    1 block left" if d.sessions==1 else "Camp    /    %d blocks left"%d.sessions,558,242,642,28,m.WHITE,true)
		for i in 4:
			var y=306+i*79
			var label=C.DRILLS[i] if i<3 else "Rest"
			var extra=["Punch power","Guard strength","Stamina","Reduce fatigue"][i]
			if i==gym[2]: extra+="   +%d XP"%C.COACH_XP[d.gym]
			var accent=[m.PEACH,m.BLUE,m.LIME,m.VIOLET][i]
			m.poster(p,555,y,275,60,m.TILE,accent.darkened(.78),i*.15)
			m.icon(p,["glove","rival","bolt","plus"][i],567,y+10,40,accent,m.DARK)
			line(extra,618,y+18,207,16,accent,true)
			btn("Drill"+str(i),label,838,y,217 if i<3 else 378,start_drill.bind(i),i==gym[2],60)
			if i<3: btn("Sim"+str(i),"Sim   /   %d XP"%mini(30-d.skills[i],2+(C.COACH_XP[d.gym] if i==gym[2] else 0)),1067,y,149,action.bind(c.train_session.bind(i,2)),false,60)
	m.message.text=d.log[0]

func event_card():
	var ev=C.EVENTS[d.event]
	line(d.history[0],65,234,1150,20,GREEN,true)
	m.poster(p,64,286,1152,323,Color("161624"),Color("562566"),.32)
	m.panel(p,64,286,1152,4,m.VIOLET,0)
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
		line("%d OVR"%c.overall(id),552,y,105,17,Color("f7c568"),true)
		line("%d-%d"%([c.wins,c.losses] if id==-1 else [f.w,f.l]),665,y,110,17,color)
	m.poster(p,803,187,413,433,m.DARK,Color("48278d"),.18)
	m.icon(p,"belt",1097,185,90,m.GOLD,m.DARK,-.15)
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
		var accent=[m.PEACH,m.BLUE,m.LIME][gym[2]]
		m.poster(p,x,y,371,190,m.DARK,accent.darkened(.66),.11*i)
		m.icon(p,["glove","rival","bolt"][gym[2]],267+x,y+13,86,accent,m.DARK,-.15)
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
	for i in 3:
		var y=320+i*58
		line(["Punch power","Guard strength","Stamina"][i],650,y,167)
		var accent=[m.PEACH,m.BLUE,m.LIME][i]
		m.panel(p,826,y+8,280,11,INK,5)
		if d.skills[i]: m.panel(p,826,y+8,280*d.skills[i]/30.,11,accent,5)
		line("%d / 30"%d.skills[i],1120,y,95,16)
	btn("EditStyle","Edit appearance",88,557,495,edit_style,true,52)
	line("Title wins     HFL  %d     /     NC  %d     /     APEX  %d"%d.belts,650,505,556,18,GREEN)
	btn("KitPrev","<",650,569,65,action.bind(c.select_shorts.bind(-1),"Fighter"))
	line("Shorts    /    "+c.SHORTS[c.shorts_index][0],765,578,342,21,m.WHITE,true)
	btn("KitNext",">",1150,569,65,action.bind(c.select_shorts.bind(1),"Fighter"))

func money():
	line("Balance   $%d     /     Career purses   $%d"%[c.cash,c.total_purse],64,185,1050,26,m.WHITE,true)
	m.poster(p,64,252,569,366,m.DARK,Color("1b4544"),.12)
	m.icon(p,"cash",562,263,42,m.LIME)
	m.poster(p,647,252,569,366,m.DARK,Color("312350"),.33)
	m.icon(p,"bolt",1144,263,39,m.VIOLET)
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
	m.poster(p,64,246,525,375,m.DARK,Color("551935"),.15)
	m.icon(p,"rival",230,320,219,Color("ffffff13"))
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

func start_drill(index):
	if index==3:
		action(c.train_session.bind(3,0))
		return
	if m.starting or c.d.sessions<=0: return
	m.starting=true
	var tree=m.get_tree()
	tree.set_meta("camp_drill",index)
	tree.set_meta("bout_mode","training")
	if tree.change_scene_to_file("res://Arena.tscn")!=OK:
		tree.remove_meta("camp_drill")
		tree.remove_meta("bout_mode")
		m.starting=false
		m.message.text="Could not open training."
