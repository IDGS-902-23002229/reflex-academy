extends Node
## Estado de una partida de la Simulación Omega (Autoload "Run").
## Mientras active == true, Game responde con las armas y mejoras de la partida en vez de las de la
## armería (ver game.gd: weapon_level, upgrade_level, max_lives...). Nada de esto se guarda:
## al morir o salir de Omega la partida se pierde, como en un roguelite.

signal changed
signal card_applied(card: Dictionary)

const CARDS := preload("res://scripts/omega/cards.gd")
const SUITS := preload("res://scripts/omega/suits.gd")
const MAX_WEAPONS := 2
const MAX_WEAPON_LEVEL := 5

var active := false
var slots: Array[String] = []   ## armas de la partida, en orden (máximo 2)
var levels := {}                ## id -> nivel 1 a 5
var fusions := {}               ## arma base -> id de la fusión
var modules := {}               ## id -> cuántas veces se eligió
var perks := {}                 ## id -> cuántas veces se eligió
var ability := ""               ## habilidad activa (tecla C)
var rerolls_left := 0           ## cambios de cartas que quedan
var curses := {}                ## cartas malditas elegidas (id -> true)
var synergies := {}             ## sinergias de módulos elegidas (id -> true)
var suit := ""                 ## traje con el que empezó la partida (su ventaja, ver suits.gd)
var heat := 0                  ## nivel de Calor de esta partida (ver heat.gd)


func start(start_weapon: String) -> void:
	_clear()
	active = true
	slots.append(start_weapon)
	levels[start_weapon] = 1
	rerolls_left = Game.lab_level("reroll")
	_notify()


func end_run() -> void:
	var was_active := active
	_clear()
	if was_active:
		_notify()


func _clear() -> void:
	active = false
	slots.clear()
	levels = {}
	fusions = {}
	modules = {}
	perks = {}
	ability = ""
	rerolls_left = 0
	curses = {}
	synergies = {}
	suit = ""
	heat = 0


func _notify() -> void:
	changed.emit()
	Game.inventory_changed.emit()   # el jugador relee cargadores, saltos y velocidad


# ------------------------------------------------------------------ ARMAS
func has_weapon(id: String) -> bool:
	return slots.has(id)


func weapon_level(id: String) -> int:
	return int(levels.get(id, 0)) if slots.has(id) else 0


## Agrega un arma. Si ya la tienes, sube de nivel. Con 2 armas solo entra reemplazando "replace_id".
func add_weapon(id: String, replace_id := "") -> void:
	if has_weapon(id):
		level_up_weapon(id)
		return
	if slots.size() < MAX_WEAPONS:
		slots.append(id)
	elif replace_id != "" and slots.has(replace_id):
		slots[slots.find(replace_id)] = id
		levels.erase(replace_id)
		fusions.erase(replace_id)
	else:
		return
	levels[id] = 1
	_notify()


func level_up_weapon(id: String) -> void:
	if not has_weapon(id):
		return
	levels[id] = mini(weapon_level(id) + 1, MAX_WEAPON_LEVEL)
	_notify()


# ------------------------------------------------------------------ MÓDULOS Y MEJORAS
func module_stacks(id: String) -> int:
	return int(modules.get(id, 0))


func perk_stacks(id: String) -> int:
	return int(perks.get(id, 0))


# ------------------------------------------------------------------ CARTAS
## Armas que pueden salir en las cartas: las normales siempre y las especiales si las compraste.
func weapon_pool() -> Array[String]:
	var pool: Array[String] = []
	for id in Game.WEAPON_ORDER:
		# Se lee el diccionario de la armería directo: Game.owns_weapon responde con la partida.
		if CARDS.NORMAL_WEAPONS.has(id) or int(Game.owned_weapons.get(id, 0)) > 0:
			pool.append(id)
	return pool


## Fusiones que ya puedes hacer (las dos armas en la partida, ambas en nivel 3 o más).
func available_fusions() -> Array[String]:
	var list: Array[String] = []
	for fid in CARDS.FUSIONS:
		var info: Dictionary = CARDS.FUSIONS[fid]
		var ready := not fusions.has(info["base"])
		for part in info["parts"]:
			ready = ready and weapon_level(part) >= CARDS.FUSION_MIN_LEVEL
		if ready:
			list.append(fid)
	return list


## Sortea "count" cartas distintas. Si hay fusión disponible, va primero; siempre hay una de arma
## si se puede. Con only_rarity solo salen cartas de esa rareza (Kit de inicio del laboratorio).
## Con allow_new_weapons = false no salen armas nuevas (primeras oleadas).
func draw_cards(rng: RandomNumberGenerator, count := 3, only_rarity := "", allow_new_weapons := true,
		allow_curses := false) -> Array[Dictionary]:
	var pool := _candidates()
	if not allow_new_weapons:
		pool = pool.filter(func(c): return c["type"] != "weapon_new")
	if only_rarity != "":
		pool = pool.filter(func(c): return c["rarity"] == only_rarity)
	var first: Array[Dictionary] = []
	var rest: Array[Dictionary] = []
	if only_rarity == "":
		var fusions_ready := available_fusions()
		if not fusions_ready.is_empty():
			first.append(_fusion_card(fusions_ready[0]))
		var synergies_ready := available_synergies()
		if not synergies_ready.is_empty() and first.size() < count:
			var sid: String = synergies_ready[0]
			first.append(_card("synergy", sid, "epica", "SINERGIA: %s" % CARDS.SYNERGIES[sid]["name"],
					CARDS.SYNERGIES[sid]["desc"]))
		var weapon_cards := pool.filter(func(c): return String(c["type"]).begins_with("weapon"))
		if not weapon_cards.is_empty() and first.size() < count:
			var w: Dictionary = weapon_cards[rng.randi() % weapon_cards.size()]
			rest.append(w)
			pool.erase(w)
	while first.size() + rest.size() < count and not pool.is_empty():
		var rarity := _roll_rarity(rng)
		var of_rarity := pool.filter(func(c): return c["rarity"] == rarity)
		var from: Array = of_rarity if not of_rarity.is_empty() else pool
		var pick: Dictionary = from[rng.randi() % from.size()]
		rest.append(pick)
		pool.erase(pick)
	# Mezcla las que no son fusión para que la de arma no salga siempre en el mismo lugar
	for i in range(rest.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp: Dictionary = rest[i]
		rest[i] = rest[j]
		rest[j] = tmp
	var result: Array[Dictionary] = first + rest
	# A veces la última carta se cambia por una maldita (solo si se permiten en esta oleada)
	if allow_curses and not result.is_empty() and rng.randf() < CARDS.CURSE_CHANCE:
		var options := _available_curses(Game.max_lives())
		if not options.is_empty():
			var id: String = options[rng.randi() % options.size()]
			result[result.size() - 1] = _card("cursed", id, "maldita", CARDS.CURSES[id]["name"], CARDS.CURSES[id]["desc"])
	return result


func apply_card(card: Dictionary) -> void:
	var target: String = card.get("target", "")
	match card.get("type", ""):
		"weapon_new":
			add_weapon(target, card.get("replace", ""))
		"weapon_level":
			level_up_weapon(target)
		"module":
			if module_stacks(target) < int(CARDS.MODULES[target]["max"]):
				modules[target] = module_stacks(target) + 1
				_notify()
		"perk":
			if perk_stacks(target) < int(CARDS.PERKS[target]["max"]):
				perks[target] = perk_stacks(target) + 1
				_notify()
		"ability":
			ability = target
			_notify()
		"fusion":
			fuse(target)
		"cursed":
			curses[target] = true
			_notify()
		"synergy":
			synergies[target] = true
			_notify()
	card_applied.emit(card)


## Une las dos armas de la fusión en la base y libera el espacio de la otra.
func fuse(fusion_id: String) -> void:
	var info: Dictionary = CARDS.FUSIONS[fusion_id]
	var base: String = info["base"]
	for part in info["parts"]:
		if part != base:
			slots.erase(part)
			levels.erase(part)
	fusions[base] = fusion_id
	_notify()


func _roll_rarity(rng: RandomNumberGenerator) -> String:
	var bonus := 5.0 * Game.lab_level("rareza")
	var weights := {"comun": CARDS.RARITY_WEIGHTS["comun"], "rara": CARDS.RARITY_WEIGHTS["rara"] + bonus,
			"epica": CARDS.RARITY_WEIGHTS["epica"] + bonus}
	var total := 0.0
	for r in weights:
		total += weights[r]
	var roll := rng.randf() * total
	for r in weights:
		roll -= weights[r]
		if roll <= 0.0:
			return r
	return "comun"


## Todas las cartas que hoy podrían salir.
func _candidates() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for id in weapon_pool():
		var w: Dictionary = Game.WEAPONS[id]
		if not has_weapon(id):
			var desc: String = w["desc"]
			if slots.size() >= MAX_WEAPONS:
				desc += "  (Ya llevas 2 armas: reemplazará una.)"
			list.append(_card("weapon_new", id, "rara" if CARDS.SPECIAL_WEAPONS.has(id) else "comun",
					"Nueva arma: %s" % w["name"], desc))
		elif weapon_level(id) < MAX_WEAPON_LEVEL:
			list.append(_card("weapon_level", id, "comun", "%s  NV %d" % [Game.weapon_info(id)["name"],
					weapon_level(id) + 1], "+25 % de daño y +15 % de balas para esta arma."))
	for id in CARDS.MODULES:
		if module_stacks(id) < int(CARDS.MODULES[id]["max"]):
			var m: Dictionary = CARDS.MODULES[id]
			list.append(_card("module", id, m["rarity"], m["name"], m["desc"]))
	for id in CARDS.PERKS:
		if perk_stacks(id) < int(CARDS.PERKS[id]["max"]):
			var p: Dictionary = CARDS.PERKS[id]
			list.append(_card("perk", id, p["rarity"], p["name"], p["desc"]))
	for id in CARDS.ABILITIES:
		if id != ability:
			var a: Dictionary = CARDS.ABILITIES[id]
			list.append(_card("ability", id, a["rarity"], a["name"], a["desc"]))
	return list


func _fusion_card(fusion_id: String) -> Dictionary:
	var f: Dictionary = CARDS.FUSIONS[fusion_id]
	return _card("fusion", fusion_id, "epica", "FUSIÓN: %s" % f["name"], f["desc"])


func _card(type: String, target: String, rarity: String, title: String, desc: String) -> Dictionary:
	return {"id": "%s:%s" % [type, target], "type": type, "rarity": rarity, "name": title, "desc": desc,
			"target": target}


func has_curse(id: String) -> bool:
	return curses.has(id)


## Malditas que se pueden ofrecer: las no tomadas; "Gatillo sangriento" no si te dejaría en 0 vidas.
func _available_curses(max_lives: int) -> Array[String]:
	var list: Array[String] = []
	for id in CARDS.CURSES:
		if curses.has(id):
			continue
		if id == "gatillo" and max_lives <= 1:
			continue
		list.append(id)
	return list


func has_synergy(id: String) -> bool:
	return synergies.has(id)


## Sinergias que ya puedes tomar: tienes los dos módulos y no la has elegido.
func available_synergies() -> Array[String]:
	var list: Array[String] = []
	for sid in CARDS.SYNERGIES:
		if synergies.has(sid):
			continue
		var ready := true
		for part in CARDS.SYNERGIES[sid]["parts"]:
			ready = ready and module_stacks(part) > 0
		if ready:
			list.append(sid)
	return list


## Ventaja del traje al empezar la partida (cambios de cartas, dash, jetpack, vida...).
func apply_suit(id: String) -> void:
	suit = id
	var p := SUITS.passive(id)
	rerolls_left += int(p.get("rerolls", 0))
	if p.has("perk"):
		apply_card({"id": "perk:" + String(p["perk"]), "type": "perk", "target": p["perk"]})
	_notify()


func suit_value(key: String, default_value: float = 1.0) -> float:
	return float(SUITS.passive(suit).get(key, default_value)) if active else default_value
