# Omega Roguelite — Plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Convertir la Simulación Omega en un roguelite de disparos por oleadas (3 sectores × 4 oleadas + jefe, cartas entre oleadas, fusiones, Núcleos Ω y Laboratorio) en una semana.

**Architecture:** Un autoload nuevo `Run` guarda el estado de la partida; las funciones de estadísticas de `Game` consultan `Run` mientras `Run.active`, así el jugador recibe armas/mejoras de la partida sin cambios. Omega pasa a una escena nueva `omega_run.tscn` (copia de `secret_arena.tscn`) con `omega_run.gd`; cartas, oleadas y laboratorio son datos en `scripts/omega/`. En `player.gd` solo entran ganchos mínimos, en un PR aparte para Oziel.

**Tech Stack:** Godot 4.7.2 (Forward Plus), GDScript, Git Bash para el script de pruebas.

**Spec:** `docs/superpowers/specs/2026-11-25-omega-roguelite-design.md`

## Global Constraints
- Godot **4.7.2** exactamente; no abrir el proyecto con otra versión.
- GDScript; comentarios y textos del juego **en español**; audio solo de síntesis propia (reusar `Sfx`).
- Todo lo que se guarda va en `scripts/autoload/game.gd` (`save_game()` / `load_game()` + señal).
- En `player.gd` solo los ganchos de la Task 2 (PR aparte que Oziel revisa primero); nada más en `player.gd`/`player.tscn`/`hud.gd`.
- Escenas nuevas en vez de editar existentes; Omega vieja (`secret_arena.*`) se deja intacta.
- Rama de trabajo `angel/omega-roguelite`; commits pequeños en español.
- Las pruebas corren en una copia del proyecto con otro nombre de usuario de Godot (no tocan `%APPDATA%\Godot\app_userdata\Reflex Academy`).

## Review Focus
1. Salir de Omega a media partida (pausa → patio/menú, puerta) debe apagar `Run`; si no, la armería y las salas usan las armas de la partida. → Task 3 `test_leave_scene_cleanup_ends_run`.
2. "Reflejo" deja `Engine.time_scale = 0.35` si la partida termina o cambia la escena durante el efecto → todo el juego queda lento. → Task 9 `test_stop_all_restores_time_scale`.
3. Morir o salir con la pantalla de cartas abierta deja `Game.ui_open = true` y el mouse suelto → el jugador no se mueve en el patio. → Task 8 `test_hide_cards_releases_input`.
4. Partidas guardadas viejas (sin sección `[omega]`, con `omega_cleared = true`) deben cargar con ceros y ganar el bono de victoria una vez. → Task 4 `test_old_save_defaults`.
5. Jugador que solo tiene el blaster: la pantalla de arma inicial tiene 1 carta y los sorteos siguen dando 3 cartas distintas. → Task 7 `test_draw_with_only_blaster_owned`.

---

### Task 1: Arnés de pruebas (día 1)

**Files:**
- Create: `tests/test_case.gd`, `tests/test_runner.gd`, `tests/test_runner.tscn`, `tests/test_smoke.gd`, `tools/run_tests.sh`
- Create (generado por Godot al importar): `scripts/vm_rig.gd.uid`
- Add: `docs/superpowers/specs/2026-11-25-omega-roguelite-design.md` (ya existe sin commit)

**Interfaces:**
- Produces: `tests/test_case.gd` (`extends RefCounted`) con `var failures: Array[String]`, `func eq(actual, expected, msg := "") -> void`, `func ok(cond: bool, msg := "") -> void`, `func reset_game() -> void` (primero, si `root.get_node_or_null("Run")` existe, llama su `end_run()`; luego pone en `Game`: `owned_weapons = {"blaster": 1}`, `upgrades = {}`, `equipped_weapon = "blaster"`, `graduated = false`, `credits = 0`, `xp = 0`, `dev_mode = false`, `god_mode = false`; y, si `"omega_cores" in Game`, `omega_cores = 0`, `omega_lab = {}`, `omega_runs_won = 0`, `omega_best_wave = 0` — sin nombrar `Run` ni campos futuros directamente, para que compile desde la Task 1).
- Produces: cada archivo `tests/test_*.gd` extiende `res://tests/test_case.gd`; el runner ejecuta cada método `test_*` (con `await`, para permitir esperar `physics_frame`), llama `reset_game()` antes de cada uno, imprime `PASS <archivo>::<método>` o `FAIL <archivo>::<método>: <mensajes>` y al final `RESULTADO: <n> ok, <m> fallos`, luego `get_tree().quit()`.
- Produces: `bash tools/run_tests.sh` → copia el proyecto (`git ls-files -co --exclude-standard` + `.godot/` si existe) a `${TMPDIR:-/tmp}/reflex_tests`, escribe ahí `override.cfg` con `[application]` `config/name="Reflex Academy Tests"`, importa si falta `.godot`, corre `res://tests/test_runner.tscn` headless y luego cada escena de `menu main rooms/room_precision rooms/room_tracking rooms/room_reflejos rooms/omega_run` (las que existan) con `--quit-after 400`. Godot por defecto en `$USERPROFILE/Desktop/Godot_v4.7.2-stable_win64.exe`, sobreescribible con `GODOT=`. Sale con 1 si `RESULTADO` tiene fallos > 0 o si aparece `SCRIPT ERROR` / `Parse Error` en cualquier salida.

- [ ] **Step 1: Escribir `tests/test_smoke.gd`**
```gdscript
extends "res://tests/test_case.gd"

func test_user_dir_is_isolated() -> void:
	ok(OS.get_user_data_dir().ends_with("Reflex Academy Tests"), OS.get_user_data_dir())

func test_level_from_xp() -> void:
	Game.xp = 0
	eq(Game.level(), 1)
	Game.xp = Game.xp_for_level(2)
	eq(Game.level(), 2)
```
- [ ] **Step 2: Correr `bash tools/run_tests.sh` sin runner** → falla (no existe `test_runner.tscn`).
- [ ] **Step 3: Implementar `test_case.gd`, `test_runner.gd` + `test_runner.tscn` (Node con el script) y `tools/run_tests.sh`.**
- [ ] **Step 4: Correr `bash tools/run_tests.sh`** → `RESULTADO: 2 ok, 0 fallos` y las 5 escenas existentes sin `SCRIPT ERROR`. Si `test_user_dir_is_isolated` falla, `override.cfg` no cambia el directorio: usar en su lugar `application/config/use_custom_user_dir=true` + `custom_user_dir_name="Reflex Academy Tests"` en el mismo `override.cfg`.
- [ ] **Step 5: Abrir el proyecto una vez (o `--import`) en el repo real para que exista `scripts/vm_rig.gd.uid`; confirmar con `git status` que es el único archivo nuevo fuera de `tests/ tools/ docs/`.**
- [ ] **Step 6: Commit**
```bash
git add docs/superpowers/specs tests tools scripts/vm_rig.gd.uid
git commit -m "Pruebas automáticas headless, diseño de Omega roguelite y uid de vm_rig"
```

### Task 2: Ganchos en `player.gd` (día 1, PR aparte para Oziel)

Rama: `git checkout -b angel/ganchos-player` desde `angel/omega-roguelite` (después de Task 1).

**Files:**
- Create: `scripts/shot_tracer.gd`, `tests/fixtures/fake_target.gd`, `tests/test_shot_tracer.gd`, `tests/test_hooks.gd`
- Modify: `scripts/player.gd` (señales al inicio; `weapon_info()` :363; `_unhandled_input` :372-416; `_fire_hitscan` :633-673; `_apply_hits` :678-692; `_swing` :717-760)
- Modify: `scripts/autoload/game.gd` (`_ensure_input_actions` :200; funciones nuevas junto a las de estadísticas)

**Interfaces:**
- Produces: `scripts/shot_tracer.gd` (`extends RefCounted`) con `static func trace(space: PhysicsDirectSpaceState3D, from: Vector3, dir: Vector3, reach: float, exclude: Array[RID], pierce := 0, bounce := 0) -> Dictionary` → `{"hits": Array[Dictionary] ({"collider": Object, "position": Vector3, "normal": Vector3}), "points": PackedVector3Array}` (puntos: inicio, cada rebote/perforación, final).
- Produces en `Game`: `func weapon_info(id: String) -> Dictionary` (por ahora `return WEAPONS[id]`), `func shot_mods(id: String) -> Dictionary` (por ahora `{"pierce": int(weapon_info(id).get("pierce", 0)), "bounce": 0}`), acciones de entrada `"dash"` (Ctrl, `KEY_CTRL`) y `"ability"` (C, `KEY_C`).
- Produces en `player.gd`: `signal target_hit(collider: Object, point: Vector3, killed: bool)`, `signal dash_requested(direction: Vector3)`, `signal ability_requested`, `func weapon_models(id: String) -> Array[Node3D]` (devuelve `[_vm_models[id], _tp_models[id]]`), y `weapon_info()` → `Game.weapon_info(weapon)`.

Reglas de `trace` (algoritmo): repetir como máximo 8 veces: rayo de `pos` a `pos + dir * restante`; sin choque → agrega el punto final y termina; con choque → agrega el hit y el punto; si el collider tiene `hit()` y quedan perforaciones → resta 1, excluye su RID y sigue desde ese punto; si NO tiene `hit()` (pared) y quedan rebotes → resta 1, `dir = dir.bounce(normal)`, sigue desde `position + normal * 0.01`; si no, termina. `restante` baja con la distancia recorrida.

- [ ] **Step 1: Escribir `tests/fixtures/fake_target.gd`** (`extends StaticBody3D`, `var hits := 0`, `func hit(_p: Vector3, _d := 1.0) -> void: hits += 1`) y `tests/test_shot_tracer.gd`; cada prueba agrega cajas `StaticBody3D` + `BoxShape3D` 2×2×0.2 a `Engine.get_main_loop().root`, hace `await Engine.get_main_loop().physics_frame` dos veces, llama `trace` desde `Vector3.ZERO` con `dir = Vector3.FORWARD`, `reach = 50` y libera las cajas:
```gdscript
func test_plain_ray_stops_at_first_target():   # blanco en z=-3, pared en z=-6
	eq(res.hits.size(), 1); ok(res.hits[0].collider == target)
func test_pierce_passes_through_target():       # mismo montaje, pierce=1
	eq(res.hits.size(), 2); ok(res.hits[1].collider == wall)
func test_bounce_reflects_off_wall():           # pared en z=-4, blanco en z=+3, bounce=1
	eq(res.hits.size(), 2); ok(res.hits[1].collider == target)
func test_targets_do_not_bounce():              # blanco en z=-3, bounce=1, pierce=0
	eq(res.hits.size(), 1)
```
  y `tests/test_hooks.gd`:
```gdscript
func test_weapon_info_matches_table(): eq(Game.weapon_info("rifle")["mag"], 30)
func test_input_actions_exist(): ok(InputMap.has_action("dash")); ok(InputMap.has_action("ability"))
func test_shot_mods_default(): eq(Game.shot_mods("blaster"), {"pierce": 0, "bounce": 0})
```
- [ ] **Step 2: `bash tools/run_tests.sh`** → FAIL (`shot_tracer.gd` y `weapon_info` no existen).
- [ ] **Step 3: Implementar `shot_tracer.gd` y las funciones de `Game`.**
- [ ] **Step 4: Ganchos en `player.gd`:** `weapon_info()` delega a `Game`; `_fire_hitscan` usa `ShotTracer.trace(space, from, dir, reach, [get_rid()], mods.pierce, mods.bounce)` con `mods = Game.shot_mods(weapon)`, procesa cada hit con la misma lógica de grupos de hoy y dibuja los rayos (`_spawn_bolt`) por tramo de `points` (el primer tramo sale de `_muzzle_position()`; solo pellets `i < 4`); `_apply_hits` emite `target_hit(col, entry[1], killed)` después de `col.hit()`; en `_unhandled_input`, después del chequeo de `Game.input_locked`: `"dash"` emite `dash_requested` con la dirección de las teclas relativa a `cam_yaw` (o el frente de la cámara aplanado si no hay teclas), `"ability"` emite `ability_requested`; al final de `_swing`: `if weapon_info().get("rocket_slash", false): _fire_rocket()`.
- [ ] **Step 5: `bash tools/run_tests.sh`** → todo PASS; escenas sin errores.
- [ ] **Step 6: Prueba manual en el patio (F5):** galería y drones se rompen con blaster, escopeta (8 perdigones), bazuca y espada igual que antes.
- [ ] **Step 7: Commit, push y PR a `main` (preguntar a Ángel antes de push/PR)**
```bash
git add scripts/shot_tracer.gd scripts/player.gd scripts/autoload/game.gd tests
git commit -m "Ganchos en player.gd para Omega roguelite (perforar, rebotar, dash, habilidad)"
git push -u origin angel/ganchos-player
gh pr create --base main --title "Ganchos en player.gd para Omega roguelite" --body "<qué cambia, por qué y cómo probarlo; pedir revisión de Oziel>"
git checkout angel/omega-roguelite && git merge --ff-only angel/ganchos-player
```

### Task 3: Autoload `Run` y estadísticas de partida en `Game` (día 1)

**Files:**
- Create: `scripts/autoload/run.gd`, `tests/test_run.gd`
- Modify: `project.godot` (`[autoload]`: `Run="*res://scripts/autoload/run.gd"` después de `Sfx`)
- Modify: `scripts/autoload/game.gd` (`weapon_level` :332, `upgrade_level` :418, `max_lives` :533, `speed_multiplier` :537, `equip_weapon` :411, `go_to` :712, `shot_mods`)

**Interfaces:**
- Consumes: `Game.weapon_info`, `Game.shot_mods` (Task 2).
- Produces `Run` (`extends Node`): `signal changed`, `signal card_applied(card: Dictionary)`, `const MAX_WEAPONS := 2`, `var active := false`, `var slots: Array[String]`, `var levels := {}` (id → 1..5), `var fusions := {}` (arma base → id de fusión), `var modules := {}`, `var perks := {}`, `var ability := ""`, `var rerolls_left := 0`; `func start(start_weapon: String) -> void`, `func end_run() -> void`, `func weapon_level(id: String) -> int`, `func has_weapon(id: String) -> bool`, `func add_weapon(id: String, replace_id := "") -> void`, `func level_up_weapon(id: String) -> void` (tope 5), `func module_stacks(id: String) -> int`, `func perk_stacks(id: String) -> int`. Cada cambio emite `changed` y `Game.inventory_changed`.
- Produces en `Game`: `func _leave_scene_cleanup() -> void` (lo que hoy hace `go_to` antes de `Transition.change_scene`, más `Run.end_run()` si `Run.active`). Mientras `Run.active`: `weapon_level` → `Run.weapon_level`; `upgrade_level(id)` → `Run.perk_stacks("jetpack")` si `id == "jetpack"`, si no 0; `max_lives()` → `3 + Run.perk_stacks("vida")`; `speed_multiplier()` × `(1.0 + 0.1 * Run.perk_stacks("velocidad"))`; `equip_weapon` no cambia `equipped_weapon`; `shot_mods` suma `Run.module_stacks("perforacion")` a pierce y `Run.module_stacks("rebote")` a bounce.

- [ ] **Step 1: Escribir `tests/test_run.gd`:**
```gdscript
func test_start_gives_only_start_weapon():
	Game.owned_weapons = {"blaster": 5, "rifle": 5}; Run.start("rifle")
	eq(Game.owned_weapon_list(), ["rifle"]); eq(Game.weapon_level("rifle"), 1)
func test_armory_upgrades_ignored():
	Game.upgrades = {"cargador": 5, "escudo": 3, "jetpack": 5}; Run.start("blaster")
	eq(Game.magazine("blaster"), 12); eq(Game.max_lives(), 3); eq(Game.air_jumps(), 1)
func test_end_run_restores_armory():
	Game.owned_weapons = {"blaster": 5}; Game.upgrades = {"cargador": 5}
	Run.start("blaster"); Run.end_run()
	eq(Game.weapon_level("blaster"), 5); eq(Game.magazine("blaster"), 31)
func test_max_two_weapons_replace():
	Run.start("blaster"); Run.add_weapon("rifle"); Run.add_weapon("shotgun")
	eq(Run.slots, ["blaster", "rifle"])
	Run.add_weapon("shotgun", "blaster")
	eq(Run.slots, ["shotgun", "rifle"]); eq(Run.weapon_level("blaster"), 0)
func test_level_up_caps_at_5():
	Run.start("blaster"); for i in 7: Run.level_up_weapon("blaster")
	eq(Run.weapon_level("blaster"), 5)
func test_equip_in_run_keeps_saved_weapon():
	Game.owned_weapons = {"blaster": 1, "rifle": 1}; Game.equipped_weapon = "rifle"
	Run.start("blaster"); Game.equip_weapon("blaster"); eq(Game.equipped_weapon, "rifle")
func test_leave_scene_cleanup_ends_run():
	Run.start("blaster"); Game._leave_scene_cleanup(); ok(not Run.active)
func test_shot_mods_with_modules():
	Run.start("blaster"); Run.modules = {"perforacion": 1, "rebote": 2}
	eq(Game.shot_mods("blaster"), {"pierce": 1, "bounce": 2})
```
- [ ] **Step 2: `bash tools/run_tests.sh`** → FAIL (`Run` no existe).
- [ ] **Step 3: Implementar `run.gd`, registrar el autoload y modificar `game.gd`** (`go_to` llama `_leave_scene_cleanup()` y luego `Transition.change_scene`).
- [ ] **Step 4: `bash tools/run_tests.sh`** → todo PASS.
- [ ] **Step 5: Commit** — `git commit -m "Autoload Run: estado de la partida y estadísticas de Game durante Omega"`

### Task 4: Omega se abre al graduarse + datos guardados de Omega (día 1)

**Files:**
- Modify: `scripts/autoload/game.gd` (variables, `secret_unlocked` :367, `new_game` :665, `save_game` :776, `load_game` :812), `scripts/hub.gd` (:126-141, :346, :389-401), `scripts/portal.gd`, `scripts/menu.gd` (:36-37)
- Create: `tests/test_save_omega.gd`

**Interfaces:**
- Produces en `Game`: `var omega_cores := 0`, `var omega_lab := {}`, `var omega_runs_won := 0`, `var omega_best_wave := 0` (sección de guardado `"omega"`, claves `cores`, `lab`, `runs_won`, `best_wave`; `new_game()` los pone en 0/{}); `func lab_level(id: String) -> int` (`int(omega_lab.get(id, 0))`); `secret_unlocked()` → `return graduated`.

Textos exactos:
- `hub.gd` `_announce_secret`: `"Recluta… detecto una señal cifrada que nunca había visto. Viene de la plataforma elevada."`, `"Te graduaste: esa es la llave. Se abrió el Portal Omega, una simulación de combate real."`, `"Ahí empiezas desde cero: cada oleada que superes te deja elegir armas, módulos y habilidades. Si caes, vuelves a empezar."`
- `hub.gd` `_graduation`, 3ª línea: `"La academia sigue abierta: sube de nivel y mejora tu equipo… y presta atención a la plataforma elevada."`; después de guardar `graduation_seen`, `if _secret_needs_announce(): await _announce_secret()`.
- `hub.gd` `_update_marker`: el portal se marca si `Game.secret_unlocked() and Game.omega_runs_won == 0 and Game.omega_best_wave == 0`.
- `portal.gd`: cerrado → status `"SEÑAL CIFRADA  ·  GRADÚATE PARA ENTRAR"`, prompt `"ACCESO DENEGADO  ·  aprueba las tres salas"`, ARIA `"Este portal no responde. Su cifrado solo cede ante un agente graduado: aprueba las tres salas."`; abierto → `"ACCESO CONCEDIDO"` + `"   ·   MEJOR OLEADA %d"` si `omega_best_wave > 0`.
- `menu.gd`: si `omega_best_wave > 0`, línea `"Omega roguelite    oleada %d  ·  %d victorias"`; la línea vieja de `secret_best_round` se queda.

- [ ] **Step 1: Escribir `tests/test_save_omega.gd`:**
```gdscript
func test_secret_unlocks_on_graduation():
	Game.graduated = false; ok(not Game.secret_unlocked())
	Game.graduated = true; ok(Game.secret_unlocked())
func test_omega_fields_roundtrip():
	Game.omega_cores = 37; Game.omega_lab = {"reroll": 1}; Game.omega_runs_won = 2; Game.omega_best_wave = 14
	Game.save_game(); reset_game(); Game.load_game()
	eq(Game.omega_cores, 37); eq(Game.omega_lab, {"reroll": 1}); eq(Game.omega_runs_won, 2); eq(Game.omega_best_wave, 14)
func test_old_save_defaults():
	var cfg := ConfigFile.new(); cfg.set_value("historia", "omega_cleared", true); cfg.save(Game.SAVE_PATH)
	Game.omega_cores = 5; Game.load_game()
	eq(Game.omega_cores, 0); eq(Game.omega_runs_won, 0); ok(Game.omega_cleared)
```
- [ ] **Step 2: `bash tools/run_tests.sh`** → FAIL.
- [ ] **Step 3: Implementar los cambios en `game.gd`, `hub.gd`, `portal.gd`, `menu.gd`.**
- [ ] **Step 4: `bash tools/run_tests.sh`** → PASS.
- [ ] **Step 5: Commit** — `git commit -m "Omega se abre al graduarse; guardado de núcleos, laboratorio y récords"`

### Task 5: Oleadas y recompensas como datos (día 2)

**Files:**
- Create: `scripts/omega/waves.gd`, `tests/test_waves.gd`

**Interfaces:**
- Produces `scripts/omega/waves.gd` (`extends RefCounted`, solo estáticos): `const WAVES_PER_SECTOR := 4`, `const SECTORS := 3`; `static func wave_plan(sector: int, wave: int) -> Dictionary` con claves `"sentinel"`, `"swarm"`, `"bastion"`, `"sniper"` (int), `"golden_chance"` (float), `"hp_mult"` (float), `"boss"` (bool), `"boss_hp"` (float, 0 si no hay jefe), `"boss_name"` (String); la oleada 5 de cada sector es la del jefe. `static func global_wave(sector: int, wave: int) -> int` = `(sector - 1) * 5 + wave`. `static func rewards(waves_cleared: int, bosses: int, won: bool, score: int) -> Dictionary` → `{"cores": waves_cleared + 5 * bosses + (10 if won else 0), "credits": score / 4, "xp": score / 4}`.

Valores (los afina la Task 13):

| Sector | O1 | O2 | O3 | O4 | Jefe (oleada 5) | hp_mult | dorado |
|---|---|---|---|---|---|---|---|
| 1 | 3 sent | 3 sent, 2 enj | 4 sent, 3 enj | 5 sent, 4 enj | PRIME ALFA 45 hp + 2 sent | 1.0 | 0.0 |
| 2 | 3 sent, 1 bas, 2 enj | 4 sent, 1 bas, 3 enj | 4 sent, 2 bas, 3 enj | 5 sent, 2 bas, 4 enj | PRIME BETA 80 hp + 2 bas | 1.6 | 0.10 |
| 3 | 4 sent, 1 bas, 1 fra | 4 sent, 1 bas, 2 fra, 3 enj | 5 sent, 2 bas, 2 fra, 3 enj | 6 sent, 2 bas, 3 fra, 4 enj | CENTINELA PRIME 120 hp + 2 fra | 2.3 | 0.18 |

Sector ≥ 4 (infinito): conteos de S3·O4 + `(sector - 3)` en cada tipo; `hp_mult = 2.3 + 0.35 * (sector - 3)`; dorado 0.2; jefe `CENTINELA PRIME` con `120 * hp_mult` hp.

- [ ] **Step 1: Escribir `tests/test_waves.gd`:**
```gdscript
func test_sector1_wave1(): var p = W.wave_plan(1, 1); eq(p.sentinel, 3); eq(p.swarm, 0); ok(not p.boss)
func test_boss_wave(): var p = W.wave_plan(2, 5); ok(p.boss); eq(p.boss_hp, 80.0); eq(p.bastion, 2)
func test_final_boss_is_prime(): eq(W.wave_plan(3, 5).boss_name, "CENTINELA PRIME")
func test_infinite_grows(): ok(W.wave_plan(4, 4).sentinel > W.wave_plan(3, 4).sentinel)
func test_global_wave(): eq(W.global_wave(1, 1), 1); eq(W.global_wave(3, 5), 15)
func test_rewards_example(): eq(W.rewards(12, 3, true, 8000), {"cores": 37, "credits": 2000, "xp": 2000})
```
  (`const W := preload("res://scripts/omega/waves.gd")`)
- [ ] **Step 2: correr → FAIL. Step 3: implementar `waves.gd`. Step 4: correr → PASS.**
- [ ] **Step 5: Commit** — `git commit -m "Datos de oleadas, jefes y recompensas de Omega"`

### Task 6: Escena `omega_run` (día 2)

**Files:**
- Create: `scenes/rooms/omega_run.tscn` (copia de `scenes/rooms/secret_arena.tscn` con el `ext_resource` del script cambiado a `res://scripts/omega/omega_run.gd`), `scripts/omega/omega_run.gd`
- Modify: `scripts/autoload/game.gd` (`SECRET_SCENE` :20 → `"res://scenes/rooms/omega_run.tscn"`)

**Interfaces:**
- Consumes: `Run.start/end_run` (Task 3), `Waves.wave_plan/global_wave/rewards` (Task 5), `Game.omega_*` (Task 4); nodos de la escena: `Player`, `HUD`, `Console`, `ExitDoor`, `SpawnPortals`, `Enemies`, `RecordBoard`, `PlayerSpawn`.
- Produces en `omega_run.gd`: `enum State { READY, PICK, COUNTDOWN, RUNNING, BREAK, RESULTS }`, `var sector := 1`, `var wave := 1`, `var lives`, `var score`, `var kills`, `var waves_cleared`, `var bosses_killed`, `var won := false`; `const ENEMY_SCENES := {"sentinel": preload("res://scenes/enemies/sentinel.tscn")}` (los tipos que falten usan centinela hasta la Task 10); `func begin_run(start_weapon: String) -> void` (la llama la Task 8 tras elegir arma); `func _after_wave_pick() -> void` (punto donde la Task 8 abre las cartas; aquí solo espera 3 s y empieza la siguiente oleada); `func _finish() -> void`.

Comportamiento: reusar de `scripts/secret_arena.gd` el patrón de `_spawn_enemy` (:142), `_spawn_boss` (:112), `_on_player_hurt` (:196), la caída de la plataforma (:212) y `_update_hud` (:220, barra del jefe). Vidas iniciales `Game.max_lives()` con `Run` activo; +1 vida (sin pasar el máximo) al vencer a un jefe. Puntos: `points × global_wave` por baja y `500 × global_wave` por oleada. Al vencer al jefe del sector 3 por primera vez en la partida: `won = true`, `Game.omega_runs_won += 1`, `hud.big("¡SIMULACIÓN SUPERADA!")`, y si `omega_runs_won == 1`: `Game.omega_cleared = true`, `Game.add_rewards(5000, 3000)` y ARIA dice `"Increíble… derrotaste a Centinela Prime. Ganaste la Simulación Omega."`, `"Desde hoy eres Leyenda de la División Vanguardia. Bono: +5,000 créditos y +3,000 XP."`, `"La simulación sigue: desde aquí las oleadas no terminan. ¿Hasta dónde llegas?"`; después sigue al sector 4. `_finish()`: aplica `Waves.rewards(...)` (`omega_cores += cores`, `Game.add_rewards(credits, xp)`), `omega_best_wave = max(..., global_wave)`, guarda, `Run.end_run()`, reequipa `Game.equipped_weapon` y muestra resultados con `"Sector %d · oleada %d\nEnemigos destruidos: %d\nPuntos: %d\nNúcleos Ω: +%d   ·   +%d ◈   ·   +%d XP"`. Texto del HUD durante la partida: `"SECTOR %d · OLEADA %d/4 · ENEMIGOS %d"` (en la del jefe, la barra de vida como en `secret_arena.gd`). Mientras no exista la Task 8, la consola llama `begin_run(Game.equipped_weapon)` directamente.

- [ ] **Step 1: Crear la escena copiando el `.tscn` y cambiando la ruta del script; agregar `rooms/omega_run` a la lista de escenas de `tools/run_tests.sh` si no está.**
- [ ] **Step 2: `bash tools/run_tests.sh`** → falla la escena (el script no existe).
- [ ] **Step 3: Implementar `omega_run.gd` y cambiar `SECRET_SCENE`.**
- [ ] **Step 4: `bash tools/run_tests.sh`** → PASS, `omega_run` sin `SCRIPT ERROR`.
- [ ] **Step 5: Manual (F5, código `ARIADEV` + `INMORTAL`):** portal → consola → 3 sectores con jefes → mensaje de victoria → sector 4 → pausa "Volver al patio" → en la armería todo sigue al máximo.
- [ ] **Step 6: Commit** — `git commit -m "Escena omega_run: sectores, jefes, victoria y modo infinito"`

### Task 7: Cartas: datos, sorteo y aplicar (día 3)

**Files:**
- Create: `scripts/omega/cards.gd`, `tests/test_cards.gd`
- Modify: `scripts/autoload/run.gd`

**Interfaces:**
- Produces `scripts/omega/cards.gd` (`extends RefCounted`, constantes):
  - `RARITY_WEIGHTS := {"comun": 60.0, "rara": 30.0, "epica": 10.0}`
  - `MODULES`: `rebote` (rara, máx 2, "Tus disparos rebotan en paredes"), `perforacion` (rara, máx 2, "Atraviesan un enemigo más"), `explosion` (épica, máx 1, "Los enemigos explotan al morir"), `congelar` (común, máx 2, "25 % de probabilidad de congelar 2 s"), `robo_vida` (rara, máx 1, "Cada 15 bajas recuperas una vida").
  - `PERKS`: `vida` (común, máx 3, "+1 vida máxima y te cura una"), `velocidad` (común, máx 3, "+10 % de velocidad"), `jetpack` (común, máx 5, "+1 nivel de jetpack"), `dash` (rara, máx 1, "Ctrl: impulso rápido en la dirección en que te mueves").
  - `ABILITIES`: `reflejo` (rara, 20 s de recarga, "C: cámara lenta 3 s"), `emp` (rara, 15 s, "C: borra los disparos enemigos y aturde"), `torreta` (épica, 25 s, "C: torreta aliada 12 s").
  - `FUSIONS`: `trituradora` (`parts ["minigun","shotgun"]`, base `minigun`, stats `{"pellets": 3, "spread": 4.0, "damage": 0.55}`), `rifle_riel` (`["sniper","rifle"]`, base `sniper`, `{"auto": true, "rate": 0.3, "pierce": 2, "kick": 0.03}`), `espada_cohetes` (`["sword","bazooka"]`, base `sword`, `{"rocket_slash": true, "radius": 2.6}`); `FUSION_MIN_LEVEL := 3`. Cada una con `name` y `desc` en español.
  - Rareza de armas nuevas: normales `comun`, especiales `rara`; subir de nivel `comun`; fusión `epica`.
- Produces en `Run`: formato de carta `{"id": "<tipo>:<objetivo>", "type": "weapon_new"|"weapon_level"|"module"|"perk"|"ability"|"fusion", "rarity": String, "name": String, "desc": String, "target": String}` (opcional `"replace": String` en `weapon_new`); `func weapon_pool() -> Array[String]` (blaster, rifle, sniper, shotgun + especiales con `Game.owned_weapons.get(id, 0) > 0`, leyendo el diccionario directo y no `Game.owns_weapon`, que está desviado); `func available_fusions() -> Array[String]`; `func draw_cards(rng: RandomNumberGenerator, count := 3, only_rarity := "") -> Array[Dictionary]`; `func apply_card(card: Dictionary) -> void` (respeta los máximos; habilidad reemplaza; fusión → `fuse`); `func fuse(fusion_id: String) -> void` (quita la otra parte de `slots`/`levels` y pone `fusions[base] = fusion_id`); emite `card_applied(card)`.

Algoritmo de `draw_cards`: arma la lista de candidatas (armas del pool que no tienes, armas tuyas con nivel < 5, módulos y mejoras bajo su máximo, habilidades distintas de la actual). Si hay fusión disponible, la 1ª carta es esa fusión. Si hay candidatas de arma, se garantiza una carta de arma. El resto se elige por rareza con pesos (`rara += 5 * Game.lab_level("rareza")`, `epica += 5 * Game.lab_level("rareza")`) entre candidatas de esa rareza; si no hay de esa rareza, cualquiera. No se repiten cartas. Con `only_rarity` solo entran candidatas de esa rareza.

- [ ] **Step 1: Escribir `tests/test_cards.gd`** (rng con `seed = i` en ciclos de 200):
```gdscript
func test_pool_excludes_unbought_specials(): Game.owned_weapons = {"blaster": 1}; Run.start("blaster")
	eq(Run.weapon_pool(), ["blaster", "rifle", "sniper", "shotgun"])
func test_pool_includes_bought_special(): Game.owned_weapons = {"blaster": 1, "minigun": 1}; Run.start("blaster")
	ok(Run.weapon_pool().has("minigun"))
func test_draw_with_only_blaster_owned():   # 200 semillas: 3 cartas, ids distintos
func test_draw_never_offers_maxed(): Run.perks = {"dash": 1}   # ninguna carta "perk:dash"
func test_weapon_card_guaranteed():          # cada sorteo trae al menos una weapon_new o weapon_level
func test_fusion_card_forced_first():        # minigun y shotgun nivel 3 en slots → draw[0].id == "fusion:trituradora"
func test_fusion_frees_slot(): # aplicar esa carta → slots == ["minigun"], fusions == {"minigun": "trituradora"}
func test_ability_replaces(): # aplicar reflejo y luego emp → Run.ability == "emp"
func test_module_cap(): # aplicar module:rebote 3 veces → module_stacks("rebote") == 2
func test_only_rarity(): # draw_cards(rng, 3, "comun") → todas rarity == "comun"
```
- [ ] **Step 2: correr → FAIL. Step 3: implementar `cards.gd` y lo nuevo de `run.gd`. Step 4: correr → PASS.**
- [ ] **Step 5: Commit** — `git commit -m "Cartas de Omega: datos, sorteo por rareza y aplicar"`

### Task 8: Pantalla de cartas e integración en la partida (día 3)

**Files:**
- Create: `scripts/ui/card_pick.gd`, `tests/test_card_pick.gd`
- Modify: `scripts/omega/omega_run.gd`

**Interfaces:**
- Consumes: `Run.draw_cards/apply_card/rerolls_left/slots/card_applied` (Task 7), `omega_run.begin_run/_after_wave_pick` (Task 6).
- Produces `card_pick.gd` (`extends CanvasLayer`, `layer = 26`, `PROCESS_MODE_ALWAYS`, se arma por código como `scripts/ui/shop.gd` con `ui/theme.tres`): `signal picked(card: Dictionary)`, `signal reroll_requested`, `func show_cards(title: String, cards: Array, rerolls_left := 0) -> void` (pone `Game.ui_open = true` y el mouse visible), `func hide_cards() -> void` (`Game.ui_open = false`, mouse capturado). Tarjetas de 300×340 centradas, con botones llamados `Pick0..Pick2` ("ELEGIR"); teclas 1/2/3 también eligen; botón `"CAMBIAR CARTAS (%d)"` solo si `rerolls_left > 0`. Color del borde: común `Color(0.75, 0.8, 0.85)`, rara `Color(0.25, 0.6, 1.0)`, épica `Color(0.75, 0.3, 1.0)`, fusión `Color(1.0, 0.75, 0.2)`.

Integración en `omega_run`:
- Consola "INICIAR PARTIDA" → `show_cards("ELIGE TU ARMA INICIAL", ...)` con una carta `type "start"` por cada arma de `Game.owned_weapon_list()` (antes de `Run.start`) → `begin_run(target)`.
- `_after_wave_pick` → `show_cards("OLEADA SUPERADA — ELIGE UNA", Run.draw_cards(rng), Run.rerolls_left)`.
- Si eliges un `weapon_new` con 2 armas, sale un segundo paso, `"¿QUÉ ARMA REEMPLAZAS?"`, con una carta por arma de `Run.slots`; luego `apply_card` con `"replace"`.
- Después de aplicar una carta:
  - Si se agregó o fusionó un arma, o si el arma equipada ya no está en `Run.slots`: `player.equip(<nueva o slots[0]>, true)` y `player.refill_ammo()`.
  - Con la mejora `vida`: `lives = mini(lives + 1, Game.max_lives())`.
- El reroll resta 1 a `Run.rerolls_left` y vuelve a sortear.
- `_finish()` y `_exit_tree()` llaman `hide_cards()`.

- [ ] **Step 1: Escribir `tests/test_card_pick.gd`:**
```gdscript
func test_shows_three_buttons():   # instanciar card_pick, show_cards con 3 cartas falsas → existen Pick0, Pick1, Pick2
func test_hide_cards_releases_input(): # show_cards(...) luego hide_cards() → not Game.ui_open
```
- [ ] **Step 2: correr → FAIL. Step 3: implementar `card_pick.gd` y la integración. Step 4: correr → PASS.**
- [ ] **Step 5: Manual:** elegir el arma inicial; cartas tras cada oleada; reemplazar un arma con 2 armas; morir con las cartas abiertas → en el patio te mueves normal.
- [ ] **Step 6: Commit** — `git commit -m "Pantalla de cartas entre oleadas y elección de arma inicial"`

### Task 9: Módulos y habilidades (día 4) — fin del día = **línea de corte**

**Files:**
- Create: `scripts/omega/modules.gd`, `scripts/omega/abilities.gd`, `scripts/omega/ally_turret.gd`, `scenes/omega/ally_turret.tscn`, `tests/test_modules.gd`
- Modify: `scripts/enemies/sentinel.gd` (ralentizar), `scripts/omega/omega_run.gd` (crear los nodos, vida robada, estado de la habilidad en el HUD)

**Interfaces:**
- Consumes: `player.target_hit/dash_requested/ability_requested` (Task 2), `Run.module_stacks/perk_stacks/ability` (Tasks 3 y 7).
- Produces en `sentinel.gd` (y en los enemigos de la Task 10): `func slow(factor: float, duration: float) -> void`, `var _slow := 1.0`; el movimiento y la cuenta regresiva del disparo se multiplican por `_slow` mientras dura.
- Produces `modules.gd` (`extends Node`): `signal life_stolen`, `func setup(player: Node) -> void`, `static func lifesteal_due(kills: int, every := 15) -> bool`. Por cada `target_hit`:
  - congelar: `randf() < 0.25 * stacks` → `slow(0.5, 2.0)`;
  - si `killed` y hay `explosion`: efecto `res://scenes/fx/explosion.tscn` de tamaño 0.8 y `hit()` a cada nodo vivo del grupo `hazards` a ≤ 2.5 m (menos el muerto), con `Game.weapon_damage(player.weapon)`;
  - si `killed` y hay `robo_vida`: cuenta bajas y emite `life_stolen` cuando `lifesteal_due`.
- Produces `abilities.gd` (`extends Node`): `func setup(player: Node) -> void`, `func cooldown_left() -> float`, `func _use_ability() -> void` (lo llama `ability_requested`; las pruebas también), `func stop_all() -> void` (`Engine.time_scale = 1.0`; también en `_exit_tree`). Comportamiento:
  - dash: solo con `perk_stacks("dash") > 0`; `player.velocity = dir * 22 + Vector3.UP * 2`; 1.2 s de recarga; suena `Sfx.play("jet")`.
  - reflejo: `Engine.time_scale = 0.35` durante 3 s reales (timer con `ignore_time_scale`).
  - emp: libera el grupo `projectiles` y `slow(0.2, 1.5)` a los `hazards` a ≤ 15 m.
  - torreta: instancia `ally_turret.tscn` 2 m al frente; dura 12 s y cada 0.5 s le dispara con un rayo al `hazards` vivo más cercano a ≤ 25 m (daño 1.5).
  - Las recargas salen de `Cards.ABILITIES`.
- `omega_run`: crea `modules` y `abilities` al hacer `begin_run`. Con `life_stolen`: `lives = mini(lives + 1, Game.max_lives())`. El HUD añade `" · [C] %s %s"` (nombre de la habilidad, `"LISTA"` o `"%d s"`). `_finish()` llama `abilities.stop_all()`.

- [ ] **Step 1: Escribir `tests/test_modules.gd`:**
```gdscript
func test_lifesteal_due(): ok(M.lifesteal_due(15)); ok(not M.lifesteal_due(14)); ok(M.lifesteal_due(30))
func test_sentinel_slow():  # instanciar sentinel.tscn en el árbol, slow(0.5, 2.0) → eq(e._slow, 0.5)
func test_reflejo_sets_time_scale(): # Run.start("blaster"); Run.ability = "reflejo"; abilities._use_ability() → eq(Engine.time_scale, 0.35)
func test_stop_all_restores_time_scale(): # tras lo anterior, stop_all() → eq(Engine.time_scale, 1.0)
```
- [ ] **Step 2: correr → FAIL. Step 3: implementar. Step 4: correr → PASS.**
- [ ] **Step 5: Manual:** rebote y perforación se ven en los rayos; explosión al matar; congelar ralentiza; dash con Ctrl; Reflejo, EMP y torreta con C; salir con Reflejo activo → el patio va a velocidad normal.
- [ ] **Step 6: Commit** — `git commit -m "Módulos de disparo, dash y habilidades activas en Omega"`
- [ ] **Step 7: Línea de corte:** partida completa jugable de principio a fin; si hay atraso, desde aquí se recorta en el orden del spec.

### Task 10: Enemigos nuevos (día 5)

**Files:**
- Create: `scenes/enemies/swarm.tscn` + `scripts/enemies/swarm.gd`, `scenes/enemies/bastion.tscn` + `scripts/enemies/bastion.gd`, `scenes/enemies/sniper_enemy.tscn` + `scripts/enemies/sniper_enemy.gd`, `tests/test_enemies.gd`
- Modify: `scripts/omega/omega_run.gd` (`ENEMY_SCENES` con `swarm`, `bastion`, `sniper`)

**Interfaces:**
- Todos: `StaticBody3D` en el grupo `hazards`, `signal died(enemy: Node3D)`, `func hit(point: Vector3, damage := 1.0) -> void`, `func is_alive() -> bool`, `var points: int`, `var golden: bool`, `var max_hp: float`, `func slow(factor, duration)`. Los `.tscn` salen de copiar `scenes/enemies/sentinel.tscn` y cambiar el script, la escala y los colores.
- **Enjambre** (`extends StaticBody3D`): `max_hp 1.5`, velocidad 9, `points 50`. Vuela directo al pecho del jugador; a ≤ 1.3 m llama `player.take_hit(1, global_position)` y muere con explosión pequeña.
- **Bastión** (`extends "res://scripts/enemies/sentinel.gd"`): `max_hp 8`, velocidad 3, `points 250`, con malla de escudo al frente. En `hit(point, damage)`, si `(point - global_position).normalized().dot(-global_basis.z) > 0.35`, bloquea: suena `Sfx.play("deflect")`, sale el efecto de impacto y no recibe daño.
- **Francotirador** (`extends "res://scripts/enemies/sentinel.gd"`): radio de órbita 18–24, altura 6–9, `charge_time 2.2`, `shot_speed 45`, poder 2, `points 300`, `fire_min 3.5`, `fire_max 5.0`. Mientras carga muestra un láser visible hacia el jugador, como `Head/MuzzlePoint/Laser` de la torreta (`turret.gd:279`).

- [ ] **Step 1: Escribir `tests/test_enemies.gd`:**
```gdscript
func test_bastion_blocks_front():  # instanciar en el árbol, global_basis = Basis(); hit(global_position + Vector3(0,0,-1), 5) → health_ratio() == 1.0
func test_bastion_hurt_from_behind(): # hit(global_position + Vector3(0,0,1), 5) → health_ratio() < 1.0
func test_new_enemies_in_hazards(): # las 3 escenas instanciadas → is_in_group("hazards") y has_signal("died")
```
- [ ] **Step 2: correr → FAIL. Step 3: implementar. Step 4: correr → PASS.**
- [ ] **Step 5: Manual:** el sector 1 trae enjambres, el 2 bastiones (se rodean, o se usa rebote o explosión) y el 3 francotiradores (se ve el láser y se esquiva con dash).
- [ ] **Step 6: Commit** — `git commit -m "Enemigos nuevos de Omega: Enjambre, Bastión y Francotirador"`

### Task 11: Núcleos Ω y Laboratorio (día 6)

**Files:**
- Create: `scripts/omega/lab.gd` (datos), `scripts/omega/lab_ui.gd`, `tests/test_lab.gd`
- Modify: `scripts/autoload/game.gd` (`buy_lab`, `max_lives` en partida), `scripts/autoload/run.gd` (`start`), `scripts/omega/omega_run.gd` (consola del laboratorio y carta inicial)

**Interfaces:**
- Produces `lab.gd` `const LAB`:
  - `vida_inicial` {"Blindaje inicial", "+1 vida al empezar cada partida.", precios [15, 30]}
  - `reroll` {"Recalibrar cartas", "Puedes cambiar las cartas una vez por partida.", [20]}
  - `rareza` {"Señal amplificada", "Más probabilidad de cartas raras y épicas.", [20, 40]}
  - `carta_inicial` {"Kit de inicio", "Empiezas cada partida eligiendo una carta común.", [25]}
- Produces en `Game`: `func lab_price(id: String) -> int` (0 si ya está al máximo); `func buy_lab(id: String) -> bool`. Compra si `dev_mode` o `omega_cores >= precio`; resta, sube el nivel, guarda y emite `inventory_changed`.
- Cambios con `Run` activo: `max_lives()` = `3 + lab_level("vida_inicial") + Run.perk_stacks("vida")`; `Run.start` pone `rerolls_left = Game.lab_level("reroll")`.
- `lab_ui.gd`: un `CanvasLayer` hecho por código como `shop.gd`, con una fila por mejora, `"◈ Ω %d"` arriba y ESC/E para cerrar. Se abre con una consola instanciada en `omega_run._ready` en `Vector3(-3.6, 0, 9)`, prompt `"[E]  LABORATORIO OMEGA"`, pantalla `"LAB\nΩ %d"`; solo funciona en los estados READY y RESULTS.
- `omega_run`: después del arma inicial, si `lab_level("carta_inicial") > 0`, `show_cards("KIT DE INICIO", Run.draw_cards(rng, 3, "comun"))`.

- [ ] **Step 1: Escribir `tests/test_lab.gd`:**
```gdscript
func test_buy_needs_cores(): Game.omega_cores = 10; ok(not Game.buy_lab("vida_inicial"))
func test_buy_spends_cores(): Game.omega_cores = 50; ok(Game.buy_lab("vida_inicial")); eq(Game.omega_cores, 35); eq(Game.lab_level("vida_inicial"), 1)
func test_lab_max_level(): Game.omega_cores = 999; Game.buy_lab("reroll"); ok(not Game.buy_lab("reroll"))
func test_run_lives_with_lab(): Game.omega_lab = {"vida_inicial": 2}; Run.start("blaster"); Run.perks = {"vida": 1}; eq(Game.max_lives(), 6)
func test_run_rerolls_from_lab(): Game.omega_lab = {"reroll": 1}; Run.start("blaster"); eq(Run.rerolls_left, 1)
```
- [ ] **Step 2: correr → FAIL. Step 3: implementar. Step 4: correr → PASS.**
- [ ] **Step 5: Manual:** al morir se suman núcleos; el laboratorio compra y guarda; la siguiente partida empieza con +1 vida o reroll.
- [ ] **Step 6: Commit** — `git commit -m "Núcleos Ω y Laboratorio Omega"`

### Task 12: Fusiones (día 6)

**Files:**
- Modify: `scripts/autoload/game.gd` (`weapon_info`, y `magazine`/`fire_interval`/`reload_time`/`weapon_damage` leen de `weapon_info(id)` en vez de `WEAPONS[id]`), `scripts/omega/omega_run.gd` (modelo dorado al fusionar)
- Create: `tests/test_fusions.gd`

**Interfaces:**
- Consumes: `Cards.FUSIONS`, `Run.fusions` (Task 7); `player.weapon_models(id)` y el cohete en `_swing` (Task 2).
- Produces: `Game.weapon_info(id)` → con `Run.active` y `Run.fusions.has(id)`, devuelve una copia de `WEAPONS[id]` mezclada con los `stats` de la fusión, y `"name"` toma el nombre de la fusión. Si no, devuelve `WEAPONS[id]`.
- `omega_run`, después de aplicar una fusión: pone `material_override = preload("res://materials/gold.tres")` en las `MeshInstance3D` de `player.weapon_models(base)` cuyo nombre no empieza con `"Glow"` y no es `"Blade"`. Al terminar la partida, la escena se recarga al salir, así que no hace falta restaurarlo.

- [ ] **Step 1: Escribir `tests/test_fusions.gd`:**
```gdscript
func _fuse(fid): # Game.owned_weapons con las dos partes; Run.start(parte0); Run.add_weapon(parte1); subir ambas a 3; Run.apply_card(fusión)
func test_trituradora_stats(): _fuse("trituradora"); eq(Game.weapon_info("minigun")["pellets"], 3); eq(Game.weapon_info("minigun")["name"], "Trituradora")
func test_trituradora_damage(): _fuse("trituradora"); eq(snappedf(Game.weapon_damage("minigun"), 0.001), 0.825)
func test_rifle_riel_pierces(): _fuse("rifle_riel"); eq(Game.shot_mods("sniper")["pierce"], 2)
func test_espada_cohetes_flag(): _fuse("espada_cohetes"); ok(Game.weapon_info("sword").get("rocket_slash", false))
func test_fusion_gone_after_run(): _fuse("trituradora"); Run.end_run(); ok(not Game.weapon_info("minigun").has("pellets"))
```
- [ ] **Step 2: correr → FAIL. Step 3: implementar. Step 4: correr → PASS.**
- [ ] **Step 5: Manual (con `ARIADEV`):** llevar dos armas a nivel 3 → aparece FUSIÓN → el arma se pinta dorada, queda un espacio libre; la Trituradora dispara perdigones; el Rifle de riel perfora; cada tajo de la Espada de cohetes lanza un cohete.
- [ ] **Step 6: Commit** — `git commit -m "Fusiones de armas: Trituradora, Rifle de riel y Espada de cohetes"`

### Task 13: Balance, documentación y PR (día 7)

**Files:**
- Modify: `scripts/omega/waves.gd`, `scripts/omega/cards.gd` (solo números), `README.md` (sección "Simulación Omega" reescrita: roguelite, cartas, fusiones, laboratorio, teclas Ctrl/C), `CLAUDE.md` (Godot 4.7.2, comando `bash tools/run_tests.sh`, tabla de reparto, roadmap, bitácora v1.3)

- [ ] **Step 1: Jugar 3 partidas en Normal sin códigos.** Meta: con buenas cartas se gana en unos 15–20 min; el sector 1 casi siempre se pasa; nadie gana sin elegir cartas. Ajustar `hp_mult`, conteos y probabilidades.
- [ ] **Step 2: `bash tools/run_tests.sh`** → todo PASS (si se ajustaron valores fijados en pruebas, actualizar esas pruebas en el mismo commit).
- [ ] **Step 3: Actualizar README y CLAUDE.md.**
- [ ] **Step 4: Commit** — `git commit -m "Balance de Omega roguelite y documentación v1.3"`
- [ ] **Step 5: Push y PR a `main` (preguntar a Ángel antes):** `gh pr create --base main --title "Omega roguelite (v1.3)"`, con un cuerpo que explique qué cambia, cómo probarlo y los códigos `ARIADEV`/`INMORTAL`.
