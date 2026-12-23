extends Node
## Efectos de sonido y música (Autoload "Sfx").
## Uso: Sfx.play("shoot")   ·   Sfx.play_music()

const SOUNDS := {
	"shoot": "res://sounds/shoot.wav",
	"hit": "res://sounds/hit.wav",
	"break": "res://sounds/break.wav",
	"golden": "res://sounds/golden.wav",
	"reload_out": "res://sounds/reload_out.wav",
	"reload_in": "res://sounds/reload_in.wav",
	"empty": "res://sounds/empty.wav",
	"blip": "res://sounds/blip.wav",
	"ui_hover": "res://sounds/ui_hover.wav",
	"ui_select": "res://sounds/ui_select.wav",
	"deny": "res://sounds/deny.wav",
	"beep": "res://sounds/beep.wav",
	"go": "res://sounds/go.wav",
	"success": "res://sounds/success.wav",
	"fail": "res://sounds/fail.wav",
	"door": "res://sounds/door.wav",
	"jump": "res://sounds/jump.wav",
	"jet": "res://sounds/jet.wav",
	"land": "res://sounds/land.wav",
	"pad_launch": "res://sounds/pad_launch.wav",
	"rank_up": "res://sounds/rank_up.wav",
	"step": "res://sounds/step.wav",
	"combo": "res://sounds/combo.wav",
	"star": "res://sounds/star.wav",
	"hitmarker": "res://sounds/hitmarker.wav",
	"shoot_rifle": "res://sounds/shoot_rifle.wav",
	"sniper": "res://sounds/sniper.wav",
	"shotgun": "res://sounds/shotgun.wav",
	"rocket": "res://sounds/rocket.wav",
	"explosion": "res://sounds/explosion.wav",
	"explosion_small": "res://sounds/explosion_small.wav",
	"minigun": "res://sounds/minigun.wav",
	"spin": "res://sounds/spin.wav",
	"sword": "res://sounds/sword.wav",
	"sword_hit": "res://sounds/sword_hit.wav",
	"deflect": "res://sounds/deflect.wav",
	"charge": "res://sounds/charge.wav",
	"enemy_shot": "res://sounds/enemy_shot.wav",
	"hurt": "res://sounds/hurt.wav",
	"buy": "res://sounds/buy.wav",
	"levelup": "res://sounds/levelup.wav",
	"switch": "res://sounds/switch.wav",
	"ring": "res://sounds/ring.wav",
	"alarm": "res://sounds/alarm.wav",
	"amb_creak": "res://sounds/amb_creak.wav",
	"amb_ping": "res://sounds/amb_ping.wav",
	"amb_radio1": "res://sounds/amb_radio1.wav",
	"amb_radio2": "res://sounds/amb_radio2.wav",
	"amb_radio3": "res://sounds/amb_radio3.wav",
	"amb_whale": "res://sounds/amb_whale.wav",
	"amb_rumble": "res://sounds/amb_rumble.wav",
	"amb_beacon": "res://sounds/amb_beacon.wav",
	"bolt_loop": "res://sounds/bolt_loop.wav",
	"enemy_hum": "res://sounds/enemy_hum.wav",
	"amb_space": "res://sounds/amb_space.wav",
	"amb_station": "res://sounds/amb_station.wav",
	"amb_omega": "res://sounds/amb_omega.wav",
}
const MUSIC := {
	"main": "res://sounds/music.wav",
	"omega": "res://sounds/music_omega.wav",
}
## v1.5: capa de ACCIÓN de cada pista (mismo tempo y duración; tools/gen_music_v15.py). Suena siempre
## sincronizada con la pista base y solo sube de volumen cuando hay combate.
const MUSIC_ACTION := {
	"main": "res://sounds/music_action.wav",
	"omega": "res://sounds/music_omega_action.wav",
}
const ACTION_DB := -3.0          ## volumen de la capa de acción a tope, relativo a la música
const ACTION_BASE_DUCK_DB := -2.0   ## la pista base baja un poco cuando entra la acción

## v1.4: ambiente por escena. bed = fondo estéreo en loop; shots = sonidos sueltos en 3D alrededor;
## every = segundos entre sonidos sueltos (mín, máx); reverb = [tamaño del cuarto, mezcla, retardo ms].
const AMBIENCE := {
	"menu": {"beds": [["amb_space", -15.0]], "shots": ["amb_whale", "amb_ping"], "every": [9.0, 16.0],
		"reverb": [0.8, 0.12, 60.0]},
	"hub": {"beds": [["amb_station", -21.0], ["amb_space", -19.0]],
		"shots": ["amb_creak", "amb_ping", "amb_radio1", "amb_radio2", "amb_beacon", "amb_whale"],
		"every": [6.0, 13.0], "reverb": [0.65, 0.14, 40.0]},
	"room": {"beds": [["amb_station", -18.0]], "shots": ["amb_creak", "amb_beacon", "amb_radio3"],
		"every": [10.0, 18.0], "reverb": [0.45, 0.2, 20.0]},
	"omega": {"beds": [["amb_omega", -15.0]],
		"shots": ["amb_radio1", "amb_radio2", "amb_radio3", "amb_rumble", "amb_whale", "amb_ping"],
		"every": [5.0, 11.0], "reverb": [0.9, 0.1, 90.0]},
}

var _streams := {}

var sfx_volume_db := -4.0
var music_volume_db := -12.0

var _pool: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _next := 0
var _next3d := 0
var _music: AudioStreamPlayer
var _music_streams := {}
var _track := ""
var _beds: Array[AudioStreamPlayer] = []
var _bed_base_db: Array[float] = []
var _ambience := ""
var _amb_timer := 0.0
var _reverb: AudioEffectReverb
var _loops := {}
# v1.5: música dinámica
var _music_action: AudioStreamPlayer
var _action_streams := {}
var _action := 0.0              ## intensidad actual (0 = calma, 1 = combate)
var _action_target := 0.0
var _action_hold := 0.0         ## segundos que se mantiene la intensidad después del último evento
var _action_floor := 0.0        ## mínimo (p. ej. durante una oleada de Omega)
# v1.5: modo audífonos
var headphones := true
var _stereo_music: AudioEffectStereoEnhance
var _master_comp: AudioEffectCompressor


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	for i in 20:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	# Sonidos en 3D: se oyen de donde vienen (izquierda, derecha, atrás, lejos o cerca)
	for i in 24:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "World"
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.max_distance = 90.0
		p3.attenuation_filter_cutoff_hz = 6000.0   # lo lejano suena más apagado
		p3.attenuation_filter_db = -14.0
		p3.panning_strength = 1.0
		add_child(p3)
		_pool3d.append(p3)
	for i in 3:
		var b := AudioStreamPlayer.new()
		b.bus = "Ambience"
		add_child(b)
		_beds.append(b)
		_bed_base_db.append(-80.0)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	for track in MUSIC:
		_music_streams[track] = _looped(load(MUSIC[track]))
	for track in MUSIC_ACTION:
		if ResourceLoader.exists(MUSIC_ACTION[track]):
			_action_streams[track] = _looped(load(MUSIC_ACTION[track]))
	for key in SOUNDS:
		_streams[key] = load(SOUNDS[key])
	_music.volume_db = music_volume_db
	add_child(_music)
	_music_action = AudioStreamPlayer.new()
	_music_action.name = "MusicAction"
	_music_action.bus = "Music"
	_music_action.volume_db = -80.0
	add_child(_music_action)


## Buses: Music, SFX, World (sonidos 3D, con eco) y Ambience. En Master: compresor suave + limitador,
## así nada satura aunque suenen muchas cosas al mismo tiempo (importante con audífonos).
func _setup_buses() -> void:
	if AudioServer.get_bus_index("World") != -1:
		return
	var master := AudioServer.get_bus_index("Master")
	var comp := AudioEffectCompressor.new()
	_master_comp = comp
	comp.threshold = -12.0
	comp.ratio = 3.0
	comp.attack_us = 8000.0
	comp.release_ms = 220.0
	AudioServer.add_bus_effect(master, comp)
	var limit := AudioEffectHardLimiter.new()
	limit.ceiling_db = -1.0
	AudioServer.add_bus_effect(master, limit)
	for bus_name in ["Music", "SFX", "Ambience", "World"]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus_name)
		AudioServer.set_bus_send(i, "SFX" if bus_name == "World" else "Master")
	_reverb = AudioEffectReverb.new()
	_reverb.room_size = 0.6
	_reverb.wet = 0.14
	_reverb.dry = 1.0
	_reverb.damping = 0.55
	_reverb.spread = 1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("World"), _reverb)
	_stereo_music = AudioEffectStereoEnhance.new()
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), _stereo_music)
	var amb_rev := AudioEffectReverb.new()
	amb_rev.room_size = 0.9
	amb_rev.wet = 0.18
	amb_rev.dry = 1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Ambience"), amb_rev)


func play(sound: String, volume_db := 0.0, pitch_variation := 0.06) -> void:
	if not SOUNDS.has(sound):
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _streams[sound]
	p.volume_db = sfx_volume_db + volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	p.play()


## v1.4: sonido en un punto del mundo (3D). unit = distancia a la que suena a volumen normal.
func play_at(sound: String, position: Vector3, volume_db := 0.0, pitch_variation := 0.06, unit := 8.0) -> void:
	if not SOUNDS.has(sound) or get_viewport().get_camera_3d() == null:
		play(sound, volume_db - 4.0, pitch_variation)   # sin cámara 3D (menú): sonido normal
		return
	var p := _pool3d[_next3d]
	_next3d = (_next3d + 1) % _pool3d.size()
	p.stream = _streams[sound]
	p.global_position = position
	p.unit_size = unit
	p.volume_db = sfx_volume_db + volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	p.play()


## v1.4: sonido en loop pegado a un objeto que se mueve (disparos enemigos, motores). Con efecto Doppler.
func attach_loop(parent: Node3D, sound: String, volume_db := 0.0, unit := 4.0) -> AudioStreamPlayer3D:
	if not SOUNDS.has(sound):
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = loop_stream(sound)
	p.bus = "World"
	p.unit_size = unit
	p.max_distance = 60.0
	p.volume_db = sfx_volume_db + volume_db
	p.attenuation_filter_cutoff_hz = 7000.0
	p.attenuation_filter_db = -16.0
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	p.pitch_scale = randf_range(0.94, 1.06)
	p.autoplay = true
	parent.add_child(p)
	return p


## Copia de un sonido con loop activado (sin cortes).
func loop_stream(sound: String) -> AudioStream:
	if _loops.has(sound):
		return _loops[sound]
	var s: AudioStream = _streams.get(sound)
	if s is AudioStreamWAV:
		var w := (s as AudioStreamWAV).duplicate() as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(round(w.get_length() * w.mix_rate))
		s = w
	_loops[sound] = s
	return s


## v1.4: ambiente de la escena ("menu", "hub", "room", "omega"). Cambia con un fundido suave.
func set_ambience(profile: String) -> void:
	if profile == _ambience or not AMBIENCE.has(profile):
		return
	_ambience = profile
	var cfg: Dictionary = AMBIENCE[profile]
	var beds: Array = cfg["beds"]
	for i in _beds.size():
		var b := _beds[i]
		var tw := create_tween()
		if i < beds.size():
			var stream := loop_stream(beds[i][0])
			_bed_base_db[i] = float(beds[i][1])
			if b.stream != stream or not b.playing:
				b.stream = stream
				b.volume_db = -60.0
				b.play(randf() * 10.0)
			tw.tween_property(b, "volume_db", _bed_base_db[i] + sfx_volume_db, 2.0)
		else:
			_bed_base_db[i] = -80.0
			tw.tween_property(b, "volume_db", -60.0, 1.5)
			tw.tween_callback(b.stop)
	var rv: Array = cfg["reverb"]
	if _reverb:
		_reverb.room_size = rv[0]
		_reverb.wet = rv[1]
		_reverb.predelay_msec = rv[2]
	_amb_timer = randf_range(2.0, 5.0)


func _process(delta: float) -> void:
	_update_action_music(delta)
	if _ambience == "" or get_tree().paused:
		return
	_amb_timer -= delta
	if _amb_timer > 0.0:
		return
	var cfg: Dictionary = AMBIENCE[_ambience]
	_amb_timer = randf_range(cfg["every"][0], cfg["every"][1])
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# Sonido suelto en algún punto alrededor (lejos, a cualquier lado, a veces arriba)
	var a := randf() * TAU
	var dist := randf_range(16.0, 38.0)
	var pos := cam.global_position + Vector3(cos(a) * dist, randf_range(-2.0, 10.0), sin(a) * dist)
	var shots: Array = cfg["shots"]
	play_at(shots.pick_random(), pos, -9.0, 0.08, 14.0)


## Pista "main" (academia) u "omega" (simulación secreta). Si ya suena, no se reinicia.
func play_music(track := "main") -> void:
	_action_floor = 0.0   # escena nueva: se quita cualquier "oleada" que se haya quedado
	if _track == track and _music.playing:
		return
	_track = track
	_music.stream = _music_streams.get(track, _music_streams["main"])
	_music_action.stream = _action_streams.get(track)
	_action = 0.0
	_action_target = 0.0
	_action_hold = 0.0
	_action_floor = 0.0
	_music_action.volume_db = -80.0
	# las dos capas arrancan en el mismo cuadro y duran lo mismo: quedan sincronizadas
	_music.play()
	if _music_action.stream:
		_music_action.play()


## v1.5: algo de acción pasó (disparar, recibir daño, oleada). strength 0-1; hold = segundos que se
## mantiene antes de calmarse. La música sube de golpe y baja despacio.
func notify_action(strength := 0.6, hold := 4.0) -> void:
	_action_target = maxf(_action_target, clampf(strength, 0.0, 1.0))
	_action_hold = maxf(_action_hold, hold)


## v1.5: intensidad mínima mientras dure algo (p. ej. una oleada). 0 para quitarla.
func set_action_floor(value: float) -> void:
	_action_floor = clampf(value, 0.0, 1.0)


func action_level() -> float:
	return _action


func _update_action_music(delta: float) -> void:
	if _music_action == null:
		return
	_action_hold = maxf(_action_hold - delta, 0.0)
	if _action_hold <= 0.0:
		_action_target = move_toward(_action_target, 0.0, delta * 0.25)
	var target := maxf(_action_target, _action_floor)
	# entra rápido (0.4 s) y sale lento (unos 3 s)
	var speed := 2.5 if target > _action else 0.35
	_action = move_toward(_action, target, delta * speed)
	var curve := sqrt(_action)
	_music_action.volume_db = -80.0 if _action < 0.01 else \
			music_volume_db + ACTION_DB + linear_to_db(maxf(curve, 0.001))
	_music.volume_db = music_volume_db + ACTION_BASE_DUCK_DB * _action
	# si por algo se desfasaron (p. ej. la ventana se congeló), se vuelven a alinear
	if _music_action.playing and _music.playing and _music_action.stream and _music.stream:
		var diff := absf(_music_action.get_playback_position() - _music.get_playback_position())
		if diff > 0.08 and diff < _music.stream.get_length() - 0.08:
			_music_action.seek(_music.get_playback_position())


## Copia de una pista con loop sin cortes (antes se repetía al terminar, con un pequeño hueco).
func _looped(s: AudioStream) -> AudioStream:
	if s is AudioStreamWAV:
		var w := (s as AudioStreamWAV).duplicate() as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(round(w.get_length() * w.mix_rate))
		return w
	return s


## v1.5: modo audífonos (opción). Con audífonos: música más ancha, sonidos 3D bien separados a los
## lados y compresión más suave (más dinámica). Con bocinas: estéreo más cerrado para que no se pierda
## nada si están juntas, y compresión un poco más fuerte para oírlo todo en un salón.
func set_headphones(on: bool) -> void:
	headphones = on
	if _stereo_music:
		_stereo_music.pan_pullout = 1.35 if on else 0.8
	if _master_comp:
		_master_comp.ratio = 2.5 if on else 4.0
		_master_comp.threshold = -10.0 if on else -14.0
	for p3 in _pool3d:
		p3.panning_strength = 1.0 if on else 0.6
		p3.attenuation_filter_db = -14.0 if on else -8.0


## Volúmenes de 0 a 1 (los usa el menú de opciones).
func set_volumes(music: float, sfx: float) -> void:
	music_volume_db = linear_to_db(maxf(music, 0.001)) - 8.0
	sfx_volume_db = linear_to_db(maxf(sfx, 0.001)) - 2.5
	_music.volume_db = music_volume_db + ACTION_BASE_DUCK_DB * _action
	for i in _beds.size():
		if _beds[i].playing:
			_beds[i].volume_db = _bed_base_db[i] + sfx_volume_db
