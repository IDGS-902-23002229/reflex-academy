extends SceneTree
## Renderiza el perfil de cada arma (los mismos modelos del juego) con fondo transparente para hacer
## los íconos del selector de armas. Después tools/weapon_icons.py los convierte en siluetas.
## Uso (desde la carpeta del proyecto, con ventana o xvfb):
##   godot --rendering-driver opengl3 -s tools/weapon_icons_render.gd -- <carpeta_salida>

const SIZE := Vector2i(768, 288)
var out_dir := "/tmp/weapon_icons_raw/"
var player: Node3D
var sv: SubViewport
var cam: Camera3D
var ids: Array = []
var idx := -1
var wait := 0
var current: Node3D


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0].trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var game = root.get_node("Game")
	game.unlock_everything()
	ids = game.WEAPON_ORDER.duplicate()
	var holder := Node3D.new()
	root.add_child(holder)
	current_scene = holder
	player = load("res://scenes/player.tscn").instantiate()
	holder.add_child(player)
	if player.is_in_group("player"):
		player.remove_from_group("player")

	sv = SubViewport.new()
	sv.size = SIZE
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.82, 0.88)
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	sv.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 15, 0)
	key.light_energy = 1.1
	sv.add_child(key)
	var top := DirectionalLight3D.new()
	top.rotation_degrees = Vector3(-85, 0, 0)
	top.light_energy = 0.5
	sv.add_child(top)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	sv.add_child(cam)


func _process(_delta: float) -> bool:
	if wait > 0:
		wait -= 1
		return false
	if idx >= 0 and current:
		var img := sv.get_texture().get_image()
		img.save_png(out_dir + String(ids[idx]) + ".png")
		current.queue_free()
		current = null
	idx += 1
	if idx >= ids.size():
		return true
	var id: String = ids[idx]
	var src: Node3D = player.vm_gun.get_node("W_" + id)
	current = src.duplicate() as Node3D
	current.visible = true
	sv.add_child(current)
	# Cañón hacia la derecha de la imagen
	current.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-90)), Vector3.ZERO)
	if id == "sword":
		# Empuñadura a la izquierda, hoja a la derecha y un poco inclinada (si no, queda muy delgada)
		current.get_node("Hilt").rotation_degrees = Vector3(-90, 0, 0)
		current.global_transform.basis = Basis(Vector3.BACK, deg_to_rad(16)) * current.global_transform.basis
	for m in current.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fit.call_deferred()
	wait = 12
	return false


## Encuadra el arma completa con cámara ortográfica.
func _fit() -> void:
	var box := AABB()
	var first := true
	for m in current.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null or String(mi.name).to_lower().contains("flash"):
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var aspect := float(SIZE.x) / float(SIZE.y)
	cam.size = maxf(box.size.y, box.size.x / aspect) * 1.1
	cam.global_position = box.get_center() + Vector3(0, 0, 6)
	cam.look_at(box.get_center(), Vector3.UP)
