extends Node
## Elementos de la Simulación Omega: el color de energía equipado en la armería le da un elemento
## a tus disparos (25 % por impacto). Escucha player.target_hit, como modules.gd.
## El daño extra (quemadura, rayo) NO vuelve a emitir target_hit: no hay reacciones en cadena.

const ELEMENTS := {
	"cian": {"id": "hielo", "name": "Hielo", "desc": "Ralentiza al enemigo 2 segundos.",
		"color": Color(0.3, 0.85, 1.0)},
	"rojo": {"id": "fuego", "name": "Fuego", "desc": "Quema: daño durante 3 segundos.",
		"color": Color(1.0, 0.35, 0.1)},
	"magenta": {"id": "rayo", "name": "Rayo", "desc": "Salta al enemigo más cercano con la mitad del daño.",
		"color": Color(1.0, 0.3, 0.9)},
	"verde": {"id": "corrosion", "name": "Corrosión", "desc": "El enemigo recibe +30 % de daño 3 segundos.",
		"color": Color(0.45, 1.0, 0.2)},
	"blanco": {"id": "pulso", "name": "Pulso", "desc": "Empuja al enemigo y cancela su disparo.",
		"color": Color(0.95, 0.97, 1.0)},
	"oro": {"id": "codicia", "name": "Codicia", "desc": "Las bajas dan +50 % de puntos.",
		"color": Color(1.0, 0.75, 0.15)},
}
const CHAIN_RANGE := 6.0

var proc_chance := 0.25
var _player: Node = null


static func element_for(color_id: String) -> Dictionary:
	return ELEMENTS.get(color_id, ELEMENTS["cian"])


func setup(player: Node) -> void:
	_player = player
	if not player.target_hit.is_connected(_on_target_hit):
		player.target_hit.connect(_on_target_hit)


func _on_target_hit(collider: Object, _point: Vector3, killed: bool) -> void:
	if not Run.active or killed or not is_instance_valid(collider) or not (collider is Node3D):
		return
	var el := element_for(Game.gun_color)
	if el["id"] == "codicia" or randf() >= proc_chance:
		return
	var enemy := collider as Node3D
	var damage := Game.weapon_damage(_player.weapon) if _player != null else 1.0
	match el["id"]:
		"hielo":
			if enemy.has_method("slow"):
				enemy.slow(0.5, 2.0)
		"fuego":
			if enemy.has_method("burn"):
				enemy.burn(0.3 * damage, 3.0)
		"rayo":
			var next := _nearest_other(enemy)
			if next != null:
				next.hit(next.global_position, 0.5 * damage)
				if next.has_method("flash"):
					next.flash(el["color"])
		"corrosion":
			if enemy.has_method("expose"):
				enemy.expose(1.3, 3.0)
		"pulso":
			var origin: Vector3 = (_player as Node3D).global_position if _player != null else Vector3.ZERO
			if enemy.has_method("knockback"):
				enemy.knockback(enemy.global_position - origin, 3.0)
			if enemy.has_method("interrupt"):
				enemy.interrupt()
	if enemy.has_method("flash"):
		enemy.flash(el["color"])


func _nearest_other(from: Node3D) -> Node3D:
	var best: Node3D = null
	var best_d := CHAIN_RANGE
	for n in get_tree().get_nodes_in_group("hazards"):
		if n == from or not (n is Node3D) or not n.has_method("hit"):
			continue
		if n.has_method("is_alive") and not n.is_alive():
			continue
		var d := (n as Node3D).global_position.distance_to(from.global_position)
		if d <= best_d:
			best_d = d
			best = n
	return best
