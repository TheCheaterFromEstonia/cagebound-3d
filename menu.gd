extends Control

# Clubhouse uses the 1280 × 720 design viewport. The fight HUD is a separate scene layer.
const RED = Color("e6234a")
const TILE = Color("20202ff2")
const WHITE = Color("fafafa")
const MUTED = Color("c7c6db")
var career = preload("res://career.gd").new()
var options = preload("res://game_settings.gd").new()
var title = SystemFont.new()
var body = SystemFont.new()
var art = {}
var page = ""
var screen: Control
var message: Label
var broadcast=preload("res://fight_broadcast.gd").new()
var hub=preload("res://career_hub.gd").new()
var meter=preload("res://frame_meter.gd").new()
var starting := false

func _ready():
	meter.enabled=options.fps
	add_child(meter)
	if get_tree().has_meta("career_session"):
		career=get_tree().get_meta("career_session")
		if career.slot: hub.tab="Office"
	headline.font_names=PackedStringArray(["Impact","Bahnschrift","Arial"])
	headline.font_italic=true
	title.font_names=PackedStringArray(["Segoe UI","Arial","sans-serif"])
	title.font_weight = 800
	body.font_names = PackedStringArray(["Segoe UI","Arial","sans-serif"])
	body.font_weight = 600
	for key in ["blue","red","arena"]:
		var img = Image.load_from_file("res://art/art-"+key+".webp")
		if img==null or img.is_empty():
			push_error("Missing menu render: "+key)
			continue
		img.generate_mipmaps()
		art[key] = ImageTexture.create_from_image(img)
	var first = get_tree().get_meta("menu_page","home")
	if get_tree().has_meta("menu_page"):
		get_tree().remove_meta("menu_page")
	show_page(first)

func add_at(parent,node,x,y,w,h):
	parent.add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)
	if not (node is BaseButton or node is Slider or node is LineEdit):
		node.mouse_filter = MOUSE_FILTER_IGNORE
	return node

func style(color,radius=22,border=Color.TRANSPARENT):
	var box = StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(mini(5,radius))
	if border.a>0:
		box.set_border_width_all(2)
		box.border_color = border
	return box

func panel(parent,x,y,w,h,color=TILE,radius=22):
	var node = Panel.new()
	node.add_theme_stylebox_override("panel",style(color,radius))
	return add_at(parent,node,x,y,w,h)

func text(parent,caption,x,y,w,sz=18,color=WHITE,bold=false,align=HORIZONTAL_ALIGNMENT_LEFT):
	var label = Label.new()
	label.text = caption
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",title if bold else body)
	label.add_theme_font_size_override("font_size",sz)
	label.add_theme_color_override("font_color",color)
	return add_at(parent,label,x,y,w,sz*1.45)

func pic(parent,key,x,y,w,h,tint=Color.WHITE):
	if not art.has(key):
		return
	var node = TextureRect.new()
	node.texture = art[key]
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_SCALE
	node.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.modulate = tint
	return add_at(parent,node,x,y,w,h)

func wash(parent,x,y,w,h,top,bottom,horizontal=false):
	var ramp = GradientTexture2D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.colors = PackedColorArray([top,bottom])
	ramp.fill_to = Vector2.RIGHT if horizontal else Vector2.DOWN
	var node = TextureRect.new()
	node.texture = ramp
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	return add_at(parent,node,x,y,w,h)

func button(parent,id,x,y,w,h,color,callback,caption="",size_px=20):
	var node = Button.new()
	node.name = id
	node.text = caption
	node.accessibility_name = caption if caption!="" else id.capitalize()
	node.add_theme_font_override("font",title)
	node.add_theme_font_size_override("font_size",size_px)
	var radius = 4
	for state in ["normal","hover","pressed","focus","disabled"]:
		var fill = color
		if state=="hover": fill = color.lightened(.08)
		if state=="pressed": fill = color.darkened(.16)
		var box = style(fill,radius)
		if state=="focus":
			box = style(Color.TRANSPARENT,radius+2,LIME)
			box.set_expand_margin_all(5)
		node.add_theme_stylebox_override(state,box)
		node.add_theme_color_override("font_"+state+"_color",WHITE)
	node.add_theme_color_override("font_color",WHITE)
	node.pressed.connect(callback)
	# A stationary cursor over a new screen must not steal its default Enter action.
	node.gui_input.connect(func(event):
		if event is InputEventMouseMotion and not event.relative.is_zero_approx():
			if get_viewport().gui_get_focus_owner() is LineEdit: return
			node.grab_focus()
	)
	return add_at(parent,node,x,y,w,h)

func arrow(parent,x,y):
	var mark = Line2D.new()
	mark.width = 3
	mark.default_color = WHITE
	mark.points = PackedVector2Array([Vector2(0,20),Vector2(20,0),Vector2(3,0),Vector2(20,0),Vector2(20,17)])
	parent.add_child(mark)
	mark.position = Vector2(x,y)

func show_page(target):
	if session:
		session.close()
		session=null
	if target not in ["career","tape"]:
		hub.tab="Home" if career.slot else "Saves"
		hub.confirm=false
		hub.deleting=0
	if screen:
		remove_child(screen)
		screen.queue_free()
	page = target
	screen = Control.new()
	screen.name = "Screen"
	add_at(self,screen,0,0,1280,720)
	panel(screen,0,0,1280,720,Color("090e15"),0)
	wash(screen,0,0,1280,340,Color("111c29"),Color("111c2900"))
	if target=="home":
		home()
		return
	if target in ["exhibition","tape"]:
		broadcast.tape(self,target=="tape")
		return
	backdrop(screen)
	icon(screen,"cage",60,45,49,LIME,DARK,-.1)
	big(screen,target.to_upper(),123,35,426,43)
	if page!="home":
		button(screen,"Back",1064,48,152,48,TILE,show_page.bind("home"),"Back    Esc",17)
	else:
		text(screen,"H A R B O R    F I G H T    L E A G U E",750,59,465,15,MUTED,false,HORIZONTAL_ALIGNMENT_RIGHT)
	message = text(screen,"",52,650,1176,17,MUTED,false,HORIZONTAL_ALIGNMENT_CENTER)
	match page:
		"career": career_screen()
		"settings": settings_screen()
		"multiplayer": multiplayer_screen()
		"credits": credits()
		"quit":
			text(screen,"Quit Scrapbook?",0,230,1280,50,WHITE,true,HORIZONTAL_ALIGNMENT_CENTER)
			button(screen,"Cancel",385,365,245,65,TILE,show_page.bind("home"),"Stay").grab_focus()
			button(screen,"Quit",650,365,245,65,RED,get_tree().quit,"Quit game")

const LIME=Color("daff47")
const BLUE=Color("44dbff")
const PEACH=Color("ff7b51")
const VIOLET=Color("b89bff")
const GOLD=Color("ffcd53")
const DARK=Color("101018")
var headline=SystemFont.new()

func icon(parent,key,x,y,side,color=WHITE,cut=DARK,tilt=0.):
	var node=preload("res://fight_icons.gd").new()
	node.kind=key
	node.ink=color
	node.fill=cut
	add_at(parent,node,x,y,side,side)
	node.pivot_offset=Vector2.ONE*side*.5
	node.rotation=tilt
	return node

func poster(parent,x,y,w,h,first,last,salt=0.):
	var bg=ColorRect.new()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://fight_print.gdshader")
	mat.set_shader_parameter("low",first)
	mat.set_shader_parameter("high",last)
	mat.set_shader_parameter("seed",salt)
	bg.material=mat
	return add_at(parent,bg,x,y,w,h)

func big(parent,words,x,y,w,sz,color=WHITE,align=HORIZONTAL_ALIGNMENT_LEFT):
	var label=text(parent,words,x,y,w,sz,color,true,align)
	label.add_theme_font_override("font",headline)
	label.clip_text=true
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	return label

func backdrop(parent,hero=false):
	poster(parent,0,0,1280,720,Color("10111c"),Color("29203e"),.1)
	pic(parent,"arena",0,0,1280,720,Color("c0bdd147"))
	wash(parent,0,0,1280,720,Color("0a0913e6"),Color("19101b4d"),true)
	if hero:
		poster(parent,650,0,630,720,Color("422471"),Color("f83150"),.31)
		wash(parent,650,0,410,720,Color("110e1c"),Color("180e2000"),true)
		icon(parent,"cage",673,20,691,Color("ffffff19"),Color("140a220d"),-.21)
	wash(parent,0,460,1280,260,Color("08091400"),Color("080912ed"))

func tile(parent,id,x,y,w,h,action,first,last,salt):
	var b=button(parent,id,x,y,w,h,first,action)
	poster(b,0,0,w,h,first,last,salt)
	var trim=panel(b,0,0,w,h,Color.TRANSPARENT,2)
	trim.add_theme_stylebox_override("panel",style(Color.TRANSPARENT,3,Color("ffffff20")))
	b.focus_entered.connect(func(): trim.add_theme_stylebox_override("panel",style(Color.TRANSPARENT,3,LIME)))
	b.focus_exited.connect(func(): trim.add_theme_stylebox_override("panel",style(Color.TRANSPARENT,3,Color("ffffff20"))))
	return b

func home():
	backdrop(screen,true)
	var f=preload("res://career_content.gd").roster_entry(3,4) if not career.slot else career.d.player
	broadcast.portrait(self,screen,f,Rect2(585,-12,790,745),career.shorts_index if career.slot else 5,true,true)
	wash(screen,520,454,760,266,Color("09091500"),Color("090915fe"))
	icon(screen,"cage",64,47,51,LIME,DARK,-.1)
	text(screen,"MIXED MARTIAL ARTS",131,58,420,18,WHITE,true)
	big(screen,"SCRAPBOOK",57,91,639,108)
	var fight=tile(screen,"Exhibition",65,267,322,211,show_page.bind("exhibition"),Color("a30a46"),Color("ff542c"),.21)
	icon(fight,"glove",164,46,141,Color("ffbd94"),Color("b21c37"),.23)
	text(fight,"EXHIBITION",21,17,263,16,Color("ffdfc8"),true)
	big(fight,"FIGHT",20,53,150,52)
	big(fight,"NOW",20,103,145,52)
	arrow(fight,23,171)
	var career_tile=tile(screen,"CareerMode",405,267,263,211,show_page.bind("career"),Color("4520a6"),Color("9e4bfb"),.43)
	icon(career_tile,"belt",80,52,170,GOLD,Color("29144f"),-.27)
	big(career_tile,"CAREER",20,12,225,47)
	arrow(career_tile,23,171)
	for i in 2:
		var b=button(screen,["Settings","Credits"][i],65+i*311,497,293,76,Color("262638ed"),show_page.bind(["settings","credits"][i]))
		icon(b,"settings" if i==0 else "star",22,20,36,BLUE if i==0 else GOLD,Color("262638"))
		text(b,["SETTINGS","CREDITS"][i],77,22,195,21,WHITE,true)
	button(screen,"Multiplayer",65,593,454,76,Color("155672"),show_page.bind("multiplayer"),"PRIVATE  1v1     /     MULTIPLAYER",19)
	button(screen,"Exit",537,593,131,76,TILE,show_page.bind("quit"),"Exit",17)
	var tag="YOUR FIGHTER" if career.slot else "FEATURED FIGHTER"
	text(screen,tag,760,538,437,15,LIME,true,HORIZONTAL_ALIGNMENT_RIGHT)
	big(screen,f.name.to_upper(),698,558,502,45 if f.name.length()<17 else 34,WHITE,HORIZONTAL_ALIGNMENT_RIGHT)
	text(screen,preload("res://career_content.gd").STYLES[f.style].to_upper()+"     /     "+str(f.cm)+" CM",730,632,468,16,MUTED,true,HORIZONTAL_ALIGNMENT_RIGHT)
	fight.grab_focus()

func career_screen():
	hub.draw(self)

func settings_screen():
	var audio = panel(screen,64,140,653,470)
	panel(audio,0,0,653,4,BLUE,0)
	icon(audio,"settings",563,22,53,BLUE,TILE)
	text(audio,"Audio",32,23,500,38,WHITE,true)
	var names = ["Master volume","Arena crowd","Fight effects","Announcer"]
	for i in names.size():
		var y = 116+i*83
		text(audio,names[i],34,y,216,20)
		var reading = text(audio,str(options.levels[i]),557,y,58,20,WHITE,true,HORIZONTAL_ALIGNMENT_RIGHT)
		var slider = HSlider.new()
		slider.name = options.BUSES[i]
		slider.value = options.levels[i]
		slider.step = 1
		slider.add_theme_stylebox_override("grabber_area",style(BLUE,4))
		slider.add_theme_stylebox_override("grabber_area_highlight",style(BLUE,4))
		slider.value_changed.connect(adjust.bind(i,reading))
		add_at(audio,slider,239,y-3,296,38)
		if i==0: slider.grab_focus()
	var display = panel(screen,738,140,478,470)
	panel(display,0,0,478,4,VIOLET,0)
	icon(display,"bolt",400,18,53,VIOLET,TILE)
	text(display,"Display",32,23,416,38,WHITE,true)
	for key in ["fullscreen","vsync","fps"]:
		var toggle = button(display,key,32,83+["fullscreen","vsync","fps"].find(key)*64,414,52,Color("38393e"),toggle_display.bind(key))
		toggle.text=display_text(key)
		toggle.add_theme_color_override("font_color",LIME if options.get(key) else WHITE)
	text(display,"Controls",32,283,415,22,WHITE,true)
	text(display,"Move   WASD      Guard   Shift      Body   Space",32,330,421,17,MUTED)
	text(display,"Jab / Cross   Mouse      Hooks   Q / E",32,365,421,17,MUTED)
	text(display,"Kicks   R / F      Head   Shift + F      Shoot   T",32,400,421,17,MUTED)
	message.text="Changes save automatically."

func display_text(key):
	return {"fullscreen":"Full screen","vsync":"VSync","fps":"FPS counter"}[key]+"     /     "+("On" if options.get(key) else "Off")

func toggle_display(key):
	options.set(key,not options.get(key))
	screen.find_child(key,true,false).text = display_text(key)
	screen.find_child(key,true,false).add_theme_color_override("font_color",LIME if options.get(key) else WHITE)
	if key=="fps":
		meter.enabled=options.fps
		meter.visible=options.fps
	else: options.apply_display()
	save_options()

func adjust(value,i,reading):
	options.levels[i] = int(value)
	reading.text = str(int(value))
	options.apply_audio()
	save_options()

func save_options():
	message.text = "Settings saved." if options.save()==OK else "Could not save settings."

func credits():
	var card = panel(screen,64,140,1152,470)
	pic(card,"arena",510,0,610,470)
	wash(card,510,0,275,470,TILE,Color("20212600"),true)
	wash(card,985,0,135,470,Color("20212600"),TILE,true)
	text(card,"Scrapbook",50,40,400,48,WHITE,true)
	panel(card,52,136,68,6,RED,3)
	var lines = [["Game direction","Valter"],["Engine","Godot 4.8"],["Character tools","Blender"],["Sound tools","ElevenLabs"]]
	for i in lines.size():
		text(card,lines[i][0],52,185+i*58,230,20,MUTED)
		text(card,lines[i][1],302,183+i*58,245,23,WHITE,true)
	screen.get_node("Back").grab_focus()

func start(ranked):
	if starting or (ranked and (not career.ready() or career.error!='')): return
	starting = true
	get_tree().set_meta("bout_mode","career" if ranked else "exhibition")
	if get_tree().change_scene_to_file("res://Arena.tscn")!=OK:
		starting = false
		get_tree().remove_meta("bout_mode")
		message.text = "Could not load the arena."

func _unhandled_key_input(event):
	if event.is_pressed() and not event.is_echo() and event.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		show_page("quit" if page=="home" else ("career" if page=="tape" else "home"))

const Bout=preload("res://private_bout.gd")
var session
var address:LineEdit

func multiplayer_screen():
	var ip=Bout.local_ip()
	text(screen,"PRIVATE EXHIBITION    /    TAILSCALE",65,142,1070,18,LIME,true)
	panel(screen,65,196,540,370,TILE,12)
	panel(screen,627,196,588,370,TILE,12)
	big(screen,"HOST",99,221,450,52)
	big(screen,"JOIN",661,221,450,52)
	text(screen,"Share your Tailscale IPv4 with one friend.",99,312,488,18,MUTED)
	text(screen,ip if ip!="" else "Connect Tailscale to host",99,367,310,23,BLUE,true)
	var copy_ip=button(screen,"CopyIP",411,359,153,54,Color("155672"),func():
		DisplayServer.clipboard_set(ip)
		message.text="Host IP copied to clipboard."
	,"Copy IP",17)
	copy_ip.disabled=ip.is_empty()
	text(screen,"Enter the host’s Tailscale IPv4 address.",661,312,530,18,MUTED)
	address=LineEdit.new()
	address.placeholder_text="100.x.x.x"
	address.max_length=15
	address.add_theme_font_size_override("font_size",24)
	add_at(screen,address,661,359,517,54)
	address.text_submitted.connect(func(_value): connect_bout(false))
	button(screen,"Host",99,457,465,67,Color("155672"),connect_bout.bind(true),"Host game").grab_focus()
	button(screen,"Join",661,457,517,67,Color("a30a46"),connect_bout.bind(false),"Join game")
	text(screen,"Host starts on the left. Guest starts on the right. Esc leaves the match. Career saves stay offline.",65,593,1155,17,MUTED)
	message.text="Both players need Tailscale connected and the same game build.    /    UDP %d" % Bout.PORT

func connect_bout(server):
	if starting: return
	if session: session.close()
	var ip=Bout.local_ip() if server else address.text.strip_edges()
	session=Bout.new()
	session.open(server,ip)
	if server and ip=="": session.error="No Tailscale IPv4 detected. Connect Tailscale and try again."
	message.text=("Waiting for a guest on "+ip if server else "Connecting to "+ip)+"    /    Esc to cancel"

func _process(dt):
	if not session or starting: return
	session.poll(dt)
	if session.error!="":
		message.text=session.error
		session.close()
		session=null
	elif session.loading:
		var tree=get_tree()
		tree.set_meta("private_bout",session)
		tree.set_meta("bout_mode","private")
		starting=true
		if tree.change_scene_to_file("res://Arena.tscn")!=OK:
			starting=false
			tree.remove_meta("private_bout")
			tree.remove_meta("bout_mode")
			session.error="Could not load the arena."
