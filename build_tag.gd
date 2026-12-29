extends Label

func _ready():
	visible = false
	var sha = str(ProjectSettings.get_setting("build/revision", ""))
	if sha.is_empty() and OS.has_feature("editor"):
		var result := []
		if OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "rev-parse", "--verify", "HEAD"], result) != 0 or result.is_empty():
			return
		sha = str(result[0]).strip_edges()
	if sha.length() < 7 or not sha.is_valid_hex_number(false):
		return
	text = "%s · %s" % [ProjectSettings.get_setting("application/config/version"), sha.left(7)]
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 10)
	add_theme_color_override("font_color", Color(1,1,1,.29))
	add_theme_color_override("font_shadow_color", Color(0,0,0,.24))
	add_theme_constant_override("shadow_offset_y", 1)
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 10)
