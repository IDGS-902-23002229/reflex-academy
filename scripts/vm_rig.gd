extends RefCounted
## Brazos, manos y animaciones de 1ª persona (v1.2).
##
## - Construye los brazos (guantes, antebrazos y brazos con IK de dos huesos) dentro del ViewModel.
## - Cada arma tiene puntos de agarre para la mano derecha y la izquierda ("RightGrip" / "LeftGrip").
## - Clips por fotogramas clave (curvas Catmull-Rom): sacar el arma, recargar (distinta por arma),
##   bombear la escopeta, cerrojo del francotirador, inspeccionar (tecla F) y tajos de la espada.
## - Retroceso con resortes (física amortiguada), estela de la espada y zumbido del sable
##   que cambia de tono según qué tan rápido la mueves.
## Los eventos de los clips (sonidos, expulsar el cargador, recargar) llaman a player._vm_event().

const ARMOR_DARK := preload("res://materials/armor_dark.tres")
const ARMOR_WHITE := preload("res://materials/armor_white.tres")
const ACCENT := preload("res://materials/paint_orange.tres")
const V0 := Vector3.ZERO
const VM_HIP := Vector3(0.2, -0.21, -0.58)
const VM_ADS := Vector3(0.09, -0.17, -0.5)
const VM_ADS_SNIPER := Vector3(0.0, -0.205, -0.42)
## Hombros (espacio del ViewModel): fuera de la pantalla, abajo y a los lados.
const SHOULDER_R := Vector3(0.34, -0.62, 0.22)
const SHOULDER_L := Vector3(-0.36, -0.64, 0.16)
const FOREARM := 0.62
const UPPER_ARM := 0.58
const HAND_SCALE := 1.45   ## las armas son grandes (estilo caricatura): las manos también
const WRIST := Vector3(0.03, -0.1, 0.036) * HAND_SCALE
const BASIS_UNDER := Basis(Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0))  ## mano bajo un guardamanos
const BASIS_TOP := Basis(Vector3(0, -1, 0), Vector3(0, 0, -1), Vector3(1, 0, 0))   ## mano sobre una manija

## Retroceso por arma: [atrás, arriba, lado, giro] (impulsos de los resortes).
const BOLT_BASE := Vector3(-0.04, 0.035, 0.07)
## Ajuste de posición por arma (las grandes van más lejos para no tapar la vista)
const WEAPON_OFFSET := {"sniper": Vector3(0.0, 0.0, -0.06), "shotgun": Vector3(0.0, 0.0, -0.05),
	"bazooka": Vector3(0.1, 0.1, 0.2), "minigun": Vector3(0.03, -0.01, -0.16), "rifle": Vector3(0, 0, -0.03)}
const KICK := {
	"blaster": [0.55, 2.2, 0.5, 1.2], "rifle": [0.32, 1.1, 0.6, 0.8], "sniper": [1.3, 4.5, 0.8, 2.0],
	"shotgun": [1.2, 4.0, 1.0, 2.4], "bazooka": [1.5, 3.6, 0.6, 1.0], "minigun": [0.14, 0.45, 0.5, 0.4],
}

var p: CharacterBody3D
var vm: Node3D
var gun: Node3D
var hand_r: Node3D
var hand_l: Node3D
var fore_r: Node3D
var upper_r: Node3D
var fore_l: Node3D
var upper_l: Node3D
var grips := {}          ## id -> {"r": Node3D, "l": Node3D}
var parts := {}          ## id -> {"node": Node3D, "base": Vector3}
var bolt: Node3D = null
var pump: Node3D = null
var blades := []         ## [blade, core, blade_tp, core_tp]
var hilt: Node3D = null

# Clip actual
var clip := {}
var clip_name := ""
var clip_t := 0.0
var clip_len := 1.0
var _next_event := 0
var _swing_variant := 0
var time_scale := 1.0     ## 0 = congela el clip (solo para capturas de prueba)

# Salidas suavizadas
var o_pos := V0
var o_rot := V0
var o_lw := 0.0
var o_lp := V0
var o_lr := V0
var o_pump := 0.0
var o_bolt := Vector2.ZERO
var blade := 1.0
var _part_attached := false
var _part_visible := true

# Resortes del retroceso
var rp := V0
var rv := V0
var ap := V0
var av := V0

# Movimiento procedural
var _pos := VM_HIP
var _sway := Vector2.ZERO
var _sprint := 0.0
var _strafe := 0.0        ## v1.5: inclinación del arma al caminar de lado
var _air := 0.0           ## v1.5: el arma se queda atrás al subir y al caer
var _block := 0.0

# Estela y zumbido de la espada
var trail_mesh: ImmediateMesh
var trail_inst: MeshInstance3D
var _trail := []         ## [base, tip, edad]
var _last_tip := V0
var hum: AudioStreamPlayer
var hum_swing: AudioStreamPlayer
var _tip_speed := 0.0


func setup(player: CharacterBody3D) -> void:
	p = player
	vm = p.view_model
	gun = p.vm_gun
	for old in ["Glove", "Cuff", "Sleeve"]:
		var n := gun.get_node_or_null(old)
		if n:
			n.free()
	_build_grips()
	var arms := Node3D.new()
	arms.name = "Arms"
	vm.add_child(arms)
	hand_r = _make_hand(1.0)
	hand_l = _make_hand(-1.0)
	arms.add_child(hand_r)
	arms.add_child(hand_l)
	fore_r = _make_segment(0.054, 0.07, true)
	upper_r = _make_segment(0.074, 0.08, false)
	fore_l = _make_segment(0.054, 0.07, true)
	upper_l = _make_segment(0.074, 0.08, false)
	for n in [fore_r, upper_r, fore_l, upper_l]:
		arms.add_child(n)
	_build_trail()
	_build_audio()


# ------------------------------------------------------------------ CONSTRUCCIÓN
func _mi(parent: Node3D, mesh: Mesh, mat: Material, pos := V0, rot_deg := V0, scl := Vector3.ONE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation_degrees = rot_deg
	m.scale = scl
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


func _cap(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 12
	c.rings = 4
	return c


func _cyl(r1: float, r2: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r1
	c.bottom_radius = r2
	c.height = h
	c.radial_segments = 14
	c.rings = 1
	return c


## Puño con guante. El mango pasa por el eje Y local; los dedos lo rodean por -Z;
## el dorso de la mano queda hacia +X (derecha) o -X (izquierda).
func _make_hand(side: float) -> Node3D:
	var root := Node3D.new()
	root.name = "HandR" if side > 0 else "HandL"
	var h := Node3D.new()
	h.scale = Vector3.ONE * HAND_SCALE
	root.add_child(h)
	# dedos (cuatro falanges curvadas alrededor del mango)
	for i in 4:
		var y := 0.034 - i * 0.022
		_mi(h, _cap(0.0125, 0.07 - absf(i - 1.5) * 0.006), ARMOR_DARK, Vector3(-0.004 * side, y, -0.03),
				Vector3(0, 0, 90))
		_mi(h, _cap(0.0118, 0.04), ARMOR_DARK, Vector3(-0.034 * side, y, -0.008), Vector3(90, 0, 0))
	# palma y dorso
	_mi(h, _box(0.034, 0.094, 0.07), ARMOR_DARK, Vector3(0.036 * side, -0.002, 0.004))
	_mi(h, _box(0.012, 0.078, 0.058), ARMOR_WHITE, Vector3(0.056 * side, 0.0, -0.004))
	_mi(h, _box(0.014, 0.05, 0.03), ACCENT, Vector3(0.06 * side, 0.005, -0.004))
	# nudillos
	_mi(h, _box(0.026, 0.09, 0.016), ARMOR_WHITE, Vector3(0.018 * side, 0.0, -0.046))
	# pulgar
	_mi(h, _cap(0.0135, 0.065), ARMOR_DARK, Vector3(-0.028 * side, 0.04, 0.012), Vector3(-35, 0, 25 * side))
	# muñeca y puño de la manga
	_mi(h, _cyl(0.032, 0.036, 0.05), ARMOR_DARK, Vector3(0.03 * side, -0.07, 0.026), Vector3(-20, 0, 0))
	_mi(h, _cyl(0.04, 0.04, 0.03), ACCENT, Vector3(0.032 * side, -0.098, 0.036), Vector3(-20, 0, 0))
	return root


## Segmento de brazo a lo largo de -Z (de 0 a -1); se estira con scale.z.
func _make_segment(r1: float, r2: float, forearm: bool) -> Node3D:
	var seg := Node3D.new()
	_mi(seg, _cyl(r1, r2, 1.0), ARMOR_DARK, Vector3(0, 0, -0.5), Vector3(90, 0, 0))
	if forearm:
		# placa blindada, franja del color del traje y codera
		_mi(seg, _box(0.085, 0.045, 0.55), ARMOR_WHITE, Vector3(0, 0.05, -0.45))
		_mi(seg, _box(0.09, 0.016, 0.26), ACCENT, Vector3(0, 0.076, -0.42))
		_mi(seg, _cyl(0.074, 0.074, 0.05), ACCENT, Vector3(0, 0, -0.97), Vector3(90, 0, 0))
	else:
		_mi(seg, _box(0.12, 0.06, 0.5), ARMOR_WHITE, Vector3(0, 0.06, -0.45))
	return seg


func _marker(parent: Node3D, pos: Vector3, basis: Basis) -> Node3D:
	var m := Node3D.new()
	m.transform = Transform3D(basis, pos)
	parent.add_child(m)
	return m


func _euler_basis(deg: Vector3) -> Basis:
	return Basis.from_euler(deg * PI / 180.0)


func _build_grips() -> void:
	var pistol := _euler_basis(Vector3(-15, 0, 0))
	for id in Game.WEAPON_ORDER:
		var w: Node3D = gun.get_node("W_" + id)
		var g := {}
		match id:
			"blaster":
				g["r"] = _marker(w, Vector3(0, -0.1, 0.07), pistol)
				g["l"] = _marker(w, Vector3(-0.03, -0.14, 0.05), _euler_basis(Vector3(-20, 35, 15)))
			"rifle":
				g["r"] = _marker(w, Vector3(0, -0.1, 0.06), pistol)
				g["l"] = _marker(w, Vector3(0.0, -0.065, -0.42), BASIS_UNDER * _euler_basis(Vector3(0, 0, 0)))
			"sniper":
				g["r"] = _marker(w, Vector3(0, -0.1, 0.07), pistol)
				g["l"] = _marker(w, Vector3(0.0, -0.075, -0.3), BASIS_UNDER)
			"shotgun":
				g["r"] = _marker(w, Vector3(0, -0.1, 0.06), pistol)
				pump = Node3D.new()
				pump.name = "PumpRig"
				w.add_child(pump)
				for n in ["Pump", "GlowPump"]:
					var part: Node3D = w.get_node_or_null(n)
					if part:
						part.reparent(pump, false)
				g["l"] = _marker(pump, Vector3(0.0, -0.085, -0.36), BASIS_UNDER)
			"bazooka":
				g["r"] = _marker(w, Vector3(0, -0.06, 0.0), _euler_basis(Vector3(-10, 0, 0)))
				g["l"] = _marker(w, Vector3(0, -0.05, -0.32), _euler_basis(Vector3(-5, 0, 0)))
			"minigun":
				g["r"] = _marker(w, Vector3(0, -0.1, 0.1), pistol)
				g["l"] = _marker(w, Vector3(0.0, -0.075, -0.1), BASIS_UNDER)
			"sword":
				hilt = w.get_node("Hilt")
				g["r"] = _marker(hilt, Vector3(0, 0.05, 0), Basis())
				g["l"] = _marker(hilt, Vector3(0, -0.058, 0), Basis())
				blades = [hilt.get_node("Blade"), hilt.get_node("BladeCore")]
		grips[id] = g
		var slot: Node3D = w.get_node_or_null("CellSlot")
		if slot:
			parts[id] = {"node": slot, "base": slot.position}
	# Cerrojo del francotirador (lo mueve la mano izquierda)
	var sniper: Node3D = gun.get_node("W_sniper")
	bolt = Node3D.new()
	bolt.name = "BoltRig"
	bolt.position = BOLT_BASE
	sniper.add_child(bolt)
	_mi(bolt, _cyl(0.009, 0.009, 0.06), ARMOR_DARK, Vector3(-0.03, 0, 0), Vector3(0, 0, 90))
	_mi(bolt, SphereMesh.new(), ARMOR_WHITE, Vector3(-0.065, 0, 0), V0, Vector3.ONE * 0.034)
	_mi(bolt, _box(0.03, 0.03, 0.09), ARMOR_DARK, Vector3(0.0, 0.0, 0.0))
	# Hoja de la espada de 3ª persona
	var tp_hilt: Node3D = p.tp_weapons.get_node_or_null("W_sword/Hilt")
	if tp_hilt:
		blades.append(tp_hilt.get_node("Blade"))
		blades.append(tp_hilt.get_node("BladeCore"))


func _build_trail() -> void:
	trail_mesh = ImmediateMesh.new()
	trail_inst = MeshInstance3D.new()
	trail_inst.mesh = trail_mesh
	trail_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	trail_inst.material_override = mat
	vm.add_child(trail_inst)


func _build_audio() -> void:
	hum = AudioStreamPlayer.new()
	hum.stream = _loop_stream("res://sounds/saber_hum.wav")
	p.add_child(hum)
	hum_swing = AudioStreamPlayer.new()
	hum_swing.stream = _loop_stream("res://sounds/saber_swing_loop.wav")
	p.add_child(hum_swing)


func _loop_stream(path: String) -> AudioStream:
	var s: AudioStream = load(path)
	if s is AudioStreamWAV:
		var w := (s as AudioStreamWAV).duplicate() as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(round(w.get_length() * w.mix_rate))
		return w
	return s


# ------------------------------------------------------------------ API
func on_equip(id: String, instant: bool) -> void:
	# v1.5: borrar también la malla de la estela. Antes solo se vaciaba la lista y, como la estela
	# vive pegada a la cámara, el último trazo del sable se quedaba congelado en pantalla al cambiar
	# de arma rápido después de un tajo.
	_trail.clear()
	_tip_speed = 0.0
	_draw_trail()
	if id != "sword":
		blade = 0.0
	if instant:
		stop()
		blade = 1.0
		return
	play("draw")


func on_fire(id: String) -> void:
	var k: Array = KICK.get(id, [0.5, 2.0, 0.5, 1.0])
	var ads := 0.55 if p.aiming else 1.0
	rv.z += float(k[0]) * ads
	av.x += float(k[1]) * ads
	av.y += randf_range(-1.0, 1.0) * float(k[2]) * ads
	av.z += randf_range(-1.0, 1.0) * float(k[3]) * ads
	if clip_name != "" and clip_name != "pump" and clip_name != "bolt":
		stop()
	if p.ammo > 0:
		if id == "shotgun":
			play("pump", minf(0.55, Game.fire_interval(id) * 0.9))
		elif id == "sniper":
			play("bolt", minf(0.8, Game.fire_interval(id) * 0.92))


func swing() -> void:
	_swing_variant = (_swing_variant + 1 + randi() % 2) % 3
	play("swing%d" % _swing_variant, maxf(Game.fire_interval("sword") * 0.95, 0.3))


func deflect_kick() -> void:
	av.x += 2.5
	rv.z += 0.6


func stop() -> void:
	clip = {}
	clip_name = ""


func is_playing(name: String) -> bool:
	return clip_name == name


func play(name: String, length := -1.0) -> void:
	var c := _make_clip(name, p.weapon)
	if c.is_empty():
		return
	clip = c
	clip_name = name
	clip_t = 0.0
	clip_len = length if length > 0.0 else float(c.get("len", 1.0))
	_next_event = 0


# ------------------------------------------------------------------ CURVAS
## Interpolación Hermite (Catmull-Rom con tiempos irregulares).
func _sample(keys: Array, t: float, zero: Variant) -> Variant:
	var n := keys.size()
	if n == 0:
		return zero
	if t <= float(keys[0][0]):
		return keys[0][1]
	if t >= float(keys[n - 1][0]):
		return keys[n - 1][1]
	var i := 0
	while i < n - 2 and t > float(keys[i + 1][0]):
		i += 1
	var t0 := float(keys[i][0])
	var t1 := float(keys[i + 1][0])
	var p0: Variant = keys[i][1]
	var p1: Variant = keys[i + 1][1]
	var dt := maxf(t1 - t0, 0.0001)
	var m0: Variant = zero
	var m1: Variant = zero
	if i > 0:
		m0 = (p1 - keys[i - 1][1]) / maxf(t1 - float(keys[i - 1][0]), 0.0001) * 0.85
	if i + 2 < n:
		m1 = (keys[i + 2][1] - p0) / maxf(float(keys[i + 2][0]) - t0, 0.0001) * 0.85
	var u := (t - t0) / dt
	var u2 := u * u
	var u3 := u2 * u
	return p0 * (2 * u3 - 3 * u2 + 1) + m0 * dt * (u3 - 2 * u2 + u) + p1 * (-2 * u3 + 3 * u2) \
			+ m1 * dt * (u3 - u2)


func _step(keys: Array, t: float, default: float) -> float:
	var v := default
	for k in keys:
		if t >= float(k[0]):
			v = float(k[1])
	return v


# ------------------------------------------------------------------ ACTUALIZACIÓN
func update(delta: float) -> void:
	_advance_clip(delta)
	_update_saber_audio(delta)
	vm.visible = p._hidden_mode == 1 and not p.scoped
	if not vm.visible:
		p._look_delta = Vector2.ZERO
		_trail.clear()
		_draw_trail()
		return
	_update_springs(delta)
	_update_gun(delta)
	_update_parts()
	_update_hands()
	_update_trail(delta)


func _advance_clip(delta: float) -> void:
	var target_pos := V0
	var target_rot := V0
	var target_lw := 0.0
	var target_lp := V0
	var target_lr := V0
	var target_pump := 0.0
	var target_bolt := Vector2.ZERO
	var has_lp := false
	_part_attached = false
	_part_visible = true
	if not clip.is_empty():
		clip_t += delta * time_scale
		var u := clip_t / maxf(clip_len, 0.01)
		var events: Array = clip.get("events", [])
		while _next_event < events.size() and u >= float(events[_next_event][0]):
			p._vm_event(String(events[_next_event][1]))
			_next_event += 1
		target_pos = _sample(clip.get("pos", []), u, V0)
		target_rot = _sample(clip.get("rot", []), u, V0)
		target_lw = clampf(_sample(clip.get("lw", []), u, 0.0), 0.0, 1.0)
		if clip.has("lp"):
			has_lp = true
			target_lp = _sample(clip["lp"], u, V0)
			target_lr = _sample(clip.get("lr", []), u, V0)
		target_pump = _sample(clip.get("pump", []), u, 0.0)
		target_bolt = Vector2(_sample(clip.get("bolt_r", []), u, 0.0), _sample(clip.get("bolt_z", []), u, 0.0))
		if clip.has("blade"):
			blade = clampf(_sample(clip["blade"], u, 1.0), 0.0, 1.2)
		_part_attached = _step(clip.get("pa", []), u, 0.0) > 0.5
		_part_visible = _step(clip.get("pv", []), u, 1.0) > 0.5
		if u >= 1.0:
			stop()
	elif p.weapon == "sword":
		blade = move_toward(blade, 1.0, delta * 3.0)
	var k := 1.0 - exp(-28.0 * delta)
	o_pos = o_pos.lerp(target_pos, k)
	o_rot = o_rot.lerp(target_rot, k)
	o_lw = lerpf(o_lw, target_lw, k)
	if has_lp:
		o_lp = target_lp if o_lw < 0.02 else o_lp.lerp(target_lp, k)
		o_lr = target_lr if o_lw < 0.02 else o_lr.lerp(target_lr, k)
	o_pump = lerpf(o_pump, target_pump, k)
	o_bolt = o_bolt.lerp(target_bolt, k)


func _update_springs(delta: float) -> void:
	var dt := minf(delta, 1.0 / 30.0)
	# posición: rígido y amortiguado; rotación: rebota un poco
	var acc := -rp * 260.0 - rv * 24.0
	rv += acc * dt
	rp += rv * dt
	var acc_r := -ap * 190.0 - av * 15.0
	av += acc_r * dt
	ap += av * dt


func _update_gun(delta: float) -> void:
	var hspeed := Vector2(p.velocity.x, p.velocity.z).length()
	var on_floor: bool = p.is_on_floor()
	var move := clampf(hspeed / p.walk_speed, 0.0, 1.3) if on_floor else 0.0
	var target_sway := Vector2(clampf(-p._look_delta.x * 0.0012, -0.05, 0.05),
			clampf(p._look_delta.y * 0.0012, -0.05, 0.05))
	p._look_delta = Vector2.ZERO
	_sway = _sway.lerp(target_sway, 1.0 - exp(-10.0 * delta))
	var melee: bool = p.is_melee()
	var ads_on: bool = p.aiming and not melee
	var ads_target := VM_ADS_SNIPER if p.weapon == "sniper" else VM_ADS
	var hip: Vector3 = VM_HIP + WEAPON_OFFSET.get(p.weapon, V0)
	_pos = _pos.lerp(ads_target if ads_on else hip, 1.0 - exp(-16.0 * delta))
	p._vm_land = lerpf(p._vm_land, 0.0, 1.0 - exp(-7.0 * delta))
	_block = lerpf(_block, 1.0 if p.blocking else 0.0, 1.0 - exp(-14.0 * delta))
	var running: bool = p.sprinting and hspeed > p.walk_speed + 0.5 and on_floor and clip_name == ""
	_sprint = lerpf(_sprint, 1.0 if running else 0.0, 1.0 - exp(-9.0 * delta))
	var ads := 0.3 if ads_on else 1.0
	# v1.5: al caminar de lado el arma se inclina hacia ese lado; en el aire se queda un poco atrás
	# del movimiento (sube al caer, baja al subir). Se siente más pesada y con más vida.
	var right: Vector3 = p.cam_yaw.global_basis.x
	var side_v := clampf(right.dot(p.velocity) / p.walk_speed, -1.3, 1.3) if on_floor else 0.0
	_strafe = lerpf(_strafe, side_v, 1.0 - exp(-8.0 * delta))
	var air_v := 0.0 if on_floor else clampf(-p.velocity.y * 0.0035, -0.035, 0.035)
	_air = lerpf(_air, air_v, 1.0 - exp(-10.0 * delta))
	var stride: float = p._stride
	var t: float = p._time
	# caminar: figura de 8; respirar; correr: el arma se inclina hacia el pecho
	var bob := Vector3(sin(stride) * 0.016, -absf(cos(stride)) * 0.018, 0.0) * move * ads
	var breathe := Vector3(sin(t * 0.8) * 0.002, sin(t * 1.6) * 0.004, 0.0) * ads
	var pos: Vector3 = _pos + bob + breathe + Vector3(_sway.x, _sway.y, 0.0) * ads \
			+ Vector3(-0.05 * _sprint, -0.06 * _sprint - 0.06 * p._vm_land, 0.02 * _sprint) \
			+ Vector3(-0.17 * _block, 0.07 * _block, 0.02 * _block) + o_pos + rp * 0.06 \
			+ Vector3(-0.012 * _strafe, _air, 0.0) * ads
	var rot := Vector3(
			-0.4 * _sprint - _sway.y * 1.5 * ads + ap.x * 0.05 + 0.08 * p._vm_land,
			0.05 + 0.6 * _sprint + _sway.x * 2.0 * ads + ap.y * 0.04,
			sin(stride) * 0.025 * move + 0.25 * _sprint + 1.2 * _block + ap.z * 0.04 - 0.07 * _strafe * ads) + o_rot
	gun.position = pos
	gun.rotation = rot


func _update_parts() -> void:
	var id: String = p.weapon
	if pump:
		pump.position = Vector3(0, 0, o_pump)
	if bolt:
		bolt.rotation = Vector3(0, 0, -o_bolt.x)
		bolt.position = BOLT_BASE + Vector3(0, 0, o_bolt.y)
	# hoja del sable: se extiende desde el emisor
	for b in blades:
		var node := b as Node3D
		var len := maxf(blade, 0.001)
		node.scale = Vector3(1, len, 1)
		node.position = Vector3(0, 0.18 + 0.5 * len, 0)
		node.visible = blade > 0.02
	if not parts.has(id):
		return
	var info: Dictionary = parts[id]
	var node: Node3D = info["node"]
	var base: Vector3 = info["base"]
	var show_part := _part_visible
	if id == "bazooka" and not _part_attached and clip_name != "reload":
		show_part = p.ammo > 0   # el cohete solo se ve si está cargado
	node.visible = show_part
	if _part_attached:
		var grab: Vector3 = clip.get("grab", base)
		node.position = base + (o_lp - grab)
	else:
		node.position = base


func _update_hands() -> void:
	var id: String = p.weapon
	var g: Dictionary = grips[id]
	var gun_xf := gun.global_transform
	var gun_inv := gun_xf.affine_inverse()
	var r_marker: Node3D = g["r"]
	var l_marker: Node3D = g["l"]
	hand_r.global_transform = r_marker.global_transform
	# mano izquierda: mezcla entre el agarre del arma y la pose libre del clip (espacio del arma)
	var sup := gun_inv * l_marker.global_transform
	var free := Transform3D(Basis.from_euler(o_lr), o_lp)
	var w := o_lw
	var lx := sup
	if w > 0.001:
		var q := sup.basis.get_rotation_quaternion().slerp(free.basis.get_rotation_quaternion(), w)
		lx = Transform3D(Basis(q), sup.origin.lerp(free.origin, w))
	hand_l.global_transform = gun_xf * lx
	# antebrazo + brazo (IK de dos huesos) desde la muñeca hasta el hombro
	var vm_inv := vm.global_transform.affine_inverse()
	_solve_arm(vm_inv * (hand_r.global_transform * WRIST), SHOULDER_R + o_pos * 0.4, fore_r, upper_r, 1.0)
	_solve_arm(vm_inv * (hand_l.global_transform * (WRIST * Vector3(-1, 1, 1))), SHOULDER_L + o_pos * 0.2,
			fore_l, upper_l, -1.0)


func _solve_arm(wrist: Vector3, shoulder: Vector3, fore: Node3D, upper: Node3D, side: float) -> void:
	var to_s := shoulder - wrist
	var d := to_s.length()
	var a := FOREARM
	var b := UPPER_ARM
	var stretch := 1.0
	if d > (a + b) * 0.995:
		stretch = d / ((a + b) * 0.995)
		a *= stretch
		b *= stretch
	d = maxf(d, 0.05)
	var dir := to_s / d
	# codo: ley de cosenos y un vector polo hacia abajo y hacia afuera
	var x := (a * a - b * b + d * d) / (2.0 * d)
	var h := sqrt(maxf(a * a - x * x, 0.0))
	var pole := Vector3(0.6 * side, -1.0, 0.25).normalized()
	var perp := (pole - dir * pole.dot(dir)).normalized()
	var elbow := wrist + dir * x + perp * h
	_place_segment(fore, wrist, elbow)
	_place_segment(upper, elbow, shoulder)


func _place_segment(seg: Node3D, from: Vector3, to: Vector3) -> void:
	var v := to - from
	var l := v.length()
	if l < 0.001:
		return
	var up := Vector3.UP if absf(v.normalized().y) < 0.95 else Vector3.RIGHT
	seg.transform = Transform3D(Basis.looking_at(v / l, up), from)
	seg.scale = Vector3(1, 1, l)


# ------------------------------------------------------------------ ESPADA: ESTELA Y ZUMBIDO
func _update_trail(delta: float) -> void:
	if p.weapon != "sword" or blade < 0.5 or hilt == null:
		if not _trail.is_empty():
			_trail.clear()
			_draw_trail()
		return
	var vm_inv := vm.global_transform.affine_inverse()
	var base: Vector3 = vm_inv * (hilt.global_transform * Vector3(0, 0.3, 0))
	var tip: Vector3 = vm_inv * (hilt.global_transform * Vector3(0, 0.18 + blade, 0))
	if delta > 0.0:
		_tip_speed = lerpf(_tip_speed, tip.distance_to(_last_tip) / delta, 0.5)
	_last_tip = tip
	for s in _trail:
		s[2] += delta
	while not _trail.is_empty() and float(_trail[0][2]) > 0.11:
		_trail.pop_front()
	if _tip_speed > 2.5:
		_trail.append([base, tip, 0.0])
	_draw_trail()


func _draw_trail() -> void:
	trail_mesh.clear_surfaces()
	if _trail.size() < 2:
		return
	var col := Game.energy_color()
	trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for s in _trail:
		var a := clampf(1.0 - float(s[2]) / 0.11, 0.0, 1.0) * 0.55
		trail_mesh.surface_set_color(Color(col.r, col.g, col.b, a * 0.4))
		trail_mesh.surface_add_vertex(s[0])
		trail_mesh.surface_set_color(Color(col.r * 0.6 + 0.4, col.g * 0.6 + 0.4, col.b * 0.6 + 0.4, a))
		trail_mesh.surface_add_vertex(s[1])
	trail_mesh.surface_end()


func _update_saber_audio(delta: float) -> void:
	var on: bool = p.weapon == "sword" and blade > 0.35 and not p.get_tree().paused
	if not on:
		if hum.playing:
			hum.stop()
			hum_swing.stop()
		return
	if not hum.playing:
		hum.play()
		hum_swing.play()
	var sp := clampf((_tip_speed - 0.8) / 7.0, 0.0, 1.0) if vm.visible else 0.0
	var base_db: float = Sfx.sfx_volume_db
	hum.volume_db = base_db - 11.0 + 3.0 * sp + linear_to_db(clampf(blade, 0.05, 1.0))
	hum.pitch_scale = 1.0 + 0.05 * sp
	hum_swing.volume_db = base_db + lerpf(-45.0, -3.0, pow(sp, 0.6))
	hum_swing.pitch_scale = lerpf(lerpf(0.92, 1.35, sp), hum_swing.pitch_scale, exp(-12.0 * delta))


# ------------------------------------------------------------------ CLIPS
func _support(id: String) -> Transform3D:
	var l_marker: Node3D = grips[id]["l"]
	return gun.global_transform.affine_inverse() * l_marker.global_transform


func _make_clip(name: String, id: String) -> Dictionary:
	if not grips.has(id):
		return {}
	var sup := _support(id)
	var s0 := sup.origin
	var sr := sup.basis.get_euler()
	match name:
		"draw":
			var c := {
				"len": 0.55 if id != "sword" else 0.7,
				"pos": [[0.0, Vector3(0.02, -0.32, 0.12)], [0.55, Vector3(0.0, 0.012, -0.01)], [0.8, V0], [1.0, V0]],
				"rot": [[0.0, Vector3(-1.1, 0.35, 0.55)], [0.55, Vector3(0.06, -0.02, -0.03)], [0.8, Vector3(-0.01, 0, 0)], [1.0, V0]],
				"lw": [[0.0, 1.0], [0.45, 1.0], [0.85, 0.0]],
				"lp": [[0.0, s0 + Vector3(-0.12, -0.42, 0.25)], [0.85, s0]],
				"lr": [[0.0, sr], [1.0, sr]],
				"events": [[0.0, "snd:draw:-4"]],
			}
			if id == "sword":
				c["blade"] = [[0.0, 0.0], [0.32, 0.0], [0.62, 1.08], [0.8, 1.0]]
				c["events"] = [[0.0, "snd:draw:-6"], [0.3, "snd:saber_on:-2"]]
			return c
		"reload":
			return _reload_clip(id, sup)
		"pump":
			return {
				"len": 0.5,
				"pump": [[0.0, 0.0], [0.15, 0.0], [0.42, 0.13], [0.72, 0.0]],
				"pos": [[0.0, V0], [0.3, Vector3(0.0, -0.02, 0.03)], [0.72, Vector3(0.0, 0.0, -0.01)], [1.0, V0]],
				"rot": [[0.0, V0], [0.3, Vector3(0.12, 0.05, 0.16)], [0.72, Vector3(-0.03, 0, 0.05)], [1.0, V0]],
				"events": [[0.14, "snd:pump:-1"]],
			}
		"bolt":
			var b0 := BOLT_BASE + Vector3(-0.065, -0.005, 0.015)
			var br := Vector3(0.2, 0.9, 1.2)
			return {
				"len": 0.75,
				"pos": [[0.0, V0], [0.2, Vector3(-0.01, -0.02, 0.02)], [0.8, Vector3(-0.01, -0.02, 0.02)], [1.0, V0]],
				"rot": [[0.0, V0], [0.2, Vector3(0.05, 0.08, 0.22)], [0.8, Vector3(0.04, 0.08, 0.2)], [1.0, V0]],
				"lw": [[0.0, 0.0], [0.16, 1.0], [0.82, 1.0], [0.98, 0.0]],
				"lp": [[0.0, s0], [0.16, b0], [0.3, b0 + Vector3(0.0, 0.03, 0.0)], [0.48, b0 + Vector3(0.0, 0.03, 0.08)],
					[0.64, b0 + Vector3(0.0, 0.03, 0.0)], [0.78, b0], [0.98, s0]],
				"lr": [[0.0, sr], [0.16, br], [0.8, br], [0.98, sr]],
				"bolt_r": [[0.0, 0.0], [0.18, 0.0], [0.3, 1.0], [0.64, 1.0], [0.78, 0.0]],
				"bolt_z": [[0.0, 0.0], [0.3, 0.0], [0.48, 0.08], [0.64, 0.0]],
				"events": [[0.26, "snd:bolt_back:-2"], [0.6, "snd:bolt_fwd:-2"]],
			}
		"inspect":
			return _inspect_clip(id, s0, sr)
		"swing0", "swing1", "swing2":
			var v := int(name.substr(5))
			var keys: Array = [
				[Vector3(0.5, -0.8, -0.95), Vector3(-0.95, 0.95, 0.95), Vector3(0.08, 0.06, 0.0), Vector3(-0.09, -0.04, -0.06)],
				[Vector3(0.45, 0.85, 1.05), Vector3(-0.95, -0.95, -0.85), Vector3(-0.08, 0.08, 0.0), Vector3(0.06, -0.05, -0.06)],
				[Vector3(0.95, 0.1, 0.25), Vector3(-1.35, -0.05, -0.15), Vector3(0.0, 0.12, 0.02), Vector3(0.0, -0.1, -0.08)],
			][v]
			return {
				"len": 0.4,
				"rot": [[0.0, V0], [0.2, keys[0]], [0.58, keys[1]], [1.0, V0]],
				"pos": [[0.0, V0], [0.2, keys[2]], [0.58, keys[3]], [1.0, V0]],
			}
	return {}


func _reload_clip(id: String, sup: Transform3D) -> Dictionary:
	var s0 := sup.origin
	var sr := sup.basis.get_euler()
	var base: Vector3 = parts[id]["base"] if parts.has(id) else V0
	match id:
		"shotgun":
			# Cargas tres cartuchos por el costado y bombeas
			var port := base + Vector3(0.05, -0.04, 0.02)
			var away := port + Vector3(0.05, -0.4, 0.2)
			var pr := Vector3(0.3, -0.6, 1.4)
			var lp := [[0.0, s0], [0.1, away]]
			var events := [[0.02, "snd:switch:-6"]]
			for i in 3:
				var t0 := 0.14 + i * 0.19
				lp.append([t0 + 0.06, port])
				lp.append([t0 + 0.09, port + Vector3(-0.012, 0.0, 0.0)])
				lp.append([t0 + 0.17, away])
				events.append([t0 + 0.07, "snd:shell_in:-2"])
			lp.append([0.78, s0])
			events.append([0.82, "snd:pump:-1"])
			events.append([0.86, "refill"])
			return {
				"pos": [[0.0, V0], [0.12, Vector3(-0.03, 0.05, 0.0)], [0.72, Vector3(-0.03, 0.05, 0.0)], [0.8, V0],
					[1.0, V0]],
				"rot": [[0.0, V0], [0.12, Vector3(0.1, 0.38, -0.28)], [0.72, Vector3(0.08, 0.36, -0.25)],
					[0.8, Vector3(0.1, 0.05, 0.1)], [1.0, V0]],
				"lw": [[0.0, 0.0], [0.08, 1.0], [0.74, 1.0], [0.8, 0.0]],
				"lp": lp,
				"lr": [[0.0, sr], [0.12, pr], [0.72, pr], [0.8, sr]],
				"pump": [[0.0, 0.0], [0.8, 0.0], [0.86, 0.13], [0.93, 0.0]],
				"events": events,
			}
		"bazooka":
			var grab := base + Vector3(0.0, -0.085, 0.02)
			var start := grab + Vector3(0.0, -0.1, -0.38)
			var away := start + Vector3(-0.1, -0.45, 0.15)
			var hr := Vector3(0.0, 0.0, 0.0)
			return {
				"grab": grab,
				"pos": [[0.0, V0], [0.15, Vector3(0.02, -0.04, 0.06)], [0.75, Vector3(0.02, -0.04, 0.06)], [0.9, V0],
					[1.0, V0]],
				"rot": [[0.0, V0], [0.15, Vector3(0.38, 0.12, -0.2)], [0.62, Vector3(0.35, 0.12, -0.2)],
					[0.68, Vector3(0.45, 0.12, -0.24)], [0.9, V0], [1.0, V0]],
				"lw": [[0.0, 0.0], [0.08, 1.0], [0.82, 1.0], [0.95, 0.0]],
				"lp": [[0.0, s0], [0.15, away], [0.3, away], [0.45, start], [0.65, grab], [0.72, grab], [0.92, s0]],
				"lr": [[0.0, sr], [0.15, hr], [0.72, hr], [0.92, sr]],
				"pa": [[0.0, 0.0], [0.28, 1.0], [0.66, 0.0]],
				"pv": [[0.0, 0.0], [0.28, 1.0]],
				"events": [[0.03, "snd:switch:-6"], [0.62, "snd:rocket_load"], [0.68, "refill"]],
			}
		_:
			# Cargador / celda: sacar, tirar, traer uno nuevo, meterlo y golpear
			var p_out := {"blaster": "reload_out", "rifle": "mag_out", "sniper": "mag_out", "minigun": "box_out"}
			var p_in := {"blaster": "mag_in", "rifle": "mag_in", "sniper": "mag_in", "minigun": "box_in"}
			var drop: Vector3 = {"blaster": Vector3(0, -0.16, 0.0), "rifle": Vector3(0, -0.2, 0.05),
				"sniper": Vector3(0, -0.16, 0.0), "minigun": Vector3(-0.06, -0.26, 0.0)}.get(id, Vector3(0, -0.18, 0))
			var grab_off: Vector3 = {"minigun": Vector3(-0.06, -0.01, 0.0)}.get(id, Vector3(-0.005, -0.06, 0.0))
			var tilt: Vector3 = {"blaster": Vector3(0.3, 0.3, 0.42), "rifle": Vector3(0.22, 0.32, 0.38),
				"sniper": Vector3(0.2, 0.3, 0.32), "minigun": Vector3(0.1, -0.2, -0.3)}.get(id, Vector3(0.2, 0.3, 0.4))
			var lift: Vector3 = {"blaster": Vector3(-0.08, 0.12, 0.06), "minigun": Vector3(0.0, 0.06, 0.04)}.get(id,
				Vector3(-0.06, 0.1, 0.06))
			var grab: Vector3 = base + grab_off
			var away: Vector3 = grab + Vector3(-0.12, -0.75, 0.3)
			var hr: Vector3 = {"minigun": Vector3(0.0, 0.0, -1.57)}.get(id, Vector3(-1.4, 0.0, 0.0))
			var end_t := 0.88 if id != "sniper" else 0.66
			var c := {
				"grab": grab,
				"pos": [[0.0, V0], [0.12, lift], [0.32, lift + Vector3(0, 0.01, 0)],
					[0.5, lift + Vector3(-0.01, 0.015, -0.01)], [0.68 * end_t / 0.88, lift],
					[0.72 * end_t / 0.88, lift + Vector3(0.0, 0.035, -0.02)], [end_t, V0], [1.0, V0]],
				"rot": [[0.0, V0], [0.12, tilt], [0.32, tilt * 1.06], [0.5, tilt * 0.92],
					[0.68 * end_t / 0.88, tilt], [0.72 * end_t / 0.88, tilt + Vector3(0.16, 0.0, 0.05)],
					[end_t, V0], [1.0, V0]],
				"lw": [[0.0, 0.0], [0.08, 1.0], [0.8 * end_t / 0.88, 1.0], [end_t + 0.04, 0.0]],
				"lp": [[0.0, s0], [0.14, grab], [0.2, grab], [0.3, grab + drop * 0.7], [0.42, away], [0.5, away],
					[0.6 * end_t / 0.88, grab + drop * 0.8], [0.68 * end_t / 0.88, grab],
					[0.74 * end_t / 0.88, grab + Vector3(0, 0.012, 0)], [end_t, s0]],
				"lr": [[0.0, sr], [0.14, hr], [0.74 * end_t / 0.88, hr], [end_t, sr]],
				"pa": [[0.0, 0.0], [0.2, 1.0], [0.68 * end_t / 0.88, 0.0]],
				"pv": [[0.0, 1.0], [0.31, 0.0], [0.5, 1.0]],
				"events": [[0.03, "snd:switch:-6"], [0.2, "snd:" + String(p_out[id])], [0.31, "eject"],
					[0.67 * end_t / 0.88, "snd:" + String(p_in[id])], [0.72 * end_t / 0.88, "refill"],
					[0.76 * end_t / 0.88, "snd:reload_in:-4"]],
			}
			if id == "sniper":
				# al final, cerrojo
				var b0 := BOLT_BASE + Vector3(-0.065, -0.005, 0.015)
				var br := Vector3(0.2, 0.9, 1.2)
				(c["lp"] as Array).pop_back()
				c["lp"].append_array([[0.72, b0], [0.78, b0 + Vector3(0, 0.03, 0)], [0.85, b0 + Vector3(0, 0.03, 0.08)],
					[0.91, b0 + Vector3(0, 0.03, 0)], [0.95, b0], [1.0, s0]])
				(c["lr"] as Array).pop_back()
				c["lr"].append_array([[0.72, br], [0.95, br], [1.0, sr]])
				c["lw"] = [[0.0, 0.0], [0.08, 1.0], [0.96, 1.0], [1.0, 0.0]]
				c["bolt_r"] = [[0.0, 0.0], [0.74, 0.0], [0.78, 1.0], [0.91, 1.0], [0.95, 0.0]]
				c["bolt_z"] = [[0.0, 0.0], [0.78, 0.0], [0.85, 0.08], [0.91, 0.0]]
				(c["events"] as Array).append_array([[0.77, "snd:bolt_back:-2"], [0.9, "snd:bolt_fwd:-2"]])
				c["pos"] = [[0.0, V0], [0.12, lift], [0.5, lift + Vector3(-0.01, 0.015, -0.01)],
					[0.6, lift + Vector3(0.0, 0.035, -0.02)], [0.7, V0], [0.78, Vector3(-0.01, -0.02, 0.02)],
					[0.94, Vector3(-0.01, -0.02, 0.02)], [1.0, V0]]
				c["rot"] = [[0.0, V0], [0.12, tilt], [0.5, tilt * 0.92], [0.6, tilt + Vector3(0.16, 0, 0.05)],
					[0.7, V0], [0.78, Vector3(0.05, 0.08, 0.22)], [0.94, Vector3(0.04, 0.08, 0.2)], [1.0, V0]]
			return c


func _inspect_clip(id: String, s0: Vector3, sr: Vector3) -> Dictionary:
	if id == "sword":
		# floreo: dos vueltas completas y luego admirar la hoja
		return {
			"len": 3.0,
			"pos": [[0.0, V0], [0.1, Vector3(-0.06, 0.1, 0.0)], [0.45, Vector3(-0.06, 0.1, 0.0)],
				[0.58, Vector3(-0.12, 0.05, 0.05)], [0.85, Vector3(-0.12, 0.05, 0.05)], [1.0, V0]],
			"rot": [[0.0, V0], [0.1, Vector3(0.3, 0.3, 0.5)], [0.18, Vector3(0.3 - 2.1, 0.3, 0.5)],
				[0.27, Vector3(0.3 - 4.2, 0.3, 0.5)], [0.36, Vector3(0.3 - 6.283, 0.3, 0.5)],
				[0.45, Vector3(0.3 - 6.283, 0.3, 0.5)], [0.6, Vector3(-6.283 + 0.25, 1.1, 0.75)],
				[0.85, Vector3(-6.283 + 0.2, 1.2, 0.8)], [1.0, Vector3(-6.283, 0, 0)]],
			"lw": [[0.0, 0.0], [0.06, 1.0], [0.92, 1.0], [1.0, 0.0]],
			"lp": [[0.0, s0], [0.08, s0 + Vector3(-0.2, -0.4, 0.2)], [0.92, s0 + Vector3(-0.2, -0.4, 0.2)], [1.0, s0]],
			"lr": [[0.0, sr], [1.0, sr]],
			"events": [[0.12, "snd:sword2:-6"], [0.27, "snd:sword3:-6"], [0.6, "snd:inspect:-8"]],
		}
	var heavy := 0.65 if id in ["bazooka", "minigun"] else 1.0
	var tap: Vector3 = (parts[id]["base"] if parts.has(id) else s0) + Vector3(-0.03, -0.03, 0.0)
	var hold := s0 + Vector3(-0.18, -0.6, 0.3)
	return {
		"len": 3.6 if heavy >= 1.0 else 3.2,
		"pos": [[0.0, V0], [0.12, Vector3(-0.08, 0.06, 0.05)], [0.4, Vector3(-0.07, 0.065, 0.05)],
			[0.5, Vector3(-0.01, 0.07, 0.02)], [0.6, Vector3(0.02, 0.05, 0.02)], [0.82, Vector3(0.02, 0.055, 0.02)],
			[1.0, V0]],
		"rot": [[0.0, V0], [0.12, Vector3(0.2, 1.05, 0.4) * heavy], [0.4, Vector3(0.14, 1.15, 0.48) * heavy],
			[0.5, Vector3(0.02, 0.25, 0.0) * heavy], [0.6, Vector3(-0.25, -0.7, -0.95) * heavy],
			[0.82, Vector3(-0.2, -0.82, -1.05) * heavy], [1.0, V0]],
		"lw": [[0.0, 0.0], [0.08, 1.0], [0.92, 1.0], [1.0, 0.0]],
		"lp": [[0.0, s0], [0.12, hold], [0.46, hold], [0.56, tap], [0.6, tap + Vector3(0.0, 0.015, 0.0)],
			[0.68, hold], [0.92, s0]],
		"lr": [[0.0, sr], [0.12, Vector3(-1.2, 0.0, 0.0)], [0.92, Vector3(-1.2, 0.0, 0.0)], [1.0, sr]],
		"events": [[0.04, "snd:inspect:-6"], [0.48, "snd:inspect:-6"], [0.58, "snd:empty:-8"]],
	}
