extends RefCounted
## Enemigos élite de la Simulación Omega (idea de Risk of Rain 2): un prefijo al azar sobre los
## enemigos normales, desde el sector 2. Llevan un letrero con el prefijo y dan el doble de puntos.
## Se aplica DESPUÉS de agregar el enemigo al árbol (cada tipo pone su velocidad en _ready).

const PREFIXES := {
	"blindado": {"name": "BLINDADO", "color": Color(0.6, 0.65, 0.75)},
	"veloz": {"name": "VELOZ", "color": Color(0.2, 0.9, 1.0)},
	"explosivo": {"name": "EXPLOSIVO", "color": Color(1.0, 0.5, 0.1)},
}
const PREFIX_ORDER := ["blindado", "veloz", "explosivo"]
const EXPLOSION_RADIUS := 3.0


## Probabilidad de élite: 0 antes de "from_sector" (2, o 1 con Calor 4), 15 % ahí, +5 % por sector extra.
static func chance(sector: int, from_sector := 2) -> float:
	if sector < from_sector:
		return 0.0
	return 0.15 + 0.05 * (sector - from_sector)


## Devuelve "" (normal) o el prefijo del élite.
static func roll(rng: RandomNumberGenerator, sector: int, from_sector := 2) -> String:
	if rng.randf() >= chance(sector, from_sector):
		return ""
	return PREFIX_ORDER[rng.randi() % PREFIX_ORDER.size()]


static func apply(enemy: Node3D, prefix: String) -> void:
	match prefix:
		"blindado":
			enemy.max_hp *= 2.0
			enemy._hp = enemy.max_hp
			enemy.scale *= 1.2
		"veloz":
			enemy.speed *= 1.6
			enemy.fire_min *= 0.7
			enemy.fire_max *= 0.7
	enemy.points *= 2
	enemy.set_meta("elite", prefix)


## Letrero con el prefijo (mira siempre al jugador) y ojo del color del élite.
static func decorate(enemy: Node3D, prefix: String) -> void:
	var info: Dictionary = PREFIXES[prefix]
	var label := Label3D.new()
	label.name = "EliteLabel"
	label.text = info["name"]
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.font_size = 48
	label.pixel_size = 0.01
	label.outline_size = 10
	label.modulate = info["color"]
	label.no_depth_test = true
	label.position = Vector3(0, 1.4, 0)
	enemy.add_child(label)
	var eye_mat: StandardMaterial3D = enemy.get("_eye_mat")
	if eye_mat != null:
		eye_mat.emission = info["color"]
		eye_mat.albedo_color = info["color"]
