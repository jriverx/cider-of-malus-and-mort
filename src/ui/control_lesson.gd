class_name ControlLesson
extends RefCounted
## Controls and explanations share these definitions. Art is reused from gameplay.
const LESSONS: Dictionary = {
	&"room_light": {"title": "Sello de vigilia", "text": "Desde cualquier punto de una sala compatible y estando de pie en el suelo, el cristal apaga sus lámparas durante 4 segundos. La oscuridad revela marcas y duerme a las arañas; siguen siendo vulnerables. Después las lámparas se encienden y las arañas despiertan. Volver a usarlo mientras está oscuro enciende antes, sin prolongar el efecto. No funciona en las catacumbas ni durante el jefe.", "actions": [&"room_light"], "art_animation": &"room_light", "art_frame": 2, "art_source": &"body"},
	&"walk": {"title": "Caminar", "text": "Avanza hacia la derecha o regresa por el camino. Puedes detenerte cuando quieras para observar el bosque.", "actions": [&"move_left", &"move_right"], "art_animation": &"idle", "art_frame": 0, "art_source": &"body"},
	&"crouch": {"title": "Agacharse y gatear", "text": "Mantén pulsado agacharse y avanza para pasar bajo las raíces. Suelta el botón para levantarte cuando haya espacio.", "actions": [&"move_down", &"move_left", &"move_right"], "art_animation": &"crouch_idle", "art_frame": 0, "art_source": &"body"},
	&"jump": {"title": "Saltar", "text": "Pulsa para saltar. Mantén la dirección para avanzar en el aire y suelta antes el salto si necesitas llegar menos alto.", "actions": [&"jump"], "art_animation": &"jump", "art_frame": 0, "art_source": &"body"},
	&"swim": {"title": "Nadar y salir del agua", "text": "Elizabeth flota sin perder vida. Nada hacia una orilla y salta para salir. Dentro del agua no puedes hacer dash ni agacharte.", "actions": [&"move_left", &"move_right", &"jump"], "art_animation": &"swim", "art_frame": 0, "art_source": &"water"},
	&"dash": {"title": "Dash", "text": "Cruza rápidamente el espacio que tienes delante, también en el aire. Úsalo para salir de la caída de las bellotas: el dash no evita el daño por sí solo.", "actions": [&"dash"], "art_animation": &"dash", "art_frame": 0, "art_source": &"body"},
	&"interact": {"title": "Examinar e interactuar", "text": "El círculo blanco señala un objeto o una persona con quien puedes interactuar. Acércate: aparecerá el botón cuando Elizabeth pueda usarlo. Suelta el botón entre pulsaciones.", "actions": [&"interact"], "art_animation": &"idle", "art_frame": 0, "art_source": &"body"},
	&"dialogue": {"title": "Avanzar una conversación", "text": "Inicia la conversación con interactuar. Después, pulsa confirmar para avanzar cada mensaje. En teclado se utiliza E para ambas acciones. Suelta el botón entre pulsaciones.", "actions": [&"dialogue_advance"], "art_animation": &"idle", "art_frame": 0, "art_source": &"body"},
	&"pause": {"title": "Pausa", "text": "Abre la pausa para continuar, consultar los controles y tutoriales, ajustar las opciones o volver al menú principal. Al volver al juego, suelta el botón para evitar una acción accidental.", "actions": [&"ui_cancel"], "art_animation": &"idle", "art_frame": 0, "art_source": &"body"},
	&"ladder": {"title": "Subir y bajar escaleras", "text": "Usa arriba y abajo para trepar. Al llegar al borde superior, salta hacia un lado para salir. Los huecos se cruzan saltando.", "actions": [&"move_up", &"move_down", &"jump", &"move_left", &"move_right"], "art_animation": &"climb", "art_frame": 0, "art_source": &"body"},
	&"attack": {"title": "La espada", "text": "Da un espadazo de pie, agachada o en el aire. Deja terminar el movimiento y apártate: golpear varias veces no siempre interrumpirá al enemigo.", "actions": [&"attack"], "art_animation": &"attack", "art_frame": 2, "art_source": &"body"},
	&"heal": {"title": "Recuperar un corazón", "text": "Pulsa una vez y permanece quieta en el suelo durante 1,25 segundos. Recuperarás un corazón y gastarás una carga. Moverte, saltar, atacar o recibir daño cancela la curación sin gastar la carga.", "actions": [&"heal"], "art_animation": &"idle", "art_frame": 0, "art_source": &"body"},
	&"healing_pickup": {"title": "Reservas de curación", "text": "Los corazones que dejan algunos enemigos añaden una carga de curación, hasta un máximo de tres. No recuperan vida directamente. Si tienes las reservas llenas, puedes volver a recogerlos después.", "actions": [&"heal"], "art_animation": &"idle", "art_frame": 0, "art_source": &"body"},
	&"double_jump": {"title": "El don del Rey Conejo", "text": "Has recibido un cuarto corazón de capacidad y un salto adicional. Pulsa salto de nuevo en el aire para impulsarte otra vez. Tocar el suelo recupera ese salto; el límite del dash aéreo se conserva.", "actions": [&"jump", &"jump"], "art_animation": &"jump", "art_frame": 0, "art_source": &"body"},
	&"double_jump_practice": {"title": "Cruzar con el doble salto", "text": "El don del Rey Conejo te permite volver a saltar en el aire. Pulsa salto, suéltalo y vuelve a pulsarlo antes de caer para alcanzar la siguiente plataforma.", "actions": [&"jump", &"jump"], "art_animation": &"jump", "art_frame": 0, "art_source": &"body"},
	&"ground_pound": {"title": "Impacto descendente", "text": "Gana altura y, en el aire, mantén abajo y pulsa ataque. Elizabeth caerá con fuerza: el impacto daña a los enemigos cercanos con un punto más que tu espada y rompe las losas con grietas. Puedes repetirlo tras completar el movimiento y volver a saltar.", "actions": [&"move_down", &"attack"], "art_animation": &"pound_fall", "art_frame": 0, "art_source": &"ground_pound"},
	&"breakable": {"title": "La piedra debilitada", "text": "Las losas atravesadas por grietas ceden ante el impacto descendente. Salta sobre ellas, mantén abajo y pulsa ataque. También puedes usarlo para atacar a un grupo de enemigos.", "actions": [&"move_down", &"attack"], "art_animation": &"pound_fall", "art_frame": 0, "art_source": &"ground_pound"},
	&"poison": {"title": "Veneno y quinto corazón", "text": "Tu capacidad de vida ha aumentado a cinco corazones. Lanza veneno hacia delante: alcanza al primer enemigo, lo paraliza 1 segundo y causa 1 de daño cada segundo durante 6 segundos. Su recarga es de 6 segundos y no atraviesa paredes.", "actions": [&"poison"], "art_animation": &"venom", "art_frame": 2, "art_source": &"venom"},
	&"sword_upgrade": {"title": "Un filo más fuerte", "text": "El ratón ha mejorado tu espada. Cada espadazo causa ahora 2 de daño, con el mismo alcance y los mismos movimientos. Los caparazones y las defensas del enemigo siguen protegiéndolo.", "actions": [&"attack"], "art_animation": &"attack", "art_frame": 2, "art_source": &"body"}
}

static func get_lesson(id: StringName) -> Dictionary:
	match id:
		&"room_light": return {"title":"Luz y oscuridad", "text":"Desde cualquier punto de una sala compatible y estando de pie en el suelo, el cristal apaga sus lámparas durante 4 segundos. La oscuridad revela marcas y duerme a las arañas; siguen siendo vulnerables. Después las lámparas se encienden y las arañas despiertan. Volver a usarlo mientras está oscuro enciende antes, sin prolongar el efecto. No funciona en las catacumbas ni durante el jefe.", "actions":[&"room_light"], "art_animation":&"room_light", "art_frame":2, "art_source":&"body"}
		&"church_relic": return {"title":"Cristal de vigilia", "text":"Desde cualquier punto de una sala compatible y estando de pie en el suelo, el cristal apaga sus lámparas durante 4 segundos. La oscuridad revela marcas y duerme a las arañas; siguen siendo vulnerables. Después las lámparas se encienden y las arañas despiertan. Volver a usarlo mientras está oscuro enciende antes, sin prolongar el efecto. No funciona en las catacumbas ni durante el jefe.", "actions":[&"interact"], "texture_path":"res://assets/environments/church/items/light_charm.png"}
		&"church_attraction": return {"title":"Atracción de corazones", "text":"Los corazones cercanos se acercarán a Elizabeth si tiene espacio para una carga de curación. La atracción alcanza 160 px, respeta las paredes y no aumenta el botín ni recupera vida automáticamente.", "actions":[], "texture_path":"res://assets/environments/church/items/attraction_charm.png"}
		&"church_search": return {"title":"Los libros de la casa", "text":"Examina documentos e inscripciones con E. Las notas de una habitación pueden explicar mecanismos de otra. Puedes volver a leerlas y regresar por los caminos abiertos.", "actions":[&"interact"], "texture_path":"res://assets/environments/church/props/lectern.png"}
		&"church_refuges": return {"title":"Refugios sobre las tumbas", "text":"Los insectos vuelan entre las plataformas de la cripta. Puedes evitarlos usando los distintos niveles: trepa por las escaleras y salta hacia una plataforma. Observa su recorrido antes de continuar. Aquí el cristal no controla la oscuridad.", "actions":[&"jump"], "art_animation":&"jump", "art_frame":0}
	return LESSONS.get(id, {})

static func set_illustration(target: TextureRect, id: StringName, hero: Node = null, saved: Dictionary = {}) -> void:
	var data: Dictionary = get_lesson(id)
	target.material = null
	if data.has("texture_path"):
		target.texture = load(data.texture_path) as Texture2D
		return
	var animation: StringName = data.get("art_animation", &"idle")
	var frames: SpriteFrames
	var visual: AnimatedSprite2D = hero.get_node_or_null("Visual/Art") as AnimatedSprite2D if is_instance_valid(hero) else null
	if visual != null:
		# The journal uses the same skin and updated frames as the actual player.
		frames = visual.sprite_frames
		target.material = visual.material
	if frames == null or not frames.has_animation(animation):
		var path: String
		match data.get("art_source", &"body"):
			&"ground_pound": path = "res://assets/characters/elizabeth/ground_pound/ground_pound_frames.tres"
			&"venom": path = "res://assets/characters/elizabeth/venom/venom_frames.tres"
			&"water": path = "res://assets/characters/elizabeth/unarmed/elizabeth_frames.tres"
			_:
				var armed: bool = saved.get("progress", {}).get("sword", false) or saved.get("level", "") == "res://scenes/levels/blemios_kingdom.tscn"
				if is_instance_valid(hero): armed = hero.get("can_attack") == true
				if id in [&"attack", &"sword_upgrade", &"heal", &"healing_pickup"]: armed = true
				path = "res://assets/characters/elizabeth/elizabeth_frames.tres" if armed else "res://assets/characters/elizabeth/unarmed/elizabeth_frames.tres"
		frames = load(path) as SpriteFrames
	target.texture = null
	if frames != null and frames.has_animation(animation) and frames.get_frame_count(animation) > 0:
		var frame: int = clampi(int(data.get("art_frame", 0)), 0, frames.get_frame_count(animation) - 1)
		target.texture = frames.get_frame_texture(animation, frame)

static func explanation(id: StringName, pad: bool, bindings: Dictionary) -> String:
	var jump: String = bindings[&"jump"]
	var attack: String = bindings[&"attack"]
	var interact: String = bindings[&"interact"]
	var advance: String = bindings[&"dialogue_advance"]
	var direction: String = "el joystick izquierdo o la cruceta" if pad else "A/D"
	match id:
		&"walk": return "Usa %s para avanzar o regresar. Suelta la dirección para detenerte y observar el camino." % direction
		&"crouch":
			return "Inclina el joystick izquierdo hacia abajo y hacia un lado para gatear bajo las raíces. También puedes usar abajo y un lado en la cruceta. Deja de indicar abajo para levantarte cuando haya espacio." if pad else "Mantén S y usa A/D para gatear bajo las raíces. Suelta S para levantarte cuando haya espacio."
		&"jump": return "Pulsa %s para saltar. Usa %s para avanzar en el aire. Si sueltas %s antes, el salto será más corto." % [jump, direction, jump]
		&"swim": return "Elizabeth flota sin perder vida. Nada hacia los lados con %s y pulsa %s para salir por una orilla. En el agua no puedes hacer dash ni agacharte." % [direction, jump]
		&"dash": return "Pulsa %s para cruzar rápidamente el espacio que tienes delante, también en el aire. Úsalo para escapar de la caída de bellotas. El dash no te hace invulnerable." % bindings[&"dash"]
		&"interact": return "El círculo blanco señala algo que puedes examinar o usar. Acércate y pulsa %s cuando aparezca. Para avanzar una conversación, %s. Suelta %s entre interacciones." % [interact, "pulsa " + advance if pad else "vuelve a pulsar E", advance]
		&"dialogue": return "Pulsa %s para hablar con alguien. Después, %s para avanzar cada mensaje. Suelta %s entre pulsaciones; al terminar volverás a controlar a Elizabeth." % [interact, "pulsa " + advance, advance]
		&"ladder": return "Mueve el joystick izquierdo hacia arriba o abajo para trepar; también sirve la cruceta. Al llegar arriba, pulsa %s mientras indicas un lado para salir. Los huecos se cruzan saltando." % jump if pad else "Usa W/S para subir y bajar. Al llegar arriba, pulsa Espacio junto con A o D para salir hacia un piso. Los huecos se cruzan saltando."
		&"attack": return "Pulsa %s para dar un espadazo de pie, agachada o en el aire. Deja terminar el movimiento y apártate: otro golpe no siempre interrumpirá al enemigo." % attack
		&"heal": return "Pulsa %s una vez y permanece quieta en el suelo durante 1,25 segundos. Recuperarás un corazón y gastarás una carga. Moverte, saltar, atacar o recibir daño cancela la curación sin gastar la carga." % bindings[&"heal"]
		&"double_jump", &"double_jump_practice": return "El don del Rey Conejo aumenta tu capacidad a cuatro corazones y permite otro salto en el aire. Pulsa %s, suéltalo y vuelve a pulsarlo antes de caer. Tocar suelo recupera ese salto." % jump
		&"ground_pound", &"breakable":
			var input: String = "En el aire, inclina el joystick hacia abajo y pulsa %s; también sirve abajo en la cruceta." % attack if pad else "En el aire, mantén S y pulsa J."
			return input + " El impacto rompe las losas con grietas y daña a los enemigos cercanos con un punto más que tu espada. Puedes repetirlo tras completar el movimiento y volver a saltar."
		&"poison": return "Tu capacidad ha aumentado a cinco corazones. Pulsa %s para lanzar veneno al frente: paraliza al primer enemigo durante 1 segundo y causa 1 de daño cada segundo durante 6 segundos. Recarga en 6 segundos; no atraviesa paredes." % bindings[&"poison"]
		&"room_light": return "Pulsa %s de pie y en el suelo de una sala compatible. Las lámparas se apagan 4 segundos: aparecen marcas y las arañas duermen. Después se encienden solas. Volver a pulsar las enciende antes; no alarga la oscuridad. No funciona en las catacumbas ni durante el jefe." % bindings[&"room_light"]
		&"pause": return "Pulsa %s para abrir la pausa. Puedes consultar Controles y Tutoriales, ajustar las opciones o volver al menú. Al continuar, suelta %s para evitar una acción accidental." % [bindings[&"ui_cancel"], bindings[&"ui_accept"]]
	return str(get_lesson(id).get("text", ""))

static func reference_ids(hero: Node, saved: Dictionary, tutorials: bool = false) -> Array[StringName]:
	# Core bindings remain visible before acquiring equipment. Story rewards
	# only enter the reference after they have actually been discovered.
	var result: Array[StringName] = [&"walk", &"jump", &"crouch", &"dash", &"attack", &"heal", &"interact", &"dialogue", &"ladder", &"swim", &"pause"]
	if tutorials: result.append(&"healing_pickup")
	for id: StringName in available(hero, saved):
		if id not in result and (tutorials or id not in [&"healing_pickup", &"sword_upgrade"]): result.append(id)
	if tutorials and &"ground_pound" in result: result.append(&"breakable")
	return result

static func unlocked(id: StringName, hero: Node, saved: Dictionary) -> bool:
	if id in [&"pause", &"dialogue"]: return true
	if id == &"breakable": id = &"ground_pound"
	return id in available(hero, saved)

static func separator(id: StringName, index: int) -> String:
	if id in [&"double_jump", &"double_jump_practice"]: return " → "
	if id in [&"ground_pound", &"breakable"] or (id == &"crouch" and index == 0): return " + "
	if id == &"ladder":
		if index == 1: return " · "
		if index == 2: return " + "
	return " / "

static func available(hero: Node, saved: Dictionary = {}) -> Array[StringName]:
	var result: Array[StringName] = [&"walk", &"crouch", &"jump", &"dash", &"interact", &"ladder", &"swim"]
	if hero == null:
		var progress: Dictionary = saved.get("progress", {})
		var abilities: Dictionary = saved.get("abilities", {})
		if progress.get("sword", false) or str(saved.get("level", "")).get_file() == "blemios_kingdom.tscn": result.append_array([&"attack", &"heal", &"healing_pickup"])
		if abilities.get("double_jump", false): result.append(&"double_jump")
		if abilities.get("ground_pound", false): result.append(&"ground_pound")
		if abilities.get("poison", false): result.append(&"poison")
		if int(abilities.get("sword_damage", 1)) >= 2: result.append(&"sword_upgrade")
		return result
	if hero.get("can_attack"): result.append(&"attack")
	if hero.get("can_heal"): result.append_array([&"heal", &"healing_pickup"])
	if int(hero.get("maximum_air_jumps")) > 0: result.append(&"double_jump")
	if hero.get("can_ground_pound"): result.append(&"ground_pound")
	if hero.get("can_poison"): result.append(&"poison")
	var light := hero.get_node_or_null("RoomLightSpell")
	if light != null and light.get("enabled") == true: result.append(&"room_light")
	for id: StringName in [&"church_relic", &"church_attraction", &"church_search", &"church_refuges"]:
		if SaveManager.tutorial_seen(id): result.append(id)
	if int(hero.get("sword_damage")) >= 2: result.append(&"sword_upgrade")
	return result
