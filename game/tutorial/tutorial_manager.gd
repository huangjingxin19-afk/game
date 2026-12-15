extends RefCounted

const Plan = preload("lesson_plan.gd")
const Card = preload("res://tutorial/tutorial_card.gd")
const Player = preload("res://tutorial/tutorial_player.gd")
const CATALOG = preload("res://tutorial/catalog.tres")

signal acknowledged
signal finished(replay: bool)

var guides: Dictionary = CATALOG.by_id()
var read_ids := {}
var card := Card.new()
var queue: Array[Player] = []
var replay := false
var art: Resource


func attach(parent: Control) -> void:
	parent.add_child(card)
	card.build(advance, close)


func available(level: Dictionary, include_read: bool) -> Array[Player]:
	return prepare_ids(Plan.review_ids(level) if include_read else level.get("tutorial_ids", []), include_read)


func prepare_ids(ids: Array, include_read := false) -> Array[Player]:
	var players: Array[Player] = []
	var added := {}
	for id in ids:
		if added.has(id) or not guides.has(id) or (read_ids.has(id) and not include_read):
			continue
		added[id] = true
		var player := Player.new()
		if player.prepare(guides[id]):
			players.append(player)
		else:
			push_warning("Skipping invalid tutorial: " + str(id))
	return players


func begin(players: Array[Player], theme_art: Resource, review: bool) -> void:
	queue = players.duplicate()
	art = theme_art
	replay = review
	card.present(queue.front(), art, queue.size() > 1, replay)


func advance() -> void:
	if queue.is_empty():
		return
	var current: Player = queue.pop_front()
	if not replay:
		read_ids[current.guide.id] = true
		acknowledged.emit()
	if queue.is_empty():
		_finish()
	else:
		card.present(queue.front(), art, queue.size() > 1, replay)


func close() -> void:
	if queue.is_empty():
		return
	if not replay:
		for player in queue:
			read_ids[player.guide.id] = true
		acknowledged.emit()
	queue.clear()
	_finish()


func _finish() -> void:
	card.dismiss()
	finished.emit(replay)
