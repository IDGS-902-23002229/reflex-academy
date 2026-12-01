# Radar de Omega (estilo Halo) — diseño corto y plan

**Qué y por qué:** Ángel quiere un minimapa tipo radar de Halo, solo en la Simulación Omega, para
ubicar enemigos que vuelan alrededor (aprobado tal cual se propuso, 2026-11-30).

**Decidido:**
- Círculo de 180 px abajo a la izquierda, encima de la línea de controles del HUD (`Hint` termina en
  y = −44; el radar va de −234 a −54, x = 24), semitransparente.
- Gira con la vista: arriba = hacia donde miras (`player.cam_yaw`). Jugador = flecha al centro.
- Alcance 30 m; lo que esté más lejos se dibuja pegado al borde como círculo hueco.
- Puntos: enemigo rojo, dorado en oro, élite del color de su prefijo, jefe grande magenta que parpadea.
- Flechita ▲/▼ si el enemigo está más de 4 m arriba/abajo del jugador.
- Línea de barrido que gira (una vuelta cada 2 s). Muestra todos los enemigos vivos del grupo `hazards`.

**Enfoque:** `scripts/omega/radar.gd` (`extends Control`, dibuja con `_draw`), creado por código en
`omega_run._ready` dentro de un `CanvasLayer` propio (capa 5). No toca `hud.gd` ni `hud.tscn` (de Oziel).

**No objetivos:** radar en el patio o las salas; mostrar disparos, consolas o el portal.

## Plan (una tarea)
**Files:** Create `scripts/omega/radar.gd`, `tests/test_radar.gd`; Modify `scripts/omega/omega_run.gd`.

**Interfaces:**
- `const RANGE := 30.0`, `const SIZE := 180.0`, `const HEIGHT_MARK := 4.0`; `var player: Node3D`.
- `static func project(player_pos: Vector3, yaw: float, target: Vector3, radius_px: float, range_m := RANGE) -> Dictionary`
  → `{"pos": Vector2 (desde el centro; y negativa = adelante), "edge": bool, "height": int (-1, 0, 1)}`.
  Con `yaw` = `cam_yaw.global_rotation.y`: adelante = `(-sin yaw, 0, -cos yaw)`, derecha = `(cos yaw, 0, -sin yaw)`.
- `func blips() -> Array[Dictionary]`: por cada `hazards` vivo `{"pos", "edge", "height", "color": Color, "size": float}`.
- `omega_run`: nodo `Radar` (y su `CanvasLayer` "RadarLayer") con `radar.player = player`.

**Pruebas (`tests/test_radar.gd`):**
- `test_ahead_is_up`: yaw 0, enemigo en (0,0,−15) → pos ≈ (0, −45) con radio 90.
- `test_right_is_right`: yaw 0, enemigo en (15,0,0) → pos ≈ (45, 0).
- `test_rotates_with_view`: yaw = PI/2 (mirando a −X), enemigo en (−15,0,0) → pos ≈ (0, −45).
- `test_out_of_range_sticks_to_edge`: enemigo en (0,0,−60) → edge true y |pos| ≈ 90.
- `test_height_marks`: enemigo 6 m arriba → height 1; 6 m abajo → −1; 2 m → 0.
- `test_blips_colors`: un centinela normal, uno élite "veloz" y uno muerto → 2 blips, colores distintos.
- `test_radar_only_in_omega`: `omega_run` tiene un nodo `Radar`.
