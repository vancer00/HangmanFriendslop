class_name GameCommands
extends RefCounted

## Typed command descriptors for MatchController.
## Both LocalMatchDriver (Solo) and future NetworkMatchDriver (ENet) dispatch these.

enum Type {
	GUESS_LETTER,
	GUESS_WORD,
	PASS_SOLVE,
	USE_ABILITY,
	THROW_PROP_HIT,
	PICK_TARGET,
}


static func guess_letter(seat: int, letter: String) -> Dictionary:
	return {"type": Type.GUESS_LETTER, "seat": seat, "letter": letter.to_upper()}


static func guess_word(seat: int, phrase: String, is_cold_gamble: bool = false) -> Dictionary:
	return {
		"type": Type.GUESS_WORD,
		"seat": seat,
		"phrase": phrase,
		"is_cold_gamble": is_cold_gamble,
	}


static func pass_solve(seat: int) -> Dictionary:
	return {"type": Type.PASS_SOLVE, "seat": seat}


static func use_ability(seat: int, item_id: String, target_seat: int = -1, target_key: String = "") -> Dictionary:
	return {
		"type": Type.USE_ABILITY,
		"seat": seat,
		"item_id": item_id,
		"target_seat": target_seat,
		"target_key": target_key.to_upper(),
	}


static func throw_prop_hit(attacker_seat: int, item_id: String, target_type: String, target_seat: int = -1) -> Dictionary:
	return {
		"type": Type.THROW_PROP_HIT,
		"seat": attacker_seat,
		"item_id": item_id,
		"target_type": target_type, # "opponent" or "ragdoll"
		"target_seat": target_seat,
	}


static func pick_target(solver_seat: int, target_seat: int) -> Dictionary:
	return {"type": Type.PICK_TARGET, "seat": solver_seat, "target_seat": target_seat}
