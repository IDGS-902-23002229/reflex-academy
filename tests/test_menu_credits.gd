extends "res://tests/test_case.gd"
## Portada: créditos con los nombres de los dos autores, dentro del panel oscuro de la izquierda.

const MENU := preload("res://scenes/menu.tscn")


func test_credits_name_both_authors() -> void:
	var menu = MENU.instantiate()
	Engine.get_main_loop().root.add_child(menu)
	await Engine.get_main_loop().process_frame
	var credits: Label = menu.get_node("UI/Credits")
	ok(credits.text.contains("Oziel Alejandro Pavón Gabriel"), "aparece Oziel")
	ok(credits.text.contains("Ángel Santoyo"), "aparece Ángel")
	var right_edge: float = credits.offset_left + credits.get_minimum_size().x
	ok(right_edge <= 620.0, "cabe en el panel oscuro (termina en %f)" % right_edge)
	menu.queue_free()


func test_info_line_does_not_cover_credits() -> void:
	var menu = MENU.instantiate()
	Engine.get_main_loop().root.add_child(menu)
	await Engine.get_main_loop().process_frame
	var vbox: Control = menu.get_node("UI/Center/VBox")
	var credits_top: float = 720.0 + (menu.get_node("UI/Credits") as Label).offset_top   # 672 en 1280×720
	# La columna se centra en 720 px: su borde de abajo queda en 360 + alto/2
	var bottom: float = 360.0 + vbox.get_combined_minimum_size().y / 2.0
	ok(bottom <= credits_top - 4.0, "la línea de progreso termina en %f y los créditos empiezan en %f" % [bottom, credits_top])
	menu.queue_free()
