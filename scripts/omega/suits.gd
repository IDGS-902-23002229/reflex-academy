extends RefCounted
## Ventaja de cada traje en la Simulación Omega (se aplica al empezar la partida).
## Los bonos de velocidad y salto de los trajes (game.gd SKINS) siguen funcionando aparte.

const PASSIVES := {
	"rango": {"desc": "Sin ventaja extra."},
	"neon": {"desc": "1 cambio de cartas gratis.", "rerolls": 1},
	"carmesi": {"desc": "+10 % de daño.", "damage": 1.1},
	"sombra": {"desc": "Los enemigos tardan 15 % más en cargar su disparo.", "enemy_charge": 1.15},
	"ligero": {"desc": "Empiezas con el dash (Impulsor lateral).", "perk": "dash"},
	"saltador": {"desc": "Empiezas con +1 nivel de jetpack.", "perk": "jetpack"},
	"vanguardia": {"desc": "Empiezas con +1 vida.", "perk": "vida"},
	"leyenda": {"desc": "Empiezas eligiendo una carta rara.", "rare_pick": true},
}


static func passive(id: String) -> Dictionary:
	return PASSIVES.get(id, PASSIVES["rango"])
