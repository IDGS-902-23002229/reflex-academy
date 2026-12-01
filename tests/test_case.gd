extends RefCounted
## Base de todas las pruebas (tests/test_*.gd). Cada método test_* es una prueba.
## eq() y ok() anotan fallos; el runner (test_runner.gd) los imprime.

var failures: Array[String] = []
var allow_engine_errors := false   ## true en pruebas que provocan a propósito un error del motor


func eq(actual, expected, msg := "") -> void:
	if not _same(actual, expected):
		failures.append("%sesperaba %s, obtuve %s" % [(msg + ": ") if msg != "" else "", str(expected), str(actual)])


func ok(cond: bool, msg := "") -> void:
	if not cond:
		failures.append(msg if msg != "" else "condición falsa")


## Deja Game (y Run, si existe) como una partida nueva, sin guardar nada.
func reset_game() -> void:
	var run = Engine.get_main_loop().root.get_node_or_null("Run")
	if run != null and run.has_method("end_run"):
		run.end_run()
	Game.owned_weapons = {"blaster": 1}
	Game.upgrades = {}
	Game.equipped_weapon = "blaster"
	Game.owned_colors = {"cian": true}
	Game.gun_color = "cian"
	Game.owned_skins = {"rango": true}
	Game.equipped_skin = "rango"
	Game.graduated = false
	Game.credits = 0
	Game.xp = 0
	Game.dev_mode = false
	Game.god_mode = false
	if "exhibition" in Game:
		Game.set("exhibition", false)
	Game.input_locked = false
	Game.ui_open = false
	Engine.time_scale = 1.0
	if "omega_cores" in Game:
		Game.set("omega_cores", 0)
		Game.set("omega_lab", {})
		Game.set("omega_runs_won", 0)
		Game.set("omega_best_wave", 0)
	if "omega_heat" in Game:
		Game.set("omega_heat", 0)
		Game.set("omega_heat_won", 0)


func _same(a, b) -> bool:
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _same(a[i], b[i]):
				return false
		return true
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for k in a:
			if not b.has(k) or not _same(a[k], b[k]):
				return false
		return true
	var numeric := [TYPE_INT, TYPE_FLOAT]
	if typeof(a) != typeof(b) and not (typeof(a) in numeric and typeof(b) in numeric):
		return false
	return a == b
