extends RefCounted
## Niveles de Calor de la Simulación Omega (idea del Pacto del Castigo de Hades).
## Se desbloquean al ganar; cada nivel suma un castigo y da +25 % de Núcleos Ω.

const MAX := 5
const LEVELS := [
	"Los enemigos tienen +15 % de vida.",
	"Los enemigos disparan 15 % más seguido.",
	"Vencer a un jefe ya no devuelve vida.",
	"Hay élites desde el sector 1.",
	"+1 enemigo de cada tipo en cada oleada.",
]


static func enemy_hp_mult(h: int) -> float:
	return 1.15 if h >= 1 else 1.0


static func fire_mult(h: int) -> float:
	return 0.85 if h >= 2 else 1.0


static func boss_heals(h: int) -> bool:
	return h < 3


static func elites_from_sector(h: int) -> int:
	return 1 if h >= 4 else 2


static func extra_enemies(h: int) -> int:
	return 1 if h >= 5 else 0


static func cores_mult(h: int) -> float:
	return 1.0 + 0.25 * h


## Texto de la carta de cada nivel: castigos acumulados y premio.
static func describe(h: int) -> String:
	if h <= 0:
		return "Sin castigos.\nNúcleos ×1.00"
	var lines: PackedStringArray = []
	for i in h:
		lines.append("• " + LEVELS[i])
	return "%s\nNúcleos ×%.2f" % ["\n".join(lines), cores_mult(h)]
