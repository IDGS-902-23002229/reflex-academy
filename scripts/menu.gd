extends Node3D
## Menú principal.

## Portada: el agente del juego (el cuerpo de player.tscn, sin su script) posando a la derecha.
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const ACCENT_MAT := preload("res://materials/paint_orange.tres")
const GLOW_MAT := preload("res://materials/neon_cyan.tres")
const DETAILER := preload("res://scripts/fx/detailer.gd")
const AGENT_OFFSET := Vector3(1.7, -1.05, -3.6)   ## respecto a la cámara: a la derecha, frente a ella
const AGENT_TURN := 205.0                          ## grados: de frente a la cámara, en tres cuartos
const POSE_SECONDS := 4.5
## Poses: rotaciones de las articulaciones (mismas que usa player.gd) y la animación que se reproduce.
## Con animación, el brazo que ella mueve se deja en cero (así lo hace player.gd con sus máscaras).
const POSES := [
	{"name": "apuntar", "anim": "neutral", "arm_r": Vector3(1.57, 0.12, 0.0), "elbow_r": 0.0,
		"arm_l": Vector3(1.52, -0.5, 0.0), "elbow_l": 0.45, "leg_l": 0.18, "leg_r": -0.18, "head": -0.1},
	{"name": "saludar", "anim": "saludar", "arm_r": Vector3(0.25, 0.0, 0.05), "elbow_r": 1.1,
		"arm_l": Vector3.ZERO, "elbow_l": 0.0, "leg_l": 0.05, "leg_r": -0.05, "head": 0.0},
	{"name": "guardia", "anim": "mirar_alrededor", "arm_r": Vector3.ZERO, "elbow_r": 0.0,
		"arm_l": Vector3(0.0, 0.0, -0.08), "elbow_l": 0.25, "leg_l": 0.1, "leg_r": -0.1, "head": 0.0},
]

var _agent: Node3D
var _agent_anim: AnimationPlayer
var _pose := -1
var _pose_time := 0.0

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
	Sfx.set_ambience("menu")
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
	# Con 7 botones la línea de progreso (Info) quedaba encima de los créditos: columna más compacta
	btn_new.get_parent().add_theme_constant_override("separation", 4)
	$UI/Center/VBox.add_theme_constant_override("separation", 8)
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
	_add_cover_agent()


func _on_new() -> void:
	if Game.has_save() and not _confirm_new:
		_confirm_new = true
		btn_new.text = "¿BORRAR PROGRESO? SÍ, EMPEZAR"
		return
	Game.new_game()


# ------------------------------------------------------------------ PORTADA
## Saca el cuerpo y las animaciones del agente de player.tscn (sin el script del jugador, su cámara ni
## sus controles) y lo pone pegado a la cámara que gira: el patio se sigue moviendo detrás de él.
func _add_cover_agent() -> void:
	var source := PLAYER_SCENE.instantiate()
	var visual: Node3D = source.get_node("Visual")
	_agent_anim = source.get_node("AnimationPlayer")
	for n in [visual, _agent_anim]:
		for child in n.find_children("*", "", true, false):
			child.owner = null
		n.owner = null
		source.remove_child(n)
	source.free()
	_agent = Node3D.new()
	_agent.name = "CoverAgent"
	_agent.add_child(visual)
	_agent.add_child(_agent_anim)   # sus pistas apuntan a "Visual/..." desde este nodo
	$OrbitCamera.add_child(_agent)
	_agent.position = AGENT_OFFSET
	_add_detail(visual)
	_dress_agent(visual)
	_agent_anim.animation_finished.connect(_on_agent_anim_finished)
	_next_pose()
	_update_cover_agent(0.0)


## Las mismas piezas de detalle que pone player.gd (cuerpo y armas en 3ª persona); sus luces se
## llaman "Glow…" para que _dress_agent les dé el color de energía.
func _add_detail(visual: Node3D) -> void:
	DETAILER.detail_agent(visual)
	var tp := visual.find_child("WeaponsTP", true, false) as Node3D
	if tp:
		for id in Game.WEAPON_ORDER:
			var w := tp.get_node_or_null("W_" + id) as Node3D
			if w:
				DETAILER.detail_weapon(w, id)
	var blaster := visual.find_child("Blaster", true, false) as Node3D
	if blaster:
		DETAILER.bevel_tree(blaster, 0.22, 0.02)
	for m in visual.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.has_meta("detail") and (mi.material_override == DETAILER.GLOW \
				or mi.material_override == DETAILER.GLOW_DIM):
			mi.name = "GlowDetail"


## Color del traje, color de energía y el arma equipada (como en el juego).
func _dress_agent(visual: Node3D) -> void:
	var suit := (ACCENT_MAT as StandardMaterial3D).duplicate() as StandardMaterial3D
	suit.albedo_color = Game.suit_color()
	suit.emission_enabled = Game.suit_glows()
	suit.emission = Game.suit_color()
	var glow := (GLOW_MAT as StandardMaterial3D).duplicate() as StandardMaterial3D
	glow.albedo_color = Game.energy_color()
	glow.emission = Game.energy_color()
	for node in visual.find_children("*", "GeometryInstance3D", true, false):
		var geo := node as GeometryInstance3D
		var n := String(geo.name)
		if geo.material_override == ACCENT_MAT:
			geo.material_override = suit
		elif n.begins_with("Glow") or n == "GunStripe" or n == "Cell" or n == "Blade":
			geo.material_override = glow
	var hand := visual.get_node("Body/Torso/TorsoAct/ArmR/ShoulderRAct/ElbowR/ElbowRAct")
	var weapon_id: String = Game.equipped_weapon if Game.owns_weapon(Game.equipped_weapon) else "blaster"
	hand.get_node("Blaster").visible = weapon_id == "blaster"
	for w in hand.get_node("WeaponsTP").get_children():
		w.visible = String(w.name) == "W_" + weapon_id


func _pose_name() -> String:
	return POSES[_pose]["name"] if _pose >= 0 else ""


## Pasa a la siguiente pose: acomoda las articulaciones con una transición y reproduce su animación.
func _next_pose() -> void:
	_pose = (_pose + 1) % POSES.size()
	_pose_time = 0.0
	var p: Dictionary = POSES[_pose]
	var body := _agent.get_node("Visual/Body")
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tween.tween_property(body.get_node("Torso/TorsoAct/ArmR"), "rotation", p["arm_r"], 0.4)
	tween.tween_property(body.get_node("Torso/TorsoAct/ArmR/ShoulderRAct/ElbowR"), "rotation:x", p["elbow_r"], 0.4)
	tween.tween_property(body.get_node("Torso/TorsoAct/ArmL"), "rotation", p["arm_l"], 0.4)
	tween.tween_property(body.get_node("Torso/TorsoAct/ArmL/ShoulderLAct/ElbowL"), "rotation:x", p["elbow_l"], 0.4)
	tween.tween_property(body.get_node("LegL"), "rotation:x", p["leg_l"], 0.4)
	tween.tween_property(body.get_node("LegR"), "rotation:x", p["leg_r"], 0.4)
	tween.tween_property(body.get_node("Torso/TorsoAct/Head"), "rotation:x", p["head"], 0.4)
	_agent_anim.play(p["anim"], 0.25)


## Las animaciones del juego no se repiten solas: se vuelven a poner mientras dure la pose.
func _on_agent_anim_finished(anim_name: StringName) -> void:
	if _pose >= 0 and String(anim_name) == POSES[_pose]["anim"] and anim_name != &"neutral":
		_agent_anim.play(anim_name)


func _process(delta: float) -> void:
	if _agent != null:
		_update_cover_agent(delta)


func _update_cover_agent(delta: float) -> void:
	_pose_time += delta
	if _pose_time >= POSE_SECONDS:
		_next_pose()
	var cam: Camera3D = $OrbitCamera
	# Siempre derecho: solo gira en Y siguiendo a la cámara (la cámara mira hacia abajo)
	_agent.global_basis = Basis(Vector3.UP, cam.global_rotation.y + deg_to_rad(AGENT_TURN))
