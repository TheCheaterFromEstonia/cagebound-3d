extends SceneTree
const World=preload("res://career.gd")
var failures=0
func check(ok,label):
	if not ok:
		failures+=1
		push_error(label)
func _initialize():
	var folder="user://career_tests/"+str(Time.get_ticks_usec())+"-"+str(OS.get_process_id())
	var profile={"name":"Test Pilot","skin":1,"hair":2,"cm":178,"style":0,"form":[]}
	for slot in [1,2,3]:
		var c=World.new(folder)
		check(c.create(slot,profile,slot-1),"Create "+c.error)
		check(not c.create(slot,profile,slot-1),"Slot overwrite")
		c.rng.seed=321
		check(c.join_gym(1),"Gym "+c.error)
		check(c.book(0) and c.cash==185,"Camp fee "+c.error)
		check(c.train_session(0,5) and c.d.skills[0]==65 and c.d.xp[0]==1,"Training")
		var loaded=World.new(folder)
		check(loaded.load_slot(slot) and loaded.d==c.d and loaded.cash==185,"Camp reload "+c.error)
		check(loaded.d.sessions==2 and not loaded.finish(1),"No early payout")
		c=loaded
		c.rng.seed=1234
		var seen={}
		for i in 20:
			if i>0:
				if i==9 and c.rank_of(-1)==0: check(c.vacate(),"Vacate")
				if i==9: check(c.change_league(1),"Transfer")
				check(c.book(0),"Book")
			for j in c.d.sessions: check(c.train_session(3,0),"Recover")
			check(c.ready(),"Ready")
			check(c.finish(1,"ko"),"Result "+c.error)
			check(not c.finish(1),"No double payout")
			check(not seen.has(c.d.event),"Repeated event")
			seen[c.d.event]=true
			var other=World.new(folder)
			check(other.load_slot(slot) and other.d==c.d,"Result reload")
			check(c.settle(1),"Event")
			if i==7: check(c.rank_of(-1)==0 and c.d.belts[0]>0,"Win belt")
		check(c.wins==20 and c.d.belts[1]>0 and c.unlocked()==2,"Promotion and belts")
		check(c.d.history.size()==20 and c.d.fans>0 and c.total_purse>0,"History")
		for i in c.d.ladders:
			check(i.size()==12 and i.count(-1)==1,"Ladder")
		var first=c.ladder()[1]
		var second=c.ladder()[2]
		var third=c.ladder()[3]
		c.d.roster[first].form=[-4]
		c.d.roster[second].form=[1]
		c.d.roster[third].form=[5,5]
		check(c.title_pick()==third,"Recent wins")
		c.d.guarantees[c.d.league]=second
		check(c.title_pick()==second,"Eliminator priority")
		var file=FileAccess.open(c.file_name(slot),FileAccess.WRITE)
		file.store_string("[save]\nversion=0")
		file.close()
		var restored=World.new(folder)
		check(restored.load_slot(slot) and restored.recovered and restored.wins==20,"Load backup")
		check(restored._save(),"Restore primary")
	var legacy_path=folder+"/career.cfg"
	var old=ConfigFile.new()
	old.set_value("career","wins",5)
	old.set_value("career","cash",990)
	old.set_value("career","conditioning",7)
	check(old.save(legacy_path)==OK,"Legacy fixture")
	var digest=FileAccess.get_sha256(legacy_path)
	var imported=World.new(folder+"/import",legacy_path)
	check(imported.legacy and imported.create(2,profile,0,true),"Legacy import")
	check(imported.cash==990 and imported.wins==5 and imported.conditioning==7 and imported.d.league==2,"Legacy stats")
	check(FileAccess.get_sha256(legacy_path)==digest,"Legacy file unchanged")
	# Mixed short-notice outcomes, paid choices, scarcity and competing title claims.
	var mixed=World.new(folder+"/mixed")
	check(mixed.create(1,profile,1),"New career")
	mixed.rng.seed=451
	for i in 24:
		var bet=mixed.d.offers[i%2]
		check(bet.id!=-1 and mixed.book(i%2),"Valid challenger")
		for block in mixed.d.sessions: mixed.train_session(3,0)
		var before=mixed.cash
		var outcome=[-1,0,1,1][i%4]
		var payout=int(bet.purse*[.45,.60,1.][outcome+1])
		check(mixed.finish(outcome) and mixed.cash==before+payout,"Mixed payout")
		check(mixed.settle(0) or mixed.settle(1),"Affordable option")
	check(mixed.wins==12 and mixed.draws==6 and mixed.losses==6,"Mixed record")
	for division in World.Content.DIVISIONS.size():
		var file=World.new(folder+"/classes")
		check(file.create(3,profile,division),"Create division")
		check(file.overall(-1) in range(101),"Player OVR")
		for id in file.ladder(): check(file.overall(id) in range(101),"Rating")
		check(file.book(1) and file.load_slot(3) and file.d.division==division,"Save division")
		check(not file.delete_slot(0) and file.delete_slot(3) and not file.exists(3),"Delete isolated slot and backup")
	for n in 3:
		var slot=World.new(folder+"/old")
		check(slot.create(n+1,profile,n),"Old fixture")
		var cfg=ConfigFile.new()
		var path=slot.file_name(n+1)
		cfg.load(path)
		var original=cfg.get_value("save","world")
		original.skills=[3,0,0]
		cfg.set_value("save","world",original)
		cfg.set_value("save","version",1)
		cfg.save(path)
		check(slot.load_slot(n+1) and slot.d.division==[1,3,5][n],"V1 preserves division")
		check(slot._save() and slot.load_slot(n+1) and slot.d.division==[1,3,5][n],"No double conversion")
	check(mixed.exists(1),"Other saves untouched")
	var sim=World.new(folder+"/all")
	check(sim.create(1,profile,3),"World")
	check(sim.train_session(4,4) and sim.d.bouts==24 and sim.d.skills[3]==61 and sim.d.xp[3]==1,"Open gym")
	var tables={}
	for row in sim.d.results: tables[[row[0],row[1]]]=true
	check(tables.size()==24,"All divisions have results")
	check(sim.choose_rival(9) and sim.book(0) and sim.answer(1),"Press open")
	var reserved=sim.d.roster[sim.d.contract.id].duplicate(true)
	check(sim.load_slot(1) and sim.d.press.size()==2 and sim.rival_id()==9 and sim.d.fans==60,"Rival and media reload")
	for i in 3: sim.train_session(3,0)
	check(reserved==sim.d.roster[sim.d.contract.id],"Opponent cannot fight during camp")
	check(sim.finish(1) and sim.settle(1) and sim.choose_rival(-2) and sim.rival_id()==-2,"Clear rival")
	var v2=ConfigFile.new()
	v2.load(sim.file_name(1))
	var prior=v2.get_value("save","world")
	prior.skills=[3,0,0]
	for key in ["press","rivals","posts","circuit","bouts","results"]: prior.erase(key)
	v2.set_value("save","world",prior)
	v2.set_value("save","version",2)
	v2.save(sim.file_name(1))
	check(sim.load_slot(1) and not sim.recovered and sim.d.skills.size()==4 and sim.d.circuit.size()==8 and sim.wins==1,"V2 migration")
	var v3fixture=ConfigFile.new()
	v3fixture.load(sim.file_name(1))
	var saved=sim.d.duplicate(true)
	saved.skills=[30,12,4,0]
	saved.erase("xp")
	saved.erase("apex_wins")
	v3fixture.set_value("save","version",3)
	v3fixture.set_value("save","world",saved)
	v3fixture.save(sim.file_name(1))
	check(sim.load_slot(1) and not sim.recovered and sim.d.skills==[90,72,64,60] and sim.d.offers==saved.offers,"V3 migration")
	check(sim._save() and sim.load_slot(1) and sim.d.skills==[90,72,64,60],"V4 round trip")
	for style in World.Content.AFFINITY.size():
		var fighter=World.new(folder+"/progress")
		profile.style=style
		check(fighter.create(1,profile,style),"New style")
		check(fighter.overall(-1)==60 and fighter.d.skills.min()==60 and fighter.d.skills.max()==63,"Starting stats")
		for div in 8:
			var group=World.Circuit.group(fighter.d,div)
			for id in 33: check(World.Circuit.rating(group,id) in range(59,64),"Roster start")
		for i in 4:
			for score in [2,3,4,5]:
				for n in 100: fighter.gain_xp(i,score)
				check(fighter.d.skills[i]==[80,90,95,95][score-2],"Score gate")
			for wins in range(1,6):
				fighter.d.apex_wins=wins
				for n in 6: fighter.gain_xp(i,5)
				check(fighter.d.skills[i]==95+wins,"Elite gate")
			fighter.d.apex_wins=0
		check(fighter.overall(-1)==100 and fighter.delete_slot(1),"Cap")
	var elite=World.new(folder+"/elite")
	check(elite.create(1,profile,3),"Create Apex test")
	elite.wins=5
	check(elite.change_league(2),"Move to Apex")
	elite.d.skills=[95,95,95,95]
	for win in range(1,5):
		check(elite.book(1) and elite.train_session(3,0) and elite.finish(1) and elite.settle(1),"Apex result")
		check(elite.load_slot(1) and elite.d.apex_wins==win,"Persist Apex wins")
		for i in 4:
			check(elite.gain_xp(i,4)==0,"No coach bypass")
			for n in 4: elite.gain_xp(i,5)
		check(elite.overall(-1)==95+win,"Elite overall")
	print("Career • eight divisions, 84 bouts, events, slots and backup recovery. Failures ",failures)
	quit(int(failures>0))
