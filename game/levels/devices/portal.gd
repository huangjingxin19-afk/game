class_name PaperPortal
extends "res://levels/devices/device.gd"

@export var entry := NONE
@export var exit := NONE
@export_enum("固定:-2", "跟随青纸:0", "跟随橙纸:1") var owner := -2


func kind() -> StringName:
	return &"portal"


func collect(spec: Dictionary) -> String:
	if entry == NONE or exit == NONE or owner not in [-2,0,1]:
		return "请填写有效的传送入口、出口和归属"
	spec.entry = entry
	spec.exit = exit
	spec.portal_owner = owner
	return ""
