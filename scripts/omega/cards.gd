extends RefCounted
## Cartas de la Simulación Omega (datos). Entre oleadas el jugador elige 1 de 3.
## Tipos: armas (nueva o +nivel), módulos de disparo, mejoras del agente, habilidad activa y fusiones.
## El sorteo y cómo se aplican están en scripts/autoload/run.gd.

const RARITY_WEIGHTS := {"comun": 60.0, "rara": 30.0, "epica": 10.0}
const RARITY_NAMES := {"comun": "COMÚN", "rara": "RARA", "epica": "ÉPICA"}

## Armas que siempre pueden salir; las especiales solo si se compraron en la armería.
const NORMAL_WEAPONS := ["blaster", "rifle", "sniper", "shotgun"]
const SPECIAL_WEAPONS := ["bazooka", "minigun", "sword"]

## Módulos de disparo: cambian cómo funcionan tus balas.
const MODULES := {
	"rebote": {"name": "Rebote", "rarity": "rara", "max": 2,
		"desc": "Tus disparos rebotan una vez más en las paredes."},
	"perforacion": {"name": "Perforación", "rarity": "rara", "max": 2,
		"desc": "Tus disparos atraviesan un enemigo más."},
	"explosion": {"name": "Carga volátil", "rarity": "epica", "max": 1,
		"desc": "Los enemigos explotan al morir y dañan a los que estén cerca."},
	"congelar": {"name": "Núcleo criogénico", "rarity": "comun", "max": 2,
		"desc": "25 % de probabilidad de congelar al enemigo 2 segundos."},
	"robo_vida": {"name": "Sifón", "rarity": "rara", "max": 1,
		"desc": "Cada 15 bajas recuperas una vida."},
}

## Mejoras del agente.
const PERKS := {
	"vida": {"name": "Blindaje extra", "rarity": "comun", "max": 3,
		"desc": "+1 vida máxima y te cura una vida."},
	"velocidad": {"name": "Servos rápidos", "rarity": "comun", "max": 3,
		"desc": "+10 % de velocidad al caminar y correr."},
	"jetpack": {"name": "Turbina", "rarity": "comun", "max": 5,
		"desc": "+1 nivel de jetpack: más impulso y saltos extra."},
	"dash": {"name": "Impulsor lateral", "rarity": "rara", "max": 1,
		"desc": "Ctrl: impulso rápido hacia donde te mueves."},
}

## Habilidades activas (tecla C). Solo cabe una; elegir otra la reemplaza.
const ABILITIES := {
	"reflejo": {"name": "Reflejo", "rarity": "rara", "cooldown": 20.0,
		"desc": "C: el tiempo se pone en cámara lenta 3 segundos."},
	"emp": {"name": "Pulso EMP", "rarity": "rara", "cooldown": 15.0,
		"desc": "C: borra los disparos enemigos y aturde a los cercanos."},
	"torreta": {"name": "Torreta aliada", "rarity": "epica", "cooldown": 25.0,
		"desc": "C: despliega una torreta que dispara 12 segundos."},
}

## Armas nuevas en las cartas: solo después de superar esta cantidad de oleadas (antes, solo
## subir de nivel la que traes). Así las primeras rondas se juegan con el arma inicial.
const NEW_WEAPONS_AFTER_WAVES := 2

## Fusiones: con las dos armas en nivel 3 o más, se unen en una y liberan un espacio.
const FUSION_MIN_LEVEL := 3
const FUSIONS := {
	"trituradora": {"name": "Trituradora", "parts": ["minigun", "shotgun"], "base": "minigun",
		"desc": "Minigun + escopeta: cada disparo lanza 3 perdigones.",
		"stats": {"pellets": 3, "spread": 4.0, "damage": 0.55}},
	"rifle_riel": {"name": "Rifle de riel", "parts": ["sniper", "rifle"], "base": "sniper",
		"desc": "Francotirador + rifle: automático y atraviesa dos enemigos.",
		"stats": {"auto": true, "rate": 0.3, "pierce": 2, "kick": 0.03}},
	"espada_cohetes": {"name": "Espada de cohetes", "parts": ["sword", "bazooka"], "base": "sword",
		"desc": "Espada + bazuca: cada tajo lanza un cohete.",
		"stats": {"rocket_slash": true, "radius": 2.6}},
}
