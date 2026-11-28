class_name ChickSpawner
extends RefCounted
## 時間経過（ウェーブ）に応じて、公平性を保証したひよこプロフィールを生成するファクトリ

var _rng: RandomNumberGenerator
var _last_sex: ChickProfile.Sex = ChickProfile.Sex.MALE
var _same_sex_streak: int = 0
var _spawn_count: int = 0


func _init() -> void:
	_rng = RandomNumberGenerator.new()
	_rng.randomize() # 乱数シードを毎回不確定に（桜井 #187）


func reset() -> void:
	_rng.randomize()
	_same_sex_streak = 0
	_spawn_count = 0


func create_profile(elapsed_sec: float, config: GameConfig) -> ChickProfile:
	var p := ChickProfile.new()
	_spawn_count += 1

	# 性別決定：最初の2匹はオス・メス両方見せて学習しやすく、以降も4連続同性を避ける
	var sex: ChickProfile.Sex
	if _spawn_count == 1:
		sex = ChickProfile.Sex.MALE
	elif _spawn_count == 2:
		sex = ChickProfile.Sex.FEMALE
	else:
		sex = ChickProfile.Sex.MALE if _rng.randf() < 0.5 else ChickProfile.Sex.FEMALE
		if sex == _last_sex and _same_sex_streak >= 3:
			sex = ChickProfile.Sex.FEMALE if sex == ChickProfile.Sex.MALE else ChickProfile.Sex.MALE

	if sex == _last_sex:
		_same_sex_streak += 1
	else:
		_last_sex = sex
		_same_sex_streak = 1
	p.sex = sex

	# ひよこイエローの微妙なかわいい色幅
	var hue_shift: float = _rng.randf_range(-0.015, 0.015)
	p.body_tint = Color.from_hsv(0.145 + hue_shift, _rng.randf_range(0.58, 0.68), 1.0)
	p.cheek_color = Color(1.0, _rng.randf_range(0.50, 0.62), _rng.randf_range(0.62, 0.74), 0.78)

	# ウェーブに応じた装飾数決定（最大2箇所まで＝必ず1特徴は視認可能）
	var hide_count: int = _roll_hide_count(elapsed_sec, config)
	if hide_count > 0:
		var slots: Array[int] = [0, 1, 2] # 0=HEAD, 1=TAIL, 2=WING
		slots.shuffle()
		for i: int in range(mini(hide_count, 2)):
			match slots[i]:
				0:
					var head_choices: Array[ChickProfile.HeadAccessory] = [
						ChickProfile.HeadAccessory.STRAWBERRY_BERET,
						ChickProfile.HeadAccessory.MINI_CROWN,
						ChickProfile.HeadAccessory.RIBBON_HEADBAND,
					]
					p.head_accessory = head_choices[_rng.randi_range(0, head_choices.size() - 1)]
				1:
					var tail_choices: Array[ChickProfile.TailAccessory] = [
						ChickProfile.TailAccessory.FRILL_PANTS,
						ChickProfile.TailAccessory.POLKA_BOW,
					]
					p.tail_accessory = tail_choices[_rng.randi_range(0, tail_choices.size() - 1)]
				2:
					var wing_choices: Array[ChickProfile.WingAccessory] = [
						ChickProfile.WingAccessory.FRILL_CAPE,
						ChickProfile.WingAccessory.CANDY_POUCH,
					]
					p.wing_accessory = wing_choices[_rng.randi_range(0, wing_choices.size() - 1)]

	assert(p.is_fair(), "Generated ChickProfile must leave at least 1 trait visible.")
	return p


func _roll_hide_count(elapsed_sec: float, config: GameConfig) -> int:
	if config.max_accessories <= 0:
		return 0

	var rolled: int = 0
	# 序盤（0〜15秒）は装飾なしで自然に特徴を覚えられる導入（桜井 #017 / #085）
	if elapsed_sec < config.wave_intro_end_sec:
		rolled = 0
	# 中盤（15〜45秒）：装飾0〜1個が中心、後半からたまに2個
	elif elapsed_sec < config.wave_mid_end_sec:
		var progress: float = (elapsed_sec - config.wave_intro_end_sec) / maxf(1.0, config.wave_mid_end_sec - config.wave_intro_end_sec)
		var r: float = _rng.randf()
		if r < lerpf(0.45, 0.15, progress):
			rolled = 0
		elif r < lerpf(0.95, 0.80, progress):
			rolled = 1
		else:
			rolled = 2
	# クライマックス（72秒〜）：ほぼ常に1〜2個でスリルMAX
	elif elapsed_sec >= config.wave_climax_start_sec:
		rolled = 2 if _rng.randf() < 0.72 else 1
	# 本格フェーズ（45〜72秒）：1個と2個がバランスよく混ざる
	else:
		var r2: float = _rng.randf()
		if r2 < 0.10:
			rolled = 0
		elif r2 < 0.55:
			rolled = 1
		else:
			rolled = 2

	return mini(rolled, config.max_accessories)
