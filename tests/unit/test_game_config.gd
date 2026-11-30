extends "res://tests/unit/test_case.gd"


func _execute() -> void:
	_test_preset("res://data/default_game_config.tres", false)
	_test_preset("res://data/easy_game_config.tres", true)
	_test_easy_speed_change_is_half()


func _test_easy_speed_change_is_half() -> void:
	var normal := ResourceLoader.load("res://data/default_game_config.tres") as GameConfig
	var easy := ResourceLoader.load("res://data/easy_game_config.tres") as GameConfig
	if normal == null or easy == null:
		return
	expect(is_equal_approx(easy.get_accel_bpm_per_sec(), normal.get_accel_bpm_per_sec() * 0.5), "easy accel must be half of normal")
	expect(is_equal_approx(easy.get_miss_bpm_penalty(), normal.get_miss_bpm_penalty() * 0.5), "easy miss penalty must be half of normal")


func _test_preset(path: String, expect_no_accessories: bool) -> void:
	var res: Resource = ResourceLoader.load(path)
	expect(res != null, "Failed to load resource: %s" % path)
	var cfg := res as GameConfig
	expect(cfg != null, "Resource is not GameConfig: %s" % path)
	if cfg == null:
		return

	expect(cfg.game_duration_sec > 0.0, "%s: game_duration_sec must be > 0" % cfg.mode_label)
	expect(cfg.min_run_bpm > 0.0, "%s: min_run_bpm must be > 0" % cfg.mode_label)
	expect(cfg.get_accel_bpm_per_sec() > 0.0, "%s: accel must be > 0" % cfg.mode_label)
	expect(cfg.get_miss_bpm_penalty() >= 0.0, "%s: miss penalty must be >= 0" % cfg.mode_label)
	expect(cfg.get_theoretical_max_bpm() > cfg.min_run_bpm, "%s: theoretical max bpm must be > min_run_bpm" % cfg.mode_label)
	var thresholds: Array[int] = cfg.get_rank_thresholds()
	for i: int in range(1, thresholds.size()):
		expect(thresholds[i - 1] > thresholds[i], "%s: rank thresholds must be strictly descending" % cfg.mode_label)
	expect(cfg.get_rank_index(thresholds[0]) == 0, "%s: score at SSS threshold must be rank SSS" % cfg.mode_label)
	expect(cfg.get_rank_index(thresholds[-1] - 1) == thresholds.size(), "%s: score below B threshold must be rank C" % cfg.mode_label)
	expect(cfg.judge_half_width > 0.0, "%s: judge_half_width must be > 0" % cfg.mode_label)
	expect(cfg.perfect_half_width <= cfg.judge_half_width, "%s: perfect_half_width must be <= judge_half_width" % cfg.mode_label)

	if expect_no_accessories:
		expect(cfg.max_accessories == 0, "%s: easy mode should set max_accessories == 0" % cfg.mode_label)
