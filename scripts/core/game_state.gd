class_name GameState
extends RefCounted

## Pure authoritative match state for Hangman: Friendslop Dungeon.
## Completely decoupled from 3D nodes so it can be headless-tested and replicated over RPCs later.

enum Mode { STANDARD, ENDLESS }
enum Phase { ROUND_SETUP, LETTER_PHASE, WORD_SOLVE_PHASE, TARGET_SELECT, ROUND_OVER, MATCH_OVER }

const MAX_LIMBS := 6
const MAX_ABILITY_SLOTS := 4
const MAX_THROWABLES_PER_ROUND := 3
const LETTER_TURN_SECONDS := 30.0
const SOLVE_TURN_SECONDS := 10.0
const ENDLESS_STREAK_FOR_LIFE := 10


class PlayerSeat extends RefCounted:
	var seat_index: int = 0
	var is_human: bool = false
	var personality_id: String = ""
	var display_name: String = "Player"
	var lives: int = 3
	var alive: bool = true
	var ability_items: Array[String] = []
	var throwables: Array[String] = []
	var inked_turns: int = 0
	var silenced_turns: int = 0
	var tomato_turns: int = 0
	var confetti_turns: int = 0
	var stagger_penalty: float = 0.0
	var item_phase_cancelled: bool = false
	var exposed_turns: int = 0
	var throw_coins_this_round: int = 0
	var last_attacker_seat: int = -1
	var correct_streak: int = 0
	var best_streak_this_run: int = 0
	var match_coins_earned: int = 0
	var scanned_vowels: int = -1

	func reset_round_status() -> void:
		inked_turns = 0
		silenced_turns = 0
		tomato_turns = 0
		confetti_turns = 0
		stagger_penalty = 0.0
		item_phase_cancelled = false
		exposed_turns = 0
		throw_coins_this_round = 0
		scanned_vowels = -1


var mode: int = Mode.STANDARD
var phase: int = Phase.ROUND_SETUP
var seats: Array[PlayerSeat] = []
var starting_lives: int = 3
var round_number: int = 0
var turn_index: int = 0
var turn_direction: int = 1 # 1 = clockwise, -1 = counter-clockwise
var last_life_loser_seat: int = 0
var pending_solver_seat: int = -1

var secret_word: String = ""
var category: String = ""
var clue: String = ""
var guessed_letters: Array[String] = []
var glued_letters: Array[String] = []
var limbs: int = 0
var double_trouble_active: bool = false
var letters_guessed_count: int = 0
var clue_revealed: bool = false

var letter_timer: float = LETTER_TURN_SECONDS
var solve_timer: float = SOLVE_TURN_SECONDS

var winner_seat: int = -1
var last_round_summary: String = ""


func get_seat(idx: int) -> PlayerSeat:
	if idx < 0 or idx >= seats.size():
		return null
	return seats[idx]


func get_active_seat() -> PlayerSeat:
	return get_seat(turn_index)


func get_alive_seats() -> Array[PlayerSeat]:
	var out: Array[PlayerSeat] = []
	for s in seats:
		if s.alive:
			out.append(s)
	return out


func get_alive_count() -> int:
	var c := 0
	for s in seats:
		if s.alive:
			c += 1
	return c


func get_human_seats() -> Array[PlayerSeat]:
	var out: Array[PlayerSeat] = []
	for s in seats:
		if s.is_human:
			out.append(s)
	return out


func get_alive_human_count() -> int:
	var c := 0
	for s in seats:
		if s.is_human and s.alive:
			c += 1
	return c


func get_alive_rivals(for_seat: int) -> Array[PlayerSeat]:
	var out: Array[PlayerSeat] = []
	for s in seats:
		if s.alive and s.seat_index != for_seat:
			out.append(s)
	return out


func can_cold_gamble() -> bool:
	return phase == Phase.LETTER_PHASE and letters_guessed_count == 0


func is_clue_visible() -> bool:
	return clue_revealed or limbs >= 4


static func normalize_phrase(text: String) -> String:
	var upper := text.to_upper().strip_edges()
	var cleaned := ""
	var prev_space := false
	for i in upper.length():
		var ch := upper[i]
		if ch >= "A" and ch <= "Z":
			cleaned += ch
			prev_space = false
		elif ch == " " and not prev_space and not cleaned.is_empty():
			cleaned += " "
			prev_space = true
	return cleaned.strip_edges()


func get_masked_chars() -> Array[String]:
	var out: Array[String] = []
	for i in secret_word.length():
		var ch := secret_word[i]
		if ch == " ":
			out.append(" ")
		elif guessed_letters.has(ch):
			out.append(ch)
		else:
			out.append("_")
	return out


func get_masked_display() -> String:
	var parts: Array[String] = []
	for i in secret_word.length():
		var ch := secret_word[i]
		if ch == " ":
			parts.append("  ")
		elif guessed_letters.has(ch):
			parts.append(ch)
		else:
			parts.append("_")
	return " ".join(parts)


func get_unguessed_secret_letters() -> Array[String]:
	var out: Array[String] = []
	for i in secret_word.length():
		var ch := secret_word[i]
		if ch >= "A" and ch <= "Z" and not guessed_letters.has(ch) and not out.has(ch):
			out.append(ch)
	return out


func get_available_keyboard_letters() -> Array[String]:
	var out: Array[String] = []
	var alphabet := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
	for i in alphabet.length():
		var ch := alphabet[i]
		if not guessed_letters.has(ch) and not glued_letters.has(ch):
			out.append(ch)
	return out


func is_word_solved() -> bool:
	return get_unguessed_secret_letters().is_empty() and not secret_word.is_empty()


func next_alive_seat(from_seat: int, dir: int = 0) -> int:
	if seats.is_empty():
		return 0
	var step := dir if dir != 0 else turn_direction
	var n := seats.size()
	var idx := from_seat
	for _i in n:
		idx = posmod(idx + step, n)
		if seats[idx].alive:
			return idx
	return from_seat
