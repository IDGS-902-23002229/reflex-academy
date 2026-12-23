extends Node3D
## v1.5: VIDA EN EL CIELO. El cielo (shaders/space_sky.gdshader) se calcula una sola vez para no
## gastar de más; esto le pone movimiento encima con muy poco costo:
##   - estrellas que titilan (un MultiMesh, una sola llamada de dibujo)
##   - estrellas fugaces de vez en cuando
##   - asteroides lejanos que cruzan despacio girando
## Todo vive "en el infinito": sigue a la cámara para que no se acerque ni se aleje al caminar.
## Se agrega solo en las escenas con el cielo espacial (patio, Omega y la arena secreta).

const RADIUS := 300.0               ## la cámara ve hasta 400 m
const TWINKLE_COUNT := 260
const TWINKLE_MAT := preload("res://shaders/sky_twinkle.gdshader")

var _cam: Camera3D
var _rng := RandomNumberGenerator.new()
var _avoid: Array[Vector3] = []     ## direcciones a evitar (planeta, galaxia, agujero negro, sol)
var _shoot: MeshInstance3D
var _shoot_mesh := ImmediateMesh.new()
var _shoot_dir := Vector3.ZERO      ## posición de la cabeza (dirección en el cielo)
var _shoot_axis := Vector3.ZERO     ## eje de giro (traza un arco)
var _shoot_t := -1.0
var _shoot_len := 0.0
var _next_shoot := 3.0
var _rocks: Array = []              ## {node, dir, axis, speed, spin}
var _next_rock := 6.0
var _rock_mat: StandardMaterial3D


func _ready() -> void:
	_rng.randomize()
	_collect_avoid()
	_build_twinkles()
	_build_shooting_star()
	_rock_mat = StandardMaterial3D.new()
	_rock_mat.albedo_color = Color(0.3, 0.27, 0.25)
	_rock_mat.roughness = 0.95
	_rock_mat.rim_enabled = true
	_rock_mat.rim = 0.25
	_rock_mat.rim_tint = 0.6
	_rock_mat.disable_fog = true


func _collect_avoid() -> void:
	var env := _find_env()
	if env and env.environment and env.environment.sky and env.environment.sky.sky_material is ShaderMaterial:
		var m := env.environment.sky.sky_material as ShaderMaterial
		for p in ["planet_dir", "galaxy_dir", "blackhole_dir", "quasar_dir"]:
			var v = m.get_shader_parameter(p)
			if v is Vector3:
				_avoid.append((v as Vector3).normalized())
	var scene := get_tree().current_scene if get_tree().current_scene else get_parent()
	for n in scene.find_children("*", "DirectionalLight3D", true, false):
		_avoid.append((n as DirectionalLight3D).global_basis.z.normalized())
		break


func _find_env() -> WorldEnvironment:
	var root := get_parent()
	for n in root.find_children("*", "WorldEnvironment", true, false):
		return n
	return null


func _random_sky_dir(min_y := 0.08) -> Vector3:
	for i in 40:
		var d := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(min_y, 1), _rng.randf_range(-1, 1)).normalized()
		var ok := d.y >= min_y
		for a in _avoid:
			if d.dot(a) > 0.96:
				ok = false
				break
		if ok:
			return d
	return Vector3.UP


func _build_twinkles() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mm.mesh = quad
	mm.instance_count = TWINKLE_COUNT
	var palette := [Color(0.7, 0.82, 1.0), Color(1.0, 0.92, 0.78), Color(0.75, 0.95, 1.0), Color(1.0, 0.7, 0.6)]
	for i in TWINKLE_COUNT:
		var d := _random_sky_dir(0.04)
		var size := _rng.randf_range(0.5, 1.4) * (2.2 if _rng.randf() < 0.07 else 1.0)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * size), d * RADIUS))
		var c: Color = palette[0] if _rng.randf() < 0.55 else palette[_rng.randi_range(1, 3)]
		mm.set_instance_color(i, c * _rng.randf_range(0.6, 1.0))
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf_range(0.6, 2.6), 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Twinkles"
	mmi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = TWINKLE_MAT
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = RADIUS * 2.0
	mmi.ignore_occlusion_culling = true
	add_child(mmi)


func _build_shooting_star() -> void:
	_shoot = MeshInstance3D.new()
	_shoot.name = "ShootingStar"
	_shoot.mesh = _shoot_mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_fog = true
	m.no_depth_test = false
	_shoot.material_override = m
	_shoot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shoot.extra_cull_margin = RADIUS * 2.0
	add_child(_shoot)


func _process(delta: float) -> void:
	_cam = get_viewport().get_camera_3d()
	if _cam:
		global_position = _cam.global_position
	_update_shooting(delta)
	_update_rocks(delta)


# ------------------------------------------------------------------ ESTRELLAS FUGACES
func _update_shooting(delta: float) -> void:
	if _shoot_t < 0.0:
		_next_shoot -= delta
		if _next_shoot <= 0.0:
			_shoot_dir = _random_sky_dir(0.25)
			var tangent := _shoot_dir.cross(Vector3.UP).normalized().rotated(_shoot_dir, _rng.randf_range(-0.9, 0.9))
			if _rng.randf() < 0.5:
				tangent = -tangent
			_shoot_axis = _shoot_dir.cross(tangent).normalized()
			_shoot_t = 0.0
			_shoot_len = _rng.randf_range(0.7, 1.2)
			_next_shoot = _rng.randf_range(3.5, 9.0)
		_shoot_mesh.clear_surfaces()
		return
	_shoot_t += delta / _shoot_len
	if _shoot_t >= 1.0:
		_shoot_t = -1.0
		_shoot_mesh.clear_surfaces()
		return
	var ang := 0.42 * _shoot_t                       # recorrido total ~24°
	var head := _shoot_dir.rotated(_shoot_axis, ang)
	var tail_len := 0.17 * sin(PI * minf(_shoot_t * 1.4, 1.0))   # la cola crece y se va
	var tail := _shoot_dir.rotated(_shoot_axis, maxf(ang - tail_len, 0.0))
	var fade := sin(PI * _shoot_t)
	var h := head * RADIUS
	var t := tail * RADIUS
	var view := h.normalized()
	var side := (h - t).cross(view).normalized() * 1.3
	_shoot_mesh.clear_surfaces()
	_shoot_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var hc := Color(1.0, 0.97, 0.9, 1.0) * (2.4 * fade)
	var tc := Color(0.4, 0.85, 1.0, 0.0)
	_shoot_mesh.surface_set_color(tc)
	_shoot_mesh.surface_add_vertex(t + side * 0.2)
	_shoot_mesh.surface_set_color(tc)
	_shoot_mesh.surface_add_vertex(t - side * 0.2)
	_shoot_mesh.surface_set_color(hc)
	_shoot_mesh.surface_add_vertex(h + side)
	_shoot_mesh.surface_set_color(hc)
	_shoot_mesh.surface_add_vertex(h - side)
	_shoot_mesh.surface_end()


# ------------------------------------------------------------------ ASTEROIDES
func _update_rocks(delta: float) -> void:
	_next_rock -= delta
	if _next_rock <= 0.0 and _rocks.size() < 2:
		_spawn_rock()
		_next_rock = _rng.randf_range(14.0, 26.0)
	for i in range(_rocks.size() - 1, -1, -1):
		var r: Dictionary = _rocks[i]
		r["dir"] = (r["dir"] as Vector3).rotated(r["axis"], r["speed"] * delta).normalized()
		r["life"] -= delta
		var node: MeshInstance3D = r["node"]
		node.position = (r["dir"] as Vector3) * (RADIUS * 0.9)
		node.rotate(r["spin_axis"], r["spin"] * delta)
		if r["life"] <= 0.0 or (r["dir"] as Vector3).y < -0.05:
			node.queue_free()
			_rocks.remove_at(i)


func _spawn_rock() -> void:
	# entra por un lado del cielo y cruza en unos 40-70 s
	var start := _random_sky_dir(0.12)
	var axis := start.cross(Vector3.UP).normalized()
	if axis == Vector3.ZERO:
		axis = Vector3.RIGHT
	axis = axis.rotated(start, _rng.randf_range(-0.6, 0.6))
	var node := MeshInstance3D.new()
	node.mesh = _rock_mesh(_rng.randf_range(3.5, 8.0))
	node.material_override = _rock_mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0)
	add_child(node)
	_rocks.append({"node": node, "dir": start, "axis": axis, "speed": _rng.randf_range(0.012, 0.022),
		"spin_axis": Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized(),
		"spin": _rng.randf_range(0.15, 0.5), "life": 80.0})


func _rock_mesh(radius: float) -> Mesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 14
	sphere.rings = 8
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var seed_off := Vector3(_rng.randf() * 50.0, _rng.randf() * 50.0, _rng.randf() * 50.0)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.35 / radius * 4.0
	noise.seed = _rng.randi()
	var stretch := Vector3(_rng.randf_range(0.8, 1.3), _rng.randf_range(0.7, 1.0), _rng.randf_range(0.8, 1.2))
	for i in verts.size():
		var v := verts[i]
		var n := noise.get_noise_3dv(v + seed_off)
		verts[i] = (v * (1.0 + 0.32 * n)) * stretch
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in idx:
		st.add_vertex(verts[i])
	st.generate_normals()
	return st.commit()
