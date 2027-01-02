extends RefCounted

const C=preload("res://career_content.gd")
const World=preload("res://career.gd")
const GOLD=Color("f7c568")
var division=1
var picks=[9,0]
var cards=[]
var kits=[]
var ranked=false
var levels=[]

# Render at double resolution once per portrait. The same imported meshes,
# accents, profile and shorts are used when the arena is built.
static func portrait(m,p,profile,rect,kit,red=false,close=false):
	var image=m.add_at(p,TextureRect.new(),rect.position.x,rect.position.y,rect.size.x,rect.size.y)
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var view=SubViewport.new()
	view.size=Vector2i(rect.size*2.)
	view.own_world_3d=true
	view.transparent_bg=true
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	image.add_child(view)
	image.texture=view.get_texture()
	var f=preload("res://fighter.gd").new()
	view.add_child(f)
	f.body.profile=profile
	if not f.build(red): return image
	f.body.lower.shorts_material.albedo_color=Color(World.SHORTS[kit][1])
	f.rotation.y=-.48 if red else .48
	f.pose(0.,0.)
	# A one-shot viewport can render before the skin buffers arrive.
	if not close: freeze_lower(f.body.lower)
	var camera=Camera3D.new()
	view.add_child(camera)
	camera.position=Vector3(0,1.42 if close else 1.05,-1.63 if close else -3.54)
	camera.look_at(Vector3(0,1.38 if close else .89,0))
	camera.fov=33
	for i in 3:
		var light=DirectionalLight3D.new()
		view.add_child(light)
		light.rotation=Vector3([-.52,-.30,-.42][i],[2.65,-2.16,-.5][i]*(1 if red else -1),0)
		light.light_energy=[1.54,.72,2.2][i]
		light.light_color=[Color("fff0da"),Color("c4d5ff"),Color("ffb580") if red else Color("addfff")][i]
	return image

func cycle(m,side,delta):
	if side<0: division=posmod(division+delta,C.DIVISIONS.size())
	else:
		picks[side]=posmod(picks[side]+delta,33)
		if picks[0]==picks[1]: picks[side]=posmod(picks[side]+delta,33)
	m.show_page("exhibition")

func enter(m):
	if ranked: m.start(true)
	else:
		m.get_tree().set_meta("matchup",{"cards":cards,"division":division,"kits":kits,"levels":levels})
		m.start(false)

func tape(m,career_fight):
	if ranked and not career_fight: kits=[]
	ranked=career_fight
	var p=m.screen
	var world=m.career
	var weight=world.d.division if ranked else division
	var brand=world.promotion().mark if ranked else "HFL"
	var title=ranked and world.d.contract.belt
	levels=[]
	var positions=[]
	var records=[]
	if ranked:
		var id=world.d.contract.id
		cards=[world.d.player,world.d.roster[id]]
		kits=[world.shorts_index,cards[1].kit]
		levels=[world.overall(-1),world.overall(id)]
		positions=[world.rank_label(-1),world.rank_label(id)]
		records=["%d-%d-%d"%[world.wins,world.losses,world.draws],"%d-%d"%[cards[1].w,cards[1].l]]
	else:
		cards=[]
		for pick in picks:
			var f=C.roster_entry(weight,pick)
			cards.append(f)
			levels.append(50+11*(pick/11)+2*(11-pick%11))
			positions.append("Exhibition")
			records.append("%d-%d"%[f.w,f.l])
		if kits.is_empty() or kits[0]==kits[1]:
			kits=[randi_range(0,19),randi_range(0,19)]
	kits[1]=World.contrast_kit(kits[0],kits[1])
	m.pic(p,"arena",0,0,1280,720,Color("717984ba"))
	m.wash(p,0,0,1280,720,Color("090e14cb"),Color("06090dfd"))
	m.wash(p,0,70,570,495,Color("225ba75a"),Color("134ab000"),true)
	m.wash(p,710,70,570,495,Color("c8263600"),Color("bf2d385c"),true)
	m.text(p,"TALE OF THE TAPE",64,27,500,28,m.WHITE,true)
	m.text(p,"3 ROUNDS     /     1 MIN",730,35,305,16,m.MUTED,true,HORIZONTAL_ALIGNMENT_RIGHT)
	m.button(p,"Return",1060,27,156,46,m.TILE,m.show_page.bind("career" if ranked else "home"),"Back    Esc",17)
	m.panel(p,64,88,1152,1,Color("74829377"),0)
	for i in 2:
		var f=cards[i]
		var x=12 if i==0 else 766
		var art=portrait(m,p,f,Rect2(x,89,502,458),kits[i],i==1,true)
		var home=art.position
		art.position.x+=(-50 if i==0 else 50)
		art.modulate.a=.12
		var intro=art.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		intro.tween_property(art,"position",home,.44)
		intro.tween_property(art,"modulate:a",1.,.32)
		m.wash(p,x,319,502,183,Color("080b0f00"),Color("080b0fff"))
		m.panel(p,x,501,502,47,Color("080b0f"),0)
		var name_size=36 if f.name.length()<=16 else 27
		var color=Color("70b5ff") if i==0 else Color("ff776f")
		m.panel(p,x+68,422,366,33,Color("080b0fdb"),3)
		m.text(p,"%s    /    %s"%[positions[i].to_upper(),C.COUNTRIES[f.country].to_upper()],x+69,426,364,15,color,true,HORIZONTAL_ALIGNMENT_CENTER)
		m.text(p,f.name.to_upper(),x,456,502,name_size,m.WHITE,true,HORIZONTAL_ALIGNMENT_CENTER)
		m.text(p,C.STYLES[f.style].to_upper(),x,515,502,16,m.MUTED,true,HORIZONTAL_ALIGNMENT_CENTER)
		if not ranked:
			m.button(p,"PrevF"+str(i),x+85,568,56,46,m.TILE,cycle.bind(m,i,-1),"<")
			m.text(p,"FIGHTER  %02d / 33"%(picks[i]+1),x+144,579,214,15,m.WHITE,true,HORIZONTAL_ALIGNMENT_CENTER)
			m.button(p,"NextF"+str(i),x+361,568,56,46,m.TILE,cycle.bind(m,i,1),">")
	var panel=m.panel(p,466,110,348,432,Color("101720f8"),3)
	m.panel(panel,0,0,348,4,GOLD,0)
	m.text(panel,brand,0,13,348,39,GOLD,true,HORIZONTAL_ALIGNMENT_CENTER)
	m.text(panel,C.DIVISIONS[weight].to_upper()+(" TITLE" if title else " BOUT"),0,74,348,16,m.WHITE,true,HORIZONTAL_ALIGNMENT_CENTER)
	if not ranked:
		m.button(panel,"Lighter",9,28,44,40,m.TILE,cycle.bind(m,-1,-1),"<")
		m.button(panel,"Heavier",295,28,44,40,m.TILE,cycle.bind(m,-1,1),">")
	var rows=[["OVERALL",levels],["RECORD",records],["AGE",[cards[0].age,cards[1].age]],["HEIGHT",["%d cm"%cards[0].cm,"%d cm"%cards[1].cm]],["REACH",["%d cm"%roundi(cards[0].cm*176./177.),"%d cm"%roundi(cards[1].cm*176./177.)]]]
	for j in rows.size():
		var y=114+52*j
		m.panel(panel,0,y,348,50,Color("242e3b" if j%2==0 else "1b2330"),0)
		m.text(panel,rows[j][0],94,y+15,160,14,m.MUTED,true,HORIZONTAL_ALIGNMENT_CENTER)
		for i in 2:
			m.text(panel,str(rows[j][1][i]),i*233,y+7,115,23,GOLD if j==0 else m.WHITE,true,HORIZONTAL_ALIGNMENT_CENTER)
	m.text(panel,"DIVISION LIMIT    /    %d LB"%C.LIMITS[weight],0,385,348,16,GOLD,true,HORIZONTAL_ALIGNMENT_CENTER)
	m.button(p,"StartFight",466,568,348,60,m.RED,enter.bind(m),"START FIGHT",22).grab_focus()
	m.text(p,"ENTER    /    FIGHT" if ranked else "Use the arrows beside HFL to switch divisions.",0,666,1280,16,m.MUTED,false,HORIZONTAL_ALIGNMENT_CENTER)

# Snapshot the two skinned meshes at the same pose as the rigid upper body.
# Keep the original rig and shared mesh resources untouched.
static func freeze_lower(rig):
	for part in rig.get_children():
		var transforms=[]
		for j in part.skin.get_bind_count():
			transforms.append(rig.get_bone_pose(part.skin.get_bind_bone(j))*part.skin.get_bind_pose(j))
		var frozen=ArrayMesh.new()
		for surface in part.mesh.get_surface_count():
			var a=part.mesh.surface_get_arrays(surface)
			var v=a[Mesh.ARRAY_VERTEX]
			var n=a[Mesh.ARRAY_NORMAL]
			var joints=a[Mesh.ARRAY_BONES]
			var weights=a[Mesh.ARRAY_WEIGHTS]
			var stride=weights.size()/v.size()
			for i in v.size():
				var point=Vector3.ZERO
				var normal=Vector3.ZERO
				for j in range(i*stride,(i+1)*stride):
					if weights[j]<=0.: continue
					var t=transforms[joints[j]]
					point+=(t*v[i])*weights[j]
					normal+=(t.basis*n[i])*weights[j]
				v[i]=point
				n[i]=normal.normalized()
			a[Mesh.ARRAY_VERTEX]=v
			a[Mesh.ARRAY_NORMAL]=n
			a[Mesh.ARRAY_BONES]=null
			a[Mesh.ARRAY_WEIGHTS]=null
			frozen.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			frozen.surface_set_material(surface,part.get_active_material(surface))
		part.skeleton=NodePath()
		part.skin=null
		part.mesh=frozen
