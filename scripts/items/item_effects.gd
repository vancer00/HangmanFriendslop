class_name ItemEffects
extends RefCounted

## Pure validation and resolution for all 11 tactical ability items and 8 throwables.


static func can_use_ability(state: GameState, user_seat: int, item_id: String, target_seat: int = -1, target_key: String = "") -> Dictionary:
	var seat := state.get_seat(user_seat)
	if seat == null or not seat.alive:
		return {"ok": false, "reason": "Seat is not active."}
	if not seat.ability_items.has(item_id):
		return {"ok": false, "reason": "You don't hold that item."}

	# Brass Bell can interrupt ANY alive player's turn during LETTER_PHASE or WORD_SOLVE_PHASE.
	if item_id == "brass_bell":
		if state.phase != GameState.Phase.LETTER_PHASE and state.phase != GameState.Phase.WORD_SOLVE_PHASE:
			return {"ok": false, "reason": "Cannot ring Brass Bell right now."}
		return {"ok": true}

	# All other abilities require it to be user's turn in LETTER_PHASE.
	if state.phase != GameState.Phase.LETTER_PHASE or state.turn_index != user_seat:
		return {"ok": false, "reason": "Wait for your turn."}
	if seat.silenced_turns > 0:
		return {"ok": false, "reason": "Silenced by Voodoo Pin this turn!"}
	if seat.item_phase_cancelled:
		return {"ok": false, "reason": "Stunned by Cinderblock—no items this turn!"}

	match item_id:
		"magnifying_glass":
			if state.get_unguessed_secret_letters().size() <= 1:
				return {"ok": false, "reason": "Blocked on the final remaining letter!"}
		"double_trouble":
			if state.double_trouble_active:
				return {"ok": false, "reason": "Double Trouble is already active!"}
		"duct_tape":
			if state.limbs <= 0:
				return {"ok": false, "reason": "No limbs on the ragdoll to remove."}
		"ink_bomb", "voodoo_pin":
			var target := state.get_seat(target_seat)
			if target == null or not target.alive or target_seat == user_seat:
				return {"ok": false, "reason": "Select a living rival."}
		"pickpocket_hook":
			var target := state.get_seat(target_seat)
			if target == null or not target.alive or target_seat == user_seat:
				return {"ok": false, "reason": "Select a living rival."}
			if target.ability_items.is_empty():
				return {"ok": false, "reason": "That rival has no ability items to steal."}
		"superglue":
			var key := target_key.to_upper()
			if key.length() != 1 or key < "A" or key > "Z":
				return {"ok": false, "reason": "Select a valid A-Z key to glue."}
			if state.guessed_letters.has(key) or state.glued_letters.has(key):
				return {"ok": false, "reason": "That key is already locked or used."}

	return {"ok": true}


static func apply_ability(state: GameState, user_seat: int, item_id: String, target_seat: int = -1, target_key: String = "", rng: RandomNumberGenerator = null, unlocked_throwables: Array[String] = []) -> Dictionary:
	var check := can_use_ability(state, user_seat, item_id, target_seat, target_key)
	if not check.get("ok", false):
		return check

	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var seat := state.get_seat(user_seat)
	var item_idx := seat.ability_items.find(item_id)
	seat.ability_items.remove_at(item_idx)

	var result := {"ok": true, "item_id": item_id, "user_seat": user_seat, "target_seat": target_seat}

	match item_id:
		"magnifying_glass":
			var hidden := state.get_unguessed_secret_letters()
			var revealed: String = hidden[rng.randi_range(0, hidden.size() - 1)]
			state.guessed_letters.append(revealed)
			state.letters_guessed_count += 1
			result["revealed_letter"] = revealed
			result["message"] = "%s used Magnifying Glass and revealed '%s'!" % [seat.display_name, revealed]
		"double_trouble":
			state.double_trouble_active = true
			result["message"] = "%s activated Double Trouble! Next miss adds +1 extra limb!" % seat.display_name
		"duct_tape":
			state.limbs = maxi(0, state.limbs - 1)
			result["limbs"] = state.limbs
			result["message"] = "%s taped up a limb! (%d/6)" % [seat.display_name, state.limbs]
		"brass_bell":
			result["skip_turn"] = true
			result["message"] = "%s rang the Brass Bell! Turn skipped!" % seat.display_name
		"ink_bomb":
			var t_ink := state.get_seat(target_seat)
			t_ink.inked_turns += 1
			result["message"] = "%s splatted Ink Bomb on %s!" % [seat.display_name, t_ink.display_name]
		"superglue":
			var key := target_key.to_upper()
			state.glued_letters.append(key)
			result["glued_key"] = key
			result["message"] = "%s superglued key '%s' shut!" % [seat.display_name, key]
		"pickpocket_hook":
			var t_hook := state.get_seat(target_seat)
			var stolen_idx := rng.randi_range(0, t_hook.ability_items.size() - 1)
			var stolen_id: String = t_hook.ability_items[stolen_idx]
			t_hook.ability_items.remove_at(stolen_idx)
			seat.ability_items.append(stolen_id)
			result["stolen_id"] = stolen_id
			result["message"] = "%s stole %s from %s!" % [seat.display_name, ItemCatalog.get_item(stolen_id).get("name", stolen_id), t_hook.display_name]
		"vowel_scanner":
			var vowels := ["A", "E", "I", "O", "U"]
			var remaining := 0
			for ch in state.get_unguessed_secret_letters():
				if vowels.has(ch):
					remaining += 1
			seat.scanned_vowels = remaining
			result["vowel_count"] = remaining
			result["private_message"] = "Vowel Scanner: %d unguessed vowel(s) remain!" % remaining
			result["public_message"] = "%s used Vowel Scanner!" % seat.display_name
			result["message"] = result["private_message"]
		"loaded_dice":
			var roll := rng.randi_range(0, 1)
			if roll == 0:
				state.limbs = maxi(0, state.limbs - 2)
				result["dice_outcome"] = "heal"
				result["message"] = "Loaded Dice rolled GOOD! Removed up to 2 limbs (%d/6)." % state.limbs
			else:
				state.limbs += 1
				result["dice_outcome"] = "hurt"
				result["message"] = "Loaded Dice rolled CURSED! Added +1 limb (%d/6)!" % state.limbs
		"reverse_gear":
			if state.get_alive_count() <= 2:
				var pool := unlocked_throwables if not unlocked_throwables.is_empty() else ["rotten_tomato", "red_brick"]
				var bonus_t: String = pool[rng.randi_range(0, pool.size() - 1)]
				seat.throwables.append(bonus_t)
				result["refunded_throwable"] = bonus_t
				result["message"] = "%s used Reverse Gear (1v1): gained +1 %s!" % [seat.display_name, ItemCatalog.get_item(bonus_t).get("name", bonus_t)]
			else:
				state.turn_direction *= -1
				result["turn_direction"] = state.turn_direction
				result["message"] = "%s reversed turn order!" % seat.display_name
		"voodoo_pin":
			var t_pin := state.get_seat(target_seat)
			t_pin.silenced_turns += 1
			result["message"] = "%s silenced %s with a Voodoo Pin!" % [seat.display_name, t_pin.display_name]

	return result


static func apply_throwable_hit(state: GameState, attacker_seat: int, item_id: String, target_type: String, target_seat: int = -1, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var attacker := state.get_seat(attacker_seat)
	var result := {
		"ok": true,
		"item_id": item_id,
		"attacker_seat": attacker_seat,
		"target_type": target_type,
		"target_seat": target_seat,
		"coins": 0,
		"message": "",
	}

	if target_type == "ragdoll":
		result["message"] = "%s nailed the hanging ragdoll with %s!" % [
			attacker.display_name if attacker else "Someone",
			ItemCatalog.get_item(item_id).get("name", item_id),
		]
		return result

	var target := state.get_seat(target_seat)
	if target == null or not target.alive:
		result["ok"] = false
		return result

	target.last_attacker_seat = attacker_seat

	match item_id:
		"squeaky_hammer":
			result["message"] = "%s bonked %s with the Squeaky Hammer! *SQUEAK*" % [attacker.display_name, target.display_name]
		"rotten_tomato":
			target.tomato_turns += 1
			target.stagger_penalty = minf(0.6, target.stagger_penalty + 0.18)
			result["message"] = "%s splatted %s with a Rotten Tomato!" % [attacker.display_name, target.display_name]
		"red_brick":
			target.stagger_penalty = minf(0.75, target.stagger_penalty + 0.35)
			result["message"] = "%s beaned %s with a Red Brick!" % [attacker.display_name, target.display_name]
		"frying_pan":
			target.stagger_penalty = minf(0.75, target.stagger_penalty + 0.3)
			if not target.ability_items.is_empty():
				var drop_idx := rng.randi_range(0, target.ability_items.size() - 1)
				var dropped: String = target.ability_items[drop_idx]
				target.ability_items.remove_at(drop_idx)
				result["knocked_item"] = dropped
				result["message"] = "%s CLANGED %s with a Frying Pan, knocking off %s!" % [
					attacker.display_name, target.display_name, ItemCatalog.get_item(dropped).get("name", dropped)
				]
			else:
				result["message"] = "%s CLANGED %s with a Cast-Iron Frying Pan!" % [attacker.display_name, target.display_name]
		"cinderblock":
			target.item_phase_cancelled = true
			target.stagger_penalty = minf(0.85, target.stagger_penalty + 0.4)
			result["message"] = "%s slammed %s with a Cinderblock! (Item phase cancelled)" % [attacker.display_name, target.display_name]
		"rubber_chicken":
			for rival in state.get_alive_rivals(attacker_seat):
				rival.stagger_penalty = minf(0.6, rival.stagger_penalty + 0.2)
			result["aoe"] = true
			result["message"] = "%s BWAWWK'd the whole table with a Rubber Chicken!" % attacker.display_name
		"confetti_bomb":
			target.confetti_turns += 1
			target.stagger_penalty = minf(0.6, target.stagger_penalty + 0.15)
			result["message"] = "%s blinded %s with a Confetti Bomb!" % [attacker.display_name, target.display_name]
		"paper_airplane":
			target.exposed_turns = maxi(target.exposed_turns, 2)
			result["message"] = "%s stuck a Paper Airplane in %s's forehead—items exposed!" % [attacker.display_name, target.display_name]

	# Award Rope Coins for non-squeaky direct hits (capped at 15/round to prevent farming)
	if attacker != null and attacker.is_human and item_id != "squeaky_hammer":
		if attacker.throw_coins_this_round < 15:
			var award := mini(5, 15 - attacker.throw_coins_this_round)
			attacker.throw_coins_this_round += award
			result["coins"] = award

	return result
