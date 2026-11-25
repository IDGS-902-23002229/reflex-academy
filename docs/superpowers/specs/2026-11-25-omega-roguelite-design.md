# Omega Roguelite — diseño y plan (Reflex Academy v1.3)

## Contexto
Hoy la **Simulación Omega** (`scenes/rooms/secret_arena.tscn`, `scripts/secret_arena.gd`) es supervivencia
infinita: rondas de centinelas, jefe Centinela Prime cada 5, y solo se abre con TODO el equipo al máximo
(125,600 ◈). Ángel quiere proponer un **juego más completo**: convertir Omega en un **roguelite de disparos
por oleadas** (estilo Hades / Dead Cells): cada partida empieza débil, te haces fuerte eligiendo cartas
entre oleadas, puedes ganar la partida, y al morir conservas un pequeño progreso permanente.
**Fecha: jugable en 1 semana** (presentación).

## Objetivos
- Entre oleadas eliges 1 de 3 cartas que cambian cómo juegas.
- La partida se puede **ganar** (vencer al jefe final) y luego seguir en modo infinito.
- Progreso permanente (Núcleos Ω + Laboratorio) conectado con la armería del patio.
- Presentable ante el grupo en una semana.

## No objetivos (fase 2)
- Ambiente distinto por sector, elegir camino entre portales, tienda dentro de la partida, pactos de dificultad.
- Guardar una partida a medias (salir = perder la partida).
- Mapas al azar: la plataforma es la misma.

## Anti-objetivos
- Cartas irrelevantes (+3 % de daño sin cambiar cómo juegas).
- Romper el patio, las 3 salas o la armería.
- Que Oziel y Ángel se pisen en `player.gd` / `player.tscn` / `hud.gd`.
- Llegar al día de la presentación sin nada jugable (por eso hay línea de corte, abajo).

## Restricciones
- Godot **4.7.2**, GDScript, textos en español, audio de síntesis propia.
- Regla de oro (`CLAUDE.md`): lo que se guarda va en `game.gd` (guardado/carga + señal).
- Preferir escenas nuevas. En `player.gd` solo **ganchos mínimos** en un PR aparte que Oziel revisa primero.

## Enfoques considerados
| Enfoque | Trade-off | |
|---|---|---|
| **A. Singleton `Run` + escena nueva** | Toca poco lo existente; requiere ganchos pequeños en `player.gd`. | **Elegido** |
| B. Todo en `secret_arena.gd` | Rápido al inicio; el script crece sin control y las cartas de estadísticas necesitan trucos. | Descartado |
| C. Cartas como recursos `.tres` + componentes | Lo más flexible, mucha arquitectura inicial para 1 semana. | Migración futura posible |

**Por qué A:** el jugador ya pide sus estadísticas a `Game` (`weapon_damage`, `magazine`, `fire_interval`,
`reload_time`, `max_lives`, `air_jumps`, `jet_multiplier`, `speed_multiplier`, `owned_weapon_list`,
`owns_weapon` en `scripts/autoload/game.gd:332-542`) y las relee con `inventory_changed`
(`player.gd:264 refresh_loadout`). Si esas funciones consultan `Run` durante una partida, las cartas de
armas y del agente funcionan sin tocar el jugador.

## Diseño decidido (Ángel)
1. **Desde cero:** 1 arma inicial a nivel 1, elegida entre las compradas. Las mejoras globales y los niveles
   de arma de la armería **no cuentan** en la partida. Al morir se pierde todo lo de la partida.
2. **Cartas** (3, eliges 1, tras cada oleada), cuatro tipos: **Armas** (nueva o +nivel; máx. 2 armas),
   **Módulos de disparo** (rebote, perforación, explosión al matar, congelar, robo de vida),
   **Mejoras del agente** (+1 vida máx., velocidad, impulso de jetpack, dash),
   **Habilidad activa** (1 espacio: Reflejo = cámara lenta, granada EMP, torreta aliada).
   Rareza común / rara / épica.
3. **Estructura:** 3 sectores × 4 oleadas + jefe por sector; jefe final **Centinela Prime** → **victoria**;
   luego **modo infinito**.
4. **Armas en el sorteo:** blaster, rifle, francotirador, escopeta siempre; bazuca, minigun, espada solo si
   se compraron.
5. **Entran en v1:** 3 enemigos nuevos (Enjambre, Bastión, Francotirador), **Núcleos Ω + Laboratorio Omega**
   (+1 vida inicial, reroll, más rareza, carta inicial), **Omega se abre al graduarse**.
6. **Fusiones de armas (v1: 3):** si cumples la condición (ambas armas de la partida en nivel 3+), aparece
   una carta épica **FUSIÓN** que une las dos en una sola arma (modelo de la base pintado de dorado) y
   **libera un espacio**. Si no hay fusión posible, la carta de arma nueva sigue permitiendo reemplazar.
   - **Trituradora** (minigun + escopeta): minigun con 3 perdigones — solo datos.
   - **Rifle de riel** (francotirador + rifle): automático y perfora — datos + módulo de perforación.
   - **Espada de cohetes** (espada + bazuca): cada tajo lanza un cohete corto — reusa `rocket.tscn` en `_swing`.
   - Fase 2: Minigun de sierras (discos giratorios que rebotan; proyectil nuevo).
   Las fusiones viven como datos en `scripts/omega/cards.gd` mezclando los parámetros de `Game.WEAPONS`
   (`pellets`, `auto`, `projectile`, `radius`, `spinup`, `melee`); `Game.WEAPONS` no cambia.
7. **`player.gd`:** solo ganchos mínimos (señales al impactar/matar, entrada de dash y habilidad) en PR
   aparte para Oziel; la lógica vive en archivos nuevos.

## Decisiones mías (revisar al leer)
- **Modo infinito** = sector 4+ dentro de `omega_run.gd`: la partida, las cartas y los núcleos continúan;
  morir después de ganar cuenta como victoria para las recompensas. `Run.active` sigue encendido.
- **Partidas existentes:** `omega_cleared` y `secret_best_round` se conservan; se agregan `omega_runs_won`
  y `omega_best_wave`. Ganar la primera partida da el final de historia y su bono aunque ya tuvieras
  `omega_cleared` (el bono no se repite). Al moverse el desbloqueo a la graduación, el anuncio de ARIA
  (`hub.gd:126`, `hub.gd:346`) sale una vez a quien ya se graduó y no lo había visto; se reescriben sus
  líneas ("tu equipo está al máximo" → "te graduaste").
- **Vidas:** 3 base + Laboratorio; +1 vida al superar cada sector (no cada oleada).
- **Tope de 2 armas:** si ya tienes 2, la carta de arma nueva te deja **reemplazar** una.
- **Trajes:** sus bonos de velocidad/salto sí cuentan (son estilo y no rompen el balance).
- **Teclas:** Ctrl = dash, C = habilidad (Q, E, F, G, V ocupadas).
- **Cantidad v1:** ~16 cartas (4 armas+nivel, 5 módulos, 4 agente, 3 habilidades).
- **Recompensas:** Núcleos = oleadas superadas + 5 por jefe (+10 por ganar); ◈ = puntos / 4.

## Lo que queda al constructor
Números exactos (daño, probabilidades, vida por sector), afinados jugando; diseño visual de la pantalla de
cartas (3 tarjetas centradas, como la armería); si `omega_run.tscn` parte de copiar `secret_arena.tscn`.

## Plan por días (1 semana) — rama `angel/omega-roguelite`
| Día | Entrega | Archivos |
|---|---|---|
| 1 | Diseño en `docs/superpowers/specs/2026-11-25-omega-roguelite-design.md`; autoload `Run`; `game.gd` consulta `Run`; desbloqueo al graduarse; `vm_rig.gd.uid` | `scripts/autoload/run.gd`, `game.gd`, `project.godot`, `portal.gd`, `hub.gd` |
| 2 | Escena `omega_run` con 3 sectores × 4 oleadas + jefes + victoria + infinito (enemigos actuales) | `scenes/rooms/omega_run.tscn`, `scripts/omega/omega_run.gd` (reusa `_spawn_enemy/_spawn_boss/_finish` de `secret_arena.gd`) |
| 3 | Cartas como datos + pantalla de elección; cartas de **armas** y **agente** | `scripts/omega/cards.gd`, `scripts/ui/card_pick.gd` (por código, como `shop.gd`) |
| 4 | **PR de ganchos en `player.gd`** para Oziel; módulos de disparo, dash y habilidades | `player.gd` (mínimo), `scripts/omega/modules.gd`, `scripts/omega/abilities.gd` |
| — | **Línea de corte:** al terminar el día 4 hay una partida completa presentable | |
| 5 | Enjambre, Bastión, Francotirador (interfaz `hit()`, `is_alive()`, grupo `hazards`, señal `died`) | `scenes/enemies/*.tscn`, `scripts/enemies/*.gd` |
| 6 | Núcleos Ω en `save_game/load_game` + Laboratorio Omega (consola); **3 fusiones** (carta FUSIÓN, armas fusionadas por datos, cohete en el tajo) | `game.gd`, `scripts/omega/lab.gd`, `scripts/omega/cards.gd`, `player.gd` (dentro del PR de ganchos) |
| 7 | Balance jugando, README / CLAUDE.md, PR a `main` | — |

**Si vamos atrasados, se recorta en este orden:** Laboratorio a 2 mejoras → Espada de cohetes →
Francotirador → torreta aliada → Bastión (los sectores siguen distinguiéndose por jefe y cantidad).

Tras aprobar: guardar el diseño (día 1) y usar `superpowers:writing-plans` para el plan detallado por tareas.

## Verificación
- Cada día: correr las escenas con Godot 4.7.2 headless (`--headless --quit-after 400`) **en una copia del
  proyecto** (para no tocar `%APPDATA%\Godot\app_userdata\Reflex Academy`) sin errores de script.
- Prueba manual con `INMORTAL`: partida completa → cartas de los 4 tipos cambian el juego; subir dos armas
  a nivel 3 → aparece FUSIÓN y libera un espacio; morir → solo
  quedan Núcleos Ω; ganar → final de ARIA y modo infinito.
- Regresar al patio y a las 3 salas: armas y mejoras compradas intactas (Run apagado); la armería muestra
  los niveles reales.
