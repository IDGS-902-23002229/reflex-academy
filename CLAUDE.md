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
- **Godot 4.7, renderer Forward Plus.** Los dos deben usar **exactamente la misma versión**; si no,
  Godot reescribe los `.tscn`/`.tres` y salen conflictos en Git.
- Lenguaje: **GDScript**. Comentarios y textos del juego en **español**.
- Escena principal: `res://scenes/menu.tscn`. Resolución base 1280×720.
- Los sonidos y la música son síntesis propia (no usar audio con copyright).

## Arquitectura
**Autoloads** (singletons, en `project.godot`):
- `Game` → `scripts/autoload/game.gd` (~850 líneas): progreso, economía (créditos/XP), niveles y
  rangos, inventario (armas, mejoras, trajes, colores), dificultad, códigos y **guardado** en
  `user://reflex_academy.cfg`. Señales: `progress_changed`, `economy_changed`, `rewarded`,
  `leveled_up`, `inventory_changed`, `settings_changed`, `prompt_changed`.
- `Sfx` → `scripts/autoload/sfx.gd`: reproducción de efectos.
- `Transition`, `Dialogue`, `PauseMenu` → escenas en `scenes/ui/`.

**Scripts principales:**
| Script | Qué hace |
|---|---|
| `scripts/player.gd` (~1150) | CharacterBody3D: movimiento, jetpack, cámaras 1ª/3ª, 7 armas, daño |
| `scripts/vm_rig.gd` (~860) | Brazos/manos 1ª persona: recargas, inspección (F), sable |
| `scripts/room.gd` (~500) | Lógica de las salas: tiempo, combos, vidas, torretas, estrellas, recompensas |
| `scripts/hub.gd` (~410) | Patio: tutorial, armería, circuito, portal, historia |
| `scripts/hud.gd` (~350) | HUD |
| `scripts/ui/shop.gd` (~360) | Interfaz de la armería |
| `scripts/secret_arena.gd` | Rondas de la Simulación Omega y jefe |
| `scripts/enemies/turret.gd`, `sentinel.gd` | Enemigos |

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
| _(nueva sala / modo / sistema)_ | Ángel | pendiente |
| _(...)_ | | |

## Roadmap / ideas para la versión de presentación (v1.3+)
Marcar con [x] al terminar. Ideas, no compromisos:
- [ ] Definir entre los dos qué se agrega para la presentación
- [ ] Nueva sala de prueba (p. ej. "Flick" o "Supervivencia")
- [ ] Nuevo tipo de enemigo o jefe
- [ ] Tabla de récords / estadísticas por sala
- [ ] Más misiones de historia con ARIA
- [ ] Pulir menú, créditos con los nombres de los dos autores

## Bitácora de cambios
- **v1.2** (Oziel): sonidos blaster/sable, animaciones 1ª persona, inspección, práctica libre,
  dificultad, jefe Centinela Prime. Versión entregada antes de la colaboración.
- **v1.3** (en curso): repo en GitHub, colaboración con Ángel.
