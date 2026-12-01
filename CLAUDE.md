# CLAUDE.md — Contexto del proyecto Reflex Academy

> Este archivo es para que **Claude** (o cualquier asistente de IA) y los dos desarrolladores tengan
> el mismo contexto. **Léelo completo antes de proponer cambios** y **actualízalo** cuando se termine
> algo importante. Los detalles del juego (historia, controles, armas, salas, códigos) están en
> `README.md`.

## Equipo
| Persona | GitHub | Rol |
|---|---|---|
| Oziel Alejandro Pavón Gabriel | (dueño del repo) | Autor original v0.1–v1.2 |
| Ángel Santoyo | Ulfbrunn | Colaborador desde v1.3 |

Materia: **Creación de Videojuegos** · Universidad Tecnológica de León · grupo IDGS-1002.
El juego se va a **presentar ante el grupo** (el maestro elige 3 proyectos por salón); como ahora
somos dos, el objetivo de la v1.3+ es **hacerlo más grande** sin romper lo que ya funciona.
Es un proyecto escolar: corre local, no se publica ni se monetiza.

## Qué es el juego (resumen)
Aim trainer 3D en **primera persona** (3ª opcional con V) con **historia** y progresión **tipo tycoon**:
- Eres recluta en la Academia Reflex (cápsula en el espacio); la IA **ARIA** te guía.
- **Patio (hub)**: armería, galería de tiro, drones dorados, circuito de jetpack, portal secreto.
- **3 salas** (escenas separadas): Precisión, Tracking, Reflejos — defendidas por torretas.
- Créditos ◈ + XP → nivel 1–30, rangos (Recluta, Cadete, Agente, Élite, Leyenda).
- **Simulación Omega** (nivel secreto) con rondas de centinelas y el jefe Centinela Prime.
- 7 armas (blaster, rifle, francotirador, escopeta, bazuca, minigun, espada de plasma), mejoras,
  trajes y colores. Dificultad Fácil/Normal/Difícil.

## Motor y reglas técnicas
- **Godot 4.7.2, renderer Forward Plus.** Los dos deben usar **exactamente la misma versión** (4.7.2); si no,
  Godot reescribe los `.tscn`/`.tres` y salen conflictos en Git.
- Lenguaje: **GDScript**. Comentarios y textos del juego en **español**.
- Escena principal: `res://scenes/menu.tscn`. Resolución base 1280×720.
- Los sonidos y la música son síntesis propia (no usar audio con copyright).
- **Pruebas:** `bash tools/run_tests.sh` (pruebas de `tests/` + cada escena en headless, en una copia del
  proyecto para no tocar la partida guardada). Correrlas antes de cada PR; debe decir `TODO EN VERDE`.
- Al abrir el proyecto Godot crea archivos `.uid`/`.import` nuevos: **súbanlos** en el mismo PR que el
  script o recurso, para que los dos tengan los mismos y no haya conflictos.

## Arquitectura
**Autoloads** (singletons, en `project.godot`):
- `Game` → `scripts/autoload/game.gd` (~850 líneas): progreso, economía (créditos/XP), niveles y
  rangos, inventario (armas, mejoras, trajes, colores), dificultad, códigos y **guardado** en
  `user://reflex_academy.cfg`. Señales: `progress_changed`, `economy_changed`, `rewarded`,
  `leveled_up`, `inventory_changed`, `settings_changed`, `prompt_changed`.
- `Sfx` → `scripts/autoload/sfx.gd`: efectos, música y ambientes. Sonido con posición (3D):
  `Sfx.play_at("sonido", posicion)`; sonido en bucle pegado a un nodo: `Sfx.attach_loop(nodo, "sonido")`;
  ambiente de cada escena: `Sfx.set_ambience("hub" | "room" | "omega" | "menu")`.
- `Run` → `scripts/autoload/run.gd`: estado de una partida de la Simulación Omega (armas, cartas,
  módulos, habilidad). **No se guarda.** Mientras `Run.active`, las funciones de estadísticas de `Game`
  (`weapon_level`, `weapon_info`, `upgrade_level`, `max_lives`, `speed_multiplier`, `shot_mods`) responden
  con la partida en vez de la armería; `Game.go_to()` termina la partida al cambiar de escena.
- `Transition`, `Dialogue`, `PauseMenu` → escenas en `scenes/ui/`.

**Scripts principales:**
| Script | Qué hace |
|---|---|
| `scripts/player.gd` (~1150) | CharacterBody3D: movimiento, jetpack, cámaras 1ª/3ª, 7 armas, daño |
| `scripts/vm_rig.gd` (~860) | Brazos/manos 1ª persona: recargas, inspección (F), sable |
| `scripts/room.gd` (~500) | Lógica de las salas: tiempo, combos, vidas, torretas, estrellas, recompensas |
| `scripts/hub.gd` (~410) | Patio: tutorial, armería, circuito, portal, historia |
| `scripts/hud.gd` (~450) | HUD: visor de casco (1ª persona), indicadores, minimapa, escudo y selector de armas |
| `scripts/ui/ui_style.gd` | Fuente, tamaños y colores del HUD; `UI.poi(nodo, icono, color)` marca algo en el minimapa |
| `scripts/ui/threat_ring.gd`, `vitals.gd`, `weapon_card.gd` | Indicadores de daño/disparos, barra de escudo y selector de armas con imagen |
| `scripts/fx/detailer.gd` | Piezas de detalle y bordes redondeados del agente, armas y enemigos (por código) |
| `scripts/ui/shop.gd` (~360) | Interfaz de la armería |
| `scripts/omega/omega_run.gd` | Simulación Omega roguelite: sectores, oleadas, jefes, cartas, victoria, laboratorio |
| `scripts/omega/waves.gd`, `cards.gd`, `lab.gd` | Datos: oleadas y recompensas, cartas y fusiones, laboratorio |
| `scripts/omega/modules.gd`, `abilities.gd` | Módulos de disparo (escuchan `player.target_hit`), dash y habilidad (C) |
| `scripts/omega/elements.gd`, `elites.gd`, `aria_lines.gd` | Elementos por color del arma, enemigos élite y líneas reactivas de ARIA |
| `scripts/omega/suits.gd`, `heat.gd`, `zone.gd`, `radar.gd` | Ventaja de cada traje, niveles de Calor, objetivo "Defender la zona" y radar/minimapa (en todas las escenas) |
| `scripts/shot_tracer.gd` | Disparo con perforación y rebote (lo usa `player.gd`) |
| `scripts/enemies/turret.gd`, `sentinel.gd`, `swarm.gd`, `bastion.gd`, `sniper_enemy.gd` | Enemigos (los de Omega heredan de `sentinel.gd`) |
| `scripts/secret_arena.gd` | Omega de la v1.2 (ya no se usa; se conserva como referencia) |

Estructura de carpetas: ver la sección **Estructura** del `README.md`.

**Regla de oro:** cualquier dato que se tenga que **guardar** (nueva moneda, nuevo desbloqueo, nueva
arma) va en `game.gd`, se agrega a la función de guardado/carga y se notifica con su señal. No
guardar progreso en otras escenas.

## Flujo de trabajo con Git
1. Antes de empezar: `git pull` en `main`.
2. Cada tarea en su **rama**: `git checkout -b angel/nombre-tarea` o `oziel/nombre-tarea`.
3. Commits pequeños con mensaje claro en español.
4. `git push` de la rama → **Pull Request** a `main` → el otro lo revisa/prueba → merge.
5. **Nunca editar la misma `.tscn` los dos al mismo tiempo.** Los conflictos en escenas son muy
   difíciles de resolver. Si hay que tocar `main.tscn` o `player.tscn`, avisar antes.
6. Preferir **escenas nuevas** (nueva sala, nuevo enemigo) que se instancian, en vez de meter todo en
   escenas existentes.
7. No subir el ejecutable (`Ejecutable/`), ni `.godot/`, ni zips (ya está en `.gitignore`).

## Reparto de trabajo (llenar entre los dos)
| Área | Responsable | Estado |
|---|---|---|
| Jugador, armas, animaciones 1ª persona | Oziel | hecho v1.2 |
| Simulación Omega roguelite (cartas, fusiones, enemigos nuevos, laboratorio) y pruebas automáticas | Ángel | v1.3, falta balance jugando |
| Ganchos en `player.gd` para Omega (`target_hit`, dash, habilidad, `ShotTracer`) | Ángel (revisa Oziel) | PR aparte |
| _(...)_ | | |

## Roadmap / ideas para la versión de presentación (v1.3+)
Marcar con [x] al terminar. Ideas, no compromisos:
- [x] Definir entre los dos qué se agrega para la presentación (Omega roguelite, ver `docs/diseno/`)
- [ ] Nueva sala de prueba (p. ej. "Flick" o "Supervivencia")
- [x] Nuevo tipo de enemigo o jefe (Enjambre, Bastión, Francotirador, Prime Alfa y Beta)
- [ ] Tabla de récords / estadísticas por sala
- [ ] Más misiones de historia con ARIA
- [x] Pulir menú, créditos con los nombres de los dos autores (portada con el agente, créditos de los dos)

## Bitácora de cambios
- **v1.2** (Oziel): sonidos blaster/sable, animaciones 1ª persona, inspección, práctica libre,
  dificultad, jefe Centinela Prime. Versión entregada antes de la colaboración.
- **v1.3** (en curso): repo en GitHub, colaboración con Ángel. Simulación Omega convertida en roguelite
  (autoload `Run`, cartas, módulos, habilidades, 3 fusiones, 3 enemigos nuevos, Núcleos Ω y Laboratorio;
  se abre al graduarse) y pruebas automáticas headless (`tools/run_tests.sh`). Extras para la feria:
  modo feria (menú; no guarda progreso), elementos por color, cartas malditas, sinergias de módulos,
  enemigos élite y ARIA reactiva. Después: radar estilo Halo, el agente posando en la portada, trajes
  con ventaja en Omega, niveles de Calor (se guardan en `[omega] heat`/`heat_won`) y "Defender la zona".
