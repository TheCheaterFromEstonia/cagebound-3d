extends RefCounted

var path: String
const BUSES = ["Master", "Crowd", "Effects", "Announcer"]
var levels := [100, 100, 100, 100]
var fullscreen := false
var fps := false
var vsync := true

func _init(config_path: String = "user://settings.cfg"):
	path = config_path
	var cfg = ConfigFile.new()
	if cfg.load(path)==OK:
		for i in BUSES.size():
			levels[i] = clampi(int(cfg.get_value("audio", BUSES[i], 100)), 0, 100)
		fullscreen = cfg.get_value("display","fullscreen",false)
		fps = cfg.get_value("display","fps",false)
		vsync = cfg.get_value("display","vsync",true)
	apply_audio()
	if OS.get_environment("CAGEBOUND_PLAYTEST")!="1" and OS.get_environment("CAGEBOUND_OFFSCREEN")!="1" and not OS.get_cmdline_args().has("--position"):
		apply_display()

func apply_audio():
	for i in BUSES.size():
		var bus = AudioServer.get_bus_index(BUSES[i])
		if bus < 0:
			AudioServer.add_bus()
			bus = AudioServer.bus_count - 1
			AudioServer.set_bus_name(bus, BUSES[i])
			AudioServer.set_bus_send(bus, "Master")
		AudioServer.set_bus_mute(bus, levels[i]==0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(.01, levels[i]*.01)))

func apply_display():
	if DisplayServer.get_name()=="headless":
		return
	var current = DisplayServer.window_get_mode()
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif current in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)

func save():
	var cfg = ConfigFile.new()
	for i in BUSES.size():
		cfg.set_value("audio",BUSES[i],levels[i])
	cfg.set_value("display","fullscreen",fullscreen)
	cfg.set_value("display","fps",fps)
	cfg.set_value("display","vsync",vsync)
	return cfg.save(path)
