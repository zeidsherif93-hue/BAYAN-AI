extends Node3D

const ARENA_SIZE := 22.0
const TARGET_DISTANCE := 4.8

var player: CharacterBody3D
var camera: Camera3D
var hud: Label
var targets: Array[Dictionary] = []
var score := 0
var wave := 1
var elapsed := 0.0
var yaw := 0.0
var pitch := -0.38
var jump_requested := false
var sprint_active := false
var energy := 100.0
var move_touch_id := -1
var look_touch_id := -1
var move_origin := Vector2.ZERO
var move_vector := Vector2.ZERO
var look_delta := Vector2.ZERO
var joystick_base: ColorRect
var joystick_knob: ColorRect


func _ready() -> void:
	_build_world()
	_build_player()
	_build_hud()
	_spawn_wave()


func _process(delta: float) -> void:
	elapsed += delta
	look_delta = Vector2.ZERO
	for entry in targets:
		var node: Node3D = entry["node"]
		if is_instance_valid(node):
			var phase: float = entry["phase"]
			var speed: float = entry["speed"]
			var origin: Vector3 = entry["origin"]
			node.position = origin + Vector3(
				sin(elapsed * speed + phase) * 1.15,
				sin(elapsed * 1.7 + phase) * 0.22,
				cos(elapsed * speed + phase) * 1.15
			)
			node.rotate_y(delta * 0.8)
	_update_hud()


func _physics_process(_delta: float) -> void:
	if player == null:
		return
	var keyboard := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	)
	var input_vector := move_vector
	if keyboard.length() > 0.05:
		input_vector = keyboard.normalized()
	var forward := -camera.global_basis.z
	var right := camera.global_basis.x
	forward.y = 0.0
	right.y = 0.0
	var direction := (right.normalized() * input_vector.x + forward.normalized() * -input_vector.y)
	if direction.length() > 1.0:
		direction = direction.normalized()
	var delta := get_physics_process_delta_time()
	var sprinting := sprint_active and energy > 1.0 and direction.length() > 0.05
	var move_speed := 8.0 if sprinting else 5.2
	if sprinting:
		energy = maxf(0.0, energy - 26.0 * delta)
	else:
		energy = minf(100.0, energy + 17.0 * delta)
	player.velocity.x = direction.x * move_speed
	player.velocity.z = direction.z * move_speed
	if jump_requested and player.is_on_floor():
		player.velocity.y = 8.0
	jump_requested = false
	player.velocity.y -= 22.0 * delta
	player.move_and_slide()
	player.rotation.y = lerp_angle(player.rotation.y, atan2(-direction.x, -direction.z), 0.14) if direction.length() > 0.08 else player.rotation.y


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			var screen_size := get_viewport().get_visible_rect().size
			if event.position.x < screen_size.x * 0.46 and event.position.y > screen_size.y * 0.36 and move_touch_id == -1:
				move_touch_id = event.index
				move_origin = event.position
				_update_joystick(event.position)
			elif event.position.x < screen_size.x * 0.84 and look_touch_id == -1:
				look_touch_id = event.index
		else:
			if event.index == move_touch_id:
				move_touch_id = -1
				move_vector = Vector2.ZERO
				_hide_joystick()
			if event.index == look_touch_id:
				look_touch_id = -1
	elif event is InputEventScreenDrag:
		if event.index == move_touch_id:
			move_vector = ((event.position - move_origin) / 72.0).limit_length(1.0)
			_update_joystick(event.position)
		elif event.index == look_touch_id:
			_rotate_camera(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate_camera(event.relative)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _rotate_camera(relative: Vector2) -> void:
	yaw -= relative.x * 0.0035
	pitch = clamp(pitch - relative.y * 0.003, -0.85, 0.65)
	if player != null:
		player.rotation.y = yaw
	if camera != null:
		camera.rotation.x = pitch


func _build_world() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.025, 0.04, 0.055)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.68, 0.78)
	environment.ambient_light_energy = 0.65
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -28, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

	_add_box(Vector3(0, -0.35, 0), Vector3(ARENA_SIZE, 0.7, ARENA_SIZE), Color(0.075, 0.12, 0.15), true)
	_add_box(Vector3(0, 1.2, -ARENA_SIZE * 0.5), Vector3(ARENA_SIZE, 2.4, 0.5), Color(0.12, 0.19, 0.22), true)
	_add_box(Vector3(0, 1.2, ARENA_SIZE * 0.5), Vector3(ARENA_SIZE, 2.4, 0.5), Color(0.12, 0.19, 0.22), true)
	_add_box(Vector3(-ARENA_SIZE * 0.5, 1.2, 0), Vector3(0.5, 2.4, ARENA_SIZE), Color(0.12, 0.19, 0.22), true)
	_add_box(Vector3(ARENA_SIZE * 0.5, 1.2, 0), Vector3(0.5, 2.4, ARENA_SIZE), Color(0.12, 0.19, 0.22), true)

	for item in [
		[Vector3(-5.5, 0.8, -3.8), Vector3(2.2, 1.6, 1.4)],
		[Vector3(5.0, 0.65, -5.0), Vector3(1.6, 1.3, 2.0)],
		[Vector3(-6.0, 0.55, 4.5), Vector3(2.4, 1.1, 1.5)],
		[Vector3(5.8, 0.9, 4.0), Vector3(1.5, 1.8, 1.5)],
		[Vector3(0, 0.55, -7.0), Vector3(3.0, 1.1, 1.1)]
	]:
		_add_box(item[0], item[1], Color(0.16, 0.24, 0.27), true)

	_add_floor_lines()


func _add_floor_lines() -> void:
	for i in range(-9, 10, 3):
		_add_box(Vector3(float(i), 0.012, 0), Vector3(0.025, 0.018, ARENA_SIZE - 1.2), Color(0.12, 0.28, 0.29), false)
		_add_box(Vector3(0, 0.013, float(i)), Vector3(ARENA_SIZE - 1.2, 0.018, 0.025), Color(0.12, 0.28, 0.29), false)


func _add_box(at: Vector3, dimensions: Vector3, tint: Color, solid: bool) -> void:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	mesh_instance.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.82
	mesh_instance.material_override = material
	mesh_instance.position = at
	add_child(mesh_instance)
	if solid:
		var body := StaticBody3D.new()
		body.position = at
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = dimensions
		shape_node.shape = shape
		body.add_child(shape_node)
		add_child(body)


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.position = Vector3(0, 1.0, 7.0)
	add_child(player)

	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.8
	collision.shape = capsule
	player.add_child(collision)

	var body_mesh := MeshInstance3D.new()
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = 0.38
	capsule_mesh.height = 1.8
	body_mesh.mesh = capsule_mesh
	var player_material := StandardMaterial3D.new()
	player_material.albedo_color = Color(0.12, 0.72, 0.68)
	player_material.emission_enabled = true
	player_material.emission = Color(0.02, 0.18, 0.16)
	body_mesh.material_override = player_material
	player.add_child(body_mesh)

	camera = Camera3D.new()
	camera.position = Vector3(0, 3.0, 5.5)
	camera.rotation.x = -0.38
	camera.current = true
	player.add_child(camera)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(26, 22)
	hud.add_theme_font_size_override("font_size", 25)
	hud.add_theme_color_override("font_color", Color(1.0, 0.79, 0.34))
	layer.add_child(hud)

	var instructions := Label.new()
	instructions.text = "LEFT: MOVE     RIGHT: LOOK     TAG: COLLECT BEACON"
	instructions.anchor_left = 0.5
	instructions.anchor_right = 0.5
	instructions.offset_left = -270
	instructions.offset_right = 270
	instructions.offset_top = 18
	instructions.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instructions.add_theme_font_size_override("font_size", 14)
	instructions.add_theme_color_override("font_color", Color(0.75, 0.85, 0.88))
	layer.add_child(instructions)

	joystick_base = ColorRect.new()
	joystick_base.size = Vector2(116, 116)
	joystick_base.color = Color(0.25, 0.85, 0.78, 0.16)
	joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick_base.visible = false
	layer.add_child(joystick_base)
	joystick_knob = ColorRect.new()
	joystick_knob.size = Vector2(42, 42)
	joystick_knob.color = Color(0.35, 0.92, 0.82, 0.7)
	joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick_knob.visible = false
	layer.add_child(joystick_knob)

	var jump_button := Button.new()
	jump_button.text = "قفز"
	jump_button.custom_minimum_size = Vector2(104, 68)
	jump_button.anchor_left = 1.0
	jump_button.anchor_right = 1.0
	jump_button.anchor_top = 1.0
	jump_button.anchor_bottom = 1.0
	jump_button.offset_left = -270
	jump_button.offset_right = -160
	jump_button.offset_top = -102
	jump_button.offset_bottom = -28
	jump_button.add_theme_font_size_override("font_size", 21)
	jump_button.add_theme_color_override("font_color", Color(0.04, 0.08, 0.09))
	jump_button.add_theme_stylebox_override("normal", _button_style(Color(0.35, 0.82, 0.78)))
	jump_button.pressed.connect(func(): jump_requested = true)
	layer.add_child(jump_button)

	var sprint_button := Button.new()
	sprint_button.text = "اندفاع"
	sprint_button.custom_minimum_size = Vector2(104, 68)
	sprint_button.anchor_left = 1.0
	sprint_button.anchor_right = 1.0
	sprint_button.anchor_top = 1.0
	sprint_button.anchor_bottom = 1.0
	sprint_button.offset_left = -390
	sprint_button.offset_right = -280
	sprint_button.offset_top = -102
	sprint_button.offset_bottom = -28
	sprint_button.add_theme_font_size_override("font_size", 18)
	sprint_button.add_theme_color_override("font_color", Color(0.04, 0.08, 0.09))
	sprint_button.add_theme_stylebox_override("normal", _button_style(Color(0.55, 0.72, 0.94)))
	sprint_button.button_down.connect(func(): sprint_active = true)
	sprint_button.button_up.connect(func(): sprint_active = false)
	layer.add_child(sprint_button)

	var tag_button := Button.new()
	tag_button.text = "جمع"
	tag_button.custom_minimum_size = Vector2(112, 76)
	tag_button.anchor_left = 1.0
	tag_button.anchor_right = 1.0
	tag_button.anchor_top = 1.0
	tag_button.anchor_bottom = 1.0
	tag_button.offset_left = -142
	tag_button.offset_right = -26
	tag_button.offset_top = -112
	tag_button.offset_bottom = -28
	tag_button.add_theme_font_size_override("font_size", 23)
	tag_button.add_theme_color_override("font_color", Color(0.04, 0.08, 0.09))
	tag_button.add_theme_stylebox_override("normal", _button_style(Color(1.0, 0.79, 0.34)))
	tag_button.add_theme_stylebox_override("pressed", _button_style(Color(0.85, 0.62, 0.22)))
	tag_button.pressed.connect(_tag_nearest_target)
	layer.add_child(tag_button)


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 18
	style.corner_radius_top_right = 18
	style.corner_radius_bottom_left = 18
	style.corner_radius_bottom_right = 18
	return style


func _update_joystick(touch_position: Vector2) -> void:
	if joystick_base == null:
		return
	joystick_base.visible = true
	joystick_knob.visible = true
	joystick_base.position = move_origin - Vector2(58, 58)
	joystick_knob.position = touch_position - Vector2(21, 21)


func _hide_joystick() -> void:
	if joystick_base != null:
		joystick_base.visible = false
		joystick_knob.visible = false


func _spawn_wave() -> void:
	var count := mini(3 + wave, 9)
	for index in range(count):
		var angle := TAU * float(index) / float(count)
		var origin := Vector3(cos(angle) * 7.2, 1.15, sin(angle) * 7.2 - 1.0)
		var beacon := Node3D.new()
		beacon.position = origin
		add_child(beacon)

		var orb := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.42
		sphere.height = 0.84
		orb.mesh = sphere
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(1.0, 0.67, 0.22)
		material.emission_enabled = true
		material.emission = Color(0.9, 0.28, 0.04)
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		orb.material_override = material
		beacon.add_child(orb)

		var halo := MeshInstance3D.new()
		var halo_mesh := TorusMesh.new()
		halo_mesh.inner_radius = 0.48
		halo_mesh.outer_radius = 0.56
		halo.mesh = halo_mesh
		halo.rotation.x = PI * 0.5
		halo.material_override = material
		beacon.add_child(halo)
		targets.append({
			"node": beacon,
			"origin": origin,
			"phase": float(index) * 1.7,
			"speed": 0.45 + float(index % 3) * 0.12
		})


func _tag_nearest_target() -> void:
	if player == null:
		return
	var nearest_index := -1
	var nearest_distance := TARGET_DISTANCE
	for index in range(targets.size()):
		var node: Node3D = targets[index]["node"]
		if is_instance_valid(node):
			var distance := player.global_position.distance_to(node.global_position)
			if distance < nearest_distance:
				nearest_distance = distance
				nearest_index = index
	if nearest_index >= 0:
		var target: Node3D = targets[nearest_index]["node"]
		target.queue_free()
		targets.remove_at(nearest_index)
		score += 100
		if targets.is_empty():
			wave += 1
			_spawn_wave()


func _update_hud() -> void:
	if hud != null:
		hud.text = "ساحة الاستكشاف   •   المرحلة %02d   •   النقاط %05d   •   المنارات %02d   •   الطاقة %02d%%" % [wave, score, targets.size(), int(energy)]
