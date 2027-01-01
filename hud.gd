extends CanvasLayer

var haze := ColorRect.new()
var overlay := Overlay.new()
var build_tag = preload("res://build_tag.gd").new()
var career = null
var career_enabled := false
var _career_cash := -1
var _career_conditioning := -1
var _career_record := ""
var _career_was_enabled := false

func _ready():
	# Blur only the fight. Keep the scorebug, status and debug text legible.
	haze.material=ShaderMaterial.new()
	haze.material.shader=preload("res://rocked.gdshader")
	haze.mouse_filter=Control.MOUSE_FILTER_IGNORE
	haze.hide()
	add_child(haze)
	haze.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	add_child(build_tag)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE

func refresh(player,cpu,round_no,seconds,message,banner):
	haze.visible=player.rocked>0 and banner.is_empty()
	if haze.visible:
		var fade=smoothstep(0,.12,player.rock_duration-player.rocked)*smoothstep(0,.6,player.rocked)
		haze.material.set_shader_parameter("amount",fade)
	overlay.fighters=[player,cpu]
	overlay.round_no=round_no
	overlay.seconds=ceili(seconds)
	overlay.message=message
	overlay.banner=banner
	build_tag.visible = banner.is_empty()
	for side in 2:
		var f = overlay.fighters[side]
		overlay.note_health(side, f.hp)
	overlay.queue_redraw()

func _process(dt: float) -> void:
	overlay.step(dt)

func set_career(career_data, enabled: bool) -> void:
	if career_data != null and enabled and _career_cash >= 0 and enabled == _career_was_enabled and career_data.record_text() == _career_record:
		if career_data.conditioning > _career_conditioning and career_data.cash < _career_cash:
			var gain: float = (career_data.stamina_bonus() - float(_career_conditioning - 2) / 8.0 * 0.2) * 100.0
			overlay.set_career_notice("TRAINED  /  STAMINA +%.1f%%  /  $50" % gain)
		elif career_data.conditioning == _career_conditioning and career_data.cash == _career_cash:
			if career_data.conditioning >= 10:
				overlay.set_career_notice("CONDITIONING MAXED  /  STAMINA +20%")
			elif career_data.cash < 50:
				overlay.set_career_notice("TRAINING COSTS $50  /  CASH $%d" % career_data.cash)
	if career_data != null:
		_career_cash = career_data.cash
		_career_conditioning = career_data.conditioning
		_career_record = career_data.record_text()
	_career_was_enabled = enabled
	career = career_data
	career_enabled = enabled
	overlay.career = career_data
	overlay.career_enabled = enabled
	# Lock the broadcaster mark to this bout, even if its result unlocks a new promotion.
	var promotion = career_data.promotion() if enabled and career_data != null else Overlay.EXHIBITION
	overlay.promotion_mark = promotion.mark
	overlay.queue_redraw()

class Overlay extends Control:
	const EXHIBITION = preload("res://career.gd").EXHIBITION
	var promotion_mark: String = EXHIBITION.mark
	const RED = Color("ed2339")
	const BLUE = Color("1f88ff")
	const INK = Color("101115")
	const PEARL = Color("f6f5f2")
	const GRAY = Color("bfc2c8")
	var title = SystemFont.new()
	var text_font = SystemFont.new()
	var fighters=[]
	var round_no = 1
	var seconds = 60
	var message = ""
	var banner = ""
	var ground
	var blitz=false
	var show_controls = false
	var career = null
	var career_enabled := false
	var fade := GradientTexture2D.new()
	var hp_target := [100.0, 100.0]
	var hp_tail := [100.0, 100.0]
	var tail_wait := [0.0, 0.0]
	var career_notice := ""
	var career_notice_time := 0.0

	func _ready():
		title.font_names = PackedStringArray(["Impact","Bahnschrift","sans-serif"])
		text_font.font_names = PackedStringArray(["Bahnschrift","Arial","sans-serif"])
		text_font.font_weight=700
		fade.gradient = Gradient.new()
		fade.gradient.colors=PackedColorArray([Color("08090d00"),Color("08090dfb")])
		fade.fill_from = Vector2(.5,0)
		fade.fill_to = Vector2(.5,1)

	func box(x,y,w,h,tint):
		draw_rect(Rect2(x,y,w,h),tint)

	func slash(x,y,w,h,tilt,tint):
		draw_colored_polygon(PackedVector2Array([Vector2(x+tilt,y),Vector2(x+w+tilt,y),Vector2(x+w,y+h),Vector2(x,y+h)]),tint)

	func txt(words,x,y,sz,tint=PEARL,align=0,heavy=false,slant=0.0):
		var face = title if heavy else text_font
		var width = face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
		draw_set_transform_matrix(Transform2D(Vector2.RIGHT,Vector2(-slant,1),Vector2(roundf(x),roundf(y))))
		draw_string(face,Vector2(roundf(-width*(align+1)*.5),0),words,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,tint)
		draw_set_transform_matrix(Transform2D.IDENTITY)

	func logo(x,y,sz):
		txt("CAGE",x,y,sz,PEARL,1,true,.16)
		txt("BOUND",x,y,sz,RED,-1,true,.16)

	func set_career_notice(label: String) -> void:
		career_notice = label
		career_notice_time = 1.8

	func note_health(side: int, hp: float) -> void:
		if hp < hp_target[side] - 0.02:
			tail_wait[side] = 0.24
		elif hp > hp_target[side]:
			hp_tail[side] = hp
		hp_target[side] = hp

	func step(dt: float) -> void:
		career_notice_time = maxf(0.0, career_notice_time - dt)
		for side in 2:
			if tail_wait[side] > 0.0:
				tail_wait[side] = maxf(0.0, tail_wait[side] - dt)
			elif hp_tail[side] > hp_target[side]:
				hp_tail[side] = maxf(hp_target[side], hp_tail[side] - 62.0 * dt)
			else:
				hp_tail[side] = hp_target[side]
		queue_redraw()

	func spaced_label(value: String) -> String:
		var result := ""
		for i in value.length():
			var character := value.substr(i, 1)
			result += "  " if character == " " else character + " "
		return result.strip_edges()

	func opponent_short() -> String:
		if not career_enabled or career == null:
			return "VARGA"
		var parts: PackedStringArray = str(career.opponent_name()).strip_edges().split(" ", false)
		return parts[-1].to_upper() if not parts.is_empty() else "OPPONENT"

	func vitals(side):
		var f = fighters[side]
		var left = side==0
		var x = 56 if left else 924
		var edge = 56 if left else 1224
		var dir = 1 if left else -1
		var accent = BLUE if left else RED
		var tag = "PLAYER" if left else opponent_short()
		slash(edge if left else edge-6,32,6,19,3,accent)
		txt(tag,edge+dir*15,50,22,PEARL,-dir,true,.10)
		var values = [f.energy,f.hp,f.posture]
		var palette = [Color("f6ca51"),Color("df4149"),Color("d4dbe3")]
		for j in 3:
			var width = [300,198,130][j]
			var y = [59,76,88][j]
			var h = [11,7,5][j]
			var amount = clampf(values[j]*.01,0,1)*width
			var start = x if left else edge-width

			box(start-2,y-2,width+4,h+4,Color("08090cca"))
			box(start,y,width,h,Color("3b3939"))
			box(start if left else edge-amount,y,amount,h,palette[j])
			if j == 1:
				var tail_amount: float = clampf(hp_tail[side]*.01, 0.0, 1.0)*width
				if tail_amount > amount:
					if left:
						box(start+amount,y,tail_amount-amount,h,Color("f19b8d"))
					else:
						box(edge-tail_amount,y,tail_amount-amount,h,Color("f19b8d"))
			box(start if left else edge-amount,y,amount,1,Color("ffffff55"))
			if j==0:
				for k in range(1,10):
					box(start+k*30,y,1,h,Color("00000055"))
		if f.rocked>0:
			txt("ROCKED  /  NO GUARD",edge+dir*148,101,12,Color("ffd08d"),-dir,true)
		elif f.guard:
			txt("LOW GUARD" if f.low_guard else "HIGH GUARD",edge+dir*148,101,11,PEARL,-dir)
		elif f.posture<95:
			txt("POSTURE",edge+dir*148,101,11,GRAY,-dir)

	func scoreboard():
		# Deliberately independent of the menu theme. One marker per actual round.
		var gold = Color("ffcb12")
		var paper = Color("f9f9f9")
		var strip = Color("0b0b0cf9")
		box(358,634,564,42,strip)
		box(358,634,564,1,Color("ffffff2a"))
		for i in 2:
			var kit = fighters[i].body.lower.shorts_material.albedo_color
			box(366+i*538,639,10,32,kit)
			txt("PLAYER" if i==0 else opponent_short(),445+i*390,663,20,paper,0,true,.14)
		txt(promotion_mark,544,666,28,paper,0,true,.23)
		txt("%d:%02d" % [seconds/60,seconds%60],618,666,31,paper)
		var x = 678
		for i in range(1,4):
			if i==round_no:
				var outline = PackedVector2Array()
				for corner in [Vector2(9,0),Vector2(25,0),Vector2(34,9),Vector2(34,25),
						Vector2(25,34),Vector2(9,34),Vector2(0,25),Vector2(0,9)]:
					outline.append(Vector2(x,638)+corner)
				draw_colored_polygon(outline,gold)
				txt("R%d" % i,x+17,661,16,Color("101010"))
				x+=40
			else:
				box(x,642,5,26,gold if i<round_no else Color("767678"))
				x+=11
		box(494,679,292,21,strip)
		box(494,679,292,1,Color("ffffff32"))
		txt(spaced_label("BANTAMWEIGHT BOUT"),640,694,12,paper)

	func draw_controls() -> void:
		if show_controls:
			txt("WASD MOVE   SPACE + STRIKE / BODY   SHIFT GUARD   SHIFT + SPACE / BODY GUARD   LMB JAB   RMB CROSS   Q/E HOOKS   R/F KICKS   SHIFT + F HEAD KICK   T SHOOT / SPRAWL",640,713,13,GRAY)
		else:
			txt("TAB / CONTROLS      ESC / PAUSE      M / MENU",640,713,12,GRAY)

	func _draw():
		if fighters.is_empty():
			return
		var intro = banner.begins_with("HARBOR")
		top_fade()
		var ko_heading: String = banner.split("\n")[0].replace(" ", "")
		var ko_result: bool = ko_heading.begins_with("DOUBLEKO") or ko_heading.ends_with("/KO")
		if ko_result:
			draw_ko_result()
			return
		if banner=="":
			vitals(0)
			vitals(1)
			scoreboard()
			if ground and ground.active():
				box(351,567,578,61,Color("090b10eb"))
				txt(ground.prompt(),640,591,15,PEARL,0,true)
				if ground.state==ground.DOWN or (ground.state==ground.SHOT and ground.top==-1):
					box(465,605,350,6,Color("535964"))
					box(465+350*(ground.center-ground.width),605,700*ground.width,6,Color("34ce91"))
					box(463+350*ground.cursor,601,4,14,PEARL)
			elif blitz:
				txt("BLITZ    /    CIRCLE OR COUNTER",640,611,16,Color("ffd384"),0,true)
			elif show_controls:
				draw_controls()
			if ground and ground.notice_time>0:
				txt(ground.notice,640,552,16,PEARL,0,true)
			return
		logo(615,61,42)
		var league_title = career.league().to_upper() if career_enabled and career != null else "H A R B O R    F I G H T    L E A G U E"
		txt(league_title,640,87,14,PEARL)
		draw_texture_rect(fade,Rect2(0,403,1280,213),false)
		box(0,616,1280,104,Color("08090dfb"))
		if intro:
			if career_enabled and career != null:
				txt("CAREER     %s     CASH  $%d" % [career.record_text(), career.cash],640,468,16,Color("f6ca51"))
			var bout_label = "CAREER BOUT     /     3 ROUNDS" if career_enabled else "EXHIBITION     /     3 ROUNDS"
			txt(bout_label,640,506,17,PEARL)
			slash(575,519,118,2,1,RED)
			txt("PLAYER",554,589,74,PEARL,1,true,.12)
			txt("VS",636,581,44,Color("aeafb2"),0,true,.16)
			txt(opponent_short(),720,589,74,PEARL,-1,true,.12)
			slash(300,542,9,47,7,BLUE)
			slash(960,542,9,47,7,RED)
		else:
			txt(banner.split("\n")[0],640,575,61,PEARL,0,true,.12)
		var action = banner.split("\n")[-1].split("/")[-1].strip_edges()
		if career_enabled and action=="REMATCH":
			action="CAREER"
		slash(522,623,224,43,9,RED)
		txt(("ESC" if banner.begins_with("PAUSED") else "ENTER")+"    "+action,640,652,22,PEARL,0,true,.08)
		if show_controls:
			txt("WASD   Move      SHIFT   Guard      LMB Jab    RMB Cross      Q / E   Hooks      R / F   Kicks      SHIFT + F   Head kick      T   Shoot / sprawl      F3   Debug      ESC   Pause",640,701,15)
		elif intro and career_enabled:
			txt("C   /   EXHIBITION      T   /   TRAIN      LEFT / RIGHT   SHORTS   < %s >      TAB   /   CONTROLS" % career.SHORTS[career.shorts_index][0].to_upper(),640,699,15,GRAY)
		elif intro:
			txt("C   /   CAREER MODE      TAB   /   CONTROLS      F3   /   DEBUG",640,699,15,GRAY)
		else:
			txt("M    /    MENU        TAB    /    CONTROLS" if banner.begins_with("PAUSED") or action in ["REMATCH","CAREER"] else "TAB    /    CONTROLS",640,699,15,GRAY)

	func draw_ko_result() -> void:
		var panel := Rect2(380, 18, 520, 67)
		draw_rect(panel, Color(0.035, 0.045, 0.065, 0.90))
		draw_rect(Rect2(panel.position.x, panel.position.y, panel.size.x, 2), Color("a98445"))
		draw_rect(Rect2(panel.position.x, panel.position.y + 2, 4, panel.size.y - 2), BLUE)
		draw_rect(Rect2(panel.position.x + panel.size.x - 4, panel.position.y + 2, 4, panel.size.y - 2), RED)
		var parts: PackedStringArray = banner.split("\n")
		var result_label: String = str(parts[0]).strip_edges().to_upper().replace("   /   ", "  /  ")
		txt(result_label, 640, 49, 22, PEARL, 0, true, .10)
		txt(("ENTER  /  CAREER" if career_enabled else "ENTER  /  REMATCH")+"       M  /  MENU", 640, 71, 11, GRAY, 0, true)

	func top_fade():
		draw_set_transform_matrix(Transform2D(Vector2.RIGHT,Vector2.UP,Vector2(0,173)))
		draw_texture_rect(fade,Rect2(0,0,1280,173),false,Color(1,1,1,.85))
		draw_set_transform_matrix(Transform2D.IDENTITY)

