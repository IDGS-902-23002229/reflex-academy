extends Control
## Panel de opciones (lo usan el menú principal y el menú de pausa).
## También muestra dónde se guarda el progreso y acepta códigos de prueba:
## ARIADEV (todo desbloqueado), CREDITOS (+50,000), INMORTAL (no pierdes vidas), NORMAL (desactiva).

signal closed

@onready var sens: HSlider = $Panel/Margin/VBox/Sens/Slider
@onready var sens_value: Label = $Panel/Margin/VBox/Sens/Value
@onready var music: HSlider = $Panel/Margin/VBox/Music/Slider
@onready var music_value: Label = $Panel/Margin/VBox/Music/Value
@onready var sfx: HSlider = $Panel/Margin/VBox/Sfx/Slider
@onready var sfx_value: Label = $Panel/Margin/VBox/Sfx/Value
@onready var fov: HSlider = $Panel/Margin/VBox/Fov/Slider
@onready var fov_value: Label = $Panel/Margin/VBox/Fov/Value
@onready var fullscreen: CheckButton = $Panel/Margin/VBox/Fullscreen
@onready var first_person: CheckButton = $Panel/Margin/VBox/FirstPerson
@onready var done: Button = $Panel/Margin/VBox/Done
@onready var code_input: LineEdit = $Panel/Margin/VBox/Code/Input
@onready var code_apply: Button = $Panel/Margin/VBox/Code/Apply
@onready var code_result: Label = $Panel/Margin/VBox/CodeResult
@onready var save_path: Label = $Panel/Margin/VBox/SavePath

var _syncing := false
var difficulty_btn: OptionButton
var infinite_ammo: CheckButton
var _pad_sens := false        ## v1.5: el slider de sensibilidad está ajustando el control
var headphones: CheckButton   ## v1.5
var vibration: CheckButton    ## v1.5


func _ready() -> void:
	visible = false
	_build_v12_options()
	for s in [sens, music, sfx, fov]:
		s.value_changed.connect(_on_changed)
	fullscreen.toggled.connect(_on_changed)
	first_person.toggled.connect(_on_changed)
	done.pressed.connect(_on_done)
	done.pressed.connect(Sfx.play.bind("ui_select", -4.0, 0.0))
	code_apply.pressed.connect(_apply_code)
	code_input.text_submitted.connect(func(_t): _apply_code())


## v1.2: dificultad y munición infinita en el patio (se agregan por código al panel).
func _build_v12_options() -> void:
	var vbox: VBoxContainer = $Panel/Margin/VBox
	var row := HBoxContainer.new()
	row.name = "Difficulty"
	var label := Label.new()
	label.text = "Dificultad"
	label.custom_minimum_size = Vector2(170, 0)
	row.add_child(label)
	difficulty_btn = OptionButton.new()
	difficulty_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	difficulty_btn.add_item("FÁCIL  ·  torretas lentas, metas bajas", 0)
	difficulty_btn.add_item("NORMAL  ·  recomendada", 1)
	difficulty_btn.add_item("DIFÍCIL  ·  +25 % de recompensa", 2)
	row.add_child(difficulty_btn)
	vbox.add_child(row)
	vbox.move_child(row, first_person.get_index() + 1)
	infinite_ammo = CheckButton.new()
	infinite_ammo.text = "Munición infinita en el patio"
	vbox.add_child(infinite_ammo)
	vbox.move_child(infinite_ammo, row.get_index() + 1)
	difficulty_btn.item_selected.connect(func(i: int):
		if not _syncing:
			Game.difficulty = i
			Game.save_game())
	infinite_ammo.toggled.connect(func(on: bool):
		if not _syncing:
			Game.patio_infinite_ammo = on
			Game.save_game())
	# v1.5: audífonos / bocinas y vibración del control
	# los dos en una sola fila para que el panel quepa en 720p
	var audio_row := HBoxContainer.new()
	audio_row.name = "AudioPad"
	audio_row.add_theme_constant_override("separation", 10)
	vbox.add_child(audio_row)
	vbox.move_child(audio_row, infinite_ammo.get_index() + 1)
	headphones = CheckButton.new()
	headphones.text = "Modo audífonos"
	headphones.tooltip_text = "Apágalo si juegas con bocinas: el sonido se mezcla para un salón."
	headphones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	audio_row.add_child(headphones)
	headphones.toggled.connect(func(on: bool):
		if not _syncing:
			Game.headphones = on
			Game.apply_settings()
			Game.save_game())
	vibration = CheckButton.new()
	vibration.text = "Vibración"
	vibration.tooltip_text = "Vibración del control al disparar, recibir daño y con explosiones."
	vibration.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	audio_row.add_child(vibration)
	vibration.toggled.connect(func(on: bool):
		if not _syncing:
			Game.vibration = on
			Game.save_game()
			if on:
				Pad.rumble(0.4, 0.6, 0.25))


func _apply_code() -> void:
	var result := Game.apply_code(code_input.text)
	code_input.text = ""
	if result == "":
		Sfx.play("deny")
		code_result.text = "Código no válido."
	else:
		Sfx.play("levelup")
		code_result.text = result


func open() -> void:
	_sync()
	code_result.text = ""
	save_path.text = "Tu progreso se guarda en:\n%s" % Game.save_path_on_disk()
	visible = true
	if Pad.using_pad:
		sens.grab_focus()   # con control se empieza arriba y se baja con la cruceta
	else:
		done.grab_focus()


func _sync() -> void:
	_syncing = true
	_pad_sens = Pad.using_pad
	var sens_label: Label = sens.get_parent().get_node_or_null("Label")
	if sens_label:
		sens_label.text = "Sensibilidad del control" if _pad_sens else "Sensibilidad del mouse"
	sens.value = Game.pad_sensitivity if _pad_sens else Game.mouse_sensitivity
	music.value = Game.music_volume
	sfx.value = Game.sfx_volume
	fov.value = Game.fov
	fullscreen.button_pressed = Game.fullscreen
	first_person.button_pressed = Game.prefer_first_person
	difficulty_btn.select(Game.difficulty)
	infinite_ammo.button_pressed = Game.patio_infinite_ammo
	headphones.button_pressed = Game.headphones
	vibration.button_pressed = Game.vibration
	_syncing = false
	_update_labels()


func _update_labels() -> void:
	sens_value.text = "%.2f" % sens.value
	music_value.text = "%d%%" % roundi(music.value * 100.0)
	sfx_value.text = "%d%%" % roundi(sfx.value * 100.0)
	fov_value.text = "%d°" % roundi(fov.value)


func _on_changed(_value = null) -> void:
	if _syncing:
		return
	if _pad_sens:
		Game.pad_sensitivity = sens.value
	else:
		Game.mouse_sensitivity = sens.value
	Game.music_volume = music.value
	Game.sfx_volume = sfx.value
	Game.fov = fov.value
	Game.fullscreen = fullscreen.button_pressed
	if first_person.button_pressed != Game.prefer_first_person:
		var player = get_tree().get_first_node_in_group("player")
		if player != null:
			player.set_first_person(first_person.button_pressed)
		else:
			Game.prefer_first_person = first_person.button_pressed
	Game.apply_settings()
	_update_labels()


func _on_done() -> void:
	Game.save_game()
	visible = false
	closed.emit()
