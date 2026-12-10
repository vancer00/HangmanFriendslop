class_name AIPersonalities
extends RefCounted

## Modular AI personality registry (5 distinct launch personalities, easily expandable to 10+).

const PROFILES: Array[Dictionary] = [
	{
		"id": "vinnie_gambler",
		"name": "Vinnie",
		"title": "The Gambler",
		"mask_style": "brass_visor",
		"color_tint": Color(0.85, 0.65, 0.22),
		"voice_pitch": 0.92,
		"letter_skill": 0.68,
		"cold_gamble_chance": 0.16,
		"word_solve_confidence": 0.65,
		"item_aggression": 0.62,
		"throw_frequency": 0.35,
		"bell_interrupt_chance": 0.15,
		"target_strategy": "highest_lives",
		"taunts": {
			"throw": ["Eat brick, pal!", "House always wins!", "Tip for the dealer!"],
			"hit": ["Watch the suit!", "Whoa—cheap shot!", "Oh, we're doing THAT?!"],
			"solve": ["Easy money!", "Read 'em and weep!", "Pay up!"],
			"panic": ["Uh oh... five limbs.", "Don't look at me!", "Not the pit!"],
		},
	},
	{
		"id": "brix_menace",
		"name": "Brix",
		"title": "The Menace",
		"mask_style": "cracked_iron",
		"color_tint": Color(0.75, 0.24, 0.2),
		"voice_pitch": 0.72,
		"letter_skill": 0.55,
		"cold_gamble_chance": 0.08,
		"word_solve_confidence": 0.72,
		"item_aggression": 0.7,
		"throw_frequency": 0.85,
		"bell_interrupt_chance": 0.2,
		"target_strategy": "vendetta",
		"taunts": {
			"throw": ["HEADS UP!", "Catch this!", "Bonk!", "Special delivery!"],
			"hit": ["OH YOU'RE DEAD!", "My turn next!", "That all you got?!"],
			"solve": ["BOOM! Sit down!", "Outsmarted by a brick!", "Haha!"],
			"panic": ["Someone tape that!", "Gah, stupid rope!", "Don't miss!"],
		},
	},
	{
		"id": "gideon_scholar",
		"name": "Gideon",
		"title": "The Scholar",
		"mask_style": "monocle_plate",
		"color_tint": Color(0.32, 0.62, 0.78),
		"voice_pitch": 1.08,
		"letter_skill": 0.92,
		"cold_gamble_chance": 0.03,
		"word_solve_confidence": 0.88,
		"item_aggression": 0.52,
		"throw_frequency": 0.18,
		"bell_interrupt_chance": 0.12,
		"target_strategy": "leader",
		"taunts": {
			"throw": ["An uncivilized rebuttal!", "For science!", "Excuse me!"],
			"hit": ["Barbaric!", "My monocle!", "Quite unnecessary!"],
			"solve": ["Elementary!", "Pure deduction.", "Q.E.D."],
			"panic": ["Statistically alarming...", "Duct tape, quickly!", "Unfortunate."],
		},
	},
	{
		"id": "squeaks_rat",
		"name": "Squeaks",
		"title": "The Rat",
		"mask_style": "plague_snout",
		"color_tint": Color(0.55, 0.72, 0.35),
		"voice_pitch": 1.32,
		"letter_skill": 0.66,
		"cold_gamble_chance": 0.05,
		"word_solve_confidence": 0.78,
		"item_aggression": 0.76,
		"throw_frequency": 0.45,
		"bell_interrupt_chance": 0.42,
		"target_strategy": "lowest_lives",
		"taunts": {
			"throw": ["Hehehe! Catch!", "Squeak squeak!", "From the shadows!"],
			"hit": ["EEEEK!", "Not fair!", "Stop hitting me!!"],
			"solve": ["Finish 'em off!", "Nothing personal!", "Out of the pit!"],
			"panic": ["NOPE! Ringing the bell!", "Not my life!", "Somebody else guess!"],
		},
	},
	{
		"id": "jester_maniac",
		"name": "Jester",
		"title": "The Maniac",
		"mask_style": "split_grin",
		"color_tint": Color(0.78, 0.32, 0.82),
		"voice_pitch": 1.18,
		"letter_skill": 0.48,
		"cold_gamble_chance": 0.24,
		"word_solve_confidence": 0.52,
		"item_aggression": 0.82,
		"throw_frequency": 0.72,
		"bell_interrupt_chance": 0.35,
		"target_strategy": "random",
		"taunts": {
			"throw": ["WHEEEEE!", "Honk honk!", "Surprise confetti!", "BWAWWK!"],
			"hit": ["AHAHAHA MORE!", "Ooh, spicy!", "Best day ever!"],
			"solve": ["Wait—I got it?!", "TADA!!", "Chaos reigns!"],
			"panic": ["DROP IT! DROP IT!", "Spin the wheel!", "Haha we're all doomed!"],
		},
	},
]


static func sample_personalities(count: int, rng: RandomNumberGenerator = null) -> Array[Dictionary]:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var pool: Array[Dictionary] = PROFILES.duplicate(true)
	var picked: Array[Dictionary] = []
	for _i in mini(count, pool.size()):
		var idx := rng.randi_range(0, pool.size() - 1)
		picked.append(pool[idx])
		pool.remove_at(idx)
	return picked


static func get_by_id(pid: String) -> Dictionary:
	for p in PROFILES:
		if p["id"] == pid:
			return p
	return PROFILES[0]


static func pick_taunt(personality: Dictionary, event_key: String, rng: RandomNumberGenerator = null) -> String:
	var taunts: Dictionary = personality.get("taunts", {})
	var lines: Array = taunts.get(event_key, [])
	if lines.is_empty():
		return ""
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	return String(lines[rng.randi_range(0, lines.size() - 1)])
