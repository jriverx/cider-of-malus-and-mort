class_name ExtrasCard
extends Button
@onready var title_label: Label = $Margin/Row/Labels/Title
@onready var details_label: Label = $Margin/Row/Labels/Details
@onready var thumbnail: TextureRect = $Margin/Row/Thumbnail

func setup(document: ExtraDocument) -> void:
	title_label.text = document.title
	details_label.text = "%d páginas" % document.pages.size() if document.pages.size() != 1 else "1 página"
	if document.document_id == &"logo": details_label.text = "Imagen original"
	thumbnail.texture = document.thumbnail
	tooltip_text = document.title
