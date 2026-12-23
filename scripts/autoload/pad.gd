extends Node
## v1.5: soporte de control (Autoload "Pad"). Xbox, PlayStation (DualShock 4, DualSense y DualSense
## Edge) y cualquier control que Windows reconozca. Uso:
##   Pad.using_pad          -> true si lo último que se tocó fue el control (cambia los textos de ayuda)
##   Pad.look_vector()      -> stick derecho ya con zona muerta y curva (lo usa player.gd para mirar)
##   Pad.shoot_just_pressed -> el gatillo derecho se acaba de apretar (armas de un tiro)
##   Pad.sprint_latched     -> correr con L3: se queda corriendo hasta que sueltas el stick
##   Pad.rumble(débil, fuerte, segundos)  -> vibración (respeta la opción "Vibración del control")
##   Pad.fix_text("[E]  ENTRAR")          -> cambia las teclas por los botones del control
##
## MAPA (Xbox / PlayStation):
##   Stick izq. mover · Stick der. mirar · L3 correr · R3 habilidad
##   RT/R2 disparar · LT/L2 apuntar (con la espada: bloquear)
##   A/Cruz saltar y jetpack · B/Círculo dash · X/Cuadrado recargar · Y/Triángulo interactuar
##   LB/L1 arma anterior · RB/R1 arma siguiente
##   Cruceta: ↑ inspeccionar · ↓ saludar · ← arma anterior usada · → habilidad
##   View/Create cámara 1ª-3ª · Menú/Options pausa
##   Paletas traseras (Elite / DualSense Edge, si el sistema las reporta): saltar, recargar, dash, arma

const DEADZONE := 0.18
const LOOK_DEADZONE := 0.12
const TRIGGER_ON := 0.45
const LOOK_SPEED := Vector2(3.4, 2.4)    ## rad/s a tope (horizontal, vertical) con sensibilidad 1.0

## acción -> botones del control
const BUTTONS := {
	"jump": [JOY_BUTTON_A, JOY_BUTTON_PADDLE1],
	"dash": [JOY_BUTTON_B, JOY_BUTTON_PADDLE3],
	"reload": [JOY_BUTTON_X, JOY_BUTTON_PADDLE2],
	"interact": [JOY_BUTTON_Y],
	"weapon_prev": [JOY_BUTTON_LEFT_SHOULDER],
	"weapon_next": [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_PADDLE4],
	"ability": [JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_DPAD_RIGHT],
	"inspect": [JOY_BUTTON_DPAD_UP],
	"emote": [JOY_BUTTON_DPAD_DOWN],
	"weapon_last": [JOY_BUTTON_DPAD_LEFT],
	"toggle_camera": [JOY_BUTTON_BACK],
}
## acción -> [eje, dirección]
const AXES := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_forward": [JOY_AXIS_LEFT_Y, -1.0],
	"move_back": [JOY_AXIS_LEFT_Y, 1.0],
	"shoot": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	"aim": [JOY_AXIS_TRIGGER_LEFT, 1.0],
}
## Nombres de los botones en pantalla: [Xbox, PlayStation]
const GLYPHS := {
	"interact": ["Y", "TRIÁNGULO"], "reload": ["X", "CUADRADO"], "jump": ["A", "CRUZ"],
	"dash": ["B", "CÍRCULO"], "aim": ["LT", "L2"], "shoot": ["RT", "R2"], "weapons": ["LB · RB", "L1 · R1"],
	"inspect": ["CRUCETA ↑", "CRUCETA ↑"], "camera": ["VIEW", "CREATE"], "pause": ["MENÚ", "OPTIONS"],
	"ability": ["R3", "R3"], "sprint": ["L3", "L3"], "back": ["B", "CÍRCULO"],
}

var using_pad := false
var device := -1                 ## control activo (-1 = ninguno)
var playstation := false         ## el control activo es de PlayStation
var shoot_just_pressed := false
var sprint_latched := false
var _rt_prev := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100   # antes que el jugador: los valores del cuadro ya están listos
	_add_bindings()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		_set_device(pads[0])


## Agrega los botones del control a las acciones que ya existen (teclado y mouse se quedan igual).
func _add_bindings() -> void:
	for action in BUTTONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for b in BUTTONS[action]:
			var ev := InputEventJoypadButton.new()
			ev.button_index = b
			ev.device = -1   # cualquier control
			if not InputMap.action_has_event(action, ev):
				InputMap.action_add_event(action, ev)
	for action in AXES:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var ev := InputEventJoypadMotion.new()
		ev.axis = AXES[action][0]
		ev.axis_value = AXES[action][1]
		ev.device = -1
		if not InputMap.action_has_event(action, ev):
			InputMap.action_add_event(action, ev)
		InputMap.action_set_deadzone(action, TRIGGER_ON if action in ["shoot", "aim"] else DEADZONE)
	# Menús: A/Cruz acepta, B/Círculo regresa y Menú/Options pausa (el proyecto quitó los botones
	# de control que Godot trae por defecto en ui_accept/ui_cancel; sin esto no se podía usar ningún menú).
	for pair in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B], ["ui_cancel", JOY_BUTTON_START]]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = pair[1]
		ev.device = -1
		if not InputMap.action_has_event(pair[0], ev):
			InputMap.action_add_event(pair[0], ev)


signal pad_connected(name: String)    ## para avisar en pantalla


func _on_joy_connection_changed(id: int, connected: bool) -> void:
	if connected:
		_set_device(id)
		using_pad = true
		pad_connected.emit(pad_name())
	elif id == device:
		var pads := Input.get_connected_joypads()
		if pads.is_empty():
			device = -1
			using_pad = false
		else:
			_set_device(pads[0])


func _set_device(id: int) -> void:
	device = id
	var n := Input.get_joy_name(id).to_lower()
	playstation = n.contains("ps") or n.contains("dualsense") or n.contains("dualshock") \
			or n.contains("sony") or n.contains("wireless controller")


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion \
			and absf((event as InputEventJoypadMotion).axis_value) > 0.35):
		if event.device != device:
			_set_device(event.device)
		using_pad = true
		if event is InputEventJoypadButton and event.pressed:
			if event.button_index == JOY_BUTTON_LEFT_STICK:
				sprint_latched = not sprint_latched
			_capture_if_playing()
	elif event is InputEventKey or event is InputEventMouseButton:
		using_pad = false
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 4.0:
		using_pad = false


func _process(_delta: float) -> void:
	if device < 0:
		shoot_just_pressed = false
		return
	var rt := Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT)
	shoot_just_pressed = rt > TRIGGER_ON and _rt_prev <= TRIGGER_ON
	_rt_prev = rt
	# Correr con L3: se suelta cuando dejas de empujar el stick
	if sprint_latched:
		var mv := Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
		if mv.length() < 0.3:
			sprint_latched = false
	if using_pad:
		_keep_ui_focus()


## Stick derecho con zona muerta radial y curva (fino al centro, rápido al fondo). Radianes/s normalizados.
func look_vector() -> Vector2:
	if device < 0:
		return Vector2.ZERO
	var v := Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
	var m := v.length()
	if m < LOOK_DEADZONE:
		return Vector2.ZERO
	var k := clampf((m - LOOK_DEADZONE) / (1.0 - LOOK_DEADZONE), 0.0, 1.0)
	k = k * k * (0.6 + 0.4 * k)   # curva: precisión cerca del centro
	return v / m * k * LOOK_SPEED


## Vibración. weak = motor chico (agudo), strong = motor grande (grave). En un DualSense / Edge se
## siente como la vibración clásica (Godot no tiene acceso a los gatillos adaptativos).
func rumble(weak: float, strong: float, duration: float) -> void:
	if device < 0 or not Game.vibration:
		return
	Input.start_joy_vibration(device, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), duration)


func stop_rumble() -> void:
	if device >= 0:
		Input.stop_joy_vibration(device)


## "PlayStation" o "Xbox" según el control activo.
func pad_name() -> String:
	return "PlayStation" if playstation else "Xbox"


## Lista de controles para el menú de pausa, con los botones del control activo.
func controls_text() -> String:
	var ps := playstation
	var lines := [
		["Sticks", "Izquierdo moverse (" + glyph("sprint") + " correr)  ·  derecho mirar"],
		[glyph("shoot") + " / " + glyph("aim"), "Disparar  ·  apuntar o bloquear con espada"],
		[glyph("jump"), "Saltar (en el aire: jetpack)   ·   " + glyph("dash") + "  Dash"],
		[glyph("weapons"), "Cambiar de arma   ·   " + glyph("reload") + "  Recargar"],
		[glyph("interact"), "Interactuar  ·  " + glyph("ability") + " / Cruceta →  Habilidad"],
		["Cruceta ↑ ↓ ←", "Inspeccionar  ·  saludar  ·  arma anterior"],
		[glyph("camera"), "Cámara 1ª / 3ª persona"],
		[glyph("pause"), "Pausa  ·  menús: " + glyph("jump") + " aceptar, " + glyph("back") + " regresar"],
	]
	var out := PackedStringArray()
	out.append("CONTROL DE %s" % ("PLAYSTATION" if ps else "XBOX"))
	for l in lines:
		out.append("%s      %s" % [l[0], l[1]])
	return "\n".join(out)


func glyph(key: String) -> String:
	var g: Array = GLYPHS.get(key, ["?", "?"])
	return g[1] if playstation else g[0]


## Cambia las teclas de un texto de ayuda por los botones del control (solo si se está usando).
func fix_text(text: String) -> String:
	if not using_pad or text == "":
		return text
	var t := text
	t = t.replace("[E]", "[%s]" % glyph("interact"))
	t = t.replace("CLIC DER", glyph("aim"))
	t = t.replace("R PARA RECARGAR", "%s PARA RECARGAR" % glyph("reload"))
	t = t.replace("R  RECARGAR", "%s  RECARGAR" % glyph("reload"))
	t = t.replace("F INSPECCIONAR", "%s INSPECCIONAR" % glyph("inspect"))
	t = t.replace("ESC para salir", "%s para salir" % glyph("back"))
	t = t.replace("Clic en un botón para comprar o equipar", "Cruceta para elegir y %s para comprar o equipar" % glyph("jump"))
	return t


## Texto de ayuda de abajo a la izquierda con los botones del control.
func controls_hint() -> String:
	return "%s  pausa   ·   %s  inspeccionar   ·   %s  cámara   ·   %s  interactuar   ·   %s  correr" % [
		glyph("pause"), glyph("inspect"), glyph("camera"), glyph("interact"), glyph("sprint")]


## Con el control, al tocar un botón en pleno juego se vuelve a capturar el mouse (si se soltó por
## un alt+tab), así no hace falta hacer clic para seguir jugando.
func _capture_if_playing() -> void:
	if get_tree().paused or Game.ui_open:
		return
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path == Game.MENU_SCENE:
		return
	if get_tree().get_first_node_in_group("player") != null \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## En menús (pausa, armería, cartas, laboratorio) siempre hay un botón con foco para moverse con la
## cruceta; si el que tenía foco desapareció (p. ej. la armería se redibujó), se elige otro.
func _keep_ui_focus() -> void:
	var vp := get_viewport()
	var owner := vp.gui_get_focus_owner()
	if owner != null and owner.is_visible_in_tree():
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return   # jugando: no hay menú abierto
	var best: Control = null
	var best_layer := -1000
	for node in get_tree().root.find_children("*", "BaseButton", true, false):
		var b := node as BaseButton
		if b.disabled or b.focus_mode == Control.FOCUS_NONE or not b.is_visible_in_tree():
			continue
		var layer := 0
		var cl := b.get_canvas_layer_node()
		if cl != null:
			layer = cl.layer
		if best == null or layer > best_layer or (layer == best_layer and _before(b, best)):
			best = b
			best_layer = layer
	if best != null:
		for sc in get_tree().root.find_children("*", "ScrollContainer", true, false):
			(sc as ScrollContainer).follow_focus = true
		best.grab_focus()


func _before(a: Control, b: Control) -> bool:
	var pa := a.get_global_rect().position
	var pb := b.get_global_rect().position
	return pa.y < pb.y - 4.0 or (absf(pa.y - pb.y) <= 4.0 and pa.x < pb.x)
