class_name ChurchSpiderArena
extends SpectralSpiderArena

func _ready() -> void:
	$Terrain/LeftWall/Collision.disabled = true
	$Exit.destination_scene_path = exit_destination

func start(hero: Elizabeth) -> void:
	$Terrain/LeftWall/Collision.set_deferred("disabled", false)
	prepare_view(hero)
	super.start(hero)

func prepare_view(hero: Elizabeth) -> void:
	player = hero
	camera.limit_left = int(global_position.x)
	camera.limit_right = int(global_position.x + combat_width)
	camera.limit_top = int(global_position.y)
	camera.limit_bottom = int(global_position.y + 720)
	camera.position = Vector2(clampf(to_local(hero.global_position).x + 384, 640, combat_width - 640), 360)
	camera.enabled = true
	camera.make_current()

func restore_completed(hero: Elizabeth) -> void:
	player = hero
	active = false
	completed = true
	$Terrain/LeftWall/Collision.disabled = true
	$Terrain/RightWall/Collision.disabled = true
	$Exit.enabled = true

func _on_finished() -> void:
	super._on_finished()
	$Terrain/LeftWall/Collision.set_deferred("disabled", true)
