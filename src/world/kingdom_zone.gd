@tool
extends "res://src/world/base/burrow_level.gd"
const ART = preload("res://src/presentation/art_library.gd")
signal transition_requested(destination: String, entry: String, cinematic: String)
signal milestone(id: String)
@export_enum("forest","gallery","mouse_house","roots","sanctuary","neighborhood","rabbit_house","workshop","statues","king") var zone_id := "forest"
@export var zone_title := ""
@export var zone_bounds := Rect2()
@export var arena := false
@export var audio_profile := "forest"
var run: RefCounted
var entry_id := "start"
var layout: Dictionary
var bounds := Rect2()
var objects: Array[Dictionary] = []
var gaps: Array = []
var hazards: Array[Dictionary] = []
var controls_locked := false
var fx: Node2D
var heavy_owner: Node
var scene_time := 0.0
var encounter_started := false
var music_profile := "forest"
var attempt_collected: Dictionary = {}
var tremor_remaining := 0.0
var editor_refresh := 0.0

func _ready() -> void:
	_read_scene()
	if Engine.is_editor_hint():
		queue_redraw()
		return
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# F6 previews the authored room with a disposable state, never the player's save.
	if run == null:
		run = load("res://src/app/campaign_state.gd").new()
		run.path = "user://room_preview.json"
		if audio == null:
			audio = load("res://src/audio/kingdom_audio.gd").new()
			add_child(audio)
			audio.setup(0.5,0.5,0.7)
	if not layout.entries.has(entry_id): entry_id = layout.entries.keys()[0]
	run.entry = entry_id
	hearts = run.hearts
	seen_tips = run.tips
	fx = $Effects
	$Hazards.world = self
	$Atmosphere.world = self
	player = $Actors/Elizabeth
	player.setup(self,layout.entries[entry_id])
	player.fell.connect(_on_fall)
	player.landed.connect(func(): fx.play_art(player.position-Vector2(0,player.height),"land"))
	player.respawned.connect(func(): invulnerability = 1.0)
	for actor in actors.get_children():
		if not actor is CharacterBody2D or actor == player: continue
		if _encounter_done() or (not arena and run.defeated_enemies.has(zone_id+"/"+actor.encounter_id)):
			actor.process_mode = Node.PROCESS_MODE_DISABLED
			actor.hide()
			actor.health = 0
			continue
		actor.setup(self)
		actor.defeated.connect(_enemy_down)
		enemies.append(actor)
	if zone_id == "statues":
		for i in enemies.size(): enemies[i].set_active(i == 0)
	hud = $LevelHUD
	hud.setup(self)
	hud.show()
	player.camera.limit_left = int(bounds.position.x)
	player.camera.limit_top = int(bounds.position.y)
	player.camera.limit_right = int(bounds.end.x)
	player.camera.limit_bottom = int(bounds.end.y)
	if has_node("RoomCamera"):
		player.camera.enabled = false
		$RoomCamera.make_current()
		if arena and not _encounter_done(): run.rest(zone_id,"checkpoint")
		hearts = run.hearts
	_update_objects()
	for cell in run.exploration.get(zone_id,[]):
		var parts: PackedStringArray = String(cell).split(",")
		if parts.size()==2: explored[Vector2i(int(parts[0]),int(parts[1]))] = true
	reveal_near_player()

func _read_scene() -> void:
	bounds = zone_bounds
	music_profile = audio_profile
	actors = $Actors
	outside = $FloorDecoration
	surfaces.assign($Ground.get_children())
	objects.clear()
	gaps.clear()
	obstacles.clear()
	layout = {"id":zone_id,"title":zone_title,"profile":audio_profile,"bounds":bounds,
		"arena":arena,"entries":{},"floors":[],"gaps":gaps,"tunnels":[],"routes":[],"enemies":[]}
	for marker in $Entries.get_children(): layout.entries[marker.entry_id] = marker.global_position
	for region in $Regions.get_children():
		var rect: Rect2 = region.world_rect()
		match region.kind:
			"gap":
				gaps.append(rect)
				var axis := Vector2.DOWN if rect.size.x > rect.size.y else Vector2.RIGHT
				layout.routes.append({"a":rect.get_center()-axis*100,"b":rect.get_center()+axis*100,"gap":rect.get_center()})
			"tunnel": layout.tunnels.append(rect)
			"obstacle": obstacles.append({"rect":rect,"height":region.elevation})
	for surface in surfaces:
		layout.floors.append({"rect":surface.world_region(),"height":surface.elevation,"ramp":surface.ramp_end})
	for node in actors.get_children():
		if node.has_method("describe") and not node.object_id.is_empty(): objects.append(node.describe())
		elif node is CharacterBody2D and node.get("encounter_id") != null:
			layout.enemies.append({"id":node.encounter_id,"kind":node.enemy_kind,"point":node.global_position,"hp":node.max_health})
	layout.objects = objects

func _encounter_done() -> bool:
	return (zone_id == "sanctuary" and run.rescued) or (zone_id == "statues" and run.statues_done) or (zone_id == "king" and run.completed)

func _process(delta: float) -> void:
	if not Engine.is_editor_hint(): return
	editor_refresh += delta
	if editor_refresh < 0.25: return
	editor_refresh = 0
	_read_scene()
	for surface in surfaces: surface.queue_redraw()
	queue_redraw()

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	if controls_locked: return
	if defeated:
		defeat_delay -= delta
		if defeat_delay <= 0:
			controls_locked = true
			player_defeated.emit()
		return
	_tick_tremor(delta)
	scene_time += delta
	run.elapsed += delta
	elapsed = run.elapsed
	invulnerability = maxf(0,invulnerability-delta)
	if tip_remaining > 0:
		tip_remaining -= delta
		if tip_remaining <= 0: current_tip = ""
	reveal_near_player()
	_tick_hazards(delta)
	_auto_pickups()
	_tutorial()
	queue_redraw()

func _draw() -> void:
	if layout.is_empty(): return
	draw_rect(bounds,Color("1c2b28") if zone_id == "forest" else Color("251f28"))
	for gap in gaps:
		draw_rect(gap,Color("0c131d"))
		ART.tile_rect(self,"terrain/void",gap)
		for x in range(int(gap.position.x),int(gap.end.x),24):
			draw_rect(Rect2(x,gap.position.y,12,6),Color("b6a27b"))
	# Hazards are drawn by the overlay child, not below the terrain.

func surface_at(point: Vector2) -> Node:
	for surface in surfaces:
		if surface.ramp_end >= 0 and surface.contains(point): return surface
	for surface in surfaces:
		if surface.contains(point): return surface
	return null

func get_surface_height(point: Vector2) -> float:
	for hazard in hazards:
		if hazard.kind == "sink" and hazard.age >= 0.8 and hazard.age <= 4.8 and Rect2(hazard.point-Vector2(45,45),Vector2(90,90)).has_point(point): return NO_FLOOR
	var surface := surface_at(point)
	return surface.height_at(point) if surface else NO_FLOOR

func is_chasm(point: Vector2) -> bool:
	for gap in gaps:
		if gap.has_point(point): return true
	return false

func _blocked(point: Vector2, radius: float) -> bool:
	for item in obstacles:
		if item.rect.grow(radius).has_point(point) and absf(get_surface_height(point)-float(item.height)) < 8: return true
	return false

func can_player_move(from: Vector2, to: Vector2, h: float, grounded: bool) -> bool:
	if _blocked(to,player.body_radius): return false
	for tunnel in layout.tunnels:
		if tunnel.has_point(to) and not player.crawling: return false
	var radius: float = player.body_radius*7.0/9.0
	for offset in [Vector2.ZERO,Vector2(radius,0),Vector2(-radius,0),Vector2(0,radius),Vector2(0,-radius)]:
		var sample: Vector2 = to+offset
		var floor_h := get_surface_height(sample)
		if floor_h < -9000:
			var gap_allowed := false
			for gap in gaps:
				if gap.has_point(sample): gap_allowed = true
			for hazard in hazards:
				if hazard.kind == "sink" and sample.distance_to(hazard.point)<65: gap_allowed = true
			if not gap_allowed: return false
		if floor_h > h+1:
			var surface := surface_at(sample)
			var old := surface_at(from)
			var ramp: bool = surface != null and (surface.ramp_end>=0 or (old != null and old.ramp_end>=0))
			if not (grounded and ramp and floor_h-h<6): return false
	for enemy in enemies:
		if enemy.health > 0 and enemy.phase != "burrow" and enemy.air_height <= 30 and same_height(enemy.elevation,h) and to.distance_to(enemy.position) < enemy.body_radius+player.body_radius: return false
	return true

func clear_segment(a: Vector2, b: Vector2, h: float) -> bool:
	for i in range(1,9):
		var p := a.lerp(b,i/8.0)
		if not same_height(get_surface_height(p),h) or _blocked(p,0): return false
	return true

func can_hit_target(target: Node2D) -> bool:
	return target.air_height <= 40 and same_height(player.support_elevation,target.elevation) and clear_segment(player.position,target.position,target.elevation)

func get_sword_targets() -> Array:
	return enemies

func _lose_heart() -> void:
	super._lose_heart()
	run.hearts = hearts
	fx.burst(player.position-Vector2(0,player.height+25),Color("dc7185"),18,95,"hurt")
	if defeated:
		run.deaths += 1
		player.cancel_actions()

func _on_fall() -> void:
	run.falls += 1
	# A valid recent hit protects against a second immediate loss in a pit.
	if not defeated and invulnerability <= 0:
		invulnerability = 1
		_lose_heart()
		audio.play_cue("fall")

func damage_player(allow_air := false) -> bool:
	if controls_locked: return false
	return super.damage_player(allow_air)

func nearest_object() -> Dictionary:
	var result := {}
	var distance := 88.0
	for item in objects:
		if not item.node.visible or item.kind in ["landmark","apple"]: continue
		item.point = item.node.global_position
		var d: float = player.position.distance_to(item.point)
		if d < distance and same_height(player.support_elevation,maxf(0,get_surface_height(item.point))):
			result = item
			distance = d
	return result

func interaction_hint() -> String:
	if controls_locked or defeated or player.state != player.State.GROUNDED: return ""
	if player.crawling: return "E  Salir del túnel" if _can_leave_tunnel() else ""
	var item := nearest_object()
	if item.is_empty(): return ""
	match item.kind:
		"portal": return "E  Abrir puerta" if item.id == "royal_door" else ("E  Salir" if item.id == "exit" else "E  Entrar")
		"hole": return "E  Asomarse a la madriguera"
		"refuge": return "E  Descansar y guardar"
		"chest": return "E  Leer la nota" if run.sword else "E  Abrir el cofre"
		"fragment": return "E  Recoger el recuerdo"
		"npc": return "E  Hablar"
		"tunnel": return "E  Gatear"
		"shortcut": return "E  Abrir el atajo" if not run.shortcuts.has(item.id) else "E  Usar atajo"
		"shortcut_return": return "E  Usar atajo" if run.shortcuts.has(item.id) else "E  Examinar reja"
	return ""

func interact() -> void:
	if interaction_hint().is_empty(): return
	if player.crawling:
		if _can_leave_tunnel(): player.set_crawling(player.crawl_bounds)
		return
	var item := nearest_object()
	audio.play_cue("interact")
	complete_tip("interact")
	match item.kind:
		"portal","hole":
			if not condition_met(item.get("condition","")):
				var missing: String = item.get("condition","")
				var line := "Necesito la llave del Señor Conejo." if missing == "key" else ("Primero debo salvar al Señor Ratón." if missing == "briefed" else "No puedo seguir indefensa. Esa casa podría ser un refugio.")
				talk("Elizabeth",[line],"")
				return
			if item.kind == "portal": item.node.opened = true
			transition_requested.emit(item.destination,item.entry,"fall" if item.kind == "hole" else "")
		"chest": talk("Una espada y una nota",["La espada del Señor Ratón descansa dentro del cofre. Elizabeth la toma con cuidado.","«Si lees esto, las raíces me han llevado al santuario. Busca las flores que no duermen. — R.»"],"sword")
		"refuge":
			run.rest(zone_id,item.id)
			hearts = run.hearts
			player.stamina = 100
			fx.ring(player.position,Color("b7e7b2"),90,"heal")
			audio.play_cue("heal")
			hud.show_notice("Un respiro. Progreso guardado.")
		"fragment":
			if run.reward(item.id):
				audio.play_cue("collect")
				fx.play_art(player.position-Vector2(0,player.height),"collect")
				talk("Recuerdo de la madriguera",[item.text],"fragment")
				_update_objects()
		"npc": npc_dialogue(item.id)
		"tunnel": player.set_crawling(item.rect)
		"shortcut","shortcut_return":
			if item.kind == "shortcut_return" and not run.shortcuts.has(item.id):
				talk("Elizabeth",["La reja tiene el cerrojo al otro lado."],"")
				return
			run.shortcuts[item.id] = true
			_update_objects()
			player.reset_at(item.target)
			audio.play_cue("door")
			persist()

func _can_leave_tunnel() -> bool:
	for rect in layout.tunnels:
		if rect.grow(10).has_point(player.position): return false
	return true

func condition_met(condition: String) -> bool:
	return condition.is_empty() or bool(run.get(condition))

func talk(speaker: String, lines: Array, id: String) -> void:
	var text_lines: Array[String] = []
	text_lines.assign(lines)
	conversation_requested.emit(speaker,text_lines,id)

func npc_dialogue(id: String) -> void:
	match id:
		"mouse":
			if not run.briefed:
				talk("Señor Ratón",["Gracias por traerme de vuelta, Elizabeth. Esa espada era mía; ahora está en mejores manos.","Para salir de estas raíces tendrás que abrir la puerta del rey. El Señor Conejo custodia la llave en su casa de los jardines.","Mi amigo el artesano ha regresado a su taller escondido. Quizá pueda ayudarte. Esta casa siempre será tu refugio."],"briefed")
			else: talk("Señor Ratón",["Los jardines se abren al este del santuario. Descansa aquí cuando lo necesites."],"")
		"rabbit_host":
			if not run.rescued or not run.briefed:
				talk("Señor Conejo",["El Señor Ratón desapareció entre las flores del santuario. No puedo abandonar mi llave sin saber que está a salvo."],"")
			elif not run.key:
				talk("Señor Conejo",["Has salvado a mi amigo. Te confiaré la llave, pero escucha: los tres guardianes del rey ya no distinguen a los visitantes de sus enemigos.","Y detrás de las estatuas aún respira el verdadero peligro. Observa sus señales; la tierra temblará antes de cada golpe."],"key")
			else: talk("Señor Conejo",["La puerta real está al norte de los jardines. Que tu valor devuelva la paz a nuestro rey."],"")
		"smith":
			if not run.upgraded:
				talk("Artesano de las raíces",["El Ratón me contó lo que hiciste. Esa hoja conserva mi marca: déjame reforzarla.","Ahora cada espadazo tendrá el doble de fuerza. Usa ese filo para liberar, Elizabeth."],"upgrade")
			else: talk("Artesano",["El temple está listo. No hace falta más acero; observa el ritmo de tus adversarios."],"")
		"captive_mouse": talk("Señor Ratón",["¡Elizabeth! Las raíces de esa mandrágora sujetan mi jaula."],"")

func dialogue_completed(id: String) -> void:
	match id:
		"sword":
			if not run.sword:
				run.sword = true
				run.reward("sword_chest")
				audio.play_cue("chest")
				run.rest("mouse_house","door")
				hearts = run.hearts
				fx.ring(player.position,Color("ffdc8c"),100,"collect")
		"rescue":
			run.rescued = true
			run.rest("mouse_house","rescue")
			transition_requested.emit("mouse_house","rescue","")
		"briefed":
			run.briefed = true
			run.rest("mouse_house","door")
			hearts = run.hearts
		"key":
			run.key = true
			audio.play_cue("collect")
			fx.ring(player.position,Color("ffdc8c"),90,"collect")
		"upgrade":
			if run.briefed:
				run.upgraded = true
				run.sword_damage = 2
				audio.play_cue("upgrade")
				fx.play_art(player.position-Vector2(0,player.height),"upgrade")
		"victory": milestone.emit("victory")
	_update_objects()
	persist()

func _update_objects() -> void:
	for item in objects:
		var visible_object: bool = condition_met(item.get("condition","")) or item.kind == "portal"
		if item.kind in ["apple","fragment"]:
			if (attempt_collected if item.get("attempt_only",false) else run.collected).has(item.id): visible_object = false
		if item.id == "captive_mouse" and run.rescued: visible_object = false
		item.node.visible = visible_object
		if item.kind in ["chest","shortcut","shortcut_return"]: item.node.opened = run.collected.has(item.id) or run.shortcuts.has(item.id)

func _auto_pickups() -> void:
	if hearts >= run.max_hearts or player.state != player.State.GROUNDED: return
	for item in objects:
		if item.kind == "apple" and item.node.visible and player.position.distance_to(item.point)<30 and same_height(player.height,get_surface_height(item.point)):
			var accepted := false
			if item.get("attempt_only",false):
				accepted = not attempt_collected.has(item.id)
				if accepted: attempt_collected[item.id] = true
			else: accepted = run.reward(item.id)
			if accepted:
				hearts = mini(run.max_hearts,hearts+1)
				run.hearts = hearts
				fx.ring(player.position-Vector2(0,player.height),Color("bef2b2"),70,"heal")
				audio.play_cue("heal")
				_update_objects()
				persist()

func _enemy_down(enemy: Node) -> void:
	if zone_id == "statues":
		cancel_enemy_hazards(enemy)
		for pending in enemies:
			if pending.health > 0:
				pending.set_active(true)
				return
	if not layout.arena:
		run.defeated_enemies[zone_id+"/"+enemy.encounter_id] = true
		return
	for other in enemies:
		if other.health > 0: return
	hazards.clear()
	match zone_id:
		"sanctuary":
			run.rescued = true
			run.rest("mouse_house","rescue")
			hearts = run.hearts
			talk("El Señor Ratón está libre",["Las raíces se abren y el Ratón sale de su jaula.","«¡Gracias! Esa espada... era mía. Ven a casa conmigo; allí podremos hablar a salvo.»"],"rescue")
		"statues":
			run.statues_done = true
			run.rest("king","checkpoint")
			transition_requested.emit("king","checkpoint","king_reveal")
		"king":
			run.completed = true
			run.max_hearts = 4
			run.hearts = 4
			hearts = 4
			persist()
			milestone.emit("liberation")

func persist() -> void:
	var cells: Array[String] = []
	for cell in explored: cells.append("%d,%d"%[cell.x,cell.y])
	run.exploration[zone_id] = cells
	run.tips = seen_tips
	run.hearts = hearts
	var error: Error = run.save_game()
	if error != OK and hud != null: hud.show_notice("No se pudo guardar. Comprueba el espacio disponible.")

func claim_heavy_attack(enemy: Node) -> bool:
	if is_instance_valid(heavy_owner) and heavy_owner.health>0: return heavy_owner == enemy
	heavy_owner = enemy
	return true

func release_heavy_attack(enemy: Node) -> void:
	if heavy_owner == enemy: heavy_owner = null

func cancel_enemy_hazards(enemy: Node) -> void:
	# Individual statues do not cancel another guardian's current attack.
	for i in range(hazards.size()-1,-1,-1):
		if hazards[i].owner == enemy: hazards.remove_at(i)

func clamp_arena(p: Vector2, margin: float) -> Vector2:
	var floor_rect: Rect2 = surfaces[0].world_region()
	return p.clamp(floor_rect.position+Vector2.ONE*margin,floor_rect.end-Vector2.ONE*margin)

func add_hazard(kind: String, p: Vector2, v: Vector2, radius: float, lifetime: float, h: float, source: Node = null) -> void:
	hazards.append({"kind":kind,"point":p,"velocity":v,"radius":radius,"life":lifetime,"age":0.0,"height":h,"hit":false,"owner":source if source != null else heavy_owner})

func sink_tiles(p: Vector2, source: Node = null) -> void:
	# Three small tiles, never a complete row: safe routes always remain.
	for offset in [Vector2.ZERO,Vector2(-150,0),Vector2(150,0)]:
		add_hazard("sink",clamp_arena(p+offset,70),Vector2.ZERO,45,4.8,0,source)

func _tick_hazards(delta: float) -> void:
	for i in range(hazards.size()-1,-1,-1):
		var hazard: Dictionary = hazards[i]
		hazard.age += delta
		if hazard.kind != "falling_bug" and hazard.age >= hazard.life:
			hazards.remove_at(i)
			continue
		if hazard.kind == "falling_bug" and hazard.age > 1.15:
			hazard.point += hazard.velocity*delta
			if not surfaces[0].world_region().grow(40).has_point(hazard.point):
				hazards.remove_at(i)
				continue
		if hazard.kind == "sink": continue
		var d: float = player.position.distance_to(hazard.point)
		var hits: bool = d<hazard.radius
		if hazard.kind == "wave": hits = absf(d-hazard.radius*hazard.age/hazard.life)<22
		if hazard.kind == "falling_bug": hits = hazard.age>0.8 and d<35
		if hits and not hazard.hit and same_height(player.support_elevation,hazard.height):
			if damage_player(hazard.kind == "root" or hazard.kind == "bite"):
				hazard.hit = true
				if hazard.kind == "root": player.stun(1)

func start_burrow_hazards(source: Node) -> void:
	tremor_remaining = 0.55
	audio.play_cue("stomp")
	var rect: Rect2 = surfaces[0].world_region()
	for i in 4:
		var point := rect.position + Vector2(rect.size.x*(i+1)/5.0, 120+((source.cycles+i)%3)*180)
		add_hazard("falling_bug",point,Vector2(-180 if i<2 else 180,60),23,12.0,0,source)

func _tick_tremor(delta: float) -> void:
	tremor_remaining = maxf(0,tremor_remaining-delta)
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		camera.offset = Vector2(sin(scene_time*79),cos(scene_time*63))*4.0*minf(1,tremor_remaining*4)

func _tutorial() -> void:
	if not seen_tips.has("move"): offer_tip("move","WASD o flechas para explorar. Sigue los claros entre los árboles.")
	elif not seen_tips.has("jump") and scene_time>7: offer_tip("jump","Espacio: salta los huecos y alcanza los escalones bajos.")
	elif not seen_tips.has("dash") and scene_time>15: offer_tip("dash","Un toque breve de Shift hace un dash. No te protege de los ataques.")
	elif not seen_tips.has("sprint") and scene_time>23: offer_tip("sprint","Mantén Shift para correr. Guarda energía para esquivar.")
	if zone_id == "gallery": offer_tip("unarmed","Todavía no tienes espada. Observa los saltos y busca un hueco para pasar.")
	if run.sword: offer_tip("sword","Clic izquierdo: ataca hacia donde miras. Cada clic es un espadazo.")
	if not interaction_hint().is_empty(): offer_tip("interact","E permite hablar, entrar y descansar en los refugios.")
	if player.crawling: offer_tip("crawl","WASD para gatear. Pulsa E al salir del extremo del túnel.")
	if zone_id == "sanctuary": offer_tip("boss_opening","Esquiva la señal y acércate cuando caigan pétalos dorados: es tu oportunidad.")
	if zone_id == "statues": offer_tip("waves","Salta sobre las ondas. Cada guardián despertará cuando caiga el anterior.")
