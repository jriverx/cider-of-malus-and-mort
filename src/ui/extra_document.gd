class_name ExtraDocument
extends Resource
@export var document_id: StringName
@export var title: String
@export var section: String = "Documentos del desarrollo"
@export var thumbnail: Texture2D
@export var pages: Array[ExtraPage] = []
