extends "res://tests/test_case.gd"
## Pantalla de cartas: muestra 3 tarjetas y devuelve el control al cerrarse.

const CARD_PICK := preload("res://scripts/ui/card_pick.gd")


func _cards() -> Array:
	var list := []
	for i in 3:
		list.append({"id": "perk:%d" % i, "type": "perk", "rarity": ["comun", "rara", "epica"][i],
				"name": "Carta %d" % i, "desc": "Prueba", "target": "vida"})
	return list


func test_shows_three_buttons() -> void:
	var ui = CARD_PICK.new()
	Engine.get_main_loop().root.add_child(ui)
	ui.show_cards("PRUEBA", _cards(), 0)
	for i in 3:
		ok(ui.find_child("Pick%d" % i, true, false) != null, "falta el botón Pick%d" % i)
	ui.queue_free()


func test_choose_emits_picked() -> void:
	var ui = CARD_PICK.new()
	Engine.get_main_loop().root.add_child(ui)
	var got := []
	ui.picked.connect(func(c): got.append(c["id"]))
	ui.show_cards("PRUEBA", _cards(), 0)
	ui.choose(1)
	eq(got, ["perk:1"])
	ok(not ui.visible, "se cierra al elegir")
	ui.queue_free()


func test_hide_cards_releases_input() -> void:
	var ui = CARD_PICK.new()
	Engine.get_main_loop().root.add_child(ui)
	ui.show_cards("PRUEBA", _cards(), 0)
	ok(Game.ui_open, "abierta bloquea al jugador")
	ui.hide_cards()
	ok(not Game.ui_open, "cerrada libera al jugador")
	ui.queue_free()
