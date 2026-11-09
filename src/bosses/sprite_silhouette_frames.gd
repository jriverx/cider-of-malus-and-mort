@tool
class_name SpriteSilhouetteFrames
extends Resource

## Per-texture opaque regions in source pixels, packed as x, y, width, height.
## A frame's rectangles cover the drawing while leaving the gaps between legs open.
@export var source_cell_size: int = 12
@export var regions: Dictionary = {}
