extends CanvasLayer

var samples=PackedFloat32Array()
var previous=0
var next_label=0
var readout=Label.new()
var enabled=false

func _ready():
	layer=14
	var tile=Panel.new()
	add_child(tile)
	tile.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tile.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tile.position=Vector2(556,7)
	tile.size=Vector2(168,27)
	var skin=StyleBoxFlat.new()
	skin.bg_color=Color("090e16da")
	skin.set_corner_radius_all(7)
	tile.add_theme_stylebox_override("panel",skin)
	tile.add_child(readout)
	readout.mouse_filter=Control.MOUSE_FILTER_IGNORE
	readout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	readout.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	readout.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	readout.add_theme_font_size_override("font_size",14)
	readout.text="Measuring FPS"
	visible=enabled

func _process(_delta):
	# Wall time between drawn frames, independent of slowdown and physics steps.
	var now=Time.get_ticks_usec()
	if previous:
		samples.append((now-previous)*.001)
		if samples.size()>180: samples.remove_at(0)
		if enabled and now>=next_label:
			next_label=now+250000
			var total=0.
			var count=0
			for i in range(samples.size()-1,-1,-1):
				total+=samples[i]
				count+=1
				if total>=350: break
			var mean=total/count
			readout.text="%d FPS    /    %.1f ms"%[roundi(1000./maxf(.001,mean)),mean]
			readout.add_theme_color_override("font_color",Color("8cf0cd") if mean<18 else Color("ffc679"))
	previous=now
