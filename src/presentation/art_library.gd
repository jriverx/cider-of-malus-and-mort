@tool
extends RefCounted
## Optional production PNGs. Missing/invalid art keeps the procedural reference.
const CATALOG = preload("res://src/presentation/art_catalog.gd")
static var cache: Dictionary = {}
static var root := "res://assets/art/"

static func clear_cache() -> void:
	cache.clear()

static func direction_name(facing: Vector2) -> String:
	if absf(facing.x)>absf(facing.y): return "right" if facing.x>0 else "left"
	return "down" if facing.y>=0 else "up"

static func sample(id: String, state := "idle", facing := Vector2.DOWN, seconds := 0.0) -> Dictionary:
	if not CATALOG.ENTRIES.has(id): return {}
	var definition: Dictionary = CATALOG.ENTRIES[id]
	if not definition.states.has(state):
		state = "idle" if definition.states.has("idle") else "closed"
	var config: Dictionary = definition.states[state]
	var direction := "_"+direction_name(facing) if not definition.directions.is_empty() else ""
	var path := root+id+"/"+state+direction+".png"
	if not cache.has(path):
		var texture: Texture2D
		if ResourceLoader.exists(path): texture = load(path) as Texture2D
		elif FileAccess.file_exists(path):
			var image := Image.load_from_file(path)
			if image != null: texture = ImageTexture.create_from_image(image)
		if texture != null:
			if int(texture.get_width()) % int(config.frames) != 0 or texture.get_width() < int(config.frames) or texture.get_image().get_used_rect().size == Vector2i.ZERO:
				push_warning("Art ignored: invalid frame grid or empty PNG: "+path)
				texture = null
		cache[path] = texture
	var found: Texture2D = cache[path]
	if found == null: return {}
	var index := maxi(0,int(seconds*float(config.fps)))
	index = index%int(config.frames) if config.loop else mini(index,int(config.frames)-1)
	var reference := Vector2(definition.size[0],definition.size[1])
	var cell := Vector2(found.get_width()/float(config.frames),found.get_height())
	var pivot := Vector2(definition.pivot[0],definition.pivot[1])*cell/reference
	return {"texture":found,"source":Rect2(Vector2(index*cell.x,0),cell),"size":cell,"pivot":pivot,"reference_size":reference}

static func draw(canvas: CanvasItem, id: String, state := "idle", facing := Vector2.DOWN, seconds := 0.0, pixel_scale := 3.0) -> bool:
	var frame := sample(id,state,facing,seconds)
	if frame.is_empty(): return false
	canvas.draw_texture_rect_region(frame.texture,Rect2(-frame.pivot/frame.size*frame.reference_size*pixel_scale,frame.reference_size*pixel_scale),frame.source)
	return true

static func draw_rect(canvas: CanvasItem, id: String, rect: Rect2, seconds := 0.0, state := "idle") -> bool:
	var frame := sample(id,state,Vector2.DOWN,seconds)
	if frame.is_empty(): return false
	canvas.draw_texture_rect_region(frame.texture,rect,frame.source)
	return true

static func tile_rect(canvas: CanvasItem, id: String, rect: Rect2, pixel_scale := 3.0) -> bool:
	var frame := sample(id)
	if frame.is_empty(): return false
	var tile: Vector2 = frame.reference_size*pixel_scale
	for row in ceili(rect.size.y/tile.y):
		for column in ceili(rect.size.x/tile.x):
			var point := rect.position+Vector2(column*tile.x,row*tile.y)
			var extent := Vector2(minf(tile.x,rect.end.x-point.x),minf(tile.y,rect.end.y-point.y))
			canvas.draw_texture_rect_region(frame.texture,Rect2(point,extent),Rect2(frame.source.position,extent/pixel_scale*frame.size/frame.reference_size))
	return true
