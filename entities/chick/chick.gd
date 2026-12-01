class_name Chick
extends Node2D
## 1匹のひよこを表現する自己完結エンティティ
## スプライトレイヤーで性別特徴（頭・尻尾・羽）と装飾を組み立て、
## ビート連動の揺れ、1フレーム反応のスクワッシュ＆ストレッチ、仕分け飛行を担当する。

signal fly_finished(chick: Chick)

enum State {
	ON_BELT,
	FLYING_CORRECT,
	FLYING_WRONG,
	DROPPING,
	PREVIEW,
}

## 256x256 スプライトを既存のベルトサイズ（胴体幅約92px）に合わせるスケール
const SPRITE_SCALE: float = 0.42
## 256x256 キャンバスの胴体中心(x=144)を原点に、底面(y=250)を接地位置(y=46)に合わせるオフセット
const SPRITE_DRAW_OFFSET: Vector2 = Vector2(-60.5, -59.0)
## ぷにっと変形の重心（足元寄り）
const PIVOT_OFFSET: Vector2 = Vector2(0.0, 38.0)
## ヒットストップ中の横揺れ幅（ピクセル）
const HOLD_SHAKE_PX: float = 4.0

const TEX_BODY: Texture2D = preload("res://assets/sprites/chick/body.png")
const TEX_MALE_HEAD: Texture2D = preload("res://assets/sprites/chick/male_head.png")
const TEX_FEMALE_HEAD: Texture2D = preload("res://assets/sprites/chick/female_head.png")
const TEX_MALE_TAIL: Texture2D = preload("res://assets/sprites/chick/male_tail.png")
const TEX_FEMALE_TAIL: Texture2D = preload("res://assets/sprites/chick/female_tail.png")
const TEX_MALE_WING: Texture2D = preload("res://assets/sprites/chick/male_wing.png")
const TEX_FEMALE_WING: Texture2D = preload("res://assets/sprites/chick/female_wing.png")

const HEAD_ACCESSORY_TEXTURES: Dictionary = {
	ChickProfile.HeadAccessory.CAT_EARS: preload("res://assets/sprites/chick/acc_head_1.png"),
	ChickProfile.HeadAccessory.BERET: preload("res://assets/sprites/chick/acc_head_2.png"),
}
const TAIL_ACCESSORY_TEXTURES: Dictionary = {
	ChickProfile.TailAccessory.ROUND_COVER: preload("res://assets/sprites/chick/acc_tail_1.png"),
	ChickProfile.TailAccessory.FAN_COVER: preload("res://assets/sprites/chick/acc_tail_2.png"),
}
const WING_ACCESSORY_TEXTURES: Dictionary = {
	ChickProfile.WingAccessory.MUSCLE_ARM: preload("res://assets/sprites/chick/acc_wing_1.png"),
	ChickProfile.WingAccessory.BRIEFCASE: preload("res://assets/sprites/chick/acc_wing_2.png"),
}

var profile: ChickProfile
var slot_beat: int = 0
var state: State = State.ON_BELT

var _visual_root: Node2D
var _body_sprite: Sprite2D
var _head_sprite: Sprite2D
var _tail_sprite: Sprite2D
var _wing_sprite: Sprite2D
var _head_acc_sprite: Sprite2D
var _tail_acc_sprite: Sprite2D
var _wing_acc_sprite: Sprite2D

var _visual_scale: Vector2 = Vector2.ONE
var _visual_offset: Vector2 = Vector2.ZERO
var _visual_rotation: float = 0.0
var _beat_bob_phase: float = 0.0
var _highlight_amount: float = 0.0
var _fly_elapsed: float = 0.0
var _fly_duration: float = 0.34
var _fly_start_pos: Vector2 = Vector2.ZERO
var _fly_control_pos: Vector2 = Vector2.ZERO
var _fly_target_pos: Vector2 = Vector2.ZERO
var _fly_is_upward: bool = false
var _spin_speed: float = 0.0
var _drop_velocity: Vector2 = Vector2.ZERO
var _shake_timer: float = 0.0
var _hold_timer: float = 0.0


func _ready() -> void:
	_ensure_sprite_layers()
	# シーン単体(F6)実行でもクラッシュしないフォールバック
	if profile == null:
		profile = ChickProfile.new()
		state = State.PREVIEW
	_refresh_sprites()
	_apply_visual_transform()
	queue_redraw()


func setup(p_profile: ChickProfile, p_slot_beat: int) -> void:
	profile = p_profile
	slot_beat = p_slot_beat
	state = State.ON_BELT
	_reset_visual_state()
	_refresh_sprites()
	_apply_visual_transform()
	queue_redraw()


func set_preview_profile(p_profile: ChickProfile) -> void:
	profile = p_profile
	state = State.PREVIEW
	_reset_visual_state()
	_refresh_sprites()
	_apply_visual_transform()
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
	_apply_visual_transform()


func launch_sorted(target_world_pos: Vector2, is_correct: bool) -> void:
	_fly_start_pos = position
	_fly_target_pos = target_world_pos
	_fly_is_upward = target_world_pos.y < position.y
	_fly_elapsed = 0.0
	_highlight_amount = 0.0

	var arc_x: float = 22.0 if is_correct else 38.0
	if _fly_is_upward:
		# 奥の箱へは箱の上空まで高くジャンプしてから上から落とす
		_fly_control_pos = Vector2((_fly_start_pos.x + _fly_target_pos.x) * 0.5 + arc_x, _fly_target_pos.y - 220.0)
	else:
		_fly_control_pos = Vector2((_fly_start_pos.x + _fly_target_pos.x) * 0.5 + arc_x, _fly_start_pos.y - 110.0)

	if is_correct:
		state = State.FLYING_CORRECT
		_fly_duration = 0.34
		# 1フレーム目で大きく縦に伸びて飛び出す（桜井・構えの瞬発力）
		_visual_scale = Vector2(0.74, 1.34)
		_spin_speed = -7.5 if _fly_is_upward else 7.5
	else:
		state = State.FLYING_WRONG
		_fly_duration = 0.44
		# ダメージ1フレーム目の極端な潰れポーズ＋振動
		_visual_scale = Vector2(1.38, 0.66)
		_spin_speed = 13.0
		_shake_timer = 0.14
	z_index = 10 if _fly_is_upward else 0
	_apply_visual_transform()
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
	_apply_visual_transform()
	queue_redraw()


func _process(delta: float) -> void:
	var needs_transform_update: bool = false

	match state:
		State.ON_BELT, State.PREVIEW:
			if _visual_scale.distance_to(Vector2.ONE) > 0.004 or _beat_bob_phase > 0.004:
				_visual_scale = _visual_scale.lerp(Vector2.ONE, minf(1.0, delta * 14.0))
				_beat_bob_phase = maxf(0.0, _beat_bob_phase - delta * 4.5)
				_visual_offset = Vector2(0.0, -sin(_beat_bob_phase * PI) * 7.0)
				_visual_rotation = sin(_beat_bob_phase * TAU) * 0.04
				needs_transform_update = true
		State.FLYING_CORRECT, State.FLYING_WRONG when _hold_timer > 0.0:
			_hold_timer = maxf(0.0, _hold_timer - delta)
			_visual_offset = Vector2(randf_range(-HOLD_SHAKE_PX, HOLD_SHAKE_PX), 0.0) if _hold_timer > 0.0 else Vector2.ZERO
			needs_transform_update = true
		State.FLYING_CORRECT, State.FLYING_WRONG:
			_fly_elapsed += delta
			var t: float = clampf(_fly_elapsed / _fly_duration, 0.0, 1.0)
			var bt: float = pow(t, 0.92)
			var omt: float = 1.0 - bt
			position = (omt * omt) * _fly_start_pos + (2.0 * omt * bt) * _fly_control_pos + (bt * bt) * _fly_target_pos
			if _fly_is_upward:
				# 上昇中はコンベアー・箱より手前(z=20)、箱の上空を越えて落ちるときに箱の内側(z=2)へ入る
				z_index = 10 if bt < 0.62 else -8
			_visual_rotation += _spin_speed * delta
			# 箱に入るまでに十分小さくして、回転しても箱の底や側面を貫通しないようにする
			var target_fly_scale: float = 0.28 if _fly_is_upward else 0.38
			_visual_scale = _visual_scale.lerp(Vector2(target_fly_scale, target_fly_scale), minf(1.0, delta * 11.0))
			modulate.a = clampf((1.0 - t) / 0.14, 0.0, 1.0) if t > 0.86 else 1.0
			if _shake_timer > 0.0:
				_shake_timer = maxf(0.0, _shake_timer - delta)
				_visual_offset = Vector2(randf_range(-6.0, 6.0), randf_range(-4.0, 4.0))
			else:
				_visual_offset = Vector2.ZERO
			needs_transform_update = true
			if t >= 1.0:
				fly_finished.emit(self)
		State.DROPPING:
			_fly_elapsed += delta
			_drop_velocity.y += 1250.0 * delta
			position += _drop_velocity * delta
			_visual_rotation += _spin_speed * delta
			_visual_scale = _visual_scale.lerp(Vector2(0.85, 0.85), minf(1.0, delta * 5.0))
			needs_transform_update = true
			if _fly_elapsed >= _fly_duration:
				fly_finished.emit(self)

	if needs_transform_update:
		_apply_visual_transform()


func _draw() -> void:
	if profile == null:
		return

	# 足元のドロップシャドウ（コンベアー上のみ）
	if state == State.ON_BELT or state == State.PREVIEW:
		_draw_ellipse(Vector2(0.0, 46.0), Vector2(38.0, 10.0), Color(0.25, 0.16, 0.22, 0.22))

	# 判定枠内ハイライトオーラ
	if _highlight_amount > 0.05 and state == State.ON_BELT:
		_draw_ellipse(Vector2(0.0, 4.0), Vector2(62.0, 56.0), Color(1.0, 1.0, 1.0, 0.32 * _highlight_amount))


func _ensure_sprite_layers() -> void:
	if _visual_root != null:
		return

	_visual_root = Node2D.new()
	_visual_root.name = "VisualRoot"
	_visual_root.position = PIVOT_OFFSET
	add_child(_visual_root)

	# 追加した順に手前へ重なる。z_index を使うと、パーツだけが UI の暗幕などを突き抜けて手前に出る
	_body_sprite = _create_part_sprite("Body")
	_body_sprite.texture = TEX_BODY
	_tail_sprite = _create_part_sprite("TailTrait")
	_head_sprite = _create_part_sprite("HeadTrait")
	_wing_sprite = _create_part_sprite("WingTrait")
	_tail_acc_sprite = _create_part_sprite("TailAccessory")
	_wing_acc_sprite = _create_part_sprite("WingAccessory")
	_head_acc_sprite = _create_part_sprite("HeadAccessory")


func _create_part_sprite(node_name: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.position = SPRITE_DRAW_OFFSET - PIVOT_OFFSET
	sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
	_visual_root.add_child(sprite)
	return sprite


func _refresh_sprites() -> void:
	_ensure_sprite_layers()
	if profile == null:
		return

	var is_male: bool = (profile.sex == ChickProfile.Sex.MALE)

	# 頭（オス・メスともに Body より前に表示）
	var head_acc_tex: Texture2D = HEAD_ACCESSORY_TEXTURES.get(profile.head_accessory, null) as Texture2D
	if head_acc_tex != null:
		_head_sprite.visible = false
		_head_acc_sprite.texture = head_acc_tex
		_head_acc_sprite.visible = true
	else:
		_head_acc_sprite.visible = false
		_head_sprite.texture = TEX_MALE_HEAD if is_male else TEX_FEMALE_HEAD
		_head_sprite.visible = true

	# 尻尾
	var tail_acc_tex: Texture2D = TAIL_ACCESSORY_TEXTURES.get(profile.tail_accessory, null) as Texture2D
	if tail_acc_tex != null:
		_tail_sprite.visible = false
		_tail_acc_sprite.texture = tail_acc_tex
		_tail_acc_sprite.visible = true
	else:
		_tail_acc_sprite.visible = false
		_tail_sprite.texture = TEX_MALE_TAIL if is_male else TEX_FEMALE_TAIL
		_tail_sprite.visible = true

	# 羽
	var wing_acc_tex: Texture2D = WING_ACCESSORY_TEXTURES.get(profile.wing_accessory, null) as Texture2D
	if wing_acc_tex != null:
		_wing_sprite.visible = false
		_wing_acc_sprite.texture = wing_acc_tex
		_wing_acc_sprite.visible = true
	else:
		_wing_acc_sprite.visible = false
		_wing_sprite.texture = TEX_MALE_WING if is_male else TEX_FEMALE_WING
		_wing_sprite.visible = true


func _reset_visual_state() -> void:
	_visual_scale = Vector2.ONE
	_visual_offset = Vector2.ZERO
	_visual_rotation = 0.0
	_beat_bob_phase = 0.0
	_highlight_amount = 0.0


func _apply_visual_transform() -> void:
	if _visual_root == null:
		return
	_visual_root.position = PIVOT_OFFSET + _visual_offset
	_visual_root.rotation = _visual_rotation
	_visual_root.scale = _visual_scale


func _draw_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var segments: int = 24
	var pts := PackedVector2Array()
	pts.resize(segments)
	for i: int in range(segments):
		var angle: float = TAU * float(i) / float(segments)
		pts[i] = center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y)
	draw_colored_polygon(pts, color)
