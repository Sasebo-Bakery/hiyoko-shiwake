class_name Chick
extends Node2D
## 1匹のひよこを表現する自己完結エンティティ
## 3種の特徴（トサカ・尻尾・羽模様）とkawaii装飾をコード描画し、
## ビート連動の揺れ、1フレーム反応のスクワッシュ＆ストレッチ、仕分け飛行を担当する。

signal fly_finished(chick: Chick)

enum State {
	ON_BELT,
	FLYING_CORRECT,
	FLYING_WRONG,
	DROPPING,
	PREVIEW,
}

const OUTLINE_COLOR: Color = Color(0.29, 0.18, 0.23)
const OUTLINE_WIDTH: float = 3.2
const BEAK_COLOR: Color = Color(1.0, 0.57, 0.2)
const MALE_COMB_COLOR: Color = Color(1.0, 0.31, 0.39)
const MALE_WING_TIP: Color = Color(1.0, 0.49, 0.14)
const FEMALE_WING_TIP: Color = Color(1.0, 0.98, 0.93)
const FEMALE_HEART_COLOR: Color = Color(1.0, 0.48, 0.68)
## ヒットストップ中の横揺れ幅（ピクセル）
const HOLD_SHAKE_PX: float = 4.0

var profile: ChickProfile
var slot_beat: int = 0
var state: State = State.ON_BELT

var _visual_scale: Vector2 = Vector2.ONE
var _visual_offset: Vector2 = Vector2.ZERO
var _visual_rotation: float = 0.0
var _beat_bob_phase: float = 0.0
var _highlight_amount: float = 0.0
var _fly_elapsed: float = 0.0
var _fly_duration: float = 0.34
var _fly_start_pos: Vector2 = Vector2.ZERO
var _fly_target_pos: Vector2 = Vector2.ZERO
var _fly_arc_height: float = 70.0
var _spin_speed: float = 0.0
var _drop_velocity: Vector2 = Vector2.ZERO
var _shake_timer: float = 0.0
var _hold_timer: float = 0.0


func _ready() -> void:
	# シーン単体(F6)実行でもクラッシュしないフォールバック
	if profile == null:
		profile = ChickProfile.new()
		state = State.PREVIEW
	queue_redraw()


func setup(p_profile: ChickProfile, p_slot_beat: int) -> void:
	profile = p_profile
	slot_beat = p_slot_beat
	state = State.ON_BELT
	_visual_scale = Vector2.ONE
	_visual_offset = Vector2.ZERO
	_visual_rotation = 0.0
	_highlight_amount = 0.0
	queue_redraw()


func set_preview_profile(p_profile: ChickProfile) -> void:
	profile = p_profile
	state = State.PREVIEW
	_visual_scale = Vector2.ONE
	_visual_offset = Vector2.ZERO
	_visual_rotation = 0.0
	queue_redraw()


func set_in_judge_zone(active: bool) -> void:
	var target: float = 1.0 if active else 0.0
	if not is_equal_approx(_highlight_amount, target):
		_highlight_amount = target
		queue_redraw()


func pulse_beat(strength: float = 1.0) -> void:
	if state != State.ON_BELT and state != State.PREVIEW:
		return
	# ビートに合わせて小さくぷにっと弾む
	_visual_scale = Vector2(1.0 + 0.11 * strength, 1.0 - 0.10 * strength)
	_beat_bob_phase = 1.0
	queue_redraw()


func launch_sorted(target_world_pos: Vector2, is_correct: bool) -> void:
	_fly_start_pos = position
	_fly_target_pos = target_world_pos
	_fly_elapsed = 0.0
	_highlight_amount = 0.0

	if is_correct:
		state = State.FLYING_CORRECT
		_fly_duration = 0.30
		_fly_arc_height = 65.0
		# 1フレーム目で大きく縦に伸びて飛び出す（桜井・構えの瞬発力）
		_visual_scale = Vector2(0.74, 1.34)
		_spin_speed = -7.5 if target_world_pos.y < position.y else 7.5
	else:
		state = State.FLYING_WRONG
		_fly_duration = 0.42
		_fly_arc_height = 95.0
		# ダメージ1フレーム目の極端な潰れポーズ＋振動
		_visual_scale = Vector2(1.38, 0.66)
		_spin_speed = 13.0
		_shake_timer = 0.14
	queue_redraw()


func hold_pose(duration_sec: float) -> void:
	## ヒットストップ：飛び出しポーズのまま一瞬止めて震わせる（桜井 #047 受けた側を震わせる）
	## ベルトとBGMの拍は止めない（リズム同期を崩さないため）
	_hold_timer = duration_sec


func launch_drop_off() -> void:
	state = State.DROPPING
	_fly_elapsed = 0.0
	_fly_duration = 0.55
	_highlight_amount = 0.0
	_drop_velocity = Vector2(210.0, -180.0)
	_visual_scale = Vector2(0.86, 1.22)
	_spin_speed = 11.5
	queue_redraw()


func _process(delta: float) -> void:
	var needs_redraw: bool = false

	match state:
		State.ON_BELT, State.PREVIEW:
			if _visual_scale.distance_to(Vector2.ONE) > 0.004 or _beat_bob_phase > 0.004:
				_visual_scale = _visual_scale.lerp(Vector2.ONE, minf(1.0, delta * 14.0))
				_beat_bob_phase = maxf(0.0, _beat_bob_phase - delta * 4.5)
				_visual_offset = Vector2(0.0, -sin(_beat_bob_phase * PI) * 7.0)
				_visual_rotation = sin(_beat_bob_phase * TAU) * 0.04
				needs_redraw = true
		State.FLYING_CORRECT, State.FLYING_WRONG when _hold_timer > 0.0:
			_hold_timer = maxf(0.0, _hold_timer - delta)
			_visual_offset = Vector2(randf_range(-HOLD_SHAKE_PX, HOLD_SHAKE_PX), 0.0) if _hold_timer > 0.0 else Vector2.ZERO
			needs_redraw = true
		State.FLYING_CORRECT, State.FLYING_WRONG:
			_fly_elapsed += delta
			var t: float = clampf(_fly_elapsed / _fly_duration, 0.0, 1.0)
			var ease_t: float = 1.0 - pow(1.0 - t, 2.2)
			var pos: Vector2 = _fly_start_pos.lerp(_fly_target_pos, ease_t)
			pos.x += sin(t * PI) * (_fly_arc_height * (0.45 if state == State.FLYING_CORRECT else 0.9))
			position = pos
			_visual_rotation += _spin_speed * delta
			_visual_scale = _visual_scale.lerp(Vector2(0.55, 0.55), minf(1.0, delta * 6.5))
			if _shake_timer > 0.0:
				_shake_timer = maxf(0.0, _shake_timer - delta)
				_visual_offset = Vector2(randf_range(-6.0, 6.0), randf_range(-4.0, 4.0))
			else:
				_visual_offset = Vector2.ZERO
			needs_redraw = true
			if t >= 1.0:
				fly_finished.emit(self)
		State.DROPPING:
			_fly_elapsed += delta
			_drop_velocity.y += 1250.0 * delta
			position += _drop_velocity * delta
			_visual_rotation += _spin_speed * delta
			_visual_scale = _visual_scale.lerp(Vector2(0.85, 0.85), minf(1.0, delta * 5.0))
			needs_redraw = true
			if _fly_elapsed >= _fly_duration:
				fly_finished.emit(self)

	if needs_redraw:
		queue_redraw()


func _draw() -> void:
	if profile == null:
		return

	# 足元のドロップシャドウ（コンベアー上のみ）
	if state == State.ON_BELT or state == State.PREVIEW:
		_draw_ellipse(Vector2(0.0, 46.0), Vector2(38.0, 10.0), Color(0.25, 0.16, 0.22, 0.22))

	# 判定枠内ハイライトオーラ
	if _highlight_amount > 0.05 and state == State.ON_BELT:
		_draw_ellipse(Vector2(0.0, 4.0), Vector2(62.0, 56.0), Color(1.0, 1.0, 1.0, 0.32 * _highlight_amount))

	# 重心を少し足元寄りにずらしてぷにっと変形（桜井 #253 重心をズラす）
	var pivot := Vector2(0.0, 38.0)
	draw_set_transform(pivot + _visual_offset, _visual_rotation, _visual_scale)
	var offset: Vector2 = -pivot

	# 1. 足
	_draw_feet(offset)

	# 2. 尻尾特徴 OR 尻尾装飾（体より後ろ）
	if profile.tail_accessory == ChickProfile.TailAccessory.NONE:
		_draw_tail_trait(offset)

	# 3. 胴体＆頭（まるっこいkawaiiシルエット）
	_draw_body(offset)

	# 4. 尻尾装飾（おしりをすっぽり覆うパンツ・リボン）
	if profile.tail_accessory != ChickProfile.TailAccessory.NONE:
		_draw_tail_accessory(offset)

	# 5. 頭特徴 OR 頭装飾
	if profile.head_accessory == ChickProfile.HeadAccessory.NONE:
		_draw_head_trait(offset)
	else:
		_draw_head_accessory(offset)

	# 6. くちばし・目・ほっぺ（表情）
	_draw_face(offset)

	# 7. 羽特徴 OR 羽装飾
	if profile.wing_accessory == ChickProfile.WingAccessory.NONE:
		_draw_wing_trait(offset)
	else:
		_draw_wing_accessory(offset)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_feet(o: Vector2) -> void:
	var foot_col: Color = BEAK_COLOR
	# 左足・右足
	draw_line(o + Vector2(-10.0, 34.0), o + Vector2(-12.0, 44.0), OUTLINE_COLOR, 5.5, true)
	draw_line(o + Vector2(10.0, 34.0), o + Vector2(12.0, 44.0), OUTLINE_COLOR, 5.5, true)
	draw_line(o + Vector2(-10.0, 34.0), o + Vector2(-12.0, 44.0), foot_col, 3.0, true)
	draw_line(o + Vector2(10.0, 34.0), o + Vector2(12.0, 44.0), foot_col, 3.0, true)
	_draw_outlined_ellipse(o + Vector2(-9.0, 44.0), Vector2(10.0, 4.5), foot_col)
	_draw_outlined_ellipse(o + Vector2(15.0, 44.0), Vector2(10.0, 4.5), foot_col)


func _draw_body(o: Vector2) -> void:
	var body_col: Color = profile.body_tint
	var shade_col: Color = body_col.darkened(0.08)
	var hi_col: Color = body_col.lightened(0.32)

	# 胴体（ふっくら洋梨シルエット）
	_draw_outlined_ellipse(o + Vector2(-4.0, 12.0), Vector2(39.0, 31.0), body_col)
	# お腹のやわらかい影
	_draw_ellipse(o + Vector2(-2.0, 24.0), Vector2(30.0, 14.0), shade_col)
	# 頭（胴体と自然につながる大きめ丸頭）
	_draw_outlined_ellipse(o + Vector2(8.0, -16.0), Vector2(31.0, 28.0), body_col)
	# 首の境界線を消すためのつなぎ塗り
	_draw_ellipse(o + Vector2(3.0, 2.0), Vector2(28.0, 18.0), body_col)
	# 頭のハイライト（光を描く）
	_draw_ellipse(o + Vector2(14.0, -31.0), Vector2(12.0, 6.0), hi_col)


func _draw_head_trait(o: Vector2) -> void:
	if profile.sex == ChickProfile.Sex.MALE:
		# オス：くっきり大きな赤い3山ギザギザトサカ（シルエットで一発識別）
		var comb_pts := PackedVector2Array([
			o + Vector2(-10.0, -39.0),
			o + Vector2(-14.0, -58.0),
			o + Vector2(-2.0, -49.0),
			o + Vector2(5.0, -68.0),
			o + Vector2(14.0, -50.0),
			o + Vector2(26.0, -61.0),
			o + Vector2(23.0, -40.0),
		])
		_draw_outlined_polygon(comb_pts, MALE_COMB_COLOR)
		# トサカのつやハイライト
		draw_circle(o + Vector2(5.0, -56.0), 3.0, Color(1.0, 0.72, 0.76))
	else:
		# メス：つるんと丸い頭に小さなほわっとくるんカール（トサカなし）
		var curl_pts := PackedVector2Array([
			o + Vector2(4.0, -43.0),
			o + Vector2(0.0, -52.0),
			o + Vector2(8.0, -54.0),
			o + Vector2(12.0, -48.0),
		])
		draw_polyline(curl_pts, OUTLINE_COLOR, 4.2, true)
		draw_polyline(curl_pts, profile.body_tint.lightened(0.15), 2.0, true)


func _draw_tail_trait(o: Vector2) -> void:
	if profile.sex == ChickProfile.Sex.MALE:
		# オス：ツンツン尖った3本羽の尻尾（鋭いシルエット＋オレンジ先端）
		var tail_pts := PackedVector2Array([
			o + Vector2(-34.0, 2.0),
			o + Vector2(-66.0, -14.0),
			o + Vector2(-50.0, 4.0),
			o + Vector2(-74.0, 8.0),
			o + Vector2(-52.0, 17.0),
			o + Vector2(-64.0, 28.0),
			o + Vector2(-34.0, 22.0),
		])
		_draw_outlined_polygon(tail_pts, MALE_WING_TIP)
	else:
		# メス：もふもふ丸いポンポン尻尾（やわらかいクリーム色の丸3つ）
		var puff_col: Color = FEMALE_WING_TIP
		_draw_outlined_ellipse(o + Vector2(-47.0, 2.0), Vector2(13.0, 12.0), puff_col)
		_draw_outlined_ellipse(o + Vector2(-53.0, 14.0), Vector2(13.0, 12.0), puff_col)
		_draw_outlined_ellipse(o + Vector2(-44.0, 21.0), Vector2(12.0, 11.0), puff_col)
		# 中央の線をなじませる
		_draw_ellipse(o + Vector2(-46.0, 12.0), Vector2(12.0, 11.0), puff_col)


func _draw_wing_trait(o: Vector2) -> void:
	# 羽本体
	var wing_base := PackedVector2Array([
		o + Vector2(-24.0, 4.0),
		o + Vector2(6.0, 1.0),
		o + Vector2(12.0, 18.0),
		o + Vector2(-8.0, 30.0),
		o + Vector2(-28.0, 22.0),
	])
	if profile.sex == ChickProfile.Sex.MALE:
		# オス：鮮やかなオレンジ色の羽先＋ギザギザ模様
		_draw_outlined_polygon(wing_base, profile.body_tint.darkened(0.03))
		var tip_pts := PackedVector2Array([
			o + Vector2(-24.0, 12.0),
			o + Vector2(-14.0, 16.0),
			o + Vector2(-6.0, 11.0),
			o + Vector2(2.0, 17.0),
			o + Vector2(11.0, 15.0),
			o + Vector2(9.0, 20.0),
			o + Vector2(-8.0, 29.0),
			o + Vector2(-27.0, 21.0),
		])
		_draw_outlined_polygon(tip_pts, MALE_WING_TIP)
	else:
		# メス：クリーム白の羽先＋かわいいピンクのハート模様
		_draw_outlined_polygon(wing_base, FEMALE_WING_TIP)
		_draw_mini_heart(o + Vector2(-9.0, 16.0), 7.5, FEMALE_HEART_COLOR)


func _draw_head_accessory(o: Vector2) -> void:
	match profile.head_accessory:
		ChickProfile.HeadAccessory.STRAWBERRY_BERET:
			# いちごベレー帽（トサカ領域を完全に隠す）
			_draw_outlined_ellipse(o + Vector2(6.0, -45.0), Vector2(31.0, 17.0), Color(1.0, 0.42, 0.56))
			# ヘタ（緑）
			var leaf_pts := PackedVector2Array([
				o + Vector2(-6.0, -58.0),
				o + Vector2(6.0, -64.0),
				o + Vector2(18.0, -58.0),
				o + Vector2(6.0, -52.0),
			])
			_draw_outlined_polygon(leaf_pts, Color(0.45, 0.84, 0.48))
			draw_line(o + Vector2(6.0, -60.0), o + Vector2(8.0, -68.0), OUTLINE_COLOR, 3.2, true)
			# いちごの種ドット
			draw_circle(o + Vector2(-9.0, -44.0), 2.3, Color(1.0, 0.94, 0.72))
			draw_circle(o + Vector2(4.0, -41.0), 2.3, Color(1.0, 0.94, 0.72))
			draw_circle(o + Vector2(17.0, -45.0), 2.3, Color(1.0, 0.94, 0.72))
		ChickProfile.HeadAccessory.MINI_CROWN:
			# もこもこ王冠（ベルベットクッション＋金の王冠でトサカ位置を隠す）
			_draw_outlined_ellipse(o + Vector2(7.0, -45.0), Vector2(24.0, 14.0), Color(0.95, 0.34, 0.52))
			var crown_pts := PackedVector2Array([
				o + Vector2(-17.0, -37.0),
				o + Vector2(-21.0, -63.0),
				o + Vector2(-5.0, -51.0),
				o + Vector2(7.0, -68.0),
				o + Vector2(19.0, -51.0),
				o + Vector2(33.0, -63.0),
				o + Vector2(29.0, -37.0),
			])
			_draw_outlined_polygon(crown_pts, Color(1.0, 0.84, 0.28))
			draw_circle(o + Vector2(7.0, -46.0), 4.2, Color(0.45, 0.85, 1.0))
			draw_circle(o + Vector2(-7.0, -45.0), 3.0, Color(1.0, 0.45, 0.65))
			draw_circle(o + Vector2(21.0, -45.0), 3.0, Color(1.0, 0.45, 0.65))
		ChickProfile.HeadAccessory.RIBBON_HEADBAND:
			# フリルボンネット＆ビッグリボン
			_draw_outlined_ellipse(o + Vector2(6.0, -45.0), Vector2(30.0, 15.0), Color(1.0, 0.97, 0.99))
			var bow_left := PackedVector2Array([
				o + Vector2(5.0, -52.0),
				o + Vector2(-18.0, -66.0),
				o + Vector2(-21.0, -44.0),
			])
			var bow_right := PackedVector2Array([
				o + Vector2(7.0, -52.0),
				o + Vector2(30.0, -66.0),
				o + Vector2(32.0, -44.0),
			])
			var ribbon_col: Color = Color(0.73, 0.56, 1.0)
			_draw_outlined_polygon(bow_left, ribbon_col)
			_draw_outlined_polygon(bow_right, ribbon_col)
			_draw_outlined_ellipse(o + Vector2(6.0, -52.0), Vector2(7.5, 6.5), ribbon_col.lightened(0.15))


func _draw_tail_accessory(o: Vector2) -> void:
	match profile.tail_accessory:
		ChickProfile.TailAccessory.FRILL_PANTS:
			# もこもこフリルかぼちゃパンツ（尻尾の付け根ごと隠す）
			var pants_col: Color = Color(0.60, 0.88, 0.98)
			_draw_outlined_ellipse(o + Vector2(-36.0, 13.0), Vector2(22.0, 24.0), pants_col)
			# 白いフリル縁取り
			for i: int in range(4):
				var fy: float = -4.0 + float(i) * 11.0
				_draw_outlined_ellipse(o + Vector2(-20.0, fy), Vector2(6.0, 6.0), Color(1.0, 1.0, 1.0))
		ChickProfile.TailAccessory.POLKA_BOW:
			# 大きな水玉リボン（おしりの後ろを覆う）
			var bow_col: Color = Color(1.0, 0.58, 0.78)
			var top_wing := PackedVector2Array([
				o + Vector2(-37.0, 12.0),
				o + Vector2(-64.0, -10.0),
				o + Vector2(-66.0, 14.0),
			])
			var bot_wing := PackedVector2Array([
				o + Vector2(-37.0, 14.0),
				o + Vector2(-66.0, 16.0),
				o + Vector2(-60.0, 34.0),
			])
			_draw_outlined_polygon(top_wing, bow_col)
			_draw_outlined_polygon(bot_wing, bow_col)
			_draw_outlined_ellipse(o + Vector2(-41.0, 13.0), Vector2(9.0, 9.0), bow_col.lightened(0.12))
			draw_circle(o + Vector2(-56.0, 4.0), 3.0, Color.WHITE)
			draw_circle(o + Vector2(-54.0, 23.0), 3.0, Color.WHITE)


func _draw_wing_accessory(o: Vector2) -> void:
	match profile.wing_accessory:
		ChickProfile.WingAccessory.FRILL_CAPE:
			# パステルラベンダーのフリルケープ（羽全体をすっぽり覆う）
			var cape_col: Color = Color(0.76, 0.68, 1.0)
			var cape_pts := PackedVector2Array([
				o + Vector2(-25.0, -2.0),
				o + Vector2(15.0, -2.0),
				o + Vector2(20.0, 25.0),
				o + Vector2(6.0, 31.0),
				o + Vector2(-7.0, 26.0),
				o + Vector2(-18.0, 32.0),
				o + Vector2(-31.0, 24.0),
			])
			_draw_outlined_polygon(cape_pts, cape_col)
			# ケープ留めリボン
			_draw_outlined_ellipse(o + Vector2(12.0, 2.0), Vector2(6.0, 5.0), Color(1.0, 0.54, 0.72))
		ChickProfile.WingAccessory.CANDY_POUCH:
			# ななめ掛けキャンディポシェット（羽の上に大きく乗る）
			draw_line(o + Vector2(12.0, -4.0), o + Vector2(-18.0, 14.0), OUTLINE_COLOR, 6.0, true)
			draw_line(o + Vector2(12.0, -4.0), o + Vector2(-18.0, 14.0), Color(1.0, 0.96, 0.98), 2.8, true)
			_draw_outlined_ellipse(o + Vector2(-8.0, 16.0), Vector2(20.0, 16.0), Color(0.55, 0.90, 0.76))
			# 星ボタン
			draw_circle(o + Vector2(-8.0, 16.0), 6.5, Color(1.0, 0.92, 0.42))
			draw_arc(o + Vector2(-8.0, 16.0), 6.5, 0.0, TAU, 16, OUTLINE_COLOR, 2.0, true)


func _draw_face(o: Vector2) -> void:
	# ほっぺ（チーク）
	_draw_ellipse(o + Vector2(18.0, -6.0), Vector2(8.5, 5.5), profile.cheek_color)

	# くちばし（右向き）
	var beak_pts := PackedVector2Array([
		o + Vector2(35.0, -19.0),
		o + Vector2(51.0, -13.0),
		o + Vector2(35.0, -6.0),
	])
	_draw_outlined_polygon(beak_pts, BEAK_COLOR)

	# 目（状態ごとの表情変化）
	var eye_pos: Vector2 = o + Vector2(22.0, -19.0)
	match state:
		State.FLYING_CORRECT:
			# ニコニコ「^」目
			draw_arc(eye_pos + Vector2(0.0, 3.0), 6.5, PI * 1.15, PI * 1.85, 12, OUTLINE_COLOR, 3.6, true)
		State.FLYING_WRONG, State.DROPPING:
			# びっくり「> <」目
			draw_line(eye_pos + Vector2(-5.0, -5.0), eye_pos + Vector2(4.0, 0.0), OUTLINE_COLOR, 3.4, true)
			draw_line(eye_pos + Vector2(4.0, 0.0), eye_pos + Vector2(-5.0, 5.0), OUTLINE_COLOR, 3.4, true)
		_:
			# きゅるんと丸い目＋白いハイライト2点
			draw_circle(eye_pos, 6.2, OUTLINE_COLOR)
			draw_circle(eye_pos + Vector2(2.0, -2.2), 2.3, Color.WHITE)
			draw_circle(eye_pos + Vector2(-1.8, 2.0), 1.1, Color.WHITE)


func _draw_mini_heart(center: Vector2, size: float, col: Color) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0.0, size * 0.85),
		center + Vector2(-size, -size * 0.1),
		center + Vector2(-size * 0.55, -size * 0.78),
		center + Vector2(0.0, -size * 0.25),
		center + Vector2(size * 0.55, -size * 0.78),
		center + Vector2(size, -size * 0.1),
	])
	draw_colored_polygon(pts, col)
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	draw_polyline(closed, OUTLINE_COLOR, 2.0, true)


func _draw_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var pts := _make_ellipse_points(center, radii, 24)
	draw_colored_polygon(pts, color)


func _draw_outlined_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var pts := _make_ellipse_points(center, radii, 24)
	draw_colored_polygon(pts, color)
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	draw_polyline(closed, OUTLINE_COLOR, OUTLINE_WIDTH, true)


func _draw_outlined_polygon(pts: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(pts, color)
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	draw_polyline(closed, OUTLINE_COLOR, OUTLINE_WIDTH, true)


func _make_ellipse_points(center: Vector2, radii: Vector2, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(segments)
	for i: int in range(segments):
		var angle: float = TAU * float(i) / float(segments)
		pts[i] = center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y)
	return pts
