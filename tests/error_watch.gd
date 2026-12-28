extends Logger
## Remembers every error in the project's own files, so a test cannot pass while something is broken.
## An error stops a function without telling whoever called it, so checks after it would simply be skipped.

var _seen: Array[String] = []
var _lock := Mutex.new() # Errors can come from other threads.


func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	var text := "%s (%s:%d)" % [rationale if rationale != "" else code, file, line]
	# The engine's own complaints, such as a missing sound card, are not the map's fault.
	if error_type == ERROR_TYPE_ERROR and not text.contains("res://"):
		return
	_lock.lock()
	if not _seen.has(text):
		_seen.append(text)
	_lock.unlock()


## The errors since the last time this was asked.
func take() -> Array[String]:
	_lock.lock()
	var found := _seen.duplicate()
	_seen.clear()
	_lock.unlock()
	return found
