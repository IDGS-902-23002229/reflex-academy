extends CharacterBody3D
## Agente jugable de Reflex Academy.
##
## - Movimiento relativo a la cámara (WASD / flechas) con aceleración y frenado.
## - Sprint, saltos con jetpack (más impulsos con mejoras), coyote time y buffer de salto.
## - Cámara en 1ª persona (por defecto) y 3ª persona (tecla V).
## - Animación procedural de piernas y brazos + AnimationPlayer (recargar, disparar, mirar, saludar).
## - Siete armas (blaster, rifle, francotirador, escopeta, bazuca, minigun, espada) que se cambian
##   con 1-7, la rueda del mouse o Q. Sus estadísticas dependen de las mejoras compradas (Game).
## - Puede recibir disparos de torretas y centinelas (señal hurt): la sala decide cuántas vidas pierde.

signal landed(impact_speed: float)
signal shot_fired(result: int)            ## SHOT_MISS, SHOT_TARGET o SHOT_HAZARD
signal ammo_changed(ammo: int, max_ammo: int)
signal camera_toggled(first_person: bool)
signal reload_started
signal reload_finished
signal weapon_changed(weapon_id: String)
signal hurt(power: int)              ## vidas que quita el golpe (99 = eliminación)
signal damaged_from(from_position: Vector3, power: int)   ## v1.4: para el indicador de daño del HUD
signal hit_blocked                                        ## v1.4: bloqueaste un disparo con la espada
# v1.3 (Omega roguelite): ganchos para módulos, dash y habilidades (la lógica vive en scripts/omega/)
signal target_hit(collider: Object, point: Vector3, killed: bool)   ## tras dañar algo con un disparo o tajo
signal dash_requested(direction: Vector3)                           ## tecla Ctrl
signal ability_requested                                            ## tecla C

const SHOT_MISS := 0
const SHOT_TARGET := 1     ## le diste a una diana (cuenta para precisión y combo)
const SHOT_HAZARD := 2     ## le diste a una torreta o enemigo (no cuenta para precisión)

## v1.5: vibración del control al disparar cada arma: [motor chico, motor grande, segundos]
const RUMBLE := {
	"blaster": [0.25, 0.0, 0.06], "rifle": [0.3, 0.08, 0.05], "sniper": [0.55, 0.85, 0.2],
	"shotgun": [0.7, 0.9, 0.16], "bazooka": [0.6, 1.0, 0.32], "minigun": [0.32, 0.18, 0.06],
}
const TRACER_MAT := preload("res://materials/tracer.tres")
const CELL_MAT := preload("res://materials/neon_cyan.tres")
const IMPACT_SCENE := preload("res://scenes/fx/impact.tscn")
const ROCKET_SCENE := preload("res://scenes/fx/rocket.tscn")
const ACCENT_MAT := preload("res://materials/paint_orange.tres")
const SHOT_SOUNDS := {"blaster": "shoot", "rifle": "shoot_rifle", "sniper": "sniper", "shotgun": "shotgun",
		"bazooka": "rocket", "minigun": "minigun"}
const VM_RIG := preload("res://scripts/vm_rig.gd")
const DETAILER := preload("res://scripts/fx/detailer.gd")
const SHOT_TRACER := preload("res://scripts/shot_tracer.gd")
## Rayos de energía visibles (estilo blaster): [largo, grosor, velocidad m/s]
const BOLT_STYLE := {"blaster": [1.5, 1.0, 150.0], "rifle": [1.1, 0.8, 170.0], "sniper": [3.2, 1.7, 280.0],
		"shotgun": [0.7, 0.75, 130.0], "minigun": [0.9, 0.7, 180.0]}

@export_group("Movimiento")
@export var walk_speed: float = 5.5
@export var sprint_speed: float = 9.0
@export var aim_speed_factor: float = 0.6
@export var ground_accel: float = 45.0       ## m/s² al acelerar en el piso
@export var ground_friction: float = 55.0    ## m/s² al frenar en el piso
@export var air_accel: float = 16.0          ## control en el aire
@export var turn_speed: float = 12.0         ## qué tan rápido gira el modelo
@export var kill_height: float = -25.0       ## si cae debajo de esto, reaparece

@export_group("Salto")
@export var jump_velocity: float = 7.5
@export var air_jump_velocity: float = 6.8
@export var max_air_jumps: int = 1           ## 1 = doble salto (sube con la mejora de jetpack)
@export var gravity_scale: float = 2.0
@export var fall_multiplier: float = 1.35    ## cae más rápido de lo que sube
@export var jump_cut: float = 0.5            ## soltar ESPACIO antes acorta el salto
@export var coyote_time: float = 0.12        ## margen para saltar tras salir de una orilla
@export var jump_buffer_time: float = 0.12   ## margen para saltar justo antes de caer

@export_group("Cámara")
@export var mouse_sensitivity: float = 0.0025
@export var third_person_distance: float = 3.5
@export var aim_distance: float = 2.4
@export var shoulder_offset: float = 1.1      ## en 3ª persona el personaje queda a la izquierda de la mira
@export var aim_shoulder_offset: float = 1.15
@export var third_person_height: float = 0.5  ## la cámara mira por encima del hombro
@export var base_fov: float = 75.0
@export var sprint_fov: float = 84.0
@export var aim_fov: float = 55.0
@export var scope_fov: float = 22.0           ## mira telescópica del francotirador
@export var start_in_first_person: bool = true
@export var first_person_forward: float = -0.04  ## posición de la cámara dentro del casco (1ª persona)

@export_group("Armas")
@export var shot_range: float = 150.0
@export var idle_time_for_look: float = 6.0  ## segundos quieto para "mirar alrededor"

@onready var visual: Node3D = $Visual
@onready var body: Node3D = $Visual/Body
@onready var torso: Node3D = $Visual/Body/Torso
@onready var head: Node3D = $Visual/Body/Torso/TorsoAct/Head
@onready var arm_l: Node3D = $Visual/Body/Torso/TorsoAct/ArmL
@onready var arm_r: Node3D = $Visual/Body/Torso/TorsoAct/ArmR
@onready var elbow_l: Node3D = $Visual/Body/Torso/TorsoAct/ArmL/ShoulderLAct/ElbowL
@onready var elbow_r: Node3D = $Visual/Body/Torso/TorsoAct/ArmR/ShoulderRAct/ElbowR
@onready var leg_l: Node3D = $Visual/Body/LegL
@onready var leg_r: Node3D = $Visual/Body/LegR
@onready var knee_l: Node3D = $Visual/Body/LegL/KneeL
@onready var knee_r: Node3D = $Visual/Body/LegR/KneeR
@onready var hand_r: Node3D = $Visual/Body/Torso/TorsoAct/ArmR/ShoulderRAct/ElbowR/ElbowRAct
@onready var blaster: Node3D = hand_r.get_node("Blaster")
@onready var tp_weapons: Node3D = hand_r.get_node("WeaponsTP")
@onready var energy_cell: Node3D = blaster.get_node("EnergyCell")
@onready var jet_flame: CPUParticles3D = $Visual/Body/Torso/TorsoAct/Backpack/JetFlame
@onready var land_dust: CPUParticles3D = $LandDust
@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var cam_yaw: Node3D = $CameraRig
@onready var cam_pitch: Node3D = $CameraRig/Pitch
@onready var spring_arm: SpringArm3D = $CameraRig/Pitch/SpringArm3D
@onready var camera: Camera3D = $CameraRig/Pitch/SpringArm3D/Camera3D
@onready var view_model: Node3D = $CameraRig/Pitch/SpringArm3D/Camera3D/ViewModel
@onready var vm_gun: Node3D = $CameraRig/Pitch/SpringArm3D/Camera3D/ViewModel/Gun


var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

# Estado público (lo lee el HUD)
var first_person := false
var aiming := false
var scoped := false            # mira telescópica activa (francotirador en 1ª persona)
var blocking := false          # espada + clic derecho
var sprinting := false
var reloading := false
var air_jumps_left := 0
var weapon := "blaster"
var ammo := 12
var magazine_size := 12
var spin := 0.0                # giro del cañón de la minigun (0 a 1)

# Estado interno
var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _was_on_floor := true
var _launched := false
var _spawn_transform: Transform3D
var _stride := 0.0
var _time := 0.0
var _turn_rate := 0.0
var _hidden_mode := 0          # 0 = todo visible, 1 = 1ª persona (cuerpo invisible), 2 = oculto (cámara pegada)
var _yaw_spawn := 0.0
var _fire_timer := 0.0
var _combat_timer := 0.0      # tras disparar, el agente se queda en guardia un momento
var _idle_timer := 0.0
var _flash_timer := 0.0
var _recoil := 0.0
var _shake := 0.0
var _hurt_cooldown := 0.0
var _action := ""             # animación de acción que se está reproduciendo
var _mask_l := 0.0            # 0 = el código mueve el brazo, 1 = lo mueve el AnimationPlayer
var _mask_r := 0.0
var _mask_l_target := 0.0
var _mask_r_target := 0.0
var _accent_meshes: Array[GeometryInstance3D] = []
var _suit_mat: StandardMaterial3D
var _gun_glow: StandardMaterial3D
var _vm_glow: StandardMaterial3D
var _blade_mat: StandardMaterial3D
var _last_step_sign := 1.0
var _base_walk := 0.0
var _base_sprint := 0.0
var _base_jump := 0.0
var _base_air_jump := 0.0
var _ammo_store := {}
var _last_weapon := "blaster"
var _shot_light: OmniLight3D
# Modelos de cada arma (1ª y 3ª persona)
var _vm_models := {}
var _tp_models := {}
var vm_muzzle: Node3D = null
var vm_flash: Node3D = null
var _tp_muzzle: Node3D = null
var _tp_flash: Node3D = null
# Arma de 1ª persona: brazos, manos y animaciones (scripts/vm_rig.gd)
var _rig
var _look_delta := Vector2.ZERO
var _vm_land := 0.0
var _bolt_core: StandardMaterial3D
var _bolt_glow: StandardMaterial3D


func _ready() -> void:
	_spawn_transform = global_transform
	first_person = Game.prefer_first_person if start_in_first_person else false
	spring_arm.add_excluded_object(get_rid())
	base_fov = Game.fov
	camera.fov = base_fov
	camera.doppler_tracking = Camera3D.DOPPLER_TRACKING_IDLE_STEP   # v1.4: Doppler en los sonidos 3D
	_base_walk = walk_speed
	_base_sprint = sprint_speed
	_base_jump = jump_velocity
	_base_air_jump = air_jump_velocity
	anim.animation_finished.connect(_on_animation_finished)
	_add_detail()
	_rig = VM_RIG.new()
	_rig.setup(self)
	Game.settings_changed.connect(_on_settings_changed)
	Game.inventory_changed.connect(refresh_loadout)
	Game.leveled_up.connect(_on_leveled_up)
	for node in visual.find_children("*", "GeometryInstance3D", true, false) \
			+ view_model.find_children("*", "GeometryInstance3D", true, false):
		if (node as GeometryInstance3D).material_override == ACCENT_MAT:
			_accent_meshes.append(node)
	for id in Game.WEAPON_ORDER:
		_vm_models[id] = vm_gun.get_node("W_" + id)
		_tp_models[id] = blaster if id == "blaster" else tp_weapons.get_node("W_" + id)
	blaster.get_node("Muzzle/MuzzleFlash/FlashLight").visible = false  # la luz del disparo es _shot_light
	_shot_light = OmniLight3D.new()
	_shot_light.omni_range = 4.0
	_shot_light.light_color = Color(0.3, 0.9, 1.0)
	_shot_light.visible = false
	add_child(_shot_light)
	_setup_glow_materials()
	_setup_bolt_materials()
	ammo_changed.connect(_on_ammo_changed)
	refresh_loadout()
	equip(Game.equipped_weapon if Game.owns_weapon(Game.equipped_weapon) else "blaster", true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## v1.4: más detalle en el agente y en las armas (antes de que el rig y los materiales las recorran).
func _add_detail() -> void:
	DETAILER.detail_agent(visual)
	for id in Game.WEAPON_ORDER:
		var vm_w := vm_gun.get_node_or_null("W_" + id) as Node3D
		if vm_w:
			DETAILER.detail_weapon(vm_w, id)
		var tp_w := tp_weapons.get_node_or_null("W_" + id) as Node3D
		if tp_w:
			DETAILER.detail_weapon(tp_w, id)
	DETAILER.bevel_tree(blaster, 0.22, 0.02)
	# Las luces de detalle de las armas toman el color de energía (las nombra "Glow…")
	for root_node in [vm_gun, tp_weapons]:
		for m in (root_node as Node).find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.has_meta("detail") and (mi.material_override == DETAILER.GLOW \
					or mi.material_override == DETAILER.GLOW_DIM):
				mi.name = "GlowDetail"
	for m in view_model.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Las franjas de energía de cada arma brillan según la carga y con el color elegido en la armería.
func _setup_glow_materials() -> void:
	var base := (CELL_MAT as StandardMaterial3D).duplicate() as StandardMaterial3D
	_gun_glow = base
	_vm_glow = base.duplicate()
	_blade_mat = base.duplicate()
	_blade_mat.emission_energy_multiplier = 3.2
	for node in visual.find_children("*", "MeshInstance3D", true, false):
		_assign_glow(node, _gun_glow)
	for node in view_model.find_children("*", "MeshInstance3D", true, false):
		_assign_glow(node, _vm_glow)
	energy_cell.material_override = _gun_glow


func _setup_bolt_materials() -> void:
	_bolt_core = StandardMaterial3D.new()
	_bolt_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bolt_core.albedo_color = Color(1, 1, 1)
	_bolt_glow = StandardMaterial3D.new()
	_bolt_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bolt_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bolt_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD


func _assign_glow(node: MeshInstance3D, mat: StandardMaterial3D) -> void:
	var n := String(node.name)
	if n == "Blade":
		node.material_override = _blade_mat
	elif n.begins_with("Glow") or n == "GunStripe" or (n == "Cell" and _is_weapon_part(node)):
		node.material_override = mat


func _is_weapon_part(node: Node) -> bool:
	return vm_gun.is_ancestor_of(node) or tp_weapons.is_ancestor_of(node) or blaster.is_ancestor_of(node)


func _on_ammo_changed(value: int, max_value: int) -> void:
	var ratio := 1.0 if max_value <= 0 else float(value) / float(max_value)
	var col := Game.energy_color()
	var low := col.lerp(Color(1.0, 0.25, 0.2), clampf(1.0 - ratio * 3.0, 0.0, 1.0))
	_gun_glow.emission = low
	_gun_glow.albedo_color = low
	_gun_glow.emission_energy_multiplier = lerpf(0.4, 4.5, ratio)
	_vm_glow.emission = low
	_vm_glow.albedo_color = low
	_vm_glow.emission_energy_multiplier = lerpf(0.2, 1.3, ratio)
	_blade_mat.emission = col
	_blade_mat.albedo_color = col
	_shot_light.light_color = col
	if _bolt_glow:
		_bolt_glow.albedo_color = Color(col.r, col.g, col.b, 0.75)
		_bolt_core.albedo_color = col.lerp(Color.WHITE, 0.75)


func _on_settings_changed() -> void:
	base_fov = Game.fov


## Aplica las mejoras compradas: velocidad, salto, jetpack, cargadores, traje y color.
func refresh_loadout() -> void:
	walk_speed = _base_walk * Game.speed_multiplier()
	sprint_speed = _base_sprint * Game.speed_multiplier()
	jump_velocity = _base_jump * Game.jump_multiplier()
	air_jump_velocity = _base_air_jump * Game.jet_multiplier()
	max_air_jumps = Game.air_jumps()
	if is_on_floor():
		air_jumps_left = max_air_jumps
	var new_mag := Game.magazine(weapon)
	if new_mag != magazine_size:
		magazine_size = new_mag
		ammo = magazine_size  # mejoraste el cargador: se rellena
	for id in _ammo_store.keys():
		_ammo_store[id] = mini(int(_ammo_store[id]), Game.magazine(id))
	_apply_suit(false)
	ammo_changed.emit(ammo, magazine_size)


func _on_leveled_up(_level: int, _rank_name: String, rank_changed: bool) -> void:
	_apply_suit(rank_changed)


## Pinta las piezas de color del traje (color del rango o del traje comprado).
func _apply_suit(celebrate: bool) -> void:
	if _suit_mat == null:
		_suit_mat = (ACCENT_MAT as StandardMaterial3D).duplicate() as StandardMaterial3D
	var col := Game.suit_color()
	_suit_mat.albedo_color = col
	var rank_name := Game.rank()
	var shiny := Game.equipped_skin == "rango" and (rank_name == "ÉLITE" or rank_name == "LEYENDA")
	_suit_mat.metallic = 0.85 if shiny else 0.2
	_suit_mat.roughness = 0.22 if shiny else 0.38
	_suit_mat.emission_enabled = Game.suit_glows() or shiny
	_suit_mat.emission = col
	_suit_mat.emission_energy_multiplier = 0.9 if Game.suit_glows() else 0.3
	for mesh in _accent_meshes:
		mesh.material_override = _suit_mat
	if celebrate:
		body.scale = Vector3(1.25, 0.8, 1.25)
		jet_flame.restart()
		land_dust.restart()


## Compatibilidad: el patio la llama al ascender.
func apply_rank_palette(_rank_name := "", celebrate := false) -> void:
	_apply_suit(celebrate)


## Cambia entre 1ª y 3ª persona (tecla V o menú de pausa).
func set_first_person(value: bool) -> void:
	first_person = value
	Game.prefer_first_person = value
	camera_toggled.emit(value)


# ------------------------------------------------------------------ ARMAS: EQUIPAR
func equip(id: String, instant := false) -> void:
	if not Game.owns_weapon(id) or not _vm_models.has(id):
		return
	Game.equip_weapon(id)
	if id == weapon and not instant:
		return
	if reloading:
		reloading = false
		_cancel_action()
	_ammo_store[weapon] = ammo
	if weapon == "sword" and id != "sword" and not instant:
		Sfx.play("saber_off", -3.0)
	if id != weapon:
		_last_weapon = weapon
	# v1.5: apagar el destello y la luz del arma que se guarda (si no, se quedaban prendidos
	# en el modelo oculto y reaparecían al volver a sacarla)
	_flash_timer = 0.0
	_shot_light.visible = false
	if vm_flash:
		vm_flash.visible = false
	if _tp_flash:
		_tp_flash.visible = false
	weapon = id
	Game.equip_weapon(id)
	magazine_size = Game.magazine(id)
	ammo = mini(int(_ammo_store.get(id, magazine_size)), magazine_size)
	spin = 0.0
	for k in _vm_models:
		_vm_models[k].visible = k == id
		_tp_models[k].visible = k == id
	var vm_model: Node3D = _vm_models[id]
	vm_muzzle = vm_model.get_node_or_null("Muzzle")
	vm_flash = vm_muzzle.get_node_or_null("Flash") if vm_muzzle else null
	var tp_model: Node3D = _tp_models[id]
	_tp_muzzle = tp_model.get_node_or_null("Muzzle")
	_tp_flash = _tp_muzzle.get_node_or_null("MuzzleFlash") if _tp_muzzle else null
	if not instant:
		_fire_timer = maxf(_fire_timer, 0.3)
	_rig.on_equip(id, instant)
	weapon_changed.emit(id)
	ammo_changed.emit(ammo, magazine_size)


func cycle_weapon(step: int) -> void:
	var list := Game.owned_weapon_list()
	if list.size() < 2:
		return
	var i := list.find(weapon)
	equip(list[(i + step + list.size()) % list.size()])


func weapon_info() -> Dictionary:
	return Game.weapon_info(weapon)


## Modelos del arma en 1ª y 3ª persona (para pintarlos, p. ej. las fusiones de Omega).
func weapon_models(id: String) -> Array[Node3D]:
	var list: Array[Node3D] = []
	if _vm_models.has(id):
		list.append(_vm_models[id])
		list.append(_tp_models[id])
	return list


func is_melee() -> bool:
	return weapon_info().get("melee", false)


# ------------------------------------------------------------------ ENTRADA
func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or Game.ui_open:
		return
	if event is InputEventMouseMotion and _mouse_captured():
		var motion := event as InputEventMouseMotion
		var sens := mouse_sensitivity * Game.mouse_sensitivity * (0.55 if aiming else 1.0)
		if scoped:
			sens *= 0.45
		cam_yaw.rotate_y(-motion.relative.x * sens)
		cam_pitch.rotation.x = clampf(cam_pitch.rotation.x - motion.relative.y * sens,
				deg_to_rad(-80.0), deg_to_rad(75.0))
		_look_delta += motion.relative * Game.mouse_sensitivity
	elif event is InputEventMouseButton and event.is_pressed() and not _mouse_captured():
		# Clic para volver a capturar el mouse (no cuenta como disparo).
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_camera"):
		set_first_person(not first_person)
	elif Game.input_locked:
		return
	elif event.is_action_pressed("dash"):
		dash_requested.emit(_dash_direction())
	elif event.is_action_pressed("ability"):
		ability_requested.emit()
	elif event.is_action_pressed("interact") and not Dialogue.is_blocking():
		Game.interact()
	elif event.is_action_pressed("shoot") and _mouse_captured() and not event is InputEventJoypadMotion:
		if not weapon_info().get("auto", false):
			shoot()
	elif event.is_action_pressed("reload"):
		start_reload()
	elif event.is_action_pressed("emote"):
		wave()
	elif event.is_action_pressed("inspect"):
		inspect()
	elif event.is_action_pressed("respawn"):
		respawn()
	elif event.is_action_pressed("weapon_next"):
		cycle_weapon(1)
	elif event.is_action_pressed("weapon_prev"):
		cycle_weapon(-1)
	elif event.is_action_pressed("weapon_last"):
		equip(_last_weapon)
	else:
		for i in Game.WEAPON_ORDER.size():
			if event.is_action_pressed("weapon_%d" % (i + 1)):
				equip(Game.WEAPON_ORDER[i])
				break


## Dirección del dash: hacia donde te mueves con WASD o, si estás quieto, hacia donde miras.
func _dash_direction() -> Vector3:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := cam_yaw.global_transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
	if input_dir == Vector2.ZERO:
		dir = -cam_yaw.global_transform.basis.z
	dir.y = 0.0
	return dir.normalized()


func _can_fire_input() -> bool:
	return _mouse_captured() and not Game.input_locked and not Game.ui_open and not get_tree().paused


# ------------------------------------------------------------------ FÍSICA
func _physics_process(delta: float) -> void:
	var on_floor := is_on_floor()

	# 1) Temporizadores de salto (coyote time y buffer)
	if on_floor:
		_coyote_timer = coyote_time
		air_jumps_left = max_air_jumps
	else:
		_coyote_timer -= delta
	_jump_buffer_timer -= delta
	if Input.is_action_just_pressed("jump") and not Game.input_locked and not Game.ui_open:
		_jump_buffer_timer = jump_buffer_time

	# 2) Gravedad (más fuerte al caer para que el salto se sienta firme)
	if not on_floor:
		var g := gravity * gravity_scale
		if velocity.y < 0.0:
			g *= fall_multiplier
		velocity.y -= g * delta
	if Input.is_action_just_released("jump") and velocity.y > 0.0 and not _launched:
		velocity.y *= jump_cut

	# 3) Salto normal o doble salto
	if _jump_buffer_timer > 0.0:
		if _coyote_timer > 0.0:
			_jump(jump_velocity, false)
		elif air_jumps_left > 0:
			air_jumps_left -= 1
			_jump(air_jump_velocity, true)

	# 4) Dirección según la cámara (Input Map -> Vector2 -> Vector3)
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if Game.input_locked or Game.ui_open:
		input_dir = Vector2.ZERO
	var direction := cam_yaw.global_transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
	direction.y = 0.0
	if direction.length() > 1.0:
		direction = direction.normalized()  # la diagonal no es más rápida

	# 5) Velocidad objetivo (caminar / correr / apuntar)
	aiming = Input.is_action_pressed("aim") and _mouse_captured() and not reloading and not Game.input_locked \
			and not Game.ui_open
	sprinting = (Input.is_action_pressed("sprint") or Pad.sprint_latched) and input_dir != Vector2.ZERO \
			and not aiming
	var target_speed := sprint_speed if sprinting else walk_speed
	if aiming:
		target_speed *= aim_speed_factor
	if spin > 0.3:
		target_speed *= float(weapon_info().get("move_mult", 1.0))  # la minigun pesa

	# 6) Aceleración / fricción: la velocidad cambia de forma suave, no instantánea
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var rate: float
	if on_floor:
		rate = ground_accel if direction != Vector3.ZERO else ground_friction
	else:
		rate = air_accel if direction != Vector3.ZERO else air_accel * 0.15
	horizontal = horizontal.move_toward(direction * target_speed, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	# 7) Mover con colisiones
	var fall_speed := -velocity.y
	move_and_slide()

	if is_on_floor() and not _was_on_floor:
		_on_landed(fall_speed)
	_was_on_floor = is_on_floor()

	if global_position.y < kill_height:
		respawn()

func _jump(speed: float, is_air_jump: bool) -> void:
	velocity.y = speed
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0
	_launched = false
	body.scale = Vector3(0.82, 1.22, 0.82)  # stretch
	if is_air_jump:
		jet_flame.restart()
		Sfx.play("jet", -2.0)
	else:
		Sfx.play("jump", -6.0)

func launch(speed: float) -> void:
	velocity.y = speed
	air_jumps_left = max_air_jumps
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_launched = true
	body.scale = Vector3(0.75, 1.3, 0.75)
	jet_flame.restart()
	Sfx.play("pad_launch")
	Pad.rumble(0.2, 0.6, 0.2)

func _on_landed(impact: float) -> void:
	_launched = false
	var k := clampf((impact - 2.0) / 14.0, 0.0, 1.0)
	body.scale = Vector3(1.0 + 0.3 * k, 1.0 - 0.35 * k, 1.0 + 0.3 * k)  # squash
	_vm_land = maxf(_vm_land, clampf(impact / 14.0, 0.0, 1.0))
	if impact > 7.0:
		land_dust.restart()
		Sfx.play("land", -4.0)
	landed.emit(impact)

func respawn() -> void:
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	cam_yaw.rotation = Vector3(0.0, _yaw_spawn, 0.0)
	cam_pitch.rotation.x = deg_to_rad(-5.0)
	visual.rotation.y = _yaw_spawn

func set_spawn(spawn_position: Vector3, yaw: float) -> void:
	_spawn_transform = Transform3D(Basis(), spawn_position)
	_yaw_spawn = yaw
	respawn()

## Rellena todas las armas sin animación (al empezar una prueba o ronda).
func refill_ammo() -> void:
	_ammo_store.clear()
	magazine_size = Game.magazine(weapon)
	ammo = magazine_size
	reloading = false
	ammo_changed.emit(ammo, magazine_size)


## Lo llaman las torretas y centinelas. "power" = vidas que quita (99 = te elimina de un golpe).
## Devuelve true si el golpe cuenta (false si lo bloqueaste con la espada o acabas de recibir otro).
func take_hit(power: int, from_position: Vector3) -> bool:
	if _hurt_cooldown > 0.0:
		return false
	if blocking:
		var to_source := (from_position - camera.global_position).normalized()
		if (-camera.global_transform.basis.z).dot(to_source) > 0.3:
			_rig.deflect_kick()   # el disparo se desvía (enemy_shot.gd) y suena ahí
			hit_blocked.emit()
			Pad.rumble(0.45, 0.55, 0.12)
			return false
	_hurt_cooldown = 0.9
	Sfx.notify_action(1.0, 6.0)   # v1.5: recibir daño = acción a tope
	Pad.rumble(0.7, 1.0, 0.4 if power > 1 else 0.22)
	damaged_from.emit(from_position, power)
	_shake = 1.0 if power > 1 else 0.6
	Sfx.play("hurt")
	hurt.emit(power)
	return true


func add_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)
	Pad.rumble(0.3 * amount, amount, 0.25 + 0.2 * amount)   # explosiones cerca


# ------------------------------------------------------------------ ARMAS: DISPARAR
func shoot() -> void:
	if reloading or _fire_timer > 0.0 or Game.input_locked:
		return
	var w := weapon_info()
	if w.get("melee", false):
		_swing()
		return
	if ammo <= 0:
		Sfx.play("empty")
		start_reload()
		return
	if w.has("spinup") and spin < 1.0:
		return
	if not Game.infinite_ammo():
		ammo -= 1
	ammo_changed.emit(ammo, magazine_size)
	_fire_timer = Game.fire_interval(weapon)
	_combat_timer = 0.9
	_idle_timer = 0.0
	Sfx.notify_action(0.55, 4.0)   # v1.5: la música de acción sube al disparar
	var rb: Array = RUMBLE.get(weapon, [0.25, 0.0, 0.06])
	Pad.rumble(rb[0], rb[1], rb[2])
	var kick: float = w.get("kick", 0.018)
	_recoil = minf(_recoil + kick, 0.09)
	_play_shot_anim()
	_rig.on_fire(weapon)
	Sfx.play(SHOT_SOUNDS.get(weapon, "shoot"), -3.0)
	_show_flash()
	if w.get("projectile", false):
		_fire_rocket()
	else:
		_fire_hitscan(w)


func _play_shot_anim() -> void:
	# Animación de retroceso (si ya se estaba reproduciendo, vuelve a empezar)
	_action = ""
	_mask_l_target = 0.0
	_mask_r_target = 0.0
	if anim.current_animation == "disparar":
		anim.seek(0.0, true)
	else:
		anim.play("disparar", 0.05)


func _show_flash() -> void:
	if _tp_flash:
		_tp_flash.visible = true
		_tp_flash.rotation.y = randf() * TAU
	if vm_flash:
		vm_flash.visible = true
		vm_flash.rotation.z = randf() * TAU
	_shot_light.global_position = _muzzle_position()
	_shot_light.light_energy = 1.2 if first_person else 4.0  # en 1ª persona no deslumbra
	_shot_light.visible = true
	_flash_timer = 0.05


func _muzzle_position() -> Vector3:
	if view_model.visible and vm_muzzle:
		return vm_muzzle.global_position
	if _tp_muzzle:
		return _tp_muzzle.global_position
	return camera.global_position


## Disparo instantáneo (raycast) desde el centro de la cámara. La escopeta lanza varios perdigones.
func _fire_hitscan(w: Dictionary) -> void:
	var cam_xf := camera.global_transform
	var from := cam_xf.origin
	var pellets := int(w.get("pellets", 1))
	var spread_deg: float = w.get("spread", 0.0)
	if aiming:
		spread_deg *= 0.45
	var reach: float = w.get("range", shot_range)
	var damage := Game.weapon_damage(weapon)
	var mods := Game.shot_mods(weapon)   # perforación y rebote (módulos de Omega)
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = [get_rid()]
	var hits := {}
	var result := SHOT_MISS
	for i in pellets:
		var dir := -cam_xf.basis.z
		if spread_deg > 0.0:
			var a := randf() * TAU
			var r := deg_to_rad(spread_deg) * sqrt(randf())
			dir = (dir + cam_xf.basis.x * cos(a) * r + cam_xf.basis.y * sin(a) * r).normalized()
		var shot: Dictionary = SHOT_TRACER.trace(space, from, dir, reach, exclude, int(mods["pierce"]),
				int(mods["bounce"]))
		for hit in shot["hits"]:
			var col: Object = hit["collider"]
			var is_target: bool = col.is_in_group("targets") or col.is_in_group("bonus")
			var is_hazard: bool = col.is_in_group("hazards")
			if col.has_method("hit"):
				var entry: Array = hits.get(col, [0.0, hit["position"]])
				entry[0] += damage
				hits[col] = entry
			_spawn_impact(hit["position"], hit["normal"], not (is_target or is_hazard))
			if is_target:
				result = SHOT_TARGET
			elif is_hazard and result == SHOT_MISS:
				result = SHOT_HAZARD
		if i < 4:
			# Un rayo por tramo (si rebota o perfora, el rayo sigue el camino)
			var points: PackedVector3Array = shot["points"]
			for k in range(1, points.size()):
				_spawn_bolt(_muzzle_position() if k == 1 else points[k - 1], points[k])
	_apply_hits(hits)
	shot_fired.emit(result)


## Aplica el daño acumulado por objeto y muestra el hitmarker.
## (0 = impacto, 1 = destruido, 2 = dorado destruido)
func _apply_hits(hits: Dictionary) -> void:
	var marker := -1
	for col in hits:
		if not is_instance_valid(col):
			continue
		var entry: Array = hits[col]
		col.hit(entry[1], entry[0])
		var kind := 0
		var killed: bool = col.has_method("is_alive") and not col.is_alive()
		if killed:
			kind = 2 if col.get("golden") else 1
		marker = maxi(marker, kind)
		target_hit.emit(col, entry[1], killed)
	if marker >= 0:
		get_tree().call_group("crosshair", "show_hit", marker)
		Sfx.play("hitmarker", -6.0, 0.0)


func _fire_rocket() -> void:
	var cam_xf := camera.global_transform
	var query := PhysicsRayQueryParameters3D.create(cam_xf.origin, cam_xf.origin - cam_xf.basis.z * 200.0)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var aim_point: Vector3 = hit.position if not hit.is_empty() else cam_xf.origin - cam_xf.basis.z * 200.0
	var start := _muzzle_position()
	var rocket: Node3D = ROCKET_SCENE.instantiate()
	get_parent().add_child(rocket)
	rocket.launch(start, (aim_point - start).normalized(), self, Game.weapon_damage(weapon),
			float(weapon_info().get("radius", 3.5)))
	rocket.exploded.connect(_on_rocket_exploded)


func _on_rocket_exploded(result: int, marker: int, at: Vector3) -> void:
	if marker >= 0:
		get_tree().call_group("crosshair", "show_hit", marker)
		Sfx.play("hitmarker", -6.0, 0.0)
	add_shake(clampf(1.0 - global_position.distance_to(at) / 14.0, 0.0, 0.8))
	shot_fired.emit(result)


## Espada: golpea todo lo que está enfrente y desvía los disparos enemigos.
func _swing() -> void:
	if _fire_timer > 0.0:
		return
	_fire_timer = Game.fire_interval(weapon)
	_combat_timer = 0.9
	_idle_timer = 0.0
	Sfx.notify_action(0.55, 4.0)
	Pad.rumble(0.18, 0.0, 0.05)
	_rig.swing()
	_play_shot_anim()
	Sfx.play(["sword", "sword2", "sword3"].pick_random(), -2.0)
	var cam_xf := camera.global_transform
	var origin := cam_xf.origin
	var forward := -cam_xf.basis.z
	var reach: float = weapon_info().get("range", 4.0)
	var damage := Game.weapon_damage(weapon)
	var cone := cos(deg_to_rad(55.0))
	var hits := {}
	var result := SHOT_MISS
	for group in ["targets", "bonus", "hazards"]:
		for n in get_tree().get_nodes_in_group(group):
			if not (n is Node3D) or not n.has_method("hit") or hits.has(n):
				continue
			if n.has_method("is_alive") and not n.is_alive():
				continue
			var p: Vector3 = (n as Node3D).global_position
			var to := p - origin
			var dist := to.length()
			if dist > reach + 0.8:
				continue
			if dist > 0.6 and forward.dot(to / dist) < cone:
				continue
			hits[n] = [damage, p]
			if group == "hazards":
				if result == SHOT_MISS:
					result = SHOT_HAZARD
			else:
				result = SHOT_TARGET
	for pr in get_tree().get_nodes_in_group("projectiles"):
		var to: Vector3 = (pr as Node3D).global_position - origin
		if to.length() < reach + 1.0 and forward.dot(to.normalized()) > cone:
			pr.deflect(forward)
	if not hits.is_empty():
		Sfx.play("sword_hit", -2.0)
		Pad.rumble(0.5, 0.35, 0.1)
	_apply_hits(hits)
	shot_fired.emit(result)
	if weapon_info().get("rocket_slash", false):
		_fire_rocket()   # fusión "Espada de cohetes" (Omega)


func start_reload() -> void:
	if reloading or is_melee() or ammo >= magazine_size:
		return
	reloading = true
	spin = 0.0
	_combat_timer = 0.0
	reload_started.emit()
	var t := Game.reload_time(weapon)
	_play_action("recargar", true, true, 1.5 / maxf(t, 0.2))
	_rig.play("reload", t)   # la recarga (sonidos, expulsar, rellenar) la marcan los eventos del clip


func wave() -> void:
	if reloading or _action == "saludar":
		return
	if view_model.visible:
		inspect()   # en 1ª persona no te ves saludar: mejor inspeccionas el arma
		return
	_play_action("saludar", true, false)


## Inspeccionar el arma (tecla F), como en los shooters competitivos.
func inspect() -> void:
	if reloading or _fire_timer > 0.0 or aiming:
		return
	if not view_model.visible:
		_play_action("saludar", true, false)
		return
	if not _rig.is_playing("inspect"):
		_rig.play("inspect")


## Eventos de los clips de 1ª persona (también corren en 3ª persona: sonidos y recarga).
func _vm_event(ev: String) -> void:
	if ev.begins_with("snd:"):
		var bits := ev.split(":")
		Sfx.play(bits[1], float(bits[2]) if bits.size() > 2 else 0.0)
	elif ev == "eject":
		_eject_part()
	elif ev == "refill":
		_reload_refill()


## Compatibilidad con las pistas de métodos de la animación "recargar" (ahora mandan los clips).
func _anim_eject_cell() -> void:
	pass


func _anim_reload_done() -> void:
	pass


## La celda o cargador vacío cae al piso con física.
func _eject_part() -> void:
	var from_cell: Node3D = null
	if view_model.visible:
		from_cell = _vm_models[weapon].get_node_or_null("CellSlot")
	elif weapon == "blaster":
		from_cell = energy_cell
	else:
		from_cell = _tp_models[weapon].get_node_or_null("CellSlot")
	if from_cell == null:
		return
	var rb := RigidBody3D.new()
	rb.collision_layer = 8
	rb.collision_mask = 1
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var k := from_cell.global_basis.get_scale().x
	shape.size = Vector3.ONE * maxf(0.12 * k, 0.03)
	col.shape = shape
	rb.add_child(col)
	var copy := from_cell.duplicate() as Node3D
	copy.transform = Transform3D(Basis().scaled(Vector3.ONE * k), Vector3.ZERO)
	copy.visible = true
	for m in copy.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.material_override == _gun_glow or mi.material_override == _vm_glow:
			var dead := _gun_glow.duplicate() as StandardMaterial3D
			dead.emission_energy_multiplier = 0.15  # celda gastada: casi sin brillo
			mi.material_override = dead
	rb.add_child(copy)
	get_parent().add_child(rb)
	rb.global_transform = Transform3D(from_cell.global_basis.orthonormalized(), from_cell.global_position)
	rb.linear_velocity = velocity * 0.6 + camera.global_basis * Vector3(0.3, -1.2, 0.1)
	rb.angular_velocity = Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-7, 7))
	var tween := rb.create_tween()
	tween.tween_interval(4.0)
	tween.tween_property(copy, "scale", Vector3.ONE * 0.001, 0.4)
	tween.tween_callback(rb.queue_free)


func _reload_refill() -> void:
	if not reloading:
		return
	ammo = magazine_size
	reloading = false
	ammo_changed.emit(ammo, magazine_size)
	reload_finished.emit()


## Rayo de energía que viaja del cañón al punto de impacto (el daño ya se aplicó con el raycast).
func _spawn_bolt(from: Vector3, to: Vector3) -> void:
	var style: Array = BOLT_STYLE.get(weapon, [1.2, 1.0, 150.0])
	var dist := from.distance_to(to)
	if dist < 0.6:
		return
	var length := minf(float(style[0]), dist * 0.6)
	var width := float(style[1])
	var speed := float(style[2])
	var dir := (to - from) / dist
	var bolt := Node3D.new()
	for layer in 2:
		var mi := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = (0.014 if layer == 0 else 0.042) * width
		cm.height = maxf(length * (1.0 if layer == 0 else 1.12), cm.radius * 2.0 + 0.01)
		cm.radial_segments = 8
		cm.rings = 2
		mi.mesh = cm
		mi.material_override = _bolt_core if layer == 0 else _bolt_glow
		mi.rotation_degrees.x = 90.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bolt.add_child(mi)
	get_parent().add_child(bolt)
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	var start := from + dir * length * 0.5
	var end := to - dir * length * 0.5
	if start.distance_to(to) < length:
		end = start
	bolt.look_at_from_position(start, start + dir, up)
	var tween := bolt.create_tween()
	tween.tween_property(bolt, "global_position", end, maxf(start.distance_to(end) / speed, 0.01))
	tween.tween_property(bolt, "scale", Vector3(1, 1, 0.05), 0.04)
	tween.tween_callback(bolt.queue_free)


func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.3:
		return
	var tracer := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.012
	mesh.bottom_radius = 0.004 if view_model.visible else 0.012  # en 1ª persona sale fino del cañón
	mesh.height = length
	mesh.radial_segments = 6
	mesh.rings = 1
	tracer.mesh = mesh
	var mat := TRACER_MAT.duplicate() as StandardMaterial3D
	tracer.material_override = mat
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(tracer)
	var dir := (to - from) / length
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	tracer.look_at_from_position((from + to) * 0.5, to, up)
	tracer.rotate_object_local(Vector3.RIGHT, -PI * 0.5)  # el cilindro va sobre su eje Y
	var tween := tracer.create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.09)
	tween.tween_callback(tracer.queue_free)

func _spawn_impact(point: Vector3, normal: Vector3, leave_mark := true) -> void:
	var fx: Node3D = IMPACT_SCENE.instantiate()
	fx.set("mark", leave_mark)
	get_parent().add_child(fx)
	var up := Vector3.UP if absf(normal.y) < 0.98 else Vector3.RIGHT
	fx.look_at_from_position(point + normal * 0.02, point + normal, up)

func _play_action(anim_name: String, uses_left: bool, uses_right: bool, speed := 1.0) -> void:
	_action = anim_name
	_idle_timer = 0.0
	_mask_l_target = 1.0 if uses_left else 0.0
	_mask_r_target = 1.0 if uses_right else 0.0
	anim.play(anim_name, 0.15, speed)


func _cancel_action() -> void:
	_action = ""
	_mask_l_target = 0.0
	_mask_r_target = 0.0
	anim.play("neutral", 0.2)

func _on_animation_finished(anim_name: StringName) -> void:
	if String(anim_name) == _action:
		_action = ""
		_mask_l_target = 0.0
		_mask_r_target = 0.0

# ------------------------------------------------------------------ VISUAL
func _process(delta: float) -> void:
	_pad_look(delta)
	_time += delta
	_fire_timer = maxf(_fire_timer - delta, 0.0)
	_combat_timer = maxf(_combat_timer - delta, 0.0)
	_hurt_cooldown = maxf(_hurt_cooldown - delta, 0.0)
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			if _tp_flash:
				_tp_flash.visible = false
			if vm_flash:
				vm_flash.visible = false
			_shot_light.visible = false
	_update_weapon(delta)
	_update_idle(delta)
	_update_camera(delta)
	_update_facing(delta)
	_animate(delta)
	_rig.update(delta)


## Armas automáticas (mantener clic), giro de la minigun y bloqueo con la espada.
func _update_weapon(delta: float) -> void:
	var w := weapon_info()
	var holding := _can_fire_input() and Input.is_action_pressed("shoot")
	if w.has("spinup"):
		var target := 1.0 if holding and not reloading else 0.0
		if target > 0.0 and spin < 0.02:
			Sfx.play("spin", -8.0, 0.0)
		spin = move_toward(spin, target, delta / float(w["spinup"]))
		var barrels: Node3D = _vm_models[weapon].get_node_or_null("Barrels")
		if barrels:
			barrels.rotate_z(delta * 32.0 * spin)
		var tp_barrels: Node3D = _tp_models[weapon].get_node_or_null("Barrels")
		if tp_barrels:
			tp_barrels.rotate_z(delta * 32.0 * spin)
	if w.get("auto", false) and holding:
		shoot()
	elif Pad.shoot_just_pressed and _can_fire_input() and not w.get("auto", false):
		shoot()   # v1.5: gatillo del control (armas de un tiro: un disparo por apretón)
	blocking = w.get("melee", false) and aiming


func _update_idle(delta: float) -> void:
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var calm := is_on_floor() and hspeed < 0.1 and not aiming and _combat_timer <= 0.0
	if _action == "mirar_alrededor" and not calm:
		_cancel_action()  # se mueve o dispara: deja de mirar alrededor
	if calm and _action == "" and not anim.is_playing():
		_idle_timer += delta
		if _idle_timer > idle_time_for_look:
			_play_action("mirar_alrededor", false, true)
	elif not calm:
		_idle_timer = 0.0

func _update_camera(delta: float) -> void:
	var w := 1.0 - exp(-10.0 * delta)
	var target_len := 0.0
	if not first_person:
		target_len = aim_distance if aiming else third_person_distance
	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_len, w)
	var target_offset := 0.0
	if not first_person:
		target_offset = aim_shoulder_offset if aiming else shoulder_offset
	spring_arm.position.x = lerpf(spring_arm.position.x, target_offset, w)
	spring_arm.position.z = lerpf(spring_arm.position.z, first_person_forward if first_person else 0.0, w)
	# Balanceo de cabeza al caminar (solo 1ª persona)
	var bob := 0.0
	if first_person and is_on_floor():
		bob = absf(sin(_stride)) * 0.035 * clampf(Vector2(velocity.x, velocity.z).length() / walk_speed, 0.0, 1.3)
	cam_pitch.position.y = lerpf(cam_pitch.position.y, (0.12 + bob) if first_person else third_person_height, w)

	var hspeed := Vector2(velocity.x, velocity.z).length()
	var target_fov := base_fov
	if aiming:
		target_fov = aim_fov
		if weapon_info().get("zoom", false):
			target_fov = scope_fov if first_person else 32.0
	elif sprinting and hspeed > walk_speed + 0.5:
		target_fov = sprint_fov
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp((-14.0 if aiming else -8.0) * delta))
	scoped = aiming and first_person and weapon_info().get("zoom", false) and camera.fov < scope_fov + 12.0

	# Retroceso visual de la cámara (no cambia hacia dónde apuntas)
	_recoil = move_toward(_recoil, 0.0, delta * 0.35)
	camera.rotation.x = _recoil
	# Sacudida al recibir un disparo o por una explosión cercana
	_shake = move_toward(_shake, 0.0, delta * 2.2)
	camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.06
	camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.06

	# 1ª persona: el cuerpo solo proyecta sombra y se ve el blaster de 1ª persona.
	# 3ª persona: si una pared acerca demasiado la cámara, el modelo se oculta para no estorbar.
	var mode := 0
	if first_person and spring_arm.spring_length < 0.8:
		mode = 1
	elif not first_person and spring_arm.get_hit_length() < 1.1:
		mode = 2
	if mode != _hidden_mode:
		_set_hidden_mode(mode)

func _update_facing(delta: float) -> void:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var face_yaw := visual.rotation.y
	if first_person or aiming or _combat_timer > 0.0:
		face_yaw = cam_yaw.rotation.y
	elif horizontal.length() > 0.3:
		face_yaw = atan2(-horizontal.x, -horizontal.z)
	var prev := visual.rotation.y
	visual.rotation.y = lerp_angle(visual.rotation.y, face_yaw, 1.0 - exp(-turn_speed * delta))
	if delta > 0.0:
		_turn_rate = lerpf(_turn_rate, wrapf(visual.rotation.y - prev, -PI, PI) / delta, 0.2)

func _animate(delta: float) -> void:
	var t := 1.0 - exp(-14.0 * delta)
	var on_floor := is_on_floor()
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var move := clampf(hspeed / walk_speed, 0.0, 1.0)
	var run := clampf((hspeed - walk_speed) / (sprint_speed - walk_speed), 0.0, 1.0)
	var pitch := cam_pitch.rotation.x

	_mask_l = move_toward(_mask_l, _mask_l_target, delta * 6.0)
	_mask_r = move_toward(_mask_r, _mask_r_target, delta * 6.0)

	if on_floor:
		_stride += hspeed * delta * 2.3
	var s := sin(_stride)
	var c := cos(_stride)

	# Pasos: un sonido cada vez que un pie toca el piso
	if on_floor and hspeed > 1.2:
		var sgn := signf(s)
		if sgn != _last_step_sign and sgn != 0.0:
			_last_step_sign = sgn
			Sfx.play("step", -12.0 + run * 4.0, 0.15)

	# v1.5: dirección del paso respecto a hacia dónde mira el cuerpo. Apuntando o en guardia el
	# agente mira a la cámara aunque camine de lado o hacia atrás: antes las piernas daban pasos
	# hacia adelante igual ("moonwalk"). Ahora caminan de lado (cadera abre/cierra) o hacia atrás.
	var fwd := 1.0
	var side := 0.0
	if hspeed > 0.3:
		var dir := Vector3(velocity.x, 0.0, velocity.z) / hspeed
		var vb := visual.global_basis
		fwd = (-vb.z).dot(dir)
		side = vb.x.dot(dir)
	var back := -1.0 if fwd < -0.3 else 1.0

	# --- Piernas: la rodilla se dobla cuando la pierna va hacia adelante
	var leg_amp := (0.55 * move + 0.25 * run) * clampf(absf(fwd) + 0.25, 0.25, 1.0)
	var bend := 0.9 * move + 0.5 * run
	var hip_l := s * leg_amp * back
	var hip_r := -s * leg_amp * back
	var side_l := s * 0.32 * side * move    # paso lateral
	var side_r := -s * 0.32 * side * move
	var knee_l_x := -maxf(0.0, c) * bend - 0.05
	var knee_r_x := -maxf(0.0, -c) * bend - 0.05

	# --- Brazos: izquierdo libre, derecho con el blaster en guardia baja
	var arm_amp := 0.45 * move + 0.35 * run
	var arm_l_rot := Vector3(-s * arm_amp, 0.0, -0.08)
	var elbow_l_x := 0.25 + 0.45 * move + 0.4 * run
	var arm_r_rot := Vector3(0.25 + s * 0.12 * move, 0.0, 0.05)
	var elbow_r_x := 1.1 - 0.15 * run

	var body_y := absf(c) * 0.06 * move + sin(_time * 2.2) * 0.012 * (1.0 - move)
	var lean := (-0.08 * move - 0.14 * run) * (1.0 if back > 0.0 else -0.6)   # hacia atrás se inclina atrás

	if not on_floor:
		var rising := velocity.y > 0.0
		hip_l = 0.7 if rising else 0.35
		knee_l_x = -1.1 if rising else -0.45
		hip_r = -0.2 if rising else 0.1
		knee_r_x = -0.5 if rising else -0.2
		arm_l_rot = Vector3(-0.4, 0.0, -0.6)
		elbow_l_x = 0.5
		arm_r_rot = Vector3(0.1, 0.0, 0.3)
		elbow_r_x = 1.3
		body_y = 0.0
		lean = 0.06 if rising else -0.05

	# Apuntar / en guardia tras disparar / 1ª persona: el blaster sigue a la cámara
	if aiming or _combat_timer > 0.0 or first_person:
		var lower := 0.0 if (aiming or _combat_timer > 0.0) else 0.28
		arm_r_rot = Vector3(PI * 0.5 + pitch - lower, 0.12 + lower * 0.3, 0.0)
		elbow_r_x = lower * 1.5
	if aiming and not first_person:
		# La mano izquierda sostiene el blaster (en 1ª persona taparía la vista)
		arm_l_rot = Vector3(PI * 0.5 + pitch - 0.05, -0.5, 0.0)
		elbow_l_x = 0.45

	# El AnimationPlayer toma el control del brazo mientras dura una acción
	arm_l_rot *= 1.0 - _mask_l
	elbow_l_x *= 1.0 - _mask_l
	arm_r_rot *= 1.0 - _mask_r
	elbow_r_x *= 1.0 - _mask_r

	leg_l.rotation.x = lerpf(leg_l.rotation.x, hip_l, t)
	leg_r.rotation.x = lerpf(leg_r.rotation.x, hip_r, t)
	if not on_floor:
		side_l = 0.0
		side_r = 0.0
	leg_l.rotation.z = lerpf(leg_l.rotation.z, side_l, t)
	leg_r.rotation.z = lerpf(leg_r.rotation.z, side_r, t)
	knee_l.rotation.x = lerpf(knee_l.rotation.x, knee_l_x, t)
	knee_r.rotation.x = lerpf(knee_r.rotation.x, knee_r_x, t)
	var arm_t := 1.0 - exp(-20.0 * delta) if aiming else t
	arm_l.rotation = arm_l.rotation.lerp(arm_l_rot, arm_t)
	arm_r.rotation = arm_r.rotation.lerp(arm_r_rot, arm_t)
	elbow_l.rotation.x = lerpf(elbow_l.rotation.x, elbow_l_x, arm_t)
	elbow_r.rotation.x = lerpf(elbow_r.rotation.x, elbow_r_x, arm_t)

	torso.rotation.x = lerpf(torso.rotation.x, lean, t)
	# v1.5: la cabeza sigue un poco a la mirada siempre (antes solo al apuntar)
	head.rotation.x = lerpf(head.rotation.x, pitch * (0.6 if aiming else 0.3), t)
	body.position.y = lerpf(body.position.y, body_y, t)
	body.rotation.z = lerpf(body.rotation.z, clampf(_turn_rate * 0.04 * move, -0.25, 0.25), t)
	body.scale = body.scale.lerp(Vector3.ONE, 1.0 - exp(-9.0 * delta))

func _set_hidden_mode(value: int) -> void:
	_hidden_mode = value
	for node in visual.find_children("*", "GeometryInstance3D", true, false):
		var geo := node as GeometryInstance3D
		var hide_it := value != 0
		geo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if hide_it \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## v1.5: mirar con el stick derecho del control (misma sensibilidad de las opciones).
func _pad_look(delta: float) -> void:
	if get_tree().paused or Game.ui_open or not _mouse_captured():
		return
	var v: Vector2 = Pad.look_vector()
	if v == Vector2.ZERO:
		return
	var sens := Game.pad_sensitivity * (0.5 if aiming else 1.0)
	if scoped:
		sens *= 0.45
	cam_yaw.rotate_y(-v.x * sens * delta)
	cam_pitch.rotation.x = clampf(cam_pitch.rotation.x - v.y * sens * delta,
			deg_to_rad(-80.0), deg_to_rad(75.0))
	_look_delta += v * sens * 6.0   # balanceo del arma, como con el mouse


func _mouse_captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
