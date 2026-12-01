extends StaticBody3D
## Centinela de la Simulación Omega (nivel secreto).
## Vuela en círculos alrededor del jugador, cambia de altura y distancia,
## carga un disparo (su ojo brilla) y dispara. Cubrirse detrás de las columnas lo bloquea.

signal died(sentinel: Node3D)

const SHOT := preload("res://scenes/fx/enemy_shot.tscn")
const EXPLOSION := preload("res://scenes/fx/explosion.tscn")
const GOLD_MAT := preload("res://materials/gold.tres")
const DETAILER := preload("res://scripts/fx/detailer.gd")

@export var max_hp: float = 4.0
@export var speed: float = 5.0
@export var fire_min: float = 2.4
@export var fire_max: float = 3.8
@export var charge_time: float = 0.9
@export var shot_speed: float = 17.0
@export var golden: bool = false     ## más vida; su disparo quita 2 vidas
@export var points: int = 100
@export var boss: bool = false       ## Centinela Prime: enorme, dispara ráfagas de 3
@export var turn_speed: float = 0.0  ## grados por segundo para girar hacia el jugador (0 = al instante)

@onready var visual: Node3D = $Visual
@onready var eye: MeshInstance3D = $Visual/Eye
@onready var muzzle: Node3D = $Visual/MuzzlePoint
@onready var ring: Node3D = $Visual/Ring
@onready var light: OmniLight3D = $Visual/Light

var _hp := 4.0
var _alive := true
var _angle := 0.0
var _orbit := 0.4
var _radius := 10.0
var _height := 4.0
var _retarget := 0.0
var _state := "cool"
var _t := 0.0
var _eye_mat: StandardMaterial3D
var _slow := 1.0           # 1 = normal; menos = congelado o aturdido (módulos de Omega)
var _slow_t := 0.0
var _burn_dps := 0.0        # elementos de Omega: quemadura, corrosión
var _burn_t := 0.0
var _expose_mult := 1.0
var _expose_t := 0.0
var _interrupt_cd := 0.0     # Pulso: no se puede interrumpir otra vez hasta que llegue a 0
const INTERRUPT_COOLDOWN := 3.0


func _ready() -> void:
	add_to_group("enemies")
	_eye_mat = (eye.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	eye.material_override = _eye_mat
	if golden:
		max_hp *= 2.5
		points *= 4
		for part in ["Shell", "FinL", "FinR"]:
			(visual.get_node(part) as MeshInstance3D).material_override = GOLD_MAT
		_eye_mat.emission = Color(1.0, 0.7, 0.15)
		_eye_mat.albedo_color = Color(1.0, 0.75, 0.2)
		scale = Vector3.ONE * 1.3
	if boss:
		add_to_group("boss")
		points = 3000
		scale = Vector3.ONE * 3.2
		charge_time = 1.2
		for part in ["Shell", "FinL", "FinR"]:
			(visual.get_node(part) as MeshInstance3D).material_override = GOLD_MAT
		_eye_mat.emission = Color(1.0, 0.15, 0.6)
		_eye_mat.albedo_color = Color(1.0, 0.2, 0.6)
		light.light_color = Color(1.0, 0.25, 0.6)
	_hp = max_hp
	_orbit = randf_range(0.25, 0.55) * (1.0 if randf() < 0.5 else -1.0)
	_t = randf_range(fire_min, fire_max) * 0.7
	_pick_orbit()
	visual.scale = Vector3.ONE * 0.1
	create_tween().tween_property(visual, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK)
	# v1.4: más detalle visual (placas, ventilas, antena); no cambia la colisión
	# v1.4: motor que zumba en 3D (con audífonos se oye dónde está cada enemigo)
	var hum := Sfx.attach_loop(self, "enemy_hum", -13.0 if not boss else -6.0, 3.0 if not boss else 8.0)
	if hum:
		hum.pitch_scale = (1.6 if scale.x < 0.8 else 1.0) * randf_range(0.9, 1.1) * (0.6 if boss else 1.0)
	DETAILER.detail_sentinel(visual, get_script().resource_path.get_file(), GOLD_MAT if (golden or boss) else null)


func _pick_orbit() -> void:
	_radius = randf_range(7.0, 14.0) if not boss else randf_range(13.0, 18.0)
	_height = randf_range(2.6, 7.0) if not boss else randf_range(6.0, 10.0)
	_retarget = randf_range(3.0, 6.0)
	var player = get_tree().get_first_node_in_group("player")
	if player != null:
		var d: Vector3 = global_position - player.global_position
		_angle = atan2(d.z, d.x)


## delta afectado por la ralentización (y la cuenta hacia atrás del efecto).
func _slow_delta(delta: float) -> float:
	if _slow_t > 0.0:
		_slow_t -= delta
		if _slow_t <= 0.0:
			_slow = 1.0
	return delta * _slow


## Vidas que quita su disparo.
func shot_power() -> int:
	return 2 if golden else 1


## Lo frena "factor" (0.5 = mitad de velocidad) durante "duration" segundos (congelar, EMP).
func slow(factor: float, duration: float) -> void:
	_slow = minf(_slow, factor)
	_slow_t = maxf(_slow_t, duration)


func is_alive() -> bool:
	return _alive


func health_ratio() -> float:
	return clampf(_hp / maxf(max_hp, 0.01), 0.0, 1.0)


func hit(_point: Vector3, damage := 1.0) -> void:
	if not _alive:
		return
	Sfx.play_at("hit", global_position, -4.0)
	visual.scale = Vector3.ONE * (0.8 if not boss else 0.93)
	_take_damage(damage * _expose_mult)


## Resta vida sin sonido ni animación (la usan hit() y la quemadura). Muere una sola vez.
func _take_damage(amount: float) -> void:
	if not _alive:
		return
	_hp -= amount
	if _hp <= 0.0:
		_die()


func _die() -> void:
	_alive = false
	collision_layer = 0
	var fx: Node3D = EXPLOSION.instantiate()
	fx.set("size", 2.4 if boss else (0.6 if not golden else 1.0))
	get_tree().current_scene.add_child(fx)
	fx.global_position = global_position
	Sfx.play_at("explosion" if boss else "explosion_small", global_position, 2.0, 0.08, 18.0 if boss else 10.0)
	died.emit(self)
	queue_free()


func _process(delta: float) -> void:
	if not _alive:
		return
	_tick_status(delta)
	if not _alive:
		return
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var d := _slow_delta(delta)
	ring.rotate_y(d * 3.0)
	visual.scale = visual.scale.lerp(Vector3.ONE, 1.0 - exp(-8.0 * delta))
	_retarget -= delta
	if _retarget <= 0.0:
		_pick_orbit()
	_angle += _orbit * d
	var center: Vector3 = player.global_position
	var desired := center + Vector3(cos(_angle) * _radius, _height, sin(_angle) * _radius)
	desired.y = maxf(desired.y, 1.6)
	global_position += (desired - global_position).limit_length(speed * d)
	var aim: Vector3 = center + Vector3(0, 1.1, 0)
	if global_position.distance_to(aim) > 0.5:
		_face(aim, d)
	match _state:
		"cool":
			_t -= d
			if _t <= 0.0:
				_state = "charge"
				_t = 0.0
		"charge":
			_t += d
			var k := clampf(_t / charge_time, 0.0, 1.0)
			_eye_mat.emission_energy_multiplier = lerpf(1.5, 9.0, k)
			light.light_energy = k * 2.5
			if _t >= charge_time:
				if boss:
					_burst_fire(aim)
				else:
					_fire(aim)
				_state = "cool"
				_t = randf_range(fire_min, fire_max)
				_eye_mat.emission_energy_multiplier = 1.5
				light.light_energy = 0.0


func _fire(aim: Vector3, spread := Vector3.ZERO) -> void:
	var shot: Node3D = SHOT.instantiate()
	get_tree().current_scene.add_child(shot)
	shot.setup(muzzle.global_position, aim + spread, shot_speed, shot_power(), self)
	Sfx.play_at("enemy_shot", muzzle.global_position, 0.0 if not boss else 4.0, 0.06, 9.0)


## El jefe dispara tres rayos seguidos, el 2º y 3º un poco desviados (hay que moverse de lado).
func _burst_fire(aim: Vector3) -> void:
	for i in 3:
		if not _alive or not is_inside_tree():
			return
		var player = get_tree().get_first_node_in_group("player")
		var target: Vector3 = aim if player == null else player.global_position + Vector3(0, 1.1, 0)
		var side := Vector3(randf_range(-1.2, 1.2), randf_range(-0.3, 0.6), randf_range(-1.2, 1.2)) * float(i)
		_fire(target, side)
		await get_tree().create_timer(0.22, false).timeout


## Gira hacia "target". Con turn_speed > 0 gira poco a poco (el Bastión: así se le puede rodear).
func _face(target: Vector3, delta: float) -> void:
	if turn_speed <= 0.0:
		look_at(target, Vector3.UP)
		return
	var dir := target - global_position
	if dir.length() < 0.01:
		return
	var current := global_basis.get_rotation_quaternion()
	var wanted := Basis.looking_at(dir, Vector3.UP).get_rotation_quaternion()
	var angle := current.angle_to(wanted)
	if angle < 0.001:
		return
	var step := minf(1.0, deg_to_rad(turn_speed) * delta / angle)
	global_basis = Basis(current.slerp(wanted, step)).scaled(scale)


# ------------------------------------------------------------------ ELEMENTOS (Omega)
## Quemadura: "dps" de daño por segundo durante "duration" segundos (no se acumula, se renueva).
func burn(dps: float, duration: float) -> void:
	_burn_dps = maxf(_burn_dps, dps)
	_burn_t = maxf(_burn_t, duration)


## Corrosión: recibe "mult" veces el daño durante "duration" segundos.
func expose(mult: float, duration: float) -> void:
	_expose_mult = maxf(_expose_mult, mult)
	_expose_t = maxf(_expose_t, duration)


## Pulso: lo empuja "force" metros en horizontal (los jefes no se mueven).
func knockback(direction: Vector3, force: float) -> void:
	if boss:
		return
	var dir := Vector3(direction.x, 0.0, direction.z)
	if dir.length() < 0.01:
		return
	global_position += dir.normalized() * force


## Cancela el disparo que estaba cargando. Una vez cada 3 s por enemigo; los jefes son inmunes.
func interrupt() -> void:
	if boss or _interrupt_cd > 0.0:
		return
	_interrupt_cd = INTERRUPT_COOLDOWN
	_state = "cool"
	_t = randf_range(fire_min, fire_max)
	_eye_mat.emission_energy_multiplier = 1.5
	light.light_energy = 0.0


## Destello del ojo con el color del elemento.
func flash(color: Color) -> void:
	var base := _eye_mat.emission
	_eye_mat.emission = color
	var tween := create_tween()
	tween.tween_interval(0.3)
	tween.tween_callback(func(): _eye_mat.emission = base)


## Avanza quemadura y corrosión (lo llama _process; el Enjambre también).
func _tick_status(delta: float) -> void:
	_interrupt_cd = maxf(_interrupt_cd - delta, 0.0)
	if _expose_t > 0.0:
		_expose_t -= delta
		if _expose_t <= 0.0:
			_expose_mult = 1.0
	if _burn_t > 0.0:
		_burn_t -= delta
		_take_damage(_burn_dps * delta)
		if _burn_t <= 0.0:
			_burn_dps = 0.0
