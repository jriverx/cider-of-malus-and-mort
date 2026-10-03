extends SceneTree
const ART = preload("res://src/presentation/art_library.gd")
const CATALOG = preload("res://src/presentation/art_catalog.gd")
var checks := 0
var failures := 0
var created: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func fixture(id: String, state: String, direction: String, size: Vector2i, color: Color) -> void:
	var path := ART.root+id+"/"+state+direction+".png"
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var picture := Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
	picture.fill(color)
	picture.save_png(path)
	created.append(path)

func run() -> void:
	ART.root = "user://art_contract_%d/" % OS.get_process_id()
	ART.clear_cache()
	check(ART.sample("characters/elizabeth").is_empty(),"Missing art must preserve fallback")
	fixture("characters/elizabeth","idle","_down",Vector2i(96,32),Color.RED)
	ART.clear_cache()
	var frame := ART.sample("characters/elizabeth","idle",Vector2.DOWN,0.4)
	check(not frame.is_empty(),"Valid RGBA sheet loads without Godot import")
	if not frame.is_empty():
		check(frame.source == Rect2(48,0,24,32),"Frame index follows FPS")
		check(frame.pivot == Vector2(12,30),"Foot pivot remains local to each cell")
		check(ART.sample("characters/elizabeth","idle",Vector2.DOWN,0.8).source.position.x == 0,"Idle wraps")
	check(ART.sample("characters/elizabeth","idle",Vector2.UP).is_empty(),"Missing direction keeps fallback, never mirrors braid")
	fixture("characters/elizabeth","attack","_left",Vector2i(96,32),Color.BLUE)
	ART.clear_cache()
	frame = ART.sample("characters/elizabeth","attack",Vector2.LEFT,1)
	check(not frame.is_empty() and frame.source.position.x == 72,"One-shot attack holds its last frame")
	fixture("props/apple","idle","",Vector2i(64,16),Color.GREEN)
	ART.clear_cache()
	check(not ART.sample("props/apple","closed").is_empty(),"Props with no doors resolve idle")
	check(ART.direction_name(Vector2(-1,0)) == "left" and ART.direction_name(Vector2(1,0)) == "right","Cardinal facing")
	check(ART.sample("unknown/item").is_empty(),"Unknown resources keep fallback")
	fixture("props/apple","idle","",Vector2i(640,200),Color.GREEN)
	ART.clear_cache()
	frame = ART.sample("props/apple")
	check(not frame.is_empty() and frame.size == Vector2(160,200),"High resolution cells accepted")
	check(frame.reference_size == Vector2(16,16),"Legacy display footprint independent of texture resolution")
	# Wrong dimensions and blank PNGs must never replace the existing art.
	fixture("props/apple","idle","",Vector2i(1,1),Color.WHITE)
	ART.clear_cache()
	check(ART.sample("props/apple").is_empty(),"Incorrect dimensions rejected")
	fixture("props/apple","idle","",Vector2i(64,16),Color.TRANSPARENT)
	ART.clear_cache()
	check(ART.sample("props/apple").is_empty(),"Blank student templates rejected")
	var sheets := 0
	for id in CATALOG.ENTRIES:
		var spec: Dictionary = CATALOG.ENTRIES[id]
		check(spec.pivot[0] >= 0 and spec.pivot[0] <= spec.size[0] and spec.pivot[1] >= 0 and spec.pivot[1] <= spec.size[1],"Pivot in canvas: "+id)
		for state in spec.states:
			var config: Dictionary = spec.states[state]
			check(config.frames > 0 and config.fps > 0,"Playable animation: "+id+"/"+state)
			sheets += maxi(1,spec.directions.size())
	check(sheets == 353,"All 353 sheets covered by the shared catalog")
	ART.root = "res://assets/art/"
	ART.clear_cache()
	for kind in ["mandrake_boss","statue","king"]:
		var enemy = load("res://scenes/actors/bosses/"+kind+".tscn").instantiate()
		enemy.enemy_kind = kind
		enemy.encounter_id = "statue_1"
		root.add_child(enemy)
		check(CATALOG.ENTRIES.has(enemy.visual.art_id),"Boss resolves catalog identity: "+kind)
		var attacks: Array = ["scream","roots"] if kind == "mandrake_boss" else (["hop","leap"] if kind == "statue" else ["bite","leap","burrow"])
		for action in attacks:
			enemy.attack = action
			enemy.phase = "warning"
			check(CATALOG.ENTRIES[enemy.visual.art_id].states.has(enemy.external_animation()),"Boss anticipation sheet: "+action)
			enemy.phase = action
			check(CATALOG.ENTRIES[enemy.visual.art_id].states.has(enemy.external_animation()),"Boss action sheet: "+action)
		enemy.free()
	for path in created:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	# Remove only the directories created above, from leaves to test root.
	for part in ["characters/elizabeth","characters","props/apple","props",""]:
		DirAccess.remove_absolute("user://art_contract_%d/" % OS.get_process_id()+part)
	print("ART CONTRACT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
