# Omega: extras para la feria — Plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Agregar a Omega modo feria, elementos por color, cartas malditas, sinergias de módulos, enemigos élite y ARIA reactiva.

**Architecture:** Igual que la v1.3: datos en `scripts/omega/*.gd`, lo elegido en la partida en `Run`, multiplicadores en las funciones de `Game` mientras `Run.active`, y efectos al pegar en nodos que escuchan `player.target_hit` (como `modules.gd`). El modo feria es un estado en memoria de `Game` que no se escribe en disco salvo las opciones.

**Tech Stack:** Godot 4.7.2, GDScript, pruebas con `bash tools/run_tests.sh`.

**Spec:** `docs/superpowers/specs/2026-11-30-omega-extras-design.md`

## Global Constraints
- Godot 4.7.2; GDScript; comentarios y textos en español.
- `player.gd`, `hud.gd`, `room.gd` y las escenas de Oziel no se tocan (excepción: una línea de texto en `scripts/ui/shop.gd`).
- Lo que se guarda va en `game.gd`; en modo feria solo se escribe la sección `[opciones]`.
- Cada tarea termina con `bash tools/run_tests.sh` → `TODO EN VERDE` y un commit en `angel/omega-roguelite`.
- Probabilidades del spec: malditas 20 % (desde 3 oleadas superadas), élites 15 % + 5 % por sector extra (desde el sector 2), elementos 25 % por impacto.

## Review Focus
1. Cerrar la ventana o salir al menú durante el modo feria no debe escribir progreso en el disco. → Task 1 `test_exhibition_never_writes_progress`.
2. Volver al menú desde el modo feria sin partida real guardada deja una partida nueva limpia (sin "Continuar"). → Task 1 `test_end_exhibition_without_save_is_fresh`.
3. "Gatillo sangriento" nunca se ofrece si te dejaría en 0 vidas máximas. → Task 3 `test_gatillo_not_offered_at_one_life`.
4. Un enemigo que muere por quemadura o rayo emite `died` una sola vez (la oleada no se cuenta doble). → Task 2 `test_burn_kills_once`.
5. El élite Explosivo solo hace daño si el jugador está a ≤ 3 m. → Task 5 `test_explosive_elite_hurts_only_near`.

---

### Task 1: Modo feria

**Files:**
- Modify: `scripts/autoload/game.gd` (estado de partida nueva en `new_game`, `save_game`, `_notification`, `go_to_menu`), `scripts/menu.gd` (botón), `scripts/omega/omega_run.gd` (`start_run`)
- Test: `tests/test_exhibition.gd`

**Interfaces:**
- Produces en `Game`: `var exhibition := false`; `func reset_to_defaults() -> void` (lo que hoy reinicia `new_game()` sin guardar ni cambiar de escena; `new_game()` pasa a llamarla); `func apply_exhibition_preset() -> void` (pone el preset del spec SIN tocar `omega_best_wave` ni `secret_seen` si `exhibition` ya era true); `func start_exhibition() -> void` (`exhibition = true`, `reset_to_defaults()`, preset completo, `go_to(HUB_SCENE)`); `func end_exhibition() -> void` (`exhibition = false`, `reset_to_defaults()`, `load_game()`); `save_game()` con `exhibition` solo escribe `[opciones]` (carga el cfg existente, cambia esa sección y lo guarda).
- Preset (valores exactos): `intro_done = true`, `passed`/`rooms_seen` = las 3 salas, `graduated = true`, `graduation_seen = true`, `secret_announced = false`, `omega_cleared = false`, `omega_runs_won = 0`, `owned_weapons` = las 7 en nivel 1, `equipped_weapon = "blaster"`, `upgrades = {}`, `owned_colors` = los 6, `gun_color = "cian"`, `credits = 0`, `xp = xp_for_level(10)`, `omega_cores = 60`, `omega_lab = {}`, `dev_mode = false`. En el arranque (`start_exhibition`): `omega_best_wave = 0`, `secret_seen = false`.
- `go_to_menu()` llama `end_exhibition()` si `exhibition`. `omega_run.start_run()`: si `Game.exhibition`, llama `Game.apply_exhibition_preset()` antes de mostrar las cartas (cada visitante empieza limpio).
- Botón en `menu.gd`: `"MODO FERIA · OMEGA"`, debajo de "PRÁCTICA LIBRE", conectado a `Game.start_exhibition` (mismo patrón que `btn_practice`).

- [ ] **Step 1: Escribir `tests/test_exhibition.gd`:**
```gdscript
func test_preset_opens_omega():  # Game.exhibition = true; Game.apply_exhibition_preset()
	ok(Game.secret_unlocked()); eq(Game.owned_weapon_list().size(), 7); eq(Game.omega_cores, 60); eq(Game.level(), 10)
func test_exhibition_never_writes_progress():
	Game.credits = 123; Game.save_game()          # partida "real" en disco
	Game.exhibition = true; Game.apply_exhibition_preset(); Game.omega_cores = 999; Game.save_game(); Game._notification(NOTIFICATION_WM_CLOSE_REQUEST)
	Game.end_exhibition(); eq(Game.credits, 123); eq(Game.omega_cores, 0); ok(not Game.exhibition)
func test_options_still_saved_in_exhibition():
	Game.exhibition = true; Game.music_volume = 0.33; Game.save_game(); Game.end_exhibition()
	ok(is_equal_approx(Game.music_volume, 0.33))
func test_end_exhibition_without_save_is_fresh():
	DirAccess.remove_absolute(Game.SAVE_PATH); Game.exhibition = true; Game.apply_exhibition_preset(); Game.end_exhibition()
	ok(not Game.has_save()); ok(not Game.graduated)
func test_preset_keeps_best_wave_of_the_day():
	Game.exhibition = true; Game.apply_exhibition_preset(); Game.omega_best_wave = 7; Game.secret_seen = true
	Game.omega_cores = 3; Game.apply_exhibition_preset()
	eq(Game.omega_best_wave, 7); ok(Game.secret_seen); eq(Game.omega_cores, 60)
func test_console_resets_visitor():   # omega_run con Game.exhibition, omega_lab = {"reroll": 1}; arena.start_run() → eq(Game.omega_lab, {})
```
  (`reset_game()` de `test_case.gd` también pone `Game.exhibition = false` si existe la propiedad.)
- [ ] **Step 2: `bash tools/run_tests.sh`** → FAIL. **Step 3: implementar.** **Step 4:** correr → PASS.
- [ ] **Step 5: Commit** — `git commit -m "Modo feria: partida de exhibición que empieza en Omega y no guarda progreso"`

### Task 2: Elementos según el color del arma

**Files:**
- Create: `scripts/omega/elements.gd`
- Modify: `scripts/enemies/sentinel.gd` (estados), `scripts/enemies/swarm.gd` (llamar al tick de estados), `scripts/omega/omega_run.gd` (crear el nodo, elegir elemento, oro, HUD), `scripts/ui/shop.gd:328` (texto de COLORES)
- Test: `tests/test_elements.gd`

**Interfaces:**
- Produces en `sentinel.gd` (los heredan Bastión, Francotirador y Enjambre): `func burn(dps: float, duration: float) -> void`, `func expose(mult: float, duration: float) -> void` (`hit()` multiplica el daño por el factor mientras dura), `func knockback(direction: Vector3, force: float) -> void` (desplaza `global_position` de inmediato, `force` en metros), `func interrupt() -> void` (`_state = "cool"`, `_t = randf_range(fire_min, fire_max)`), `func flash(color: Color) -> void` (destello del ojo 0.3 s), `func _tick_status(delta: float) -> void` (quemadura y expiración; lo llaman `sentinel._process` y `swarm._process`), `func _take_damage(amount: float) -> void` (resta vida y llama `_die()` una sola vez; `hit()` y la quemadura la usan).
- Produces `scripts/omega/elements.gd` (`extends Node`): `const ELEMENTS := {"cian": {"name": "Hielo", ...}, "rojo": {"name": "Fuego"}, "magenta": {"name": "Rayo"}, "verde": {"name": "Corrosión"}, "blanco": {"name": "Pulso"}, "oro": {"name": "Codicia"}}` con `desc` (texto de la tabla del spec) y `color`; `static func element_for(color_id: String) -> Dictionary`; `var proc_chance := 0.25`; `func setup(player: Node) -> void`; `func _on_target_hit(collider: Object, point: Vector3, killed: bool) -> void`. Efectos con los números del spec: hielo `slow(0.5, 2.0)`; fuego `burn(0.3 * daño_arma, 3.0)`; rayo `hit()` al `hazards` vivo más cercano ≤ 6 m con 50 % del daño (sin volver a emitir `target_hit`); corrosión `expose(1.3, 3.0)`; pulso `knockback(dirección desde el jugador, 3.0)` + `interrupt()`; oro nada por impacto. Siempre `flash(color)` cuando el efecto ocurre.
- `omega_run`: crea `elements` como `modules`; tras elegir arma inicial, si `Game.owned_colors.size() > 1`, muestra `"ELIGE TU ELEMENTO"` con una carta `type "element"` (`target` = id del color, `name`/`desc` de `ELEMENTS`) por color comprado; al elegir, `Game.equip_color(target)` y luego la cuenta regresiva (antes del Kit de inicio si lo hay). Con `Game.gun_color == "oro"`, los puntos por baja ×1.5. El HUD agrega `"ELEMENTO %s"`.
- `shop.gd`: descripción de cada color = `"Color de la energía de todas tus armas.  En Omega: %s — %s" % [nombre, desc]`.

- [ ] **Step 1: Escribir `tests/test_elements.gd`** (elements con `proc_chance = 1.0`; enemigos de `sentinel.tscn` en el árbol; sin jugador en la escena el enemigo no se mueve):
```gdscript
func test_fire_burns_over_time():     # gun_color "rojo"; _on_target_hit(e, pos, false); esperar 1.1 s → health_ratio() < 1.0
func test_burn_kills_once():          # e.max_hp bajo; burn(100, 1); contar died → 1
func test_corrosion_amplifies():      # expose(1.3, 3); hit(p, 1.0) → vida perdida 1.3
func test_lightning_jumps_to_nearest(): # dos enemigos a 3 m; "magenta" → el segundo pierde vida; uno a 10 m no
func test_pulse_pushes_and_interrupts(): # "blanco"; e._state = "charge" → tras el golpe _state == "cool" y se alejó ≥ 2.9 m
func test_gold_gives_more_points():   # omega_run con gun_color "oro": matar un centinela → score == 150 × oleada global (sin oro 100 ×)
func test_element_pick_after_weapon(): # owned_colors con 2 colores → tras elegir arma, card_pick.current[0].type == "element"; elegir rojo → Game.gun_color == "rojo"
```
- [ ] **Step 2:** correr → FAIL. **Step 3: implementar.** **Step 4:** correr → PASS.
- [ ] **Step 5: Commit** — `git commit -m "Elementos según el color del arma en Omega"`

### Task 3: Cartas malditas

**Files:**
- Modify: `scripts/omega/cards.gd`, `scripts/autoload/run.gd`, `scripts/autoload/game.gd` (`weapon_damage`, `fire_interval`, `reload_time`, `max_lives`, `speed_multiplier`), `scripts/omega/omega_run.gd`, `scripts/ui/card_pick.gd` (color y nombre del tipo)
- Test: `tests/test_curses.gd`

**Interfaces:**
- Produces en `cards.gd`: `const CURSES := {"gatillo": {...}, "sobrecarga": {...}, "cristal": {...}, "adrenalina": {...}, "pacto": {...}}` (nombre y desc de la tabla del spec), `const CURSE_CHANCE := 0.2`, `const CURSES_AFTER_WAVES := 3`.
- Produces en `Run`: `var curses := {}`, `func has_curse(id: String) -> bool`; `draw_cards(rng, count := 3, only_rarity := "", allow_new_weapons := true, allow_curses := false)`: si `allow_curses` y `rng.randf() < CURSE_CHANCE` y hay malditas disponibles (no tomadas; `gatillo` solo si `Game.max_lives() > 1`), la **última** carta se reemplaza por una maldita al azar (`type "cursed"`, `rarity "maldita"`, id `"cursed:<id>"`). `apply_card` con `"cursed"` → `curses[target] = true`.
- `Game` con `Run.active`: daño ×1.4 (`gatillo`) y ×1.6 (`cristal`); `fire_interval` ÷1.3 (`sobrecarga`); `reload_time` ×1.5 (`sobrecarga`); `max_lives` −1 (`gatillo`); `speed_multiplier` ×1.25 (`adrenalina`).
- `omega_run`: `allow_curses = waves_cleared >= Cards.CURSES_AFTER_WAVES`; daño recibido ×2 con `cristal` (99 sigue siendo 99); vida de enemigos ×1.2 (`adrenalina`) y ×1.25 (`pacto`), también jefes; Núcleos ×2 en `_pay_rewards` con `pacto`; al tomar `gatillo`, `lives = mini(lives, Game.max_lives())`.
- `card_pick.gd`: `"cursed"` → `"MALDITA"`, borde `Color(0.75, 0.1, 0.15)`.

- [ ] **Step 1: Escribir `tests/test_curses.gd`:**
```gdscript
func test_no_curses_unless_allowed():   # 200 semillas, allow_curses false → ningún type "cursed"
func test_curses_appear_sometimes():    # 200 semillas, allow_curses true → entre 10 % y 35 % de sorteos traen una; nunca dos
func test_gatillo_not_offered_at_one_life(): # Run._available_curses(1) no contiene "gatillo"; Run._available_curses(3) sí
func test_curse_multipliers():          # apply "cursed:gatillo" → weapon_damage(blaster) == 1.4, max_lives == 2
func test_sobrecarga():                 # fire_interval(blaster) ≈ 0.16 / 1.3 ; reload_time(blaster) ≈ 1.5 × 1.5
func test_cristal_doubles_damage_taken(): # omega_run, lives 3, curses cristal, _on_player_hurt(1) → lives 1
func test_pacto_doubles_cores():        # omega_run waves_cleared 4, curses pacto, _finish → omega_cores 8
```
  Firma extra en `Run`: `func _available_curses(max_lives: int) -> Array[String]` (malditas no tomadas; sin `"gatillo"` si `max_lives <= 1`); `draw_cards` la llama con `Game.max_lives()`.
### Task 4: Sinergias de módulos

**Files:**
- Modify: `scripts/omega/cards.gd`, `scripts/autoload/run.gd`, `scripts/autoload/game.gd` (`shot_mods`), `scripts/omega/modules.gd`, `scripts/ui/card_pick.gd`
- Test: `tests/test_synergies.gd`

**Interfaces:**
- Produces en `cards.gd`: `const SYNERGIES := {"lanza": {"name": "Lanza", "parts": ["rebote", "perforacion"], ...}, "tormenta": {"name": "Tormenta de hielo", "parts": ["explosion", "congelar"]}, "cosecha": {"name": "Cosecha", "parts": ["robo_vida", "explosion"]}}` con `desc` del spec.
- Produces en `Run`: `var synergies := {}`, `func has_synergy(id: String) -> bool`, `func available_synergies() -> Array[String]` (ambos módulos ≥ 1 y no tomada). En `draw_cards` sin `only_rarity`: primero fusión (si hay), luego sinergia (si hay), y después el resto. `apply_card` `"synergy"` → `synergies[target] = true`.
- `Game.shot_mods`: `lanza` suma +1 a `pierce` y +1 a `bounce`.
- `modules.gd`: con `tormenta`, cada enemigo alcanzado por la explosión recibe `slow(0.5, 2.0)`; con `cosecha`, `lifesteal_due(_kills, 8)` en vez de 15.
- `card_pick.gd`: `"synergy"` → `"SINERGIA"`, borde `Color(0.2, 0.9, 0.8)`.

- [ ] **Step 1: Escribir `tests/test_synergies.gd`:**
```gdscript
func test_synergy_needs_both_modules():  # solo rebote → available_synergies() == []; rebote+perforacion → ["lanza"]
func test_synergy_card_comes_first():    # draw_cards(rng)[0].id == "synergy:lanza"
func test_fusion_before_synergy():       # fusión y sinergia disponibles → [0] fusión, [1] sinergia
func test_lanza_adds_pierce_and_bounce(): # módulos 1/1 + lanza → shot_mods == {"pierce": 2, "bounce": 2}
func test_tormenta_freezes_explosion_victims(): # modules con explosion+congelar+tormenta; vecino es centinela → _slow < 1.0
func test_cosecha_every_8_kills():       # robo_vida+explosion+cosecha: 16 bajas → 2 vidas
```
- [ ] **Step 2:** correr → FAIL. **Step 3: implementar.** **Step 4:** correr → PASS.
- [ ] **Step 5: Commit** — `git commit -m "Sinergias de módulos en Omega"`

### Task 5: Enemigos élite

**Files:**
- Create: `scripts/omega/elites.gd`
- Modify: `scripts/omega/omega_run.gd` (`_spawn_enemy`, explosión del Explosivo)
- Test: `tests/test_elites.gd`

**Interfaces:**
- Produces `scripts/omega/elites.gd` (`extends RefCounted`, estáticos): `const PREFIXES := {"blindado": {"name": "BLINDADO", "color": Color(0.6, 0.65, 0.75)}, "veloz": {"name": "VELOZ", "color": Color(0.2, 0.9, 1.0)}, "explosivo": {"name": "EXPLOSIVO", "color": Color(1.0, 0.5, 0.1)}}`; `static func chance(sector: int) -> float` (0 en sector 1; 0.15 en 2; +0.05 por sector extra); `static func roll(rng: RandomNumberGenerator, sector: int) -> String` (`""` o un prefijo); `static func apply(enemy: Node3D, prefix: String) -> void` (antes de `add_child`: blindado `max_hp ×2` y `scale ×1.2`; veloz `speed ×1.6`, `fire_min`/`fire_max ×0.7`; todos `points ×2` y `set_meta("elite", prefix)`); `static func decorate(enemy: Node3D) -> void` (después de `add_child`: `Label3D` hijo con el nombre, `billboard = BILLBOARD_FIXED_Y`, 1.4 m arriba; `flash` permanente no: ojo del color con `enemy._eye_mat.emission`).
- `omega_run._spawn_enemy` (todos los tipos; los jefes no pasan por aquí): `prefix = Elites.roll(rng, sector)`; con prefijo, `apply` → `add_child` → `decorate`; si es `"explosivo"`, al morir: efecto de explosión tamaño 1.0 y `player.take_hit(1, pos)` si el jugador está a ≤ 3 m. Guarda `var _elite_seen := false` (lo usa la Task 6 para ARIA).

- [ ] **Step 1: Escribir `tests/test_elites.gd`:**
```gdscript
func test_no_elites_in_sector_1():      # chance(1) == 0.0; chance(2) == 0.15; chance(4) ≈ 0.25
func test_blindado_doubles_hp():         # sentinel con max_hp 3 → apply blindado → max_hp 6, points 200
func test_veloz_is_faster():             # speed 4.5 → 7.2; fire_min 2.0 → 1.4
func test_decorate_adds_billboard_label(): # Label3D hijo con texto "BLINDADO" y billboard FIXED_Y
func test_explosive_elite_hurts_only_near(): # omega_run: élite explosivo a 2 m del jugador muere → hurt 1; otro a 6 m → 0
```
- [ ] **Step 2:** correr → FAIL. **Step 3: implementar.** **Step 4:** correr → PASS.
- [ ] **Step 5: Commit** — `git commit -m "Enemigos élite en Omega: Blindado, Veloz y Explosivo"`

### Task 6: ARIA reactiva

**Files:**
- Create: `scripts/omega/aria_lines.gd`
- Modify: `scripts/omega/omega_run.gd`
- Test: `tests/test_aria.gd`

**Interfaces:**
- Produces `scripts/omega/aria_lines.gd` (`extends RefCounted`): `const LINES := {"fusion": ..., "synergy": ..., "cursed": ..., "elite": ..., "last_life": ..., "record": ..., "death_fast": ..., "death_boss": ..., "death_record": ...}` (una línea corta en español cada una, voz de ARIA).
- Produces en `omega_run`: `var _said := {}` (se vacía en `begin_run`); `func _aria(event: String) -> bool` (dice `LINES[event]` con `Dialogue.say([..], false)` solo la primera vez por partida; devuelve si habló). Disparadores: `_apply_card` (`fusion`, `synergy`, `cursed`), primer élite en `_spawn_enemy` (`elite`, cuando `_elite_seen` pasa a true), `_on_player_hurt` cuando quedan exactamente 1 vida (`last_life`), `_wave_cleared` cuando la oleada global supera la mejor guardada al empezar la partida (`record`). Al morir, la línea final es: `death_record` si hubo récord; si no, `death_boss` si murió en oleada de jefe; si no, `death_fast` si la oleada global ≤ 2; si no, la línea genérica actual.

- [ ] **Step 1: Escribir `tests/test_aria.gd`:**
```gdscript
func test_event_said_once_per_run():   # contar Dialogue.line_started: _aria("elite") dos veces → 1 línea; begin_run de nuevo → vuelve a poder
func test_last_life_line():            # lives 2, _on_player_hurt(1) → _said.has("last_life")
func test_death_line_fast():           # morir en sector 1 oleada 1 → _death_line() == LINES["death_fast"]
func test_death_line_boss():           # _plan.boss true → LINES["death_boss"]
func test_record_line():               # omega_best_wave 1 al empezar; superar oleada 2 → _said.has("record")
```
  Firma extra: `func _death_line() -> String`.
- [ ] **Step 2:** correr → FAIL. **Step 3: implementar.** **Step 4:** correr → PASS.
- [ ] **Step 5: Commit** — `git commit -m "ARIA reacciona a lo que pasa en la partida de Omega"`

### Task 7: Documentación, uids y revisión
- [ ] Abrir el proyecto con `--import` en el repo y subir los `.uid` nuevos.
- [ ] README: modo feria (cómo usarlo en la feria), tabla de elementos, malditas, sinergias, élites. CLAUDE.md: bitácora y tabla de scripts.
- [ ] `bash tools/run_tests.sh` → `TODO EN VERDE`; commit `"Documentación de los extras de Omega para la feria"`.
