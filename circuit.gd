extends RefCounted

# One fortnightly card per league. Each division supplies one bout.
const C=preload("res://career_content.gd")

static func init(d):
	if d.skills.size()==3: d.skills.append(0)
	if d.has("circuit"): return
	d.rivals=[-2,-2,-2]
	d.posts=[]
	d.circuit=[]
	d.results=[]
	d.bouts=0
	d.press=[]
	d.player.sponsor=d.player.get("sponsor",0)
	for f in d.roster: f.heat=0
	for division in C.DIVISIONS.size():
		if division==d.division:
			d.circuit.append({})
			continue
		var group={"roster":[],"ladders":[],"guarantees":[-2,-2,-2]}
		for i in 33: group.roster.append(C.roster_entry(division,i))
		for league in 3: group.ladders.append(range(league*11,league*11+11))
		d.circuit.append(group)
	post(d,"Welcome",d.player.name+" joins the "+C.DIVISIONS[d.division]+" roster.",-1,d.division,d.league)

static func group(d,division):
	return d if division==d.division else d.circuit[division]

static func post(d,topic,body,id,division,league):
	d.posts.push_front({"week":d.week,"topic":topic,"body":body,"id":id,"division":division,"league":league,"liked":false,"hearts":12+abs(hash(body)%87)+league*135})
	if d.posts.size()>90: d.posts.pop_back()

static func next_up(g,league):
	var list=g.ladders[league]
	var promised=g.guarantees[league]
	if promised!=-2 and promised!=list[0]: return promised
	var best=-2
	var high=-1000
	for rank in range(1,4):
		var id=list[rank]
		var form=g.player.form if id==-1 else g.roster[id].form
		var value=(4-rank)*2
		for i in form.size(): value+=form[i]*(3-i)
		if value>high:
			high=value
			best=id
	return best

static func rating(g,id):
	var league=id/11
	var form=0
	for result in g.roster[id].form: form+=result
	# Existing records predate the career. Develop only from new wins.
	var victories=maxi(0,g.roster[id].w-C.initial_wins(id))
	var growth=mini(36,roundi(5.0*sqrt(victories)*(1.+league*.35)))
	return clampi(C.starting_rating(id)+growth+clampi(form,-4,4),0,100)

static func advance(c,weeks):
	var d=c.d
	for i in weeks:
		d.week+=1
		if d.week%2: continue
		var block=d.week/2
		for div in C.DIVISIONS.size():
			var g=group(d,div)
			for league in 3:
				var seed_value=hash([div,league,block,d.player.name])
				var rng=RandomNumberGenerator.new()
				rng.seed=seed_value
				var list=g.ladders[league]
				var reserved=[-1,g.guarantees[league]]
				if div==d.division and league==d.league:
					if d.contract: reserved.append(d.contract.id)
					if d.contract.get("belt",false): reserved.append(list[0])
				var title=(block+div+league)%5==0 or g.guarantees[league]>=0
				var a=list[0]
				var b=next_up(g,league)
				if not title or block*2-g.roster[a].get("fought",-10)<8 or b==-1 or block*2-g.roster[b].get("fought",-10)<6 or a in reserved or (b==d.contract.get("id",-2) and div==d.division):
					title=false
					var pool=list.slice(1)
					for id in reserved: pool.erase(id)
					var rested=pool.filter(func(id): return d.week-g.roster[id].get("fought",-10)>=8)
					if rested.size()>=2: pool=rested
					var pick=rng.randi_range(0,pool.size()-2)
					a=pool[pick]
					b=pool[pick+1]
				var upset=rng.randf()<clampf(.5+(rating(g,b)-rating(g,a))*.013,.18,.64)
				var win=b if upset else a
				var loss=a if upset else b
				var f=g.roster[win]
				var other=g.roster[loss]
				var method="Decision"
				if rng.randf()<.56: method="Submission" if f.style in [2,5] else "TKO"
				f.fought=d.week
				other.fought=d.week
				f.w+=1
				other.l+=1
				for pair in [[f,5 if list.find(loss)<=3 else 2],[other,-4 if title else -2]]:
					pair[0].form.push_front(pair[1])
					if pair[0].form.size()>3: pair[0].form.pop_back()
				if upset:
					var ai=list.find(a)
					list[list.find(b)]=a
					list[ai]=b
				if title: g.guarantees[league]=-2
				d.bouts+=1
				var summary="%s def. %s  /  %s"%[f.name,other.name,method]
				d.results.push_front([div,league,d.week,summary])
				if d.results.size()>240: d.results.pop_back()
				if title or (div==d.division and league==d.league):
					post(d,"New champion" if title and upset else ("Title defense" if title else "Fight result"),summary,win,div,league)
