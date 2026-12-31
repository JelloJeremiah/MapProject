class_name LandGrid
extends RefCounted
## Answers to one question about the land, such as its height, worked out once for a whole map and then looked up.
## Large maps open seconds sooner with it, because grass and plants ask such questions millions of times.

## How many threads share work on the land. More is slower: every script that touches an object waits for the others in line,
## and with 16 of them the same work took five times as long as with 6.
const THREADS: int = 6

var _answers := PackedFloat32Array()
var _columns: int
var _step: float
var _corner: float


## Asks `question(x, z)` every `step` metres within `reach` metres of the middle, on several threads.
func _init(question: Callable, reach: float, step: float) -> void:
	_step = step
	_columns = ceili(reach / step) * 2 + 1
	_corner = -(_columns / 2) * step
	var rows: Array[PackedFloat32Array] = []
	rows.resize(_columns)
	var read := func(row: int) -> void:
		var line := PackedFloat32Array()
		for column in _columns:
			line.append(question.call(_corner + column * _step, _corner + row * _step))
		rows[row] = line
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(read, _columns, LandGrid.THREADS, true))
	for row in rows:
		_answers.append_array(row)


## Asks again for everything farther than `beyond` metres from the middle, when only the land out there has changed.
func renew(question: Callable, beyond: float) -> void:
	var rows: Array[PackedFloat32Array] = []
	rows.resize(_columns)
	var read := func(row: int) -> void:
		var line := _answers.slice(row * _columns, (row + 1) * _columns)
		var z := _corner + row * _step
		for column in _columns:
			var x := _corner + column * _step
			if x * x + z * z > beyond * beyond:
				line[column] = question.call(x, z)
		rows[row] = line
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(read, _columns, LandGrid.THREADS, true))
	_answers.clear()
	for row in rows:
		_answers.append_array(row)


func covers(x: float, z: float) -> bool:
	return x > _corner and z > _corner and x < -_corner and z < -_corner


## The answer here, blended from the four around it. Only asked where it `covers` the place.
func at(x: float, z: float) -> float:
	var u := (x - _corner) / _step
	var v := (z - _corner) / _step
	var column := int(u)
	var row := int(v)
	u -= column
	v -= row
	var here := row * _columns + column
	var north := _answers[here] + (_answers[here + 1] - _answers[here]) * u
	var south := _answers[here + _columns] + (_answers[here + _columns + 1] - _answers[here + _columns]) * u
	return north + (south - north) * v
