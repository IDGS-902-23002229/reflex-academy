# Reflex Academy — v1.2 (versión final)

Shooter de entrenamiento de puntería en **primera persona** (3ª persona opcional) con progresión
tipo **tycoon**, hecho en **Godot 4.7** para *Creación de Videojuegos* (UTL).
Autor: Oziel Alejandro Pavón Gabriel · IDGS-1002.

## Novedades de la v1.2 (retroalimentación de la prueba beta)
- **Sonidos estilo blaster de ciencia ficción** en todas las armas de energía (cada una con su tono) y
  **sable de plasma** completo: encendido, zumbido constante que sube de tono al mover la espada,
  tajos, choques y desvío de disparos. Todo es síntesis propia (no son grabaciones de películas).
- **Animaciones nuevas en 1ª persona** (`scripts/vm_rig.gd`): brazos y manos con guantes (IK de dos
  huesos), sacar el arma, recargas distintas por arma (celda, cargador, cerrojo, cartuchos uno por uno,
  cohete, caja de la minigun), bombeo de la escopeta, cerrojo del francotirador, retroceso con resortes,
  rayos de energía visibles, espada que se enciende/apaga, tres tajos distintos y estela.
- **Inspeccionar el arma con F** (como en los shooters competitivos).
- **Más balas al mejorar cada arma** (+15 % de cargador por nivel, además de +25 % de daño).
- **Práctica libre** (menú principal) y opción de **munición infinita en el patio**.
- **Dificultad** Fácil / Normal / Difícil (Opciones). Normal es más accesible que la beta 1.1;
  Difícil conserva la beta y da +25 % de recompensa.
- **Jefe Centinela Prime** cada 5 rondas en la Simulación Omega; derrotarlo es el final de la historia.
- Los disparos enemigos son rayos; la espada los **regresa** y dañan a torretas y centinelas.

## Historia
Eres un **recluta** en la Academia Reflex, una cápsula en medio del espacio. **ARIA**, la inteligencia
artificial instructora, te recibe, te entrena con un tutorial y te explica que para graduarte como
**Agente de la División Vanguardia** debes aprobar tres pruebas. Las salas están defendidas por
**torretas** y no se pueden pasar sin mejorar tu equipo: entrenas, ganas créditos, compras mejoras
en la **armería** y vuelves más fuerte. Quien completa todo el equipo descubre una señal cifrada:
el **Portal Omega**, una simulación de combate real (nivel secreto).

## Progreso
- **Créditos ◈** y **experiencia (XP)** en todo: salas, galería de tiro, drones del cielo, circuito
  de anillos y la simulación Omega. Al reprobar también ganas (la mitad).
- **Nivel 1 a 30**. El **rango** depende del nivel: Recluta (1), Cadete (5), Agente (10), Élite (16)
  y Leyenda (24). El uniforme cambia de color con el rango.
- Las salas se desbloquean en orden; al aprobar las tres hay graduación con certificado.

| Sala | Fácil | Normal | Difícil (beta 1.1) |
|---|---|---|---|
| 1 · Precisión | 24 aciertos, 60 % | 32 aciertos, 70 % | 40 aciertos, 75 % |
| 2 · Tracking | 7 drones (4 de vida) | 9 drones (5 de vida) | 12 drones (6 de vida) |
| 3 · Reflejos | 3,600 puntos | 4,700 puntos | 6,000 puntos |

En Fácil y Normal las torretas tardan más en cargar y disparar; en Fácil la dorada quita 2 vidas en vez
de eliminarte. La dificultad se cambia en **Opciones** y se aplica al entrar a una sala.

**Vidas:** empiezas cada prueba con 3 (más con la mejora de Escudo). Cada disparo de torreta quita una;
la **torreta dorada** te elimina de un solo disparo. Las torretas **cargan** su disparo (láser y sonido):
muévete para esquivarlo o destrúyelas (no dan puntos y reaparecen).

## Armería (patio, a la izquierda del inicio)
- **Armas** (teclas 1 a 7, rueda del mouse o Q): Blaster, Rifle automático, Francotirador (mira con
  clic derecho), Escopeta. **Especiales** (se compran con las armas normales al nivel 5 y todas las
  mejoras al máximo): Bazuca (daño en área), Minigun (gira el cañón) y Espada de plasma (bloquea
  disparos con clic derecho). Cada arma sube del nivel 1 al 5 (+25 % de daño por nivel).
- **Mejoras:** Cargador (+20 %), Cadencia (−7 %), Recarga (+15 %), Jetpack (más impulso y saltos extra)
  y Escudo (+1 vida).
- **Trajes:** colores y trajes que mejoran el movimiento (ligero, saltador, Vanguardia, Leyenda).
- **Colores** de la energía de las armas.

## Minijuegos del patio
- **Galería de tiro:** +2 ◈ por diana (reaparecen).
- **Drones del cielo:** dos drones dorados que patrullan alto; +40 ◈ cada uno.
- **Circuito de jetpack:** 11 anillos por el parkour, la torre, la rampa y la plataforma elevada.
  Mientras más rápido, más créditos; se guarda tu mejor tiempo.

## Nivel secreto: Simulación Omega
Se abre en la plataforma elevada cuando todas las armas y mejoras están al máximo. Plataforma flotante
con columnas y muros para cubrirte; los **centinelas** llegan por rondas, vuelan a tu alrededor y
disparan. Desde la ronda 3 hay dorados (quitan 2 vidas). Superar una ronda devuelve una vida.
Cada 5 rondas llega el jefe **Centinela Prime** (ráfagas de 3 disparos); vencerlo por primera vez
termina la historia: ARIA te nombra Leyenda de la División Vanguardia (+5,000 ◈, +3,000 XP).

## Guardado y códigos de prueba
- El progreso se guarda solo en `user://reflex_academy.cfg`
  (Windows: `%APPDATA%\Godot\app_userdata\Reflex Academy\reflex_academy.cfg`). La ruta exacta
  aparece en **Opciones**. Borrar ese archivo = empezar de cero.
- En **Opciones → Código** (desde el menú o la pausa):
  - `ARIADEV`: todo desbloqueado (nivel 30, todas las armas y mejoras, salas aprobadas) y créditos infinitos.
  - `CREDITOS`: +50,000 créditos.
  - `INMORTAL`: no pierdes vidas (para probar). Otra vez para quitarlo.
  - `NORMAL`: desactiva el modo desarrollador.

## Controles
| Tecla | Acción |
|---|---|
| W A S D / Flechas | moverse |
| Mouse | mirar |
| Shift | correr |
| Espacio | saltar (en el aire = jetpack) |
| Clic izquierdo | disparar (mantener con rifle y minigun) |
| Clic derecho | apuntar · mira telescópica · bloquear con la espada |
| 1 a 7 · rueda · Q | cambiar de arma (Q = la anterior) |
| R | recargar |
| E / Enter | interactuar (puertas, consolas, armería, continuar diálogos) |
| V | cámara 1ª / 3ª persona |
| F | inspeccionar el arma |
| G | saludar (3ª persona) |
| Retroceso | reaparecer |
| F11 | pantalla completa |
| Esc | pausa |

## Cómo abrirlo
1. Godot 4.7 → **Importar** → `project.godot`.
2. Espera a que importe texturas y sonidos.
3. **F5** → menú principal → *Nueva partida*.

## Estructura
```
scenes/
  menu.tscn, main.tscn (patio), hud.tscn, player.tscn
  levels/      courtyard, courtyard_ambience, capsule_dome (cúpula de cristal)
  rooms/       room_precision, room_tracking, room_reflejos, secret_arena
  enemies/     turret (salas), sentinel (simulación Omega)
  props/       aria, door, console, target, drone, portal, crate, jump_pad
  fx/          impact, target_break, score_popup, rocket, explosion, enemy_shot
  ui/          dialogue, transition, pause_menu, options_panel
scripts/
  autoload/game.gd     progreso, economía, niveles, inventario, códigos, guardado
  player.gd            movimiento, cámaras, 7 armas, recibir daño, animaciones de 3ª persona
  vm_rig.gd            brazos, manos y animaciones de 1ª persona (recargas, inspección, sable)
  room.gd              pruebas: tiempo, combos, vidas, torretas, estrellas, recompensas
  hub.gd               patio: tutorial, armería, circuito, portal, historia
  secret_arena.gd      rondas de la simulación Omega
  ui/shop.gd           interfaz de la armería
  enemies/turret.gd, enemies/sentinel.gd, fx/rocket.gd, fx/enemy_shot.gd, ...
shaders/  space_sky (cielo espacial), dome, portal, holo, scope
sounds/   efectos y dos pistas de música (academia y Omega)
```
