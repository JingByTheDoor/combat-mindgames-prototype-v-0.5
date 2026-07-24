extends Control

signal air_choice_locked(cell: Vector2i)

const BOARD_WIDTH := 13
const BOARD_HEIGHT := 13

# The arena uses the same readable 2.5D projection as the previous prototype.
# Every rule still resolves on an ordinary cardinal grid.
const BOARD_TOP_Y := 88.0
const BOARD_BOTTOM_Y := 832.0
const BOARD_CENTER_X := 500.0
const BOARD_FAR_WIDTH := 590.0
const BOARD_NEAR_WIDTH := 900.0
const BOARD_SKEW := 58.0

const PLAYER := 0
const BOT := 1
const MAX_HEALTH := 8
const MAX_C := 5
const STARTING_C := 2
const SPECIAL_COST := 3
const DODGE_RANGE := 2
const SPRINT_RANGE := 4
const JUMP_MIN_RANGE := 2
const JUMP_RANGE := 3
const JUMP_COOLDOWN_EXCHANGES := 2
const AIR_FOLLOWUP_LIMIT := 2
const ARMORED_WALL_MAX_DURABILITY := 3
const BOT_SPECIAL_RANGE := 3
const BOT_SCORE_JITTER := 0.55
const BOT_IDEAL_PRESSURE_DISTANCE := 3

const DIRECTIONS: Array[Vector2i] = [
	Vector2i(0, -1),
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 0),
]

const PILLAR_CELLS: Array[Vector2i] = [
	Vector2i(3, 3),
	Vector2i(9, 3),
	Vector2i(6, 6),
	Vector2i(3, 9),
	Vector2i(9, 9),
]

const INITIAL_BREAKABLE_WALLS: Array[Vector2i] = [
	Vector2i(5, 2), Vector2i(6, 2), Vector2i(7, 2),
	Vector2i(2, 5), Vector2i(2, 6), Vector2i(2, 7),
	Vector2i(10, 5), Vector2i(10, 6), Vector2i(10, 7),
	Vector2i(5, 10), Vector2i(6, 10), Vector2i(7, 10),
	Vector2i(5, 5), Vector2i(7, 5),
	Vector2i(5, 7), Vector2i(7, 7),
]

const ENERGY_SPAWNS: Array[Vector2i] = [
	Vector2i(6, 1), Vector2i(1, 6),
	Vector2i(11, 6), Vector2i(6, 11),
	Vector2i(4, 4), Vector2i(8, 4),
	Vector2i(4, 8), Vector2i(8, 8),
	Vector2i(6, 4), Vector2i(6, 8),
]

const COLOR_BACKGROUND := Color("dce3e6")
const COLOR_BOARD_A := Color("f8f7f2")
const COLOR_BOARD_B := Color("eef0eb")
const COLOR_GRID := Color("98a4ad")
const COLOR_BOARD_EDGE := Color("47535e")
const COLOR_PILLAR_TOP := Color("657585")
const COLOR_PILLAR_SIDE := Color("43515e")
const COLOR_WALL_TOP := Color("a78f7b")
const COLOR_WALL_SIDE := Color("75604f")
const COLOR_WALL_FRONT := Color("5c493b")
const COLOR_WALL_EDGE := Color("303a44")
const COLOR_C := Color("2e91c5")
const COLOR_PLAYER := Color("e45461")
const COLOR_BOT := Color("4d83de")
const COLOR_ATTACK := Color(0.90, 0.25, 0.20, 0.32)
const COLOR_SPECIAL := Color(0.73, 0.25, 0.82, 0.34)
const COLOR_GUARD := Color(0.16, 0.49, 0.86, 0.31)
const COLOR_DODGE := Color(0.15, 0.67, 0.43, 0.31)
const COLOR_SPRINT := Color(0.95, 0.63, 0.16, 0.31)
const COLOR_JUMP := Color(0.08, 0.72, 0.78, 0.32)
const COLOR_ROUTE := Color("257b5b")
const COLOR_BOT_ROUTE := Color("365fbd")
const COLOR_HOVER := Color(0.10, 0.18, 0.24, 0.78)
const COLOR_TEXT := Color("202b35")
const COLOR_TEXT_MUTED := Color("5f6b75")
const COLOR_EFFECT_ATTACK := Color("ef5148")
const COLOR_EFFECT_SPECIAL := Color("c65ce0")
const COLOR_EFFECT_GUARD := Color("4b91ec")
const COLOR_EFFECT_DODGE := Color("35b978")
const COLOR_EFFECT_SPRINT := Color("efa72f")
const COLOR_EFFECT_JUMP := Color("28c6d4")
const COLOR_EFFECT_IMPACT := Color("ffb13b")

var fighters: Array = []
var breakable_walls: Array[Vector2i] = []
var armored_walls: Array[Vector2i] = []
var armored_wall_durability: Dictionary = {}
var energy_tokens: Array[Vector2i] = []

var exchange_number := 1
var stage := "choose_action"
var selected_action := ""
var selection_paths: Dictionary = {}
var pending_route_path: Array[Vector2i] = []
var air_choice_order: Array[Vector2i] = []
var air_choice_result: Vector2i = Vector2i(-1, -1)
var air_attacker_id: int = -1
var air_defender_id: int = -1
var air_combo_hit_count: int = 0
var hovered_cell := Vector2i(-1, -1)
var game_over := false

var bot_plan: Dictionary = {}
var player_plan: Dictionary = {}
var active_player_plan: Dictionary = {}
var active_bot_plan: Dictionary = {}

var impact_cells: Array[Vector2i] = []
var destroyed_wall_effects: Array[Vector2i] = []
var banner_text := ""
var banner_color := Color.TRANSPARENT
var effect_clock := 0.0
var combat_effects: Array[Dictionary] = []
var screen_shake := 0.0
var screen_flash_life := 0.0
var screen_flash_duration := 0.0
var screen_flash_color := Color.TRANSPARENT

var player_category_history: Array[String] = []
var bot_category_history: Array[String] = []
var player_action_history: Array[String] = []
var bot_action_history: Array[String] = []
var player_air_drift_history: Array[int] = []
var player_air_target_history: Array[int] = []
var bot_air_drift_history: Array[int] = []
var bot_air_target_history: Array[int] = []
var last_exchange_advantage := "neutral"
var decision_times: Array[float] = []
var decision_started_msec := 0
var combat_log: Array[String] = []
var rng := RandomNumberGenerator.new()

var status_label: Label
var timer_label: Label
var stats_label: Label
var bot_lock_label: Label
var hint_label: Label
var history_label: Label
var log_label: Label
var cancel_button: Button
var restart_button: Button
var action_buttons: Dictionary = {}


func _ready() -> void:
	rng.randomize()
	_create_interface()
	_start_new_match()
	set_process(true)


func _process(delta: float) -> void:
	effect_clock += delta
	var effects_changed := false
	if screen_shake > 0.0:
		screen_shake = maxf(0.0, screen_shake - delta * 34.0)
		effects_changed = true
	if screen_flash_life > 0.0:
		screen_flash_life = maxf(0.0, screen_flash_life - delta)
		effects_changed = true
	for index in range(combat_effects.size() - 1, -1, -1):
		var remaining: float = float(combat_effects[index]["life"]) - delta
		combat_effects[index]["life"] = remaining
		effects_changed = true
		if remaining <= 0.0:
			combat_effects.remove_at(index)

	if (
		not game_over
		and stage in ["choose_action", "select_target", "air_choice"]
		and decision_started_msec > 0
	):
		var elapsed := (Time.get_ticks_msec() - decision_started_msec) / 1000.0
		timer_label.text = "Decision: %.1f s   •   Exchange %d" % [elapsed, exchange_number]

	if effects_changed or stage == "animating":
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_BACKGROUND)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(46.0, 38.0),
		"COMBAT MINDGAMES  •  MANUAL JUGGLE LAB",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		22,
		COLOR_TEXT
	)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(47.0, 62.0),
		"simultaneous plans  •  player-driven air reads  •  armored wall bounces",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		14,
		COLOR_TEXT_MUTED
	)

	var shake_offset := Vector2.ZERO
	if screen_shake > 0.0:
		shake_offset = Vector2(
			sin(effect_clock * 77.0),
			cos(effect_clock * 91.0)
		) * screen_shake
	draw_set_transform(shake_offset)

	var board_outline := _board_polygon()
	var board_shadow := PackedVector2Array()
	for point in board_outline:
		board_shadow.append(point + Vector2(0.0, 12.0))
	draw_colored_polygon(board_shadow, Color(0.08, 0.12, 0.15, 0.22))
	draw_colored_polygon(board_outline, COLOR_BOARD_EDGE)

	for y in range(BOARD_HEIGHT):
		for x in range(BOARD_WIDTH):
			var cell := Vector2i(x, y)
			var tile_color := COLOR_BOARD_A if (x + y) % 2 == 0 else COLOR_BOARD_B
			var tile := _cell_polygon(cell)
			draw_colored_polygon(tile, tile_color)
			draw_polyline(_closed_polygon(tile), COLOR_GRID, 1.15, true)
	draw_polyline(_closed_polygon(board_outline), COLOR_BOARD_EDGE, 3.0, true)

	if stage in ["select_target", "air_choice"]:
		var selection_color := _selection_color(selected_action)
		for raw_cell in selection_paths.keys():
			var cell: Vector2i = raw_cell
			draw_colored_polygon(_inset_cell_polygon(cell, 0.09), selection_color)
		if stage == "air_choice":
			_draw_air_choice_numbers()

	if not active_player_plan.is_empty():
		_draw_plan_visual(active_player_plan, COLOR_PLAYER, true)
	if not active_bot_plan.is_empty():
		_draw_plan_visual(active_bot_plan, COLOR_BOT, true)

	var preview := _preview_plan_for_hover()
	if not preview.is_empty():
		_draw_plan_visual(preview, _selection_line_color(selected_action), true)

	for cell in impact_cells:
		draw_colored_polygon(_inset_cell_polygon(cell, 0.03), Color(1.0, 0.20, 0.10, 0.68))
	for cell in destroyed_wall_effects:
		draw_colored_polygon(_inset_cell_polygon(cell, 0.02), Color(0.96, 0.66, 0.18, 0.58))

	for cell in ENERGY_SPAWNS:
		var spawn_center := _cell_center(cell)
		draw_circle(spawn_center, 4.0, Color(0.18, 0.57, 0.77, 0.15))
		draw_arc(spawn_center, 9.0, 0.0, TAU, 20, Color(0.18, 0.57, 0.77, 0.35), 1.2, true)

	for cell in energy_tokens:
		var center := _cell_center(cell)
		draw_circle(center + Vector2(0.0, 3.0), 10.0, Color(0.08, 0.14, 0.18, 0.24))
		draw_circle(center, 9.0, Color("19475f"))
		draw_circle(center, 6.5, COLOR_C)
		draw_string(
			ThemeDB.fallback_font,
			center + Vector2(-6.0, 4.5),
			"C",
			HORIZONTAL_ALIGNMENT_CENTER,
			12.0,
			11,
			Color.WHITE
		)

	for cell in breakable_walls:
		_draw_wall(cell, true)
	for cell in armored_walls:
		_draw_wall(cell, false)

	if stage in ["select_target", "air_choice"] and selection_paths.has(hovered_cell):
		draw_polyline(
			_closed_polygon(_inset_cell_polygon(hovered_cell, 0.04)),
			COLOR_HOVER,
			3.0,
			true
		)

	_draw_fighter(BOT)
	_draw_fighter(PLAYER)
	_draw_combat_effects()
	draw_set_transform(Vector2.ZERO)

	if banner_text != "":
		var banner_rect := Rect2(Vector2(215.0, 73.0), Vector2(570.0, 42.0))
		draw_rect(banner_rect, Color(0.08, 0.12, 0.16, 0.90), true)
		draw_rect(banner_rect, banner_color, false, 2.0)
		draw_string(
			ThemeDB.fallback_font,
			banner_rect.position + Vector2(16.0, 28.0),
			banner_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			banner_rect.size.x - 32.0,
			18,
			Color.WHITE
		)

	if screen_flash_life > 0.0 and screen_flash_duration > 0.0:
		var flash_alpha := clampf(
			screen_flash_life / screen_flash_duration,
			0.0,
			1.0
		)
		draw_rect(
			Rect2(Vector2.ZERO, size),
			Color(screen_flash_color, flash_alpha * 0.26),
			true
		)


func _draw_plan_visual(plan: Dictionary, color: Color, show_zones: bool) -> void:
	if plan.is_empty():
		return
	var category: String = plan.get("category", "")
	var plan_color := _plan_effect_color(plan)
	var pulse := 0.86 + sin(effect_clock * 8.0) * 0.10
	var path: Array = plan.get("resolved_path", plan.get("path", []))
	if path.size() > 1:
		if category == "jump":
			var jump_start: Vector2i = path[0]
			var jump_end: Vector2i = path[-1]
			var jump_points := _jump_arc_points(jump_start, jump_end, 74.0)
			draw_polyline(jump_points, Color(1.0, 1.0, 1.0, 0.66), 8.0, true)
			draw_polyline(jump_points, Color(color, 0.88), 5.0, true)
			draw_polyline(jump_points, Color(plan_color, pulse), 2.8, true)
			_draw_route_arrow(jump_points, plan_color)
			var landing_center := _cell_center(jump_end)
			draw_circle(landing_center, 9.0, Color(plan_color, 0.16))
			draw_arc(
				landing_center,
				18.0 + sin(effect_clock * 9.0) * 2.5,
				0.0,
				TAU,
				28,
				Color(plan_color, 0.90),
				2.8,
				true
			)
			draw_arc(
				landing_center,
				26.0,
				0.0,
				TAU,
				28,
				Color(plan_color, 0.28),
				1.4,
				true
			)
		else:
			var points := PackedVector2Array()
			for raw_cell in path:
				var cell: Vector2i = raw_cell
				points.append(_cell_center(cell) + Vector2(0.0, 2.0))
			draw_polyline(points, Color(1.0, 1.0, 1.0, 0.76), 8.0, true)
			draw_polyline(points, Color(color, 0.90), 5.5, true)
			draw_polyline(points, Color(plan_color, pulse), 3.0, true)
			for index in range(1, points.size()):
				draw_circle(points[index], 4.2, plan_color)
			_draw_route_arrow(points, plan_color)

		if category == "dodge":
			for index in range(path.size() - 1):
				var ghost_cell: Vector2i = path[index]
				var ghost_center := _cell_center(ghost_cell)
				var ghost_alpha := 0.24 - float(index) * 0.04
				draw_circle(ghost_center, 10.0, Color(plan_color, maxf(0.08, ghost_alpha)))
				draw_arc(
					ghost_center,
					13.0 + sin(effect_clock * 9.0 + float(index)) * 1.5,
					0.0,
					TAU,
					20,
					Color(plan_color, maxf(0.12, ghost_alpha)),
					1.8,
					true
				)
		elif category == "sprint":
			for index in range(1, path.size()):
				var dust_center := _cell_center(path[index])
				var dust_phase := fmod(effect_clock * 2.4 + float(index) * 0.23, 1.0)
				var dust_color := Color(plan_color, (1.0 - dust_phase) * 0.28)
				draw_circle(
					dust_center + Vector2(-8.0 + float(index % 2) * 16.0, 8.0),
					3.0 + dust_phase * 6.0,
					dust_color
				)

	if show_zones:
		var zone_color := plan_color
		zone_color.a = 0.20 + sin(effect_clock * 8.0) * 0.04
		for raw_cell in plan.get("zones", []):
			var cell: Vector2i = raw_cell
			if _inside_board(cell):
				var zone_polygon := _inset_cell_polygon(cell, 0.13)
				draw_colored_polygon(zone_polygon, zone_color)
				draw_polyline(
					_closed_polygon(zone_polygon),
					Color(plan_color, 0.62),
					2.0,
					true
				)

	_draw_attack_signature(plan, plan_color)

	if category == "guard":
		var origin: Vector2i = plan["origin"]
		var guard_dir: Vector2i = plan["guard_dir"]
		var from := _cell_center(origin)
		var to := _cell_center(origin + guard_dir)
		var vector := (to - from).normalized()
		var angle := vector.angle()
		var shield_center := from + vector * 10.0
		draw_arc(
			shield_center,
			25.0 + sin(effect_clock * 8.0) * 2.0,
			angle - 0.82,
			angle + 0.82,
			20,
			Color(plan_color, 0.24),
			10.0,
			true
		)
		draw_arc(
			shield_center,
			25.0,
			angle - 0.82,
			angle + 0.82,
			20,
			Color(plan_color, 0.96),
			3.2,
			true
		)
		draw_line(from, from + vector * 24.0, Color.WHITE, 2.0, true)

	if bool(plan.get("special", false)):
		var target: Vector2i = plan["target"]
		var target_center := _cell_center(target)
		draw_arc(
			target_center,
			19.0 + sin(effect_clock * 9.0) * 3.0,
			0.0,
			TAU,
			28,
			Color(plan_color, 0.90),
			3.0,
			true
		)


func _plan_effect_color(plan: Dictionary) -> Color:
	if bool(plan.get("special", false)):
		return COLOR_EFFECT_SPECIAL
	match String(plan.get("category", "")):
		"attack":
			return COLOR_EFFECT_ATTACK
		"guard":
			return COLOR_EFFECT_GUARD
		"dodge":
			return COLOR_EFFECT_DODGE
		"sprint":
			return COLOR_EFFECT_SPRINT
		"jump":
			return COLOR_EFFECT_JUMP
	return COLOR_TEXT_MUTED


func _jump_arc_points(start: Vector2i, finish: Vector2i, lift: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var from := _cell_center(start)
	var to := _cell_center(finish)
	for index in range(25):
		var progress := float(index) / 24.0
		var point := from.lerp(to, progress)
		point.y -= sin(progress * PI) * lift
		points.append(point)
	return points


func _draw_attack_signature(plan: Dictionary, color: Color) -> void:
	if plan.get("category", "") != "attack":
		return
	var action: String = plan.get("action", "")
	var origin: Vector2i = plan["origin"]
	var target: Vector2i = plan["target"]
	var source: Vector2i = plan.get("source_cell", target)
	var origin_center := _cell_center(origin)
	var source_center := _cell_center(source)
	var facing: Vector2i = plan.get("facing", Vector2i.ZERO)
	var facing_screen := Vector2.RIGHT
	if facing != Vector2i.ZERO:
		facing_screen = (_cell_center(source + facing) - source_center).normalized()
	var angle := facing_screen.angle()
	var signature_alpha := 0.62 + sin(effect_clock * 10.0) * 0.12

	match action:
		"drive":
			var end_center := _cell_center(target)
			var travel := (end_center - origin_center).normalized()
			var side := Vector2(-travel.y, travel.x)
			for streak_index in range(-2, 3):
				var offset := side * float(streak_index) * 5.0
				draw_line(
					origin_center + offset - travel * 8.0,
					end_center + offset + travel * 18.0,
					Color(color, 0.18 + 0.06 * float(3 - absi(streak_index))),
					1.6 + float(2 - absi(streak_index)) * 0.5,
					true
				)
		"hook", "sweep":
			var arc_radius := 34.0 if action == "hook" else 40.0
			draw_arc(
				source_center,
				arc_radius + sin(effect_clock * 8.0) * 2.0,
				angle - 2.18,
				angle + 1.18,
				30,
				Color(color, signature_alpha),
				7.0,
				true
			)
			draw_arc(
				source_center,
				arc_radius + 8.0,
				angle - 2.05,
				angle + 1.05,
				30,
				Color.WHITE,
				1.5,
				true
			)
		"clinch":
			var grab_center := _cell_center(target)
			draw_arc(grab_center, 23.0, -2.55, -0.55, 18, Color(color, 0.86), 4.0, true)
			draw_arc(grab_center, 23.0, 0.55, 2.55, 18, Color(color, 0.86), 4.0, true)
			draw_circle(grab_center, 5.0 + sin(effect_clock * 9.0) * 1.5, Color(color, 0.72))
		"lash":
			var zones: Array = plan.get("zones", [])
			if not zones.is_empty():
				var lash_end: Vector2i = zones[-1]
				var lash_points := PackedVector2Array()
				var start_screen := _cell_center(origin)
				var end_screen := _cell_center(lash_end)
				for index in range(13):
					var progress := float(index) / 12.0
					var point := start_screen.lerp(end_screen, progress)
					point += Vector2(0.0, sin(progress * PI * 3.0 + effect_clock * 8.0) * 5.0)
					lash_points.append(point)
				draw_polyline(lash_points, Color("eaf2ff"), 6.0, true)
				draw_polyline(lash_points, Color(color, 0.92), 3.3, true)
				for index in range(1, lash_points.size(), 2):
					draw_circle(lash_points[index], 3.3, Color("d9e7ff"))
		"snare":
			for raw_cell in plan.get("zones", []):
				var cell: Vector2i = raw_cell
				var rune_center := _cell_center(cell)
				draw_arc(rune_center, 18.0, 0.0, TAU, 8, Color(color, 0.76), 2.2, true)
				draw_line(rune_center + Vector2(-13.0, 0.0), rune_center + Vector2(13.0, 0.0), Color(color, 0.58), 1.8, true)
				draw_line(rune_center + Vector2(0.0, -13.0), rune_center + Vector2(0.0, 13.0), Color(color, 0.58), 1.8, true)
		"meteor", "skyhook":
			var impact_center := _cell_center(target)
			for ring_index in range(3):
				draw_arc(
					impact_center,
					18.0 + float(ring_index) * 10.0 + sin(effect_clock * 8.0 + float(ring_index)) * 2.0,
					0.0,
					TAU,
					30,
					Color(color, 0.72 - float(ring_index) * 0.16),
					3.2 - float(ring_index) * 0.6,
					true
				)

	if bool(plan.get("hits_air", false)):
		var high_cells: Array = [target] if bool(plan.get("special", false)) else plan.get("zones", [])
		for raw_cell in high_cells:
			var high_cell: Vector2i = raw_cell
			var high_center := _cell_center(high_cell) + Vector2(0.0, -30.0)
			var high_marker := PackedVector2Array([
				high_center + Vector2(0.0, -7.0),
				high_center + Vector2(6.0, 5.0),
				high_center + Vector2(-6.0, 5.0),
			])
			draw_colored_polygon(high_marker, Color(color, 0.82))


func _draw_route_arrow(points: PackedVector2Array, color: Color) -> void:
	if points.size() < 2:
		return
	var direction := (points[-1] - points[-2]).normalized()
	if direction.length() <= 0.0:
		return
	var perpendicular := Vector2(-direction.y, direction.x)
	var tip := points[-1] + direction * 8.0
	var arrow := PackedVector2Array([
		tip,
		points[-1] - direction * 6.0 + perpendicular * 6.0,
		points[-1] - direction * 6.0 - perpendicular * 6.0,
	])
	draw_colored_polygon(arrow, color)


func _draw_air_choice_numbers() -> void:
	for index in range(air_choice_order.size()):
		var cell: Vector2i = air_choice_order[index]
		var center: Vector2 = _cell_center(cell) + Vector2(0.0, -8.0)
		var choice_color: Color = (
			COLOR_PLAYER if air_attacker_id == PLAYER else COLOR_EFFECT_DODGE
		)
		draw_circle(center, 14.0, Color(0.05, 0.08, 0.11, 0.88))
		draw_arc(center, 14.0, 0.0, TAU, 24, choice_color, 2.4, true)
		draw_string(
			ThemeDB.fallback_font,
			center + Vector2(-7.0, 5.0),
			str(index + 1),
			HORIZONTAL_ALIGNMENT_CENTER,
			14.0,
			14,
			Color.WHITE
		)


func _draw_fighter(fighter_id: int) -> void:
	if fighters.is_empty():
		return
	var fighter: Dictionary = fighters[fighter_id]
	if not fighter["alive"]:
		return

	var visual_pos: Vector2 = fighter["visual_pos"]
	var ground_center := _cell_center_at(visual_pos)
	var air_height: float = float(fighter.get("air_height", 0.0))
	var center := ground_center + Vector2(0.0, -air_height)
	var tile_width := _row_width((visual_pos.y + 0.5) / float(BOARD_HEIGHT)) / float(BOARD_WIDTH)
	var radius := clampf(tile_width * 0.27, 11.0, 17.0)
	var color: Color = fighter["color"]

	var shadow_ratio := clampf(1.0 - air_height / 150.0, 0.42, 1.0)
	draw_circle(
		ground_center + Vector2(0.0, radius * 0.55),
		radius * shadow_ratio,
		Color(0.07, 0.10, 0.12, 0.30 * shadow_ratio)
	)
	if air_height > 4.0:
		draw_line(
			ground_center,
			center + Vector2(0.0, radius),
			Color(COLOR_EFFECT_JUMP, 0.24),
			1.4,
			true
		)
		draw_arc(
			center,
			radius + 8.0 + sin(effect_clock * 12.0) * 2.0,
			0.0,
			TAU,
			28,
			Color(COLOR_EFFECT_JUMP, 0.58),
			2.2,
			true
		)
	if fighter_id == PLAYER and stage in ["choose_action", "select_target"]:
		draw_arc(ground_center, radius + 7.0, 0.0, TAU, 32, Color("efb642"), 3.0, true)
	elif fighter_id == BOT and not game_over:
		draw_arc(ground_center, radius + 6.0, 0.0, TAU, 28, Color(0.23, 0.43, 0.79, 0.55), 2.0, true)

	if fighter_id == PLAYER:
		var body := PackedVector2Array([
			center + Vector2(-radius * 0.78, radius * 0.72),
			center + Vector2(-radius * 0.58, -radius * 0.12),
			center + Vector2(0.0, -radius * 0.52),
			center + Vector2(radius * 0.58, -radius * 0.12),
			center + Vector2(radius * 0.78, radius * 0.72),
		])
		draw_colored_polygon(body, color)
		draw_polyline(_closed_polygon(body), Color("27313a"), 1.8, true)
		draw_circle(center + Vector2(0.0, -radius * 0.61), radius * 0.39, color)
		draw_arc(center + Vector2(0.0, -radius * 0.61), radius * 0.39, 0.0, TAU, 20, Color("27313a"), 1.8, true)
	else:
		var body := PackedVector2Array([
			center + Vector2(-radius * 0.54, radius * 0.73),
			center + Vector2(-radius * 0.44, -radius * 0.18),
			center + Vector2(0.0, -radius * 0.50),
			center + Vector2(radius * 0.44, -radius * 0.18),
			center + Vector2(radius * 0.54, radius * 0.73),
		])
		draw_colored_polygon(body, color)
		draw_polyline(_closed_polygon(body), Color("27313a"), 1.8, true)
		draw_circle(center + Vector2(0.0, -radius * 0.62), radius * 0.36, color)
		draw_arc(center + Vector2(0.0, -radius * 0.62), radius * 0.36, 0.0, TAU, 20, Color("27313a"), 1.8, true)
		draw_arc(center, radius * 0.92, -2.7, 0.45, 20, Color("b8d1ff"), 2.2, true)
		draw_circle(center + Vector2(radius * 0.88, -radius * 0.15), 3.2, Color("d8e6ff"))

	var facing: Vector2i = fighter["facing"]
	var facing_screen := _cell_center_at(visual_pos + Vector2(facing)) - ground_center
	if facing_screen.length() > 0.0:
		var facing_vector := facing_screen.normalized()
		draw_line(center, center + facing_vector * (radius + 5.0), Color.WHITE, 2.5, true)
		draw_circle(center + facing_vector * (radius + 6.0), 2.8, Color.WHITE)

	var hp_width := radius * 1.9
	var hp_rect := Rect2(center + Vector2(-hp_width * 0.5, -radius - 15.0), Vector2(hp_width, 4.0))
	draw_rect(hp_rect, Color(0.12, 0.16, 0.19, 0.50), true)
	var health_ratio: float = float(fighter["hp"]) / float(MAX_HEALTH)
	draw_rect(
		Rect2(hp_rect.position, Vector2(hp_rect.size.x * health_ratio, hp_rect.size.y)),
		Color("3dba70"),
		true
	)
	_draw_fighter_badge(fighter_id, center, radius)


func _draw_fighter_badge(fighter_id: int, center: Vector2, radius: float) -> void:
	var plan: Dictionary = active_player_plan if fighter_id == PLAYER else active_bot_plan
	var label := "YOU" if fighter_id == PLAYER else "BOT"
	var accent: Color = fighters[fighter_id]["color"]
	if stage in ["air_choice", "air_choice_locked"]:
		if fighter_id == air_attacker_id:
			label += "  •  AIR ATTACK"
			accent = COLOR_EFFECT_ATTACK
		elif fighter_id == air_defender_id:
			label += "  •  AIR DRIFT"
			accent = COLOR_EFFECT_DODGE
	elif stage == "animating" and not plan.is_empty():
		var category := "SPECIAL" if bool(plan.get("special", false)) else String(plan["category"]).to_upper()
		label += "  •  " + category
		accent = _plan_effect_color(plan)

	var label_width := maxf(48.0, float(label.length()) * 7.2 + 14.0)
	var label_rect := Rect2(
		center + Vector2(-label_width * 0.5, radius + 8.0),
		Vector2(label_width, 19.0)
	)
	draw_rect(label_rect, Color(0.06, 0.09, 0.12, 0.82), true)
	draw_rect(label_rect, Color(accent, 0.95), false, 1.5)
	draw_string(
		ThemeDB.fallback_font,
		label_rect.position + Vector2(0.0, 14.0),
		label,
		HORIZONTAL_ALIGNMENT_CENTER,
		label_rect.size.x,
		11,
		Color.WHITE
	)


func _draw_combat_effects() -> void:
	for effect in combat_effects:
		var duration: float = maxf(0.01, float(effect["duration"]))
		var life: float = maxf(0.0, float(effect["life"]))
		var progress := clampf(1.0 - life / duration, 0.0, 1.0)
		var grid_position: Vector2 = effect["position"]
		var screen_offset: Vector2 = effect.get("screen_offset", Vector2.ZERO)
		var center := _cell_center_at(grid_position) + screen_offset
		var color: Color = effect["color"]

		if effect["kind"] == "burst":
			var fade := 1.0 - progress
			var radius := 8.0 + progress * 34.0
			draw_circle(center, maxf(2.0, 9.0 * fade), Color(color, 0.34 * fade))
			draw_arc(
				center,
				radius,
				0.0,
				TAU,
				28,
				Color(color, 0.92 * fade),
				3.0,
				true
			)
			for ray_index in range(8):
				var angle := float(ray_index) * TAU / 8.0 + effect_clock * 0.35
				var ray := Vector2(cos(angle), sin(angle))
				draw_line(
					center + ray * radius * 0.38,
					center + ray * radius,
					Color(color, 0.78 * fade),
					2.4,
					true
				)
		elif effect["kind"] == "slash":
			var fade := 1.0 - progress
			var slash_angle: float = float(effect["angle"])
			var slash_radius := 16.0 + progress * 31.0
			draw_arc(
				center,
				slash_radius,
				slash_angle - 1.12,
				slash_angle + 1.12,
				26,
				Color(color, 0.90 * fade),
				9.0 * fade + 1.0,
				true
			)
			draw_arc(
				center,
				slash_radius + 4.0,
				slash_angle - 1.02,
				slash_angle + 1.02,
				26,
				Color(1.0, 1.0, 1.0, 0.76 * fade),
				2.0,
				true
			)
		elif effect["kind"] == "shockwave":
			var fade := 1.0 - progress
			for ring_index in range(3):
				var ring_progress := clampf(progress - float(ring_index) * 0.10, 0.0, 1.0)
				var radius := 8.0 + ring_progress * (45.0 + float(ring_index) * 12.0)
				draw_arc(
					center,
					radius,
					0.0,
					TAU,
					34,
					Color(color, fade * (0.82 - float(ring_index) * 0.18)),
					maxf(1.2, 4.0 - float(ring_index)),
					true
				)
		elif effect["kind"] == "debris":
			var fade := 1.0 - progress
			var seed_value: float = float(effect.get("seed", 0.0))
			for particle_index in range(12):
				var particle_angle := (
					float(particle_index) * TAU / 12.0
					+ seed_value
					+ sin(float(particle_index) * 3.1) * 0.22
				)
				var direction := Vector2(cos(particle_angle), sin(particle_angle))
				var distance := progress * (24.0 + float((particle_index * 7) % 19))
				var particle_center := center + direction * distance + Vector2(0.0, progress * progress * 17.0)
				var particle_size := maxf(1.0, (4.8 - progress * 3.2) * fade)
				draw_rect(
					Rect2(
						particle_center - Vector2.ONE * particle_size * 0.5,
						Vector2.ONE * particle_size
					),
					Color(color, 0.88 * fade),
					true
				)
		elif effect["kind"] == "trail":
			var fade := 1.0 - progress
			var from_position: Vector2 = effect["from_position"]
			var to_position: Vector2 = effect["to_position"]
			var from_screen := _cell_center_at(from_position)
			var to_screen := _cell_center_at(to_position)
			var travel := to_screen - from_screen
			var head := from_screen + travel * clampf(progress * 1.35, 0.0, 1.0)
			var tail := from_screen + travel * clampf(progress * 1.35 - 0.45, 0.0, 1.0)
			var width := 13.0 * fade + 2.0
			draw_line(tail, head, Color(color, 0.24 * fade), width + 9.0, true)
			draw_line(tail, head, Color(color, 0.82 * fade), width, true)
			draw_line(tail, head, Color.WHITE, maxf(1.0, width * 0.20), true)
		elif effect["kind"] == "text":
			var fade := minf(1.0, life / 0.18)
			var label: String = effect["text"]
			var stack_offset: float = effect["stack_offset"]
			var text_position := center + Vector2(0.0, -26.0 - progress * 28.0 - stack_offset)
			var label_width := clampf(float(label.length()) * 8.4 + 18.0, 62.0, 170.0)
			var background := Rect2(
				text_position + Vector2(-label_width * 0.5, -15.0),
				Vector2(label_width, 23.0)
			)
			draw_rect(background, Color(0.04, 0.06, 0.08, 0.72 * fade), true)
			draw_rect(background, Color(color, 0.90 * fade), false, 1.5)
			draw_string(
				ThemeDB.fallback_font,
				text_position + Vector2(-label_width * 0.5, 2.0),
				label,
				HORIZONTAL_ALIGNMENT_CENTER,
				label_width,
				15,
				Color(1.0, 1.0, 1.0, fade)
			)


func _add_impact_burst(
	grid_position: Vector2,
	color: Color = COLOR_EFFECT_IMPACT,
	screen_offset: Vector2 = Vector2.ZERO
) -> void:
	combat_effects.append({
		"kind": "burst",
		"position": grid_position,
		"color": color,
		"life": 0.55,
		"duration": 0.55,
		"screen_offset": screen_offset,
	})


func _add_floating_cue(
	grid_position: Vector2,
	text: String,
	color: Color,
	duration: float = 0.82,
	screen_offset: Vector2 = Vector2.ZERO
) -> void:
	var stack := 0
	for effect in combat_effects:
		if effect["kind"] != "text":
			continue
		var existing_position: Vector2 = effect["position"]
		if existing_position.distance_to(grid_position) < 0.15:
			stack += 1
	combat_effects.append({
		"kind": "text",
		"position": grid_position,
		"text": text,
		"color": color,
		"life": duration,
		"duration": duration,
		"stack_offset": float(stack) * 21.0,
		"screen_offset": screen_offset,
	})


func _add_slash_effect(
	grid_position: Vector2,
	color: Color,
	angle: float = 0.0,
	screen_offset: Vector2 = Vector2.ZERO
) -> void:
	combat_effects.append({
		"kind": "slash",
		"position": grid_position,
		"color": color,
		"angle": angle,
		"life": 0.38,
		"duration": 0.38,
		"screen_offset": screen_offset,
	})


func _add_shockwave(
	grid_position: Vector2,
	color: Color,
	screen_offset: Vector2 = Vector2.ZERO
) -> void:
	combat_effects.append({
		"kind": "shockwave",
		"position": grid_position,
		"color": color,
		"life": 0.58,
		"duration": 0.58,
		"screen_offset": screen_offset,
	})


func _add_debris(grid_position: Vector2, color: Color) -> void:
	combat_effects.append({
		"kind": "debris",
		"position": grid_position,
		"color": color,
		"seed": effect_clock * 0.71 + grid_position.x * 0.39 + grid_position.y * 0.23,
		"life": 0.72,
		"duration": 0.72,
		"screen_offset": Vector2.ZERO,
	})


func _add_motion_trail(from_position: Vector2, to_position: Vector2, color: Color) -> void:
	combat_effects.append({
		"kind": "trail",
		"position": from_position,
		"from_position": from_position,
		"to_position": to_position,
		"color": color,
		"life": 0.44,
		"duration": 0.44,
		"screen_offset": Vector2.ZERO,
	})


func _trigger_camera_impact(strength: float, color: Color) -> void:
	screen_shake = maxf(screen_shake, strength)
	screen_flash_color = color
	screen_flash_duration = 0.16
	screen_flash_life = screen_flash_duration
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hovered_cell = _screen_to_cell(event.position)
		queue_redraw()
		return

	if not (event is InputEventMouseButton):
		return
	if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	if game_over:
		return

	var cell := _screen_to_cell(event.position)
	if stage == "air_choice":
		if selection_paths.has(cell):
			_lock_air_choice(cell)
		return
	if stage != "select_target":
		return
	if selection_paths.has(cell):
		if selected_action in ["dodge", "sprint"]:
			_handle_movement_click(cell)
		else:
			_lock_player_plan(cell)


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1:
			_choose_action("drive")
		KEY_2:
			_choose_action("hook")
		KEY_3:
			_choose_action("clinch")
		KEY_4:
			_choose_action("meteor")
		KEY_G:
			_choose_action("guard")
		KEY_D:
			_choose_action("dodge")
		KEY_S:
			_choose_action("sprint")
		KEY_J:
			_choose_action("jump")
		KEY_ESCAPE:
			_cancel_selection()
		KEY_R:
			if game_over:
				_start_new_match()


func _create_interface() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(1016.0, 24.0)
	panel.size = Vector2(396.0, 852.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("f8f9f7")
	panel_style.border_color = Color("aeb8bf")
	panel_style.set_border_width_all(1)
	panel_style.corner_radius_top_left = 12
	panel_style.corner_radius_top_right = 12
	panel_style.corner_radius_bottom_right = 12
	panel_style.corner_radius_bottom_left = 12
	panel_style.shadow_color = Color(0.08, 0.12, 0.15, 0.18)
	panel_style.shadow_size = 8
	panel.add_theme_stylebox_override("panel", panel_style)
	add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 13)
	margin.add_theme_constant_override("margin_bottom", 13)
	panel.add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	margin.add_child(content)

	var title := Label.new()
	title.text = "BRAWLER  VS  CHAINFIGHTER"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", COLOR_TEXT)
	content.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "HUMAN VS RELENTLESS BOT  •  MANUAL JUGGLES v0.5"
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	content.add_child(subtitle)

	var effect_legend := Label.new()
	effect_legend.text = "RED attack • BLUE guard • GREEN dodge\nORANGE sprint • CYAN jump • PURPLE special"
	effect_legend.custom_minimum_size = Vector2(0.0, 28.0)
	effect_legend.add_theme_font_size_override("font_size", 11)
	effect_legend.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	content.add_child(effect_legend)

	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(0.0, 38.0)
	status_label.add_theme_font_size_override("font_size", 17)
	status_label.add_theme_color_override("font_color", COLOR_TEXT)
	content.add_child(status_label)

	timer_label = Label.new()
	timer_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	content.add_child(timer_label)

	stats_label = Label.new()
	stats_label.custom_minimum_size = Vector2(0.0, 78.0)
	stats_label.add_theme_font_size_override("font_size", 14)
	stats_label.add_theme_color_override("font_color", COLOR_TEXT)
	content.add_child(stats_label)

	bot_lock_label = Label.new()
	bot_lock_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bot_lock_label.custom_minimum_size = Vector2(0.0, 42.0)
	bot_lock_label.add_theme_font_size_override("font_size", 12)
	bot_lock_label.add_theme_color_override("font_color", Color("365f9f"))
	content.add_child(bot_lock_label)

	var action_title := Label.new()
	action_title.text = "Choose your opening plan"
	action_title.add_theme_font_size_override("font_size", 15)
	action_title.add_theme_color_override("font_color", COLOR_TEXT)
	content.add_child(action_title)

	_add_action_button(content, "drive", "1  Drive Punch  •  straight pursuit + push", Color("c95055"))
	_add_action_button(content, "hook", "2  Sweeping Hook  •  high fan + launch", Color("c95055"))
	_add_action_button(content, "clinch", "3  Clinch Throw  •  catch a nearby route", Color("c95055"))
	_add_action_button(content, "meteor", "4  Meteor Break  •  3 C + leap impact", Color("9b4eb0"))
	_add_action_button(content, "guard", "G  Directional Guard  •  hold + counter", Color("3974b9"))
	_add_action_button(content, "dodge", "D  Dodge Route  •  evade 1–2 tiles", Color("2b8b65"))
	_add_action_button(content, "sprint", "S  Sprint Route  •  travel up to 4 tiles", Color("d18a24"))
	_add_action_button(content, "jump", "J  Jump Arc  •  clear terrain + evade low", Color("259aa5"))

	cancel_button = Button.new()
	cancel_button.text = "Cancel route / direction  (Esc)"
	cancel_button.custom_minimum_size = Vector2(0.0, 31.0)
	_style_button(cancel_button, Color("65727c"), true)
	cancel_button.pressed.connect(_cancel_selection)
	content.add_child(cancel_button)

	hint_label = Label.new()
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.custom_minimum_size = Vector2(0.0, 50.0)
	hint_label.add_theme_font_size_override("font_size", 12)
	hint_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	content.add_child(hint_label)

	history_label = Label.new()
	history_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	history_label.custom_minimum_size = Vector2(0.0, 46.0)
	history_label.add_theme_font_size_override("font_size", 12)
	history_label.add_theme_color_override("font_color", COLOR_TEXT)
	content.add_child(history_label)

	log_label = Label.new()
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_label.custom_minimum_size = Vector2(0.0, 56.0)
	log_label.add_theme_font_size_override("font_size", 12)
	log_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	content.add_child(log_label)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(spacer)

	restart_button = Button.new()
	restart_button.text = "New Match  •  reshuffle the bot"
	restart_button.custom_minimum_size = Vector2(0.0, 36.0)
	_style_button(restart_button, Color("33414c"), true)
	restart_button.pressed.connect(_start_new_match)
	content.add_child(restart_button)


func _add_action_button(parent: VBoxContainer, action: String, text: String, accent: Color) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 35.0)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.toggle_mode = true
	_style_button(button, accent, false)
	button.pressed.connect(_choose_action.bind(action))
	parent.add_child(button)
	action_buttons[action] = button


func _style_button(button: Button, accent: Color, dark: bool) -> void:
	var normal_background := Color("33414c") if dark else Color("edf0f1")
	var hover_background := Color("40515f") if dark else Color("f7f8f8")
	var normal_border := accent
	button.add_theme_color_override("font_color", Color.WHITE if dark else COLOR_TEXT)
	button.add_theme_color_override("font_hover_color", Color.WHITE if dark else COLOR_TEXT)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color("8a949c"))
	button.add_theme_stylebox_override("normal", _button_style(normal_background, normal_border))
	button.add_theme_stylebox_override("hover", _button_style(hover_background, accent.lightened(0.08)))
	button.add_theme_stylebox_override("pressed", _button_style(accent, accent.darkened(0.15)))
	button.add_theme_stylebox_override("disabled", _button_style(Color("e3e6e7"), Color("c7ced2")))


func _button_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_right = 6
	style.corner_radius_bottom_left = 6
	style.content_margin_left = 11.0
	style.content_margin_right = 9.0
	return style


func _start_new_match() -> void:
	fighters.clear()
	breakable_walls.clear()
	armored_walls.clear()
	armored_wall_durability.clear()
	energy_tokens.clear()
	player_category_history.clear()
	bot_category_history.clear()
	player_action_history.clear()
	bot_action_history.clear()
	player_air_drift_history.clear()
	player_air_target_history.clear()
	bot_air_drift_history.clear()
	bot_air_target_history.clear()
	last_exchange_advantage = "neutral"
	decision_times.clear()
	combat_log.clear()
	impact_cells.clear()
	destroyed_wall_effects.clear()
	combat_effects.clear()
	screen_shake = 0.0
	screen_flash_life = 0.0
	screen_flash_duration = 0.0
	screen_flash_color = Color.TRANSPARENT
	active_player_plan.clear()
	active_bot_plan.clear()
	pending_route_path.clear()
	air_choice_order.clear()
	air_choice_result = Vector2i(-1, -1)
	air_attacker_id = -1
	air_defender_id = -1
	air_combo_hit_count = 0

	for cell in INITIAL_BREAKABLE_WALLS:
		breakable_walls.append(cell)
	for cell in PILLAR_CELLS:
		armored_walls.append(cell)
		armored_wall_durability[cell] = ARMORED_WALL_MAX_DURABILITY

	fighters.append({
		"name": "Brawler",
		"archetype": "brawler",
		"pos": Vector2i(4, 9),
		"visual_pos": Vector2(4, 9),
		"air_height": 0.0,
		"facing": Vector2i(0, -1),
		"hp": MAX_HEALTH,
		"c": STARTING_C,
		"alive": true,
		"color": COLOR_PLAYER,
		"damage_dealt": 0,
		"reads_won": 0,
		"specials": 0,
		"jump_cooldown": 0,
	})
	fighters.append({
		"name": "Chainfighter",
		"archetype": "chainfighter",
		"pos": Vector2i(8, 3),
		"visual_pos": Vector2(8, 3),
		"air_height": 0.0,
		"facing": Vector2i(0, 1),
		"hp": MAX_HEALTH,
		"c": STARTING_C,
		"alive": true,
		"color": COLOR_BOT,
		"damage_dealt": 0,
		"reads_won": 0,
		"specials": 0,
		"jump_cooldown": 0,
	})

	_spawn_initial_energy(5)
	exchange_number = 1
	game_over = false
	banner_text = ""
	banner_color = Color.TRANSPARENT
	_log_event("New duel. The Chainfighter locks every plan before you choose.")
	_begin_exchange()
	queue_redraw()


func _begin_exchange() -> void:
	if game_over or _check_for_winner():
		return

	stage = "choose_action"
	selected_action = ""
	selection_paths.clear()
	pending_route_path.clear()
	air_choice_order.clear()
	air_choice_result = Vector2i(-1, -1)
	air_attacker_id = -1
	air_defender_id = -1
	air_combo_hit_count = 0
	player_plan.clear()
	active_player_plan.clear()
	active_bot_plan.clear()
	impact_cells.clear()
	destroyed_wall_effects.clear()
	banner_text = ""
	hovered_cell = Vector2i(-1, -1)

	# This is the fairness boundary: the bot commits here, before the player can
	# select a category, route, target, or direction.
	bot_plan = _choose_bot_plan()
	decision_started_msec = Time.get_ticks_msec()
	status_label.text = "Exchange %d — choose your plan." % exchange_number
	hint_label.text = "Pick one action, then choose its route, target square, or guarded direction on the arena."
	_update_interface()
	queue_redraw()


func _choose_action(action: String) -> void:
	if game_over or stage == "animating":
		return
	if stage == "air_choice":
		match action:
			"drive":
				_lock_air_choice_by_index(0)
			"hook":
				_lock_air_choice_by_index(1)
			"clinch":
				_lock_air_choice_by_index(2)
		return
	if stage == "select_target":
		if selected_action == action:
			_cancel_selection()
		return
	if stage != "choose_action":
		return
	if action == "meteor" and fighters[PLAYER]["c"] < SPECIAL_COST:
		status_label.text = "Meteor Break needs %d C." % SPECIAL_COST
		return
	if action == "jump" and int(fighters[PLAYER]["jump_cooldown"]) > 0:
		status_label.text = "Jump is cooling down for %d more exchange(s)." % int(
			fighters[PLAYER]["jump_cooldown"]
		)
		hint_label.text = "Use Dodge for a short evade or Sprint to reposition while Jump recovers."
		return

	selected_action = action
	selection_paths = _selection_paths_for_action(action, PLAYER)
	if selection_paths.is_empty():
		selected_action = ""
		status_label.text = "That action has no legal route from this square."
		_update_interface()
		queue_redraw()
		return

	stage = "select_target"
	match action:
		"drive":
			status_label.text = "Drive Punch — choose a straight attack square."
			hint_label.text = "The highlighted line is both your approach and threat. A breakable wall in the route becomes a Breach Drive."
		"hook":
			status_label.text = "Sweeping Hook — choose your one-tile entry."
			hint_label.text = "The wide fan catches lateral movement and Jump landings. A clean launch opens two player-chosen air follow-ups."
		"clinch":
			status_label.text = "Clinch Throw — choose one adjacent interception square."
			hint_label.text = "You stay anchored. If the opponent's route enters that square, you grab and launch them."
		"meteor":
			status_label.text = "Meteor Break — choose a landing square within four tiles."
			hint_label.text = "You leap over obstacles and strike both heights in the landing cross. Landing on a breakable wall destroys it."
		"guard":
			status_label.text = "Directional Guard — choose the lane you face."
			hint_label.text = "You do not move. A normal attack entering from the guarded side is blocked and countered; side and rear attacks bypass it."
		"dodge":
			status_label.text = "Dodge — choose the first tile of your route."
			hint_label.text = "After the first tile, click it again to stop or choose one highlighted second tile. The exact route can cross an attack."
		"sprint":
			status_label.text = "Sprint — choose the first tile of your route."
			hint_label.text = "Build a route up to four tiles. Sprint closes distance quickly, but it does not evade attacks or earn a Dodge reward."
		"jump":
			status_label.text = "Jump Arc — choose a landing square 2–3 tiles away."
			hint_label.text = "Jump clears terrain and avoids low attacks, but then enters a two-exchange cooldown. A rising hit starts a manual air combo."
	_update_interface()
	queue_redraw()


func _cancel_selection() -> void:
	if game_over or stage != "select_target":
		return
	stage = "choose_action"
	selected_action = ""
	selection_paths.clear()
	pending_route_path.clear()
	hovered_cell = Vector2i(-1, -1)
	status_label.text = "Exchange %d — choose another plan." % exchange_number
	hint_label.text = "The bot's hidden plan is already locked and does not change when you cancel."
	_update_interface()
	queue_redraw()


func _lock_air_choice_by_index(choice_index: int) -> void:
	if stage != "air_choice":
		return
	if choice_index < 0 or choice_index >= air_choice_order.size():
		return
	_lock_air_choice(air_choice_order[choice_index])


func _lock_air_choice(cell: Vector2i) -> void:
	if stage != "air_choice" or not selection_paths.has(cell):
		return
	air_choice_result = cell
	stage = "air_choice_locked"
	selection_paths.clear()
	hovered_cell = Vector2i(-1, -1)
	decision_started_msec = 0
	_update_interface()
	queue_redraw()
	air_choice_locked.emit(cell)


func _selection_paths_for_action(action: String, actor_id: int) -> Dictionary:
	match action:
		"drive":
			return _drive_paths(actor_id)
		"hook":
			return _one_step_paths(actor_id)
		"clinch":
			return _clinch_choices(actor_id)
		"meteor":
			return _meteor_choices(actor_id)
		"guard":
			return _guard_choices(actor_id)
		"dodge":
			return _one_step_paths(actor_id)
		"sprint":
			return _one_step_paths(actor_id)
		"jump":
			return _jump_choices(actor_id)
	return {}


func _handle_movement_click(choice: Vector2i) -> void:
	if not selection_paths.has(choice):
		return
	# Dictionary values lose their typed-Array metadata. Array.duplicate() then
	# returns a plain Array, which cannot be assigned directly to
	# Array[Vector2i] at runtime. Copy through assign() to preserve the route's
	# explicit Vector2i type for both Dodge and Sprint.
	var chosen_path: Array[Vector2i] = []
	chosen_path.assign(selection_paths[choice])
	var move_limit := DODGE_RANGE if selected_action == "dodge" else SPRINT_RANGE

	# Clicking the current endpoint confirms the route. Advancing to a new
	# highlighted tile extends it by one step.
	if not pending_route_path.is_empty() and choice == pending_route_path[-1]:
		_lock_player_plan(choice)
		return

	pending_route_path = chosen_path
	var steps_taken := pending_route_path.size() - 1
	if steps_taken >= move_limit:
		_lock_player_plan(choice)
		return

	selection_paths.clear()
	selection_paths[choice] = pending_route_path.duplicate()
	for direction in DIRECTIONS:
		var next := choice + direction
		if pending_route_path.has(next):
			continue
		if _can_stand(next, PLAYER, false):
			var route := pending_route_path.duplicate()
			route.append(next)
			selection_paths[next] = route

	var action_name := "Dodge" if selected_action == "dodge" else "Sprint"
	status_label.text = "%s route — %d/%d tiles. Stop here or extend." % [
		action_name, steps_taken, move_limit
	]
	hint_label.text = "Click the current tile again to finish, or choose an adjacent highlight to add another route tile."
	_update_interface()
	queue_redraw()


func _drive_paths(actor_id: int) -> Dictionary:
	var result: Dictionary = {}
	var origin: Vector2i = fighters[actor_id]["pos"]
	var opponent_id := _other_fighter(actor_id)
	for direction in DIRECTIONS:
		var path: Array[Vector2i] = [origin]
		var crossed_breakable := false
		for distance in range(1, 4):
			var cell: Vector2i = origin + direction * int(distance)
			if not _inside_board(cell) or armored_walls.has(cell):
				break
			if breakable_walls.has(cell):
				if crossed_breakable:
					break
				crossed_breakable = true
				path.append(cell)
				result[cell] = path.duplicate()
				continue
			if _fighter_at(cell) != -1:
				if _fighter_at(cell) == opponent_id:
					path.append(cell)
					result[cell] = path.duplicate()
				break
			path.append(cell)
			result[cell] = path.duplicate()
	return result


func _one_step_paths(actor_id: int) -> Dictionary:
	var result: Dictionary = {}
	var origin: Vector2i = fighters[actor_id]["pos"]
	for direction in DIRECTIONS:
		var cell := origin + direction
		if _can_stand(cell, actor_id, false):
			result[cell] = [origin, cell]
	return result


func _clinch_choices(actor_id: int) -> Dictionary:
	var result: Dictionary = {}
	var origin: Vector2i = fighters[actor_id]["pos"]
	for direction in DIRECTIONS:
		var cell := origin + direction
		if not _inside_board(cell) or armored_walls.has(cell) or breakable_walls.has(cell):
			continue
		result[cell] = [origin]
	return result


func _meteor_choices(actor_id: int) -> Dictionary:
	var result: Dictionary = {}
	var origin: Vector2i = fighters[actor_id]["pos"]
	for y in range(BOARD_HEIGHT):
		for x in range(BOARD_WIDTH):
			var cell := Vector2i(x, y)
			var distance := _manhattan(origin, cell)
			if distance < 1 or distance > 4:
				continue
			if armored_walls.has(cell):
				continue
			if _fighter_at(cell) == actor_id:
				continue
			result[cell] = [origin, cell]
	return result


func _jump_choices(actor_id: int) -> Dictionary:
	var result: Dictionary = {}
	if int(fighters[actor_id].get("jump_cooldown", 0)) > 0:
		return result
	var origin: Vector2i = fighters[actor_id]["pos"]
	for y in range(BOARD_HEIGHT):
		for x in range(BOARD_WIDTH):
			var cell := Vector2i(x, y)
			var distance := _manhattan(origin, cell)
			if distance < JUMP_MIN_RANGE or distance > JUMP_RANGE:
				continue
			if not _can_stand(cell, actor_id, false):
				continue
			result[cell] = [origin, cell]
	return result


func _guard_choices(actor_id: int) -> Dictionary:
	var result: Dictionary = {}
	var origin: Vector2i = fighters[actor_id]["pos"]
	for direction in DIRECTIONS:
		var cell := origin + direction
		if _inside_board(cell):
			result[cell] = [origin]
	return result


func _build_player_plan(action: String, choice: Vector2i) -> Dictionary:
	if not selection_paths.has(choice):
		return {}
	var origin: Vector2i = fighters[PLAYER]["pos"]
	var path: Array = selection_paths[choice]

	match action:
		"drive":
			var drive_direction := _cardinal_direction(choice - origin)
			var drive_zones: Array[Vector2i] = []
			var drive_breaks: Array[Vector2i] = []
			for index in range(1, path.size()):
				var path_cell: Vector2i = path[index]
				drive_zones.append(path_cell)
				if breakable_walls.has(path_cell):
					drive_breaks.append(path_cell)
			var forward_cell := choice + drive_direction
			if _inside_board(forward_cell) and not armored_walls.has(forward_cell):
				drive_zones.append(forward_cell)
			var drive_name := "Drive Punch"
			if not drive_breaks.is_empty():
				drive_name = "Breach Drive"
			elif _path_touches_pillar(path):
				drive_name = "Armored-Wall Drive"
			var drive_plan := _make_plan(
				PLAYER, "drive", drive_name, "attack", path, choice,
				drive_direction, _unique_cells(drive_zones), 2, 2, 0, false, true
			)
			drive_plan["break_cells"] = drive_breaks
			drive_plan["force_mode"] = "push"
			drive_plan["source_cell"] = choice
			drive_plan["attack_height"] = "ground"
			return drive_plan
		"hook":
			var hook_direction := _cardinal_direction(choice - origin)
			var hook_left := _left_of(hook_direction)
			var hook_zones := _valid_attack_cells([
				choice,
				choice + hook_direction,
				choice + hook_left,
				choice - hook_left,
			])
			var hook_name := "Sweeping Hook"
			if _adjacent_to_any(choice, armored_walls):
				hook_name = "Armored-Wall Rebound Hook"
			elif _adjacent_to_any(choice, breakable_walls):
				hook_name = "Wall-Skim Hook"
			var hook_plan := _make_plan(
				PLAYER, "hook", hook_name, "attack", path, choice,
				hook_direction, hook_zones, 1, 1, 0, false, true
			)
			hook_plan["force_mode"] = "push"
			hook_plan["source_cell"] = choice
			hook_plan["attack_height"] = "high"
			hook_plan["hits_air"] = true
			hook_plan["launches"] = true
			return hook_plan
		"clinch":
			var clinch_direction := _cardinal_direction(choice - origin)
			var clinch_name := "Clinch Throw"
			if _adjacent_to_any(choice, breakable_walls) or _adjacent_to_any(choice, armored_walls):
				clinch_name = "Wallbreaker Clinch"
			var clinch_plan := _make_plan(
				PLAYER, "clinch", clinch_name, "attack", path, choice,
				clinch_direction, [choice], 2, 2, 0, false, true
			)
			clinch_plan["force_mode"] = "push"
			clinch_plan["source_cell"] = origin
			clinch_plan["attack_height"] = "ground"
			return clinch_plan
		"meteor":
			var meteor_direction := _cardinal_direction(choice - origin)
			var meteor_name := "Meteor Break"
			var meteor_breaks: Array[Vector2i] = []
			if breakable_walls.has(choice):
				meteor_name = "Rubble Meteor"
				meteor_breaks.append(choice)
			elif _adjacent_to_any(choice, armored_walls):
				meteor_name = "Armored-Wall Meteor"
			var meteor_plan := _make_plan(
				PLAYER, "meteor", meteor_name, "attack", path, choice,
				meteor_direction, _cross_cells(choice, true), 2, 2,
				SPECIAL_COST, true, false
			)
			meteor_plan["break_cells"] = meteor_breaks
			meteor_plan["force_mode"] = "push"
			meteor_plan["source_cell"] = choice
			meteor_plan["attack_height"] = "all"
			meteor_plan["hits_air"] = true
			meteor_plan["launches"] = true
			return meteor_plan
		"guard":
			var guard_direction := _cardinal_direction(choice - origin)
			var guard_plan := _make_plan(
				PLAYER, "guard", _contextual_guard_name(origin, guard_direction),
				"guard", path, origin, guard_direction,
				_guard_zone(origin, guard_direction), 0, 0, 0, false, false
			)
			guard_plan["guard_dir"] = guard_direction
			guard_plan["source_cell"] = origin
			return guard_plan
		"dodge":
			var dodge_direction := _cardinal_direction(choice - origin)
			var dodge_plan := _make_plan(
				PLAYER, "dodge", _contextual_dodge_name(path, "Burst Dodge"),
				"dodge", path, choice, dodge_direction, [], 0, 0, 0, false, false
			)
			dodge_plan["source_cell"] = choice
			return dodge_plan
		"sprint":
			var sprint_direction: Vector2i = path[-1] - path[-2]
			var sprint_plan := _make_plan(
				PLAYER, "sprint", _contextual_sprint_name(path, "Closing Sprint"),
				"sprint", path, choice, sprint_direction, [], 0, 0, 0, false, false
			)
			sprint_plan["source_cell"] = choice
			return sprint_plan
		"jump":
			var jump_direction := _cardinal_direction(choice - origin)
			var jump_plan := _make_plan(
				PLAYER, "jump", _contextual_jump_name(origin, choice, "Jump Arc"),
				"jump", path, choice, jump_direction, [], 0, 0, 0, false, false
			)
			jump_plan["source_cell"] = choice
			jump_plan["airborne"] = true
			return jump_plan
	return {}


func _make_plan(
	actor_id: int,
	action: String,
	display_name: String,
	category: String,
	path: Array,
	target: Vector2i,
	facing: Vector2i,
	zones: Array,
	damage: int,
	knockback: int,
	cost: int,
	special: bool,
	tracks_route: bool
) -> Dictionary:
	return {
		"actor": actor_id,
		"action": action,
		"name": display_name,
		"category": category,
		"origin": fighters[actor_id]["pos"],
		"path": path.duplicate(),
		"resolved_path": path.duplicate(),
		"target": target,
		"facing": facing,
		"zones": zones.duplicate(),
		"damage": damage,
		"knockback": knockback,
		"cost": cost,
		"special": special,
		"tracks_route": tracks_route,
		"break_cells": [],
		"force_mode": "push",
		"guard_dir": Vector2i.ZERO,
		"source_cell": target,
		"airborne": false,
		"attack_height": "ground",
		"hits_air": false,
		"launches": false,
	}


func _lock_player_plan(choice: Vector2i) -> void:
	player_plan = _build_player_plan(selected_action, choice)
	if player_plan.is_empty():
		return

	if decision_started_msec > 0:
		decision_times.append((Time.get_ticks_msec() - decision_started_msec) / 1000.0)
	decision_started_msec = 0
	stage = "animating"
	selection_paths.clear()
	pending_route_path.clear()
	selected_action = ""
	active_player_plan = player_plan
	active_bot_plan = bot_plan
	banner_text = "YOU: %s   •   BOT: %s" % [player_plan["name"], bot_plan["name"]]
	banner_color = Color("efb642")
	status_label.text = "Plans revealed — resolving the opening beat."
	hint_label.text = "A launch or armored-wall bounce can open manual air follow-up choices."
	_update_interface()
	queue_redraw()
	await get_tree().create_timer(0.35).timeout
	await _resolve_exchange()


func _choose_bot_plan() -> Dictionary:
	var candidates := _bot_candidates()
	if candidates.is_empty():
		return _fallback_bot_guard()

	var player_read := _build_player_read()
	var best_plan: Dictionary = candidates[0]
	var best_score := -100000.0
	var best_pressure_plan: Dictionary = {}
	var best_pressure_score := -100000.0
	for raw_candidate in candidates:
		var candidate: Dictionary = raw_candidate
		var score := _score_bot_plan(candidate, player_read)
		score += rng.randf_range(-BOT_SCORE_JITTER, BOT_SCORE_JITTER)
		if score > best_score:
			best_score = score
			best_plan = candidate
		if _plan_applies_pressure(candidate) and score > best_pressure_score:
			best_pressure_score = score
			best_pressure_plan = candidate

	# A close score should resolve toward pressure. This prevents the bot from
	# chaining passive choices while still allowing a clearly superior Guard or
	# baiting Dodge to win the evaluation.
	if not best_pressure_plan.is_empty() and best_plan["category"] in ["guard", "dodge"]:
		var pressure_margin := 0.55 + float(_bot_passive_streak()) * 0.85
		if best_pressure_score >= best_score - pressure_margin:
			best_plan = best_pressure_plan
	return best_plan


func _bot_candidates() -> Array:
	var candidates: Array = []
	var origin: Vector2i = fighters[BOT]["pos"]

	for direction in DIRECTIONS:
		var lash_zones := _line_cells(origin, direction, 4)
		if not lash_zones.is_empty():
			var lash_name := "Chain Lash"
			if _line_touches_pillar(lash_zones):
				lash_name = "Wall-Wrap Lash"
			var lash := _make_plan(
				BOT, "lash", lash_name, "attack", [origin], origin,
				direction, lash_zones, 1, 1, 0, false, true
			)
			lash["force_mode"] = "pull"
			lash["source_cell"] = origin
			lash["attack_height"] = "high"
			lash["hits_air"] = true
			lash["launches"] = true
			candidates.append(lash)

	var bot_step_paths := _one_step_paths(BOT)
	for raw_cell in bot_step_paths.keys():
		var cell: Vector2i = raw_cell
		var path: Array = bot_step_paths[cell]
		var sweep_direction := _cardinal_direction(cell - origin)
		var sweep_name := "Orbit Sweep"
		if _adjacent_to_any(cell, armored_walls):
			sweep_name = "Armored-Wall Orbit"
		var sweep := _make_plan(
			BOT, "sweep", sweep_name, "attack", path, cell,
			sweep_direction, _cross_cells(cell, true), 1, 2, 0, false, true
		)
		sweep["force_mode"] = "push"
		sweep["source_cell"] = cell
		sweep["attack_height"] = "ground"
		candidates.append(sweep)

	var snare_targets: Dictionary = {}
	var player_pos: Vector2i = fighters[PLAYER]["pos"]
	snare_targets[player_pos] = true
	var possible_dodges := _compute_reachable(player_pos, DODGE_RANGE, PLAYER, false)
	for raw_cell in possible_dodges.keys():
		snare_targets[raw_cell] = true
	var possible_sprints := _compute_reachable(player_pos, SPRINT_RANGE, PLAYER, false)
	for raw_cell in possible_sprints.keys():
		snare_targets[raw_cell] = true
	for direction in DIRECTIONS:
		var nearby := player_pos + direction
		if _inside_board(nearby):
			snare_targets[nearby] = true

	for raw_target in snare_targets.keys():
		var target: Vector2i = raw_target
		if _manhattan(origin, target) > 5:
			continue
		if armored_walls.has(target) or breakable_walls.has(target):
			continue
		var snare_direction := _cardinal_direction(target - origin)
		var snare_left := _left_of(snare_direction)
		var snare_zones := _valid_attack_cells([target, target + snare_left, target - snare_left])
		var snare := _make_plan(
			BOT, "snare", "Anchor Snare", "attack", [origin], target,
			snare_direction, snare_zones, 2, 0, 0, false, true
		)
		snare["force_mode"] = "none"
		snare["source_cell"] = origin
		snare["attack_height"] = "ground"
		candidates.append(snare)

	if fighters[BOT]["c"] >= SPECIAL_COST:
		var skyhook_paths := _compute_reachable(origin, BOT_SPECIAL_RANGE, BOT, false)
		for raw_cell in skyhook_paths.keys():
			var cell: Vector2i = raw_cell
			if cell == origin:
				continue
			var path: Array = skyhook_paths[cell]
			var skyhook_name := "Skyhook Cyclone"
			if _path_touches_pillar(path):
				skyhook_name = "Wall-Sling Cyclone"
			var skyhook := _make_plan(
				BOT, "skyhook", skyhook_name, "attack", path, cell,
				_cardinal_direction(cell - origin), _ring_cells(cell), 2, 1,
				SPECIAL_COST, true, false
			)
			skyhook["force_mode"] = "push"
			skyhook["source_cell"] = cell
			skyhook["attack_height"] = "all"
			skyhook["hits_air"] = true
			skyhook["launches"] = true
			candidates.append(skyhook)

	for direction in DIRECTIONS:
		var guard := _make_plan(
			BOT, "guard", _contextual_guard_name(origin, direction),
			"guard", [origin], origin, direction,
			_guard_zone(origin, direction), 0, 0, 0, false, false
		)
		guard["guard_dir"] = direction
		guard["source_cell"] = origin
		candidates.append(guard)

	var dodge_paths := _all_dodge_paths(BOT)
	for raw_path in dodge_paths:
		var path: Array = raw_path
		var cell: Vector2i = path[-1]
		var dodge := _make_plan(
			BOT, "dodge", _contextual_dodge_name(path, "Chain Slip"),
			"dodge", path, cell, _cardinal_direction(cell - origin),
			[], 0, 0, 0, false, false
		)
		dodge["source_cell"] = cell
		candidates.append(dodge)

	var sprint_paths := _all_sprint_paths(BOT)
	for raw_path in sprint_paths:
		var path: Array = raw_path
		var cell: Vector2i = path[-1]
		var sprint_direction: Vector2i = path[-1] - path[-2]
		var sprint := _make_plan(
			BOT, "sprint", _contextual_sprint_name(path, "Chain Pursuit"),
			"sprint", path, cell, sprint_direction,
			[], 0, 0, 0, false, false
		)
		sprint["source_cell"] = cell
		candidates.append(sprint)

	var jump_paths := _all_jump_paths(BOT)
	for raw_path in jump_paths:
		var path: Array = raw_path
		var cell: Vector2i = path[-1]
		var jump := _make_plan(
			BOT, "jump", _contextual_jump_name(origin, cell, "Chain Vault"),
			"jump", path, cell, _cardinal_direction(cell - origin),
			[], 0, 0, 0, false, false
		)
		jump["source_cell"] = cell
		jump["airborne"] = true
		candidates.append(jump)
	return candidates


func _score_bot_plan(plan: Dictionary, player_read: Dictionary) -> float:
	var score := 0.0
	var category: String = plan["category"]
	var action: String = plan["action"]
	var player_pos: Vector2i = fighters[PLAYER]["pos"]
	var bot_pos: Vector2i = fighters[BOT]["pos"]
	var current_distance := _manhattan(bot_pos, player_pos)
	var attack_read: float = player_read["attack"]
	var guard_read: float = player_read["guard"]
	var dodge_read: float = player_read["dodge"]
	var sprint_read: float = player_read["sprint"]
	var jump_read: float = player_read["jump"]
	var high_attack_read: float = player_read["high_attack"]

	# The bot evaluates every plausible intention instead of betting everything
	# on one guessed category. The triangle still matters, but geometry decides
	# which exact attack, Guard, or Dodge earns the read.
	if category == "attack":
		score += dodge_read * 4.2
		score += sprint_read * 4.0
		score -= guard_read * 2.2
		if bool(plan.get("hits_air", false)):
			score += jump_read * 5.2
		else:
			score -= jump_read * 2.4
	elif category == "guard":
		score += attack_read * 4.6
		score -= dodge_read * 2.4
		score -= sprint_read * 1.2
		score -= jump_read * 1.4
	elif category == "dodge":
		score += guard_read * 4.0
		score -= attack_read * 0.8
	elif category == "jump":
		score += attack_read * 2.8
		score -= high_attack_read * 5.6
		score -= guard_read * 0.4

	# Relentless personality: attack when in range, take space when outside it,
	# and keep pressure after winning an exchange. This changes decision quality,
	# not damage, health, move legality, or knowledge of the player's current pick.
	if category == "attack":
		score += 1.8
		if current_distance <= 5:
			score += 1.25
		if last_exchange_advantage == "bot":
			score += 1.35
		score += minf(float(_bot_passive_streak()) * 0.9, 2.7)
	elif category == "guard":
		score -= 0.75
		if last_exchange_advantage == "bot":
			score -= 0.8
	elif category == "dodge" and fighters[BOT]["hp"] > 3:
		score -= 0.55

	if category == "attack":
		var zones: Array = plan["zones"]
		var route_coverage := _weighted_player_route_coverage(plan, player_read)
		if zones.has(player_pos):
			score += 4.0
		score += route_coverage * 5.5
		if not zones.has(player_pos) and route_coverage < 0.08:
			score -= 4.4
		var plan_end: Vector2i = _plan_end(plan)
		var end_distance := _manhattan(plan_end, player_pos)
		score -= float(end_distance) * 0.10
		if action == "snare" and not player_action_history.is_empty() and player_action_history[-1] == "dodge":
			score += 1.4
		if action == "snare":
			score += (dodge_read + sprint_read) * 1.6
		elif action == "lash" and current_distance >= 2 and current_distance <= 4:
			score += 1.0
			score += jump_read * 1.8
		elif action == "sweep" and current_distance <= 3:
			score += 1.15
		if plan["special"]:
			score -= 0.55
			if fighters[PLAYER]["hp"] <= 3:
				score += 2.2
			elif last_exchange_advantage == "bot":
				score += 0.8
	elif category == "guard":
		var toward_player := _cardinal_direction(player_pos - bot_pos)
		if plan["guard_dir"] == toward_player:
			score += 3.6
		if current_distance <= 4:
			score += 0.8
		else:
			score -= 8.0
	elif category == "dodge":
		var dodge_end: Vector2i = _plan_end(plan)
		var new_distance := _manhattan(dodge_end, player_pos)
		score -= float(absi(new_distance - BOT_IDEAL_PRESSURE_DISTANCE)) * 0.55
		if new_distance < current_distance:
			score += 0.8
		elif new_distance > current_distance and fighters[BOT]["hp"] > 3:
			score -= 1.25
		if current_distance > 5:
			score += float(current_distance - new_distance) * 0.65
		else:
			score += guard_read * 0.8
		if energy_tokens.has(dodge_end) and fighters[BOT]["c"] < MAX_C:
			score += 1.8
		if fighters[BOT]["hp"] <= 3:
			score += 0.65
	elif category == "sprint":
		var sprint_end: Vector2i = _plan_end(plan)
		var sprint_distance := _manhattan(sprint_end, player_pos)
		score += float(current_distance - sprint_distance) * 1.45
		if current_distance >= 7:
			score += 5.4
		elif current_distance >= 5:
			score += 3.0
		else:
			score -= 4.2
		if current_distance > 4 and sprint_distance <= BOT_IDEAL_PRESSURE_DISTANCE:
			score += 3.0
		elif current_distance > 4 and sprint_distance <= 4:
			score += 1.7
		score -= float(absi(sprint_distance - BOT_IDEAL_PRESSURE_DISTANCE)) * 0.35
		if energy_tokens.has(sprint_end) and fighters[BOT]["c"] < MAX_C:
			score += 0.65
	elif category == "jump":
		var jump_end: Vector2i = _plan_end(plan)
		var jump_distance := _manhattan(jump_end, player_pos)
		score += float(current_distance - jump_distance) * 0.78
		score -= float(absi(jump_distance - BOT_IDEAL_PRESSURE_DISTANCE)) * 0.28
		if current_distance >= 4 and jump_distance <= BOT_IDEAL_PRESSURE_DISTANCE:
			score += 1.35
		if current_distance <= 2:
			score -= 1.8
		if _jump_clears_terrain(bot_pos, jump_end):
			score += 1.35
		if energy_tokens.has(jump_end) and fighters[BOT]["c"] < MAX_C:
			score += 0.45

	if not bot_action_history.is_empty() and bot_action_history[-1] == action:
		score -= 0.45
	return score


func _build_player_read() -> Dictionary:
	var scores := {
		"attack": 1.20,
		"guard": 0.85,
		"dodge": 0.95,
		"sprint": 0.50,
		"jump": 0.42,
	}
	var current_distance := _manhattan(
		fighters[PLAYER]["pos"],
		fighters[BOT]["pos"]
	)
	if current_distance >= 7:
		scores["sprint"] += 2.2
	elif current_distance >= 5:
		scores["sprint"] += 1.0
		scores["jump"] += 0.30
	else:
		scores["attack"] += 0.65
		scores["guard"] += 0.25
		scores["dodge"] += 0.25
	if int(fighters[PLAYER]["jump_cooldown"]) > 0:
		scores["jump"] = 0.02

	var start := maxi(0, player_category_history.size() - 6)
	for index in range(start, player_category_history.size()):
		var category: String = player_category_history[index]
		var recency := float(index - start + 1) / 6.0
		scores[category] += 0.35 + recency * 0.75

	# Repeated categories become exploitable, while observed transitions let the
	# bot notice habits such as Attack → Dodge or Sprint → Guard.
	if player_category_history.size() >= 2:
		var last_category: String = player_category_history[-1]
		if player_category_history[-2] == last_category:
			scores[last_category] += 1.35
		for index in range(0, player_category_history.size() - 1):
			if player_category_history[index] == last_category:
				var next_category: String = player_category_history[index + 1]
				scores[next_category] += 0.65

	if last_exchange_advantage == "bot":
		scores["guard"] += 0.65
		scores["dodge"] += 0.85
	elif last_exchange_advantage == "player":
		scores["attack"] += 0.75

	var total := 0.0
	for category in ["attack", "guard", "dodge", "sprint", "jump"]:
		total += float(scores[category])
	for category in ["attack", "guard", "dodge", "sprint", "jump"]:
		scores[category] = float(scores[category]) / total

	var high_attack_read := 0.18
	var action_start := maxi(0, player_action_history.size() - 6)
	for index in range(action_start, player_action_history.size()):
		if player_action_history[index] in ["hook", "meteor"]:
			high_attack_read += 0.14
	scores["high_attack"] = clampf(high_attack_read, 0.18, 0.82)

	scores["attack_paths"] = _all_player_attack_paths()
	scores["guard_paths"] = [[fighters[PLAYER]["pos"]]]
	scores["dodge_paths"] = _all_dodge_paths(PLAYER)
	scores["sprint_paths"] = _all_sprint_paths(PLAYER)
	scores["jump_paths"] = _all_jump_paths(PLAYER)
	return scores


func _all_player_attack_paths() -> Array:
	var result: Array = []
	var drive_paths := _drive_paths(PLAYER)
	for raw_cell in drive_paths.keys():
		result.append(drive_paths[raw_cell])

	var hook_paths := _one_step_paths(PLAYER)
	for raw_cell in hook_paths.keys():
		result.append(hook_paths[raw_cell])

	# Clinch remains anchored, so the current square is a meaningful possible
	# attack endpoint even when the Brawler does not advance.
	result.append([fighters[PLAYER]["pos"]])

	if fighters[PLAYER]["c"] >= SPECIAL_COST:
		var meteor_paths := _meteor_choices(PLAYER)
		for raw_cell in meteor_paths.keys():
			result.append(meteor_paths[raw_cell])
	return result


func _weighted_player_route_coverage(
	plan: Dictionary,
	player_read: Dictionary
) -> float:
	var result := 0.0
	var zones: Array = plan["zones"]
	var tracks_route: bool = bool(plan["tracks_route"])
	for category in ["attack", "guard", "dodge", "sprint", "jump"]:
		if category == "jump" and not bool(plan.get("hits_air", false)):
			continue
		var paths: Array = player_read["%s_paths" % category]
		if paths.is_empty():
			continue
		var covered := 0
		for raw_path in paths:
			var path: Array = raw_path
			var category_tracks_route: bool = (
				tracks_route and String(category) != "jump"
			)
			if _zones_cover_path(zones, path, category_tracks_route):
				covered += 1
		var coverage := float(covered) / float(paths.size())
		result += float(player_read[category]) * coverage
	return result


func _zones_cover_path(zones: Array, path: Array, tracks_route: bool) -> bool:
	if path.is_empty():
		return false
	if not tracks_route or path.size() == 1:
		return zones.has(path[-1])
	for index in range(1, path.size()):
		if zones.has(path[index]):
			return true
	return false


func _bot_passive_streak() -> int:
	var streak := 0
	for index in range(bot_category_history.size() - 1, -1, -1):
		if bot_category_history[index] not in ["guard", "dodge"]:
			break
		streak += 1
	return streak


func _plan_applies_pressure(plan: Dictionary) -> bool:
	if plan["category"] == "attack":
		return true
	if plan["category"] not in ["sprint", "jump"]:
		return false
	var current_distance := _manhattan(
		fighters[BOT]["pos"],
		fighters[PLAYER]["pos"]
	)
	return _manhattan(_plan_end(plan), fighters[PLAYER]["pos"]) < current_distance


func _fallback_bot_guard() -> Dictionary:
	var origin: Vector2i = fighters[BOT]["pos"]
	var player_pos: Vector2i = fighters[PLAYER]["pos"]
	var direction := _cardinal_direction(player_pos - origin)
	var plan := _make_plan(
		BOT, "guard", "Anchor Guard", "guard", [origin], origin,
		direction, _guard_zone(origin, direction), 0, 0, 0, false, false
	)
	plan["guard_dir"] = direction
	return plan


func _resolve_exchange() -> void:
	_spend_plan_cost(PLAYER, player_plan)
	_spend_plan_cost(BOT, bot_plan)
	if player_plan["category"] == "jump":
		fighters[PLAYER]["jump_cooldown"] = JUMP_COOLDOWN_EXCHANGES
	if bot_plan["category"] == "jump":
		fighters[BOT]["jump_cooldown"] = JUMP_COOLDOWN_EXCHANGES
	_destroy_planned_walls(player_plan)
	_destroy_planned_walls(bot_plan)

	await _animate_plans(player_plan, bot_plan)
	fighters[PLAYER]["facing"] = player_plan["facing"]
	fighters[BOT]["facing"] = bot_plan["facing"]
	banner_text = ""
	banner_color = Color("65727c")

	var player_connects := _attack_connects(player_plan, bot_plan)
	var bot_connects := _attack_connects(bot_plan, player_plan)
	var player_anti_air := _is_anti_air_read(player_plan, bot_plan, player_connects)
	var bot_anti_air := _is_anti_air_read(bot_plan, player_plan, bot_connects)
	var player_launches := _is_launch_sequence(
		player_plan, bot_plan, player_connects, bot_connects
	)
	var bot_launches := _is_launch_sequence(
		bot_plan, player_plan, bot_connects, player_connects
	)
	var damage_to_player := 0
	var damage_to_bot := 0
	var reward_player := 0
	var reward_bot := 0
	var force_on_player := {}
	var force_on_bot := {}
	var notes: Array[String] = []

	if player_connects and bot_connects:
		damage_to_bot = maxi(1, int(player_plan["damage"]) - 1)
		damage_to_player = maxi(1, int(bot_plan["damage"]) - 1)
		reward_player += 1
		reward_bot += 1
		force_on_bot = _force_from_plan(player_plan, PLAYER, BOT)
		force_on_player = _force_from_plan(bot_plan, BOT, PLAYER)
		banner_text = "CONVERGENCE  •  BOTH PLANS CONNECT"
		banner_color = Color("db8234")
		notes.append("Both attacks crossed; damage was reduced by the clash.")
	else:
		if player_connects:
			if bot_plan["category"] == "guard" and _guard_faces_attack(bot_plan, player_plan):
				if player_plan["special"]:
					damage_to_bot += maxi(1, int(player_plan["damage"]) - 1)
					force_on_bot = _force_from_plan(player_plan, PLAYER, BOT)
					notes.append("The Chainfighter softened the Special but could not counter it.")
				else:
					damage_to_player += 1
					reward_bot += 1
					force_on_player = _counter_force(BOT, PLAYER)
					banner_text = "CHAIN COUNTER  •  YOUR ATTACK WAS READ"
					banner_color = COLOR_BOT
					notes.append("Directional Guard caught the attack's entry side.")
			else:
				damage_to_bot += int(player_plan["damage"])
				reward_player += 1
				force_on_bot = _force_from_plan(player_plan, PLAYER, BOT)
				banner_text = "BRAWLER HIT  •  ROUTE READ CONFIRMED"
				banner_color = COLOR_PLAYER
		if bot_connects:
			if player_plan["category"] == "guard" and _guard_faces_attack(player_plan, bot_plan):
				if bot_plan["special"]:
					damage_to_player += maxi(1, int(bot_plan["damage"]) - 1)
					force_on_player = _force_from_plan(bot_plan, BOT, PLAYER)
					notes.append("Your Guard softened the Special but could not counter it.")
				else:
					damage_to_bot += 1
					reward_player += 1
					force_on_bot = _counter_force(PLAYER, BOT)
					banner_text = "GUARD COUNTER  •  YOU READ THE ENTRY"
					banner_color = COLOR_PLAYER
					notes.append("Your guarded lane caught the Chainfighter.")
			else:
				damage_to_player += int(bot_plan["damage"])
				reward_bot += 1
				force_on_player = _force_from_plan(bot_plan, BOT, PLAYER)
				banner_text = "CHAINFIGHTER HIT  •  YOUR ROUTE WAS CAUGHT"
				banner_color = COLOR_BOT

	if player_anti_air:
		banner_text = "ANTI-AIR READ  •  BRAWLER LAUNCH"
		banner_color = COLOR_EFFECT_JUMP
		notes.append("Your rising attack caught the Jump and opened a manual juggle.")
	elif player_launches:
		notes.append("%s opened an air-combo decision." % player_plan["name"])
	if bot_anti_air:
		banner_text = "ANTI-AIR READ  •  CHAIN LAUNCH"
		banner_color = COLOR_EFFECT_JUMP
		notes.append("The Chainfighter caught your Jump and opened a manual escape sequence.")
	elif bot_launches:
		notes.append("%s opened an air-escape decision." % bot_plan["name"])

	if player_plan["category"] == "dodge":
		if bot_plan["category"] == "guard":
			reward_player += 1
			notes.append("Your Dodge baited a Guard.")
		elif bot_plan["category"] == "attack" and not bot_connects:
			reward_player += 1
			notes.append("Your Dodge escaped the threatened route.")
	if bot_plan["category"] == "dodge":
		if player_plan["category"] == "guard":
			reward_bot += 1
			notes.append("The Chainfighter baited your Guard.")
		elif player_plan["category"] == "attack" and not player_connects:
			reward_bot += 1
			notes.append("The Chainfighter escaped your attack route.")
	if player_plan["category"] == "jump" and bot_plan["category"] == "attack" and not bot_connects:
		if bool(bot_plan.get("hits_air", false)):
			notes.append("Your Jump changed its landing and escaped the high attack.")
		else:
			notes.append("Your Jump cleared the Chainfighter's ground threat.")
	if bot_plan["category"] == "jump" and player_plan["category"] == "attack" and not player_connects:
		if bool(player_plan.get("hits_air", false)):
			notes.append("The Chainfighter changed its landing around your high attack.")
		else:
			notes.append("The Chainfighter vaulted over your ground threat.")

	if banner_text == "" and not notes.is_empty():
		banner_text = "POSITION WON  •  NO CLEAN HIT"
		banner_color = Color("65727c")
	elif banner_text == "":
		banner_text = "STANDOFF  •  BOTH PLANS RESET"
		banner_color = Color("65727c")

	_show_resolution_cues(player_connects, bot_connects)
	if player_launches and damage_to_bot < int(fighters[BOT]["hp"]):
		var player_air_bonus: int = await _run_air_juggle(
			PLAYER,
			BOT,
			player_plan,
			player_anti_air
		)
		damage_to_bot += player_air_bonus
		if player_air_bonus > 0:
			notes.append("You earned %d extra damage through manual air reads." % player_air_bonus)
	elif bot_launches and damage_to_player < int(fighters[PLAYER]["hp"]):
		var bot_air_bonus: int = await _run_air_juggle(
			BOT,
			PLAYER,
			bot_plan,
			bot_anti_air
		)
		damage_to_player += bot_air_bonus
		if bot_air_bonus > 0:
			notes.append("The bot earned %d extra damage from its air predictions." % bot_air_bonus)

	if damage_to_player > damage_to_bot:
		last_exchange_advantage = "bot"
	elif damage_to_bot > damage_to_player:
		last_exchange_advantage = "player"
	elif reward_bot > reward_player:
		last_exchange_advantage = "bot"
	elif reward_player > reward_bot:
		last_exchange_advantage = "player"
	else:
		last_exchange_advantage = "neutral"
	impact_cells.clear()
	if damage_to_player > 0:
		impact_cells.append(fighters[PLAYER]["pos"])
	if damage_to_bot > 0:
		impact_cells.append(fighters[BOT]["pos"])
	queue_redraw()
	await get_tree().create_timer(0.24).timeout

	if damage_to_player > 0:
		_apply_damage(PLAYER, damage_to_player, BOT)
	if damage_to_bot > 0:
		_apply_damage(BOT, damage_to_bot, PLAYER)
	if reward_player > 0:
		_gain_c(PLAYER, reward_player)
		fighters[PLAYER]["reads_won"] += 1
	if reward_bot > 0:
		_gain_c(BOT, reward_bot)
		fighters[BOT]["reads_won"] += 1

	var player_force_result: Dictionary = {}
	var bot_force_result: Dictionary = {}
	if not force_on_player.is_empty() and fighters[PLAYER]["alive"]:
		player_force_result = await _apply_force(PLAYER, force_on_player)
	if not force_on_bot.is_empty() and fighters[BOT]["alive"]:
		bot_force_result = await _apply_force(BOT, force_on_bot)

	var earlier_air_sequence: bool = player_launches or bot_launches
	var wall_bounce_count: int = 0
	if bool(player_force_result.get("wall_bounce", false)):
		wall_bounce_count += 1
	if bool(bot_force_result.get("wall_bounce", false)):
		wall_bounce_count += 1

	if not earlier_air_sequence and wall_bounce_count == 1:
		if bool(player_force_result.get("wall_bounce", false)) and fighters[PLAYER]["alive"]:
			var bot_wall_combo_damage: int = await _run_air_juggle(
				BOT,
				PLAYER,
				bot_plan,
				false,
				true
			)
			if bot_wall_combo_damage > 0:
				_apply_damage(PLAYER, bot_wall_combo_damage, BOT)
				notes.append("The bot extended the armored-wall bounce for %d damage." % bot_wall_combo_damage)
		elif bool(bot_force_result.get("wall_bounce", false)) and fighters[BOT]["alive"]:
			var player_wall_combo_damage: int = await _run_air_juggle(
				PLAYER,
				BOT,
				player_plan,
				false,
				true
			)
			if player_wall_combo_damage > 0:
				_apply_damage(BOT, player_wall_combo_damage, PLAYER)
				notes.append("You extended the armored-wall bounce for %d damage." % player_wall_combo_damage)
	else:
		if bool(player_force_result.get("wall_bounce", false)):
			await _land_single_airborne(PLAYER)
		if bool(bot_force_result.get("wall_bounce", false)):
			await _land_single_airborne(BOT)
	await _separate_overlap_if_needed()

	_collect_energy(PLAYER)
	_collect_energy(BOT)
	if player_plan["special"]:
		_spawn_one_energy()
	if bot_plan["special"]:
		_spawn_one_energy()
	_update_jump_cooldowns(player_plan, bot_plan)

	for note in notes:
		_log_event(note)
	_record_history(player_plan, bot_plan)
	_update_interface()
	queue_redraw()

	await get_tree().create_timer(0.55).timeout
	if _check_for_winner():
		return
	exchange_number += 1
	_begin_exchange()


func _update_jump_cooldowns(
	resolved_player_plan: Dictionary,
	resolved_bot_plan: Dictionary
) -> void:
	var resolved_plans: Array[Dictionary] = [
		resolved_player_plan,
		resolved_bot_plan,
	]
	for fighter_id in range(fighters.size()):
		var resolved_plan: Dictionary = resolved_plans[fighter_id]
		if resolved_plan["category"] == "jump":
			fighters[fighter_id]["jump_cooldown"] = JUMP_COOLDOWN_EXCHANGES
		elif int(fighters[fighter_id]["jump_cooldown"]) > 0:
			fighters[fighter_id]["jump_cooldown"] = maxi(
				0,
				int(fighters[fighter_id]["jump_cooldown"]) - 1
			)


func _show_resolution_cues(player_connects: bool, bot_connects: bool) -> void:
	var player_position := Vector2(fighters[PLAYER]["pos"])
	var bot_position := Vector2(fighters[BOT]["pos"])

	if player_connects and bot_connects:
		var clash_position := (player_position + bot_position) * 0.5
		_add_impact_burst(clash_position, Color("ee8d38"))
		_add_shockwave(clash_position, Color("ee8d38"))
		_add_slash_effect(clash_position, COLOR_PLAYER, -0.45)
		_add_slash_effect(clash_position, COLOR_BOT, PI - 0.45)
		_add_floating_cue(clash_position, "CLASH!", Color("ee8d38"))
		_trigger_camera_impact(7.5, Color("ffcc72"))

	var player_attack_guarded: bool = (
		player_connects
		and String(bot_plan["category"]) == "guard"
		and _guard_faces_attack(bot_plan, player_plan)
	)
	if player_attack_guarded:
		var bot_guard_text := "SOFTENED!" if bool(player_plan["special"]) else "COUNTER!"
		_add_floating_cue(bot_position, bot_guard_text, COLOR_EFFECT_GUARD)
		_add_impact_burst(bot_position, COLOR_EFFECT_GUARD)
		_add_shockwave(bot_position, COLOR_EFFECT_GUARD)
		_add_debris(bot_position, Color("a9cfff"))
		_trigger_camera_impact(4.5, COLOR_EFFECT_GUARD)
	elif player_connects:
		var hit_bot_cell: Vector2i = fighters[BOT]["pos"]
		var attacking_player_cell: Vector2i = fighters[PLAYER]["pos"]
		var player_hit_angle := (
			_cell_center(hit_bot_cell) - _cell_center(attacking_player_cell)
		).angle()
		_add_slash_effect(bot_position, COLOR_PLAYER, player_hit_angle)
		_add_shockwave(bot_position, COLOR_EFFECT_IMPACT)
	var bot_attack_guarded: bool = (
		bot_connects
		and String(player_plan["category"]) == "guard"
		and _guard_faces_attack(player_plan, bot_plan)
	)
	if bot_attack_guarded:
		var player_guard_text := "SOFTENED!" if bool(bot_plan["special"]) else "COUNTER!"
		_add_floating_cue(player_position, player_guard_text, COLOR_EFFECT_GUARD)
		_add_impact_burst(player_position, COLOR_EFFECT_GUARD)
		_add_shockwave(player_position, COLOR_EFFECT_GUARD)
		_add_debris(player_position, Color("a9cfff"))
		_trigger_camera_impact(4.5, COLOR_EFFECT_GUARD)
	elif bot_connects:
		var hit_player_cell: Vector2i = fighters[PLAYER]["pos"]
		var attacking_bot_cell: Vector2i = fighters[BOT]["pos"]
		var bot_hit_angle := (
			_cell_center(hit_player_cell) - _cell_center(attacking_bot_cell)
		).angle()
		_add_slash_effect(player_position, COLOR_BOT, bot_hit_angle)
		_add_shockwave(player_position, COLOR_EFFECT_IMPACT)

	if player_plan["category"] == "attack" and not player_connects:
		_add_floating_cue(Vector2(_plan_end(player_plan)), "WHIFF", COLOR_TEXT_MUTED)
	if bot_plan["category"] == "attack" and not bot_connects:
		_add_floating_cue(Vector2(_plan_end(bot_plan)), "WHIFF", COLOR_TEXT_MUTED)

	if player_plan["category"] == "dodge":
		if bot_plan["category"] == "guard":
			_add_floating_cue(player_position, "GUARD BAIT", COLOR_EFFECT_DODGE)
		elif bot_plan["category"] == "attack" and not bot_connects:
			_add_floating_cue(player_position, "EVADE", COLOR_EFFECT_DODGE)
	if bot_plan["category"] == "dodge":
		if player_plan["category"] == "guard":
			_add_floating_cue(bot_position, "GUARD BAIT", COLOR_EFFECT_DODGE)
		elif player_plan["category"] == "attack" and not player_connects:
			_add_floating_cue(bot_position, "EVADE", COLOR_EFFECT_DODGE)
	if player_plan["category"] == "jump" and bot_plan["category"] == "attack":
		if bot_connects:
			_add_floating_cue(player_position, "AIR CAUGHT", COLOR_EFFECT_JUMP)
		else:
			_add_floating_cue(player_position, "LOW CLEARED", COLOR_EFFECT_JUMP)
			_add_shockwave(player_position, COLOR_EFFECT_JUMP)
	if bot_plan["category"] == "jump" and player_plan["category"] == "attack":
		if player_connects:
			_add_floating_cue(bot_position, "AIR CAUGHT", COLOR_EFFECT_JUMP)
		else:
			_add_floating_cue(bot_position, "LOW CLEARED", COLOR_EFFECT_JUMP)
			_add_shockwave(bot_position, COLOR_EFFECT_JUMP)


func _run_air_juggle(
	attacker_id: int,
	defender_id: int,
	attack_plan: Dictionary,
	anti_air: bool,
	already_airborne: bool = false
) -> int:
	air_attacker_id = attacker_id
	air_defender_id = defender_id
	air_combo_hit_count = 1
	active_player_plan.clear()
	active_bot_plan.clear()

	var defender_position := Vector2(fighters[defender_id]["visual_pos"])
	var attacker_color: Color = fighters[attacker_id]["color"]
	var combo_color: Color = COLOR_EFFECT_JUMP if anti_air or already_airborne else attacker_color
	var opening_text: String = "WALL BOUNCE!" if already_airborne else (
		"ANTI-AIR READ!" if anti_air else "LAUNCH!"
	)
	_add_floating_cue(
		defender_position,
		opening_text,
		combo_color,
		0.82,
		Vector2(0.0, -34.0)
	)
	_add_shockwave(defender_position, combo_color)
	_add_debris(defender_position, Color("d9e4e7"))
	_trigger_camera_impact(6.0, combo_color)

	var rise := create_tween()
	rise.set_parallel(true)
	rise.set_trans(Tween.TRANS_BACK)
	rise.set_ease(Tween.EASE_OUT)
	if not already_airborne:
		rise.tween_method(
			_set_fighter_air_height.bind(defender_id),
			float(fighters[defender_id]["air_height"]),
			82.0,
			0.17
		)
	rise.tween_method(
		_set_fighter_air_height.bind(attacker_id),
		float(fighters[attacker_id]["air_height"]),
		43.0,
		0.17
	)
	await rise.finished

	var bonus_damage: int = 0
	var combo_completed: bool = false
	var combo_dropped: bool = false
	for followup_index in range(AIR_FOLLOWUP_LIMIT):
		if not fighters[attacker_id]["alive"] or not fighters[defender_id]["alive"]:
			break
		var choices: Array[Vector2i] = _air_drift_choices(defender_id, attacker_id)
		if choices.size() < 2:
			break

		air_choice_order.assign(choices)
		var bot_predicts_player: bool = attacker_id == BOT
		var bot_choice_index: int = _choose_bot_air_index(
			air_choice_order.size(),
			bot_predicts_player
		)
		var bot_choice_cell: Vector2i = air_choice_order[bot_choice_index]
		air_choice_result = Vector2i(-1, -1)
		selection_paths.clear()
		var air_origin: Vector2i = fighters[defender_id]["pos"]
		for choice_cell in air_choice_order:
			selection_paths[choice_cell] = [air_origin, choice_cell]

		stage = "air_choice"
		selected_action = "air_attack" if attacker_id == PLAYER else "air_escape"
		decision_started_msec = Time.get_ticks_msec()
		var next_hit_number: int = air_combo_hit_count + 1
		if attacker_id == PLAYER:
			status_label.text = "AIR COMBO — choose the lane for hit %d." % next_hit_number
			hint_label.text = (
				"The bot has secretly chosen an air-drift tile. Match it to continue; "
				+ "a wrong tile drops the combo."
			)
			banner_text = "YOUR AIR READ  •  HIT %d IS NOT AUTOMATIC" % next_hit_number
			banner_color = COLOR_PLAYER
		else:
			status_label.text = "AIR ESCAPE — choose your drift lane before hit %d." % next_hit_number
			hint_label.text = (
				"The bot locked its pursuit tile before this prompt. Choose another lane "
				+ "to escape and end the combo."
			)
			banner_text = "DEFEND THE JUGGLE  •  BOT TARGET LOCKED"
			banner_color = COLOR_BOT
		_update_interface()
		queue_redraw()

		await air_choice_locked
		var player_choice_cell: Vector2i = air_choice_result
		if not air_choice_order.has(player_choice_cell):
			combo_dropped = true
			break
		var player_choice_index: int = air_choice_order.find(player_choice_cell)
		var attack_target: Vector2i = (
			player_choice_cell if attacker_id == PLAYER else bot_choice_cell
		)
		var defender_drift: Vector2i = (
			player_choice_cell if defender_id == PLAYER else bot_choice_cell
		)
		_record_air_choices(
			attacker_id,
			defender_id,
			player_choice_index,
			bot_choice_index
		)

		stage = "animating"
		selected_action = ""
		selection_paths.clear()
		decision_started_msec = 0
		status_label.text = "Air choices revealed — resolving one follow-up."
		hint_label.text = "Only this selected hit resolves before the next air decision."
		_add_floating_cue(
			Vector2(attack_target),
			"ATTACK LANE",
			attacker_color,
			0.66
		)
		_add_floating_cue(
			Vector2(defender_drift),
			"DRIFT LANE",
			COLOR_EFFECT_DODGE,
			0.66
		)
		await _animate_air_drift(defender_id, defender_drift)

		if attack_target != defender_drift:
			combo_dropped = true
			_add_floating_cue(
				Vector2(defender_drift),
				"AIR ESCAPE!",
				COLOR_EFFECT_DODGE,
				0.92,
				Vector2(0.0, -68.0)
			)
			_add_motion_trail(
				Vector2(attack_target),
				Vector2(defender_drift),
				COLOR_EFFECT_DODGE
			)
			_log_event("%s dropped the air combo on hit %d." % [
				attack_plan["name"],
				next_hit_number,
			])
			break

		bonus_damage += 1
		air_combo_hit_count += 1
		var is_last_followup: bool = (
			followup_index == AIR_FOLLOWUP_LIMIT - 1
		)
		await _play_air_followup_hit(
			attacker_id,
			defender_id,
			air_combo_hit_count,
			is_last_followup
		)
		if is_last_followup:
			combo_completed = true

	await _land_air_sequence(attacker_id, defender_id, combo_completed, combo_dropped)
	if combo_completed:
		_log_event("%s completed a player-driven %d-hit air combo." % [
			attack_plan["name"],
			air_combo_hit_count,
		])
	elif bonus_damage > 0:
		_log_event("%s extended the launch to %d hits before the escape." % [
			attack_plan["name"],
			air_combo_hit_count,
		])

	air_choice_order.clear()
	air_choice_result = Vector2i(-1, -1)
	air_attacker_id = -1
	air_defender_id = -1
	air_combo_hit_count = 0
	stage = "animating"
	selected_action = ""
	selection_paths.clear()
	decision_started_msec = 0
	_update_interface()
	queue_redraw()
	return bonus_damage


func _air_drift_choices(defender_id: int, attacker_id: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var defender_cell: Vector2i = fighters[defender_id]["pos"]
	var attacker_cell: Vector2i = fighters[attacker_id]["pos"]
	var incoming_direction: Vector2i = _cardinal_direction(
		defender_cell - attacker_cell
	)
	if incoming_direction == Vector2i.ZERO:
		incoming_direction = fighters[attacker_id]["facing"]
	if incoming_direction == Vector2i.ZERO:
		incoming_direction = Vector2i(0, -1)
	var side_direction: Vector2i = _left_of(incoming_direction)
	var candidates: Array[Vector2i] = [
		defender_cell + side_direction,
		defender_cell,
		defender_cell - side_direction,
		defender_cell + incoming_direction,
		defender_cell - incoming_direction,
	]
	for cell in candidates:
		if result.size() >= 3:
			break
		if _air_landing_cell_open(cell, defender_id) and not result.has(cell):
			result.append(cell)
	return result


func _air_landing_cell_open(cell: Vector2i, defender_id: int) -> bool:
	if (
		not _inside_board(cell)
		or armored_walls.has(cell)
		or breakable_walls.has(cell)
	):
		return false
	var occupant: int = _fighter_at(cell)
	return occupant == -1 or occupant == defender_id


func _choose_bot_air_index(option_count: int, predicts_player: bool) -> int:
	if option_count <= 1:
		return 0
	var weights: Array[float] = []
	for _index in range(option_count):
		weights.append(1.0)

	if predicts_player and not player_air_drift_history.is_empty():
		var last_player_drift: int = player_air_drift_history[-1]
		if last_player_drift >= 0 and last_player_drift < option_count:
			weights[last_player_drift] += 1.25
			if (
				player_air_drift_history.size() >= 2
				and player_air_drift_history[-2] == last_player_drift
			):
				weights[last_player_drift] += 1.35
	elif not predicts_player and not bot_air_drift_history.is_empty():
		var last_bot_drift: int = bot_air_drift_history[-1]
		if last_bot_drift >= 0 and last_bot_drift < option_count:
			weights[last_bot_drift] *= 0.58
		for recent_target in player_air_target_history:
			if recent_target >= 0 and recent_target < option_count:
				weights[recent_target] *= 0.88

	var total_weight: float = 0.0
	for weight in weights:
		total_weight += weight
	var roll: float = rng.randf() * total_weight
	for index in range(weights.size()):
		roll -= weights[index]
		if roll <= 0.0:
			return index
	return option_count - 1


func _record_air_choices(
	attacker_id: int,
	defender_id: int,
	player_choice_index: int,
	bot_choice_index: int
) -> void:
	if attacker_id == PLAYER:
		_append_air_history(player_air_target_history, player_choice_index)
		_append_air_history(bot_air_drift_history, bot_choice_index)
	elif defender_id == PLAYER:
		_append_air_history(player_air_drift_history, player_choice_index)
		_append_air_history(bot_air_target_history, bot_choice_index)


func _append_air_history(history: Array[int], choice_index: int) -> void:
	history.append(choice_index)
	if history.size() > 8:
		history.pop_front()


func _animate_air_drift(defender_id: int, destination: Vector2i) -> void:
	var from_position: Vector2 = fighters[defender_id]["visual_pos"]
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(
		_set_fighter_visual_pos.bind(defender_id),
		from_position,
		Vector2(destination),
		0.18
	)
	await tween.finished
	fighters[defender_id]["pos"] = destination
	fighters[defender_id]["visual_pos"] = Vector2(destination)


func _play_air_followup_hit(
	attacker_id: int,
	defender_id: int,
	hit_number: int,
	finishing_hit: bool
) -> void:
	var defender_position := Vector2(fighters[defender_id]["visual_pos"])
	var attacker_color: Color = fighters[attacker_id]["color"]
	_add_slash_effect(
		defender_position,
		attacker_color,
		-0.62 if hit_number % 2 == 0 else 2.35,
		Vector2(0.0, -76.0)
	)
	_add_impact_burst(defender_position, attacker_color, Vector2(0.0, -76.0))
	_add_shockwave(defender_position, attacker_color, Vector2(0.0, -72.0))
	_add_floating_cue(
		defender_position,
		"%d HIT  •  %s" % [hit_number, "FINISH" if finishing_hit else "READ!"],
		attacker_color,
		0.78,
		Vector2(0.0, -82.0)
	)
	_trigger_camera_impact(7.8 if finishing_hit else 4.4, attacker_color)

	var pop: Tween = create_tween()
	pop.set_trans(Tween.TRANS_BACK)
	pop.set_ease(Tween.EASE_OUT)
	pop.tween_method(
		_set_fighter_air_height.bind(defender_id),
		float(fighters[defender_id]["air_height"]),
		96.0 if finishing_hit else 88.0,
		0.10
	)
	await pop.finished
	await get_tree().create_timer(0.08).timeout


func _land_air_sequence(
	attacker_id: int,
	defender_id: int,
	combo_completed: bool,
	combo_dropped: bool
) -> void:
	var defender_position := Vector2(fighters[defender_id]["visual_pos"])
	var fall: Tween = create_tween()
	fall.set_parallel(true)
	fall.set_trans(Tween.TRANS_QUAD)
	fall.set_ease(Tween.EASE_IN)
	fall.tween_method(
		_set_fighter_air_height.bind(defender_id),
		float(fighters[defender_id]["air_height"]),
		0.0,
		0.18
	)
	fall.tween_method(
		_set_fighter_air_height.bind(attacker_id),
		float(fighters[attacker_id]["air_height"]),
		0.0,
		0.18
	)
	await fall.finished

	if combo_completed:
		_add_shockwave(defender_position, COLOR_EFFECT_IMPACT)
		_add_impact_burst(defender_position, COLOR_EFFECT_IMPACT)
		_add_debris(defender_position, Color("9aa7aa"))
		_add_floating_cue(
			defender_position,
			"%d HIT  •  AIR COMBO" % air_combo_hit_count,
			COLOR_EFFECT_IMPACT,
			1.02
		)
		_trigger_camera_impact(10.0, COLOR_EFFECT_IMPACT)
	elif combo_dropped:
		_add_shockwave(defender_position, COLOR_EFFECT_DODGE)
		_add_floating_cue(defender_position, "COMBO DROPPED", COLOR_EFFECT_DODGE, 0.88)
	else:
		_add_shockwave(defender_position, COLOR_EFFECT_JUMP)
		_add_floating_cue(defender_position, "AIR RESET", COLOR_EFFECT_JUMP, 0.72)
	await get_tree().create_timer(0.12).timeout


func _set_fighter_air_height(value: float, fighter_id: int) -> void:
	fighters[fighter_id]["air_height"] = value
	queue_redraw()


func _spend_plan_cost(fighter_id: int, plan: Dictionary) -> void:
	var cost: int = plan["cost"]
	if cost <= 0:
		return
	fighters[fighter_id]["c"] = maxi(0, int(fighters[fighter_id]["c"]) - cost)
	fighters[fighter_id]["specials"] += 1
	_add_floating_cue(
		fighters[fighter_id]["visual_pos"],
		"-%d C" % cost,
		COLOR_EFFECT_SPECIAL
	)
	_log_event("%s spent %d C on %s." % [fighters[fighter_id]["name"], cost, plan["name"]])


func _destroy_planned_walls(plan: Dictionary) -> void:
	for raw_cell in plan.get("break_cells", []):
		var cell: Vector2i = raw_cell
		var index := breakable_walls.find(cell)
		if index == -1:
			continue
		breakable_walls.remove_at(index)
		destroyed_wall_effects.append(cell)
		_add_impact_burst(Vector2(cell), COLOR_EFFECT_IMPACT)
		_add_shockwave(Vector2(cell), COLOR_EFFECT_IMPACT)
		_add_debris(Vector2(cell), COLOR_WALL_TOP)
		_add_floating_cue(Vector2(cell), "WALL BREAK", COLOR_EFFECT_IMPACT)
		_trigger_camera_impact(6.5, COLOR_EFFECT_IMPACT)
		_log_event("%s broke a wall during the approach." % plan["name"])
	queue_redraw()


func _animate_plans(plan_a: Dictionary, plan_b: Dictionary) -> void:
	var path_a: Array = plan_a["resolved_path"]
	var path_b: Array = plan_b["resolved_path"]
	var steps := maxi(path_a.size(), path_b.size())
	var duration := maxf(0.22, float(maxi(1, steps - 1)) * 0.15)
	if plan_a["category"] == "jump":
		duration = maxf(duration, 0.46)
		_add_shockwave(Vector2(path_a[0]), COLOR_EFFECT_JUMP)
		_add_floating_cue(Vector2(path_a[0]), "JUMP", COLOR_EFFECT_JUMP, 0.54)
	elif path_a.size() > 1:
		_add_motion_trail(Vector2(path_a[0]), Vector2(path_a[-1]), _plan_effect_color(plan_a))
	if plan_b["category"] == "jump":
		duration = maxf(duration, 0.46)
		_add_shockwave(Vector2(path_b[0]), COLOR_EFFECT_JUMP)
		_add_floating_cue(Vector2(path_b[0]), "JUMP", COLOR_EFFECT_JUMP, 0.54)
	elif path_b.size() > 1:
		_add_motion_trail(Vector2(path_b[0]), Vector2(path_b[-1]), _plan_effect_color(plan_b))

	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(
		_set_plan_motion_progress.bind(plan_a, PLAYER),
		0.0,
		1.0,
		duration
	)
	tween.tween_method(
		_set_plan_motion_progress.bind(plan_b, BOT),
		0.0,
		1.0,
		duration
	)
	await tween.finished

	fighters[PLAYER]["pos"] = path_a[-1]
	fighters[BOT]["pos"] = path_b[-1]
	fighters[PLAYER]["visual_pos"] = Vector2(path_a[-1])
	fighters[BOT]["visual_pos"] = Vector2(path_b[-1])
	fighters[PLAYER]["air_height"] = 0.0
	fighters[BOT]["air_height"] = 0.0
	if plan_a["category"] == "jump":
		_add_shockwave(Vector2(path_a[-1]), COLOR_EFFECT_JUMP)
		_add_debris(Vector2(path_a[-1]), Color("b7d8d9"))
	if plan_b["category"] == "jump":
		_add_shockwave(Vector2(path_b[-1]), COLOR_EFFECT_JUMP)
		_add_debris(Vector2(path_b[-1]), Color("b7d8d9"))
	queue_redraw()
	await get_tree().create_timer(0.14).timeout


func _set_plan_motion_progress(
	progress: float,
	plan: Dictionary,
	fighter_id: int
) -> void:
	var path: Array = plan["resolved_path"]
	if path.is_empty():
		return
	var motion_position := Vector2(path[0])
	if path.size() > 1:
		var segment_count := path.size() - 1
		var scaled_progress := clampf(progress, 0.0, 1.0) * float(segment_count)
		var segment_index := mini(floori(scaled_progress), segment_count - 1)
		var local_progress := scaled_progress - float(segment_index)
		motion_position = Vector2(path[segment_index]).lerp(
			Vector2(path[segment_index + 1]),
			local_progress
		)
	fighters[fighter_id]["visual_pos"] = motion_position

	var air_peak := 0.0
	if plan["category"] == "jump":
		air_peak = 82.0
	elif plan.get("action", "") in ["meteor", "skyhook"]:
		air_peak = 58.0
	fighters[fighter_id]["air_height"] = sin(clampf(progress, 0.0, 1.0) * PI) * air_peak
	queue_redraw()


func _attack_connects(attacker_plan: Dictionary, defender_plan: Dictionary) -> bool:
	if attacker_plan["category"] != "attack":
		return false
	var zones: Array = attacker_plan["zones"]
	var defender_path: Array = defender_plan["resolved_path"]
	if defender_path.is_empty():
		return false
	if defender_plan["category"] == "jump":
		if not bool(attacker_plan.get("hits_air", false)):
			return false
		# High attacks read the chosen landing square. Ground route coverage is
		# intentionally ignored while the fighter is above it.
		return zones.has(defender_path[-1])
	if defender_path.size() == 1:
		return zones.has(defender_path[0])
	if attacker_plan["tracks_route"]:
		for index in range(1, defender_path.size()):
			if zones.has(defender_path[index]):
				return true
		return false
	return zones.has(defender_path[-1])


func _is_launch_sequence(
	attack_plan: Dictionary,
	defender_plan: Dictionary,
	attack_connects: bool,
	defender_connects: bool
) -> bool:
	var successfully_guarded: bool = (
		String(defender_plan["category"]) == "guard"
		and _guard_faces_attack(defender_plan, attack_plan)
	)
	return (
		attack_connects
		and not defender_connects
		and bool(attack_plan.get("launches", false))
		and not successfully_guarded
	)


func _is_anti_air_read(
	attack_plan: Dictionary,
	defender_plan: Dictionary,
	attack_connects: bool
) -> bool:
	return (
		attack_connects
		and defender_plan["category"] == "jump"
		and bool(attack_plan.get("hits_air", false))
	)


func _guard_faces_attack(guard_plan: Dictionary, attack_plan: Dictionary) -> bool:
	var guard_origin: Vector2i = guard_plan["origin"]
	var source: Vector2i = attack_plan.get("source_cell", attack_plan["origin"])
	if source == guard_origin:
		source = attack_plan["origin"]
	var incoming_direction := _cardinal_direction(source - guard_origin)
	return guard_plan["guard_dir"] == incoming_direction


func _force_from_plan(plan: Dictionary, attacker_id: int, defender_id: int) -> Dictionary:
	var distance: int = plan["knockback"]
	if distance <= 0 or plan["force_mode"] == "none":
		return {}
	var attacker_pos: Vector2i = fighters[attacker_id]["pos"]
	var defender_pos: Vector2i = fighters[defender_id]["pos"]
	var direction := Vector2i.ZERO
	if plan["force_mode"] == "pull":
		direction = _cardinal_direction(attacker_pos - defender_pos)
	else:
		direction = _cardinal_direction(defender_pos - attacker_pos)
		if direction == Vector2i.ZERO:
			direction = plan["facing"]
	return {"direction": direction, "distance": distance, "source": plan["name"]}


func _counter_force(guarder_id: int, attacker_id: int) -> Dictionary:
	var attacker_pos: Vector2i = fighters[attacker_id]["pos"]
	var guarder_pos: Vector2i = fighters[guarder_id]["pos"]
	var direction := _cardinal_direction(attacker_pos - guarder_pos)
	if direction == Vector2i.ZERO:
		direction = -fighters[guarder_id]["facing"]
	return {"direction": direction, "distance": 1, "source": "Guard Counter"}


func _apply_force(target_id: int, force: Dictionary) -> Dictionary:
	var direction: Vector2i = force["direction"]
	var distance: int = force["distance"]
	if direction == Vector2i.ZERO:
		return {}

	for _step in range(distance):
		if not fighters[target_id]["alive"]:
			return {}
		var current: Vector2i = fighters[target_id]["pos"]
		var next := current + direction
		if not _inside_board(next):
			_apply_damage(target_id, 1, _other_fighter(target_id))
			impact_cells = [current]
			_add_impact_burst(Vector2(current), COLOR_EFFECT_IMPACT)
			_add_shockwave(Vector2(current), COLOR_EFFECT_IMPACT)
			_add_debris(Vector2(current), COLOR_BOARD_EDGE)
			_add_floating_cue(Vector2(current), "BOUNDARY", COLOR_EFFECT_IMPACT)
			_trigger_camera_impact(8.0, COLOR_EFFECT_IMPACT)
			_log_event("%s hit the arena boundary." % fighters[target_id]["name"])
			queue_redraw()
			return {}
		if armored_walls.has(next):
			_apply_damage(target_id, 1, _other_fighter(target_id))
			impact_cells = [next]
			_add_impact_burst(Vector2(next), COLOR_EFFECT_IMPACT)
			_add_shockwave(Vector2(next), COLOR_EFFECT_IMPACT)
			_add_debris(Vector2(next), COLOR_PILLAR_TOP)
			var wall_broke: bool = _damage_armored_wall(next, 1)
			_trigger_camera_impact(9.0, COLOR_EFFECT_IMPACT)
			if wall_broke:
				_add_floating_cue(Vector2(next), "ARMORED WALL BREAK", COLOR_EFFECT_IMPACT)
				_log_event("%s broke through an armored wall." % fighters[target_id]["name"])
				if not fighters[target_id]["alive"]:
					return {}
				fighters[target_id]["pos"] = next
				await _animate_single_step(target_id, next)
				continue
			_add_floating_cue(Vector2(next), "WALL BOUNCE", COLOR_EFFECT_JUMP)
			_log_event("%s bounced upward from an armored wall." % fighters[target_id]["name"])
			if not fighters[target_id]["alive"]:
				return {}
			await _pop_wall_bounce(target_id)
			queue_redraw()
			return {
				"wall_bounce": true,
				"wall_cell": next,
				"source_id": _other_fighter(target_id),
			}
		var wall_index := breakable_walls.find(next)
		if wall_index != -1:
			breakable_walls.remove_at(wall_index)
			destroyed_wall_effects.append(next)
			_add_impact_burst(Vector2(next), COLOR_EFFECT_IMPACT)
			_add_shockwave(Vector2(next), COLOR_EFFECT_IMPACT)
			_add_debris(Vector2(next), COLOR_WALL_TOP)
			_add_floating_cue(Vector2(next), "WALL BREAK", COLOR_EFFECT_IMPACT)
			_trigger_camera_impact(9.5, COLOR_EFFECT_IMPACT)
			_apply_damage(target_id, 1, _other_fighter(target_id))
			_log_event("%s was driven through a breakable wall." % fighters[target_id]["name"])
			if not fighters[target_id]["alive"]:
				return {}
		var occupant := _fighter_at(next)
		if occupant != -1 and occupant != target_id and fighters[occupant]["alive"]:
			_apply_damage(target_id, 1, occupant)
			_apply_damage(occupant, 1, target_id)
			impact_cells = [next]
			_log_event("Both fighters collided.")
			queue_redraw()
			return {}
		fighters[target_id]["pos"] = next
		await _animate_single_step(target_id, next)
	return {}


func _damage_armored_wall(cell: Vector2i, amount: int) -> bool:
	if not armored_walls.has(cell) or amount <= 0:
		return false
	var durability: int = int(
		armored_wall_durability.get(cell, ARMORED_WALL_MAX_DURABILITY)
	)
	durability = maxi(0, durability - amount)
	if durability > 0:
		armored_wall_durability[cell] = durability
		_add_floating_cue(
			Vector2(cell),
			"WALL %d/%d" % [durability, ARMORED_WALL_MAX_DURABILITY],
			COLOR_PILLAR_TOP,
			0.82
		)
		_add_debris(Vector2(cell), COLOR_PILLAR_TOP)
		_log_event("The armored wall absorbed an impact; %d durability remains." % durability)
		return false

	armored_wall_durability.erase(cell)
	armored_walls.erase(cell)
	destroyed_wall_effects.append(cell)
	_add_impact_burst(Vector2(cell), COLOR_EFFECT_IMPACT)
	_add_shockwave(Vector2(cell), COLOR_EFFECT_IMPACT)
	_add_debris(Vector2(cell), COLOR_PILLAR_TOP)
	_trigger_camera_impact(11.0, COLOR_EFFECT_IMPACT)
	return true


func _pop_wall_bounce(fighter_id: int) -> void:
	var bounce: Tween = create_tween()
	bounce.set_trans(Tween.TRANS_BACK)
	bounce.set_ease(Tween.EASE_OUT)
	bounce.tween_method(
		_set_fighter_air_height.bind(fighter_id),
		float(fighters[fighter_id]["air_height"]),
		74.0,
		0.16
	)
	await bounce.finished


func _land_single_airborne(fighter_id: int) -> void:
	if float(fighters[fighter_id]["air_height"]) <= 0.0:
		return
	var fall: Tween = create_tween()
	fall.set_trans(Tween.TRANS_QUAD)
	fall.set_ease(Tween.EASE_IN)
	fall.tween_method(
		_set_fighter_air_height.bind(fighter_id),
		float(fighters[fighter_id]["air_height"]),
		0.0,
		0.16
	)
	await fall.finished
	_add_shockwave(Vector2(fighters[fighter_id]["visual_pos"]), COLOR_EFFECT_JUMP)


func _separate_overlap_if_needed() -> void:
	if not fighters[PLAYER]["alive"] or not fighters[BOT]["alive"]:
		return
	if fighters[PLAYER]["pos"] != fighters[BOT]["pos"]:
		return

	var player_return: Vector2i = player_plan["origin"]
	var bot_return: Vector2i = bot_plan["origin"]
	fighters[PLAYER]["pos"] = player_return
	fighters[BOT]["pos"] = bot_return
	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_method(
		_set_fighter_visual_pos.bind(PLAYER),
		fighters[PLAYER]["visual_pos"],
		Vector2(player_return),
		0.16
	)
	tween.tween_method(
		_set_fighter_visual_pos.bind(BOT),
		fighters[BOT]["visual_pos"],
		Vector2(bot_return),
		0.16
	)
	await tween.finished
	_log_event("The fighters collided and rebounded to their entry squares.")


func _animate_single_step(fighter_id: int, destination: Vector2i) -> void:
	var from_pos: Vector2 = fighters[fighter_id]["visual_pos"]
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_method(
		_set_fighter_visual_pos.bind(fighter_id),
		from_pos,
		Vector2(destination),
		0.15
	)
	await tween.finished


func _set_fighter_visual_pos(value: Vector2, fighter_id: int) -> void:
	fighters[fighter_id]["visual_pos"] = value
	queue_redraw()


func _apply_damage(target_id: int, amount: int, source_id: int) -> void:
	if amount <= 0 or not fighters[target_id]["alive"]:
		return
	var actual_damage := mini(amount, int(fighters[target_id]["hp"]))
	fighters[target_id]["hp"] = maxi(0, int(fighters[target_id]["hp"]) - amount)
	var source_color := COLOR_EFFECT_IMPACT
	if source_id >= 0 and source_id < fighters.size():
		fighters[source_id]["damage_dealt"] += actual_damage
		source_color = fighters[source_id]["color"]
	var effect_position := Vector2(fighters[target_id]["visual_pos"])
	_add_impact_burst(effect_position, source_color)
	_add_shockwave(effect_position, source_color)
	_add_debris(effect_position, Color("d9e1df"))
	_add_floating_cue(effect_position, "-%d HP" % actual_damage, source_color)
	_trigger_camera_impact(5.5 + float(actual_damage) * 1.3, source_color)
	_log_event("%s took %d damage." % [fighters[target_id]["name"], actual_damage])
	if fighters[target_id]["hp"] <= 0:
		fighters[target_id]["alive"] = false
		_add_floating_cue(effect_position, "K.O.", Color("f4c542"), 1.10)
		_add_shockwave(effect_position, Color("f4c542"))
		_trigger_camera_impact(13.0, Color("f4c542"))
		_log_event("%s was knocked out." % fighters[target_id]["name"])


func _gain_c(fighter_id: int, amount: int) -> void:
	if amount <= 0:
		return
	var before: int = fighters[fighter_id]["c"]
	fighters[fighter_id]["c"] = mini(MAX_C, before + amount)
	var gained: int = fighters[fighter_id]["c"] - before
	if gained > 0:
		_add_shockwave(
			Vector2(fighters[fighter_id]["visual_pos"]),
			COLOR_C
		)
		_add_floating_cue(
			Vector2(fighters[fighter_id]["visual_pos"]),
			"+%d C" % gained,
			COLOR_C
		)
		_log_event("%s earned %d C from the read." % [fighters[fighter_id]["name"], gained])


func _collect_energy(fighter_id: int) -> void:
	if not fighters[fighter_id]["alive"] or fighters[fighter_id]["c"] >= MAX_C:
		return
	var cell: Vector2i = fighters[fighter_id]["pos"]
	var token_index := energy_tokens.find(cell)
	if token_index == -1:
		return
	energy_tokens.remove_at(token_index)
	fighters[fighter_id]["c"] += 1
	_add_shockwave(Vector2(fighters[fighter_id]["visual_pos"]), COLOR_C)
	_add_floating_cue(
		Vector2(fighters[fighter_id]["visual_pos"]),
		"C SHARD +1",
		COLOR_C
	)
	_log_event("%s collected a C shard." % fighters[fighter_id]["name"])


func _spawn_initial_energy(amount: int) -> void:
	var available: Array[Vector2i] = []
	for cell in ENERGY_SPAWNS:
		if _spawn_cell_open(cell):
			available.append(cell)
	while energy_tokens.size() < amount and not available.is_empty():
		var index := rng.randi_range(0, available.size() - 1)
		energy_tokens.append(available[index])
		available.remove_at(index)


func _spawn_one_energy() -> void:
	var available: Array[Vector2i] = []
	for cell in ENERGY_SPAWNS:
		if _spawn_cell_open(cell):
			available.append(cell)
	if available.is_empty():
		return
	var index := rng.randi_range(0, available.size() - 1)
	energy_tokens.append(available[index])
	_log_event("Spent C returned to the arena as a shard.")


func _spawn_cell_open(cell: Vector2i) -> bool:
	return (
		not energy_tokens.has(cell)
		and not armored_walls.has(cell)
		and not breakable_walls.has(cell)
		and _fighter_at(cell) == -1
	)


func _record_history(resolved_player_plan: Dictionary, resolved_bot_plan: Dictionary) -> void:
	player_category_history.append(resolved_player_plan["category"])
	bot_category_history.append(resolved_bot_plan["category"])
	player_action_history.append(resolved_player_plan["action"])
	bot_action_history.append(resolved_bot_plan["action"])
	if player_category_history.size() > 8:
		player_category_history.pop_front()
		player_action_history.pop_front()
	if bot_category_history.size() > 8:
		bot_category_history.pop_front()
		bot_action_history.pop_front()


func _check_for_winner() -> bool:
	if fighters.is_empty():
		return false
	if fighters[PLAYER]["alive"] and fighters[BOT]["alive"]:
		return false

	game_over = true
	stage = "game_over"
	decision_started_msec = 0
	active_player_plan.clear()
	active_bot_plan.clear()
	selection_paths.clear()
	pending_route_path.clear()
	if fighters[PLAYER]["alive"]:
		status_label.text = "Brawler wins — your reads broke the Chainfighter."
		banner_text = "BRAWLER WINS"
		banner_color = COLOR_PLAYER
	elif fighters[BOT]["alive"]:
		status_label.text = "Chainfighter wins — rematch and condition it differently."
		banner_text = "CHAINFIGHTER WINS"
		banner_color = COLOR_BOT
	else:
		status_label.text = "Double knockout — the final exchange converged."
		banner_text = "DOUBLE KNOCKOUT"
		banner_color = Color("db8234")
	timer_label.text = _match_summary()
	hint_label.text = "Press New Match for a new bot seed. Its decisions still lock before yours."
	_update_interface()
	queue_redraw()
	return true


func _match_summary() -> String:
	var average := 0.0
	for seconds in decision_times:
		average += seconds
	if not decision_times.is_empty():
		average /= decision_times.size()
	return "%d exchanges  •  average decision %.1f s" % [exchange_number, average]


func _compute_reachable(
	start: Vector2i,
	move_limit: int,
	moving_fighter: int,
	include_start: bool
) -> Dictionary:
	var frontier: Array[Vector2i] = [start]
	var distance: Dictionary = {start: 0}
	var previous: Dictionary = {}
	var result: Dictionary = {}
	if include_start:
		result[start] = [start]

	while not frontier.is_empty():
		var current: Vector2i = frontier.pop_front()
		if distance[current] >= move_limit:
			continue
		for direction in DIRECTIONS:
			var next := current + direction
			if not _can_stand(next, moving_fighter, false):
				continue
			if distance.has(next):
				continue
			distance[next] = distance[current] + 1
			previous[next] = current
			frontier.append(next)

	for raw_cell in distance.keys():
		var cell: Vector2i = raw_cell
		if cell == start and not include_start:
			continue
		var path: Array[Vector2i] = [cell]
		var cursor := cell
		while cursor != start:
			cursor = previous[cursor]
			path.push_front(cursor)
		result[cell] = path
	return result


func _all_dodge_paths(actor_id: int) -> Array:
	var result: Array = []
	var origin: Vector2i = fighters[actor_id]["pos"]
	for first_direction in DIRECTIONS:
		var first := origin + first_direction
		if not _can_stand(first, actor_id, false):
			continue
		result.append([origin, first])
		for second_direction in DIRECTIONS:
			var second := first + second_direction
			if second == origin:
				continue
			if not _can_stand(second, actor_id, false):
				continue
			result.append([origin, first, second])
	return result


func _all_sprint_paths(actor_id: int) -> Array:
	var result: Array = []
	var origin: Vector2i = fighters[actor_id]["pos"]
	var reachable := _compute_reachable(origin, SPRINT_RANGE, actor_id, false)
	for raw_cell in reachable.keys():
		var cell: Vector2i = raw_cell
		var path: Array = reachable[cell]
		# One-tile Sprint remains available to the player for exact placement,
		# but the bot uses Sprint only when it gains at least two tiles of travel.
		if path.size() >= 3:
			result.append(path)
	return result


func _all_jump_paths(actor_id: int) -> Array:
	var result: Array = []
	var choices := _jump_choices(actor_id)
	for raw_cell in choices.keys():
		var cell: Vector2i = raw_cell
		result.append(choices[cell])
	return result


func _can_stand(cell: Vector2i, moving_fighter: int, allow_opponent: bool) -> bool:
	if not _inside_board(cell) or armored_walls.has(cell) or breakable_walls.has(cell):
		return false
	var occupant := _fighter_at(cell)
	if occupant == -1 or occupant == moving_fighter:
		return true
	return allow_opponent


func _fighter_at(cell: Vector2i) -> int:
	for index in range(fighters.size()):
		if fighters[index]["alive"] and fighters[index]["pos"] == cell:
			return index
	return -1


func _other_fighter(fighter_id: int) -> int:
	return BOT if fighter_id == PLAYER else PLAYER


func _inside_board(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < BOARD_WIDTH and cell.y < BOARD_HEIGHT


func _line_cells(origin: Vector2i, direction: Vector2i, attack_range: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for distance in range(1, attack_range + 1):
		var cell: Vector2i = origin + direction * int(distance)
		if not _inside_board(cell) or armored_walls.has(cell) or breakable_walls.has(cell):
			break
		cells.append(cell)
	return cells


func _cross_cells(origin: Vector2i, include_center: bool) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if include_center and _inside_board(origin):
		cells.append(origin)
	for direction in DIRECTIONS:
		var cell := origin + direction
		if _inside_board(cell) and not armored_walls.has(cell):
			cells.append(cell)
	return _unique_cells(cells)


func _ring_cells(origin: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [origin]
	for y in range(-1, 2):
		for x in range(-1, 2):
			var cell := origin + Vector2i(x, y)
			if _inside_board(cell) and not armored_walls.has(cell):
				cells.append(cell)
	return _unique_cells(cells)


func _guard_zone(origin: Vector2i, direction: Vector2i) -> Array[Vector2i]:
	var left := _left_of(direction)
	return _valid_attack_cells([
		origin + direction,
		origin + direction + left,
		origin + direction - left,
	])


func _valid_attack_cells(cells: Array) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for raw_cell in cells:
		var cell: Vector2i = raw_cell
		if not _inside_board(cell) or armored_walls.has(cell):
			continue
		if not result.has(cell):
			result.append(cell)
	return result


func _unique_cells(cells: Array) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for raw_cell in cells:
		var cell: Vector2i = raw_cell
		if not result.has(cell):
			result.append(cell)
	return result


func _cardinal_direction(delta: Vector2i) -> Vector2i:
	if delta == Vector2i.ZERO:
		return Vector2i.ZERO
	if absi(delta.x) > absi(delta.y):
		return Vector2i(signi(delta.x), 0)
	return Vector2i(0, signi(delta.y))


func _left_of(direction: Vector2i) -> Vector2i:
	return Vector2i(direction.y, -direction.x)


func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


func _plan_end(plan: Dictionary) -> Vector2i:
	var path: Array = plan["path"]
	return path[-1]


func _path_touches_pillar(path: Array) -> bool:
	for raw_cell in path:
		var cell: Vector2i = raw_cell
		if _adjacent_to_any(cell, armored_walls):
			return true
	return false


func _line_touches_pillar(cells: Array) -> bool:
	for raw_cell in cells:
		var cell: Vector2i = raw_cell
		if _adjacent_to_any(cell, armored_walls):
			return true
	return false


func _adjacent_to_any(cell: Vector2i, collection: Array) -> bool:
	for raw_other in collection:
		var other: Vector2i = raw_other
		if _manhattan(cell, other) == 1:
			return true
	return false


func _contextual_guard_name(origin: Vector2i, direction: Vector2i) -> String:
	var behind := origin - direction
	if armored_walls.has(behind) or breakable_walls.has(behind):
		return "Rooted Guard"
	if armored_walls.has(origin + direction) or breakable_walls.has(origin + direction):
		return "Impact Brace"
	return "Lane Counter"


func _contextual_dodge_name(path: Array, fallback: String) -> String:
	if _path_touches_pillar(path):
		return "Armored-Wall Pivot"
	for raw_cell in path:
		var cell: Vector2i = raw_cell
		if _adjacent_to_any(cell, breakable_walls):
			return "Wall Run"
	if path.size() >= 3:
		var first_direction: Vector2i = path[1] - path[0]
		var second_direction: Vector2i = path[2] - path[1]
		if first_direction != second_direction:
			return "Corner Slip"
	return fallback


func _contextual_sprint_name(path: Array, fallback: String) -> String:
	if _path_touches_pillar(path):
		return "Armored-Wall Sprint"
	for raw_cell in path:
		var cell: Vector2i = raw_cell
		if _adjacent_to_any(cell, breakable_walls):
			return "Wallside Rush"
	if path.size() >= 4:
		var first_direction: Vector2i = path[1] - path[0]
		var last_direction: Vector2i = path[-1] - path[-2]
		if first_direction != last_direction:
			return "Cutting Pursuit"
	return fallback


func _contextual_jump_name(
	origin: Vector2i,
	landing: Vector2i,
	fallback: String
) -> String:
	for pillar in armored_walls:
		if _cell_near_jump_segment(pillar, origin, landing):
			return "Armored-Wall Vault"
	for wall in breakable_walls:
		if _cell_near_jump_segment(wall, origin, landing):
			return "Wall-Clearing Leap"
	if _manhattan(origin, landing) >= JUMP_RANGE:
		return "Skybound Leap"
	return fallback


func _jump_clears_terrain(origin: Vector2i, landing: Vector2i) -> bool:
	for pillar in armored_walls:
		if _cell_near_jump_segment(pillar, origin, landing):
			return true
	for wall in breakable_walls:
		if _cell_near_jump_segment(wall, origin, landing):
			return true
	return false


func _cell_near_jump_segment(
	cell: Vector2i,
	origin: Vector2i,
	landing: Vector2i
) -> bool:
	if cell == origin or cell == landing:
		return false
	var start := Vector2(origin)
	var finish := Vector2(landing)
	var segment := finish - start
	var length_squared := segment.length_squared()
	if length_squared <= 0.0:
		return false
	var projection := (Vector2(cell) - start).dot(segment) / length_squared
	if projection <= 0.08 or projection >= 0.92:
		return false
	var closest := start + segment * projection
	return closest.distance_to(Vector2(cell)) <= 0.72


func _selection_color(action: String) -> Color:
	match action:
		"guard":
			return COLOR_GUARD
		"dodge":
			return COLOR_DODGE
		"sprint":
			return COLOR_SPRINT
		"jump":
			return COLOR_JUMP
		"air_attack":
			return COLOR_ATTACK
		"air_escape":
			return COLOR_DODGE
		"meteor":
			return COLOR_SPECIAL
	return COLOR_ATTACK


func _selection_line_color(action: String) -> Color:
	match action:
		"guard":
			return Color("3974b9")
		"dodge":
			return Color("2b8b65")
		"sprint":
			return Color("d18a24")
		"jump":
			return Color("259aa5")
		"air_attack":
			return COLOR_PLAYER
		"air_escape":
			return COLOR_EFFECT_DODGE
		"meteor":
			return Color("9b4eb0")
	return Color("c95055")


func _preview_plan_for_hover() -> Dictionary:
	if stage != "select_target" or not selection_paths.has(hovered_cell):
		return {}
	return _build_player_plan(selected_action, hovered_cell)


func _row_width(t: float) -> float:
	return lerpf(BOARD_FAR_WIDTH, BOARD_NEAR_WIDTH, clampf(t, 0.0, 1.0))


func _row_center(t: float) -> float:
	return BOARD_CENTER_X + (clampf(t, 0.0, 1.0) - 0.5) * BOARD_SKEW


func _grid_point(grid_x: float, grid_y: float) -> Vector2:
	var t := grid_y / float(BOARD_HEIGHT)
	var width := _row_width(t)
	var left := _row_center(t) - width * 0.5
	return Vector2(
		left + width * (grid_x / float(BOARD_WIDTH)),
		lerpf(BOARD_TOP_Y, BOARD_BOTTOM_Y, t)
	)


func _board_polygon() -> PackedVector2Array:
	return PackedVector2Array([
		_grid_point(0.0, 0.0),
		_grid_point(float(BOARD_WIDTH), 0.0),
		_grid_point(float(BOARD_WIDTH), float(BOARD_HEIGHT)),
		_grid_point(0.0, float(BOARD_HEIGHT)),
	])


func _cell_polygon(cell: Vector2i) -> PackedVector2Array:
	return _cell_polygon_at(Vector2(cell))


func _cell_polygon_at(cell_position: Vector2) -> PackedVector2Array:
	return PackedVector2Array([
		_grid_point(cell_position.x, cell_position.y),
		_grid_point(cell_position.x + 1.0, cell_position.y),
		_grid_point(cell_position.x + 1.0, cell_position.y + 1.0),
		_grid_point(cell_position.x, cell_position.y + 1.0),
	])


func _inset_cell_polygon(cell: Vector2i, amount: float) -> PackedVector2Array:
	var polygon := _cell_polygon(cell)
	var center := _cell_center(cell)
	var inset := PackedVector2Array()
	for point in polygon:
		inset.append(center + (point - center) * (1.0 - amount))
	return inset


func _closed_polygon(polygon: PackedVector2Array) -> PackedVector2Array:
	var closed: PackedVector2Array = polygon.duplicate()
	if not polygon.is_empty():
		closed.append(polygon[0])
	return closed


func _cell_center(cell: Vector2i) -> Vector2:
	return _cell_center_at(Vector2(cell))


func _cell_center_at(cell_position: Vector2) -> Vector2:
	return _grid_point(cell_position.x + 0.5, cell_position.y + 0.5)


func _screen_to_cell(screen_position: Vector2) -> Vector2i:
	var t := (screen_position.y - BOARD_TOP_Y) / (BOARD_BOTTOM_Y - BOARD_TOP_Y)
	if t < 0.0 or t >= 1.0:
		return Vector2i(-1, -1)
	var width := _row_width(t)
	var left := _row_center(t) - width * 0.5
	var grid_x := (screen_position.x - left) / width * float(BOARD_WIDTH)
	var grid_y := t * float(BOARD_HEIGHT)
	return Vector2i(floori(grid_x), floori(grid_y))


func _draw_wall(cell: Vector2i, breakable: bool) -> void:
	var base := _inset_cell_polygon(cell, 0.10)
	var row_t := (float(cell.y) + 0.5) / float(BOARD_HEIGHT)
	var height_multiplier := 1.0 if breakable else 1.55
	var height := lerpf(12.0, 22.0, row_t) * height_multiplier
	var lift := Vector2(-height * 0.12, -height)
	var top := PackedVector2Array()
	for point in base:
		top.append(point + lift)

	var front := PackedVector2Array([base[3], base[2], top[2], top[3]])
	var right_side := PackedVector2Array([base[1], base[2], top[2], top[1]])
	var left_side := PackedVector2Array([base[0], base[3], top[3], top[0]])
	var top_color := COLOR_WALL_TOP if breakable else COLOR_PILLAR_TOP
	var side_color := COLOR_WALL_SIDE if breakable else COLOR_PILLAR_SIDE
	var front_color := COLOR_WALL_FRONT if breakable else Color("34414d")
	draw_colored_polygon(left_side, side_color.lightened(0.08))
	draw_colored_polygon(right_side, side_color)
	draw_colored_polygon(front, front_color)
	draw_colored_polygon(top, top_color)
	draw_polyline(_closed_polygon(top), COLOR_WALL_EDGE, 1.5, true)
	if breakable:
		draw_line(top[0], top[2], Color(0.24, 0.18, 0.14, 0.55), 1.4, true)
		draw_line(top[1], top[3], Color(0.24, 0.18, 0.14, 0.40), 1.1, true)
	else:
		var cap_center := (top[0] + top[1] + top[2] + top[3]) / 4.0
		draw_circle(cap_center, 4.0, Color("b9c5cf"))
		var durability: int = int(
			armored_wall_durability.get(cell, ARMORED_WALL_MAX_DURABILITY)
		)
		var missing_durability: int = (
			ARMORED_WALL_MAX_DURABILITY - durability
		)
		for crack_index in range(missing_durability):
			var crack_offset: Vector2 = Vector2(
				-9.0 + float(crack_index) * 8.0,
				-2.0 + float(crack_index % 2) * 4.0
			)
			draw_line(
				cap_center + crack_offset,
				cap_center + crack_offset + Vector2(7.0, 10.0),
				Color(0.08, 0.11, 0.14, 0.78),
				2.0,
				true
			)
		for pip_index in range(ARMORED_WALL_MAX_DURABILITY):
			var pip_center: Vector2 = cap_center + Vector2(
				(float(pip_index) - 1.0) * 9.0,
				-13.0
			)
			var pip_color: Color = (
				Color("b9e0ed") if pip_index < durability else Color("34414d")
			)
			draw_circle(pip_center, 3.2, pip_color)


func _update_interface() -> void:
	if fighters.is_empty():
		return

	var player_state := "HP %d/%d   C %d/%d" % [
		fighters[PLAYER]["hp"], MAX_HEALTH, fighters[PLAYER]["c"], MAX_C
	]
	var bot_state := "HP %d/%d   C %d/%d" % [
		fighters[BOT]["hp"], MAX_HEALTH, fighters[BOT]["c"], MAX_C
	]
	var player_jump_state: String = "READY" if int(fighters[PLAYER]["jump_cooldown"]) <= 0 else (
		"CD %d" % int(fighters[PLAYER]["jump_cooldown"])
	)
	var bot_jump_state: String = "READY" if int(fighters[BOT]["jump_cooldown"]) <= 0 else (
		"CD %d" % int(fighters[BOT]["jump_cooldown"])
	)
	stats_label.text = (
		"BRAWLER       %s   JUMP %s\n"
		+ "CHAINFIGHTER  %s   JUMP %s\n"
		+ "C is earned by hits, counters, escapes and Guard baits."
	) % [player_state, player_jump_state, bot_state, bot_jump_state]

	if stage == "air_choice":
		bot_lock_label.text = (
			"● BOT AIR CHOICE LOCKED\n"
			+ "Its drift or pursuit tile was chosen before your air input."
		)
	elif stage == "animating" and not active_bot_plan.is_empty():
		bot_lock_label.text = "BOT REVEALED: %s\nBoth opening plans are resolving." % active_bot_plan["name"]
	elif game_over:
		bot_lock_label.text = "MATCH COMPLETE"
	else:
		bot_lock_label.text = "● BOT PLAN LOCKED\nChosen before your category, square, route or direction."

	_refresh_action_button_labels()
	var can_choose := stage == "choose_action" and not game_over
	var can_choose_air: bool = stage == "air_choice" and not game_over
	for raw_action in action_buttons.keys():
		var action: String = raw_action
		var button: Button = action_buttons[action]
		button.button_pressed = selected_action == action
		button.disabled = not can_choose
	if can_choose_air:
		action_buttons["drive"].disabled = air_choice_order.size() < 1
		action_buttons["hook"].disabled = air_choice_order.size() < 2
		action_buttons["clinch"].disabled = air_choice_order.size() < 3
	action_buttons["meteor"].disabled = (
		not can_choose or fighters[PLAYER]["c"] < SPECIAL_COST
	)
	action_buttons["jump"].disabled = (
		not can_choose or int(fighters[PLAYER]["jump_cooldown"]) > 0
	)
	cancel_button.visible = stage == "select_target"
	restart_button.disabled = stage in ["animating", "air_choice", "air_choice_locked"]

	history_label.text = (
		"YOU: %s\nBOT: %s"
		% [_history_string(player_category_history), _history_string(bot_category_history)]
	)
	_refresh_log()


func _refresh_action_button_labels() -> void:
	if stage == "air_choice":
		var verb: String = (
			"AIR PURSUIT" if air_attacker_id == PLAYER else "AIR DRIFT"
		)
		action_buttons["drive"].text = "1  %s  •  lane 1" % verb
		action_buttons["hook"].text = "2  %s  •  lane 2" % verb
		action_buttons["clinch"].text = "3  %s  •  lane 3" % verb
		action_buttons["meteor"].text = "4  Air choices use only lanes 1–3"
		action_buttons["guard"].text = "G  Air Guard unavailable during a juggle"
		action_buttons["dodge"].text = "D  Choose an air lane instead"
		action_buttons["sprint"].text = "S  Choose an air lane instead"
		action_buttons["jump"].text = "J  Jump unavailable while airborne"
		return

	action_buttons["drive"].text = "1  Drive Punch  •  straight pursuit + push"
	action_buttons["hook"].text = "2  Sweeping Hook  •  high fan + launch"
	action_buttons["clinch"].text = "3  Clinch Throw  •  catch a nearby route"
	action_buttons["meteor"].text = "4  Meteor Break  •  3 C + leap impact"
	action_buttons["guard"].text = "G  Directional Guard  •  hold + counter"
	action_buttons["dodge"].text = "D  Dodge Route  •  evade 1–2 tiles"
	action_buttons["sprint"].text = "S  Sprint Route  •  travel up to 4 tiles"
	var jump_cooldown: int = int(fighters[PLAYER].get("jump_cooldown", 0))
	action_buttons["jump"].text = (
		"J  Jump Arc  •  cooldown %d" % jump_cooldown
		if jump_cooldown > 0
		else "J  Jump Arc  •  clear terrain + evade low"
	)


func _history_string(history: Array[String]) -> String:
	if history.is_empty():
		return "no pattern yet"
	var recent: Array[String] = []
	var start := maxi(0, history.size() - 6)
	for index in range(start, history.size()):
		recent.append(history[index].to_upper())
	return "  →  ".join(recent)


func _log_event(message: String) -> void:
	combat_log.push_front(message)
	if combat_log.size() > 3:
		combat_log.resize(3)
	_refresh_log()


func _refresh_log() -> void:
	if log_label == null:
		return
	var text := ""
	for line in combat_log:
		text += "• %s\n" % line
	log_label.text = text.strip_edges()
