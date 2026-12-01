extends "res://tests/test_case.gd"
## Selector de armas del HUD: hay imagen para cada arma y la flecha apunta al lado correcto.

const CARD := preload("res://scripts/ui/weapon_card.gd")


func test_every_weapon_has_icon() -> void:
	for id in Game.WEAPON_ORDER:
		ok(ResourceLoader.exists("res://ui/weapons/%s.png" % id), "falta la imagen de %s" % id)


func test_direction_next_prev_and_wrap() -> void:
	var card = CARD.new()
	Engine.get_main_loop().root.add_child(card)
	var owned := ["blaster", "rifle", "sniper"]
	card.set_weapon("blaster", owned, Color.CYAN)
	card.set_weapon("rifle", owned, Color.CYAN)
	eq(card._dir, 1, "siguiente arma: a la derecha")
	card.set_weapon("blaster", owned, Color.CYAN)
	eq(card._dir, -1, "arma anterior: a la izquierda")
	card.set_weapon("sniper", owned, Color.CYAN)
	eq(card._dir, -1, "de la primera a la última da la vuelta por la izquierda")
	card.set_weapon("blaster", owned, Color.CYAN)
	eq(card._dir, 1, "de la última a la primera da la vuelta por la derecha")
	card.queue_free()


func test_single_weapon_does_not_animate() -> void:
	var card = CARD.new()
	Engine.get_main_loop().root.add_child(card)
	card.set_weapon("blaster", ["blaster"], Color.CYAN)
	eq(card._current, "blaster")
	eq(card._t, 1.0, "con una sola arma no hay animación")
	card.queue_free()
