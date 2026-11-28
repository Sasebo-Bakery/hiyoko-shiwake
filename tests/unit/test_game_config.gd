extends "res://tests/unit/test_case.gd"


func _execute() -> void:
	_test_preset("res://data/default_game_config.tres", false)
	_test_preset("res://data/easy_game_config.tres", true)


func _test_preset(path: String, expect_no_accessories: bool) -> void:
	var res: Resource = ResourceLoader.load(path)
	expect(res != null, "Failed to load resource: %s" % path)
	var cfg := res as GameConfig
	expect(cfg != null, "Resource is not GameConfig: %s" % path)
	if cfg == null:
		return

	expect(cfg.game_duration_sec > 0.0, "%s: game_duration_sec must be > 0" % cfg.mode_label)
	expect(cfg.min_run_bpm > 0.0, "%s: min_run_bpm must be > 0" % cfg.mode_label)
	expect(cfg.max_run_bpm >= cfg.min_run_bpm, "%s: max_run_bpm must be >= min_run_bpm" % cfg.mode_label)
	expect(cfg.judge_half_width > 0.0, "%s: judge_half_width must be > 0" % cfg.mode_label)
	expect(cfg.perfect_half_width <= cfg.judge_half_width, "%s: perfect_half_width must be <= judge_half_width" % cfg.mode_label)

	if expect_no_accessories:
		expect(cfg.max_accessories == 0, "%s: easy mode should set max_accessories == 0" % cfg.mode_label)
