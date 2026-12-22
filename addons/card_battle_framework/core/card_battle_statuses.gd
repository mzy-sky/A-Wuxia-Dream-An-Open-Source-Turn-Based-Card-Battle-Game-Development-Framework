class_name CardBattleStatuses
extends RefCounted

## Built-in status catalogue and the canonical status order.
##
## All statuses are non-negative integer stacks. The engine owns the rules:
## strength / weak / vulnerable modify attack damage, poison / regen tick at
## the start of the affected side's turn, and stun skips one whole turn.

const STRENGTH := "strength"
const WEAK := "weak"
const VULNERABLE := "vulnerable"
const POISON := "poison"
const REGEN := "regen"
const STUN := "stun"

const ORDER: Array = [STRENGTH, WEAK, VULNERABLE, POISON, REGEN, STUN]
const DEBUFFS: Array = [WEAK, VULNERABLE, POISON]

const LABELS: Dictionary = {
	STRENGTH: "Strength",
	WEAK: "Weak",
	VULNERABLE: "Vulnerable",
	POISON: "Poison",
	REGEN: "Regen",
	STUN: "Stunned",
}

const DESCRIPTIONS: Dictionary = {
	STRENGTH: "Each hit of an attack deals +N damage.",
	WEAK: "Attacks deal 25% less damage. Decreases by 1 at the end of this side's turn.",
	VULNERABLE: "Incoming attack damage is increased by 50%. Decreases by 1 at the end of this side's turn.",
	POISON: "At the start of this side's turn, lose N HP ignoring Block; then N decreases by 1.",
	REGEN: "At the start of this side's turn, heal N HP; then N decreases by 1.",
	STUN: "At the start of this side's turn, skip that turn; then N decreases by 1.",
}


static func defaults() -> Dictionary:
	var out: Dictionary = {}
	for id in ORDER:
		out[id] = 0
	return out


static func is_known(id: String) -> bool:
	return ORDER.has(id)


static func display_name(id: String) -> String:
	return str(LABELS.get(id, id))


static func description(id: String) -> String:
	return str(DESCRIPTIONS.get(id, ""))
