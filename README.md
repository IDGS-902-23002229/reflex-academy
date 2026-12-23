# Reflex Academy — v1.5

Shooter de entrenamiento de puntería en **primera persona** (3ª persona opcional) con progresión
tipo **tycoon**, hecho en **Godot 4.7.2** para *Creación de Videojuegos* (UTL).
Autores: Oziel Alejandro Pavón Gabriel y Ángel Santoyo · IDGS-1002.

> **Estado:** versión final del curso (2 de diciembre de 2026).

## Novedades de la v1.5: presentación, control y ranking
- **Control de Xbox y PlayStation:** se detecta solo, con vibración, menús navegables y textos de ayuda que
  cambian de teclas a botones. Tiene su propia sensibilidad en Opciones.
- **Música dinámica:** la música sube de intensidad al disparar, recibir daño y durante las pruebas y
  oleadas. El **modo audífonos** se puede apagar para mezclar el sonido para bocinas.
- **Pantalla para tablet:** el juego sirve una página en la red local con el estado de la partida. La
  dirección y el QR salen en el menú de pausa.
- **Ranking global de Omega:** al terminar una partida escribes tu nombre. Dos compus en la misma red se
  encuentran solas y comparten la lista.
- **Presentación en vivo:** 11 diapositivas con el ranking a un lado, en `localhost:8765/presentacion`.
- **Cielo con vida:** estrellas que titilan, estrellas fugaces y asteroides lejanos.
- **Ajustes:** el selector de armas pasó a la izquierda y es más pequeño, el agente ya camina bien de lado y
  hacia atrás, y se corrigieron el destello de las armas y la estela del sable.

### Presentarlo en el salón
1. Abre el juego. La primera vez, permite el firewall en **redes privadas** (la red de Windows debe estar
   como *Privada*).
2. En el segundo monitor abre `localhost:8765/presentacion` y presiona **F11**.
3. En la tablet abre la dirección o el QR del menú de pausa.
4. Con dos compus en la misma red, la pausa muestra "Conectada con …". Si no se encuentran, escribe ahí la
   IP de la otra.
5. Antes de empezar, borra las partidas de prueba con **BORRAR RANKING** (dos toques). Se borra en las dos.

## Novedades de la v1.4: HUD, sonido 3D y modelos
- **HUD estandarizado:** una sola tipografía (Rajdhani/Orbitron, licencia OFL) y colores con significado
  (cian información, dorado recompensas, rojo peligro, verde logros), todos con contorno.
- **Visor de casco** muy tenue en 1ª persona; se pone rojo con estática al recibir daño.
- **Indicadores alrededor de la mira:** de dónde te dispararon, disparos que vienen hacia ti, enemigos
  cargando un ataque ("!") y enemigos cercanos que no estás viendo.
- **Minimapa** arriba a la derecha en todas las escenas: paredes tenues, armería, puertas, portal,
  laboratorio y enemigos.
- **Barra de escudo** abajo a la izquierda y **selector de armas** abajo a la derecha: imagen del arma
  actual con flechas; al cambiar se desliza y por un momento se ven las armas de al lado.
- **Sonido 3D espacial** (pensado para audífonos): enemigos, disparos y explosiones suenan desde donde
  están, los disparos pasan zumbando (Doppler), ambiente de estación espacial por escena con reverb,
  y un limitador para que nunca sature.
- **Modelos con más detalle:** placas, ventilas, tornillos y bordes redondeados en el agente, las 7 armas
  y los enemigos, con textura de paneles en la armadura (mismas colisiones y animaciones).

## Novedades de la v1.3: Simulación Omega roguelite
- La **Simulación Omega** ahora es un **roguelite de disparos por oleadas**: empiezas desde cero con un
  arma, eliges **cartas** entre oleadas y puedes **ganar la partida** venciendo a Centinela Prime.
- **Cartas:** armas nuevas o de mayor nivel (máximo 2 armas), **módulos de disparo** (rebote,
  perforación, explosión al matar, congelar, sifón de vida), **mejoras del agente** (vida, velocidad,
  jetpack, dash) y **habilidades** con la tecla C (Reflejo en cámara lenta, Pulso EMP, Torreta aliada).
- **Fusiones de armas:** con dos armas en nivel 3 aparece una carta épica que las une:
  Trituradora (minigun + escopeta), Rifle de riel (francotirador + rifle) y Espada de cohetes
  (espada + bazuca).
- **Enemigos nuevos:** Enjambre (drones kamikaze), Bastión (escudo al frente) y Francotirador (láser).
- **Núcleos Ω y Laboratorio Omega:** cada partida da núcleos para mejoras permanentes.
- Omega se abre al **graduarte** (aprobar las tres salas), ya no con todo el equipo al máximo.
- **Pruebas automáticas:** `bash tools/run_tests.sh` (ver abajo).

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
en la **armería** y vuelves más fuerte. Al graduarte aparece una señal cifrada: el **Portal Omega**,
una simulación de combate real donde empiezas desde cero.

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

## Simulación Omega (roguelite)
Se abre en la plataforma elevada al **graduarte**. Es una plataforma flotante con columnas y muros.
- **Inicio:** eliges tu arma inicial entre las que compraste; empieza en nivel 1. Las mejoras de la
  armería no cuentan adentro: todo lo que ganes en la partida se pierde al caer.
- **Estructura:** 3 sectores de 4 oleadas + un jefe por sector (Prime Alfa, Prime Beta y
  **Centinela Prime**). Vencer al jefe de un sector devuelve una vida. Vencer a Centinela Prime **gana
  la partida** (la primera vez: final de la historia, +5,000 ◈ y +3,000 XP) y sigue el **modo infinito**.
- **Cartas** (después de cada oleada eliges 1 de 3, teclas 1–3 o clic):

| Tipo | Cartas |
|---|---|
| Armas | arma nueva (las normales siempre; bazuca, minigun y espada si las compraste) o +1 nivel |
| Módulos | Rebote, Perforación, Carga volátil (explotan al morir), Núcleo criogénico (congela), Sifón (+1 vida cada 15 bajas) |
| Agente | Blindaje extra (+1 vida), Servos rápidos (+10 % velocidad), Turbina (jetpack), Impulsor lateral (dash con Ctrl) |
| Habilidad (C) | Reflejo (cámara lenta 3 s), Pulso EMP (borra disparos y aturde), Torreta aliada (12 s) |
| Fusión | con dos armas en nivel 3: Trituradora, Rifle de riel, Espada de cohetes |
| Sinergia | con dos módulos: Lanza (Rebote + Perforación), Tormenta de hielo (Carga volátil + Núcleo criogénico), Cosecha (Sifón + Carga volátil) |
| Maldita (desde la oleada 4) | Gatillo sangriento (+40 % daño, −1 vida), Sobrecarga (+30 % cadencia, recarga lenta), Cristal (daño ×1.6, golpes ×2), Adrenalina (+25 % velocidad, enemigos +20 % vida), Pacto Omega (núcleos ×2, enemigos +25 % vida) |

  Las armas nuevas salen hasta después de la oleada 2 (antes solo subes de nivel la inicial).
- **Elemento según el color del arma** (se elige después del arma inicial entre los colores comprados
  en la armería; 25 % por impacto): Cian = Hielo (ralentiza), Rojo = Fuego (quema), Magenta = Rayo
  (salta a otro enemigo), Verde = Corrosión (+30 % de daño recibido), Blanco = Pulso (empuja y cancela
  su disparo; una vez cada 3 s por enemigo y no afecta a los jefes), Oro = Codicia (+50 % de puntos por baja).
- **Enemigos:** centinelas (y dorados), **Enjambre** (se lanza contra ti), **Bastión** (escudo hexagonal
  al frente que se rompe a balazos, o rodéalo: gira lento) y **Francotirador** (láser visible, quita 2 vidas).
  Desde el sector 2 algunos salen **élite** con letrero: *Blindado* (doble vida), *Veloz* o
  *Explosivo* (al morir explota y lanza 4 esquirlas: esquívalas o desvíalas con la espada). Dan el doble de puntos.
- **ARIA** comenta tu partida: fusiones, sinergias, malditas, el primer élite, tu última vida, récords
  y cómo caíste.
- **Trajes con ventaja** (si tienes más de uno, se elige después del arma y el elemento): Neón cian =
  1 cambio de cartas, Carmesí = +10 % de daño, Sombra = enemigos cargan 15 % más lento, Ligero = dash
  desde el inicio, Saltador = +1 jetpack, Vanguardia = +1 vida, Leyenda = empiezas eligiendo una carta rara.
- **Defender la zona:** la oleada 3 de cada sector pone un círculo en el piso; quédate dentro 25 s
  mientras llegan enemigos sin parar. Al llenarlo, la siguiente elección trae solo cartas raras.
- **Niveles de Calor** (al ganar por primera vez): antes de cada partida eliges Calor 0–5. Cada nivel
  suma un castigo (+15 % vida enemiga, disparan más seguido, el jefe no cura, élites desde el sector 1,
  +1 enemigo de cada tipo) y da +25 % de Núcleos Ω. Ganar con tu Calor más alto desbloquea el siguiente.
- **Radar** estilo Halo arriba a la derecha: enemigos, élites, jefe y la zona; arriba es hacia donde miras.

- **Portada del menú:** el agente posa a la derecha (apuntar, saludar, guardia) con tu traje y tu arma.

### Modo feria
En el menú, **MODO FERIA · OMEGA** empieza justo cuando ARIA anuncia el Portal Omega (graduado, las 7
armas y los 6 colores, 60 Núcleos Ω). **No guarda progreso** (solo las opciones) y tu partida real
queda intacta. Al **terminar cada partida** se reinicia el visitante (60 núcleos, laboratorio vacío),
así que el siguiente puede comprar en el Laboratorio y presionar E en la consola ahí mismo. Se recuerda la mejor oleada del día mientras no salgas al menú.
- **Núcleos Ω:** al terminar ganas 1 por oleada superada, 5 por jefe y 10 por ganar, además de ◈ y XP.
  En el **Laboratorio Omega** (consola junto a la de inicio) compras: +1 vida inicial, cambiar cartas
  una vez por partida, más cartas raras y un Kit de inicio (una carta común antes de empezar).

## Guardado y códigos de prueba
- El progreso se guarda solo en `user://reflex_academy.cfg`
  (Windows: `%APPDATA%\Godot\app_userdata\Reflex Academy\reflex_academy.cfg`). La ruta exacta
  aparece en **Opciones**. Borrar ese archivo = empezar de cero.
- En **Opciones → Código** (desde el menú o la pausa):
  - `ARIADEV`: todo desbloqueado (nivel 30, todas las armas y mejoras, salas aprobadas) y créditos
    infinitos; el Laboratorio Omega también es gratis.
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
| Ctrl | dash (Omega, con la carta Impulsor lateral) |
| C | habilidad activa (Omega) |
| Retroceso | reaparecer |
| F11 | pantalla completa |
| Esc | pausa |

**Con control (Xbox / PlayStation):**

| Botón | Acción |
|---|---|
| Stick izquierdo / derecho | moverse / mirar |
| L3 | correr |
| A / Cruz | saltar y jetpack |
| RT / R2 | disparar |
| LT / L2 | apuntar · bloquear con la espada |
| X / Cuadrado | recargar |
| Y / Triángulo | interactuar |
| B / Círculo | dash (Omega) |
| R3 o cruceta → | habilidad activa (Omega) |
| LB, RB / L1, R1 | arma anterior, arma siguiente |
| Cruceta ↑ / ↓ / ← | inspeccionar / saludar / última arma usada |
| View / Create | cámara 1ª / 3ª persona |
| Menú / Options | pausa |

## Cómo abrirlo
1. Godot **4.7.2** → **Importar** → `project.godot`.
2. Espera a que importe texturas y sonidos.
3. **F5** → menú principal → *Nueva partida*.

## Pruebas automáticas
```
bash tools/run_tests.sh
```
Corre todas las pruebas de `tests/` y abre cada escena unos segundos en modo headless (sin ventana).
Trabaja sobre una copia del proyecto con otro nombre, así **no toca tu partida guardada**. Busca
Godot en el Escritorio (`Godot_v4.7.2-stable_win64.exe`); si está en otro lado:
`GODOT=/ruta/a/godot.exe bash tools/run_tests.sh`. Termina con `TODO EN VERDE` o `HAY FALLOS`.

## Estructura
```
scenes/
  menu.tscn, main.tscn (patio), hud.tscn, player.tscn
  levels/      courtyard, courtyard_ambience, capsule_dome (cúpula de cristal)
  rooms/       room_precision, room_tracking, room_reflejos, omega_run (Omega roguelite),
               secret_arena (Omega v1.2, ya no se usa)
  enemies/     turret (salas), sentinel, swarm, bastion, sniper_enemy (Omega)
  props/       aria, door, console, target, drone, portal, crate, jump_pad
  fx/          impact, target_break, score_popup, rocket, explosion, enemy_shot
  ui/          dialogue, transition, pause_menu, options_panel
scripts/
  autoload/game.gd     progreso, economía, niveles, inventario, códigos, guardado
  player.gd            movimiento, cámaras, 7 armas, recibir daño, animaciones de 3ª persona
  vm_rig.gd            brazos, manos y animaciones de 1ª persona (recargas, inspección, sable)
  room.gd              pruebas: tiempo, combos, vidas, torretas, estrellas, recompensas
  hub.gd               patio: tutorial, armería, circuito, portal, historia
  autoload/run.gd      estado de una partida de Omega (armas, cartas, módulos); Game lo consulta
  autoload/pad.gd      control de Xbox/PlayStation, vibración y textos de ayuda
  autoload/companion.gd  servidor local para la tablet y la presentación (puerto 8765)
  autoload/ranking.gd  ranking de Omega compartido entre compus (UDP 8764)
  web/                 páginas que sirve el juego: tablet y presentación
  shot_tracer.gd       disparo con perforación y rebote
  omega/               omega_run (escena), waves (oleadas), cards (cartas y fusiones), modules,
                       abilities, ally_turret, lab y lab_ui (Laboratorio Omega)
  ui/shop.gd           interfaz de la armería · ui/card_pick.gd pantalla de cartas
  enemies/turret.gd, enemies/sentinel.gd, swarm.gd, bastion.gd, sniper_enemy.gd, fx/rocket.gd, ...
tests/    pruebas automáticas (test_*.gd) · tools/run_tests.sh las corre
shaders/  space_sky (cielo espacial), dome, portal, holo, scope
sounds/   efectos y dos pistas de música (academia y Omega), cada una con su capa de acción
tools/    generadores de sonidos, música, texturas e iconos, y run_tests.sh
```
