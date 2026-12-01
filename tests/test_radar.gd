extends "res://tests/test_case.gd"
## Radar de Omega (estilo Halo): arriba = hacia donde miras, alcance 30 m.

const RADAR := preload("res://scripts/omega/radar.gd")
const SENTINEL := preload("res://scenes/enemies/sentinel.tscn")
const ELITES := preload("res://scripts/omega/elites.gd")
const SCENE := preload("res://scenes/rooms/omega_run.tscn")


func _near(a: Vector2, b: Vector2) -> bool:
	return a.distance_to(b) < 0.01


func test_ahead_is_up() -> void:
	var r: Dictionary = RADAR.project(Vector3.ZERO, 0.0, Vector3(0, 0, -15), 90.0)
	ok(_near(r.pos, Vector2(0, -45)), "adelante = arriba: %s" % str(r.pos))
	ok(not r.edge, "dentro del alcance")


func test_right_is_right() -> void:
	var r: Dictionary = RADAR.project(Vector3.ZERO, 0.0, Vector3(15, 0, 0), 90.0)
	ok(_near(r.pos, Vector2(45, 0)), "derecha = derecha: %s" % str(r.pos))


func test_rotates_with_view() -> void:
	var r: Dictionary = RADAR.project(Vector3.ZERO, PI / 2.0, Vector3(-15, 0, 0), 90.0)
	ok(_near(r.pos, Vector2(0, -45)), "mirando a -X, lo que está en -X sale arriba: %s" % str(r.pos))


func test_out_of_range_sticks_to_edge() -> void:
	var r: Dictionary = RADAR.project(Vector3.ZERO, 0.0, Vector3(0, 0, -60), 90.0)
	ok(r.edge, "fuera de alcance")
	ok(is_equal_approx(r.pos.length(), 90.0), "pegado al borde: %f" % r.pos.length())


func test_height_marks() -> void:
	eq(RADAR.project(Vector3.ZERO, 0.0, Vector3(0, 6, -5), 90.0).height, 1)
	eq(RADAR.project(Vector3.ZERO, 0.0, Vector3(0, -6, -5), 90.0).height, -1)
	eq(RADAR.project(Vector3.ZERO, 0.0, Vector3(0, 2, -5), 90.0).height, 0)


func test_blips_colors() -> void:
	var root: Window = Engine.get_main_loop().root
	var me := Node3D.new()
	var yaw := Node3D.new()
	yaw.name = "CameraRig"
	me.add_child(yaw)
	me.set("cam_yaw", yaw)
	root.add_child(me)
	var normal: Node3D = SENTINEL.instantiate()
	var elite: Node3D = SENTINEL.instantiate()
	var dead: Node3D = SENTINEL.instantiate()
	for e in [normal, elite, dead]:
		root.add_child(e)
	normal.global_position = Vector3(0, 0, -10)
	elite.global_position = Vector3(5, 0, -10)
	dead.global_position = Vector3(-5, 0, -10)
	ELITES.apply(elite, "veloz")
	dead.hit(dead.global_position, 99999.0)
	var radar = RADAR.new()
	root.add_child(radar)
	radar.player = me
	radar.yaw_node = yaw
	var list: Array = radar.blips().filter(func(b): return b["node"] in [normal, elite, dead])
	eq(list.size(), 2, "solo los vivos")
	if list.size() == 2:
		ok(list[0]["color"] != list[1]["color"], "el élite tiene otro color")
	for n in [normal, elite, radar, me]:
		n.queue_free()


func test_radar_only_in_omega() -> void:
	var arena = SCENE.instantiate()
	Engine.get_main_loop().root.add_child(arena)
	ok(arena.find_child("Radar", true, false) != null, "Omega tiene radar")
	arena.queue_free()
