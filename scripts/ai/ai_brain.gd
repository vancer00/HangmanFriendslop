class_name AIBrain
extends RefCounted

## Decision engine for AI opponents: letter frequency, item usage, Brass Bell interrupts,
## target selection, and real-time prop throwing.

const ENGLISH_FREQ := "ETAOINSHRDLCUMWFGYPBVKJXQZ"


static func choose_ability_to_use(state: GameState, seat_idx: int, personality: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var seat := state.get_seat(seat_idx)
	if seat == null or not seat.alive or seat.ability_items.is_empty():
		return {}
	if seat.silenced_turns > 0 or seat.item_phase_cancelled:
		return {}

	var aggr := float(personality.get("item_aggression", 0.5))
	if rng.randf() > aggr:
		return {}

	# Prioritize survival if limbs >= 4
	if state.limbs >= 4 and seat.ability_items.has("duct_tape"):
		var chk := ItemEffects.can_use_ability(state, seat_idx, "duct_tape")
		if chk.get("ok", false):
			return {"item_id": "duct_tape", "target_seat": -1, "target_key": ""}

	if state.limbs >= 5 and seat.ability_items.has("brass_bell"):
		var chk_bell := ItemEffects.can_use_ability(state, seat_idx, "brass_bell")
		if chk_bell.get("ok", false):
			return {"item_id": "brass_bell", "target_seat": -1, "target_key": ""}

	var shuffled := seat.ability_items.duplicate()
	for i in range(shuffled.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = shuffled[i]
		shuffled[i] = shuffled[j]
		shuffled[j] = tmp

	for item_id in shuffled:
		if item_id == "brass_bell" and state.limbs < 3:
			continue
		var target_seat := -1
		var target_key := ""
		var info := ItemCatalog.get_item(item_id)
		var ttype := int(info.get("target", ItemCatalog.TargetType.NONE))
		if ttype == ItemCatalog.TargetType.OPPONENT:
			target_seat = pick_rival_target(state, seat_idx, personality, rng, item_id == "pickpocket_hook")
			if target_seat == -1:
				continue
		elif ttype == ItemCatalog.TargetType.KEY:
			var avail := state.get_available_keyboard_letters()
			if avail.is_empty():
				continue
			# Superglue a high-frequency letter if smart
			for ch in ENGLISH_FREQ.split(""):
				if avail.has(ch):
					target_key = ch
					break
			if target_key.is_empty():
				target_key = avail[rng.randi_range(0, avail.size() - 1)]

		var check := ItemEffects.can_use_ability(state, seat_idx, item_id, target_seat, target_key)
		if check.get("ok", false):
			return {"item_id": item_id, "target_seat": target_seat, "target_key": target_key}

	return {}


static func choose_letter(state: GameState, seat_idx: int, personality: Dictionary, rng: RandomNumberGenerator) -> String:
	var avail := state.get_available_keyboard_letters()
	if avail.is_empty():
		return ""
	var seat := state.get_seat(seat_idx)
	var skill := float(personality.get("letter_skill", 0.65))
	if seat != null:
		if seat.inked_turns > 0:
			skill -= 0.45
		if seat.tomato_turns > 0:
			skill -= 0.25
		if seat.confetti_turns > 0:
			skill -= 0.25
		skill -= seat.stagger_penalty * 0.45
	skill = clampf(skill, 0.08, 0.96)

	var secret_letters := state.get_unguessed_secret_letters()
	# Smart check: pick an educated frequency letter or occasionally know a secret letter
	if rng.randf() < skill:
		# Blend frequency guessing with word-pattern intuition
		if not secret_letters.is_empty() and rng.randf() < skill * 0.58:
			var candidates: Array[String] = []
			for ch in secret_letters:
				if avail.has(ch):
					candidates.append(ch)
			if not candidates.is_empty():
				return candidates[rng.randi_range(0, candidates.size() - 1)]
		for i in ENGLISH_FREQ.length():
			var ch := ENGLISH_FREQ[i]
			if avail.has(ch):
				return ch

	return avail[rng.randi_range(0, avail.size() - 1)]


static func should_attempt_solve(state: GameState, seat_idx: int, personality: Dictionary, rng: RandomNumberGenerator) -> String:
	var remaining := state.get_unguessed_secret_letters().size()
	var conf := float(personality.get("word_solve_confidence", 0.7))
	if remaining == 1 and rng.randf() < conf:
		return state.secret_word
	if remaining == 2 and rng.randf() < conf * 0.45:
		return state.secret_word
	if remaining >= 3 and rng.randf() < 0.06:
		# Risky wrong word guess for comedy
		return "CHICKEN"
	return ""


static func pick_rival_target(state: GameState, seat_idx: int, personality: Dictionary, rng: RandomNumberGenerator, require_items: bool = false) -> int:
	var rivals := state.get_alive_rivals(seat_idx)
	if require_items:
		var with_items: Array[GameState.PlayerSeat] = []
		for r in rivals:
			if not r.ability_items.is_empty():
				with_items.append(r)
		rivals = with_items
	if rivals.is_empty():
		return -1

	var seat := state.get_seat(seat_idx)
	var strat := String(personality.get("target_strategy", "random"))
	match strat:
		"vendetta":
			if seat != null and seat.last_attacker_seat != -1:
				for r in rivals:
					if r.seat_index == seat.last_attacker_seat:
						return r.seat_index
		"lowest_lives":
			rivals.sort_custom(func(a, b): return a.lives < b.lives)
			return rivals[0].seat_index
		"highest_lives", "leader":
			rivals.sort_custom(func(a, b): return a.lives > b.lives)
			return rivals[0].seat_index

	return rivals[rng.randi_range(0, rivals.size() - 1)].seat_index
