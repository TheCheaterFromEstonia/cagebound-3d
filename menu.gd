extends Control

# Clubhouse uses the 1280 × 720 design viewport. The fight HUD is a separate scene layer.
const RED = Color("e51e39")
const TILE = Color("202126")
const WHITE = Color("fafafa")
const MUTED = Color("b9bac3")
var career = preload("res://career.gd").new()
var options = preload("res://game_settings.gd").new()
var title = SystemFont.new()
var body = SystemFont.new()
var art = {}
var page = ""
var screen: Control
var message: Label
var starting := false

func _ready():
	title.font_names = PackedStringArray(["Trebuchet MS","Arial","sans-serif"])
	title.font_weight = 700
	body.font_names = PackedStringArray(["Segoe UI","Arial","sans-serif"])
	body.font_weight = 600
	for key in ["blue","red","arena"]:
		var img = Image.load_from_file("res://board/art-"+key+".webp")
		if img==null or img.is_empty():
			push_error("Missing menu render: "+key)
			continue
		img.generate_mipmaps()
		art[key] = ImageTexture.create_from_image(img)
	var first = get_tree().get_meta("menu_page","home")
	if get_tree().has_meta("menu_page"):
		get_tree().remove_meta("menu_page")
	show_page(first)
	if OS.get_environment("CAGEBOUND_PLAYTEST")=="1":
		test_entry()

func add_at(parent,node,x,y,w,h):
	parent.add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)
	if not (node is BaseButton or node is Slider):
		node.mouse_filter = MOUSE_FILTER_IGNORE
	return node

func style(color,radius=22,border=Color.TRANSPARENT):
	var box = StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	if border.a>0:
		box.set_border_width_all(3)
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
	var radius = 22 if h>100 else 13
	for state in ["normal","hover","pressed","focus","disabled"]:
		var fill = color
		if state=="hover": fill = color.lightened(.08)
		if state=="pressed": fill = color.darkened(.16)
		var box = style(fill,radius)
		if state=="focus":
			box = style(Color.TRANSPARENT,radius+4,WHITE)
			box.set_expand_margin_all(5)
		node.add_theme_stylebox_override(state,box)
		node.add_theme_color_override("font_"+state+"_color",WHITE)
	node.add_theme_color_override("font_color",WHITE)
	node.pressed.connect(callback)
	# A stationary cursor over a new screen must not steal its default Enter action.
	node.gui_input.connect(func(event):
		if event is InputEventMouseMotion and not event.relative.is_zero_approx():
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
	if screen:
		remove_child(screen)
		screen.queue_free()
	page = target
	screen = Control.new()
	screen.name = "Screen"
	add_at(self,screen,0,0,1280,720)
	panel(screen,0,0,1280,720,Color("0c0d10"),0)
	wash(screen,0,0,1280,340,Color("19191e"),Color("19191e00"))
	panel(screen,62,54,10,39,RED,4)
	text(screen,"Cagebound" if target=="home" else target.capitalize(),87,39,560,45,WHITE,true)
	if page!="home":
		button(screen,"Back",1064,48,152,48,TILE,show_page.bind("home"),"Back    Esc",17)
	else:
		text(screen,"H A R B O R    F I G H T    L E A G U E",750,59,465,15,MUTED,false,HORIZONTAL_ALIGNMENT_RIGHT)
	message = text(screen,"",52,650,1176,17,MUTED,false,HORIZONTAL_ALIGNMENT_CENTER)
	match page:
		"home": home()
		"exhibition": exhibition()
		"career": career_screen()
		"settings": settings_screen()
		"credits": credits()
		"quit":
			text(screen,"Quit Cagebound?",0,230,1280,50,WHITE,true,HORIZONTAL_ALIGNMENT_CENTER)
			button(screen,"Cancel",385,365,245,65,TILE,show_page.bind("home"),"Stay").grab_focus()
			button(screen,"Quit",650,365,245,65,RED,get_tree().quit,"Quit game")

func home():
	var hero = button(screen,"Exhibition",64,142,626,470,Color("26282e"),show_page.bind("exhibition"))
	# Keep cutouts and the arena inside the rounded frame.
	pic(hero,"arena",2,30,622,418,Color("a599acaa"))
	wash(hero,2,28,622,280,Color("26282e"),Color("26282e00"))
	pic(hero,"blue",33,133,266,335)
	pic(hero,"red",382,122,187,346)
	wash(hero,2,350,622,98,Color("26282e00"),Color("26282e"))
	panel(hero,20,448,586,22,Color("26282e"),0)
	text(hero,"Exhibition",33,19,450,50,WHITE,true)
	text(hero,"Bantamweight   /   3 rounds",36,90,480,18,MUTED)
	arrow(hero,567,42)
	var card = button(screen,"CareerMode",712,142,504,274,RED,show_page.bind("career"))
	text(card,"Career Mode",30,22,420,39,WHITE,true)
	arrow(card,451,39)
	text(card,career.league(),32,83,430,19)
	panel(card,32,151,438,1,Color("ffffff60"),0)
	text(card,"RECORD",32,176,200,14,Color("ffdae1"))
	text(card,"%d – %d – %d"%[career.wins,career.losses,career.draws],32,199,210,29,WHITE,true)
	text(card,"NEXT OPPONENT",225,176,250,14,Color("ffdae1"))
	text(card,career.opponent_name(),225,199,250,29,WHITE,true)
	button(screen,"Settings",712,438,241,174,TILE,show_page.bind("settings"),"Settings",30)
	button(screen,"Credits",975,438,241,174,TILE,show_page.bind("credits"),"Credits",30)
	text(screen,"Arrow keys   Navigate         Enter   Select",64,650,550,16,MUTED)
	button(screen,"Exit",1090,641,126,44,TILE,show_page.bind("quit"),"Quit game",16)
	hero.grab_focus()

func exhibition():
	var stage = panel(screen,64,138,1152,477,Color("1c1d22"))
	pic(stage,"arena",90,0,972,477,Color("ffffff61"))
	wash(stage,90,0,300,477,Color("1c1d22"),Color("1c1d2200"),true)
	wash(stage,762,0,300,477,Color("1c1d2200"),Color("1c1d22"),true)
	pic(stage,"blue",27,88,309,389)
	pic(stage,"red",870,88,211,389)
	text(stage,career.EXHIBITION.name,0,46,1152,48,WHITE,true,HORIZONTAL_ALIGNMENT_CENTER)
	text(stage,"Bantamweight    /    3 × 1 min",0,121,1152,20,WHITE,false,HORIZONTAL_ALIGNMENT_CENTER)
	panel(stage,260,203,632,86,Color("101115ed"),16)
	text(stage,"Player",290,217,220,38,WHITE,true,HORIZONTAL_ALIGNMENT_RIGHT)
	text(stage,"VS",530,228,92,25,Color("ff425c"),true,HORIZONTAL_ALIGNMENT_CENTER)
	text(stage,"Varga",642,217,252,38,WHITE,true)
	button(stage,"StartFight",426,350,300,66,RED,start.bind(false),"Start fight",24).grab_focus()
	message.text="Exhibition colors are randomized at the bell."

func career_screen():
	var fighter = panel(screen,64,140,455,470)
	text(fighter,"Player",28,16,400,40,WHITE,true)
	text(fighter,career.league(),30,76,400,19,MUTED)
	pic(fighter,"blue",99,126,272,342)
	wash(fighter,96,405,280,63,Color("20212600"),TILE)
	var sheet = panel(screen,542,140,674,470)
	text(sheet,"Next fight",30,24,290,18,MUTED)
	text(sheet,career.opponent_name(),30,53,380,34,WHITE,true)
	text(sheet,"Balance",398,24,240,18,MUTED)
	text(sheet,"$%d"%career.cash,398,53,250,34,WHITE,true)
	text(sheet,"Record    "+career.record_text(),32,127,585,20)
	panel(sheet,32,175,610,1,Color("414249"),0)
	text(sheet,"Conditioning     %d / 10"%career.conditioning,32,206,337,22,WHITE,true)
	button(sheet,"Train",396,195,244,56,Color("42434a"),train,"Train   /   $50")
	text(sheet,"Shorts",32,297,190,20,MUTED)
	var kit = career.SHORTS[career.shorts_index]
	panel(sheet,232,299,26,26,Color(kit[1]),7)
	text(sheet,kit[0],275,296,210,21,WHITE,true)
	button(sheet,"Previous",510,282,60,55,Color("42434a"),shorts.bind(-1),"‹",32)
	button(sheet,"Next",580,282,60,55,Color("42434a"),shorts.bind(1),"›",32)
	button(sheet,"Fight",32,373,608,66,RED,start.bind(true),"Start career fight",23).grab_focus()
	message.text="Bantamweight     /     3 × 1 min"

func train():
	if career.train():
		show_page("career")
		message.text="Training complete. Stamina bonus   +%.1f%%"%(career.stamina_bonus()*100)
	else:
		message.text="Maximum conditioning reached." if career.conditioning>=10 else "Training requires $50."
	screen.find_child("Train",true,false).grab_focus()

func shorts(delta):
	career.select_shorts(delta)
	show_page("career")
	screen.find_child("Next" if delta>0 else "Previous",true,false).grab_focus()

func settings_screen():
	var audio = panel(screen,64,140,653,470)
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
		slider.add_theme_stylebox_override("grabber_area",style(RED,4))
		slider.add_theme_stylebox_override("grabber_area_highlight",style(RED,4))
		slider.value_changed.connect(adjust.bind(i,reading))
		add_at(audio,slider,239,y-3,296,38)
		if i==0: slider.grab_focus()
	var display = panel(screen,738,140,478,470)
	text(display,"Display",32,23,416,38,WHITE,true)
	for key in ["fullscreen","vsync"]:
		var toggle = button(display,key,32,111 if key=="fullscreen" else 188,414,60,Color("38393e"),toggle_display.bind(key))
		toggle.text=display_text(key)
	text(display,"Controls",32,283,415,22,WHITE,true)
	text(display,"Move   WASD      Guard   Shift      Body   Space",32,330,421,17,MUTED)
	text(display,"Jab / Cross   Mouse      Hooks   Q / E",32,365,421,17,MUTED)
	text(display,"Kicks   R / F      Head   Shift + F      Shoot   T",32,400,421,17,MUTED)
	message.text="Changes save automatically."

func display_text(key):
	return ("Full screen" if key=="fullscreen" else "VSync")+"     /     "+("On" if options.get(key) else "Off")

func toggle_display(key):
	options.set(key,not options.get(key))
	screen.find_child(key,true,false).text = display_text(key)
	options.apply_display()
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
	text(card,"Cagebound",50,40,400,48,WHITE,true)
	panel(card,52,136,68,6,RED,3)
	var lines = [["Game direction","Valter"],["Engine","Godot 4.8"],["Character tools","Blender"],["Sound tools","ElevenLabs"]]
	for i in lines.size():
		text(card,lines[i][0],52,185+i*58,230,20,MUTED)
		text(card,lines[i][1],302,183+i*58,245,23,WHITE,true)
	screen.get_node("Back").grab_focus()

func start(ranked):
	if starting: return
	starting = true
	get_tree().set_meta("bout_mode","career" if ranked else "exhibition")
	if get_tree().change_scene_to_file("res://Arena.tscn")!=OK:
		starting = false
		get_tree().remove_meta("bout_mode")
		message.text = "Could not load the arena."

func _unhandled_key_input(event):
	if event.is_pressed() and not event.is_echo() and event.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		show_page("quit" if page=="home" else "home")

func test_entry():
	# Drive the same focused buttons as the player in the opt-in packaged check.
	for expected in ["home","exhibition"]:
		await RenderingServer.frame_post_draw
		if page!=expected or art.size()!=3:
			push_error("Unexpected menu screen: "+page)
			get_tree().quit(1)
			return
		screen.find_child("Exhibition" if expected=="home" else "StartFight",true,false).grab_focus()
		for down in [true,false]:
			var key = InputEventKey.new()
			key.keycode = KEY_ENTER
			key.pressed = down
			Input.parse_input_event(key)
		Input.flush_buffered_events()
