@tool
extends Node2D
## Motion wrapper. Configure the child Art node, never this runtime transform.
@export var actor_kind := "elizabeth"
@export var art_id := ""
var facing := Vector2.DOWN
var anim_name := "idle"
var art_animation := ""
var art_scale_compensation := Vector2.ONE

func _process(_delta: float) -> void:
	var fallback := get_node_or_null("Fallback")
	if fallback != null:
		fallback.actor_kind = actor_kind
		fallback.art_id = art_id
		fallback.facing = facing
		fallback.anim_name = anim_name
		fallback.art_animation = art_animation
		fallback.art_scale_compensation = art_scale_compensation / fallback.scale
	var sprite := get_node_or_null("Art")
	if sprite != null: sprite.play_state(art_animation if not art_animation.is_empty() else anim_name, facing)
