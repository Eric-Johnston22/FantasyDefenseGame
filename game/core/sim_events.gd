class_name SimEvents
extends RefCounted
## Sim -> presentation event queue (Event Queue pattern). The sim appends during step();
## presentation drains once per rendered frame, so several ticks per frame are fine.
## Only low-frequency events go here ("gate_passed", "boss_phase"). High-frequency events
## (hits, deaths) get packed arrays when combat lands (G12) - never a Dictionary per hit.

const RARE_CAP: int = 256

var rare: Array[Dictionary] = []
## Every event ever pushed, never drained (balance metrics: SimMetrics.timeline shares it).
var history: Array[Dictionary] = []
## Events lost because nobody drained the queue (a headless loop that never drains, or a bug).
var dropped: int = 0


func push(kind: StringName, tick: int, data: Dictionary = {}) -> void:
	var e: Dictionary = data.duplicate()
	e["kind"] = kind
	e["tick"] = tick
	history.append(e)
	if rare.size() >= RARE_CAP:
		dropped += 1
		return
	rare.append(e)


## Returns all queued events (oldest first) and empties the queue.
func drain() -> Array[Dictionary]:
	var out: Array[Dictionary] = rare
	rare = []
	return out


func clear() -> void:
	rare.clear()
	dropped = 0
