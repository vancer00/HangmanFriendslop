class_name ItemCatalog
extends RefCounted

## Central registry for all 11 tactical ability items and 8 physical throwables.
## Supports Starter vs Store Unlock pools and Shared Table Pool filtering.

enum Kind { ABILITY, THROWABLE }
enum TargetType { NONE, OPPONENT, KEY, RAGDOLL_OR_OPPONENT }

const ITEMS: Dictionary = {
	# === ABILITY ITEMS (11 total: 5 Starters, 6 Store Unlocks) ===
	"magnifying_glass": {
		"id": "magnifying_glass",
		"name": "Magnifying Glass",
		"kind": Kind.ABILITY,
		"starter": true,
		"cost": 0,
		"target": TargetType.NONE,
		"desc": "Reveals 1 random unguessed letter. Blocked on the final letter.",
		"color": Color(0.85, 0.75, 0.4),
	},
	"double_trouble": {
		"id": "double_trouble",
		"name": "Double Trouble",
		"kind": Kind.ABILITY,
		"starter": true,
		"cost": 0,
		"target": TargetType.NONE,
		"desc": "Curses the gallows: anyone's next wrong guess adds +1 extra limb.",
		"color": Color(0.85, 0.2, 0.2),
	},
	"duct_tape": {
		"id": "duct_tape",
		"name": "Duct Tape",
		"kind": Kind.ABILITY,
		"starter": true,
		"cost": 0,
		"target": TargetType.NONE,
		"desc": "Removes the most recent limb from the ragdoll. Blocked at 0 limbs.",
		"color": Color(0.7, 0.75, 0.78),
	},
	"brass_bell": {
		"id": "brass_bell",
		"name": "Brass Bell",
		"kind": Kind.ABILITY,
		"starter": true,
		"cost": 0,
		"target": TargetType.NONE,
		"desc": "Ring on YOUR turn or an AI's turn to immediately skip the active turn.",
		"color": Color(0.9, 0.72, 0.22),
	},
	"ink_bomb": {
		"id": "ink_bomb",
		"name": "Ink Bomb",
		"kind": Kind.ABILITY,
		"starter": true,
		"cost": 0,
		"target": TargetType.OPPONENT,
		"desc": "Splats black ink on a rival's letter board for 1 turn, hurting accuracy.",
		"color": Color(0.15, 0.15, 0.2),
	},
	"superglue": {
		"id": "superglue",
		"name": "Superglue",
		"kind": Kind.ABILITY,
		"starter": false,
		"cost": 130,
		"target": TargetType.KEY,
		"desc": "Glues 1 unguessed letter shut for the rest of the round.",
		"color": Color(0.95, 0.65, 0.15),
	},
	"pickpocket_hook": {
		"id": "pickpocket_hook",
		"name": "Pickpocket Hook",
		"kind": Kind.ABILITY,
		"starter": false,
		"cost": 170,
		"target": TargetType.OPPONENT,
		"desc": "Steals 1 random ability item from a rival's tray.",
		"color": Color(0.65, 0.7, 0.75),
	},
	"vowel_scanner": {
		"id": "vowel_scanner",
		"name": "Vowel Scanner",
		"kind": Kind.ABILITY,
		"starter": false,
		"cost": 110,
		"target": TargetType.NONE,
		"desc": "Reveals how many unguessed vowels (A,E,I,O,U) remain in the word.",
		"color": Color(0.3, 0.8, 0.85),
	},
	"loaded_dice": {
		"id": "loaded_dice",
		"name": "Loaded Dice",
		"kind": Kind.ABILITY,
		"starter": false,
		"cost": 150,
		"target": TargetType.NONE,
		"desc": "50/50 gamble: removes 2 limbs from the ragdoll OR adds 1 limb immediately.",
		"color": Color(0.9, 0.25, 0.35),
	},
	"reverse_gear": {
		"id": "reverse_gear",
		"name": "Reverse Gear",
		"kind": Kind.ABILITY,
		"starter": false,
		"cost": 130,
		"target": TargetType.NONE,
		"desc": "Reverses turn order around the table (in 1v1, refunds +1 throwable).",
		"color": Color(0.72, 0.55, 0.3),
	},
	"voodoo_pin": {
		"id": "voodoo_pin",
		"name": "Voodoo Pin",
		"kind": Kind.ABILITY,
		"starter": false,
		"cost": 160,
		"target": TargetType.OPPONENT,
		"desc": "Silences a rival so they cannot use ability items on their next turn.",
		"color": Color(0.6, 0.25, 0.75),
	},

	# === PHYSICAL THROWABLES (8 total: 3 Starters, 5 Store Unlocks) ===
	"squeaky_hammer": {
		"id": "squeaky_hammer",
		"name": "Squeaky Hammer",
		"kind": Kind.THROWABLE,
		"starter": true,
		"unlimited": true,
		"cost": 0,
		"target": TargetType.RAGDOLL_OR_OPPONENT,
		"desc": "Unlimited disrespect! Goofy squeak and light knockback.",
		"color": Color(0.95, 0.8, 0.15),
	},
	"rotten_tomato": {
		"id": "rotten_tomato",
		"name": "Rotten Tomato",
		"kind": Kind.THROWABLE,
		"starter": true,
		"unlimited": false,
		"cost": 0,
		"target": TargetType.RAGDOLL_OR_OPPONENT,
		"desc": "Splats target's face/screen and lowers rival accuracy for 1 turn.",
		"color": Color(0.85, 0.18, 0.14),
	},
	"red_brick": {
		"id": "red_brick",
		"name": "Red Brick",
		"kind": Kind.THROWABLE,
		"starter": true,
		"unlimited": false,
		"cost": 0,
		"target": TargetType.RAGDOLL_OR_OPPONENT,
		"desc": "Heavy impact! Staggers rival and whips the ragdoll violently.",
		"color": Color(0.68, 0.24, 0.18),
	},
	"frying_pan": {
		"id": "frying_pan",
		"name": "Cast-Iron Frying Pan",
		"kind": Kind.THROWABLE,
		"starter": false,
		"unlimited": false,
		"cost": 120,
		"target": TargetType.RAGDOLL_OR_OPPONENT,
		"desc": "Ear-ringing CLANG! Knocks 1 random ability item off target's tray.",
		"color": Color(0.22, 0.22, 0.25),
	},
	"cinderblock": {
		"id": "cinderblock",
		"name": "Cinderblock",
		"kind": Kind.THROWABLE,
		"starter": false,
		"unlimited": false,
		"cost": 180,
		"target": TargetType.RAGDOLL_OR_OPPONENT,
		"desc": "Heavy crunch! Cancels rival's item phase for their turn.",
		"color": Color(0.55, 0.56, 0.58),
	},
	"rubber_chicken": {
		"id": "rubber_chicken",
		"name": "Rubber Chicken",
		"kind": Kind.THROWABLE,
		"starter": false,
		"unlimited": false,
		"cost": 150,
		"target": TargetType.RAGDOLL_OR_OPPONENT,
		"desc": "Agonizing BWAWWK! Startles and flinches ALL opponents at once.",
		"color": Color(0.95, 0.85, 0.2),
	},
	"confetti_bomb": {
		"id": "confetti_bomb",
		"name": "Confetti Bomb",
		"kind": Kind.THROWABLE,
		"starter": false,
		"unlimited": false,
		"cost": 160,
		"target": TargetType.RAGDOLL_OR_OPPONENT,
		"desc": "Party horn POP! Blinding confetti obscures rival's view.",
		"color": Color(0.9, 0.35, 0.8),
	},
	"paper_airplane": {
		"id": "paper_airplane",
		"name": "Cursed Paper Airplane",
		"kind": Kind.THROWABLE,
		"starter": false,
		"unlimited": false,
		"cost": 140,
		"target": TargetType.RAGDOLL_OR_OPPONENT,
		"desc": "Fast laser dart! Sticks in forehead and exposes target's held items.",
		"color": Color(0.88, 0.84, 0.72),
	},
}


static func get_item(item_id: String) -> Dictionary:
	return ITEMS.get(item_id, {})


static func get_all_ids(kind_filter: int = -1) -> Array[String]:
	var out: Array[String] = []
	for id in ITEMS.keys():
		if kind_filter == -1 or ITEMS[id]["kind"] == kind_filter:
			out.append(id)
	return out


static func get_store_ids() -> Array[String]:
	var out: Array[String] = []
	for id in ITEMS.keys():
		if not ITEMS[id]["starter"]:
			out.append(id)
	return out


static func get_starter_ids(kind_filter: int = -1) -> Array[String]:
	var out: Array[String] = []
	for id in ITEMS.keys():
		if ITEMS[id]["starter"] and (kind_filter == -1 or ITEMS[id]["kind"] == kind_filter):
			out.append(id)
	return out
