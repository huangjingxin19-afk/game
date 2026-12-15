extends Resource
const Level = preload("res://levels/level_data.gd")
const Step = preload("res://tutorial/tutorial_step.gd")

@export var id: String
@export var title: String
@export var icon: Texture2D
@export_multiline var note: String
@export var initial_prompt: String
@export var example: Level
@export var steps: Array[Step] = []
@export var require_win := false
## Optional independent second example in the same popup and read record.
@export var follow_up: Resource
