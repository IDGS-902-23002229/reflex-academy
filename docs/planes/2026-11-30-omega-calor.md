# Omega: trajes, Calor y zona — Plan de implementación

**Goal:** Trajes con pasiva, niveles de Calor y la oleada "Defender la zona" en Omega.
**Spec:** `docs/diseno/2026-11-30-omega-calor-design.md`
**Global:** Godot 4.7.2; textos en español; lo que se guarda en `game.gd`; cada tarea con sus pruebas
(`bash tools/run_tests.sh` → `TODO EN VERDE`) y commit en `angel/omega-calor` (solo autor Ulfbrunn).

## Review Focus
1. Partidas guardadas sin `[omega] heat` cargan Calor 0 y máximo 0. → Task 2 `test_old_save_heat_defaults`.
2. El flujo de inicio sin trajes extra ni Calor desbloqueado sigue igual que antes. → Task 1/2 (las pruebas viejas de flujo siguen en verde).
3. En una oleada de zona, matar a todos no termina la oleada. → Task 3 `test_zone_wave_needs_zone`.
4. Salir del círculo no suma tiempo. → Task 3 `test_zone_progress_only_inside`.
5. Varios pasos antes de la partida (traje Leyenda + Kit de inicio) no se pisan. → Task 1 `test_leyenda_and_kit_chain`.

### Task 1: Trajes con pasiva
- Create `scripts/omega/suits.gd`: `const PASSIVES := {skin_id: {"desc": String, ...}}` con `rerolls` (neon 1), `damage` (carmesi 1.1), `enemy_charge` (sombra 1.15), `perk` (ligero "dash", saltador "jetpack", vanguardia "vida"), `rare_pick` (leyenda true); `static func passive(id) -> Dictionary`.
- `Run`: `var suit := ""`; `func apply_suit(id: String) -> void` (suma rerolls, agrega la perk con `apply_card`, guarda `suit`); `Game.weapon_damage` ×`damage` del traje con `Run.active`.
- `omega_run`: flujo arma → elemento (si >1 color) → traje (si >1 traje; `Game.equip_skin`) → `begin_run`. En `begin_run`, `Run.apply_suit(Game.equipped_skin)` antes de calcular vidas. Pasos previos a la cuenta regresiva como cola `_prestart: Array` de `{"title", "rarity"}` (Kit de inicio "comun", Leyenda "rara"). Sombra: `charge_time ×1.15` al crear enemigos y jefes.
- `shop.gd`: descripción de cada traje + `"  En Omega: <desc>"`. Modo feria: preset con los 8 trajes.
- Pruebas `tests/test_suits.gd`: carmesí daño 1.1; ligero dash; saltador jetpack 1; vanguardia vidas 4; neón rerolls 1; sombra charge_time ≈ 0.9×1.15; flujo con 2 trajes muestra cartas de traje; `test_leyenda_and_kit_chain` (Leyenda + Kit → dos pantallas y luego empieza); feria con 8 trajes.

### Task 2: Niveles de Calor
- Create `scripts/omega/heat.gd`: `const MAX := 5`, `const LEVELS := [...]` (5 textos), estáticos `enemy_hp_mult(h)`, `fire_mult(h)`, `boss_heals(h)`, `elites_from_sector(h)`, `extra_enemies(h)`, `cores_mult(h)`.
- `Game`: `omega_heat`, `omega_heat_won` en `[omega]` (`heat`, `heat_won`), `func max_heat() -> int`; preset de feria 0/0.
- `Run`: `var heat := 0` (se fija en `begin_run` desde `Game.omega_heat`, acotado a `max_heat()`).
- `Elites.chance(sector, from_sector := 2)`.
- `omega_run`: paso "ELIGE EL CALOR" después del traje si `max_heat() > 0`; aplica vida, cadencia (`fire_min/fire_max ×fire_mult`), sin vida por jefe, élites desde el sector 1, enemigos extra, núcleos ×mult; `_victory` sube `omega_heat_won`; HUD y resultados muestran el Calor.
- Pruebas `tests/test_heat.gd`: max_heat; guardado y `test_old_save_heat_defaults`; valores de `heat.gd`; jefe sin vida en Calor 3; victoria en Calor 2 → heat_won 2; vida ×1.15; cadencia ×0.85; élites sector 1; enemigos extra; núcleos ×1.5 en Calor 2; pantalla de Calor con 2 opciones tras la primera victoria.

### Task 3: Defender la zona
- `waves.gd`: `wave_plan` agrega `"objective"`: `"zona"` en la oleada 3 de cualquier sector, `""` en las demás.
- Create `scripts/omega/zone.gd` (`extends Node3D`, grupo `objective`): `const RADIUS := 4.0`, `const SECONDS := 25.0`, `var progress := 0.0`, `func contains(pos: Vector3) -> bool`, `func tick(delta: float, player_pos: Vector3) -> void`, `func done() -> bool`; anillo turquesa que pulsa.
- `omega_run`: en oleada de zona crea la zona (a 6 m del centro, ángulo al azar), mantiene ≥4 enemigos, no termina por bajas; al `done()` borra enemigos y llama `_wave_cleared`; `_rare_next` hace que el siguiente sorteo sea `only_rarity "rara"` (si sale vacío, normal). HUD "DEFIENDE LA ZONA %d/25 s"; ARIA evento `"zone"`; radar dibuja el grupo `objective` en turquesa.
- La ayuda `_clear_wave` de `tests/test_omega_run.gd` completa la zona si existe.
- Pruebas `tests/test_zone.gd`: objetivo en oleada 3; `test_zone_progress_only_inside`; `test_zone_wave_needs_zone`; zona completa → oleada superada y siguiente sorteo raro; enemigos siguen llegando; radar muestra la zona.

### Task 4: Docs y revisión
README (trajes, Calor, zona), CLAUDE.md (bitácora), `.uid` nuevos, suite en verde, revisión de la rama.
