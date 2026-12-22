class_name CardBattleResult
extends RefCounted

## Value object returned by every public BattleEngine action.
##
## A failed result never mutates battle state. Inspect [member ok] first,
## then [member code] / [member message] for diagnostics. [member events]
## contains the ordered, JSON-friendly facts produced by a successful action.

var ok: bool = false
var code: String = ""
var message: String = ""
var events: Array = []
var data: Dictionary = {}


static func success(events: Array = [], data: Dictionary = {}) -> CardBattleResult:
	var result := CardBattleResult.new()
	result.ok = true
	result.events = events
	result.data = data
	return result


static func failure(code: String, message: String, data: Dictionary = {}) -> CardBattleResult:
	var result := CardBattleResult.new()
	result.ok = false
	result.code = code
	result.message = message
	result.data = data
	return result


func to_dict() -> Dictionary:
	return {
		"ok": ok,
		"code": code,
		"message": message,
		"events": events.duplicate(true),
		"data": data.duplicate(true),
	}
