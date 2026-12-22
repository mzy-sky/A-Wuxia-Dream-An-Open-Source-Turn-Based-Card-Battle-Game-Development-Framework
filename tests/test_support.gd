extends RefCounted

## Minimal dependency-free assertion helper used by the test suites.

var passed: int = 0
var failed: int = 0
var failures: Array = []
var _section: String = ""


func section(name: String) -> void:
	_section = name
	print("\n== %s ==" % name)


func check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		failures.append("[%s] %s" % [_section, label])
		print("  FAIL [%s] %s" % [_section, label])


func eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		failures.append("[%s] %s (expected %s, got %s)" % [_section, label, str(expected), str(actual)])
		print("  FAIL [%s] %s (expected %s, got %s)" % [_section, label, str(expected), str(actual)])


func contains(text: String, needle: String, label: String) -> void:
	check(text.find(needle) >= 0, label + " (needle: " + needle + ")")


func has_event(events: Array, type_name: String) -> bool:
	for ev in events:
		if ev is Dictionary and str((ev as Dictionary).get("type", "")) == type_name:
			return true
	return false


func events_of(events: Array, type_name: String) -> Array:
	var out: Array = []
	for ev in events:
		if ev is Dictionary and str((ev as Dictionary).get("type", "")) == type_name:
			out.append(ev)
	return out


func summary() -> void:
	print("\nSUMMARY: %d PASS, %d FAIL" % [passed, failed])
	if failed > 0:
		print("RESULT: FAIL")
		for line in failures:
			print("  " + line)
	else:
		print("RESULT: ALL PASS")
