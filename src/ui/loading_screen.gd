extends CanvasLayer
## Real threaded-loading progress, presented over the supplied landscape.
@export_range(0.1, 3.0, 0.05) var rotation_period: float = 1.6
@onready var spinner: TextureRect = $Overlay/Spinner
@onready var reveal: Control = $Overlay/Text/Reveal
var progress: float = 0.0
var displayed_progress: float = 0.0

func _ready() -> void:
	spinner.resized.connect(func(): spinner.pivot_offset = spinner.size * 0.5)
	spinner.pivot_offset = spinner.size * 0.5
	visibility_changed.connect(_visibility_changed)

func _visibility_changed() -> void:
	if visible:
		progress = 0.0
		displayed_progress = 0.0
		spinner.rotation = 0.0
		reveal.size.x = 0.0

func set_progress(value: float) -> void:
	progress = maxf(progress, clampf(value, 0.0, 1.0))

func _process(delta: float) -> void:
	if not visible: return
	spinner.rotation = fposmod(spinner.rotation + TAU * delta / rotation_period, TAU)
	displayed_progress = move_toward(displayed_progress, progress, delta * 2.0)
	reveal.size.x = $Overlay/Text.size.x * displayed_progress
