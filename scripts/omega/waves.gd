extends RefCounted
## Oleadas de la Simulación Omega (roguelite): qué enemigos trae cada oleada y cuánto se gana.
## 3 sectores × 4 oleadas; la oleada 5 de cada sector es la del jefe. Vencer al jefe del
## sector 3 (Centinela Prime) gana la partida; después sigue el modo infinito (sector 4, 5...).
## Los números se afinan jugando (Task 13 del plan).

const WAVES_PER_SECTOR := 4
const SECTORS := 3

## [centinelas, enjambre, bastiones, francotiradores] por oleada (1 a 4) de cada sector.
const COUNTS := {
	1: [[3, 0, 0, 0], [3, 2, 0, 0], [4, 3, 0, 0], [5, 4, 0, 0]],
	2: [[3, 2, 1, 0], [4, 3, 1, 0], [4, 3, 2, 0], [5, 4, 2, 0]],
	3: [[4, 0, 1, 1], [4, 3, 1, 2], [5, 3, 2, 2], [6, 4, 2, 3]],
}
## Jefe de cada sector: nombre, vida y escolta [centinelas, enjambre, bastiones, francotiradores].
const BOSSES := {
	1: {"name": "PRIME ALFA", "hp": 45.0, "escort": [2, 0, 0, 0]},
	2: {"name": "PRIME BETA", "hp": 80.0, "escort": [0, 0, 2, 0]},
	3: {"name": "CENTINELA PRIME", "hp": 120.0, "escort": [0, 0, 0, 2]},
}
const HP_MULT := {1: 1.0, 2: 1.6, 3: 2.3}
const GOLDEN := {1: 0.0, 2: 0.10, 3: 0.18}


static func wave_plan(sector: int, wave: int) -> Dictionary:
	## "objective": "zona" en la oleada 3 de cada sector (Defender la zona), "" en las demás.
	var extra := maxi(sector - SECTORS, 0)          # sectores del modo infinito
	var base_sector := mini(sector, SECTORS)
	var hp_mult: float = HP_MULT[base_sector] + 0.35 * extra
	var boss := wave > WAVES_PER_SECTOR
	var counts: Array
	var plan := {
		"golden_chance": GOLDEN[base_sector] if extra == 0 else 0.2,
		"hp_mult": hp_mult,
		"boss": boss,
		"boss_hp": 0.0,
		"boss_name": "",
		"objective": "zona" if wave == 3 else "",
	}
	if boss:
		var info: Dictionary = BOSSES[base_sector]
		counts = (info["escort"] as Array).duplicate()
		plan["boss_hp"] = float(info["hp"]) * (1.0 if extra == 0 else hp_mult / HP_MULT[SECTORS])
		plan["boss_name"] = info["name"]
	elif extra > 0:
		counts = (COUNTS[SECTORS][WAVES_PER_SECTOR - 1] as Array).map(func(n): return n + extra)
	else:
		counts = COUNTS[base_sector][clampi(wave, 1, WAVES_PER_SECTOR) - 1]
	plan["sentinel"] = counts[0]
	plan["swarm"] = counts[1]
	plan["bastion"] = counts[2]
	plan["sniper"] = counts[3]
	return plan


## Número de oleada contando desde el inicio (las de jefe también cuentan).
static func global_wave(sector: int, wave: int) -> int:
	return (sector - 1) * (WAVES_PER_SECTOR + 1) + wave


## Lo que se gana al terminar la partida.
static func rewards(waves_cleared: int, bosses: int, won: bool, score: int) -> Dictionary:
	return {
		"cores": waves_cleared + 5 * bosses + (10 if won else 0),
		"credits": score / 4,
		"xp": score / 4,
	}
