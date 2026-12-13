class_name PaperDevice
extends Resource
## Stable and unique within the level, independent of inspector array order.
@export var id: StringName
const NONE := Vector2i(-1,-1)


func kind() -> StringName:
	return &""


func collect(_spec: Dictionary) -> String:
	return "请选择具体的机关类型"
