class_name ConveyorSystem
extends Node2D
## ベルトコンベアー・判定枠・上下シュート・ひよこ隊列を一元管理するシステム
## ビート座標系（belt_beat_pos）でひよこ配置とBGMシーケンサーを完全同期させる。

signal beat_step_reached(global_step: int, heat_ratio: float, current_bpm: float)
signal downbeat_reached(beat_index: int)
signal chick_missed(chick: Chick, world_pos: Vector2)
signal speed_updated(current_bpm: float, heat_ratio: float, is_advancing: bool)

const CHICK_SCENE: PackedScene = preload("res://entities/chick/chick.tscn")
const OUTLINE_COLOR: Color = Color(0.29, 0.18, 0.23)
const VIEW_WIDTH: float = 1280.0
const VIEW_HEIGHT: float = 720.0
const LOOKAHEAD_BEATS: int = 6

@export var config: GameConfig

var _spawner: ChickSpawner
var _chicks_layer: Node2D
var _active_chicks: Array[Chick] = []
var _is_running_session: bool = false
var _is_advancing_input: bool = false
var _is_fever: bool = false
var _elapsed_session_sec: float = 0.0

var _belt_beat_pos: float = 0.0
var _heat_ratio: float = 0.0
var _drive_factor: float = 0.0
var _current_bpm: float = 0.0
var _last_step_index: int = -1
var _next_spawn_beat: int = 1

# ビジュアル演出用アニメーション値
var _belt_scroll_px: float = 0.0
var _gear_angle: float = 0.0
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
	_chicks_layer = Node2D.new()
	_chicks_layer.name = "ChicksLayer"
	_chicks_layer.z_index = 10
	add_child(_chicks_layer)
	queue_redraw()


func start_session(p_config: GameConfig) -> void:
	config = p_config
	_clear_all_chicks()
	_spawner.reset()

	_is_running_session = true
	_is_advancing_input = false
	_is_fever = false
	_elapsed_session_sec = 0.0
	_belt_beat_pos = 0.0
	_heat_ratio = 0.0
	_drive_factor = 0.0
	_current_bpm = 0.0
	_last_step_index = -1
	_next_spawn_beat = 1
	_gate_pulse = 0.0
	_gate_flash_alpha = 0.0
	_top_chute_bounce = 0.0
	_bottom_chute_bounce = 0.0
	_bg_beat_pulse = 0.0

	_ensure_upcoming_chicks()
	_update_chick_positions()
	speed_updated.emit(0.0, 0.0, false)
	queue_redraw()


func stop_session() -> void:
	_is_running_session = false
	_is_advancing_input = false
	_drive_factor = 0.0
	_current_bpm = 0.0
	speed_updated.emit(0.0, _heat_ratio, false)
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
	_heat_ratio = maxf(0.0, _heat_ratio - config.miss_heat_penalty)
	_drive_factor = minf(_drive_factor, 0.35)
	_gate_flash_color = Color(1.0, 0.36, 0.45)
	_gate_flash_alpha = 0.85
	queue_redraw()


func boost_to_max_speed() -> void:
	## プロト検証用：加速ゲージを一気にMAX（最高BPM）へ引き上げる
	_heat_ratio = 1.0
	_gate_flash_color = Color(1.0, 0.82, 0.28)
	_gate_flash_alpha = 0.65
	speed_updated.emit(config.max_run_bpm * _drive_factor, _heat_ratio, _is_advancing_input)
	queue_redraw()


func get_current_bpm() -> float:
	return _current_bpm


func get_heat_ratio() -> float:
	return _heat_ratio


func is_belt_moving() -> bool:
	return _current_bpm > 8.0


func get_male_chute_target() -> Vector2:
	return Vector2(config.judge_zone_x, config.conveyor_y - 235.0)


func get_female_chute_target() -> Vector2:
	return Vector2(config.judge_zone_x, config.conveyor_y + 215.0)


func attempt_sort(chosen_sex: ChickProfile.Sex) -> Dictionary:
	## 判定枠内にいる最も右（判定中心に近い）未仕分けひよこを仕分ける
	var target_chick: Chick = _find_sortable_chick()
	if target_chick == null:
		# 空振りフィードバック（コンボは切らずにゲートだけぷるっと反応）
		_gate_flash_color = Color(0.85, 0.88, 1.0)
		_gate_flash_alpha = 0.35
		queue_redraw()
		return {
			"found": false,
			"correct": false,
			"on_beat": false,
			"world_pos": Vector2(config.judge_zone_x, config.conveyor_y - 40.0),
			"sex": chosen_sex,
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
		"sex": target_chick.profile.sex,
	}


func _process(delta: float) -> void:
	# 演出値の減衰
	_gate_pulse = maxf(0.0, _gate_pulse - delta * 5.0)
	_gate_flash_alpha = maxf(0.0, _gate_flash_alpha - delta * 4.0)
	_top_chute_bounce = maxf(0.0, _top_chute_bounce - delta * 4.8)
	_bottom_chute_bounce = maxf(0.0, _bottom_chute_bounce - delta * 4.8)
	_bg_beat_pulse = maxf(0.0, _bg_beat_pulse - delta * 4.5)

	if not _is_running_session:
		queue_redraw()
		return

	# コンベアー加速・停止の計算
	if _is_advancing_input:
		_heat_ratio = minf(1.0, _heat_ratio + config.accel_ratio_per_sec * delta)
		_drive_factor = minf(1.0, _drive_factor + 7.8 * delta)
	else:
		_heat_ratio = maxf(0.0, _heat_ratio - config.idle_heat_decay_per_sec * delta)
		_drive_factor = maxf(0.0, _drive_factor - config.stop_brake_rate * delta)

	var target_bpm: float = lerpf(config.min_run_bpm, config.max_run_bpm, _heat_ratio)
	_current_bpm = target_bpm * _drive_factor

	if _current_bpm > 0.1:
		var delta_beats: float = (_current_bpm / 60.0) * delta
		_belt_beat_pos += delta_beats
		var delta_px: float = delta_beats * config.beat_spacing_px
		_belt_scroll_px = fposmod(_belt_scroll_px + delta_px, 64.0)
		_gear_angle += delta_px * 0.028

		# 16分音符（0.25拍）ごとのステップ発火
		var new_step: int = int(floor(_belt_beat_pos * 4.0))
		if new_step > _last_step_index:
			for step: int in range(_last_step_index + 1, new_step + 1):
				beat_step_reached.emit(step, _heat_ratio, _current_bpm)
				if step % 4 == 0:
					_on_downbeat(step / 4)
			_last_step_index = new_step

	_ensure_upcoming_chicks()
	_update_chick_positions()
	_check_missed_chicks()

	speed_updated.emit(_current_bpm, _heat_ratio, _is_advancing_input)
	queue_redraw()


func _on_downbeat(beat_index: int) -> void:
	_gate_pulse = 1.0
	_bg_beat_pulse = 1.0
	for chick: Chick in _active_chicks:
		chick.pulse_beat(lerpf(0.75, 1.25, _heat_ratio))
	downbeat_reached.emit(beat_index)


func _ensure_upcoming_chicks() -> void:
	var target_max_beat: int = int(floor(_belt_beat_pos)) + LOOKAHEAD_BEATS
	while _next_spawn_beat <= target_max_beat:
		var chick: Chick = CHICK_SCENE.instantiate() as Chick
		var profile: ChickProfile = _spawner.create_profile(_elapsed_session_sec, config)
		chick.setup(profile, _next_spawn_beat)
		chick.fly_finished.connect(_on_chick_fly_finished)
		_chicks_layer.add_child(chick)
		_active_chicks.append(chick)
		_next_spawn_beat += 1


func _update_chick_positions() -> void:
	var sortable: Chick = _find_sortable_chick()
	for chick: Chick in _active_chicks:
		var x_pos: float = config.judge_zone_x - (float(chick.slot_beat) - _belt_beat_pos) * config.beat_spacing_px
		chick.position = Vector2(x_pos, config.conveyor_y - 46.0)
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
	_draw_chutes()
	_draw_conveyor_belt()
	_draw_judge_gate()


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
	if _heat_ratio > 0.25 and _drive_factor > 0.2:
		var line_alpha: float = (_heat_ratio - 0.25) * 0.45 * _drive_factor
		var line_col := Color(1.0, 0.72, 0.82, line_alpha) if _is_fever else Color(0.55, 0.84, 0.82, line_alpha)
		for i: int in range(8):
			var ly: float = 90.0 + float(i) * 78.0
			var lx: float = fposmod(float(i) * 213.0 + _belt_beat_pos * 340.0, VIEW_WIDTH + 300.0) - 180.0
			draw_line(Vector2(lx, ly), Vector2(lx + 110.0 + _heat_ratio * 90.0, ly), line_col, 3.0, true)


func _draw_chutes() -> void:
	var jx: float = config.judge_zone_x
	var cy: float = config.conveyor_y

	# 上：オス仕分けシュート（スカイブルー系）
	var top_scale: float = 1.0 + sin(_top_chute_bounce * PI) * 0.14
	var top_center := Vector2(jx, cy - 235.0)
	_draw_chute_box(top_center, Vector2(210.0, 88.0) * top_scale, Color(0.62, 0.88, 1.0), Color(0.32, 0.68, 0.92), true)

	# 下：メス仕分けシュート（ストロベリーピンク系）
	var bot_scale: float = 1.0 + sin(_bottom_chute_bounce * PI) * 0.14
	var bot_center := Vector2(jx, cy + 215.0)
	_draw_chute_box(bot_center, Vector2(210.0, 88.0) * bot_scale, Color(1.0, 0.74, 0.85), Color(0.95, 0.44, 0.66), false)

	# ゲートから上下シュートへの可愛い点線ガイド矢印
	var up_arrow_col := Color(0.32, 0.68, 0.92, 0.45 + _top_chute_bounce * 0.45)
	var down_arrow_col := Color(0.95, 0.44, 0.66, 0.45 + _bottom_chute_bounce * 0.45)
	_draw_chevron_arrow(Vector2(jx, cy - 148.0), -1.0, up_arrow_col)
	_draw_chevron_arrow(Vector2(jx, cy + 124.0), 1.0, down_arrow_col)


func _draw_chute_box(center: Vector2, size: Vector2, fill_col: Color, accent_col: Color, is_top: bool) -> void:
	var rect := Rect2(center - size * 0.5, size)
	# 本体
	draw_rect(rect, fill_col, true)
	draw_rect(rect, OUTLINE_COLOR, false, 4.0)
	# 差し込み口リム
	var rim_h: float = 18.0
	var rim_y: float = rect.end.y - rim_h if is_top else rect.position.y
	var rim_rect := Rect2(rect.position.x - 10.0, rim_y, rect.size.x + 20.0, rim_h)
	draw_rect(rim_rect, accent_col, true)
	draw_rect(rim_rect, OUTLINE_COLOR, false, 3.5)


func _draw_chevron_arrow(pos: Vector2, dir_y: float, col: Color) -> void:
	var pts := PackedVector2Array([
		pos + Vector2(-22.0, -8.0 * dir_y),
		pos + Vector2(0.0, 12.0 * dir_y),
		pos + Vector2(22.0, -8.0 * dir_y),
	])
	draw_polyline(pts, col, 6.0, true)


func _draw_conveyor_belt() -> void:
	var cy: float = config.conveyor_y
	var belt_left: float = -40.0
	var belt_right: float = config.judge_zone_x + config.judge_half_width + 58.0
	var belt_w: float = belt_right - belt_left
	var belt_h: float = 54.0

	# コンベアー脚（背景の工場フレーム）
	var leg_col: Color = Color(0.74, 0.66, 0.68)
	for lx: float in [150.0, 480.0, 810.0]:
		var leg_rect := Rect2(lx - 14.0, cy + belt_h * 0.5, 28.0, VIEW_HEIGHT - cy)
		draw_rect(leg_rect, leg_col, true)
		draw_rect(leg_rect, OUTLINE_COLOR, false, 3.5)

	# ベルト上面（ひよこが乗るラインを強調：桜井・判定のある床を強調）
	var top_strip := Rect2(belt_left, cy - 6.0, belt_w, 16.0)
	draw_rect(top_strip, Color(0.99, 0.80, 0.87) if _is_fever else Color(0.55, 0.86, 0.82), true)

	# 動くキャンディ縞模様
	var stripe_col: Color = Color(1.0, 0.62, 0.78) if _is_fever else Color(0.38, 0.73, 0.70)
	var sx: float = belt_left - 64.0 + _belt_scroll_px
	while sx < belt_right:
		var clip_left: float = maxf(sx, belt_left)
		var clip_right: float = minf(sx + 26.0, belt_right)
		if clip_right > clip_left:
			draw_rect(Rect2(clip_left, cy - 6.0, clip_right - clip_left, 16.0), stripe_col, true)
		sx += 64.0

	# ベルト本体フレーム
	var frame_rect := Rect2(belt_left, cy + 10.0, belt_w, belt_h - 10.0)
	draw_rect(frame_rect, Color(0.98, 0.96, 0.92), true)
	draw_rect(Rect2(belt_left, cy - 6.0, belt_w, belt_h + 6.0), OUTLINE_COLOR, false, 4.0)
	draw_line(Vector2(belt_left, cy + 10.0), Vector2(belt_right, cy + 10.0), OUTLINE_COLOR, 3.0)

	# 回転するローラーギア
	var gear_y: float = cy + 32.0
	var gx: float = 55.0
	while gx < belt_right - 15.0:
		_draw_roller_gear(Vector2(gx, gear_y), 16.0)
		gx += 118.0
	_draw_roller_gear(Vector2(belt_right - 8.0, gear_y), 19.0)


func _draw_roller_gear(center: Vector2, radius: float) -> void:
	draw_circle(center, radius, Color(1.0, 0.85, 0.45))
	draw_arc(center, radius, 0.0, TAU, 20, OUTLINE_COLOR, 3.0, true)
	for i: int in range(4):
		var a: float = _gear_angle + float(i) * (PI * 0.5)
		var p1: Vector2 = center + Vector2(cos(a), sin(a)) * (radius * 0.75)
		var p2: Vector2 = center - Vector2(cos(a), sin(a)) * (radius * 0.75)
		draw_line(p1, p2, OUTLINE_COLOR, 2.4, true)
	draw_circle(center, 5.0, Color.WHITE)
	draw_arc(center, 5.0, 0.0, TAU, 12, OUTLINE_COLOR, 2.2, true)


func _draw_judge_gate() -> void:
	var jx: float = config.judge_zone_x
	var cy: float = config.conveyor_y
	var hw: float = config.judge_half_width
	var gate_h: float = 154.0
	var gate_top: float = cy - gate_h + 6.0

	# 判定エリア背景の淡いスキャン光
	var pulse_expand: float = _gate_pulse * 6.0
	var gate_rect := Rect2(jx - hw - pulse_expand * 0.5, gate_top - pulse_expand * 0.5, hw * 2.0 + pulse_expand, gate_h + pulse_expand)
	var bg_fill: Color = Color(1.0, 0.94, 0.75, 0.30 + _gate_pulse * 0.16) if _is_fever else Color(1.0, 1.0, 1.0, 0.36 + _gate_pulse * 0.14)
	draw_rect(gate_rect, bg_fill, true)

	# ジャスト拍（ON-BEAT）中心ライン
	var perfect_rect := Rect2(jx - config.perfect_half_width, gate_top + 6.0, config.perfect_half_width * 2.0, gate_h - 12.0)
	draw_rect(perfect_rect, Color(1.0, 0.86, 0.35, 0.16 + _gate_pulse * 0.18), true)
	draw_line(Vector2(jx, gate_top + 4.0), Vector2(jx, cy - 8.0), Color(1.0, 0.65, 0.35, 0.35), 2.5, true)

	# 判定成功／失敗フラッシュ
	if _gate_flash_alpha > 0.01:
		var fc := Color(_gate_flash_color.r, _gate_flash_color.g, _gate_flash_color.b, _gate_flash_alpha * 0.48)
		draw_rect(gate_rect, fc, true)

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
		draw_polyline(PackedVector2Array([p_h, c, p_v]), OUTLINE_COLOR, 9.0, true)
		draw_polyline(PackedVector2Array([p_h, c, p_v]), bracket_col, 4.8, true)
