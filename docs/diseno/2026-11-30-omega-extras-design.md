# Omega: extras para la feria — diseño

## Intención
El juego se va a exponer en una **feria de la escuela**: muchos visitantes juegan unos minutos cada
uno (una partida dura ~5 min porque te matan) en la misma computadora. Ángel quiere que Omega tenga
más variedad y momentos memorables, y una forma de entrar directo a Omega sin jugar las salas.

## Lo que se agrega (decidido con Ángel)
1. **Cartas malditas** — ventaja grande con un costo (idea de *Returnal*).
2. **Sinergias de módulos** — dos módulos juntos desbloquean una carta especial (idea de *Hades*).
3. **Enemigos élite** — prefijo al azar sobre los enemigos actuales (idea de *Risk of Rain 2*).
4. **ARIA reactiva** — comenta lo que pasa en tu partida (idea de *Hades*).
5. **Elementos según el color del arma** — el color comprado en la armería da un elemento en Omega
   (idea de *Gunfire Reborn*). Reemplaza la idea de "reto del día + tabla de récords" (descartada:
   en la feria no tiene sentido).
6. **Botón "Modo feria" en el menú** — enfoque **A** (elegido): partida de exhibición en memoria que
   **no se guarda**; empieza justo cuando ARIA anuncia el Portal Omega. Tu partida real no se toca.

## Objetivos
- Más decisiones y variedad en partidas de ~5 minutos.
- Que cualquier visitante llegue a Omega en un clic y que el siguiente empiece igual de limpio.
- Dar razón para comprar colores en la armería (conectar el tycoon con Omega).

## No objetivos
- Tabla de récords, reto diario, nombres de jugadores.
- Modelos o escenas nuevas de enemigos (los élites son modificadores).
- Cambios en las salas, el patio o `player.gd`.

## Anti-objetivos
- Que el modo feria guarde algo o borre la partida real.
- Cartas malditas que maten al jugador al elegirlas (p. ej. dejarlo con 0 vidas).
- Que ARIA hable tanto que tape el combate (máx. una línea por evento y por partida, sin bloquear).

## Restricciones
- Godot 4.7.2, GDScript, textos en español; datos en `scripts/omega/*.gd`; lo que se guarda en `game.gd`.
- `player.gd` no se toca: todo se engancha a `target_hit`, `Run`, `Game` y `omega_run.gd`.
- Pruebas automáticas para cada parte (`bash tools/run_tests.sh` en verde).

## Enfoque
Hay una forma sensata: seguir el patrón que ya funciona — **datos en `cards.gd`/archivos nuevos de
`scripts/omega/` + `Run` guarda lo elegido + `Game` aplica los multiplicadores mientras `Run.active`**,
y los efectos al pegar/matar en nodos que escuchan `player.target_hit` (como `modules.gd`). Escribir
cada cosa dentro de `omega_run.gd` lo volvería inmanejable; meterlo en `player.gd` choca con Oziel.

## Diseño

### 1. Cartas malditas (tipo `"cursed"`, borde rojo oscuro, etiqueta "MALDITA")
Salen desde que se superan 3 oleadas; como mucho una por sorteo, con 20 % de probabilidad de ocupar un
lugar. Cada una se puede tomar una vez. `Run.curses` guarda las elegidas.

| Carta | Ventaja | Costo |
|---|---|---|
| Gatillo sangriento | +40 % daño | −1 vida máxima (no se ofrece si te dejaría en 0) |
| Sobrecarga | +30 % cadencia | recargas 50 % más lentas |
| Cristal | daño ×1.6 | todo golpe te quita el doble de vidas |
| Adrenalina | +25 % velocidad | los enemigos tienen +20 % de vida |
| Pacto Omega | ×2 Núcleos Ω al terminar | los enemigos tienen +25 % de vida |

Se aplican en `Game.weapon_damage`, `fire_interval`, `reload_time`, `max_lives`, `speed_multiplier`
(con `Run.active`) y en `omega_run` (daño recibido, vida de enemigos, recompensa de núcleos).

### 2. Sinergias de módulos (tipo `"synergy"`, borde turquesa, épicas)
Aparecen cuando tienes los dos módulos; van primero en el sorteo como las fusiones (si hay fusión y
sinergia a la vez, la fusión va primero y la sinergia segunda). Una vez cada una.

| Sinergia | Requiere | Efecto |
|---|---|---|
| Lanza | Rebote + Perforación | +1 rebote y +1 perforación extra |
| Tormenta de hielo | Carga volátil + Núcleo criogénico | las explosiones al matar congelan a los que alcanzan |
| Cosecha | Sifón + Carga volátil | el Sifón da vida cada 8 bajas en vez de 15 |

### 3. Enemigos élite
Desde el sector 2 (y en infinito), cada enemigo que no sea jefe tiene 15 % (+5 % por sector extra) de
salir élite con un prefijo al azar. Llevan un letrero 3D con el prefijo (mirando al jugador), el ojo
del color del prefijo y dan ×2 puntos.

| Prefijo | Efecto | Color |
|---|---|---|
| Blindado | ×2 vida, 20 % más grande | gris acero |
| Veloz | ×1.6 velocidad, dispara 30 % más seguido | cian |
| Explosivo | al morir explota: si estás a ≤3 m te quita 1 vida | naranja |

Código en `scripts/omega/elites.gd` (estático: `apply(enemy, prefix)`), lo llama `omega_run._spawn_enemy`.

### 4. ARIA reactiva
Líneas cortas, sin bloquear (`Dialogue.say(..., false)`), **una vez por partida cada evento**:
primera fusión, primera sinergia, primera maldita, primer élite que aparece, quedarte con 1 vida,
nuevo récord de oleada. Al morir, la línea final cambia según cómo fue: muy rápido (oleada ≤ 2:
sugiere otra arma inicial), ante un jefe (sugiere usar columnas), con récord (felicita).
Textos en `scripts/omega/aria_lines.gd`; `omega_run` lleva un registro de lo ya dicho.

### 5. Elementos según el color del arma
En Omega, el color equipado da un elemento a tus impactos (25 % de probabilidad por golpe):

| Color | Elemento | Efecto |
|---|---|---|
| Cian (gratis) | Hielo | ralentiza 2 s (se suma al módulo de congelar) |
| Rojo | Fuego | quema: 30 % del daño del arma por segundo durante 3 s |
| Magenta | Rayo | salta al enemigo vivo más cercano (≤ 6 m) con 50 % del daño |
| Verde | Corrosión | el enemigo recibe +30 % de daño durante 3 s |
| Blanco | Pulso | lo empuja 3 m y le reinicia la carga del disparo |
| Oro | Codicia | (no por impacto) las bajas dan +50 % de puntos |

- Después de elegir el arma inicial, si tienes más de un color comprado, se elige el **elemento**
  con la misma pantalla de cartas (cambia `Game.gun_color`; en modo feria no se guarda).
- Los enemigos ganan `burn(dps, segundos)`, `expose(mult, segundos)`, `knockback(dir, fuerza)` y
  un destello del color del elemento (en `sentinel.gd`; los de Omega lo heredan; el Enjambre también).
- El HUD de la partida muestra el elemento. En la armería, la pestaña COLORES dice qué elemento da
  cada color en Omega.
- Código en `scripts/omega/elements.gd` (nodo que escucha `target_hit`, como `modules.gd`).

### 6. Modo feria
- Botón **"MODO FERIA · OMEGA"** en el menú principal (bajo "Práctica libre").
- `Game.start_exhibition()`: pone `exhibition = true` y arma en memoria: tutorial hecho, 3 salas
  aprobadas, graduado, anuncio de Omega **pendiente** (ARIA lo dice al llegar al patio y el marcador
  lleva al portal), las 7 armas compradas en nivel 1, los 6 colores, nivel 10, 0 créditos,
  60 Núcleos Ω y laboratorio vacío. Va al patio.
- **Siguiente visitante (decidido por Ángel):** en modo feria, al terminar cada partida (después de
  mostrar los resultados) se restablece el estado del visitante (60 Núcleos Ω, laboratorio vacío,
  0 créditos, nivel 10, colores y armas del preset). El siguiente visitante solo presiona E en la
  consola; no hay que volver al menú ni pasar por el patio.
- Lo que **sí** dura toda la sesión de feria (en memoria, nunca en disco): la **mejor oleada del día**
  (`omega_best_wave`) y `secret_seen = true` después de la primera vez (la explicación de ARIA de
  Omega solo sale al primer visitante; las siguientes partidas empiezan directo).
- Valores del preset que el resto del juego lee: `omega_runs_won = 0`, `omega_best_wave = 0`,
  `omega_cleared = false`, `secret_announced = false`, `secret_seen = false`, traje y mejoras por
  defecto (así el marcador del patio sí lleva al portal).
- Mientras `exhibition`: `save_game()` solo guarda la sección **[opciones]** (volumen, sensibilidad,
  pantalla completa, cámara) sobre el archivo real; nada del progreso.
- Al volver al menú (pausa → menú, o desde Omega): se borra el estado de exhibición y se recarga la
  partida real del disco (o los valores de partida nueva si no hay archivo).

## Decisiones mías (revisar al leer)
- Probabilidades y números (20 % malditas, 15 % élites, 25 % elementos, 60 núcleos) se afinan jugando.
- Las malditas no se ofrecen en las primeras 3 oleadas (cuando aún no tienes con qué compensar).
- Oro no actúa por impacto: da +50 % de puntos por baja (más ◈ y XP al final).
- En modo feria hay 0 créditos (no tiene caso la armería; se va directo a Omega).
- El daño de Fuego, Rayo, Pulso y de los élites Explosivo **cuenta como baja normal** (puntos,
  oleada) pero **no** vuelve a disparar `target_hit`: no activa Sifón, Carga volátil, Tormenta de
  hielo ni otro elemento. Así no hay cadenas infinitas (rayo → explosión → rayo).
- En modo feria las opciones sí se guardan (si no, lo que el encargado ajuste se perdería).
- La "mejor oleada" en la feria es la del día (toda la sesión), para que ARIA pueda decir
  "¡nuevo récord del día!".

## Lo que queda al constructor
Colores exactos de los bordes y destellos, texto final de cada línea de ARIA, tamaño del letrero
de élite, cómo se ve la quemadura (puede ser solo el destello rojo intermitente).
