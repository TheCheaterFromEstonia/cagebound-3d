extends RefCounted

## One selected world per slot. The original career.cfg is read-only.
const SHORTS = [
	["Navy","254481"],["Crimson","c82b42"],["Gold","efad26"],["Jade","18ab7d"],
	["White","ecece8"],["Graphite","494d55"],["Violet","7746c7"],["Orange","f26725"],
	["Sky","52bbed"],["Rose","e55291"],["Olive","879448"],["Teal","167f89"],
	["Maroon","802238"],["Cobalt","335bea"],["Sand","d2b786"],["Lilac","b88ee9"],
	["Lime","a9d142"],["Copper","af602c"],["Mint","65dbb2"],["Steel","879fbf"]
]
const SAVE_PATH := "user://career.cfg"
const PROMOTIONS := [
	{"name": "Harbor Fight League", "mark": "HFL", "opponent": "Leo Varga", "wins": 0, "win_purse": 180, "loss_purse": 80, "draw_purse": 100},
	{"name": "Northstar Combat", "mark": "NC", "opponent": "Marek Volkov", "wins": 2, "win_purse": 280, "loss_purse": 120, "draw_purse": 150},
	{"name": "Apex Championship", "mark": "APEX", "opponent": "Tomas Rook", "wins": 5, "win_purse": 450, "loss_purse": 180, "draw_purse": 225},
]
const EXHIBITION = PROMOTIONS[0]

var wins := 0
var losses := 0
var draws := 0
var cash := 250
var total_purse := 0
var conditioning := 2
var win_streak := 0
var shorts_index := 0

const Content=preload("res://career_content.gd")
const USER=-1
const NONE=-2
const FORMAT=4
const Circuit=preload("res://circuit.gd")
const Press=preload("res://press_room.gd")
var d={}
var slot=0
var folder="user://careers"
var error=""
var recovered=false
var legacy=false
var rng=RandomNumberGenerator.new()

func _init(path="user://careers",old_path=SAVE_PATH):
	folder=path
	rng.randomize()
	legacy=(folder=="user://careers" or old_path!=SAVE_PATH) and FileAccess.file_exists(old_path)
	if legacy:
		var old=ConfigFile.new()
		legacy=old.load(old_path)==OK and old.has_section("career")
		if legacy:
			for field in FIELDS: set(field,maxi(0,int(old.get_value("career",field,get(field)))))
			shorts_index=clampi(shorts_index,0,SHORTS.size()-1)
			conditioning=clampi(conditioning,2,10)

const FIELDS=["wins","losses","draws","cash","total_purse","conditioning","win_streak","shorts_index"]

func file_name(n):
	return folder+"/slot_%d.cfg"%n

func exists(n):
	return FileAccess.file_exists(file_name(n)) or FileAccess.file_exists(file_name(n)+".bak")

func _read(path):
	if not FileAccess.file_exists(path): return {}
	var config=ConfigFile.new()
	if config.load(path)!=OK: return {}
	var version=config.get_value("save","version",0)
	if version not in [1,2,3,FORMAT]: return {}
	var world=config.get_value("save","world",{})
	var stats=config.get_value("save","stats",{})
	if not (world is Dictionary and stats is Dictionary and stats.has_all(FIELDS)): return {}
	if not world.has_all(["player","roster","ladders","guarantees","offers","contract","division","league","week","gym","fatigue","fans","skills","log","ledger","event","deck","coach","sessions","belts","history","last","saved"]): return {}
	if not (world.roster is Array and world.ladders is Array and world.player is Dictionary): return {}
	if world.roster.size()!=33 or world.ladders.size()!=3: return {}
	if world.league not in range(3) or world.division not in range(Content.DIVISIONS.size()) or world.gym not in range(Content.GYMS.size()): return {}
	if stats.shorts_index not in range(SHORTS.size()) or world.event not in range(-1,Content.EVENTS.size()): return {}
	if not (world.contract is Dictionary and world.offers is Array and world.skills is Array and world.skills.size() in [3,4]): return {}
	if world.contract and not world.contract.has_all(["id","purse","weeks","stake","belt","eliminator"]): return {}
	if world.event<0 and not world.contract and world.offers.size()!=2: return {}
	for offer in world.offers+([world.contract] if world.contract else []):
		if not (offer is Dictionary and offer.has_all(["id","purse","weeks","stake","belt","eliminator"]) and offer.id in range(33)): return {}
	for i in 3:
		var ladder_ids=world.ladders[i]
		if not (ladder_ids is Array and ladder_ids.size()==12 and USER in ladder_ids): return {}
		for id in range(i*11,i*11+11):
			if id not in ladder_ids: return {}
	for f in world.roster+[world.player]:
		if not (f is Dictionary and f.has_all(["name","cm","style","skin","hair","form"])): return {}
		if f.style not in range(6) or f.skin not in range(6) or f.hair not in range(Content.HAIR.size()): return {}
	# V1 stored 135, 155 and 185 as indices zero through two.
	# Convert only in memory until the next successful autosave.
	if version==1:
		if world.division not in range(3): return {}
		world.division=[1,3,5][world.division]
	for id in range(USER,33):
		var f=world.roster[id] if id!=USER else world.player
		f.merge({"age":24 if id==USER else 22+id%16,"country":0 if id==USER else id%Content.COUNTRIES.size(),
			"dye":0,"beard":0 if f.hair in [2,3,5] else 2})
		if f.country not in range(Content.COUNTRIES.size()) or f.dye not in range(Content.DYES.size()) or f.beard not in range(3): return {}
	if version>=3:
		if not world.has_all(["rivals","press","posts","results","bouts","circuit"]) or world.skills.size()!=4: return {}
		if world.circuit.size()!=8 or world.rivals.size()!=3: return {}
		for div in 8:
			if div==world.division: continue
			var group=world.circuit[div]
			if not group.has_all(["roster","ladders","guarantees"]) or group.roster.size()!=33 or group.ladders.size()!=3: return {}
			for level in 3:
				var ids=group.ladders[level].duplicate()
				ids.sort()
				if ids!=range(level*11,level*11+11): return {}
	else:
		world.erase("circuit")
		Circuit.init(world)
	for value in world.skills:
		if typeof(value)!=TYPE_INT or value<0 or value>(30 if version<4 else 100): return {}
	if version<4:
		# Legacy XP was capped at 30. Reserve the elite band for live drills.
		for i in 4: world.skills[i]=60+world.skills[i]
		world.xp=[0,0,0,0]
		world.apex_wins=world.history.filter(func(row): return row.begins_with("WIN   ") and "   /   APEX   /   " in row).size()
	if not (world.get("xp") is Array and world.xp.size()==4 and world.get("apex_wins") is int and world.apex_wins>=0): return {}
	for i in 4:
		if not world.xp[i] is int or world.xp[i]<0 or world.xp[i]>=xp_cost(world.skills[i]): return {}
	return {"world":world,"stats":stats,"migrated":version<3}

# The hub calls this only from the named slot's confirmation screen.
func delete_slot(n):
	if n not in [1,2,3] or not exists(n): return false
	for suffix in [".tmp",".bak",""]:
		var path=file_name(n)+suffix
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path)!=OK: return false
	if slot==n:
		slot=0
		d={}
	return not exists(n)

func load_slot(n):
	if n<1 or n>3: return false
	var record=_read(file_name(n))
	recovered=record.is_empty()
	if recovered: record=_read(file_name(n)+".bak")
	if record.is_empty():
		error="Could not read this save or its backup."
		return false
	slot=n
	d=record.world
	if record.get("migrated",false):
		if d.contract: Press.prepare(self)
		elif d.event<0: make_offers()
	for field in FIELDS: set(field,record.stats[field])
	error=""
	return true

func _save():
	if slot==0: return false
	error="Save failed. Check free space and retry before leaving."
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK: return false
	var path=file_name(slot)
	var config=ConfigFile.new()
	var stats={}
	for field in FIELDS: stats[field]=get(field)
	d.saved=Time.get_datetime_string_from_system(false,true)
	config.set_value("save","version",FORMAT)
	config.set_value("save","stats",stats)
	config.set_value("save","world",d)
	if config.save(path+".tmp")!=OK or _read(path+".tmp").is_empty(): return false
	# Keep the last readable generation even if the primary was damaged.
	if not recovered and not _read(path).is_empty():
		if DirAccess.rename_absolute(path,path+".bak")!=OK: return false
	if DirAccess.rename_absolute(path+".tmp",path)!=OK: return false
	recovered=false
	error=""
	return true

func create(n,profile,division,import_old=false):
	if n<1 or n>3 or exists(n) or (import_old and not legacy): return false
	if not import_old:
		wins=0
		losses=0
		draws=0
		cash=250
		total_purse=0
		conditioning=2
		win_streak=0
		shorts_index=0
	slot=n
	if not import_old: shorts_index=clampi(profile.get("kit",0),0,SHORTS.size()-1)
	var league_id=unlocked()
	d={"player":profile.duplicate(true),"division":division,"league":league_id,
		"roster":[],"ladders":[],"guarantees":[NONE,NONE,NONE],"offers":[],"contract":{},
		"week":1,"gym":0,"fatigue":0,"fans":wins*120,"skills":[60,60,60+(conditioning-2)*5,60],"xp":[0,0,0,0],"apex_wins":0,
		"log":[],"ledger":[],"event":-1,"deck":[],"coach":0,"sessions":0,
		"belts":[0,0,0],"history":[],"last":NONE,"saved":""}
	Circuit.init(d)
	d.player.merge({"age":24,"country":0,"dye":0,"beard":2})
	var affinity=Content.AFFINITY[profile.style]
	d.skills[affinity]=mini(100,d.skills[affinity]+3)
	conditioning=clampi(2+(d.skills[2]-60)/5,2,10)
	for i in 33: d.roster.append(Content.roster_entry(division,i))
	for i in 3:
		var ranks=range(11*i,11*i+11)
		ranks.append(USER)
		d.ladders.append(ranks)
	log_entry("Signed with "+league()+". Welcome to Dockside MMA.")
	make_offers()
	return _save()

func unlocked():
	return 2 if wins>=5 else (1 if wins>=2 else 0)

func promotion():
	return PROMOTIONS[d.league if not d.is_empty() else unlocked()]

func league():
	return promotion().name

func record_text():
	return "%d-%d-%d | $%d purse"%[wins,losses,draws,total_purse]

func opponent_name():
	if d.is_empty(): return promotion().opponent
	if d.contract.is_empty(): return "Open offers"
	return d.roster[d.contract.id].name

func division_name():
	return Content.DIVISIONS[d.division] if not d.is_empty() else "Bantamweight"

func fighter_name(i):
	return d.player.name if i==USER else d.roster[i].name

func ladder():
	return d.ladders[d.league]

func rank_of(i):
	return ladder().find(i)

func rank_label(i):
	return "Champion" if rank_of(i)==0 else "#%d"%rank_of(i)

func overall(id):
	if id==USER:
		return (d.skills[0]+d.skills[1]+d.skills[2]+d.skills[3])/4
	return Circuit.rating(d,id)

func difficulty():
	var level=unlocked() if d.is_empty() else d.league
	if d.is_empty() or d.contract.is_empty(): return [.82,.96,1.10][level]
	return clampf(.82+(overall(d.contract.id)-50)*.0085,.78,1.25)

func select_shorts(delta):
	shorts_index=posmod(shorts_index+delta,SHORTS.size())
	return _save()

func log_entry(line):
	d.log.push_front("W%d   %s"%[d.week,line])
	if d.log.size()>60: d.log.pop_back()

func transact(amount,why):
	cash+=amount
	d.ledger.push_front([d.week,why,amount,cash])
	if d.ledger.size()>80: d.ledger.pop_back()

func change_league(index):
	if index<0 or index>unlocked() or index==d.league or not d.contract.is_empty() or d.event>=0: return false
	if rank_of(USER)==0 or d.guarantees[d.league]==USER: return false
	d.league=index
	log_entry("Signed with "+league())
	make_offers()
	return _save()

func vacate():
	if d.event>=0 or not d.contract.is_empty() or rank_of(USER)!=0: return false
	var ranks=ladder()
	var successor=title_pick()
	ranks.pop_front()
	ranks.erase(successor)
	ranks.push_front(successor)
	d.guarantees[d.league]=NONE
	ranks.insert(3,USER)
	log_entry("Vacated the "+promotion().mark+" belt.")
	return _save_after_offers()

func remember(id,quality):
	var form=d.player.form if id==USER else d.roster[id].form
	form.push_front(quality)
	if form.size()>3: form.pop_back()

func title_pick():
	return Circuit.next_up(d,d.league)

func rival_id():
	return d.rivals[d.league]

func choose_rival(id):
	if id!=NONE and (id==USER or id not in ladder()): return false
	var old=rival_id()
	if old==id: return false
	if old!=NONE: d.roster[old].heat=0
	d.rivals[d.league]=id
	if id!=NONE:
		d.roster[id].heat=1
		Circuit.post(d,"Callout",d.player.name+" calls out "+fighter_name(id)+".",id,d.division,d.league)
	if not d.contract and d.event<0: make_offers()
	return _save()

func answer(index):
	if not d.contract or not d.press or index not in range(3): return false
	var lines=Press.lines(self)
	var id=d.contract.id
	d.fans+=[30,60,40][index]
	d.fatigue=clampi(d.fatigue+[-3,3,0][index],0,100)
	if id==rival_id(): d.roster[id].heat=clampi(d.roster[id].heat+[-1,2,0][index],1,10)
	Circuit.post(d,"Press room",lines[0]+"\n"+lines[index+1],USER,d.division,d.league)
	d.press.pop_front()
	return _save()

func like(index):
	if index not in range(d.posts.size()): return false
	d.posts[index].liked=not d.posts[index].liked
	return _save()

func make_offers():
	d.offers=[]
	var r=rank_of(USER)
	var ranks=ladder()
	var shot=title_pick()
	var challenger=shot if r==0 else ranks[0]
	var title=r==0 or shot==USER
	var locked=d.guarantees[d.league]!=NONE
	var target=challenger if title else ranks[maxi(1,r-2)]
	if target==USER: target=ranks[2]
	var rival=rival_id()
	var alt=ranks[maxi(1,r-4)]
	if rival!=NONE and rival!=target and rank_of(rival)>0 and abs(rank_of(rival)-r)<=4: alt=rival
	if alt==USER or alt==target:
		for candidate in ranks.slice(1):
			if candidate not in [USER,target]:
				alt=candidate
				break
	if r==0 or (title and locked): alt=target
	for i in 2:
		var id=target if i==0 else alt
		var belt=title and id==target
		var eliminator=not belt and not locked and r<=4 and rank_of(id)<=4 and (i==0 or title)
		var heat=d.roster[id].heat
		var stake="Title fight" if belt else ("Eliminator" if eliminator else ("Grudge match" if heat>=3 else "Ranked bout"))
		var purse=int(promotion().win_purse*(1.+i*.55+int(belt)*1.25+int(eliminator)*.40)+mini(600,d.fans/12)+heat*12)
		d.offers.append({"id":id,"purse":purse,"weeks":6 if i==0 else 2,"belt":belt,"eliminator":eliminator,"stake":stake})

func _save_after_offers():
	make_offers()
	return _save()

func book(index):
	if d.event>=0 or not d.contract.is_empty() or index<0 or index>=d.offers.size(): return false
	var gym=Content.GYMS[d.gym]
	if cash<gym[3]: return false
	if gym[3]>0: transact(-gym[3],gym[0]+" camp")
	d.contract=d.offers[index].duplicate()
	d.sessions=d.contract.weeks/2
	d.coach=d.gym
	d.offers.clear()
	Press.prepare(self)
	Circuit.post(d,"Fight signed",d.player.name+" vs "+opponent_name()+"  /  "+d.contract.stake,d.contract.id,d.division,d.league)
	log_entry("Booked "+opponent_name()+" • "+d.contract.stake)
	return _save()

func join_gym(index):
	if not d.contract.is_empty() or index<0 or index>=Content.GYMS.size(): return false
	d.gym=index
	d.coach=index
	return _save()

# Only live drills can progress beyond 80. Check before adding coach XP.
static func xp_cost(value):
	if value>=95: return 18
	if value>=90: return 12
	if value>=80: return 8
	if value>=70: return 5
	return 3

func minimum_score(value):
	if value>=95: return 5
	if value>=90: return 4
	if value>=80: return 3
	return 1

func requirement(i):
	var value=d.skills[i]
	if value>=100: return "MAX"
	if value>=95 and d.apex_wins<value-94: return "%d APEX wins"%(value-94) if value>95 else "1 APEX win"
	if value>=80: return "%d/5"%minimum_score(value)
	return ""

func gain_xp(i,score):
	var value=d.skills[i]
	if score<minimum_score(value) or value>=100 or (value>=95 and d.apex_wins<value-94): return 0
	var coach=d.coach if d.contract else d.gym
	var bonus=Content.COACH_XP[coach] if Content.GYMS[coach][2]==i else 0
	var gain=mini(5,score)+bonus
	var total=d.xp[i]+gain
	while value<100 and total>=xp_cost(value):
		total-=xp_cost(value)
		value+=1
		if value in [80,90,95,100]:
			gain-=total
			total=0
			break
	d.skills[i]=value
	d.xp[i]=total
	return gain

func train_session(drill,score):
	var free=d.contract.is_empty()
	if d.event>=0 or (not free and d.sessions<=0) or drill not in range(5): return false
	if not free: d.sessions-=1
	Circuit.advance(self,2)
	if free: make_offers()
	# Keep the original rest action (3) compatible with older callers.
	if drill==3:
		d.fatigue=maxi(0,d.fatigue-28)
		log_entry("Recovery block • fatigue now %d%%"%d.fatigue)
	else:
		if drill==4: drill=3
		var gain=gain_xp(drill,score)
		d.fatigue=mini(100,d.fatigue+13)
		conditioning=clampi(2+(d.skills[2]-60)/5,2,10)
		log_entry("%s • %d/5 correct • +%d XP"%[Content.DRILLS[drill],score,gain])
	return _save()

func ready():
	return not d.is_empty() and not d.contract.is_empty() and d.sessions==0

func quality(i):
	return clampf((d.skills[i]-60)/40.,0.,1.)

func stamina_bonus():
	if d.is_empty(): return clampf((conditioning-2)*.025,0.,.20)
	return quality(2)*.2-d.fatigue*.0016

func draw_event():
	if d.deck.is_empty():
		d.deck=range(Content.EVENTS.size())
		for i in range(d.deck.size()-1,0,-1):
			var other=rng.randi_range(0,i)
			var tmp=d.deck[i]
			d.deck[i]=d.deck[other]
			d.deck[other]=tmp
	d.event=d.deck.pop_back()

func settle(index):
	if d.event<0 or index not in [0,1]: return false
	var option=Content.EVENTS[d.event][2+index]
	if cash+option[1]<0: return false
	if option[1]!=0: transact(option[1],option[0])
	d.fans+=option[2]
	d.fatigue=clampi(d.fatigue+option[3],0,100)
	var foe=d.roster[d.last]
	if rival_id()==d.last: foe.heat=clampi(foe.heat+option[4],1,10)
	log_entry(foe.name+" / "+option[0]+" • +%d fans"%option[2])
	Circuit.post(d,"Around camp",Content.EVENTS[d.event][0]+"  /  "+option[0],USER,d.division,d.league)
	d.event=-1
	return _save_after_offers()

func record_pair(winner,loser,belt):
	var ranks=ladder()
	var high=rank_of(winner)
	var low=rank_of(loser)
	remember(winner,5 if low<=3 else (3 if low<=5 else 1))
	remember(loser,-4 if belt else -2)
	if winner!=USER: d.roster[winner].w+=1
	if loser!=USER: d.roster[loser].l+=1
	if high>low:
		ranks.remove_at(high)
		ranks.insert(low,winner)
	elif low<ranks.size()-1:
		ranks.remove_at(low)
		ranks.insert(low+1,loser)

func finish(outcome,method="decision"):
	if not ready() or outcome not in [-1,0,1]: return false
	var fight=d.contract
	var id=fight.id
	var foe=d.roster[id]
	var previous=unlocked()
	var purse=fight.purse
	if outcome>0:
		wins+=1
		if d.league==2: d.apex_wins+=1
		win_streak+=1
		foe.series[0]+=1
		record_pair(USER,id,fight.belt)
		if fight.belt: d.belts[d.league]+=1
	elif outcome<0:
		losses+=1
		win_streak=0
		purse=int(purse*.45)
		foe.series[1]+=1
		record_pair(id,USER,fight.belt)
	else:
		draws+=1
		win_streak=0
		foe.series[2]+=1
		purse=int(purse*.60)
	if fight.belt and outcome!=0: d.guarantees[d.league]=NONE
	if fight.eliminator and outcome!=0:
		d.guarantees[d.league]=USER if outcome>0 else id
	if id==rival_id(): foe.heat=mini(10,foe.heat+(2 if outcome>0 else 3))
	d.last=id
	foe.fought=d.week
	d.fans+=35+maxi(outcome,0)*90+int(method!="decision")*45+foe.heat*9
	d.fatigue=maxi(0,d.fatigue-22)
	transact(purse,"Purse • "+foe.name)
	total_purse+=purse
	var result=["LOSS","DRAW","WIN"][outcome+1]
	var line="%s   %s   /   %s   /   %s   /   $%d"%[result,foe.name,method.to_upper(),promotion().mark,purse]
	if fight.belt: line+="   /   TITLE"
	elif fight.eliminator: line+="   /   ELIMINATOR"
	d.history.push_front(line)
	Circuit.advance(self,1)
	Circuit.post(d,"Title fight" if fight.belt else "Fight night",d.player.name+"  /  "+result+" vs "+foe.name+"  /  "+method.to_upper(),USER,d.division,d.league)
	d.contract={}
	d.press=[]
	if unlocked()>previous: log_entry("Contract unlocked • "+PROMOTIONS[unlocked()].name)
	log_entry(line)
	draw_event()
	return _save()

static func contrast_kit(primary,preferred):
	var a=Color(SHORTS[primary][1])
	for shift in SHORTS.size():
		var i=(preferred+shift)%SHORTS.size()
		var b=Color(SHORTS[i][1])
		if Vector3(a.r-b.r,a.g-b.g,a.b-b.b).length()>.57: return i
	return preferred
