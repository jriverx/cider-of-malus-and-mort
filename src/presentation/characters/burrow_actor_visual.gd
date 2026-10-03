@tool
extends Node2D
## Replaceable pixel artwork. The origin is at the feet; physics lives in the actor.
## One drawn pixel is three world units, matching the 16px dungeon tiles at 3x.

@export_enum("elizabeth", "rabbit", "mandrake", "npc") var actor_kind: String = "elizabeth":
	set(value):
		actor_kind = value
		queue_redraw()
@export var anim_name: String = "idle":
	set(value):
		if value != anim_name:
			animation_time = 0.0
		anim_name = value
@export var facing: Vector2 = Vector2.DOWN
@export var pixel_size: float = 3.0
const ART = preload("res://src/presentation/art_library.gd")
@export var art_id := ""
var art_animation := ""
var art_scale_compensation := Vector2.ONE
var art_clock := 0.0
var previous_art_animation := ""
var time: float = 0.0
var animation_time: float = 0.0

const PALETTE := {
	"k": Color("211d29"), "h": Color("292432"), "H": Color("514052"),
	"s": Color("d49480"), "S": Color("f0c3a0"), "e": Color("2b3036"),
	"r": Color("77283d"), "R": Color("b83d50"), "a": Color("e16a67"),
	"w": Color("f4dec0"), "g": Color("ac7740"), "G": Color("f0c76b"),
	"c": Color("7c9a86"), "C": Color("b4c9ad"), "b": Color("74584f"),
	"n": Color("c99570"), "N": Color("e8bd8d"), "l": Color("395b47"),
	"L": Color("729359"), "p": Color("99527d"), "P": Color("e693ba"),
	"W": Color("fff3d2"), "t": Color("d0beb0"), "u": Color("aa8890"),
}

const ELIZABETH := [
	".....kkkk.....", "....khHHhk....", "...khhhhhhk...", "...hGhhGGhh...",
	"...hSSSsShh...", "...hSeSeshh...", "....sSSShhh...", "....kwSkhHh...",
	"..krRwRrkHhk..", "..sRRRRRrkHhs.", "..SRRGRRrkHhS.", "...kGGGGk.gh..",
	"...rRRRark....", "..krRRRRark...", "..rRRRRRaRrk..", ".krRRRRRaRrrk.",
	".krrRRRRRrrrk.", "..kkkkkkkkkk..", "...kk...kk....",
]
const ELIZABETH_BACK := [
	".....kkkk.....", "....khHHhk....", "...khhhhhhk...", "...hGhhhhGh...",
	"...hhhhHHhh...", "...hhhhHhhh...", "...khhhhhhk...", "....kHhHhk....",
	"..krRkHhkRrk..", "..sRRkhHkRrks.", "..SRRkHhkRrkS.", "...kGGhgGGk...",
	"...rRRhgRrk...", "..krRRRRark...", "..rRRRRRaRrk..", ".krRRRRRaRrrk.",
	".krrRRRRRrrrk.", "..kkkkkkkkkk..", "...kk...kk....",
]
const RABBIT := [
	"..kk......kk..", ".kWWk....kWWk.", ".kWuk....kuWk.", ".kWuk....kuWk.",
	"..kWk....kWk..", "..kWtkkkkWWk..", "..kWWWWWWWtk..", ".kWWWtWWWWWWk.",
	".kWrWWWWrWWtk.", ".kWWkWWkWWWtk.", "..kWWWuWWWtk..", "...ktWWWWtk...",
	"...kWWWWWWk...", "..kWWWWWtWtk..", "..kWWWWtWWtk..", "..ktWWWWttk...",
	"...ktWWttk....", "..kWWk.kWWk...", "..kkkk.kkkk...",
]
const NPC := [
	"...kk....kk...", "..kWWk..kWWk..", "..kWuk..kuWk..", "..kWuk..kuWk..",
	"...kkkkkkkk...", "...kllllllk...", "...kllLLllk...", "..kGGGGGGGGk..",
	"..kWWWWWWWWk..", "..kWgWWgWWWk..", "..kgWggWgWtk..", "..kWWuWWWttk..",
	"...ktWWWWtk...", "..kclwGwlcWk..", ".kWclwGwlckWk.", ".kWclwGwlckWk.",
	"..kcllGllck.b.", "..klclGlclk.b.", "..kklllllkk.b.", "..kWWk.kWWk.b.",
	"..kkkk.kkkk.bb",
]
const MANDRAKE := [
	".....PP.......", "....PGPP......", ".....Pl..LL...", "..LL.ll.LLLL..",
	".LLLLlLlLLl...", "..lLLLllLl....", "....llLll.....", ".....bb.......",
	"....bNNnb.....", "...bNNNNnb....", "..bNNNNNNnb...", "..bNkNNkNnb...",
	"..bNNNNNNnb...", ".bNbNNnnNbNb..", ".nbNbNNNbNbn..", "...bNNNNnb....",
	"...bnnbnnb....", "..bNnb.bNnb...", "..nb.....bn...",
]


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	var current := art_animation if not art_animation.is_empty() else anim_name
	if current != previous_art_animation:
		art_clock = 0.0
		previous_art_animation = current
	else: art_clock += delta
	time += delta
	animation_time += delta
	queue_redraw()


func draw_external() -> bool:
	var ids := {"elizabeth":"characters/elizabeth", "npc":"characters/rabbit_host", "mouse":"characters/mouse", "smith":"characters/smith", "rabbit":"enemies/rabbit", "mandrake":"enemies/mandrake", "bug":"enemies/bug", "statue":"bosses/statue_01", "king":"bosses/king"}
	var id: String = art_id if not art_id.is_empty() else ids.get(actor_kind, "")
	var state := art_animation if not art_animation.is_empty() else anim_name
	draw_set_transform(Vector2.ZERO, 0, art_scale_compensation)
	var drawn := ART.draw(self, id, state, facing, art_clock, pixel_size)
	draw_set_transform(Vector2.ZERO)
	return drawn

func _draw() -> void:
	if draw_external(): return
	var frame: Array = ELIZABETH_BACK if facing.y < -0.5 else ELIZABETH
	match actor_kind:
		"rabbit": frame = RABBIT
		"mandrake": frame = MANDRAKE
		"npc": frame = NPC
	var flip: float = -1.0 if facing.x < -0.25 else 1.0
	var bob: float = 0.0
	if anim_name == "idle" or anim_name == "recover":
		bob = -1.0 if sin(time * 2.5) > 0.8 else 0.0
	elif anim_name == "walk":
		bob = -1.0 if int(time * 9.0) % 2 == 0 else 0.0
	elif anim_name == "attack":
		bob = -1.0
	elif anim_name == "scream":
		bob = float(int(time * 18.0) % 2)
	var squish := Vector2.ONE
	var origin := Vector2(0, bob * pixel_size)
	var angle := 0.0
	var buried_pixels := 0.0
	if anim_name == "jump":
		squish = Vector2(0.95, 1.05)
	elif anim_name == "emerge":
		if actor_kind == "mandrake":
			buried_pixels = 12.0 * (1.0 - minf(animation_time / 0.6, 1.0))
		else:
			squish.y = lerpf(0.25, 1.0, minf(animation_time / 0.45, 1.0))
	elif anim_name == "dead":
		angle = lerpf(0.0, -PI / 2.0, minf(animation_time * 4.0, 1.0))
		squish *= maxf(0.1, 1.0 - animation_time * 0.5)
		origin.y += 3.0
	if actor_kind == "mandrake" and anim_name == "idle":
		buried_pixels = 12.0
		bob = 0
	if actor_kind == "rabbit" and anim_name == "recover" and animation_time < 0.25:
		squish = Vector2(1.12, 0.78)
		origin.y = 0
	origin.y += roundf(buried_pixels) * pixel_size
	draw_set_transform(origin, angle, Vector2(flip, 1) * pixel_size * squish)
	var offset := Vector2(-7, -frame.size())
	for y in frame.size():
		var row: String = frame[y]
		for x in row.length():
			var key := row.substr(x, 1)
			if not PALETTE.has(key):
				continue
			var color: Color = PALETTE[key]
			if anim_name == "hurt" and int(time * 18) % 2 == 0:
				color = color.lerp(Color("fff1ca"), 0.7)
			var pixel := offset + Vector2(x, y)
			if buried_pixels > 0 and pixel.y + roundf(buried_pixels) >= 0:
				continue
			if anim_name == "walk" and y >= frame.size() - 2:
				pixel.y -= float(int(time * 9.0 + (0 if x < 7 else 1)) % 2)
			draw_rect(Rect2(pixel, Vector2.ONE), color)
	if actor_kind == "elizabeth" and absf(facing.x) > 0.5:
		# A profile nose and forward eye make sword direction readable when idle.
		draw_rect(Rect2(2, -14, 2, 2), PALETTE["S"])
		draw_rect(Rect2(2, -14, 1, 1), PALETTE["e"])
	if actor_kind == "mandrake" and anim_name == "scream":
		draw_rect(Rect2(-1, -6, 3, 4), PALETTE["k"])
		draw_rect(Rect2(0, -4, 1, 2), PALETTE["p"])
		# Lit flowers give a clear visual cue even with audio muted.
		draw_rect(Rect2(-2, -18, 2, 2), PALETTE["W"])
	if actor_kind == "elizabeth" and anim_name == "attack":
		draw_rect(Rect2(5, -9, 2, 2), PALETTE["S"])
	draw_set_transform(Vector2.ZERO)
