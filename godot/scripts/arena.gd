extends Node3D

# Crash Ops - playable offline combat prototype.
# Combat is deliberately arcade-style; no real-world weapon handling simulation.

const MAPS := {
	"underground": {"title": "متاهة الأنفاق", "floor": Color(0.055, 0.075, 0.085), "wall": Color(0.12, 0.16, 0.18), "light": Color(0.42, 0.58, 0.68), "fog": Color(0.025, 0.04, 0.055)},
	"factory": {"title": "المصنع المهجور", "floor": Color(0.12, 0.105, 0.085), "wall": Color(0.24, 0.19, 0.13), "light": Color(0.92, 0.58, 0.25), "fog": Color(0.07, 0.045, 0.025)},
	"desert": {"title": "موقع الصحراء", "floor": Color(0.42, 0.31, 0.18), "wall": Color(0.32, 0.25, 0.16), "light": Color(1.0, 0.76, 0.42), "fog": Color(0.18, 0.12, 0.055)},
	"ice": {"title": "القاعدة الجليدية", "floor": Color(0.36, 0.48, 0.56), "wall": Color(0.22, 0.34, 0.43), "light": Color(0.58, 0.82, 1.0), "fog": Color(0.08, 0.14, 0.2)}
}

# Fictional arcade weapon profiles: values are game balance, not real-world specifications.
const ARCADE_KITS := [
	{"name":"نبضة ٩", "damage":34.0, "delay":0.34, "range":48.0, "mag":12},
	{"name":"مسدس فولت", "damage":58.0, "delay":0.62, "range":55.0, "mag":6},
	{"name":"فالكون رشاش", "damage":19.0, "delay":0.105, "range":34.0, "mag":30},
	{"name":"فيكتور", "damage":22.0, "delay":0.13, "range":38.0, "mag":28},
	{"name":"نوفا", "damage":29.0, "delay":0.19, "range":58.0, "mag":30},
	{"name":"شادو", "damage":32.0, "delay":0.22, "range":62.0, "mag":27},
	{"name":"تايتن", "damage":43.0, "delay":0.42, "range":76.0, "mag":20},
	{"name":"بريشر", "damage":14.0, "delay":0.78, "range":20.0, "mag":8},
	{"name":"بريشر آلي", "damage":11.0, "delay":0.22, "range":22.0, "mag":16},
	{"name":"غوست", "damage":90.0, "delay":1.05, "range":100.0, "mag":5},
	{"name":"نبضة ثقيلة", "damage":24.0, "delay":0.16, "range":48.0, "mag":55},
	{"name":"قاذف المذنب", "damage":100.0, "delay":1.35, "range":70.0, "mag":3}
]

const ROUND_GOAL := 30
const MAX_ACTIVE_ENEMIES := 7
const WORLD_HALF := 34.0

var player: CharacterBody3D
var camera: Camera3D
var camera_pivot: Node3D
var player_visual: Node3D
var player_left_leg: MeshInstance3D
var player_right_leg: MeshInstance3D
var player_left_arm: MeshInstance3D
var player_right_arm: MeshInstance3D
var animation_clock := 0.0
var hud_layer: CanvasLayer
var menu_panel: PanelContainer
var menu_backdrop: ColorRect
var status_label: Label
var ammo_label: Label
var objective_label: Label
var health_bar: ProgressBar
var minimap: Control
var minimap_player: ColorRect
var minimap_enemy_nodes: Array[ColorRect] = []
var enemies: Array[CharacterBody3D] = []
var obstacles: Array[Vector3] = []
var selected_map := "underground"
var selected_goal := ROUND_GOAL
var kills := 0
var coins := 0
var owned_kits: Array[int] = [0, 2, 4]
var owned_skins: Array[String] = ["STANDARD"]
var selected_skin := "STANDARD"
var player_health := 100.0
var max_health := 100.0
var respawn_timer := 0.0
var fire_cooldown := 0.0
var reload_timer := 0.0
var is_reloading := false
var is_sprinting := false
var is_crouching := false
var scope_enabled := false
var game_started := false
var round_finished := false
var yaw := 0.0
var pitch := -0.12
var move_touch_id := -1
var look_touch_id := -1
var move_origin := Vector2.ZERO
var move_vector := Vector2.ZERO
var joystick_base: ColorRect
var joystick_knob: ColorRect
var active_kit := 0
var ammo_in_mag := 12
var reserve_ammo := 48
var enemy_spawn_clock := 0.0
var rng := RandomNumberGenerator.new()
var damage_flash: ColorRect
var map_visible := true
var world_root: Node3D
var ui_font_color := Color(0.91, 0.94, 0.96)

func _ready() -> void:
	rng.randomize()
	_load_progress()
	# All content is free: unlock every fictional kit and outfit without purchases.
	owned_kits.clear()
	for kit_index in range(ARCADE_KITS.size()):
		owned_kits.append(kit_index)
	owned_skins = ["STANDARD", "DESERT SCOUT", "ARCTIC UNIT", "NIGHT OPS", "ELITE GUARD"]
	_save_progress()
	_build_ui()
	_show_main_menu()

func _process(delta: float) -> void:
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	if is_reloading:
		reload_timer -= delta
		if reload_timer <= 0.0:
			_finish_reload()
	if respawn_timer > 0.0:
		respawn_timer -= delta
		if respawn_timer <= 0.0 and game_started and not round_finished:
			_respawn_player()
	if game_started and not round_finished:
		_update_player_animation(delta)
		enemy_spawn_clock += delta
		if enemies.size() < MAX_ACTIVE_ENEMIES and kills < selected_goal and enemy_spawn_clock > 1.7:
			enemy_spawn_clock = 0.0
			_spawn_enemy()
		_update_minimap()
		_update_hud()

func _physics_process(delta: float) -> void:
	if not game_started or player == null:
		return
	if respawn_timer <= 0.0:
		_update_enemies(delta)
	if respawn_timer > 0.0:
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
	var direction := right.normalized() * input_vector.x + forward.normalized() * -input_vector.y
	if direction.length() > 1.0:
		direction = direction.normalized()
	var speed := 3.0 if is_crouching else (8.0 if (is_sprinting or Input.is_key_pressed(KEY_SHIFT)) else 5.2)
	player.velocity.x = direction.x * speed
	player.velocity.z = direction.z * speed
	if player.is_on_floor():
		if Input.is_key_pressed(KEY_SPACE):
			player.velocity.y = 6.2
	else:
		player.velocity.y -= 19.0 * delta
	player.move_and_slide()
	# Camera yaw is independent of movement to prevent circular camera drift.

func _unhandled_input(event: InputEvent) -> void:
	if not game_started:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var size := get_viewport().get_visible_rect().size
			if event.position.x < size.x * 0.42 and event.position.y > size.y * 0.34 and move_touch_id == -1:
				move_touch_id = event.index
				move_origin = event.position
				_update_joystick(event.position)
			elif event.position.x < size.x * 0.86 and look_touch_id == -1:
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
			move_vector = ((event.position - move_origin) / 70.0).limit_length(1.0)
			_update_joystick(event.position)
		elif event.index == look_touch_id:
			_rotate_camera(event.relative)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			_fire()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate_camera(event.relative)
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				_pause_game()
			KEY_R:
				_start_reload()
			KEY_1, KEY_2, KEY_3, KEY_4:
				_equip_kit(int(event.keycode) - KEY_1)
			KEY_Q:
				_equip_kit(posmod(active_kit - 1, ARCADE_KITS.size()))
			KEY_C:
				_toggle_scope()
			KEY_TAB:
				map_visible = not map_visible
				if minimap != null:
					minimap.visible = map_visible
			KEY_CTRL:
				is_crouching = not is_crouching

func _rotate_camera(relative: Vector2) -> void:
	yaw -= relative.x * 0.0032
	pitch = clampf(pitch - relative.y * 0.0028, -0.72, 0.55)
	if camera_pivot != null:
		camera_pivot.rotation.y = yaw
	if camera != null:
		camera.rotation.x = pitch

func _build_ui() -> void:
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_layer.add_child(root)

	menu_backdrop = ColorRect.new()
	menu_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_backdrop.color = Color(0.012, 0.025, 0.045, 0.58)
	menu_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(menu_backdrop)
	status_label = _make_label(root, Vector2(22, 14), Vector2(390, 34), 19, Color(1.0, 0.72, 0.25))
	objective_label = _make_label(root, Vector2(22, 48), Vector2(360, 28), 16, ui_font_color)
	ammo_label = _make_label(root, Vector2(22, 80), Vector2(340, 28), 16, ui_font_color)

	health_bar = ProgressBar.new()
	health_bar.position = Vector2(22, 114)
	health_bar.size = Vector2(250, 17)
	health_bar.max_value = 100
	health_bar.value = 100
	health_bar.show_percentage = false
	root.add_child(health_bar)

	minimap = Control.new()
	minimap.position = Vector2(-174, 18)
	minimap.anchor_left = 1.0
	minimap.anchor_right = 1.0
	minimap.size = Vector2(154, 154)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(minimap)
	var map_bg := ColorRect.new()
	map_bg.size = Vector2(154, 154)
	map_bg.color = Color(0.015, 0.025, 0.035, 0.82)
	minimap.add_child(map_bg)
	var border := ReferenceRect.new()
	border.size = Vector2(154, 154)
	border.border_color = Color(1.0, 0.72, 0.25, 0.9)
	border.border_width = 2.0
	minimap.add_child(border)
	minimap_player = ColorRect.new()
	minimap_player.size = Vector2(9, 9)
	minimap_player.color = Color(0.2, 1.0, 0.42)
	minimap.add_child(minimap_player)

	joystick_base = ColorRect.new()
	joystick_base.size = Vector2(116, 116)
	joystick_base.color = Color(0.3, 0.72, 0.78, 0.18)
	joystick_base.visible = false
	joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(joystick_base)
	joystick_knob = ColorRect.new()
	joystick_knob.size = Vector2(42, 42)
	joystick_knob.color = Color(0.55, 0.86, 0.9, 0.7)
	joystick_knob.visible = false
	joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(joystick_knob)

	_add_touch_button(root, "إطلاق", Vector2(-122, -142), Vector2(100, 100), func(): _fire(), Color(0.8, 0.19, 0.12))
	_add_touch_button(root, "تلقيم", Vector2(-240, -100), Vector2(96, 60), func(): _start_reload(), Color(0.88, 0.62, 0.2))
	_add_touch_button(root, "جري", Vector2(-350, -100), Vector2(88, 60), func(): is_sprinting = not is_sprinting, Color(0.22, 0.48, 0.65))
	_add_touch_button(root, "قفز", Vector2(-455, -100), Vector2(88, 60), func(): _jump(), Color(0.2, 0.58, 0.48))
	_add_touch_button(root, "تبديل", Vector2(-240, -174), Vector2(96, 54), func(): _equip_kit(posmod(active_kit + 1, ARCADE_KITS.size())), Color(0.34, 0.4, 0.58))
	_add_touch_button(root, "انحناء", Vector2(-350, -174), Vector2(88, 54), func(): is_crouching = not is_crouching, Color(0.35, 0.43, 0.52))
	_add_touch_button(root, "منظار", Vector2(-455, -174), Vector2(88, 54), func(): _toggle_scope(), Color(0.18, 0.48, 0.62))
	_add_touch_button(root, "خريطة", Vector2(-565, -100), Vector2(88, 60), func(): _toggle_minimap(), Color(0.28, 0.42, 0.35))
	_add_touch_button(root, "إيقاف", Vector2(-565, -174), Vector2(88, 54), func(): _pause_game(), Color(0.42, 0.34, 0.28))

	damage_flash = ColorRect.new()
	damage_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage_flash.color = Color(0.8, 0.02, 0.02, 0.0)
	damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(damage_flash)

func _load_progress() -> void:
	var save_data := ConfigFile.new()
	var error := save_data.load("user://crash_ops_save.cfg")
	if error != OK:
		return
	coins = maxi(0, int(save_data.get_value("progress", "coins", 0)))
	var saved_kits: Array = save_data.get_value("progress", "owned_kits", [0, 2, 4])
	owned_kits.clear()
	for value in saved_kits:
		var kit_index := int(value)
		if kit_index >= 0 and kit_index < ARCADE_KITS.size() and not owned_kits.has(kit_index):
			owned_kits.append(kit_index)
	if not owned_kits.has(0):
		owned_kits.append(0)
	var saved_skins: Array = save_data.get_value("progress", "owned_skins", ["STANDARD"])
	owned_skins.clear()
	for value in saved_skins:
		var skin_name := str(value)
		if skin_name in ["STANDARD", "DESERT SCOUT", "ARCTIC UNIT", "NIGHT OPS", "ELITE GUARD"] and not owned_skins.has(skin_name):
			owned_skins.append(skin_name)
	if not owned_skins.has("STANDARD"):
		owned_skins.append("STANDARD")
	selected_skin = str(save_data.get_value("progress", "selected_skin", "STANDARD"))
	if not owned_skins.has(selected_skin):
		selected_skin = "STANDARD"

func _save_progress() -> void:
	var save_data := ConfigFile.new()
	save_data.set_value("progress", "coins", coins)
	save_data.set_value("progress", "owned_kits", owned_kits)
	save_data.set_value("progress", "owned_skins", owned_skins)
	save_data.set_value("progress", "selected_skin", selected_skin)
	var error := save_data.save("user://crash_ops_save.cfg")
	if error != OK:
		push_warning("Crash Ops progress could not be saved: %s" % error_string(error))

func _make_label(parent: Control, at: Vector2, dimensions: Vector2, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.position = at
	label.size = dimensions
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label

func _add_touch_button(parent: Control, text_value: String, offset: Vector2, dimensions: Vector2, callback: Callable, tint: Color) -> void:
	var button := Button.new()
	button.text = text_value
	button.size = dimensions
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.offset_left = offset.x
	button.offset_right = offset.x + dimensions.x
	button.offset_top = offset.y
	button.offset_bottom = offset.y + dimensions.y
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", Color.WHITE)
	var style := StyleBoxFlat.new()
	style.bg_color = tint.darkened(0.18)
	style.border_color = tint.lightened(0.35)
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)	button.add_theme_stylebox_override("normal", style)
	button.pressed.connect(callback)
	parent.add_child(button)

func _show_main_menu() -> void:
	_clear_menu()
	menu_panel = _new_menu_panel()
	menu_panel.layout_direction = Control.LAYOUT_DIRECTION_RTL
	var scroll := ScrollContainer.new()
	scroll.layout_direction = Control.LAYOUT_DIRECTION_RTL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_panel.add_child(scroll)
	var layout := HBoxContainer.new()
	layout.layout_direction = Control.LAYOUT_DIRECTION_RTL
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 34)
	scroll.add_child(layout)

	var brand := VBoxContainer.new()
	brand.custom_minimum_size = Vector2(285, 0)
	brand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand.add_theme_constant_override("separation", 14)
	layout.add_child(brand)
	var title := Label.new()
	title.text = "كراش أوبس"
	title.layout_direction = Control.LAYOUT_DIRECTION_RTL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color(1.0, 0.69, 0.18))
	brand.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "عمليات قتالية فردية بدون إنترنت"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 15)
	brand.add_child(subtitle)
	var briefing := Label.new()
	briefing.text = "اختر مهمتك القادمة\n\nأربع مناطق قتالية • تخصيص الجندي • مخزن الأسلحة"
	briefing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	briefing.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	briefing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	briefing.add_theme_color_override("font_color", Color(0.68, 0.76, 0.82))
	brand.add_child(briefing)

	var actions := VBoxContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	actions.add_theme_constant_override("separation", 12)
	layout.add_child(actions)
	var row_one := HBoxContainer.new()
	row_one.add_theme_constant_override("separation", 12)
	actions.add_child(row_one)
	_add_menu_button(row_one, "ابدأ المهمة", func(): _show_map_select())
	_add_menu_button(row_one, "العمليات والخرائط", func(): _show_map_select())
	var row_two := HBoxContainer.new()
	row_two.add_theme_constant_override("separation", 12)
	actions.add_child(row_two)
	_add_menu_button(row_two, "الجندي والملابس", func(): _show_operator())
	_add_menu_button(row_two, "مخزن الأسلحة", func(): _show_armory())
	var row_three := HBoxContainer.new()
	row_three.add_theme_constant_override("separation", 12)
	actions.add_child(row_three)
	_add_menu_button(row_three, "التجهيزات المجانية", func(): _show_store())
	_add_menu_button(row_three, "الإعدادات والتحكم", func(): _show_controls())
	var row_four := HBoxContainer.new()
	row_four.add_theme_constant_override("separation", 12)
	actions.add_child(row_four)
	_add_menu_button(row_four, "اللعب مع الأصدقاء — قريباً", func(): _show_notice("اللعب المحلي مع الأصدقاء ضمن مرحلة لاحقة من التطوير."))
	_add_menu_button(row_four, "خروج", func(): get_tree().quit())

func _show_map_select() -> void:
	_clear_menu()
	menu_panel = _new_menu_panel()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_panel.add_child(scroll)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var title := Label.new()
	title.text = "اختر المهمة"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.24))
	column.add_child(title)
	for key in ["underground", "factory", "desert", "ice"]:
		var map_data: Dictionary = MAPS[key]
		_add_menu_button(column, str(map_data["title"]), func(): _start_operation(key))
	var goal_row := HBoxContainer.new()
	column.add_child(goal_row)
	for goal in [30, 45, 60]:
		_add_menu_button(goal_row, "هدف " + str(goal), func(): selected_goal = goal)
	_add_menu_button(column, "العودة للرئيسية", func(): _show_main_menu())

func _show_operator() -> void:
	_clear_menu()
	menu_panel = _new_menu_panel()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_panel.add_child(scroll)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var title := Label.new()
	title.text = "تخصيص الجندي"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.24))
	column.add_child(title)
	var preview_label := Label.new()
	preview_label.text = "معاينة الجندي الحالي"
	preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_label.add_theme_color_override("font_color", Color(0.72, 0.82, 0.88))
	column.add_child(preview_label)
	var preview_container := SubViewportContainer.new()
	preview_container.custom_minimum_size = Vector2(300, 260)
	preview_container.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	preview_container.stretch = true
	column.add_child(preview_container)
	var preview_viewport := SubViewport.new()
	preview_viewport.size = Vector2i(300, 260)
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	preview_container.add_child(preview_viewport)
	var preview_world := Node3D.new()
	preview_viewport.add_child(preview_world)
	var preview_environment := WorldEnvironment.new()
	var preview_env := Environment.new()
	preview_env.background_mode = Environment.BG_COLOR
	preview_env.background_color = Color(0.025, 0.045, 0.065)
	preview_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	preview_env.ambient_light_color = Color(0.72, 0.82, 0.9)
	preview_env.ambient_light_energy = 0.8
	preview_environment.environment = preview_env
	preview_world.add_child(preview_environment)
	var preview_camera := Camera3D.new()
	preview_camera.position = Vector3(0, 1.35, 4.6)
	preview_camera.look_at(Vector3(0, 1.0, 0), Vector3.UP)
	preview_camera.current = true
	preview_world.add_child(preview_camera)
	var preview_light := DirectionalLight3D.new()
	preview_light.rotation_degrees = Vector3(-28, -24, 0)
	preview_light.light_energy = 1.2
	preview_world.add_child(preview_light)
	var skin_palette := {
		"STANDARD": Color(0.12, 0.19, 0.18),
		"DESERT SCOUT": Color(0.48, 0.34, 0.18),
		"ARCTIC UNIT": Color(0.48, 0.66, 0.72),
		"NIGHT OPS": Color(0.055, 0.07, 0.09),
		"ELITE GUARD": Color(0.20, 0.24, 0.29)
	}
	var preview_body := MeshInstance3D.new()
	var preview_body_mesh := CapsuleMesh.new()
	preview_body_mesh.radius = 0.42
	preview_body_mesh.height = 1.55
	preview_body.mesh = preview_body_mesh
	preview_body.position = Vector3(0, 0.82, 0)
	var preview_body_material := StandardMaterial3D.new()
	preview_body_material.albedo_color = skin_palette.get(selected_skin, skin_palette["STANDARD"])
	preview_body_material.roughness = 0.82
	preview_body.material_override = preview_body_material
	preview_world.add_child(preview_body)
	var preview_head := MeshInstance3D.new()
	var preview_head_mesh := SphereMesh.new()
	preview_head_mesh.radius = 0.27
	preview_head_mesh.height = 0.54
	preview_head.mesh = preview_head_mesh
	preview_head.position = Vector3(0, 1.82, 0)
	var preview_head_material := StandardMaterial3D.new()
	preview_head_material.albedo_color = Color(0.16, 0.19, 0.21)
	preview_head.material_override = preview_head_material
	preview_world.add_child(preview_head)
	var balance := Label.new()
	balance.text = "الرصيد: %d   •   المختار: %s" % [coins, selected_skin]
	column.add_child(balance)
	for skin in ["STANDARD", "DESERT SCOUT", "ARCTIC UNIT", "NIGHT OPS", "ELITE GUARD"]:
		var caption: String = ("مُجهز  " if selected_skin == skin else "اختيار مجاني  ") + skin
		_add_menu_button(column, caption, func():
			if not owned_skins.has(skin):
				owned_skins.append(skin)
			selected_skin = skin
			_save_progress()
			_apply_selected_skin()
			_show_operator()
		)
	_add_menu_button(column, "العودة للرئيسية", func(): _show_main_menu())

func _show_store() -> void:
	_clear_menu()
	menu_panel = _new_menu_panel()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_panel.add_child(scroll)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var title := Label.new()
	title.text = "المتجر الميداني"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.24))
	column.add_child(title)
	var free_note := Label.new()
	free_note.text = "كل الأسلحة والملابس مفتوحة مجانًا — لا توجد مشتريات أو مدفوعات داخل اللعبة."
	free_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	free_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(free_note)
	var balance := Label.new()
	balance.text = "رصيد المهام: %d" % coins
	column.add_child(balance)
	var locked_count := 0
	for i in range(ARCADE_KITS.size()):
		if owned_kits.has(i):
			continue
		locked_count += 1
		var kit: Dictionary = ARCADE_KITS[i]
		_add_menu_button(column, "%s   •   مجاني" % kit["name"], func():
			if not owned_kits.has(i):
				owned_kits.append(i)
				_save_progress()
			_show_store()
		)
	if locked_count == 0:
		var unlocked := Label.new()
		unlocked.text = "تم فتح جميع الأسلحة — استمتع بها مجانًا."
		unlocked.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(unlocked)
	_add_menu_button(column, "ملابس الجندي", func(): _show_operator())
	_add_menu_button(column, "العودة للرئيسية", func(): _show_main_menu())

func _show_armory() -> void:
	_clear_menu()
	menu_panel = _new_menu_panel()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_panel.add_child(scroll)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var title := Label.new()
	title.text = "مخزن الأسلحة"
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.24))
	column.add_child(title)
	for i in owned_kits:
		var kit: Dictionary = ARCADE_KITS[i]
		_add_menu_button(column, "%02d  %s" % [i + 1, kit["name"]], func():
			_equip_kit(i)
			_show_notice("تم اختيار: %s" % kit["name"])
		)
	_add_menu_button(column, "زيارة المتجر", func(): _show_store())
	_add_menu_button(column, "العودة للرئيسية", func(): _show_main_menu())

func _show_controls() -> void:
	_show_notice("طريقة التحكم:\n\nعلى الهاتف بالوضع الأفقي:\n• عصا الحركة في يسار الشاشة للتحرك.\n• اسحب في يمين الشاشة لتحريك الكاميرا والتصويب.\n• زر إطلاق لإطلاق النار.\n• زر تلقيم لإعادة تعبئة الذخيرة.\n• زر جري للتبديل بين المشي والجري.\n• زر قفز للقفز.\n• زر تبديل لتغيير السلاح.\n• زر انحناء للتبديل بين الوقوف والانحناء.\n• زر منظار لتقريب الرؤية.\n• زر خريطة لإظهار الخريطة المصغرة.\n• زر إيقاف لفتح قائمة الإيقاف.\n\nعلى الكمبيوتر: WASD للحركة، الماوس للتصويب، R للتلقيم، Shift للجري، Space للقفز، وEsc للإيقاف.")

func _show_notice(message: String) -> void:
	_clear_menu()
	menu_panel = _new_menu_panel()
	var column := VBoxContainer.new()
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_panel.add_child(scroll)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var label := Label.new()
	label.text = message
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(420, 120)
	column.add_child(label)
	_add_menu_button(column, "العودة للقائمة", func(): _show_main_menu())

func _new_menu_panel() -> PanelContainer:
	if menu_backdrop != null:
		menu_backdrop.visible = true
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -600
	panel.offset_right = 600
	panel.offset_top = -320
	panel.offset_bottom = 320
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.018, 0.03, 0.045, 0.96)
	style.border_color = Color(0.92, 0.58, 0.16)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	panel.add_theme_stylebox_override("panel", style)
	hud_layer.add_child(panel)
	return panel

func _add_menu_button(parent: Control, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.layout_direction = Control.LAYOUT_DIRECTION_RTL
	button.custom_minimum_size = Vector2(0, 54)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 16)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.14, 0.19)
	style.border_color = Color(0.72, 0.46, 0.16)
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	button.add_theme_stylebox_override("normal", style)
	button.pressed.connect(callback)
	parent.add_child(button)

func _clear_menu() -> void:
	if menu_panel != null and is_instance_valid(menu_panel):
		menu_panel.queue_free()
	menu_panel = null

func _start_operation(map_key: String) -> void:
	if not MAPS.has(map_key):
		_show_notice("هذه المهمة غير متاحة.")
		return
	selected_map = map_key
	if menu_backdrop != null:
		menu_backdrop.visible = false
	_clear_menu()
	# Reset every round-scoped state so replaying or changing maps cannot inherit
	# a previous reload, respawn, sprint, crouch, scope, or touch interaction.
	respawn_timer = 0.0
	fire_cooldown = 0.0
	reload_timer = 0.0
	yaw = 0.0
	pitch = -0.12
	is_reloading = false
	is_sprinting = false
	is_crouching = false
	scope_enabled = false
	map_visible = true	move_touch_id = -1
	look_touch_id = -1
	move_vector = Vector2.ZERO
	if minimap != null:
		minimap.visible = true
	if joystick_base != null:
		joystick_base.visible = false
	if joystick_knob != null:
		joystick_knob.visible = false
	_build_operation_world()
	_build_player()
	camera.fov = 76.0
	kills = 0
	player_health = max_health
	active_kit = clampi(active_kit, 0, ARCADE_KITS.size() - 1)
	if not owned_kits.has(active_kit):
		active_kit = 0
	ammo_in_mag = int(ARCADE_KITS[active_kit]["mag"])
	reserve_ammo = ammo_in_mag * 4
	round_finished = false
	game_started = true
	enemy_spawn_clock = 0.0
	for i in range(MAX_ACTIVE_ENEMIES):
		_spawn_enemy()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_hud()

func _build_operation_world() -> void:
	if world_root != null and is_instance_valid(world_root):
		world_root.queue_free()
	world_root = Node3D.new()
	world_root.name = "OperationWorld"
	add_child(world_root)
	enemies.clear()
	obstacles.clear()
	var data: Dictionary = MAPS[selected_map]
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = data["fog"]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = data["light"]
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.environment = env
	world_root.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_color = data["light"]
	sun.light_energy = 1.0 if selected_map != "underground" else 0.28
	sun.shadow_enabled = true
	world_root.add_child(sun)
	_add_box(Vector3(0, -0.5, 0), Vector3(WORLD_HALF * 2, 1, WORLD_HALF * 2), data["floor"], true)
	# Outer perimeter and map-specific cover/buildings.
	_add_box(Vector3(0, 2, -WORLD_HALF), Vector3(WORLD_HALF * 2, 4, 1), data["wall"], true)
	_add_box(Vector3(0, 2, WORLD_HALF), Vector3(WORLD_HALF * 2, 4, 1), data["wall"], true)
	_add_box(Vector3(-WORLD_HALF, 2, 0), Vector3(1, 4, WORLD_HALF * 2), data["wall"], true)
	_add_box(Vector3(WORLD_HALF, 2, 0), Vector3(1, 4, WORLD_HALF * 2), data["wall"], true)
	for i in range(18):
		var x := rng.randf_range(-27.0, 27.0)
		var z := rng.randf_range(-27.0, 27.0)
		if Vector2(x, z).length() < 8.0:
			x += 13.0
		var size := Vector3(rng.randf_range(2.0, 5.5), rng.randf_range(1.6, 4.2), rng.randf_range(2.0, 5.0))
		var pos := Vector3(x, size.y * 0.5, z)
		var tint: Color = data["wall"]
		if i % 3 == 0:
			tint = tint.lightened(0.18)
		_add_box(pos, size, tint, true)
		obstacles.append(pos)
	_add_map_landmarks(data)
	_add_map_layout()
	_add_map_details(data)

func _add_map_details(data: Dictionary) -> void:
	# Decorative, non-blocking details make each zone visually distinct.
	var accent: Color = data["light"]
	for i in range(12):
		var x := -27.0 + float(i) * 4.9
		var z := -31.2 if i % 2 == 0 else 31.2
		_add_box(Vector3(x, 0.035, z), Vector3(2.2, 0.07, 0.18), accent.darkened(0.18), false)
	for i in range(6):
		var x := -24.0 + float(i) * 9.6
		var beacon := MeshInstance3D.new()
		var beacon_mesh := CylinderMesh.new()
		beacon_mesh.top_radius = 0.10
		beacon_mesh.bottom_radius = 0.16
		beacon_mesh.height = 2.8
		beacon.mesh = beacon_mesh
		var beacon_material := StandardMaterial3D.new()
		beacon_material.albedo_color = accent
		beacon_material.emission_enabled = true
		beacon_material.emission = accent * 0.32
		beacon.material_override = beacon_material
		beacon.position = Vector3(x, 1.4, -29.0 if i % 2 == 0 else 29.0)
		world_root.add_child(beacon)
	for i in range(10):
		var x := rng.randf_range(-25.0, 25.0)
		var z := rng.randf_range(-25.0, 25.0)
		if Vector2(x, z).length() < 9.0:
			continue
		var crate_tint: Color = data["wall"].lightened(0.12 if i % 2 == 0 else 0.0)
		_add_box(Vector3(x, 0.55, z), Vector3(1.2, 1.1, 1.2), crate_tint, true)
		_add_box(Vector3(x, 1.13, z), Vector3(1.24, 0.08, 1.24), accent.darkened(0.3), false)

func _add_map_layout() -> void:
	# Distinct blockout geometry for each operation; art and final navigation polish follow later.
	match selected_map:
		"underground":
			for row in range(4):
				var z := -21.0 + float(row) * 13.0
				for col in range(3):
					var x := -18.0 + float(col) * 18.0
					if not (row % 2 == 0 and col == 1):
						_add_box(Vector3(x, 1.8, z), Vector3(8.0, 3.6, 1.0), Color(0.10, 0.14, 0.16), true)
			_add_box(Vector3(-26, 1.1, 0), Vector3(1.0, 2.2, 16.0), Color(0.13, 0.18, 0.2), true)
			_add_box(Vector3(26, 1.1, 0), Vector3(1.0, 2.2, 16.0), Color(0.13, 0.18, 0.2), true)
		"factory":
			for lane in range(3):
				var z := -18.0 + float(lane) * 18.0
				_add_box(Vector3(0, 0.65, z), Vector3(42.0, 0.45, 3.0), Color(0.28, 0.22, 0.14), true)
				for crate_index in range(5):
					var x := -24.0 + float(crate_index) * 12.0
					_add_box(Vector3(x, 1.45, z + 3.0), Vector3(2.8, 2.9, 2.8), Color(0.25, 0.19, 0.12), true)
			_add_box(Vector3(0, 4.0, -29.0), Vector3(38.0, 0.6, 2.0), Color(0.31, 0.24, 0.15), true)
		"desert":
			_add_box(Vector3(-22, 1.8, -18), Vector3(12, 3.6, 10), Color(0.38, 0.29, 0.18), true)
			_add_box(Vector3(23, 1.8, 17), Vector3(14, 3.6, 12), Color(0.36, 0.27, 0.16), true)
			_add_box(Vector3(0, 1.1, -28), Vector3(20, 2.2, 5), Color(0.4, 0.31, 0.2), true)
			for tower_x in [-28.0, 28.0]:
				_add_box(Vector3(tower_x, 3.2, 0), Vector3(3.0, 6.4, 3.0), Color(0.3, 0.24, 0.16), true)
		"ice":
			for i in range(9):
				var x := -25.0 + float(i) * 6.2
				var z := -18.0 if i % 2 == 0 else 18.0
				_add_box(Vector3(x, 2.4, z), Vector3(3.0, 4.8, 5.0), Color(0.28, 0.42, 0.52), true)
			_add_box(Vector3(-20, 1.4, 0), Vector3(7, 2.8, 20), Color(0.22, 0.35, 0.44), true)
			_add_box(Vector3(20, 1.4, 0), Vector3(7, 2.8, 20), Color(0.22, 0.35, 0.44), true)

func _add_map_landmarks(data: Dictionary) -> void:
	for i in range(8):
		var post := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.12
		mesh.bottom_radius = 0.16
		mesh.height = 3.2
		post.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = data["light"]
		material.emission_enabled = true
		material.emission = data["light"] * 0.22
		post.material_override = material
		post.position = Vector3(-25.0 + float(i) * 7.0, 1.6, -30.0 if i % 2 == 0 else 30.0)
		world_root.add_child(post)

func _add_box(at: Vector3, dimensions: Vector3, tint: Color, solid: bool) -> void:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	mesh_instance.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.88
	mesh_instance.material_override = material
	mesh_instance.position = at
	world_root.add_child(mesh_instance)
	if solid:
		var body := StaticBody3D.new()
		body.position = at
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = dimensions
		shape_node.shape = shape
		body.add_child(shape_node)
		world_root.add_child(body)

func _build_player() -> void:
	if player != null and is_instance_valid(player):
		player.queue_free()
	player = CharacterBody3D.new()
	player.name = "Player"
	player.position = Vector3(0, 1.05, 23)
	add_child(player)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.8
	collision.shape = capsule
	player.add_child(collision)
	# Lightweight articulated operator rig with independently animated limbs.
	player_visual = Node3D.new()
	player_visual.name = "OperatorRig"
	player.add_child(player_visual)
	_add_player_part(player_visual, CapsuleMesh.new(), Vector3(0, 0, 0), Color(0.12, 0.19, 0.18), Vector3(0.72, 1.0, 0.48))
	_add_player_part(player_visual, SphereMesh.new(), Vector3(0, 0.78, 0), Color(0.045, 0.06, 0.07), Vector3(0.42, 0.42, 0.42))
	_add_player_part(player_visual, BoxMesh.new(), Vector3(0, 0.15, 0.3), Color(0.19, 0.22, 0.2), Vector3(0.55, 0.6, 0.2))
	player_left_leg = _add_rig_limb(player_visual, Vector3(-0.22, -0.68, 0.0), Vector3(0.23, 0.72, 0.28), Color(0.10, 0.14, 0.15))
	player_right_leg = _add_rig_limb(player_visual, Vector3(0.22, -0.68, 0.0), Vector3(0.23, 0.72, 0.28), Color(0.10, 0.14, 0.15))
	player_left_arm = _add_rig_limb(player_visual, Vector3(-0.48, 0.18, 0.03), Vector3(0.20, 0.68, 0.22), Color(0.13, 0.18, 0.18))
	player_right_arm = _add_rig_limb(player_visual, Vector3(0.48, 0.18, 0.03), Vector3(0.20, 0.68, 0.22), Color(0.13, 0.18, 0.18))
	_apply_selected_skin()
	camera_pivot = Node3D.new()
	camera_pivot.name = "CameraPivot"
	camera_pivot.position = Vector3(0, 1.35, 0)
	player.add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0, 1.35, 5.4)
	camera.rotation.x = -0.12
	camera.current = true
	camera.fov = 76.0
	camera_pivot.add_child(camera)

func _add_rig_limb(parent: Node3D, at: Vector3, limb_scale: Vector3, tint: Color) -> MeshInstance3D:
	var limb := MeshInstance3D.new()
	limb.mesh = CapsuleMesh.new()
	limb.position = at
	limb.scale = limb_scale
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	limb.material_override = material
	parent.add_child(limb)
	return limb

func _update_player_animation(delta: float) -> void:
	if player == null or player_visual == null:
		return
	animation_clock += delta
	var horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
	var moving := horizontal_speed > 0.35
	var gait_speed := 11.0 if horizontal_speed > 6.0 else 7.0
	var stride := sin(animation_clock * gait_speed) * (0.48 if moving else 0.025)
	var arm_swing := sin(animation_clock * gait_speed + PI) * (0.28 if moving else 0.015)
	if player_left_leg != null:
		player_left_leg.rotation.x = stride
	if player_right_leg != null:
		player_right_leg.rotation.x = -stride
	if player_left_arm != null:
		player_left_arm.rotation.x = arm_swing - 0.12
	if player_right_arm != null:
		player_right_arm.rotation.x = -arm_swing - 0.2
	player_visual.position.y = 0.035 + (absf(sin(animation_clock * gait_speed * 2.0)) * 0.045 if moving else 0.0)
	if moving:
		var target_yaw := atan2(-player.velocity.x, -player.velocity.z)
		player_visual.rotation.y = lerp_angle(player_visual.rotation.y, target_yaw, minf(1.0, delta * 8.0))

func _add_player_part(parent: Node3D, mesh_resource: Mesh, at: Vector3, tint: Color, scale_value: Vector3) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh_resource
	if at == Vector3.ZERO:
		part.name = "OperatorBody"
	part.position = at
	part.scale = scale_value
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	part.material_override = material
	parent.add_child(part)

func _apply_selected_skin() -> void:
	if player == null:
		return
	var palette := {
		"STANDARD": Color(0.12, 0.19, 0.18),
		"DESERT SCOUT": Color(0.48, 0.34, 0.18),
		"ARCTIC UNIT": Color(0.48, 0.66, 0.72),
		"NIGHT OPS": Color(0.055, 0.07, 0.09),
		"ELITE GUARD": Color(0.20, 0.24, 0.29)
	}
	for child in player_visual.get_children() if player_visual != null else []:
		if child is MeshInstance3D and child.name == "OperatorBody":
			var material := StandardMaterial3D.new()
			material.albedo_color = palette.get(selected_skin, palette["STANDARD"])
			material.roughness = 0.82
			child.material_override = material

func _spawn_enemy() -> void:
	if world_root == null or not game_started or kills >= selected_goal:
		return
	var enemy := CharacterBody3D.new()
	enemy.add_to_group("hostile")
	enemy.name = "Hostile_%02d" % (enemies.size() + kills + 1)
	var angle := rng.randf_range(0.0, TAU)
	var radius := rng.randf_range(17.0, 29.0)
	enemy.position = Vector3(cos(angle) * radius, 0.95, sin(angle) * radius)
	world_root.add_child(enemy)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.8
	collision.shape = shape
	enemy.add_child(collision)
	_add_enemy_part(enemy, CapsuleMesh.new(), Vector3(0, 0, 0), Color(0.16, 0.19, 0.21), Vector3(0.78, 1.0, 0.54))
	_add_enemy_part(enemy, SphereMesh.new(), Vector3(0, 0.78, 0), Color(0.22, 0.12, 0.1), Vector3(0.42, 0.42, 0.42))
	_add_enemy_part(enemy, BoxMesh.new(), Vector3(0, 0.12, 0.29), Color(0.24, 0.25, 0.23), Vector3(0.58, 0.56, 0.18))
	_add_enemy_part(enemy, CapsuleMesh.new(), Vector3(-0.45, 0.12, 0.02), Color(0.13, 0.16, 0.17), Vector3(0.18, 0.62, 0.18))
	_add_enemy_part(enemy, CapsuleMesh.new(), Vector3(0.45, 0.12, 0.02), Color(0.13, 0.16, 0.17), Vector3(0.18, 0.62, 0.18))
	_add_enemy_part(enemy, CapsuleMesh.new(), Vector3(-0.20, -0.68, 0.0), Color(0.11, 0.13, 0.14), Vector3(0.20, 0.70, 0.22))
	_add_enemy_part(enemy, CapsuleMesh.new(), Vector3(0.20, -0.68, 0.0), Color(0.11, 0.13, 0.14), Vector3(0.20, 0.70, 0.22))
	var bar_bg := MeshInstance3D.new()
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(0.9, 0.08, 0.04)
	bar_bg.mesh = bar_mesh
	bar_bg.position = Vector3(0, 1.55, 0)
	var bar_mat := StandardMaterial3D.new()
	bar_mat.albedo_color = Color(0.18, 0.03, 0.025)
	bar_bg.material_override = bar_mat
	enemy.add_child(bar_bg)
	var bar := MeshInstance3D.new()
	var bar_fill := BoxMesh.new()
	bar_fill.size = Vector3(0.84, 0.055, 0.05)
	bar.mesh = bar_fill
	bar.position = Vector3(0, 1.55, 0.025)
	var fill_mat := StandardMaterial3D.new()
	fill_mat.albedo_color = Color(0.2, 0.9, 0.32)
	bar.material_override = fill_mat
	enemy.add_child(bar)
	enemy.set_meta("health", 100.0)
	enemy.set_meta("health_bar", bar)
	enemy.set_meta("attack_clock", rng.randf_range(0.7, 1.6))
	enemy.set_meta("state", "PATROL")
	enemy.set_meta("patrol_point", enemy.position + Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8)))
	enemies.append(enemy)

func _add_enemy_part(parent: Node3D, mesh_resource: Mesh, at: Vector3, tint: Color, scale_value: Vector3) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh_resource
	part.position = at
	part.scale = scale_value
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	part.material_override = material
	parent.add_child(part)

func _fire() -> void:
	if not game_started or round_finished or is_reloading or fire_cooldown > 0.0 or respawn_timer > 0.0:
		return
	if ammo_in_mag <= 0:
		_start_reload()
		return
	var kit: Dictionary = ARCADE_KITS[active_kit]
	fire_cooldown = float(kit["delay"])
	ammo_in_mag -= 1
	var origin := camera.global_position
	var direction := -camera.global_basis.z
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * float(kit["range"]))
	query.exclude = [player.get_rid()]
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if not result.is_empty():
		var hit: Object = result.get("collider")
		if hit is CharacterBody3D and hit != player and hit.is_in_group("hostile"):
			_damage_enemy(hit, float(kit["damage"]))	_spawn_tracer(origin, origin + direction * minf(float(kit["range"]), 34.0))
	_update_hud()

func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var line := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.018
	mesh.bottom_radius = 0.018
	mesh.height = from.distance_to(to)
	line.mesh = mesh
	line.position = (from + to) * 0.5
	line.look_at(to, Vector3.UP)
	line.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.73, 0.25)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.32, 0.06)
	line.material_override = material
	world_root.add_child(line)
	get_tree().create_timer(0.07).timeout.connect(func():
		if is_instance_valid(line):
			line.queue_free()
	)

func _damage_enemy(enemy: CharacterBody3D, amount: float) -> void:
	var health := maxf(0.0, float(enemy.get_meta("health", 100.0)) - amount)
	enemy.set_meta("health", health)
	var bar: MeshInstance3D = enemy.get_meta("health_bar")
	bar.scale.x = maxf(0.02, health / 100.0)
	if health <= 0.0:
		enemies.erase(enemy)
		enemy.queue_free()
		kills += 1
		coins += 15
		_save_progress()
		if kills >= selected_goal:
			_finish_round()
	_update_hud()

func _update_enemies(delta: float) -> void:
	if player == null or respawn_timer > 0.0:
		return
	for enemy in enemies.duplicate():
		if not is_instance_valid(enemy):
			enemies.erase(enemy)
			continue
		var to_player: Vector3 = player.global_position - enemy.global_position
		var distance: float = to_player.length()
		var state := "PATROL"
		if distance < 28.0:
			state = "CHASE"
		enemy.set_meta("state", state)
		if state == "PATROL":
			var patrol_target: Vector3 = Vector3(enemy.get_meta("patrol_point"))
			if enemy.global_position.distance_to(patrol_target) < 1.4:
				enemy.set_meta("patrol_point", enemy.global_position + Vector3(rng.randf_range(-10, 10), 0, rng.randf_range(-10, 10)))
		if distance > 1.7:
			var direction: Vector3 = to_player.normalized() if state == "CHASE" else (Vector3(enemy.get_meta("patrol_point")) - enemy.global_position).normalized()
			# Simple local steering: enemies turn around nearby solid cover instead of pushing into it.
			var probe_from: Vector3 = enemy.global_position + Vector3.UP * 0.65
			var probe_to: Vector3 = probe_from + direction * 2.2
			var probe := PhysicsRayQueryParameters3D.create(probe_from, probe_to)
			probe.exclude = [enemy.get_rid()]
			var obstacle_hit := get_world_3d().direct_space_state.intersect_ray(probe)
			if not obstacle_hit.is_empty():
				var side := Vector3(-direction.z, 0.0, direction.x)
				direction = (side * (1.0 if int(enemy.get_instance_id()) % 2 == 0 else -1.0) + direction * 0.18).normalized()
			enemy.velocity.x = direction.x * (2.35 if state == "CHASE" else 1.05)
			enemy.velocity.z = direction.z * (2.35 if state == "CHASE" else 1.05)
			enemy.move_and_slide()
			if Vector2(direction.x, direction.z).length() > 0.05:
				enemy.rotation.y = lerp_angle(enemy.rotation.y, atan2(-direction.x, -direction.z), minf(1.0, delta * 5.5))
		var attack_clock := float(enemy.get_meta("attack_clock", 1.0)) - delta
		if distance < 12.0 and attack_clock <= 0.0:
			_take_player_damage(rng.randf_range(4.0, 7.0))
			attack_clock = 1.7
		enemy.set_meta("attack_clock", attack_clock)

func _take_player_damage(amount: float) -> void:
	if respawn_timer > 0.0:
		return
	player_health = maxf(0.0, player_health - amount)
	if damage_flash != null:
		damage_flash.color = Color(0.75, 0.02, 0.015, 0.22)
		get_tree().create_timer(0.12).timeout.connect(func():
			if is_instance_valid(damage_flash):
				damage_flash.color = Color(0.75, 0.02, 0.015, 0.0)
		)
	if player_health <= 0.0:
		respawn_timer = 3.0
		if status_label != null:
			status_label.text = "تم إسقاط الجندي — إعادة الظهور"
	_update_hud()

func _respawn_player() -> void:
	player_health = max_health
	if player != null:
		player.global_position = Vector3(0, 1.05, 23)
		player.velocity = Vector3.ZERO
	_update_hud()

func _start_reload() -> void:
	if is_reloading or ammo_in_mag >= int(ARCADE_KITS[active_kit]["mag"]) or reserve_ammo <= 0:
		return
	is_reloading = true
	reload_timer = 1.25

func _finish_reload() -> void:
	var capacity := int(ARCADE_KITS[active_kit]["mag"])
	var needed := capacity - ammo_in_mag
	var loaded := mini(needed, reserve_ammo)
	ammo_in_mag += loaded
	reserve_ammo -= loaded
	is_reloading = false
	_update_hud()

func _equip_kit(index: int) -> void:
	if not owned_kits.has(index):
		return
	active_kit = clampi(index, 0, ARCADE_KITS.size() - 1)
	ammo_in_mag = int(ARCADE_KITS[active_kit]["mag"])
	reserve_ammo = ammo_in_mag * 4
	is_reloading = false
	_update_hud()

func _toggle_scope() -> void:
	scope_enabled = not scope_enabled
	if camera != null:
		camera.fov = 48.0 if scope_enabled else 76.0

func _toggle_minimap() -> void:
	map_visible = not map_visible
	if minimap != null:
		minimap.visible = map_visible

func _jump() -> void:
	if player != null and player.is_on_floor():
		player.velocity.y = 6.2

func _finish_round() -> void:
	round_finished = true
	game_started = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_clear_menu()
	menu_panel = _new_menu_panel()
	var column := VBoxContainer.new()
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_panel.add_child(scroll)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var title := Label.new()
	title.text = "اكتملت المهمة"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.24))
	column.add_child(title)
	var summary := Label.new()
	summary.text = "الإقصاءات: %d / %d\nالعملات المكتسبة: %d\nالمهمة: %s" % [kills, selected_goal, coins, MAPS[selected_map]["title"]]
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(summary)
	_add_menu_button(column, "العب مرة أخرى", func(): _show_map_select())
	_add_menu_button(column, "القائمة الرئيسية", func(): _show_main_menu())

func _pause_game() -> void:
	if not game_started:
		return
	game_started = false
	_clear_menu()
	menu_panel = _new_menu_panel()
	var column := VBoxContainer.new()
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_panel.add_child(scroll)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var title := Label.new()
	title.text = "اللعبة متوقفة"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	column.add_child(title)
	_add_menu_button(column, "استكمال اللعب", func(): _resume_game())
	_add_menu_button(column, "القائمة الرئيسية", func(): _show_main_menu())

func _resume_game() -> void:
	_clear_menu()
	if menu_backdrop != null:
		menu_backdrop.visible = false
	game_started = true

func _update_hud() -> void:
	if status_label == null or not game_started:
		return
	var kit: Dictionary = ARCADE_KITS[active_kit]
	status_label.text = "%s   •   العملات %05d" % [MAPS[selected_map]["title"], coins]
	objective_label.text = "الإقصاءات  %02d / %02d     •     الخصوم %02d" % [kills, selected_goal, enemies.size()]
	ammo_label.text = "%s     الذخيرة %02d / %02d%s" % [kit["name"], ammo_in_mag, reserve_ammo, "   جارٍ التلقيم" if is_reloading else ""]
	health_bar.value = player_health
	health_bar.modulate = Color(0.25, 0.9, 0.35) if player_health > 60.0 else (Color(1.0, 0.72, 0.18) if player_health > 30.0 else Color(0.95, 0.18, 0.12))

func _update_minimap() -> void:
	if minimap_player == null or player == null or not map_visible:
		return
	var pos := player.global_position
	minimap_player.position = Vector2(77.0 + pos.x / WORLD_HALF * 68.0, 77.0 + pos.z / WORLD_HALF * 68.0) - Vector2(4.5, 4.5)
	for marker in minimap_enemy_nodes:
		if is_instance_valid(marker):
			marker.queue_free()
	minimap_enemy_nodes.clear()
	for enemy in enemies:
		if is_instance_valid(enemy):
			var marker := ColorRect.new()
			marker.size = Vector2(6, 6)
			marker.color = Color(1.0, 0.18, 0.12)
			marker.position = Vector2(77.0 + enemy.position.x / WORLD_HALF * 68.0, 77.0 + enemy.position.z / WORLD_HALF * 68.0) - Vector2(3, 3)
			minimap.add_child(marker)
			minimap_enemy_nodes.append(marker)

func _update_joystick(touch_position: Vector2) -> void:
	joystick_base.visible = true
	joystick_knob.visible = true
	joystick_base.position = move_origin - Vector2(58, 58)
	joystick_knob.position = touch_position - Vector2(21, 21)

func _hide_joystick() -> void:
	if joystick_base != null:
		joystick_base.visible = false
		joystick_knob.visible = false