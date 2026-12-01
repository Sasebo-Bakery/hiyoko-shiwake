class_name ConveyorSystem
extends Node2D
## ベルトコンベアー・判定枠・上下シュート・ひよこ隊列を一元管理するシステム
## ビート座標系（belt_beat_pos）でひよこ配置を管理し、BGM 同期の基準となる拍位置を提供する。

signal chick_missed(chick: Chick, world_pos: Vector2)
signal speed_updated(current_bpm: float, heat_ratio: float, is_advancing: bool)

const CHICK_SCENE: PackedScene = preload("res://entities/chick/chick.tscn")
const CONVEYOR_FRAME_TEXTURE: Texture2D = preload("res://assets/conveyor/conveyor_frame.png")
const CONVEYOR_BELT_SURFACE_TEXTURE: Texture2D = preload("res://assets/conveyor/conveyor_belt_surface.png")
const CONVEYOR_BELT_PATTERN_TEXTURE: Texture2D = preload("res://assets/conveyor/conveyor_belt_pattern.png")
const MALE_BOX_TEXTURE: Texture2D = preload("res://assets/sprites/box/male_box.png")
const MALE_BOX_FRONT_TEXTURE: Texture2D = preload("res://assets/sprites/box/male_box_front.png")
const FEMALE_BOX_TEXTURE: Texture2D = preload("res://assets/sprites/box/female_box.png")
const FEMALE_BOX_FRONT_TEXTURE: Texture2D = preload("res://assets/sprites/box/female_box_front.png")
const OUTLINE_COLOR: Color = Color(0.29, 0.18, 0.23)
const VIEW_WIDTH: float = 1280.0
const VIEW_HEIGHT: float = 720.0
const LOOKAHEAD_BEATS: int = 6
const BELT_HEIGHT: float = 54.0
## 空振り時に押した方向のシュートを跳ねさせる強さ（正解時は 1.0）
const EMPTY_TAP_CHUTE_BOUNCE: float = 0.5
## 1024x576 で書き出されたコンベアー画像を等倍維持で配置するスケールとオフセット
const CONVEYOR_ASSET_SCALE: float = 1.16
const CONVEYOR_OFFSET_X: float = -48.0
const CONVEYOR_BASE_OFFSET_Y: float = 96.0
## 512x512 バケツ画像の配置スケール（奥は遠近感のため小さめ）と画像内の底面中央ピボット位置
const MALE_BOX_SCALE: float = 0.38
const FEMALE_BOX_SCALE: float = 0.50
const BOX_LOCAL_PIVOT: Vector2 = Vector2(262.5, 444.0)
const MALE_BOX_OFFSET_X: float = -46.0
const MALE_BOX_BOTTOM_OFFSET_Y: float = -112.0
const FEMALE_BOX_BOTTOM_OFFSET_Y: float = 218.0
const MALE_CHUTE_TARGET_OFFSET_Y: float = -180.0
const FEMALE_CHUTE_TARGET_OFFSET_Y: float = 135.0
## ベルトの奥行きに合わせてベルト上のひよこを拡大するスケール
const BELT_CHICK_SCALE: float = 1.45
const CHICK_FOOT_OFFSET_Y: float = 46.0
## 画像ローカル座標におけるベルト模様線の間隔(px)と7本分のスパン
const BELT_PATTERN_STEP_PX: float = 129.0
const BELT_PATTERN_SPAN_PX: float = 903.0
const DEFAULT_CONVEYOR_Y: float = 450.0

@export var config: GameConfig

var _spawner: ChickSpawner
var _conveyor_visuals: Node2D
var _belt_pattern_a: Sprite2D
var _belt_pattern_b: Sprite2D
var _male_box_back: Node2D
var _male_box_front: Node2D
var _female_box_back: Node2D
var _female_box_front: Node2D
var _judge_gate_layer: Node2D
var _chicks_layer: Node2D
var _active_chicks: Array[Chick] = []
var _is_running_session: bool = false
var _is_advancing_input: bool = false
var _is_fever: bool = false
var _elapsed_session_sec: float = 0.0

var _belt_beat_pos: float = 0.0
var _heat_ratio: float = 0.0
var _current_bpm: float = 0.0
var _last_beat_index: int = -1
var _next_spawn_beat: int = 1

# ビジュアル演出用アニメーション値
var _belt_scroll_px: float = 0.0
var _gate_pulse: float = 0.0
var _gate_flash_color: Color = Color.WHITE
var _gate_flash_alpha: float = 0.0
var _top_chute_bounce: float = 0.0
var _bottom_chute_bounce: float = 0.0
var _bg_beat_pulse: float = 0.0


func _ready() -> void:
	if config == null:
		config = GameConfig.new()
	_spawner = ChickSpawner.new()
	_setup_conveyor_visuals()
	_setup_box_visuals()
	_judge_gate_layer = Node2D.new()
	_judge_gate_layer.name = "JudgeGateLayer"
	_judge_gate_layer.z_index = 5
	_judge_gate_layer.draw.connect(_on_judge_gate_draw)
	add_child(_judge_gate_layer)
	_chicks_layer = Node2D.new()
	_chicks_layer.name = "ChicksLayer"
	_chicks_layer.z_index = 10
	add_child(_chicks_layer)
	_sync_conveyor_visuals_position()
	_sync_box_transforms()
	queue_redraw()


func _setup_conveyor_visuals() -> void:
	_conveyor_visuals = Node2D.new()
	_conveyor_visuals.name = "ConveyorVisuals"
	_conveyor_visuals.z_index = 4
	_conveyor_visuals.scale = Vector2(CONVEYOR_ASSET_SCALE, CONVEYOR_ASSET_SCALE)
	add_child(_conveyor_visuals)

	var frame_sprite := Sprite2D.new()
	frame_sprite.name = "FrameSprite"
	frame_sprite.centered = false
	frame_sprite.texture = CONVEYOR_FRAME_TEXTURE
	_conveyor_visuals.add_child(frame_sprite)

	var belt_surface := Sprite2D.new()
	belt_surface.name = "BeltSurfaceClip"
	belt_surface.centered = false
	belt_surface.texture = CONVEYOR_BELT_SURFACE_TEXTURE
	belt_surface.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_conveyor_visuals.add_child(belt_surface)

	_belt_pattern_a = Sprite2D.new()
	_belt_pattern_a.name = "BeltPatternA"
	_belt_pattern_a.centered = false
	_belt_pattern_a.texture = CONVEYOR_BELT_PATTERN_TEXTURE
	belt_surface.add_child(_belt_pattern_a)

	_belt_pattern_b = Sprite2D.new()
	_belt_pattern_b.name = "BeltPatternB"
	_belt_pattern_b.centered = false
	_belt_pattern_b.texture = CONVEYOR_BELT_PATTERN_TEXTURE
	belt_surface.add_child(_belt_pattern_b)

	_update_belt_pattern_scroll()


func _setup_box_visuals() -> void:
	# 青箱(奥)はコンベアー(z=4)の後ろに置き(背面 z=1 / 前面 z=3)、落下中のひよこ(z=2)を挟む
	# 赤箱(手前)はコンベアー・判定枠より手前に置き(背面 z=6 / 前面 z=15)、ひよこ(z=10)を挟む
	_male_box_back = _create_box_node("MaleBoxBack", MALE_BOX_TEXTURE, 1, MALE_BOX_SCALE)
	_male_box_front = _create_box_node("MaleBoxFront", MALE_BOX_FRONT_TEXTURE, 3, MALE_BOX_SCALE)
	_female_box_back = _create_box_node("FemaleBoxBack", FEMALE_BOX_TEXTURE, 6, FEMALE_BOX_SCALE)
	_female_box_front = _create_box_node("FemaleBoxFront", FEMALE_BOX_FRONT_TEXTURE, 15, FEMALE_BOX_SCALE)


func _create_box_node(node_name: String, texture: Texture2D, z_val: int, base_scale: float) -> Node2D:
	var root := Node2D.new()
	root.name = node_name
	root.z_index = z_val
	root.scale = Vector2(base_scale, base_scale)
	add_child(root)

	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.centered = false
	sprite.texture = texture
	sprite.position = -BOX_LOCAL_PIVOT
	root.add_child(sprite)
	return root


func _sync_conveyor_visuals_position() -> void:
	if _conveyor_visuals != null and config != null:
		_conveyor_visuals.position = Vector2(
			CONVEYOR_OFFSET_X,
			CONVEYOR_BASE_OFFSET_Y + (config.conveyor_y - DEFAULT_CONVEYOR_Y)
		)


func _sync_box_transforms() -> void:
	if config == null:
		return
	var jx: float = config.judge_zone_x
	var cy: float = config.conveyor_y
	var male_pos := Vector2(jx + MALE_BOX_OFFSET_X, cy + MALE_BOX_BOTTOM_OFFSET_Y)
	var male_scale: float = MALE_BOX_SCALE * (1.0 + sin(_top_chute_bounce * PI) * 0.14)
	_apply_box_transform(_male_box_back, male_pos, male_scale)
	_apply_box_transform(_male_box_front, male_pos, male_scale)

	var female_pos := Vector2(jx, cy + FEMALE_BOX_BOTTOM_OFFSET_Y)
	var female_scale: float = FEMALE_BOX_SCALE * (1.0 + sin(_bottom_chute_bounce * PI) * 0.14)
	_apply_box_transform(_female_box_back, female_pos, female_scale)
	_apply_box_transform(_female_box_front, female_pos, female_scale)


func _apply_box_transform(box_node: Node2D, world_pos: Vector2, scale_val: float) -> void:
	if box_node == null:
		return
	box_node.position = world_pos
	box_node.scale = Vector2(scale_val, scale_val)


func _update_belt_pattern_scroll() -> void:
	if _belt_pattern_a != null:
		_belt_pattern_a.position = Vector2(_belt_scroll_px, 0.0)
	if _belt_pattern_b != null:
		_belt_pattern_b.position = Vector2(_belt_scroll_px - BELT_PATTERN_SPAN_PX, 0.0)


func start_session(p_config: GameConfig) -> void:
	config = p_config
	_clear_all_chicks()
	_spawner.reset()
	_sync_conveyor_visuals_position()
	_sync_box_transforms()

	_is_running_session = true
	_is_advancing_input = false
	_is_fever = false
	_elapsed_session_sec = 0.0
	_belt_beat_pos = 0.0
	_belt_scroll_px = 0.0
	_set_current_bpm(config.min_run_bpm)
	_last_beat_index = -1
	# 助走：最初のひよこを lead_in_beats 拍ぶん後ろに置く（BGM は小節頭から鳴らす）
	_next_spawn_beat = 1 + config.lead_in_beats
	_gate_pulse = 0.0
	_gate_flash_alpha = 0.0
	_top_chute_bounce = 0.0
	_bottom_chute_bounce = 0.0
	_bg_beat_pulse = 0.0

	_update_belt_pattern_scroll()
	_ensure_upcoming_chicks()
	_update_chick_positions()
	speed_updated.emit(_current_bpm, _heat_ratio, false)
	queue_redraw()
	if _judge_gate_layer != null:
		_judge_gate_layer.queue_redraw()


func stop_session() -> void:
	_is_running_session = false
	_is_advancing_input = false
	_set_current_bpm(config.min_run_bpm)
	queue_redraw()


func set_advancing(advancing: bool) -> void:
	_is_advancing_input = advancing and _is_running_session


func set_fever(fever: bool) -> void:
	if _is_fever != fever:
		_is_fever = fever
		queue_redraw()


func set_session_elapsed(sec: float) -> void:
	_elapsed_session_sec = sec


func apply_miss_slowdown() -> void:
	_set_current_bpm(_current_bpm - config.miss_bpm_penalty)
	_gate_flash_color = Color(1.0, 0.36, 0.45)
	_gate_flash_alpha = 0.85
	queue_redraw()


func get_belt_beat_pos() -> float:
	return _belt_beat_pos


func get_centered_chick() -> Chick:
	## 判定枠中央に到達した未仕分けひよこ（開発用オートモードの仕分け対象）
	var chick: Chick = _find_sortable_chick()
	if chick != null and chick.position.x >= config.judge_zone_x:
		return chick
	return null


func get_male_chute_target() -> Vector2:
	return Vector2(config.judge_zone_x + MALE_BOX_OFFSET_X, config.conveyor_y + MALE_CHUTE_TARGET_OFFSET_Y)


func get_female_chute_target() -> Vector2:
	return Vector2(config.judge_zone_x, config.conveyor_y + FEMALE_CHUTE_TARGET_OFFSET_Y)


func attempt_sort(chosen_sex: ChickProfile.Sex) -> Dictionary:
	## 判定枠内にいる最も右（判定中心に近い）未仕分けひよこを仕分ける
	var target_chick: Chick = _find_sortable_chick()
	if target_chick == null:
		# 空振りフィードバック（コンボは切らずに、ゲートの淡い発光＋押した方向のシュートを軽く跳ねさせる）
		_gate_flash_color = Color(0.85, 0.88, 1.0)
		_gate_flash_alpha = 0.35
		if chosen_sex == ChickProfile.Sex.MALE:
			_top_chute_bounce = EMPTY_TAP_CHUTE_BOUNCE
		else:
			_bottom_chute_bounce = EMPTY_TAP_CHUTE_BOUNCE
		queue_redraw()
		return {
			"found": false,
			"correct": false,
			"on_beat": false,
			"world_pos": Vector2(config.judge_zone_x, config.conveyor_y - 40.0),
		}

	var dist_from_center: float = absf(target_chick.position.x - config.judge_zone_x)
	var is_on_beat: bool = dist_from_center <= config.perfect_half_width
	var is_correct: bool = (target_chick.profile.sex == chosen_sex)
	var chick_world_pos: Vector2 = target_chick.position

	_active_chicks.erase(target_chick)

	var chute_pos: Vector2 = get_male_chute_target() if chosen_sex == ChickProfile.Sex.MALE else get_female_chute_target()
	target_chick.launch_sorted(chute_pos, is_correct)

	if is_correct:
		if chosen_sex == ChickProfile.Sex.MALE:
			_top_chute_bounce = 1.0
			_gate_flash_color = Color(0.45, 0.88, 1.0)
		else:
			_bottom_chute_bounce = 1.0
			_gate_flash_color = Color(1.0, 0.56, 0.78)
		_gate_flash_alpha = 0.75
	else:
		apply_miss_slowdown()

	queue_redraw()
	return {
		"found": true,
		"correct": is_correct,
		"on_beat": is_on_beat,
		"world_pos": chick_world_pos,
		"chick": target_chick,
	}


func _process(delta: float) -> void:
	# 演出値の減衰
	_gate_pulse = maxf(0.0, _gate_pulse - delta * 5.0)
	_gate_flash_alpha = maxf(0.0, _gate_flash_alpha - delta * 4.0)
	_top_chute_bounce = maxf(0.0, _top_chute_bounce - delta * 4.8)
	_bottom_chute_bounce = maxf(0.0, _bottom_chute_bounce - delta * 4.8)
	_bg_beat_pulse = maxf(0.0, _bg_beat_pulse - delta * 4.5)
	_sync_box_transforms()

	if not _is_running_session:
		queue_redraw()
		if _judge_gate_layer != null:
			_judge_gate_layer.queue_redraw()
		return

	# 右キー押下中のみ加速し、離している間は速度を維持する（減速はミス時のみ）
	if _is_advancing_input:
		_set_current_bpm(_current_bpm + config.accel_bpm_per_sec * delta)

	var delta_beats: float = (_current_bpm / 60.0) * delta
	_belt_beat_pos += delta_beats
	var delta_px: float = delta_beats * config.beat_spacing_px
	_belt_scroll_px = fposmod(_belt_scroll_px + delta_px / CONVEYOR_ASSET_SCALE, BELT_PATTERN_STEP_PX)
	_update_belt_pattern_scroll()

	# 拍の頭を越えたらビート演出
	var new_beat: int = int(floor(_belt_beat_pos))
	if new_beat > _last_beat_index:
		_last_beat_index = new_beat
		_on_beat()

	_ensure_upcoming_chicks()
	_update_chick_positions()
	_check_missed_chicks()

	speed_updated.emit(_current_bpm, _heat_ratio, _is_advancing_input)
	queue_redraw()
	if _judge_gate_layer != null:
		_judge_gate_layer.queue_redraw()


func _set_current_bpm(bpm: float) -> void:
	## 最低 BPM を下回らないよう速度を設定し、演出用の加速度合い（理論最高速に対する比率）を更新する
	_current_bpm = maxf(config.min_run_bpm, bpm)
	_heat_ratio = minf(1.0, inverse_lerp(config.min_run_bpm, config.get_theoretical_max_bpm(), _current_bpm))


func _on_beat() -> void:
	_gate_pulse = 1.0
	_bg_beat_pulse = 1.0
	for chick: Chick in _active_chicks:
		chick.pulse_beat(lerpf(0.75, 1.25, _heat_ratio))


func _ensure_upcoming_chicks() -> void:
	var target_max_beat: int = int(floor(_belt_beat_pos)) + LOOKAHEAD_BEATS
	while _next_spawn_beat <= target_max_beat:
		var chick: Chick = CHICK_SCENE.instantiate() as Chick
		var profile: ChickProfile = _spawner.create_profile(_elapsed_session_sec, config)
		chick.setup(profile, _next_spawn_beat)
		chick.scale = Vector2.ONE * BELT_CHICK_SCALE
		chick.fly_finished.connect(_on_chick_fly_finished)
		_chicks_layer.add_child(chick)
		_active_chicks.append(chick)
		_next_spawn_beat += 1


func _update_chick_positions() -> void:
	var sortable: Chick = _find_sortable_chick()
	for chick: Chick in _active_chicks:
		var x_pos: float = config.judge_zone_x - (float(chick.slot_beat) - _belt_beat_pos) * config.beat_spacing_px
		chick.position = Vector2(x_pos, config.conveyor_y - CHICK_FOOT_OFFSET_Y * BELT_CHICK_SCALE)
		chick.set_in_judge_zone(chick == sortable)


func _check_missed_chicks() -> void:
	var drop_limit_x: float = config.judge_zone_x + config.judge_half_width + 24.0
	var missed: Array[Chick] = []
	for chick: Chick in _active_chicks:
		if chick.position.x > drop_limit_x:
			missed.append(chick)

	for chick: Chick in missed:
		_active_chicks.erase(chick)
		var pos: Vector2 = chick.position
		chick.launch_drop_off()
		apply_miss_slowdown()
		chick_missed.emit(chick, pos)


func _find_sortable_chick() -> Chick:
	var min_x: float = config.judge_zone_x - config.judge_half_width - 20.0
	var max_x: float = config.judge_zone_x + config.judge_half_width + 18.0
	var best_chick: Chick = null
	var best_dist: float = INF
	for chick: Chick in _active_chicks:
		if chick.position.x >= min_x and chick.position.x <= max_x:
			var dist: float = absf(chick.position.x - config.judge_zone_x)
			if dist < best_dist:
				best_dist = dist
				best_chick = chick
	return best_chick


func _clear_all_chicks() -> void:
	_active_chicks.clear()
	for child: Node in _chicks_layer.get_children():
		child.queue_free()


func _on_chick_fly_finished(chick: Chick) -> void:
	if is_instance_valid(chick):
		chick.queue_free()


func _draw() -> void:
	if config == null:
		return

	_draw_background()
	# 脚が下のシュートに重ならないよう、先に描いて後ろに回す
	_draw_conveyor_legs()


func _draw_background() -> void:
	# 画面サイズ拡張(expand)でも端が途切れないよう大きめに背景を描画
	var bg_rect := Rect2(-400.0, -300.0, VIEW_WIDTH + 800.0, VIEW_HEIGHT + 600.0)
	var base_bg: Color = Color(1.0, 0.94, 0.96) if _is_fever else Color(1.0, 0.96, 0.92)
	draw_rect(bg_rect, base_bg, true)

	# パステルストライプ壁紙（ビートでほんのり明るくなる）
	var stripe_col: Color = Color(1.0, 0.86, 0.93, 0.45 + _bg_beat_pulse * 0.15) if _is_fever else Color(0.99, 0.91, 0.86, 0.55)
	var stripe_w: float = 56.0
	var x: float = -360.0
	while x < VIEW_WIDTH + 400.0:
		draw_rect(Rect2(x, -300.0, stripe_w * 0.5, VIEW_HEIGHT + 600.0), stripe_col, true)
		x += stripe_w

	# フィーバー時の背景イコライザー風パステルバー＆星
	if _is_fever:
		var bar_count: int = 16
		var bar_w: float = VIEW_WIDTH / float(bar_count)
		for i: int in range(bar_count):
			var wave: float = 0.5 + 0.5 * sin(_belt_beat_pos * 2.5 + float(i) * 0.7)
			var h: float = 40.0 + (75.0 + _bg_beat_pulse * 45.0) * wave
			var col := Color.from_hsv(fposmod(float(i) / float(bar_count) + _belt_beat_pos * 0.08, 1.0), 0.34, 1.0, 0.35)
			draw_rect(Rect2(float(i) * bar_w + 6.0, VIEW_HEIGHT - h, bar_w - 12.0, h), col, true)

	# 加速時のスピードライン（背景控えめ＆疾走感）
	if _heat_ratio > 0.25:
		var line_alpha: float = (_heat_ratio - 0.25) * 0.45
		var line_col := Color(1.0, 0.72, 0.82, line_alpha) if _is_fever else Color(0.55, 0.84, 0.82, line_alpha)
		for i: int in range(8):
			var ly: float = 90.0 + float(i) * 78.0
			var lx: float = fposmod(float(i) * 213.0 + _belt_beat_pos * 340.0, VIEW_WIDTH + 300.0) - 180.0
			draw_line(Vector2(lx, ly), Vector2(lx + 110.0 + _heat_ratio * 90.0, ly), line_col, 3.0, true)


func _draw_conveyor_legs() -> void:
	var cy: float = config.conveyor_y
	var leg_col: Color = Color(0.74, 0.66, 0.68)
	for lx: float in [150.0, 480.0, 810.0]:
		var leg_rect := Rect2(lx - 14.0, cy + BELT_HEIGHT * 0.5, 28.0, VIEW_HEIGHT - cy)
		draw_rect(leg_rect, leg_col, true)
		draw_rect(leg_rect, OUTLINE_COLOR, false, 3.5)


func _on_judge_gate_draw() -> void:
	if config == null or _judge_gate_layer == null:
		return

	var jx: float = config.judge_zone_x
	var cy: float = config.conveyor_y
	var hw: float = config.judge_half_width
	var gate_h: float = 172.0
	var gate_top: float = cy - 160.0

	# 判定エリア背景の淡いスキャン光
	var pulse_expand: float = _gate_pulse * 6.0
	var gate_rect := Rect2(jx - hw - pulse_expand * 0.5, gate_top - pulse_expand * 0.5, hw * 2.0 + pulse_expand, gate_h + pulse_expand)
	var bg_fill: Color = Color(1.0, 0.94, 0.75, 0.30 + _gate_pulse * 0.16) if _is_fever else Color(1.0, 1.0, 1.0, 0.36 + _gate_pulse * 0.14)
	_judge_gate_layer.draw_rect(gate_rect, bg_fill, true)

	# ジャスト拍（ON-BEAT）中心ライン
	var perfect_rect := Rect2(jx - config.perfect_half_width, gate_top + 6.0, config.perfect_half_width * 2.0, gate_h - 12.0)
	_judge_gate_layer.draw_rect(perfect_rect, Color(1.0, 0.86, 0.35, 0.16 + _gate_pulse * 0.18), true)
	_judge_gate_layer.draw_line(Vector2(jx, gate_top + 4.0), Vector2(jx, cy - 8.0), Color(1.0, 0.65, 0.35, 0.35), 2.5, true)

	# 判定成功／失敗フラッシュ
	if _gate_flash_alpha > 0.01:
		var fc := Color(_gate_flash_color.r, _gate_flash_color.g, _gate_flash_color.b, _gate_flash_alpha * 0.48)
		_judge_gate_layer.draw_rect(gate_rect, fc, true)

	# 四隅のポップなL字ブラケット（スキャナー枠）
	var bracket_col: Color = Color(1.0, 0.42, 0.68) if _is_fever else Color(1.0, 0.55, 0.35)
	var blen: float = 28.0
	var corners: Array[Vector2] = [
		gate_rect.position,
		Vector2(gate_rect.end.x, gate_rect.position.y),
		Vector2(gate_rect.position.x, gate_rect.end.y),
		gate_rect.end,
	]
	var dirs: Array[Vector2] = [
		Vector2(1.0, 1.0),
		Vector2(-1.0, 1.0),
		Vector2(1.0, -1.0),
		Vector2(-1.0, -1.0),
	]
	for i: int in range(4):
		var c: Vector2 = corners[i]
		var d: Vector2 = dirs[i]
		var p_h: Vector2 = c + Vector2(blen * d.x, 0.0)
		var p_v: Vector2 = c + Vector2(0.0, blen * d.y)
		_judge_gate_layer.draw_polyline(PackedVector2Array([p_h, c, p_v]), OUTLINE_COLOR, 9.0, true)
		_judge_gate_layer.draw_polyline(PackedVector2Array([p_h, c, p_v]), bracket_col, 4.8, true)
