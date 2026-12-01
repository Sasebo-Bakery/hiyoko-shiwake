class_name BestScoreStore
extends RefCounted
## 最高スコアを端末内（Web ではブラウザ内）に読み書きする
## 失敗しても警告だけにとどめ、ゲームの進行を妨げない。

const SAVE_PATH: String = "user://best_score.cfg"
const SECTION: String = "score"
const KEY: String = "best"


## 保存済みの最高スコアを返す（記録がない、または読み込めないときは 0）
static func load_score() -> int:
	if not FileAccess.file_exists(SAVE_PATH):
		return 0
	var file := ConfigFile.new()
	file.load(SAVE_PATH)
	# 読み込みの失敗や値の欠落も、整数以外の値と同じように扱う
	var value: Variant = file.get_value(SECTION, KEY, "")
	if value is int:
		return value
	push_warning("最高スコアを読み込めませんでした")
	return 0


static func save_score(score: int) -> void:
	var file := ConfigFile.new()
	file.set_value(SECTION, KEY, score)
	var error: Error = file.save(SAVE_PATH)
	if error != OK:
		push_warning("最高スコアを保存できませんでした: %s" % error_string(error))
