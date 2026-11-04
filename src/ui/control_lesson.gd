class_name ControlLesson
extends RefCounted
## Controls and explanations share these definitions. Art is reused from gameplay.
const LESSONS: Dictionary = {
	&"walk": {"title": "Caminar", "text": "Avanza hacia la derecha o regresa por el camino. Puedes detenerte cuando quieras para observar el bosque.", "actions": [&"move_left", &"move_right"], "art": "unarmed/idle/00.png"},
	&"crouch": {"title": "Agacharse y gatear", "text": "Mantén pulsado agacharse y avanza para pasar bajo las raíces. Suelta el botón para levantarte cuando haya espacio.", "actions": [&"move_down", &"move_left", &"move_right"], "art": "unarmed/crouch_idle/00.png"},
	&"jump": {"title": "Saltar", "text": "Pulsa para saltar. Mantén la dirección para avanzar en el aire y suelta antes el salto si necesitas llegar menos alto.", "actions": [&"jump"], "art": "unarmed/jump/00.png"},
	&"swim": {"title": "Nadar y salir del agua", "text": "Elizabeth flota sin perder vida. Nada hacia una orilla y salta para salir. Dentro del agua no puedes hacer dash ni agacharte.", "actions": [&"move_left", &"move_right", &"jump"], "art": "unarmed/swim/00.png"},
	&"dash": {"title": "Dash", "text": "Cruza rápidamente el espacio que tienes delante, también en el aire. Úsalo para salir de la caída de las bellotas: el dash no evita el daño por sí solo.", "actions": [&"dash"], "art": "unarmed/dash/00.png"},
	&"interact": {"title": "Examinar e interactuar", "text": "El círculo blanco señala un objeto o una persona con quien puedes interactuar. Acércate: aparecerá el botón cuando Elizabeth pueda usarlo. Suelta el botón entre pulsaciones.", "actions": [&"interact"], "art": "unarmed/idle/00.png"},
	&"dialogue": {"title": "Avanzar una conversación", "text": "Inicia la conversación con interactuar. Después, pulsa confirmar para avanzar cada mensaje. En teclado se utiliza E para ambas acciones. Suelta el botón entre pulsaciones.", "actions": [&"dialogue_advance"], "art": "idle/00.png"},
	&"pause": {"title": "Pausa", "text": "Abre la pausa para continuar, consultar los controles y tutoriales, ajustar las opciones o volver al menú principal. Al volver al juego, suelta el botón para evitar una acción accidental.", "actions": [&"ui_cancel"], "art": "unarmed/idle/00.png"},
	&"ladder": {"title": "Subir y bajar escaleras", "text": "Usa arriba y abajo para trepar. Al llegar al borde superior, salta hacia un lado para salir. Los huecos se cruzan saltando.", "actions": [&"move_up", &"move_down", &"jump", &"move_left", &"move_right"], "art": "climb/00.png"},
	&"attack": {"title": "La espada", "text": "Da un espadazo de pie, agachada o en el aire. Deja terminar el movimiento y apártate: golpear varias veces no siempre interrumpirá al enemigo.", "actions": [&"attack"], "art": "attack/02.png"},
	&"heal": {"title": "Recuperar un corazón", "text": "Pulsa una vez y permanece quieta en el suelo durante 1,25 segundos. Recuperarás un corazón y gastarás una carga. Moverte, saltar, atacar o recibir daño cancela la curación sin gastar la carga.", "actions": [&"heal"], "art": "idle/00.png"},
	&"healing_pickup": {"title": "Reservas de curación", "text": "Los corazones que dejan algunos enemigos añaden una carga de curación, hasta un máximo de tres. No recuperan vida directamente. Si tienes las reservas llenas, puedes volver a recogerlos después.", "actions": [&"heal"], "art": "idle/00.png"},
	&"double_jump": {"title": "El don del Rey Conejo", "text": "Has recibido un cuarto corazón de capacidad y un salto adicional. Pulsa salto de nuevo en el aire para impulsarte otra vez. Tocar el suelo recupera ese salto; el límite del dash aéreo se conserva.", "actions": [&"jump", &"jump"], "art": "jump/00.png"},
	&"double_jump_practice": {"title": "Cruzar con el doble salto", "text": "El don del Rey Conejo te permite volver a saltar en el aire. Pulsa salto, suéltalo y vuelve a pulsarlo antes de caer para alcanzar la siguiente plataforma.", "actions": [&"jump", &"jump"], "art": "jump/00.png"},
	&"ground_pound": {"title": "Impacto descendente", "text": "Gana altura y, en el aire, mantén abajo y pulsa ataque. Elizabeth caerá con fuerza: el impacto causa 2 de daño a los enemigos cercanos y rompe las losas con grietas. Puedes repetirlo tras completar el movimiento y volver a saltar.", "actions": [&"move_down", &"attack"], "art": "ground_pound/fall/00.png"},
	&"breakable": {"title": "La piedra debilitada", "text": "Las losas atravesadas por grietas ceden ante el impacto descendente. Salta sobre ellas, mantén abajo y pulsa ataque. También puedes usarlo para atacar a un grupo de enemigos.", "actions": [&"move_down", &"attack"], "art": "ground_pound/fall/00.png"},
	&"poison": {"title": "Veneno y quinto corazón", "text": "Tu capacidad de vida ha aumentado a cinco corazones. Lanza veneno hacia delante: alcanza al primer enemigo, lo paraliza 1 segundo y causa 1 de daño cada segundo durante 6 segundos. Su recarga es de 6 segundos y no atraviesa paredes.", "actions": [&"poison"], "art": "venom/venom/02.png"},
	&"sword_upgrade": {"title": "Un filo más fuerte", "text": "El ratón ha mejorado tu espada. Cada espadazo causa ahora 2 de daño, con el mismo alcance y los mismos movimientos. Los caparazones y las defensas del enemigo siguen protegiéndolo.", "actions": [&"attack"], "art": "attack/02.png"}
}

static func get_lesson(id: StringName) -> Dictionary:
	return LESSONS.get(id, {})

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
			return input + " El impacto rompe las losas con grietas y causa 2 de daño a enemigos cercanos. Puedes repetirlo tras completar el movimiento y volver a saltar."
		&"poison": return "Tu capacidad ha aumentado a cinco corazones. Pulsa %s para lanzar veneno al frente: paraliza al primer enemigo durante 1 segundo y causa 1 de daño cada segundo durante 6 segundos. Recarga en 6 segundos; no atraviesa paredes." % bindings[&"poison"]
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
	if int(hero.get("sword_damage")) >= 2: result.append(&"sword_upgrade")
	return result
