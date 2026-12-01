extends Node3D
## Disparo de una torreta o centinela: un rayo de energía que vuela recto hacia donde estabas.
## Si te mueves a tiempo, lo esquivas. La espada lo desvía (tajo o bloqueo con clic derecho):
## el rayo regresa hacia donde miras y daña a las torretas y centinelas.

const IMPACT := preload("res://scenes/fx/impact.tscn")
const GOLD_MAT := preload("res://materials/gold.tres")
const ORANGE_MAT := preload("res://materials/neon_orange.tres")

var velocity := Vector3.ZERO
var power := 1                 ## vidas que quita (99 = eliminación)
var shooter: CollisionObject3D = null
var deflected := false
var _life := 5.0
var _dead := false

@onready var core: MeshInstance3D = $Core
@onready var halo: MeshInstance3D = $Halo
@onready var light: OmniLight3D = $Light


func _ready() -> void:
	add_to_group("projectiles")
	halo.visible = false
	Sfx.attach_loop(self, "bolt_loop", -6.0, 2.5)   # v1.4: zumbido 3D: lo oyes pasar junto a ti


func setup(from: Vector3, target: Vector3, speed: float, shot_power := 1, owner_body: CollisionObject3D = null) -> void:
	global_position = from
	velocity = (target - from).normalized() * speed
	power = shot_power
	shooter = owner_body
	if power >= 99:
		core.material_override = GOLD_MAT
		light.light_color = Color(1.0, 0.75, 0.2)
		scale = Vector3.ONE * 1.3
	elif power >= 2:
		core.material_override = ORANGE_MAT
		light.light_color = Color(1.0, 0.5, 0.15)
		scale = Vector3.ONE * 1.15
	_orient()


## El rayo se alarga en la dirección del vuelo (como un disparo de blaster).
func _orient() -> void:
	if velocity.length() < 0.01:
		return
	var dir := velocity.normalized()
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	look_at(global_position + dir, up)
	core.scale = Vector3(0.42, 0.42, 4.2)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_life -= delta
	var from := global_position
	var to := from + velocity * delta
	var player = get_tree().get_first_node_in_group("player")
	if player != null and not deflected:
		var base: Vector3 = player.global_position
		var pts := Geometry3D.get_closest_points_between_segments(from, to, base + Vector3(0, 0.35, 0),
				base + Vector3(0, 1.6, 0))
		if pts[0].distance_to(pts[1]) < 0.5:
			if not player.take_hit(power, from) and player.blocking:
				deflect(-player.camera.global_transform.basis.z)
				return
			_burst(pts[0])
			return
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var exclude: Array[RID] = []
	if shooter != null and is_instance_valid(shooter):
		exclude.append(shooter.get_rid())
	if player != null:
		exclude.append(player.get_rid())
	query.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var col: Object = hit.collider
		if deflected and col.has_method("hit") and (col as Node).is_in_group("hazards"):
			col.hit(hit.position, 3.0)
			get_tree().call_group("crosshair", "show_hit", 1)
			_burst(hit.position)
			return
		if not (col as Node).is_in_group("hazards"):
			_burst(hit.position)
			return
	global_position = to
	if _life <= 0.0:
		queue_free()


## La espada lo desvía hacia donde mira el jugador.
func deflect(direction := Vector3.ZERO) -> void:
	if _dead or deflected:
		return
	Sfx.play_at("deflect", global_position, 2.0)
	if direction == Vector3.ZERO:
		_burst(global_position)
		return
	deflected = true
	shooter = null
	_life = 3.0
	var speed := maxf(velocity.length() * 1.4, 22.0)
	var spread := Vector3(randf_range(-0.04, 0.04), randf_range(-0.03, 0.05), randf_range(-0.04, 0.04))
	velocity = (direction.normalized() + spread).normalized() * speed
	global_position += direction.normalized() * 0.8
	_orient()


func _burst(at: Vector3) -> void:
	_dead = true
	var fx: Node3D = IMPACT.instantiate()
	fx.set("mark", false)
	get_parent().add_child(fx)
	fx.global_position = at
	queue_free()
