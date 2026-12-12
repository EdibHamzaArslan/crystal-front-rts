class_name ProductionQueue
extends RefCounted
## FIFO build queue. In hold mode a finished item stays at the front (READY) until taken.

var _max_size: int
var _hold: bool
var _items: Array[Dictionary] = []  # {def, cost, time, progress}

func _init(max_size: int, hold_finished: bool) -> void:
	_max_size = max_size
	_hold = hold_finished

func enqueue(def: Resource, cost: int, time: float) -> bool:
	if _items.size() >= _max_size:
		return false
	_items.append({def = def, cost = cost, time = time, progress = 0.0})
	return true

## Removes item i and returns its full cost (0 if there is no such item).
func cancel(i: int) -> int:
	if i < 0 or i >= _items.size():
		return 0
	return _items.pop_at(i).cost

## Advances the front item by delta * speed seconds. Returns the defs that finished this tick.
func tick(delta: float, speed: float) -> Array[Resource]:
	var done: Array[Resource] = []
	var budget := delta * speed
	while not _items.is_empty():
		var it: Dictionary = _items[0]
		if _hold and it.progress >= it.time:
			break  # already READY, waiting to be taken
		it.progress += budget
		if it.progress < it.time:
			break
		budget = it.progress - it.time
		done.append(it.def)
		if _hold:
			it.progress = it.time
			break
		_items.pop_front()
	return done

func is_ready() -> bool:
	return _hold and not _items.is_empty() and _items[0].progress >= _items[0].time

func take_ready() -> Resource:
	if not is_ready():
		return null
	return _items.pop_front().def

func size() -> int:
	return _items.size()

func front_progress() -> float:
	if _items.is_empty():
		return 0.0
	var it: Dictionary = _items[0]
	return 1.0 if it.time <= 0.0 else clampf(it.progress / it.time, 0.0, 1.0)

func front_def() -> Resource:
	return null if _items.is_empty() else _items[0].def

func count_of(id: StringName) -> int:
	return _items.filter(func(it): return it.def.id == id).size()

func index_of_last(id: StringName) -> int:
	for i in range(_items.size() - 1, -1, -1):
		if _items[i].def.id == id:
			return i
	return -1
