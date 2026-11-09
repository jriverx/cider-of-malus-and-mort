@tool
class_name SpectralSpiderSilhouette
extends "res://src/bosses/spectral_spider_part.gd"

@export_node_path("AnimatedSprite2D") var sprite_path := NodePath("../../Art")
@export var silhouettes: SpriteSilhouetteFrames
var _sprite: AnimatedSprite2D
var _shapes: Array[CollisionShape2D] = []
var _last_texture: Texture2D


func _ready() -> void:
	_sprite = get_node(sprite_path) as AnimatedSprite2D
	_sprite.animation_changed.connect(_sync_frame)
	_sprite.frame_changed.connect(_sync_frame)
	_sync_frame()


func _sync_frame() -> void:
	if not is_instance_valid(_sprite) or _sprite.sprite_frames == null or silhouettes == null: return
	var texture: Texture2D = _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	if texture == _last_texture: return
	_last_texture = texture
	var rectangles: PackedInt32Array = silhouettes.regions.get(texture.resource_path, PackedInt32Array()) if texture != null else PackedInt32Array()
	var needed: int = rectangles.size() / 4
	while _shapes.size() < needed:
		var region := CollisionShape2D.new()
		region.name = "Region%03d" % _shapes.size()
		region.shape = RectangleShape2D.new()
		add_child(region, false, Node.INTERNAL_MODE_BACK)
		_shapes.append(region)
	# Both drawing and hitbox inherit Facing, so mirroring never changes the pose.
	transform = get_parent().global_transform.affine_inverse() * _sprite.global_transform
	var origin: Vector2 = _sprite.offset - (texture.get_size() * 0.5 if _sprite.centered and texture != null else Vector2.ZERO)
	for index: int in _shapes.size():
		var region: CollisionShape2D = _shapes[index]
		region.disabled = index >= needed
		if region.disabled: continue
		var offset: int = index * 4
		var size := Vector2(rectangles[offset + 2], rectangles[offset + 3])
		region.shape.size = size
		region.position = Vector2(rectangles[offset], rectangles[offset + 1]) + size * 0.5 + origin
