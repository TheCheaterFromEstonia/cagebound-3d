extends Control

# Clubhouse uses the 1280 × 720 design viewport. The fight HUD is a separate scene layer.
const RED = Color("e51e39")
const TILE = Color("19222f")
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
	if target not in ["career","tape"]:
		hub.drill=-1
		hub.tab="Office" if career.slot else "Saves"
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
	panel(screen,62,54,7,37,RED,1)
	text(screen,"Cagebound" if target=="home" else target.capitalize(),87,39,560,45,WHITE,true)
	if page!="home":
		button(screen,"Back",1064,48,152,48,TILE,show_page.bind("home"),"Back    Esc",17)
	else:
		text(screen,"H A R B O R    F I G H T    L E A G U E",750,59,465,15,MUTED,false,HORIZONTAL_ALIGNMENT_RIGHT)
	message = text(screen,"",52,650,1176,17,MUTED,false,HORIZONTAL_ALIGNMENT_CENTER)
	match page:
		"career": career_screen()
		"settings": settings_screen()
		"credits": credits()
		"quit":
			text(screen,"Quit Cagebound?",0,230,1280,50,WHITE,true,HORIZONTAL_ALIGNMENT_CENTER)
			button(screen,"Cancel",385,365,245,65,TILE,show_page.bind("home"),"Stay").grab_focus()
			button(screen,"Quit",650,365,245,65,RED,get_tree().quit,"Quit game")

func home():
	pic(screen,"arena",0,0,1280,720,Color("98a7be99"))
	wash(screen,0,0,1280,720,Color("080c14fc"),Color("0d141d63"),true)
	wash(screen,320,0,960,720,Color("19112200"),Color("91273842"),true)
	var f=preload("res://career_content.gd").roster_entry(3,6) if not career.slot else career.d.player
	broadcast.portrait(self,screen,f,Rect2(526,0,742,720),career.shorts_index if career.slot else 5,true,true)
	wash(screen,0,400,1280,320,Color("060a1000"),Color("06090eff"))
	panel(screen,73,71,55,5,RED,0)
	text(screen,"MIXED MARTIAL ARTS",73,90,480,17,MUTED,true)
	text(screen,"CAGEBOUND",65,117,642,84,WHITE,true)
	var items=[["Exhibition","FIGHT NOW","exhibition"],["CareerMode","CAREER","career"],["Settings","SETTINGS","settings"],["Credits","CREDITS","credits"]]
	for i in items.size():
		var entry=items[i]
		var y=277+i*78
		var b=button(screen,entry[0],72,y,443,68,Color("151e2bf0"),show_page.bind(entry[2]))
		var rail=panel(b,0,0,5,68,Color("465469"),0)
		text(b,"0%d"%(i+1),24,21,59,17,MUTED,true)
		text(b,entry[1],78,12,308,29,WHITE,true)
		arrow(b,397,24)
		b.focus_entered.connect(func(): rail.add_theme_stylebox_override("panel",style(RED,0)))
		b.focus_exited.connect(func(): rail.add_theme_stylebox_override("panel",style(Color("465469"),0)))
		if i==0: b.grab_focus()
	text(screen,"Arrow keys         Enter    Select",74,646,609,16,MUTED)
	button(screen,"Exit",1090,632,126,48,TILE,show_page.bind("quit"),"Exit",17)

func career_screen():
	hub.draw(self)

func _process(dt):
	if page=="career": hub.tick(dt)

func _input(event):
	if page=="career" and event is InputEventKey and event.pressed and not event.echo and hub.key(event.keycode):
		get_viewport().set_input_as_handled()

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
	for key in ["fullscreen","vsync","fps"]:
		var toggle = button(display,key,32,83+["fullscreen","vsync","fps"].find(key)*64,414,52,Color("38393e"),toggle_display.bind(key))
		toggle.text=display_text(key)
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
	text(card,"Cagebound",50,40,400,48,WHITE,true)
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
