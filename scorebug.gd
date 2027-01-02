extends Control

# Logical coordinates on the 1280 x 720 fight canvas.
const WING := 192
const DURATION := .88
const GOLD := Color("ffcb16")
var face := FontFile.new()
var elapsed := DURATION
var promotion := ""
var rival := ""
var clock := ""
var current_round := 1
var kits := [Color.WHITE, Color.WHITE]
var wings: Array[Control] = []

func _ready() -> void:
	position = Vector2(320,627)
	size = Vector2(640,71)
	mouse_filter = MOUSE_FILTER_IGNORE
	if face.load_dynamic_font("res://fonts/ChakraPetch-Bold.ttf") != OK:
		push_error("Missing broadcast font")
	for side in 2:
		# Each name slides out from behind the clock without crossing its edge.
		var slot := Control.new()
		slot.position = Vector2(448*side,2)
		slot.size = Vector2(WING,43)
		slot.mouse_filter = MOUSE_FILTER_IGNORE
		slot.clip_contents = true
		add_child(slot)
		var wing := Control.new()
		wing.mouse_filter = MOUSE_FILTER_IGNORE
		wing.size = slot.size
		slot.add_child(wing)
		wing.draw.connect(_draw_wing.bind(wing,side))
		wings.append(wing)

func sync(mark: String, name_right: String, number: int, seconds: int, left: Color, right: Color) -> void:
	if kits[0] != left or kits[1] != right or rival != name_right:
		kits = [left,right]
		rival = name_right
		for wing in wings:
			wing.queue_redraw()
	var next_clock := "%d:%02d" % [seconds/60,seconds%60]
	if promotion != mark or current_round != number or clock != next_clock:
		promotion = mark
		current_round = number
		clock = next_clock
		queue_redraw()

func enter() -> void:
	elapsed = 0.
	advance(0.)

func advance(dt: float) -> void:
	if elapsed >= DURATION:
		return
	elapsed = minf(elapsed+dt,DURATION)
	var fade := 1.-pow(1.-clampf(elapsed/.22,0.,1.),2.)
	modulate.a = fade
	position.y = 627.+6.*(1.-fade)
	var offset := WING*pow(1.-clampf((elapsed-.24)/.53,0.,1.),4.)
	wings[0].position.x = offset
	wings[1].position.x = -offset
	queue_redraw()

func _label(canvas: Control, words: String, at: Vector2, px: int, ink: Color, skew := 0., squeeze := 1., tracking := 0.) -> void:
	var width := face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var start := Vector2(-width*.5,(face.get_ascent(px)-face.get_descent(px))*.5)
	canvas.draw_set_transform_matrix(Transform2D(Vector2(squeeze,0),Vector2(-skew,1),at))
	if tracking == 0.:
		canvas.draw_string(face,start,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)
	else:
		start.x -= tracking*(words.length()-1)*.5
		for ch in words:
			canvas.draw_char(face,start,ch,px,ink)
			start.x += face.get_char_size(ch.unicode_at(0),px).x + tracking
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_wing(wing: Control, side: int) -> void:
	wing.draw_rect(Rect2(0,0,WING,43),Color("0a0d12",.69))
	wing.draw_rect(Rect2(0,0,WING,1),Color("ffffff36"))
	wing.draw_rect(Rect2(183 if side==0 else 0,4,9,35),kits[side])
	var words := player_name if side==0 else rival
	var width := face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x + words.length()
	_label(wing,words,Vector2(92+8*side,21),22,Color.WHITE,.19,minf(.9,164./maxf(width,1.)),.8)

var player_name:="PLAYER"
var division:="BANTAMWEIGHT BOUT"

func _draw() -> void:
	draw_rect(Rect2(192,2,256,47),Color(0,0,0,.22))
	draw_rect(Rect2(192,0,256,47),Color("080a0e",.94))
	draw_rect(Rect2(192,0,256,1),Color("ffffff36"))
	_label(self,promotion,Vector2(234,23),26,Color.WHITE,.25,.95)
	_label(self,clock,Vector2(322,23),31,Color.WHITE)
	var x := 384
	for i in range(1,4):
		if i == current_round:
			var polygon := PackedVector2Array()
			for p in [Vector2(8,0),Vector2(24,0),Vector2(32,8),Vector2(32,24),
					Vector2(24,32),Vector2(8,32),Vector2(0,24),Vector2(0,8)]:
				polygon.append(Vector2(x,7)+p)
			draw_colored_polygon(polygon,GOLD)
			_label(self,"R%d"%i,Vector2(x+16,23),17,Color("15161a"))
			x += 37
		else:
			draw_rect(Rect2(x,13,4,21),GOLD if i<current_round else Color("888b90"))
			x += 9
	var alpha := smoothstep(.60,DURATION,elapsed)
	if alpha > 0.:
		var y := 49.+5.*(1.-alpha)
		draw_rect(Rect2(192,y,256,22),Color("0a0d12",.76*alpha))
		draw_rect(Rect2(192,y,256,1),Color(1,1,1,.21*alpha))
		_label(self,division,Vector2(320,y+11),13,Color(1,1,1,alpha),0.,1.,1.4)
