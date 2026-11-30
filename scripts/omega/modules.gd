extends Node
## Módulos de disparo de la Simulación Omega que actúan al dañar o matar (los de perforación y
## rebote los aplica Game.shot_mods en el raycast). Escucha la señal target_hit del jugador.
##  - congelar: probabilidad de ralentizar al enemigo.
##  - explosion: el enemigo explota al morir y daña a los cercanos.
##  - robo_vida: cada 15 bajas avisa con life_stolen (la escena suma la vida).

signal life_stolen

const EXPLOSION := preload("res://scenes/fx/explosion.tscn")
const EXPLOSION_RADIUS := 2.5
const FREEZE_CHANCE := 0.25
const LIFESTEAL_EVERY := 15

var _player: Node = null
var _kills := 0


func setup(player: Node) -> void:
	_player = player
	if not player.target_hit.is_connected(_on_target_hit):
		player.target_hit.connect(_on_target_hit)


func reset() -> void:
	_kills = 0


static func lifesteal_due(kills: int, every := LIFESTEAL_EVERY) -> bool:
	return kills > 0 and kills % every == 0


func _on_target_hit(collider: Object, point: Vector3, killed: bool) -> void:
	if not Run.active or not is_instance_valid(collider):
		return
	var freeze := Run.module_stacks("congelar")
	if freeze > 0 and not killed and collider.has_method("slow") and randf() < FREEZE_CHANCE * freeze:
		collider.slow(0.5, 2.0)
	if not killed:
		return
	if Run.module_stacks("explosion") > 0:
		_explode(collider, point)
	if Run.module_stacks("robo_vida") > 0:
		_kills += 1
		if lifesteal_due(_kills, 8 if Run.has_synergy("cosecha") else LIFESTEAL_EVERY):
			life_stolen.emit()


func _explode(dead: Object, point: Vector3) -> void:
	var center: Vector3 = (dead as Node3D).global_position if dead is Node3D else point
	var fx: Node3D = EXPLOSION.instantiate()
	fx.set("size", 0.8)
	add_child(fx)
	fx.global_position = center
	Sfx.play("explosion_small", -3.0)
	var damage := Game.weapon_damage(_player.weapon) if _player != null else 1.0
	for n in get_tree().get_nodes_in_group("hazards"):
		if n == dead or not (n is Node3D) or not n.has_method("hit"):
			continue
		if n.has_method("is_alive") and not n.is_alive():
			continue
		if (n as Node3D).global_position.distance_to(center) <= EXPLOSION_RADIUS:
			n.hit(center, damage)
			if Run.has_synergy("tormenta") and n.has_method("slow"):
				n.slow(0.5, 2.0)   # sinergia "Tormenta de hielo"
