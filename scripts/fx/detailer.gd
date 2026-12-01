extends RefCounted
## v1.4: detalle visual de los modelos (opción A: mismo estilo, más calidad).
## - Bordes redondeados: cambia cada BoxMesh por una caja con bisel del MISMO tamaño
##   (no cambia colisiones, animaciones ni nombres de nodos; solo se ve mejor).
## - Piezas extra ("greebles") en el agente, las armas y los enemigos: placas, ventilas, tornillos,
##   luces. Se agregan por código a los nodos que ya existen, así siguen las animaciones.

const ARMOR_WHITE := preload("res://materials/armor_white.tres")
const ARMOR_DARK := preload("res://materials/armor_dark.tres")
const METAL_DARK := preload("res://materials/metal_dark.tres")
const ACCENT := preload("res://materials/paint_orange.tres")
const GLOW := preload("res://materials/neon_cyan.tres")
const GLOW_DIM := preload("res://materials/neon_cyan_dim.tres")
const GLASS := preload("res://materials/glass.tres")
const MUZZLE := preload("res://materials/muzzle_flash.tres")

static var _cache := {}
static var _visor_mat: StandardMaterial3D


# ------------------------------------------------------------------ CAJA CON BISEL
## Caja redondeada (radio r) con el tamaño exacto "size". 4 segmentos por esquina.
static func bevel_box(size: Vector3, r: float) -> ArrayMesh:
	var h := size * 0.5
	r = clampf(r, 0.0005, minf(h.x, minf(h.y, h.z)) * 0.95)
	var key := "%.4f,%.4f,%.4f,%.4f" % [size.x, size.y, size.z, r]
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner := h - Vector3(r, r, r)
	# muestras por eje (en metros): orilla, medio bisel, fin de bisel, ..., espejo
	var faces := [
		[Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.FORWARD, Vector3.UP],
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD],
		[Vector3.BACK, Vector3.LEFT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var hu := absf(h.dot(u))
		var hv := absf(h.dot(v))
		var hn := absf(h.dot(n))
		var su := _samples(hu, r)
		var sv := _samples(hv, r)
		var grid := []
		for a in su:
			var row := []
			for b in sv:
				var p: Vector3 = n * hn + u * a + v * b
				var c := Vector3(clampf(p.x, -inner.x, inner.x), clampf(p.y, -inner.y, inner.y),
						clampf(p.z, -inner.z, inner.z))
				var d := p - c
				var nn := n if d.length() < 0.000001 else d.normalized()
				row.append([c + nn * r, nn, Vector2((a + hu) / (2.0 * hu), (b + hv) / (2.0 * hv))])
			grid.append(row)
		for i in su.size() - 1:
			for j in sv.size() - 1:
				var q := [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
				for k in [0, 1, 2, 0, 2, 3]:
					st.set_normal(q[k][1])
					st.set_uv(q[k][2])
					st.add_vertex(q[k][0])
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


static func _samples(half: float, r: float) -> Array:
	var e := half - r
	var s := [-half, -half + r * 0.3, -e - r * 0.25, -e]
	if e > 0.0001:
		s.append_array([e, e + r * 0.25, half - r * 0.3, half])
	else:
		s.append_array([half - r * 0.3, half])
	# la cara del medio se reconstruye con las orillas (las cajas son de una sola cara plana)
	var out := []
	for x in s:
		if out.is_empty() or absf(float(x) - float(out[-1])) > 0.00001:
			out.append(x)
	return out


## Cambia las BoxMesh por cajas con bisel (radio = fracción del lado más corto).
static func bevel_tree(root: Node, fraction := 0.22, max_r := 0.03) -> void:
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not (mi.mesh is BoxMesh) or mi.material_override == MUZZLE:
			continue
		var size: Vector3 = (mi.mesh as BoxMesh).size
		var short := minf(size.x, minf(size.y, size.z))
		if short < 0.006:
			continue
		mi.mesh = bevel_box(size, minf(short * fraction, max_r))


# ------------------------------------------------------------------ AYUDANTES
static func add(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot_deg := Vector3.ZERO,
		scl := Vector3.ONE, shadow := true, name := "") -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.set_meta("detail", true)
	if name != "":
		m.name = name
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation_degrees = rot_deg
	m.scale = scl
	if not shadow:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


static func box(x: float, y: float, z: float, bevel := 0.25) -> Mesh:
	return bevel_box(Vector3(x, y, z), minf(x, minf(y, z)) * bevel)


static func cyl(r1: float, r2: float, h: float, seg := 20) -> CylinderMesh:
	var key := "cyl%.4f,%.4f,%.4f,%d" % [r1, r2, h, seg]
	if _cache.has(key):
		return _cache[key]
	var c := CylinderMesh.new()
	c.top_radius = r1
	c.bottom_radius = r2
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	_cache[key] = c
	return c


static func sphere(r: float, seg := 16) -> SphereMesh:
	var key := "sph%.4f,%d" % [r, seg]
	if _cache.has(key):
		return _cache[key]
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = seg / 2
	_cache[key] = s
	return s


static func torus(inner: float, outer: float, seg := 24) -> TorusMesh:
	var key := "tor%.4f,%.4f,%d" % [inner, outer, seg]
	if _cache.has(key):
		return _cache[key]
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = seg
	t.ring_segments = 8
	_cache[key] = t
	return t


## Caja visible (AABB local) de un MeshInstance3D: para colocar piezas pegadas a su superficie.
static func extents(n: Node) -> AABB:
	var mi := n as MeshInstance3D
	if mi == null or mi.mesh == null:
		return AABB(Vector3.ZERO, Vector3.ZERO)
	return mi.mesh.get_aabb()


## Tornillos en las esquinas de una cara (normal +Z local por defecto).
static func bolts(parent: Node3D, center: Vector3, half: Vector2, z_dir := Vector3.BACK, r := 0.006) -> void:
	var right := Vector3.RIGHT if absf(z_dir.x) < 0.9 else Vector3.BACK
	var up := z_dir.cross(right).normalized()
	right = up.cross(z_dir).normalized()
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			add(parent, sphere(r, 8), METAL_DARK, center + right * half.x * sx + up * half.y * sy, Vector3.ZERO,
					Vector3(1, 1, 0.5), false)


static func visor_material() -> StandardMaterial3D:
	if _visor_mat == null:
		_visor_mat = StandardMaterial3D.new()
		_visor_mat.albedo_color = Color(0.05, 0.12, 0.2, 1)
		_visor_mat.metallic = 0.9
		_visor_mat.roughness = 0.06
		_visor_mat.clearcoat_enabled = true
		_visor_mat.clearcoat = 1.0
		_visor_mat.clearcoat_roughness = 0.02
		_visor_mat.emission_enabled = true
		_visor_mat.emission = Color(0.1, 0.5, 0.8)
		_visor_mat.emission_energy_multiplier = 0.25
		_visor_mat.rim_enabled = true
		_visor_mat.rim = 0.6
	return _visor_mat


# ------------------------------------------------------------------ AGENTE (jugador)
## Agrega armadura extra al modelo del agente (nodo "Visual" del jugador). Las piezas de color
## del traje usan ACCENT, así el jugador las pinta con el color del rango o del traje.
static func detail_agent(visual: Node3D) -> void:
	var torso: Node3D = visual.get_node("Body/Torso/TorsoAct")
	var body: Node3D = visual.get_node("Body")
	var head: Node3D = torso.get_node("Head/HeadAct")
	var pack: Node3D = torso.get_node("Backpack")
	bevel_tree(visual.get_node("Body"), 0.25, 0.03)
	# --- Pecho: marco del núcleo, ventilas, placas del abdomen y costillas laterales
	add(torso, torus(0.058, 0.08, 28), METAL_DARK, Vector3(0, 0.4, -0.247), Vector3(90, 0, 0))
	for sx in [-1.0, 1.0]:
		var vent := add(torso, box(0.09, 0.07, 0.016), METAL_DARK, Vector3(0.135 * sx, 0.43, -0.247))
		for i in 3:
			add(vent, box(0.07, 0.008, 0.006, 0.4), GLOW_DIM, Vector3(0, -0.02 + i * 0.02, -0.009), Vector3.ZERO,
					Vector3.ONE, false)
		add(torso, box(0.03, 0.22, 0.13), ARMOR_DARK, Vector3(0.3 * sx, 0.3, 0.0), Vector3(0, 0, -6 * sx))
		add(torso, box(0.016, 0.16, 0.08), ACCENT, Vector3(0.318 * sx, 0.3, 0.0), Vector3(0, 0, -6 * sx))
	add(torso, torus(0.13, 0.155, 28), METAL_DARK, Vector3(0, 0.645, 0))
	# --- Cinturón: hebilla, bolsas y placa
	add(body, box(0.075, 0.045, 0.02), METAL_DARK, Vector3(0, 1.01, -0.145))
	add(body, box(0.04, 0.012, 0.006, 0.4), GLOW, Vector3(0, 1.01, -0.157), Vector3.ZERO, Vector3.ONE, false)
	for sx in [-1.0, 1.0]:
		add(body, box(0.07, 0.085, 0.07), ARMOR_DARK, Vector3(0.19 * sx, 0.985, -0.06))
		add(body, box(0.072, 0.02, 0.072), ACCENT, Vector3(0.19 * sx, 1.025, -0.06))
	add(body, box(0.13, 0.075, 0.05), ARMOR_DARK, Vector3(0, 0.985, 0.15))
	add(body, box(0.15, 0.12, 0.035), ARMOR_WHITE, Vector3(0, 0.875, -0.125), Vector3(-10, 0, 0))
	# --- Casco: ceja, mejillas, barbilla con ventilas, protector de nuca y aros de los oídos
	var visor := head.get_node_or_null("Visor") as MeshInstance3D
	if visor:
		visor.material_override = visor_material()
	add(head, box(0.3, 0.035, 0.07), ARMOR_DARK, Vector3(0, 0.205, -0.13), Vector3(-18, 0, 0))
	add(head, box(0.22, 0.012, 0.03, 0.4), ACCENT, Vector3(0, 0.228, -0.15), Vector3(-18, 0, 0))
	for sx in [-1.0, 1.0]:
		add(head, box(0.06, 0.11, 0.12), ARMOR_WHITE, Vector3(0.15 * sx, 0.03, -0.09), Vector3(0, 28 * sx, 0))
		add(head, torus(0.068, 0.085, 24), ACCENT, Vector3(0.235 * sx, 0.08, 0), Vector3(0, 0, 90))
	var chin := add(head, box(0.15, 0.06, 0.08), ARMOR_DARK, Vector3(0, -0.05, -0.13), Vector3(12, 0, 0))
	for i in 3:
		add(chin, box(0.1, 0.007, 0.01, 0.4), GLOW_DIM, Vector3(0, -0.012 + i * 0.012, -0.041), Vector3.ZERO,
				Vector3.ONE, false)
	add(head, box(0.24, 0.08, 0.08), ARMOR_DARK, Vector3(0, -0.02, 0.15), Vector3(-15, 0, 0))
	add(head, sphere(0.014, 10), GLOW, Vector3(-0.13, 0.17, -0.12), Vector3.ZERO, Vector3.ONE, false)
	# --- Hombros, brazos, codos y muñecas
	for side in ["L", "R"]:
		var sx := -1.0 if side == "L" else 1.0
		var sh: Node3D = torso.get_node("Arm%s/Shoulder%sAct" % [side, side])
		var plate := add(sh, box(0.2, 0.04, 0.24), ARMOR_WHITE, Vector3(0.045 * sx, 0.135, 0), Vector3(0, 0, -30 * sx))
		add(plate, box(0.14, 0.012, 0.03, 0.4), ACCENT, Vector3(0, 0.022, -0.1))
		bolts(plate, Vector3(0, 0.021, 0), Vector2(0.07, 0.09), Vector3.UP, 0.006)
		add(sh, box(0.16, 0.035, 0.2), ARMOR_DARK, Vector3(0.12 * sx, 0.06, 0), Vector3(0, 0, -60 * sx))
		add(sh, box(0.035, 0.17, 0.11), ARMOR_WHITE, Vector3(0.075 * sx, -0.19, 0))
		var elbow: Node3D = sh.get_node("Elbow%s/Elbow%sAct" % [side, side])
		add(elbow, box(0.1, 0.1, 0.045), ARMOR_WHITE, Vector3(0, 0.0, 0.07), Vector3(-15, 0, 0))
		add(elbow, torus(0.085, 0.1, 24), METAL_DARK, Vector3(0, -0.285, 0))
		add(elbow, box(0.02, 0.14, 0.09), ARMOR_DARK, Vector3(0.088 * sx, -0.15, 0))
	# --- Piernas: muslos, rodilleras, pantorrillas, tobillos y suelas
	for side in ["L", "R"]:
		var leg: Node3D = body.get_node("Leg" + side)
		var knee: Node3D = leg.get_node("Knee" + side)
		var thigh := add(leg, box(0.15, 0.22, 0.04), ARMOR_WHITE, Vector3(0, -0.2, -0.09), Vector3(-4, 0, 0))
		add(thigh, box(0.035, 0.16, 0.01, 0.4), ACCENT, Vector3(0, 0, -0.022))
		add(knee, box(0.13, 0.12, 0.05), ARMOR_WHITE, Vector3(0, 0.01, -0.105), Vector3(12, 0, 0))
		add(knee, box(0.12, 0.2, 0.04), ARMOR_DARK, Vector3(0, -0.2, 0.09))
		add(knee, cyl(0.07, 0.07, 0.16, 18), METAL_DARK, Vector3(0, -0.34, 0), Vector3(0, 0, 90))
		add(knee, box(0.18, 0.028, 0.31), METAL_DARK, Vector3(0, -0.47, -0.05))
		add(knee, box(0.1, 0.06, 0.05), ACCENT, Vector3(0, -0.4, 0.105))
	# --- Mochila: tanques, rejilla, toberas y riel
	for sx in [-1.0, 1.0]:
		add(pack, cyl(0.05, 0.05, 0.36, 18), ARMOR_WHITE, Vector3(0.235 * sx, 0.0, 0.0))
		add(pack, cyl(0.055, 0.055, 0.03, 18), METAL_DARK, Vector3(0.235 * sx, 0.18, 0.0))
		add(pack, cyl(0.055, 0.055, 0.03, 18), METAL_DARK, Vector3(0.235 * sx, -0.18, 0.0))
		add(pack, torus(0.022, 0.032, 16), GLOW_DIM, Vector3(0.235 * sx, 0.0, 0.0), Vector3.ZERO, Vector3.ONE, false)
		add(pack, cyl(0.048, 0.075, 0.07, 20), METAL_DARK, Vector3(0.11 * sx, -0.365, 0.0))
	var grille := add(pack, box(0.26, 0.09, 0.012), METAL_DARK, Vector3(0, -0.15, 0.095))
	for i in 4:
		add(grille, box(0.22, 0.008, 0.006, 0.4), GLOW_DIM, Vector3(0, -0.03 + i * 0.02, 0.006), Vector3.ZERO,
				Vector3.ONE, false)
	add(pack, box(0.3, 0.03, 0.12), ARMOR_WHITE, Vector3(0, 0.245, 0))
	bolts(pack, Vector3(0, 0.0, 0.092), Vector2(0.17, 0.2), Vector3.BACK, 0.008)


# ------------------------------------------------------------------ ARMAS (1ª y 3ª persona)
## Cada arma: empuñadura en el origen, cañón hacia -Z (mismas medidas que los modelos originales).
static func detail_weapon(w: Node3D, id: String) -> void:
	bevel_tree(w, 0.22, 0.02)
	match id:
		"blaster":
			for sx in [-1.0, 1.0]:
				for i in 3:
					add(w, box(0.004, 0.035, 0.012, 0.4), GLOW_DIM, Vector3(0.056 * sx, 0.0, -0.13 + i * 0.03),
							Vector3.ZERO, Vector3.ONE, false)
				bolts(w, Vector3(0.056 * sx, -0.012, -0.05), Vector2(0.004, 0.08), Vector3.RIGHT * sx, 0.005)
			var grip := Node3D.new()
			grip.position = Vector3(0, -0.1, 0.07)
			grip.rotation_degrees = Vector3(-15, 0, 0)
			w.add_child(grip)
			for i in 4:
				add(grip, box(0.064, 0.012, 0.074, 0.3), METAL_DARK, Vector3(0, 0.045 - i * 0.03, 0))
			add(w, box(0.03, 0.02, 0.14), METAL_DARK, Vector3(0, -0.062, -0.19))
			add(w, sphere(0.008, 8), GLOW, Vector3(0, -0.062, -0.262), Vector3.ZERO, Vector3.ONE, false)
			var sight := add(w, box(0.05, 0.04, 0.012), METAL_DARK, Vector3(0, 0.11, -0.02))
			add(sight, box(0.036, 0.026, 0.004, 0.2), GLOW_DIM, Vector3(0, 0, 0), Vector3.ZERO, Vector3.ONE, false)
			add(w, box(0.05, 0.04, 0.03), METAL_DARK, Vector3(0, 0.04, 0.145))
			add(w, torus(0.024, 0.032, 20), GLOW_DIM, Vector3(0, 0.01, -0.33), Vector3(90, 0, 0), Vector3.ONE, false)
		"rifle":
			for i in 9:
				add(w, box(0.05, 0.012, 0.018), METAL_DARK, Vector3(0, 0.103, -0.24 + i * 0.035))
			for sx in [-1.0, 1.0]:
				for i in 3:
					add(w, box(0.004, 0.02, 0.05, 0.3), METAL_DARK, Vector3(0.047 * sx, -0.018, -0.33 - i * 0.07))
			add(w, cyl(0.026, 0.026, 0.06, 16), METAL_DARK, Vector3(0, 0.01, -0.675), Vector3(90, 0, 0))
			for i in 3:
				add(w, box(0.06, 0.006, 0.012, 0.3), GLOW_DIM, Vector3(0, 0.01, -0.66 - i * 0.015), Vector3.ZERO,
						Vector3.ONE, false)
			add(w, box(0.01, 0.045, 0.012), METAL_DARK, Vector3(0, 0.075, -0.5))
			add(w, box(0.03, 0.02, 0.03), METAL_DARK, Vector3(0.05, 0.075, 0.05))
			add(w, box(0.07, 0.04, 0.09), METAL_DARK, Vector3(0, -0.07, -0.17), Vector3(12, 0, 0))
			add(w, box(0.05, 0.03, 0.13), ARMOR_WHITE, Vector3(0, 0.055, 0.25))
			for i in 2:
				add(w, box(0.068, 0.006, 0.006, 0.4), ACCENT, Vector3(0, -0.01 - i * 0.03, 0.376))
		"sniper":
			add(w, cyl(0.012, 0.012, 0.03, 14), METAL_DARK, Vector3(0, 0.137, -0.12))
			add(w, cyl(0.012, 0.012, 0.03, 14), METAL_DARK, Vector3(0.037, 0.1, -0.12), Vector3(0, 0, 90))
			add(w, cyl(0.033, 0.033, 0.004, 24), visor_material(), Vector3(0, 0.1, -0.322), Vector3(90, 0, 0),
					Vector3.ONE, false)
			add(w, cyl(0.028, 0.03, 0.04, 20), METAL_DARK, Vector3(0, 0.1, 0.045), Vector3(90, 0, 0))
			for sx in [-1.0, 1.0]:
				add(w, cyl(0.007, 0.007, 0.26, 10), METAL_DARK, Vector3(0.018 * sx, -0.03, -0.55), Vector3(90, 0, 0))
			add(w, box(0.05, 0.03, 0.04), METAL_DARK, Vector3(0, -0.025, -0.42))
			for z in [-0.45, -0.6, -0.75]:
				add(w, torus(0.016, 0.021, 16), METAL_DARK, Vector3(0, 0.01, z), Vector3(90, 0, 0))
			for i in 6:
				add(w, box(0.05, 0.01, 0.018), METAL_DARK, Vector3(0, -0.055, -0.3 + i * 0.04))
			add(w, box(0.07, 0.03, 0.12), ARMOR_DARK, Vector3(0, 0.07, 0.27))
		"shotgun":
			var shield := add(w, box(0.075, 0.02, 0.3), METAL_DARK, Vector3(0, 0.068, -0.38))
			for i in 3:
				add(shield, box(0.05, 0.004, 0.03, 0.3), GLOW_DIM, Vector3(0, 0.011, -0.09 + i * 0.09), Vector3.ZERO,
						Vector3.ONE, false)
			add(w, box(0.012, 0.075, 0.13), METAL_DARK, Vector3(-0.054, -0.01, 0.0))
			for i in 4:
				add(w, cyl(0.012, 0.012, 0.055, 12), ACCENT, Vector3(-0.064, -0.01, -0.045 + i * 0.03))
				add(w, cyl(0.013, 0.013, 0.012, 12), METAL_DARK, Vector3(-0.064, -0.042, -0.045 + i * 0.03))
			var pump := w.get_node_or_null("Pump") as Node3D
			if pump:
				for i in 4:
					add(pump, box(0.104, 0.012, 0.014, 0.3), METAL_DARK, Vector3(0, -0.01, -0.06 + i * 0.04))
			add(w, sphere(0.008, 8), GLOW, Vector3(0, 0.07, -0.62), Vector3.ZERO, Vector3.ONE, false)
			add(w, box(0.085, 0.025, 0.05), ARMOR_DARK, Vector3(0, 0.03, 0.37))
		"bazooka":
			for z in [-0.55, 0.22]:
				add(w, torus(0.074, 0.088, 32), ACCENT, Vector3(0, 0.07, z), Vector3(90, 0, 0))
			add(w, box(0.03, 0.08, 0.3), METAL_DARK, Vector3(0.078, 0.07, -0.15))
			for i in 4:
				add(w, box(0.006, 0.05, 0.012, 0.3), GLOW_DIM, Vector3(0.095, 0.07, -0.26 + i * 0.07), Vector3.ZERO,
						Vector3.ONE, false)
			add(w, box(0.06, 0.04, 0.16), ARMOR_DARK, Vector3(0, -0.015, 0.05))
			add(w, cyl(0.018, 0.018, 0.004, 16), visor_material(), Vector3(-0.085, 0.14, -0.098), Vector3(90, 0, 0),
					Vector3.ONE, false)
			add(w, torus(0.078, 0.092, 32), GLOW_DIM, Vector3(0, 0.07, 0.41), Vector3(90, 0, 0), Vector3.ONE, false)
			add(w, box(0.03, 0.03, 0.18), METAL_DARK, Vector3(0, 0.175, -0.15))
			for z in [-0.22, -0.08]:
				add(w, box(0.02, 0.03, 0.02), METAL_DARK, Vector3(0, 0.155, z))
		"minigun":
			var barrels := w.get_node_or_null("Barrels") as Node3D
			if barrels:
				add(barrels, torus(0.062, 0.076, 28), METAL_DARK, Vector3(0, 0, -0.33), Vector3(90, 0, 0))
				add(barrels, torus(0.03, 0.038, 18), GLOW_DIM, Vector3(0, 0, -0.48), Vector3(90, 0, 0), Vector3.ONE,
						false)
			add(w, cyl(0.06, 0.06, 0.08, 20), METAL_DARK, Vector3(0, 0.02, 0.19), Vector3(90, 0, 0))
			add(w, torus(0.05, 0.062, 20), GLOW_DIM, Vector3(0, 0.02, 0.232), Vector3(90, 0, 0), Vector3.ONE, false)
			add(w, cyl(0.022, 0.022, 0.09, 12), METAL_DARK, Vector3(-0.1, 0.07, 0.02), Vector3(0, 0, 90))
			for sx in [-1.0, 1.0]:
				for i in 4:
					add(w, box(0.004, 0.08, 0.012, 0.3), METAL_DARK, Vector3(0.079 * sx, 0.02, -0.06 + i * 0.04))
			add(w, box(0.16, 0.02, 0.07), ACCENT, Vector3(0, 0.105, -0.11))
		"sword":
			var hilt := w.get_node_or_null("Hilt") as Node3D
			if hilt:
				for i in 3:
					var a := i * TAU / 3.0
					add(hilt, box(0.012, 0.035, 0.012), METAL_DARK, Vector3(cos(a) * 0.032, 0.185, sin(a) * 0.032),
							Vector3(0, -rad_to_deg(a), 0))
				add(hilt, box(0.012, 0.022, 0.008), GLOW, Vector3(0, 0.07, -0.026), Vector3.ZERO, Vector3.ONE, false)
				for y in [-0.09, -0.03, 0.01, 0.09]:
					add(hilt, torus(0.023, 0.028, 18), METAL_DARK, Vector3(0, y, 0))
				add(hilt, torus(0.02, 0.032, 18), ACCENT, Vector3(0, -0.11, 0))


# ------------------------------------------------------------------ ENEMIGOS
## Centinela y sus variantes (Enjambre, Bastión, Francotirador, jefe). kind = nombre del script.
static func detail_sentinel(visual: Node3D, kind: String, gold_mat: Material = null) -> void:
	var plate_mat: Material = gold_mat if gold_mat != null else ARMOR_WHITE
	bevel_tree(visual, 0.25, 0.03)
	# costuras del casco y placas
	add(visual, torus(0.415, 0.432, 40), METAL_DARK, Vector3.ZERO)
	add(visual, torus(0.415, 0.432, 40), METAL_DARK, Vector3.ZERO, Vector3(0, 0, 90))
	add(visual, box(0.34, 0.06, 0.3), plate_mat, Vector3(0, 0.39, 0.02), Vector3(8, 0, 0))
	add(visual, box(0.18, 0.014, 0.2, 0.4), ACCENT if gold_mat == null else GLOW_DIM, Vector3(0, 0.425, 0.03),
			Vector3(8, 0, 0))
	for sx in [-1.0, 1.0]:
		add(visual, box(0.06, 0.2, 0.26), plate_mat, Vector3(0.36 * sx, 0.04, -0.12), Vector3(0, 30 * sx, 0))
		var fin := visual.get_node_or_null("Fin%s" % ("L" if sx < 0 else "R")) as Node3D
		if fin:
			add(fin, box(0.42, 0.014, 0.024, 0.4), GLOW_DIM, Vector3(0, 0.0, -0.145), Vector3.ZERO, Vector3.ONE, false)
			add(fin, box(0.06, 0.12, 0.2), METAL_DARK, Vector3(0.24 * sx, 0.04, 0.0))
	var grille := add(visual, box(0.26, 0.12, 0.03), METAL_DARK, Vector3(0, 0.05, 0.4), Vector3(-10, 0, 0))
	for i in 4:
		add(grille, box(0.22, 0.01, 0.01, 0.4), GLOW_DIM, Vector3(0, -0.045 + i * 0.03, 0.016), Vector3.ZERO,
				Vector3.ONE, false)
	add(visual, cyl(0.008, 0.008, 0.3, 8), METAL_DARK, Vector3(0.14, 0.5, 0.18), Vector3(-15, 0, 0))
	add(visual, sphere(0.022, 8), GLOW, Vector3(0.14, 0.645, 0.22), Vector3.ZERO, Vector3.ONE, false, "AntennaTip")
	add(visual, torus(0.06, 0.08, 20), METAL_DARK, Vector3(0, -0.16, -0.5), Vector3(90, 0, 0))
	for z in [-0.28, -0.4]:
		add(visual, torus(0.058, 0.072, 18), METAL_DARK, Vector3(0, -0.16, z), Vector3(90, 0, 0))
	add(visual, torus(0.04, 0.06, 18), GLOW_DIM, Vector3(0, -0.47, 0), Vector3.ZERO, Vector3.ONE, false)
	match kind:
		"swarm.gd":
			for i in 4:
				var a := i * TAU / 4.0 + PI / 4.0
				add(visual, cyl(0.0, 0.07, 0.3, 10), METAL_DARK, Vector3(cos(a) * 0.38, sin(a) * 0.38, 0.1),
						Vector3(0, 0, rad_to_deg(a) - 90))
		"bastion.gd":
			for sy in [-1.0, 1.0]:
				add(visual, box(0.62, 0.12, 0.12), plate_mat, Vector3(0, 0.3 * sy, -0.3), Vector3(-20 * sy, 0, 0))
			for sx in [-1.0, 1.0]:
				add(visual, box(0.12, 0.5, 0.18), METAL_DARK, Vector3(0.42 * sx, 0.0, -0.15), Vector3(0, 20 * sx, 0))
		"sniper_enemy.gd":
			add(visual, cyl(0.03, 0.03, 0.5, 14), METAL_DARK, Vector3(0, -0.16, -0.72), Vector3(90, 0, 0))
			add(visual, cyl(0.045, 0.045, 0.22, 16), METAL_DARK, Vector3(0, 0.26, -0.18), Vector3(90, 0, 0))
			add(visual, cyl(0.04, 0.04, 0.004, 20), GLOW, Vector3(0, 0.26, -0.292), Vector3(90, 0, 0), Vector3.ONE, false)


## Torreta de las salas.
static func detail_turret(t: Node3D, gold_mat: Material = null) -> void:
	var head := t.get_node("Head") as Node3D
	var plate_mat: Material = gold_mat if gold_mat != null else ARMOR_WHITE
	bevel_tree(t, 0.25, 0.03)
	for i in 4:
		var a := i * TAU / 4.0
		add(t, box(0.12, 0.26, 0.05), plate_mat, Vector3(cos(a) * 0.35, 0.0, sin(a) * 0.35), Vector3(0, -rad_to_deg(a) + 90, -12))
	add(t, torus(0.14, 0.17, 24), METAL_DARK, Vector3(0, -0.16, 0))
	add(head, torus(0.296, 0.31, 36), METAL_DARK, Vector3.ZERO, Vector3(0, 0, 90))
	for sx in [-1.0, 1.0]:
		var cheek := add(head, box(0.07, 0.24, 0.26), plate_mat, Vector3(0.27 * sx, 0.0, -0.06), Vector3(0, 18 * sx, 0))
		add(cheek, box(0.075, 0.03, 0.18, 0.4), GLOW_DIM, Vector3(0, 0.07, 0), Vector3.ZERO, Vector3.ONE, false)
	add(head, box(0.2, 0.05, 0.16), plate_mat, Vector3(0, 0.29, -0.02), Vector3(-10, 0, 0))
	for z in [-0.4, -0.46]:
		add(head, torus(0.05, 0.064, 18), METAL_DARK, Vector3(0, -0.1, z), Vector3(90, 0, 0))
