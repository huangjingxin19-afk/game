class_name ForestSheet
extends Resource

@export var id: StringName
@export_enum("青","橙","紫","黄") var color := 0
@export var cells: Array[Vector2i] = []
@export var required := true
@export var target: Array[Vector2i] = []
