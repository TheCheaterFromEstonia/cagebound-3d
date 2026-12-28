extends SceneTree
func _initialize():
	check.call_deferred()

func check():
	for dims in [Vector2i(640,360), Vector2i(1280,720), Vector2i(1920,1080), Vector2i(3440,1440)]:
		var view = SubViewport.new()
		view.size = dims
		root.add_child(view)
		var tag = load("res://build_tag.gd").new()
		view.add_child(tag)
		await process_frame
		var rect = tag.get_rect()
		print(dims, " ", tag.text, " ", rect)
		if tag.text.is_empty() or rect.end.x > dims.x-8 or rect.end.y > dims.y-8 or rect.position.x < dims.x*.73:
			quit(1)
			return
		view.queue_free()
	quit()
