# Omega: trajes, Calor y zona — diseño corto

**Qué y por qué:** tres mejoras de Omega antes de la exposición (miércoles 2 de dic.), aprobadas por
Ángel con recorte: trajes con pasiva y niveles de Calor completos, y de los objetivos de oleada solo
"Defender la zona" ("Destruir el núcleo" queda para después). Rama `angel/omega-calor`, PR aparte.

## 1. Trajes con pasiva (solo en Omega, al empezar la partida)
| Traje | En Omega |
|---|---|
| Uniforme de rango | nada extra |
| Neón cian | 1 cambio de cartas gratis |
| Carmesí | +10 % de daño |
| Sombra | los enemigos tardan 15 % más en cargar su disparo |
| Ligero | empiezas con el dash (Impulsor lateral) |
| Saltador | empiezas con +1 nivel de jetpack |
| Vanguardia | empiezas con +1 vida |
| Leyenda | empiezas eligiendo una carta rara |

- Los bonos de velocidad/salto de cada traje siguen igual. La armería dice qué da cada traje en Omega.
- Con más de un traje comprado, después de arma y elemento se elige traje (misma pantalla de cartas).
- Modo feria: el preset tiene los 8 trajes.

## 2. Niveles de Calor
- Se desbloquean al ganar Omega por primera vez. Antes de cada partida (después del traje) se elige
  Calor 0 a máximo. Máximo = 0 si nunca ganaste; si no, el más alto con el que ganaste + 1 (tope 5).
- Castigos acumulativos: 1) enemigos +15 % vida · 2) enemigos disparan 15 % más seguido ·
  3) vencer a un jefe ya no devuelve vida · 4) élites desde el sector 1 · 5) +1 enemigo de cada tipo
  presente en la oleada.
- Recompensa: Núcleos ×(1 + 0.25 × Calor). Se guardan en `game.gd`: Calor elegido y máximo ganado.

## 3. Objetivo de oleada: Defender la zona
- La oleada 3 de cada sector (también en infinito) es de zona: aparece un círculo de 4 m en el piso;
  hay que estar dentro 25 s (se va sumando) mientras llegan enemigos sin parar (siempre hay al menos
  4). Al llenarse, los enemigos restantes desaparecen y la oleada termina.
- Premio: el siguiente sorteo de cartas trae solo cartas raras (si no hay suficientes, normal).
- La zona se ve en el radar (turquesa) y el HUD muestra el progreso; ARIA lo anuncia la primera vez.

**No objetivos:** "Destruir el núcleo", elegir camino, más trajes.
