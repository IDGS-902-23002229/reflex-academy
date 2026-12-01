extends Node
## Corre todas las pruebas de tests/test_*.gd y termina con "RESULTADO: N ok, M fallos".
## Se lanza con tools/run_tests.sh (Godot en modo headless).
## Un error de script durante una prueba (p. ej. llamar una función que no existe) la marca FAIL.


## Cuenta los errores de script que ocurren mientras corre cada prueba.
class ErrorCounter extends Logger:
	var errors: Array[String] = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_SCRIPT and error_type != ERROR_TYPE_ERROR:
			return
		_mutex.lock()
		errors.append("%s (%s:%d %s)" % [rationale if rationale != "" else code, file.get_file(), line, function])
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take() -> Array[String]:
		_mutex.lock()
		var out := errors.duplicate()
		errors.clear()
		_mutex.unlock()
		return out


## Las pruebas borran y escriben la partida guardada: solo corren en la copia de tools/run_tests.sh,
## que cambia el nombre del proyecto (si alguien abre esta escena con F6 en el editor, no hace nada).
static func safe_to_run(project_name: String) -> bool:
	return project_name == "Reflex Academy Tests"


func _ready() -> void:
	if not safe_to_run(str(ProjectSettings.get_setting("application/config/name"))):
		push_error("Las pruebas solo corren con: bash tools/run_tests.sh (protegen tu partida guardada).")
		get_tree().quit(2)
		return
	var counter := ErrorCounter.new()
	OS.add_logger(counter)
	await get_tree().process_frame
	var passed := 0
	var failed := 0
	var files := Array(DirAccess.get_files_at("res://tests"))
	files.sort()
	for f in files:
		if not (f.begins_with("test_") and f.ends_with(".gd")) or f in ["test_case.gd", "test_runner.gd"]:
			continue
		var script: GDScript = load("res://tests/" + f)
		if script == null or not script.can_instantiate():
			print("FAIL %s: no compila" % f)
			failed += 1
			continue
		for m in script.get_script_method_list():
			var method: String = m["name"]
			if not method.begins_with("test_"):
				continue
			var t = script.new()
			t.reset_game()
			counter.take()
			await t.call(method)
			await get_tree().process_frame
			var engine_errors: Array = counter.take()
			if t.allow_engine_errors:
				engine_errors = []
			var problems: Array = t.failures + engine_errors.map(func(e): return "ERROR " + e)
			if problems.is_empty():
				print("PASS %s::%s" % [f, method])
				passed += 1
			else:
				print("FAIL %s::%s: %s" % [f, method, " | ".join(problems.slice(0, 4))])
				failed += 1
	OS.remove_logger(counter)
	print("RESULTADO: %d ok, %d fallos" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)
