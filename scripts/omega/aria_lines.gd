extends RefCounted
## Líneas de ARIA que reaccionan a lo que pasa en una partida de la Simulación Omega
## (idea de Hades). Cada evento se dice una sola vez por partida, sin bloquear el juego.

const LINES := {
	"fusion": "¡Fusión estable! Nunca había visto esa combinación de armas.",
	"synergy": "Tus módulos están resonando entre sí. Eso es una sinergia.",
	"cursed": "Esa carta tiene un precio, recluta. Espero que lo valga.",
	"elite": "Cuidado: detecto una firma élite. Ese enemigo no es como los demás.",
	"last_life": "¡Te queda una vida! Busca cobertura y respira.",
	"record": "¡Nueva mejor oleada! No te detengas.",
	"death_fast": "Caíste muy pronto. Prueba otra arma inicial o muévete más entre disparos.",
	"death_boss": "Ese jefe te leyó los movimientos. La próxima vez cúbrete detrás de las columnas.",
	"death_record": "Caíste, pero llegaste más lejos que nunca. Eso es progreso.",
	"zone": "¡Zona de defensa! Quédate dentro del círculo hasta llenarlo; los enemigos no dejarán de llegar.",
}
