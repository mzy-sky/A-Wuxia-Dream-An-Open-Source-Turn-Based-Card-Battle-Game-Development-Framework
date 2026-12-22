extends SceneTree

## Headless entry point:
##   godot --headless --path . --import
##   godot --headless --path . --script res://tests/run_tests.gd

const TestSupport = preload("res://tests/test_support.gd")
const SUITES: Array = [
	preload("res://tests/test_content.gd"),
	preload("res://tests/test_conditions.gd"),
	preload("res://tests/test_director.gd"),
	preload("res://tests/test_engine_flow.gd"),
	preload("res://tests/test_effects.gd"),
	preload("res://tests/test_persistence.gd"),
]


func _init() -> void:
	var t = TestSupport.new()
	for suite_script in SUITES:
		var suite = suite_script.new()
		suite.run(t)
	t.summary()
	quit(1 if t.failed > 0 else 0)
