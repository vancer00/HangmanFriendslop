class_name MatchController
extends RefCounted

## Authoritative match state machine & turn/timer engine.
## Purely deterministic logic driven by commands; emits signals for the 3D scene & HUD.

signal round_started(round_number: int)
signal turn_changed(seat_index: int, phase: int)
signal letter_guessed(seat_index: int, letter: String, correct: bool)
signal word_solve_started(seat_index: int)
signal limb_changed(new_limbs: int, delta: int, cause_seat: int)
signal clue_unlocked(clue_text: String)
signal ability_used(result: Dictionary)
signal throwable_hit(result: Dictionary)
signal target_selection_started(solver_seat: int)
signal round_ended(summary: String, loser_seat: int, solver_seat: int)
signal match_ended(winner_seat: int, endless_round: int)
signal streak_life_awarded(seat_index: int, new_lives: int)
signal coins_awarded(seat_index: int, amount: int, reason: String)
signal log_message(text: String)

var state := GameState.new()
var word_bank := WordBank.new()
var save_manager: SaveManager
var rng := RandomNumberGenerator.new()
var local_seat_index: int = 0


func _init(p_save_manager: SaveManager = null) -> void:
	save_manager = p_save_manager if p_save_manager != null else SaveManager.new()
	rng.randomize()


func start_match(mode: int, ai_count: int = 1, starting_lives: int = 3, p_local_seat_index: int = 0) -> void:
	state = GameState.new()
	state.mode = mode
	state.starting_lives = clampi(starting_lives, 1, 5)
	if mode == GameState.Mode.ENDLESS:
		state.starting_lives = 3
		ai_count = 1
	else:
		ai_count = clampi(ai_count, 1, 3)

	var total_seats := ai_count + 1
	local_seat_index = clampi(p_local_seat_index, 0, total_seats - 1)
	var personalities := AIPersonalities.sample_personalities(ai_count, rng)
	var p_cursor := 0

	for idx in total_seats:
		if idx == local_seat_index:
			var human := GameState.PlayerSeat.new()
			human.seat_index = idx
			human.is_human = true
			human.display_name = "You"
			human.lives = state.starting_lives
			human.alive = true
			state.seats.append(human)
		else:
			var p: Dictionary = personalities[p_cursor]
			p_cursor += 1
			var ai_seat := _create_ai_seat(idx, p, state.starting_lives)
			state.seats.append(ai_seat)

	state.round_number = 0
	state.last_life_loser_seat = local_seat_index
	word_bank.reset_history()
	start_next_round()


func _create_ai_seat(seat_idx: int, personality: Dictionary, lives: int) -> GameState.PlayerSeat:
	var s := GameState.PlayerSeat.new()
	s.seat_index = seat_idx
	s.is_human = false
	s.personality_id = personality["id"]
	s.display_name = "%s (%s)" % [personality["name"], personality["title"]]
	s.lives = lives
	s.alive = true
	return s


func start_next_round() -> void:
	state.round_number += 1
	state.turn_direction = 1

	# Endless Mode: escalate seats & replace eliminated AIs with fresh challengers!
	if state.mode == GameState.Mode.ENDLESS:
		_handle_endless_wave_spawns()

	var alive_count := state.get_alive_count()
	var entry := word_bank.pick_word(alive_count)
	state.secret_word = entry["word"]
	state.category = entry["category"]
	state.clue = entry["clue"]
	state.guessed_letters.clear()
	state.glued_letters.clear()
	state.limbs = 0
	state.double_trouble_active = false
	state.letters_guessed_count = 0
	state.clue_revealed = false
	state.pending_solver_seat = -1

	var unlocked_abilities := save_manager.get_unlocked_abilities()
	var unlocked_throwables := save_manager.get_unlocked_tactical_throwables()

	for seat in state.seats:
		seat.reset_round_status()
		if not seat.alive:
			continue
		# Refill 3 tactical throwables per round
		seat.throwables.clear()
		for _t in GameState.MAX_THROWABLES_PER_ROUND:
			seat.throwables.append(unlocked_throwables[rng.randi_range(0, unlocked_throwables.size() - 1)])

		# Ability items: 2 at round 1, +1 per subsequent round (capped at 4)
		var grant_count := 2 if state.round_number == 1 else 1
		for _a in grant_count:
			if seat.ability_items.size() < GameState.MAX_ABILITY_SLOTS:
				seat.ability_items.append(unlocked_abilities[rng.randi_range(0, unlocked_abilities.size() - 1)])

	# Victim Comeback: whoever lost a life last round goes first (or next alive clockwise)
	if state.round_number == 1:
		state.turn_index = local_seat_index
	else:
		var starter := state.get_seat(state.last_life_loser_seat)
		if starter != null and starter.alive:
			state.turn_index = starter.seat_index
		else:
			state.turn_index = state.next_alive_seat(state.last_life_loser_seat, 1)

	state.phase = GameState.Phase.LETTER_PHASE
	state.letter_timer = GameState.LETTER_TURN_SECONDS
	state.solve_timer = GameState.SOLVE_TURN_SECONDS

	round_started.emit(state.round_number)
	turn_changed.emit(state.turn_index, state.phase)
	log_message.emit("Round %d — Category: %s (%d players)" % [state.round_number, state.category, alive_count])


func _handle_endless_wave_spawns() -> void:
	var desired_ais := 1
	if state.round_number >= 6:
		desired_ais = 3
	elif state.round_number >= 3:
		desired_ais = 2

	# Collect active personality IDs to avoid duplicates
	var active_pids: Array[String] = []
	for s in state.seats:
		if not s.is_human and s.alive:
			active_pids.append(s.personality_id)

	# Replace any eliminated AI seats
	for i in state.seats.size():
		if not state.seats[i].is_human and not state.seats[i].alive:
			var new_p := _pick_unused_personality(active_pids)
			active_pids.append(new_p["id"])
			state.seats[i] = _create_ai_seat(i, new_p, 2 if state.round_number < 4 else 3)

	# Expand table up to desired_ais
	var human_count := state.get_human_seats().size()
	while state.seats.size() - human_count < desired_ais:
		var new_p := _pick_unused_personality(active_pids)
		active_pids.append(new_p["id"])
		var new_idx := state.seats.size()
		state.seats.append(_create_ai_seat(new_idx, new_p, 2 if state.round_number < 4 else 3))


func _pick_unused_personality(exclude_ids: Array[String]) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for p in AIPersonalities.PROFILES:
		if not exclude_ids.has(p["id"]):
			candidates.append(p)
	if candidates.is_empty():
		candidates = AIPersonalities.PROFILES.duplicate(true)
	return candidates[rng.randi_range(0, candidates.size() - 1)]


func tick(delta: float) -> void:
	if state.phase == GameState.Phase.LETTER_PHASE:
		state.letter_timer -= delta
		if state.letter_timer <= 0.0:
			state.letter_timer = 0.0
			_handle_letter_timeout()
	elif state.phase == GameState.Phase.WORD_SOLVE_PHASE:
		state.solve_timer -= delta
		if state.solve_timer <= 0.0:
			state.solve_timer = 0.0
			# 10s solve window safely auto-passes with no penalty
			dispatch(GameCommands.pass_solve(state.turn_index))


func _handle_letter_timeout() -> void:
	var seat := state.get_active_seat()
	log_message.emit("%s ran out of time!" % seat.display_name)
	if seat.is_human:
		seat.correct_streak = 0
	var penalty := 1 + (1 if state.double_trouble_active else 0)
	state.double_trouble_active = false
	_add_limbs(penalty, seat.seat_index)


func dispatch(cmd: Dictionary) -> Dictionary:
	var ctype := int(cmd.get("type", -1))
	var seat_idx := int(cmd.get("seat", -1))

	match ctype:
		GameCommands.Type.GUESS_LETTER:
			return _cmd_guess_letter(seat_idx, String(cmd.get("letter", "")))
		GameCommands.Type.GUESS_WORD:
			return _cmd_guess_word(seat_idx, String(cmd.get("phrase", "")), bool(cmd.get("is_cold_gamble", false)))
		GameCommands.Type.PASS_SOLVE:
			return _cmd_pass_solve(seat_idx)
		GameCommands.Type.USE_ABILITY:
			return _cmd_use_ability(seat_idx, String(cmd.get("item_id", "")), int(cmd.get("target_seat", -1)), String(cmd.get("target_key", "")))
		GameCommands.Type.THROW_PROP_HIT:
			return _cmd_throw_hit(seat_idx, String(cmd.get("item_id", "")), String(cmd.get("target_type", "ragdoll")), int(cmd.get("target_seat", -1)))
		GameCommands.Type.PICK_TARGET:
			return _cmd_pick_target(seat_idx, int(cmd.get("target_seat", -1)))
	return {"ok": false, "reason": "Unknown command."}


func consume_throwable(seat_idx: int, item_id: String) -> bool:
	var seat := state.get_seat(seat_idx)
	if seat == null or not seat.alive:
		return false
	if item_id == "squeaky_hammer":
		return true
	var idx := seat.throwables.find(item_id)
	if idx == -1:
		return false
	seat.throwables.remove_at(idx)
	return true


func _cmd_guess_letter(seat_idx: int, raw_letter: String) -> Dictionary:
	if state.phase != GameState.Phase.LETTER_PHASE or state.turn_index != seat_idx:
		return {"ok": false, "reason": "Not your letter turn."}
	var letter := raw_letter.to_upper().strip_edges()
	if letter.length() != 1 or letter < "A" or letter > "Z":
		return {"ok": false, "reason": "Invalid letter."}
	if state.guessed_letters.has(letter) or state.glued_letters.has(letter):
		return {"ok": false, "reason": "Letter already used or glued."}

	var seat := state.get_seat(seat_idx)
	state.guessed_letters.append(letter)
	state.letters_guessed_count += 1
	_clear_all_scanned_vowels()

	var is_hit := state.secret_word.contains(letter)
	letter_guessed.emit(seat_idx, letter, is_hit)

	if is_hit:
		log_message.emit("%s guessed '%s' — HIT!" % [seat.display_name, letter])
		if seat.is_human:
			_award_coins(seat_idx, 5, "Correct letter")
			_increment_human_streak(seat_idx)
		if state.is_word_solved():
			_begin_solver_win(seat_idx, false)
		else:
			state.phase = GameState.Phase.WORD_SOLVE_PHASE
			state.solve_timer = GameState.SOLVE_TURN_SECONDS
			word_solve_started.emit(seat_idx)
			turn_changed.emit(seat_idx, state.phase)
		return {"ok": true, "correct": true}
	else:
		log_message.emit("%s guessed '%s' — MISS!" % [seat.display_name, letter])
		if seat.is_human:
			seat.correct_streak = 0
		var penalty := 1 + (1 if state.double_trouble_active else 0)
		state.double_trouble_active = false
		_add_limbs(penalty, seat_idx)
		return {"ok": true, "correct": false}


func _cmd_guess_word(seat_idx: int, raw_phrase: String, is_cold_gamble: bool) -> Dictionary:
	if state.turn_index != seat_idx:
		return {"ok": false, "reason": "Not your turn."}
	if is_cold_gamble:
		if not state.can_cold_gamble():
			return {"ok": false, "reason": "Cold Gamble only available before first letter."}
	elif state.phase != GameState.Phase.WORD_SOLVE_PHASE:
		return {"ok": false, "reason": "Word solve not active."}

	var seat := state.get_seat(seat_idx)
	var normalized_guess := GameState.normalize_phrase(raw_phrase)
	var normalized_secret := GameState.normalize_phrase(state.secret_word)
	if normalized_guess.is_empty():
		return {"ok": false, "reason": "Empty guess."}

	if normalized_guess == normalized_secret:
		# Reveal all letters visually
		for i in state.secret_word.length():
			var ch := state.secret_word[i]
			if ch >= "A" and ch <= "Z" and not state.guessed_letters.has(ch):
				state.guessed_letters.append(ch)
		log_message.emit("%s SOLVED IT: %s!" % [seat.display_name, state.secret_word])
		if seat.is_human:
			_increment_human_streak(seat_idx)
		_begin_solver_win(seat_idx, is_cold_gamble)
		return {"ok": true, "correct": true}
	else:
		log_message.emit("%s guessed '%s' — WRONG WORD!" % [seat.display_name, normalized_guess])
		if seat.is_human:
			seat.correct_streak = 0
		var base_pen := 2 if is_cold_gamble else 1
		var total_pen := base_pen + (1 if state.double_trouble_active else 0)
		state.double_trouble_active = false
		_add_limbs(total_pen, seat_idx)
		return {"ok": true, "correct": false}


func _cmd_pass_solve(seat_idx: int) -> Dictionary:
	if state.phase != GameState.Phase.WORD_SOLVE_PHASE or state.turn_index != seat_idx:
		return {"ok": false, "reason": "Cannot pass right now."}
	log_message.emit("%s passed the word solve." % state.get_seat(seat_idx).display_name)
	_advance_turn()
	return {"ok": true}


func _cmd_use_ability(seat_idx: int, item_id: String, target_seat: int, target_key: String) -> Dictionary:
	var unlocked_throwables := save_manager.get_unlocked_tactical_throwables()
	var res := ItemEffects.apply_ability(state, seat_idx, item_id, target_seat, target_key, rng, unlocked_throwables)
	if not res.get("ok", false):
		return res

	if item_id == "magnifying_glass":
		_clear_all_scanned_vowels()

	var log_text := String(res.get("message", ""))
	if item_id == "vowel_scanner":
		log_text = String(res.get("private_message", log_text)) if seat_idx == local_seat_index else String(res.get("public_message", log_text))
	log_message.emit(log_text)
	ability_used.emit(res)

	if item_id == "brass_bell":
		_advance_turn()
	elif item_id == "loaded_dice" and state.limbs >= GameState.MAX_LIMBS:
		_trigger_hanging_loss(seat_idx)
	elif item_id == "duct_tape" or item_id == "loaded_dice":
		limb_changed.emit(state.limbs, 0, seat_idx)

	return res


func _cmd_throw_hit(attacker_seat: int, item_id: String, target_type: String, target_seat: int) -> Dictionary:
	var res := ItemEffects.apply_throwable_hit(state, attacker_seat, item_id, target_type, target_seat, rng)
	if not res.get("ok", false):
		return res
	if int(res.get("coins", 0)) > 0:
		_award_coins(attacker_seat, int(res["coins"]), "Direct hit")
	log_message.emit(res.get("message", ""))
	throwable_hit.emit(res)
	return res


func _begin_solver_win(solver_seat: int, was_cold_gamble: bool) -> void:
	var solver := state.get_seat(solver_seat)
	if solver != null and solver.is_human:
		_award_coins(solver_seat, 50 if was_cold_gamble else 25, "Cold Gamble!" if was_cold_gamble else "Word solved")
	var rivals := state.get_alive_rivals(solver_seat)
	if rivals.size() == 1:
		_apply_solve_betrayal(solver_seat, rivals[0].seat_index)
	else:
		state.pending_solver_seat = solver_seat
		state.phase = GameState.Phase.TARGET_SELECT
		target_selection_started.emit(solver_seat)
		turn_changed.emit(solver_seat, state.phase)


func _cmd_pick_target(solver_seat: int, target_seat: int) -> Dictionary:
	if state.phase != GameState.Phase.TARGET_SELECT or state.pending_solver_seat != solver_seat:
		return {"ok": false, "reason": "Not selecting a target."}
	var target := state.get_seat(target_seat)
	if target == null or not target.alive or target_seat == solver_seat:
		return {"ok": false, "reason": "Invalid target rival."}
	_apply_solve_betrayal(solver_seat, target_seat)
	return {"ok": true}


func _apply_solve_betrayal(solver_seat: int, target_seat: int) -> void:
	var solver := state.get_seat(solver_seat)
	var target := state.get_seat(target_seat)
	target.lives = maxi(0, target.lives - 1)
	state.last_life_loser_seat = target_seat
	if target.lives == 0:
		target.alive = false
		if state.mode == GameState.Mode.ENDLESS and not target.is_human:
			for hs in state.get_human_seats():
				if hs.alive:
					_award_coins(hs.seat_index, 40, "Rival eliminated!")

	var msg := "%s solved '%s' and took 1 life from %s! (%d lives left)" % [
		solver.display_name, state.secret_word, target.display_name, target.lives
	]
	state.last_round_summary = msg
	log_message.emit(msg)
	_finish_round(target_seat, solver_seat)


func _add_limbs(amount: int, cause_seat: int) -> void:
	var prev := state.limbs
	state.limbs = mini(GameState.MAX_LIMBS, state.limbs + amount)
	limb_changed.emit(state.limbs, state.limbs - prev, cause_seat)

	if state.limbs >= 4 and not state.clue_revealed:
		state.clue_revealed = true
		clue_unlocked.emit(state.clue)

	if state.limbs >= GameState.MAX_LIMBS:
		_trigger_hanging_loss(cause_seat)
	else:
		_advance_turn()


func _trigger_hanging_loss(loser_seat: int) -> void:
	var loser := state.get_seat(loser_seat)
	loser.lives = maxi(0, loser.lives - 1)
	state.last_life_loser_seat = loser_seat
	if loser.lives == 0:
		loser.alive = false
		if state.mode == GameState.Mode.ENDLESS and not loser.is_human:
			for hs in state.get_human_seats():
				if hs.alive:
					_award_coins(hs.seat_index, 40, "Rival eliminated!")

	var msg := "%s dropped the 6th limb! Word was '%s'. (%d lives left)" % [
		loser.display_name, state.secret_word, loser.lives
	]
	state.last_round_summary = msg
	log_message.emit(msg)
	_finish_round(loser_seat, -1)


func _finish_round(loser_seat: int, solver_seat: int) -> void:
	state.phase = GameState.Phase.ROUND_OVER
	round_ended.emit(state.last_round_summary, loser_seat, solver_seat)

	if state.get_alive_human_count() == 0:
		_end_match(-1)
		return

	var local_seat := state.get_seat(local_seat_index)
	if state.mode == GameState.Mode.ENDLESS:
		for hs in state.get_human_seats():
			if hs.alive:
				_award_coins(hs.seat_index, 10 * state.round_number, "Endless Wave %d" % state.round_number)
		if local_seat != null:
			save_manager.record_endless_run(state.round_number, local_seat.best_streak_this_run)
		return

	# Standard mode: check if only 1 survivor remains
	if state.get_alive_count() <= 1:
		var alive_seats := state.get_alive_seats()
		var winner_idx := alive_seats[0].seat_index if not alive_seats.is_empty() else -1
		if winner_idx != -1 and state.get_seat(winner_idx).is_human:
			_award_coins(winner_idx, 60, "Match Victory!")
		_end_match(winner_idx)


func _end_match(winner_seat: int) -> void:
	state.phase = GameState.Phase.MATCH_OVER
	state.winner_seat = winner_seat
	if state.mode == GameState.Mode.ENDLESS:
		var local_seat := state.get_seat(local_seat_index)
		if local_seat != null:
			save_manager.record_endless_run(state.round_number, local_seat.best_streak_this_run)
		# Wipe remaining items at end of Endless run
		for s in state.seats:
			s.ability_items.clear()
	match_ended.emit(winner_seat, state.round_number)


func _advance_turn() -> void:
	var ending_seat := state.get_active_seat()
	if ending_seat != null:
		_decay_turn_debuffs(ending_seat)
	state.turn_index = state.next_alive_seat(state.turn_index)
	state.phase = GameState.Phase.LETTER_PHASE
	state.letter_timer = GameState.LETTER_TURN_SECONDS
	turn_changed.emit(state.turn_index, state.phase)


func _clear_all_scanned_vowels() -> void:
	for s in state.seats:
		s.scanned_vowels = -1


func _decay_turn_debuffs(seat: GameState.PlayerSeat) -> void:
	seat.inked_turns = maxi(0, seat.inked_turns - 1)
	seat.silenced_turns = maxi(0, seat.silenced_turns - 1)
	seat.tomato_turns = maxi(0, seat.tomato_turns - 1)
	seat.confetti_turns = maxi(0, seat.confetti_turns - 1)
	seat.exposed_turns = maxi(0, seat.exposed_turns - 1)
	seat.stagger_penalty = 0.0
	seat.item_phase_cancelled = false


func _increment_human_streak(seat_idx: int) -> void:
	var seat := state.get_seat(seat_idx)
	if seat == null or not seat.is_human:
		return
	seat.correct_streak += 1
	if seat.correct_streak > seat.best_streak_this_run:
		seat.best_streak_this_run = seat.correct_streak
	if state.mode == GameState.Mode.ENDLESS and seat.correct_streak > 0 and seat.correct_streak % GameState.ENDLESS_STREAK_FOR_LIFE == 0:
		seat.lives += 1
		streak_life_awarded.emit(seat_idx, seat.lives)
		log_message.emit("10-GUESS STREAK! +1 Extra Life (%d lives)!" % seat.lives)


func _award_coins(seat_idx: int, amount: int, reason: String) -> void:
	var seat := state.get_seat(seat_idx)
	if seat == null or not seat.is_human or amount <= 0:
		return
	seat.match_coins_earned += amount
	if seat_idx == local_seat_index:
		save_manager.add_coins(amount)
	coins_awarded.emit(seat_idx, amount, reason)
