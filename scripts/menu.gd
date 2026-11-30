extends Node3D
## Menú principal.

@onready var btn_new: Button = $UI/Center/VBox/Buttons/NewGame
@onready var btn_continue: Button = $UI/Center/VBox/Buttons/Continue
@onready var btn_controls: Button = $UI/Center/VBox/Buttons/Controls
@onready var btn_options: Button = $UI/Center/VBox/Buttons/Options
@onready var options: Control = $UI/Options
@onready var records_label: Label = $UI/Records
@onready var btn_quit: Button = $UI/Center/VBox/Buttons/Quit
@onready var info_label: Label = $UI/Center/VBox/Info
@onready var controls_panel: Control = $UI/ControlsPanel
@onready var btn_close_controls: Button = $UI/ControlsPanel/Panel/Margin/VBox/Close

var _confirm_new := false


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play_music()
	controls_panel.visible = false
	btn_continue.disabled = not Game.has_save()
	if Game.has_save():
		info_label.text = "Progreso guardado  ·  Nivel %d  ·  %s  ·  ◈ %s" % [Game.level(), Game.rank(),
				"∞" if Game.dev_mode else str(Game.credits)]
	else:
		info_label.text = "Nuevo recluta"
	var lines := PackedStringArray(["RÉCORDS"])
	for id in Game.ROOM_ORDER:
		var rec: Dictionary = Game.best.get(id, {})
		if rec.is_empty():
			lines.append("%s    —" % Game.ROOMS[id]["short"])
		else:
			lines.append("%s    %s    %d pts" % [Game.ROOMS[id]["short"], Game.stars_text(Game.stars(id)), int(rec["score"])])
	if Game.secret_best_round > 0:
		lines.append("Simulación Omega    ronda %d%s" % [Game.secret_best_round, "  ★ superada" if Game.omega_cleared else ""])
	if Game.omega_best_wave > 0:
		lines.append("Omega roguelite    oleada %d  ·  %d victorias" % [Game.omega_best_wave, Game.omega_runs_won])
	if Game.rings_best > 0.0:
		lines.append("Circuito de jetpack    %.1f s" % Game.rings_best)
	records_label.text = "\n".join(lines)
	# v1.2: Práctica libre (el patio sin historia y con munición infinita)
	var btn_practice := btn_options.duplicate() as Button
	btn_practice.name = "Practice"
	btn_practice.text = "PRÁCTICA LIBRE"
	btn_new.get_parent().add_child(btn_practice)
	btn_new.get_parent().move_child(btn_practice, btn_new.get_index() + 1)
	btn_practice.pressed.connect(Game.start_practice)
	btn_practice.mouse_entered.connect(Sfx.play.bind("ui_hover", -8.0, 0.0))
	btn_practice.pressed.connect(Sfx.play.bind("ui_select", -4.0, 0.0))
	# v1.3: Modo feria (empieza en Omega, no guarda progreso)
	var btn_fair := btn_options.duplicate() as Button
	btn_fair.name = "Fair"
	btn_fair.text = "MODO FERIA · OMEGA"
	btn_new.get_parent().add_child(btn_fair)
	btn_new.get_parent().move_child(btn_fair, btn_practice.get_index() + 1)
	btn_fair.pressed.connect(Game.start_exhibition)
	btn_fair.mouse_entered.connect(Sfx.play.bind("ui_hover", -8.0, 0.0))
	btn_fair.pressed.connect(Sfx.play.bind("ui_select", -4.0, 0.0))
	btn_options.pressed.connect(options.open)
	btn_new.pressed.connect(_on_new)
	btn_continue.pressed.connect(Game.continue_game)
	btn_controls.pressed.connect(func(): controls_panel.visible = true)
	btn_close_controls.pressed.connect(func(): controls_panel.visible = false)
	btn_quit.pressed.connect(func(): get_tree().quit())
	for b in [btn_new, btn_continue, btn_controls, btn_options, btn_quit, btn_close_controls]:
		b.mouse_entered.connect(Sfx.play.bind("ui_hover", -8.0, 0.0))
		b.pressed.connect(Sfx.play.bind("ui_select", -4.0, 0.0))
	if btn_continue.disabled:
		btn_new.grab_focus()
	else:
		btn_continue.grab_focus()


func _on_new() -> void:
	if Game.has_save() and not _confirm_new:
		_confirm_new = true
		btn_new.text = "¿BORRAR PROGRESO? SÍ, EMPEZAR"
		return
	Game.new_game()
