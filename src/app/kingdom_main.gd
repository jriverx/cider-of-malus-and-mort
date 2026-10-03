extends "res://src/app/base/burrow_main.gd"
const RUN = preload("res://src/app/campaign_state.gd")
const ZONES = preload("res://src/world/room_registry.gd")
@export var save_path := "user://kingdom_save.json"
var run = RUN.new()
var transition_busy := false
var skip_movie := false
var fade: ColorRect
var movie: Control
var movie_text: Label
var continue_button: Button
var summary_text: Label
var autosave_elapsed := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	preferences.path = settings_path
	preferences.load_settings()
	preferences.apply_display()
	run.path = save_path
	audio = $Audio
	audio.setup(preferences.music_volume,preferences.ambience_volume,preferences.effects_volume)
	_build_ui()
	show_screen("main")
	audio.set_profile("forest")

func _build_ui() -> void:
	super._build_ui()
	continue_button = $MenuInterface.get_node("%ContinueButton")
	summary_text = $MenuInterface.get_node("%SummaryText")
	movie = $Transitions.get_node("%Cinematic")
	movie_text = $Transitions.get_node("%Caption")
	fade = $Transitions.get_node("%Fade")
	movie.hide()

func start_game() -> void:
	if FileAccess.file_exists(save_path): show_screen("confirm_new")
	else: begin_new_game()

func begin_new_game() -> void:
	run = RUN.new()
	run.path = save_path
	run.save_game()
	change_zone("forest","start","")

func continue_game() -> void:
	var saved = RUN.new()
	saved.path = save_path
	if not saved.load_game():
		continue_button.disabled = true
		return
	run = saved
	if not ZONES.IDS.has(run.zone):
		run.zone = "forest"
		run.entry = "start"
	if run.zone == "sanctuary" and run.rescued:
		change_zone("mouse_house","rescue","")
		return
	if run.hearts <= 0:
		run.hearts = run.max_hearts
		change_zone(run.checkpoint.zone,run.checkpoint.entry,"")
	else:
		change_zone(run.zone,run.entry,"")

func show_screen(value: String) -> void:
	if is_instance_valid(world) and value != "playing": world.player.cancel_actions()
	super.show_screen(value)
	if value == "main" and continue_button != null:
		continue_button.disabled = not FileAccess.file_exists(save_path)
		if not continue_button.disabled: continue_button.grab_focus()

func change_zone(destination: String, entrance: String, cinematic := "") -> void:
	if transition_busy or not ZONES.IDS.has(destination): return
	transition_busy = true
	_clear_dialogue()
	show_screen("transition")
	if is_instance_valid(world):
		world.controls_locked = true
		world.persist()
		world.hud.hide()
	audio.stop_effects()
	audio.play_transition()
	var tween := create_tween()
	tween.tween_property(fade,"color:a",1.0,0.28)
	await tween.finished
	if not cinematic.is_empty(): await play_movie(cinematic)
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	run.zone = destination
	run.entry = entrance
	world = ZONES.scene(destination).instantiate()
	world.run = run
	world.audio = audio
	world.entry_id = entrance
	world.conversation_requested.connect(open_dialogue)
	world.transition_requested.connect(change_zone)
	world.restart_requested.connect(func(): show_screen("confirm_checkpoint"))
	world.player_defeated.connect(func(): show_screen("defeat"))
	world.milestone.connect(on_milestone)
	add_child(world)
	world.controls_locked = true
	world.hud.set_minimap_visible(preferences.show_minimap)
	audio.set_profile(world.music_profile)
	world.persist()
	show_screen("playing")
	var reveal := create_tween()
	reveal.tween_property(fade,"color:a",0.0,0.35)
	await reveal.finished
	world.controls_locked = false
	world.player.cancel_actions()
	transition_busy = false
	if destination == "mouse_house" and run.rescued and not run.briefed:
		world.npc_dialogue("mouse")
	elif destination == "sanctuary" and not run.rescued:
		world.talk("El santuario",["Tras las flores, Elizabeth distingue una jaula. El Señor Ratón está vivo.","Una raíz enorme se retuerce. Las flores se abren antes de que su grito llene la sala."],"")
	elif destination == "king" and run.completed:
		show_victory()

func restart_game() -> void:
	if transition_busy: return
	run.hearts = run.max_hearts
	if is_instance_valid(world): world.hearts = run.hearts
	change_zone(run.checkpoint.zone,run.checkpoint.entry,"")

func return_to_menu() -> void:
	if transition_busy: return
	if is_instance_valid(world): world.persist()
	super.return_to_menu()
	audio.set_profile("forest")

func advance_dialogue() -> void:
	if screen != "dialogue": return
	dialogue_index += 1
	if dialogue_index >= dialogue_lines.size(): finish_dialogue()
	else: _update_dialogue()

func finish_dialogue() -> void:
	var completed_id := dialogue_id
	_clear_dialogue()
	show_screen("playing")
	if is_instance_valid(world): world.dialogue_completed(completed_id)

func play_movie(kind: String) -> void:
	skip_movie = false
	movie.kind = kind
	movie.clock = 0
	movie.show()
	fade.color.a = 0
	var captions := {"fall":"La tierra cede bajo sus pies…\nElizabeth desciende hacia el reino de las raíces.","king_reveal":"Las estatuas callan.\nPero algo respira detrás de la corona.","liberation":"La sombra abandona al Rey Conejo.\n«Gracias, Elizabeth. Has devuelto la paz a nuestro reino».\nLos conejos celebran. Elizabeth recibe un nuevo corazón."}
	movie_text.text = captions.get(kind,"")+"\n\nE / Espacio / Escape para omitir"
	var remaining := 5.0 if kind == "liberation" else 3.0
	while remaining > 0 and not skip_movie:
		await get_tree().process_frame
		remaining -= get_process_delta_time()
	movie.hide()
	fade.color.a = 1

func on_milestone(id: String) -> void:
	if id == "liberation":
		transition_busy = true
		show_screen("transition")
		await play_movie("liberation")
		fade.color.a = 0
		transition_busy = false
		show_victory()
	elif id == "victory": show_victory()

func show_victory() -> void:
	if is_instance_valid(world): world.hud.refresh_progress()
	summary_text.text = "Salvaste al Señor Ratón, venciste a los guardianes\ny liberaste al Rey Conejo.\n\nUn cuarto corazón acompañará a Elizabeth.\n\n%d:%02d de aventura · %d recuerdos encontrados\n%d caídas · %d reintentos"%[int(run.elapsed)/60,int(run.elapsed)%60,run.fragment_count(),run.falls,run.deaths]
	show_screen("victory")

func _input(event: InputEvent) -> void:
	if event.is_echo(): return
	if transition_busy:
		if event.is_action_pressed("interact") or event.is_action_pressed("jump") or event.is_action_pressed("pause"): skip_movie = true
		get_viewport().set_input_as_handled()
		return
	if screen == "dialogue" and event.is_action_pressed("pause"):
		finish_dialogue()
		get_viewport().set_input_as_handled()
		return
	if screen in ["confirm_checkpoint","confirm_new"] and event.is_action_pressed("pause"):
		show_screen("playing" if screen == "confirm_checkpoint" else "main")
		get_viewport().set_input_as_handled()
		return
	super._input(event)

func exit_game() -> void:
	if is_instance_valid(world): world.persist()
	super.exit_game()
