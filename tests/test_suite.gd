extends SceneTree

## Headless automated test suite for Hangman: Friendslop Dungeon.
## Run via: godot --headless --path . --script res://tests/test_suite.gd

var _failures: Array[String] = []
var _passed: int = 0


func _init() -> void:
	print("=== Running Hangman: Friendslop Dungeon Test Suite ===")
	_test_word_bank_and_spaces()
	_test_timers_and_cold_gamble()
	_test_solve_betrayal_and_victim_comeback()
	_test_endless_mode_waves_and_streak()
	_test_all_11_abilities()
	_test_all_8_throwables()
	_test_save_and_store()
	_test_sandbox_ephemeral_save()
	_test_sandbox_controller_hooks()
	_test_ai_personalities_and_brain()
	_test_nonzero_local_seat_index()

	print("=== Results: %d passed, %d failed ===" % [_passed, _failures.size()])
	if not _failures.is_empty():
		for f in _failures:
			printerr("FAIL: ", f)
		quit(1)
	else:
		print("ALL TESTS PASSED!")
		quit(0)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failures.append(msg)
		printerr("ASSERTION FAILED: ", msg)


func _new_test_save() -> SaveManager:
	var path := "user://test_save_%d.json" % Time.get_ticks_usec()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return SaveManager.new(path)


func _test_word_bank_and_spaces() -> void:
	var counts := WordBank.get_all_counts()
	_assert(int(counts["total"]) >= 500, "WordBank should have >= 500 entries, got %d" % int(counts["total"]))

	# Integrity assertions: unique normalized words, valid chars, clean clues, tier min lengths
	var tier_pools := {
		2: {"entries": WordBank.TIER_2_WORDS, "min_len": 5},
		3: {"entries": WordBank.TIER_3_WORDS, "min_len": 6},
		4: {"entries": WordBank.TIER_4_WORDS, "min_len": 9},
	}
	var seen_words: Dictionary = {}
	var dup_count := 0
	var bad_entry_count := 0
	var draft_clue_count := 0
	var short_word_count := 0
	for tier in tier_pools.keys():
		var entries: Array[Dictionary] = tier_pools[tier]["entries"]
		var min_len: int = tier_pools[tier]["min_len"]
		for entry in entries:
			var raw_w := String(entry.get("word", ""))
			var norm_w := GameState.normalize_phrase(raw_w)
			var cat := String(entry.get("category", "")).strip_edges()
			var clue := String(entry.get("clue", "")).strip_edges()
			if raw_w != norm_w or norm_w.is_empty() or cat.is_empty() or clue.is_empty():
				bad_entry_count += 1
			if seen_words.has(norm_w):
				dup_count += 1
			else:
				seen_words[norm_w] = tier
			if clue.contains("Wait—") or clue.contains("TODO") or clue.contains("FIXME"):
				draft_clue_count += 1
			if norm_w.length() < min_len:
				short_word_count += 1
	_assert(dup_count == 0, "WordBank has 0 duplicate words (found %d)" % dup_count)
	_assert(bad_entry_count == 0, "WordBank has 0 malformed/empty entries (found %d)" % bad_entry_count)
	_assert(draft_clue_count == 0, "WordBank has 0 draft clues (found %d)" % draft_clue_count)
	_assert(short_word_count == 0, "WordBank meets tier min-length rules (found %d short)" % short_word_count)

	var wb := WordBank.new()
	var w2 := wb.pick_word(2)
	var w3 := wb.pick_word(3)
	var w4 := wb.pick_word(4)
	_assert(w2["tier"] == 2 and not String(w2["word"]).is_empty(), "Tier 2 word valid")
	_assert(w3["tier"] == 3 and not String(w3["word"]).is_empty(), "Tier 3 word valid")
	_assert(w4["tier"] == 4 and not String(w4["word"]).is_empty(), "Tier 4 word valid")

	var norm := GameState.normalize_phrase("  cast   iron  frying pan! ")
	_assert(norm == "CAST IRON FRYING PAN", "normalize_phrase handles spaces & punctuation: " + norm)

	var sm := _new_test_save()
	var mc := MatchController.new(sm)
	mc.start_match(GameState.Mode.STANDARD, 1, 3)
	mc.state.secret_word = "IRON MAIDEN"
	var disp := mc.state.get_masked_display()
	_assert(disp.contains("   "), "Spaces should appear as gaps in masked display")
	_assert(mc.state.get_unguessed_secret_letters().size() == 8, "Space should not count as unguessed letter")


func _test_timers_and_cold_gamble() -> void:
	var sm := _new_test_save()
	var mc := MatchController.new(sm)
	mc.start_match(GameState.Mode.STANDARD, 1, 5)
	_assert(mc.state.seats[0].lives == 5, "Custom starting lives = 5")
	mc.state.secret_word = "BRICK"

	# Cold gamble available at start
	_assert(mc.state.can_cold_gamble(), "Cold gamble available before first letter")
	var bad_cg := mc.dispatch(GameCommands.guess_word(0, "WRONG", true))
	_assert(bad_cg.get("ok", false) and mc.state.limbs == 2, "Failed cold gamble adds +2 limbs")
	_assert(mc.state.turn_index == 1, "Turn advances after failed cold gamble")

	# AI guesses a letter -> cold gamble now locked
	mc.dispatch(GameCommands.guess_letter(1, "B"))
	_assert(not mc.state.can_cold_gamble(), "Cold gamble locked after any letter guessed")

	# AI entered 10s WORD_SOLVE_PHASE -> 10s expiry auto-passes safely!
	_assert(mc.state.phase == GameState.Phase.WORD_SOLVE_PHASE, "Correct letter enters 10s solve phase")
	mc.tick(10.5)
	_assert(mc.state.phase == GameState.Phase.LETTER_PHASE and mc.state.turn_index == 0, "10s solve timeout auto-passes cleanly")
	_assert(mc.state.limbs == 2, "10s solve timeout adds 0 limbs")

	# 30s letter timeout adds +1 limb
	mc.tick(30.5)
	_assert(mc.state.limbs == 3, "30s letter timeout adds +1 limb")


func _test_solve_betrayal_and_victim_comeback() -> void:
	var sm := _new_test_save()
	var mc := MatchController.new(sm)
	mc.start_match(GameState.Mode.STANDARD, 3, 3)
	_assert(mc.state.seats.size() == 4, "4 seats total with 3 AIs")
	mc.state.secret_word = "GALLOWS"

	# Cold gamble win on turn 1 -> TARGET_SELECT
	var win_cg := mc.dispatch(GameCommands.guess_word(0, "GALLOWS", true))
	_assert(win_cg.get("correct", false), "Cold gamble correct")
	_assert(mc.state.phase == GameState.Phase.TARGET_SELECT, "3+ players enters TARGET_SELECT")
	mc.dispatch(GameCommands.pick_target(0, 2))
	_assert(mc.state.seats[2].lives == 2, "Chosen rival loses 1 life")
	_assert(mc.state.phase == GameState.Phase.ROUND_OVER, "Round ends after betrayal")

	mc.start_next_round()
	_assert(mc.state.turn_index == 2, "Victim Comeback: Seat 2 (who lost a life) starts next round")


func _test_endless_mode_waves_and_streak() -> void:
	var sm := _new_test_save()
	var mc := MatchController.new(sm)
	mc.start_match(GameState.Mode.ENDLESS)
	_assert(mc.state.seats.size() == 2, "Endless Wave 1 starts with 1 AI")
	_assert(mc.state.seats[0].lives == 3, "Endless starts with 3 lives")

	# Test 10-correct-guess streak awards +1 life (uncapped!)
	mc.state.secret_word = "ABCDEFGHIJKLM"
	var letters := ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J"]
	for i in letters.size():
		mc.state.turn_index = 0
		mc.state.phase = GameState.Phase.LETTER_PHASE
		mc.dispatch(GameCommands.guess_letter(0, letters[i]))
	_assert(mc.state.seats[0].lives == 4, "10 correct guesses in Endless awards +1 life (4 total)")

	# Miss resets streak
	mc.state.turn_index = 0
	mc.state.phase = GameState.Phase.LETTER_PHASE
	mc.dispatch(GameCommands.guess_letter(0, "Z"))
	_assert(mc.state.seats[0].correct_streak == 0, "Wrong guess resets Endless streak to 0")

	# Escalating waves at Round 3 and Round 6
	mc.state.seats[0].ability_items = ["duct_tape"]
	mc.state.round_number = 2
	mc.start_next_round()
	_assert(mc.state.seats.size() == 3, "Endless Round 3 expands to 2 AIs (3 seats)")
	_assert(mc.state.seats[0].ability_items.has("duct_tape"), "Endless preserves unused ability items across rounds")
	mc.state.round_number = 5
	mc.start_next_round()
	_assert(mc.state.seats.size() == 4, "Endless Round 6 expands to 3 AIs (4 seats)")


func _test_all_11_abilities() -> void:
	var sm := _new_test_save()
	var mc := MatchController.new(sm)
	mc.start_match(GameState.Mode.STANDARD, 2, 3)
	mc.state.secret_word = "AEIOU"
	mc.state.guessed_letters = ["A", "E", "I", "O"]

	# 1. Magnifying Glass blocked on final letter
	mc.state.seats[0].ability_items = ["magnifying_glass", "duct_tape", "double_trouble", "brass_bell"]
	var mg_block := mc.dispatch(GameCommands.use_ability(0, "magnifying_glass"))
	_assert(not mg_block.get("ok", true), "Magnifying Glass blocked on final letter")

	# Now allow it when 2+ letters remain
	mc.state.guessed_letters = ["A", "E", "I"]
	var mg_ok := mc.dispatch(GameCommands.use_ability(0, "magnifying_glass"))
	_assert(mg_ok.get("ok", false) and mc.state.guessed_letters.size() == 4, "Magnifying Glass reveals 1 letter")

	# 2. Duct Tape blocked at 0 limbs, works at 1+
	var dt_block := mc.dispatch(GameCommands.use_ability(0, "duct_tape"))
	_assert(not dt_block.get("ok", true), "Duct Tape blocked at 0 limbs")
	mc.state.limbs = 2
	var dt_ok := mc.dispatch(GameCommands.use_ability(0, "duct_tape"))
	_assert(dt_ok.get("ok", false) and mc.state.limbs == 1, "Duct Tape removes 1 limb")

	# 3. Double Trouble
	var dbl := mc.dispatch(GameCommands.use_ability(0, "double_trouble"))
	_assert(dbl.get("ok", false) and mc.state.double_trouble_active, "Double Trouble activates")

	# 4. Brass Bell interrupts even AI's turn!
	mc.state.turn_index = 1
	mc.state.seats[0].ability_items = ["brass_bell"]
	var bell := mc.dispatch(GameCommands.use_ability(0, "brass_bell"))
	_assert(bell.get("ok", false) and mc.state.turn_index == 2, "Brass Bell skips AI turn in real time")

	# 5. Ink Bomb: clears strictly when affected player's turn ends (miss, pass, Brass Bell skip, Cold Gamble)
	mc.state.turn_index = 1
	mc.state.phase = GameState.Phase.LETTER_PHASE
	mc.state.seats[1].ability_items = ["ink_bomb", "duct_tape"]
	_assert(mc.dispatch(GameCommands.use_ability(1, "ink_bomb", 0)).get("ok", false) and mc.state.seats[0].inked_turns == 1, "AI Ink Bomb inks local human seat")
	# Ringing Brass Bell on a RIVAL's turn does NOT clear local player's own pending ink
	mc.state.seats[0].ability_items = ["brass_bell", "brass_bell"]
	_assert(mc.dispatch(GameCommands.use_ability(0, "brass_bell")).get("ok", false), "Brass Bell skips rival seat 1 turn")
	_assert(mc.state.seats[0].inked_turns == 1, "Skipping rival turn does not clear human's own pending ink")
	# Ringing Brass Bell on YOUR OWN inked turn clears ink as your turn ends
	mc.state.turn_index = 0
	mc.state.phase = GameState.Phase.LETTER_PHASE
	_assert(mc.dispatch(GameCommands.use_ability(0, "brass_bell")).get("ok", false), "Brass Bell skips own inked turn")
	_assert(mc.state.seats[0].inked_turns == 0, "Ringing Brass Bell on own turn clears Ink Bomb")
	# Ink also persists through own Word Solve phase and clears once turn ends on pass
	mc.state.seats[0].inked_turns = 1
	mc.state.turn_index = 0
	mc.state.phase = GameState.Phase.LETTER_PHASE
	mc.dispatch(GameCommands.guess_letter(0, "B"))
	_assert(mc.state.seats[0].inked_turns == 0, "Local human Ink Bomb clears after turn ends on miss")

	mc.state.turn_index = 0
	mc.state.phase = GameState.Phase.LETTER_PHASE
	mc.state.seats[1].ability_items = ["duct_tape"]
	mc.state.seats[0].ability_items = ["ink_bomb", "superglue", "pickpocket_hook", "vowel_scanner"]
	_assert(mc.dispatch(GameCommands.use_ability(0, "ink_bomb", 1)).get("ok", false) and mc.state.seats[1].inked_turns == 1, "Ink Bomb applies")
	_assert(mc.dispatch(GameCommands.use_ability(0, "superglue", -1, "Z")).get("ok", false) and mc.state.glued_letters.has("Z"), "Superglue locks key Z")
	var glued_attempt := mc.dispatch(GameCommands.guess_letter(0, "Z"))
	_assert(not glued_attempt.get("ok", true), "Glued key Z cannot be guessed")
	_assert(mc.dispatch(GameCommands.use_ability(0, "pickpocket_hook", 1)).get("ok", false) and mc.state.seats[0].ability_items.has("duct_tape"), "Pickpocket Hook steals item")
	var vs := mc.dispatch(GameCommands.use_ability(0, "vowel_scanner"))
	_assert(vs.get("ok", false) and int(vs.get("vowel_count", -1)) == 1, "Vowel Scanner counts remaining vowels")
	_assert(mc.state.seats[0].scanned_vowels == 1 and mc.state.seats[1].scanned_vowels == -1, "Vowel Scanner stores private count on user seat only")
	# Guessing a letter clears scanned_vowels across seats so intel never goes stale
	mc.dispatch(GameCommands.guess_letter(0, "Q"))
	_assert(mc.state.seats[0].scanned_vowels == -1, "Vowel Scanner readout clears on next guessed letter")
	mc.state.turn_index = 0
	mc.state.phase = GameState.Phase.LETTER_PHASE

	mc.state.seats[0].ability_items = ["loaded_dice", "reverse_gear", "voodoo_pin"]
	var ld := mc.dispatch(GameCommands.use_ability(0, "loaded_dice"))
	_assert(ld.get("ok", false), "Loaded Dice executes")
	if mc.state.phase == GameState.Phase.LETTER_PHASE:
		_assert(mc.dispatch(GameCommands.use_ability(0, "reverse_gear")).get("ok", false) and mc.state.turn_direction == -1, "Reverse Gear flips direction in 3p")
		_assert(mc.dispatch(GameCommands.use_ability(0, "voodoo_pin", 2)).get("ok", false) and mc.state.seats[2].silenced_turns == 1, "Voodoo Pin silences rival")


func _test_all_8_throwables() -> void:
	var sm := _new_test_save()
	var mc := MatchController.new(sm)
	mc.start_match(GameState.Mode.STANDARD, 2, 3)
	mc.state.seats[1].ability_items = ["duct_tape", "brass_bell"]

	_assert(mc.consume_throwable(0, "squeaky_hammer"), "Squeaky Hammer always available")
	var h_sq := mc.dispatch(GameCommands.throw_prop_hit(0, "squeaky_hammer", "opponent", 1))
	_assert(h_sq.get("ok", false) and int(h_sq.get("coins", 99)) == 0, "Squeaky Hammer gives 0 coins")

	var h_rag := mc.dispatch(GameCommands.throw_prop_hit(0, "red_brick", "ragdoll", -1))
	_assert(h_rag.get("ok", false), "Brick hits ragdoll")

	var h_tom := mc.dispatch(GameCommands.throw_prop_hit(0, "rotten_tomato", "opponent", 1))
	_assert(h_tom.get("ok", false) and mc.state.seats[1].tomato_turns == 1, "Tomato splats opponent")

	var h_pan := mc.dispatch(GameCommands.throw_prop_hit(0, "frying_pan", "opponent", 1))
	_assert(h_pan.get("ok", false) and mc.state.seats[1].ability_items.size() == 1, "Frying Pan knocks 1 item off opponent")

	var h_cin := mc.dispatch(GameCommands.throw_prop_hit(0, "cinderblock", "opponent", 1))
	_assert(h_cin.get("ok", false) and mc.state.seats[1].item_phase_cancelled, "Cinderblock cancels item phase")

	var h_chk := mc.dispatch(GameCommands.throw_prop_hit(0, "rubber_chicken", "opponent", 1))
	_assert(h_chk.get("ok", false) and mc.state.seats[2].stagger_penalty > 0.0, "Rubber Chicken AoE staggers all rivals")

	var h_con := mc.dispatch(GameCommands.throw_prop_hit(0, "confetti_bomb", "opponent", 2))
	_assert(h_con.get("ok", false) and mc.state.seats[2].confetti_turns == 1, "Confetti Bomb blinds opponent")

	var h_air := mc.dispatch(GameCommands.throw_prop_hit(0, "paper_airplane", "opponent", 2))
	_assert(h_air.get("ok", false) and mc.state.seats[2].exposed_turns >= 2, "Paper Airplane exposes opponent items")


func _test_save_and_store() -> void:
	var sm := _new_test_save()
	sm.add_coins(200)
	_assert(sm.purchase_item("frying_pan"), "Purchase Frying Pan (120 coins)")
	_assert(sm.rope_coins == 80, "Coins deducted to 80")
	_assert(sm.is_unlocked("frying_pan"), "Frying Pan unlocked in shared pool")
	_assert(sm.get_unlocked_tactical_throwables().has("frying_pan"), "Unlocked throwable appears in pool")
	_assert(not sm.purchase_item("cinderblock"), "Cannot afford Cinderblock (180 coins)")

	# Verify audio/FOV settings persistence and AudioServer bus layout
	sm.settings["sfx_volume"] = 0.45
	sm.settings["music_volume"] = 0.35
	sm.settings["fov"] = 84.0
	sm.save_data()
	var sm_reloaded := SaveManager.new(sm.save_path)
	_assert(is_equal_approx(float(sm_reloaded.settings.get("sfx_volume", 0.0)), 0.45), "sfx_volume persists")
	_assert(is_equal_approx(float(sm_reloaded.settings.get("music_volume", 0.0)), 0.35), "music_volume persists")
	_assert(is_equal_approx(float(sm_reloaded.settings.get("fov", 0.0)), 84.0), "fov persists")

	var gs_script := load("res://scripts/core/game_session.gd")
	gs_script.ensure_audio_buses()
	_assert(AudioServer.get_bus_index("SFX") != -1, "SFX AudioServer bus exists")
	_assert(AudioServer.get_bus_index("Music") != -1, "Music AudioServer bus exists")
	_assert(AudioServer.get_bus_index("Voice") != -1, "Voice AudioServer bus exists")


func _test_sandbox_ephemeral_save() -> void:
	var real_sm := _new_test_save()
	real_sm.add_coins(50)
	var sb_sm := SaveManager.create_sandbox(real_sm.settings)
	_assert(sb_sm.in_memory_only and sb_sm.unlock_all_override, "Sandbox SaveManager is in-memory and unlocks all items")
	_assert(sb_sm.get_unlocked_abilities().size() == ItemCatalog.get_all_ids(ItemCatalog.Kind.ABILITY).size(), "Sandbox unlocks all 11 abilities")
	_assert(sb_sm.get_unlocked_tactical_throwables().size() == ItemCatalog.get_all_ids(ItemCatalog.Kind.THROWABLE).size() - 1, "Sandbox unlocks all 7 tactical throwables")
	sb_sm.add_coins(9999)
	sb_sm.record_endless_run(42, 30)
	var reloaded_real := SaveManager.new(real_sm.save_path)
	_assert(reloaded_real.rope_coins == 50 and reloaded_real.endless_best_round == 0, "Sandbox coins & records never pollute real save file")


func _test_sandbox_controller_hooks() -> void:
	var sm := SaveManager.create_sandbox()
	var mc := MatchController.new(sm)
	mc.start_match(GameState.Mode.STANDARD, 3, 3)

	# Strictly disabled when sandbox_enabled == false
	_assert(not mc.sandbox_grant_ability(0, "brass_bell"), "Sandbox hooks rejected when sandbox_enabled is false")
	var blocked := mc.sandbox_force_ability(1, "ink_bomb", 0)
	_assert(not blocked.get("ok", true), "sandbox_force_ability rejected outside sandbox")

	mc.sandbox_enabled = true
	_assert(mc.sandbox_set_word("IRON MAIDEN"), "Sandbox sets custom word")
	_assert(mc.state.secret_word == "IRON MAIDEN", "Custom word normalized and applied")
	var last_ch := mc.sandbox_leave_one_letter()
	_assert(last_ch.length() == 1 and mc.state.get_unguessed_secret_letters().size() == 1, "sandbox_leave_one_letter leaves exactly 1 hidden letter")

	# Force AI Ink Bomb on local player while preserving local player's active turn
	mc.state.turn_index = 0
	mc.state.phase = GameState.Phase.LETTER_PHASE
	var ink_res := mc.sandbox_force_ability(1, "ink_bomb", 0)
	_assert(ink_res.get("ok", false) and mc.state.seats[0].inked_turns == 1, "Forced AI Ink Bomb applies real ink to local seat")
	_assert(mc.state.turn_index == 0 and mc.state.phase == GameState.Phase.LETTER_PHASE, "Forced AI ability preserves local player's active turn")

	# Grant Brass Bell to local seat and verify ringing it clears the ink
	_assert(mc.sandbox_grant_ability(0, "brass_bell"), "Sandbox grants Brass Bell to local seat")
	var bell_clear := mc.dispatch(GameCommands.use_ability(0, "brass_bell"))
	_assert(bell_clear.get("ok", false) and mc.state.seats[0].inked_turns == 0 and mc.state.turn_index == 1, "Brass Bell clears forced ink and advances turn")

	# Forced Brass Bell from AI advances turn as expected
	var ai_bell := mc.sandbox_force_ability(2, "brass_bell")
	_assert(ai_bell.get("ok", false) and mc.state.turn_index == 2, "Forced Brass Bell advances active turn")

	# Setting limbs to 6 triggers hanging loss
	mc.sandbox_set_limbs(6)
	_assert(mc.state.phase == GameState.Phase.ROUND_OVER, "sandbox_set_limbs(6) triggers real hanging loss")

	# Smoke-test SandboxDrawer UI construction, 3 tabs & F2 repeat_last_action
	var drawer := SandboxDrawer.new()
	drawer.setup(null, mc)
	_assert(drawer.tabs != null and drawer.tabs.get_tab_count() == 3, "SandboxDrawer builds all 3 tabs (Items & AI, Match & State, Scenarios)")
	_assert(drawer.repeat_last_action() == "", "F2 repeat_last_action returns empty before any action is recorded")
	var repeat_hits := [0]
	drawer._record_action("Test Action", func(): repeat_hits[0] += 1)
	_assert(drawer.repeat_last_action() == "Test Action" and repeat_hits[0] == 1, "F2 repeat_last_action invokes recorded callback cleanly")
	drawer.free()


func _test_ai_personalities_and_brain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var sampled := AIPersonalities.sample_personalities(3, rng)
	_assert(sampled.size() == 3, "Sampled 3 distinct personalities")
	_assert(sampled[0]["id"] != sampled[1]["id"] and sampled[1]["id"] != sampled[2]["id"], "Personalities are unique")

	var sm := _new_test_save()
	var mc := MatchController.new(sm)
	mc.start_match(GameState.Mode.STANDARD, 1, 3)
	mc.state.turn_index = 1
	var p := AIPersonalities.get_by_id(mc.state.seats[1].personality_id)
	var letter := AIBrain.choose_letter(mc.state, 1, p, rng)
	_assert(letter.length() == 1 and letter >= "A" and letter <= "Z", "AIBrain chooses valid letter")


func _test_nonzero_local_seat_index() -> void:
	var sm := _new_test_save()
	var mc := MatchController.new(sm)
	mc.start_match(GameState.Mode.STANDARD, 3, 2, 2)
	_assert(mc.local_seat_index == 2, "local_seat_index set to 2")
	_assert(mc.state.seats[2].is_human and not mc.state.seats[0].is_human, "Human seated at index 2, AI at index 0")
	_assert(mc.state.turn_index == 2, "Round 1 starts on local_seat_index 2")

	mc.state.secret_word = "TORCH"
	var hit := mc.dispatch(GameCommands.guess_letter(2, "T"))
	_assert(hit.get("ok", false) and hit.get("correct", false), "Seat 2 correct letter guess succeeds")
	_assert(mc.state.seats[2].correct_streak == 1, "Streak increments on seat 2")
	_assert(mc.state.seats[2].match_coins_earned == 5 and sm.rope_coins == 5, "Coins awarded to local seat 2 and persisted")

	# Direct throw hit from seat 2 awards coins to seat 2
	var th := mc.dispatch(GameCommands.throw_prop_hit(2, "red_brick", "opponent", 0))
	_assert(th.get("ok", false) and mc.state.seats[2].match_coins_earned == 10, "Throw hit coins awarded to seat 2")

	# Solve word and target rival at seat 0
	var solve := mc.dispatch(GameCommands.guess_word(2, "TORCH", false))
	_assert(solve.get("ok", false) and mc.state.phase == GameState.Phase.TARGET_SELECT, "Seat 2 enters TARGET_SELECT")
	var pick := mc.dispatch(GameCommands.pick_target(2, 0))
	_assert(pick.get("ok", false) and mc.state.seats[0].lives == 1, "Seat 2 betrays seat 0")
