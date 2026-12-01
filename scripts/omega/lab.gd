extends RefCounted
## Laboratorio Omega (datos): mejoras permanentes que se compran con Núcleos Ω.
## Los Núcleos se ganan al terminar cada partida de la Simulación Omega (ver waves.gd: rewards).

const LAB := {
	"vida_inicial": {"name": "Blindaje inicial", "desc": "+1 vida al empezar cada partida.",
		"prices": [15, 30]},
	"reroll": {"name": "Recalibrar cartas", "desc": "Puedes cambiar las cartas una vez por partida.",
		"prices": [20]},
	"rareza": {"name": "Señal amplificada", "desc": "Más probabilidad de cartas raras y épicas.",
		"prices": [20, 40]},
	"carta_inicial": {"name": "Kit de inicio", "desc": "Empiezas cada partida eligiendo una carta común.",
		"prices": [25]},
}
const LAB_ORDER := ["vida_inicial", "reroll", "rareza", "carta_inicial"]
