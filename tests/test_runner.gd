extends Node
## Corre todas las pruebas de tests/test_*.gd y termina con "RESULTADO: N ok, M fallos".
## Se lanza con tools/run_tests.sh (Godot en modo headless).


func _ready() -> void:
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
			await t.call(method)
			if t.failures.is_empty():
				print("PASS %s::%s" % [f, method])
				passed += 1
			else:
				print("FAIL %s::%s: %s" % [f, method, " | ".join(t.failures)])
				failed += 1
	print("RESULTADO: %d ok, %d fallos" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)
