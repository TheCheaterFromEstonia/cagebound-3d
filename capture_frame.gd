extends RefCounted
## Record provenance at render time. Never use the board viewer's current HEAD for an old image.
static func save(frame: Image, stage: String, build: String):
	var path = "res://board/" + stage
	var png = frame.save_png_to_buffer()
	var hash_context = HashingContext.new()
	hash_context.start(HashingContext.HASH_SHA256)
	hash_context.update(png)
	var digest = hash_context.finish().hex_encode()
	if FileAccess.file_exists(path+".png") and FileAccess.get_sha256(path+".png")==digest:
		return
	var file = FileAccess.open(path+".capture.json",FileAccess.WRITE)
	if file == null:
		push_error("Cannot record capture metadata")
		return
	file.store_string(JSON.stringify({"digest":digest,"build":build}))
	file.close()
	file = FileAccess.open(path+".png",FileAccess.WRITE)
	if file == null:
		push_error("Cannot write capture")
		return
	file.store_buffer(png)
	file.close()
