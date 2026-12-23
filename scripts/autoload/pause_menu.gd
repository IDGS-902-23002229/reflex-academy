extends CanvasLayer
## Menú de pausa (Autoload "PauseMenu"). Se abre con ESC.

@onready var root_panel: Control = $Root
@onready var btn_resume: Button = $Root/Center/Panel/Margin/VBox/Resume
@onready var btn_camera: Button = $Root/Center/Panel/Margin/VBox/Camera
@onready var btn_skip: Button = $Root/Center/Panel/Margin/VBox/SkipTutorial
@onready var btn_hub: Button = $Root/Center/Panel/Margin/VBox/BackToHub
@onready var btn_menu: Button = $Root/Center/Panel/Margin/VBox/MainMenu
@onready var btn_quit: Button = $Root/Center/Panel/Margin/VBox/Quit
@onready var rank_label: Label = $Root/Center/Panel/Margin/VBox/Rank
@onready var btn_options: Button = $Root/Center/Panel/Margin/VBox/Options
@onready var center: Control = $Root/Center
@onready var options: Control = $Root/Options
var companion_card: PanelContainer   ## v1.5: QR y dirección de la pantalla para tablet
var ranking_card: PanelContainer     ## v1.5: ranking de Omega (rol de la compu, borrar)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root_panel.visible = false
	btn_resume.pressed.connect(close)
	btn_camera.pressed.connect(_toggle_camera)
	btn_skip.pressed.connect(_skip_tutorial)
	btn_hub.pressed.connect(_back_to_hub)
	btn_menu.pressed.connect(_main_menu)
	btn_quit.pressed.connect(func(): get_tree().quit())
	btn_options.pressed.connect(_open_options)
	options.closed.connect(_close_options)
	companion_card = preload("res://scripts/ui/companion_card.gd").new()
	companion_card.name = "CompanionCard"
	companion_card.anchor_left = 1.0
	companion_card.anchor_right = 1.0
	companion_card.anchor_top = 0.5
	companion_card.anchor_bottom = 0.5
	companion_card.offset_left = -292.0
	companion_card.offset_right = -24.0
	companion_card.offset_top = -190.0
	companion_card.offset_bottom = 190.0
	companion_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	root_panel.add_child(companion_card)
	ranking_card = preload("res://scripts/ui/ranking_card.gd").new()
	ranking_card.name = "RankingCard"
	ranking_card.anchor_top = 0.5
	ranking_card.anchor_bottom = 0.5
	ranking_card.offset_left = 24.0
	ranking_card.offset_right = 300.0
	ranking_card.offset_top = -200.0
	ranking_card.offset_bottom = 200.0
	ranking_card.theme = preload("res://ui/theme.tres")
	root_panel.add_child(ranking_card)
	for b in [btn_resume, btn_camera, btn_options, btn_skip, btn_hub, btn_menu, btn_quit]:
		b.mouse_entered.connect(Sfx.play.bind("ui_hover", -8.0, 0.0))
		b.pressed.connect(Sfx.play.bind("ui_select", -4.0, 0.0))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		# v1.5: con el control, B/Círculo solo regresa (en juego es dash); pausar es con Menú/Options
		var pad_back := event is InputEventJoypadButton \
				and (event as InputEventJoypadButton).button_index != JOY_BUTTON_START
		if pad_back and not root_panel.visible and not options.visible:
			return
		if options.visible:
			options._on_done()
		elif root_panel.visible:
			close()
		elif _can_pause():
			open()
		get_viewport().set_input_as_handled()


func _can_pause() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path != Game.MENU_SCENE


func open() -> void:
	get_tree().paused = true
	root_panel.visible = true
	center.visible = true
	options.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var in_room := get_tree().current_scene.is_in_group("room")
	btn_hub.visible = in_room
	btn_skip.visible = Game.tutorial_running
	rank_label.text = "NIVEL %d  ·  %s  ·  ◈ %s" % [Game.level(), Game.rank(),
			"∞" if Game.dev_mode else str(Game.credits)]
	_refresh_camera_text()
	_refresh_controls_text()
	btn_resume.grab_focus()


## v1.5: con control, la lista de controles muestra los botones de Xbox o PlayStation.
func _refresh_controls_text() -> void:
	var lbl: Label = center.get_node_or_null("Panel/Margin/VBox/Controls")
	if lbl == null:
		return
	if not lbl.has_meta("keyboard"):
		lbl.set_meta("keyboard", lbl.text)
	lbl.text = Pad.controls_text() if Pad.using_pad else String(lbl.get_meta("keyboard"))


func close() -> void:
	root_panel.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _toggle_camera() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player != null:
		player.set_first_person(not player.first_person)
	else:
		Game.prefer_first_person = not Game.prefer_first_person
	Game.save_game()
	_refresh_camera_text()


func _refresh_camera_text() -> void:
	btn_camera.text = "CÁMARA: %s" % ("1ª PERSONA" if Game.prefer_first_person else "3ª PERSONA")


func _skip_tutorial() -> void:
	close()
	var scene := get_tree().current_scene
	if scene.has_method("skip_tutorial"):
		scene.skip_tutorial()


func _back_to_hub() -> void:
	root_panel.visible = false
	Game.return_to_hub()


func _main_menu() -> void:
	root_panel.visible = false
	Game.go_to_menu()


func _open_options() -> void:
	center.visible = false
	options.open()


func _close_options() -> void:
	center.visible = true
	_refresh_camera_text()
	btn_options.grab_focus()
