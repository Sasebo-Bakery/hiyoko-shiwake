class_name SortSample
extends Control
## 装飾なしの見本ひよこの右に、仕分けキーの矢印を並べた見本
## 並び方は共通で、全体の倍率だけを場所に合わせて変える。

const CHICK_SCENE: PackedScene = preload("res://entities/chick/chick.tscn")
const KEYS: Dictionary[ChickProfile.Sex, String] = {
	ChickProfile.Sex.MALE: "↑",
	ChickProfile.Sex.FEMALE: "↓",
}
const COLORS: Dictionary[ChickProfile.Sex, Color] = {
	ChickProfile.Sex.MALE: Color(0.20, 0.56, 0.84),
	ChickProfile.Sex.FEMALE: Color(0.88, 0.30, 0.54),
}
# 以下は倍率 1 のときの値
const SAMPLE_SIZE: Vector2 = Vector2(180.0, 130.0)
const CHICK_POSITION: Vector2 = Vector2(66.0, 68.0)
const CHICK_SCALE: float = 1.1
const ARROW_POSITION: Vector2 = Vector2(124.0, 30.0)

var _chick: Chick


func _init(sex: ChickProfile.Sex, sample_scale: float = 1.0) -> void:
	custom_minimum_size = SAMPLE_SIZE * sample_scale

	var profile := ChickProfile.new()
	profile.sex = sex
	_chick = CHICK_SCENE.instantiate() as Chick
	_chick.set_preview_profile(profile)
	_chick.position = CHICK_POSITION * sample_scale
	_chick.scale = Vector2.ONE * CHICK_SCALE * sample_scale
	add_child(_chick)

	var arrow := KeyArrow.new(KEYS[sex], COLORS[sex], KeyArrow.DEFAULT_SIZE * sample_scale)
	arrow.position = ARROW_POSITION * sample_scale
	add_child(arrow)


func pulse_beat(strength: float) -> void:
	_chick.pulse_beat(strength)
