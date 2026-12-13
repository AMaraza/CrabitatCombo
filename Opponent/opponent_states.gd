
extends Node

# ============================================================
# CARD TYPES
# ============================================================

const CRABITAT = 0
const COMBO = 1
const ABILITY = 2
const TRAP = 3
const AQUARIUM = 4
const HERMIT_CRAB = 5


# ============================================================
# STATE MACHINE
# ============================================================

enum AIState {
	START_TURN,
	EVALUATE_HAND,
	PLAY_CRABITAT,
	PLAY_COMBO,
	DRAW_AQUARIUM,
	FLIP_AQUARIUM,
	ACTIVATE_ABILITY,
	END_TURN
}

var current_state: AIState = AIState.START_TURN


# ============================================================
# AI CONFIGURATION
# ============================================================

@export var starting_action_points: int = 2

var action_points: int = 0


# ============================================================
# AI HAND
# ============================================================

var hand: Array = [
	{"name": "Play Sand", "type": CRABITAT},
	{"name": "Coconut Fiber", "type": CRABITAT},
	{"name": "Substrate", "type": COMBO},
	{"name": "Aquarium Card 1", "type": AQUARIUM},
	{"name": "Aquarium Card 2", "type": AQUARIUM},
	{"name": "Chirping Crab", "type": ABILITY},
	{"name": "Trap Card", "type": TRAP}
]


# ============================================================
# AI PLAYING AREA
# ============================================================

var crabitat_cards_in_play: int = 0
var combo_cards_in_play: int = 0
var aquarium_cards_in_play: int = 0
var revealed_hermit_crabs: int = 0

var face_down_aquariums: int = 0


# ============================================================
# INITIALIZATION
# ============================================================

func _ready():
	print("\n========================================")
	print("       CRABITAT COMBO - AI TURN")
	print("========================================\n")

	print("AI Starting Hand:")

	for card in hand:
		print(" - ", card.name)

	print("\n========================================\n")


# ============================================================
# MAIN STATE MACHINE
# ============================================================

func _process(_delta):
	match current_state:

		AIState.START_TURN:
			start_turn()

		AIState.EVALUATE_HAND:
			evaluate_hand()

		AIState.PLAY_CRABITAT:
			play_crabitat()

		AIState.PLAY_COMBO:
			play_combo()

		AIState.DRAW_AQUARIUM:
			draw_aquarium()

		AIState.FLIP_AQUARIUM:
			flip_aquarium()

		AIState.ACTIVATE_ABILITY:
			activate_ability()

		AIState.END_TURN:
			end_turn()


# ============================================================
# START TURN
# ============================================================

func start_turn():
	print("\n[AI] Starting turn.")

	action_points = starting_action_points

	print("[AI] Action Points: ", action_points)

	current_state = AIState.EVALUATE_HAND


# ============================================================
# EVALUATE HAND
# ============================================================

func evaluate_hand():

	print("\n[AI] Evaluating hand...")

	# Priority 1: Establish habitat.
	if find_card(CRABITAT) != -1:
		print("[AI] Decision: Play a Crabitat card.")
		current_state = AIState.PLAY_CRABITAT
		return

	# Priority 2: Establish valid combos.
	if find_card(COMBO) != -1 and can_play_combo():
		print("[AI] Decision: Play a Combo card.")
		current_state = AIState.PLAY_COMBO
		return

	# Priority 3: Draw an Aquarium card.
	if find_card(AQUARIUM) != -1 and can_draw_aquarium():
		print("[AI] Decision: Draw an Aquarium card.")
		current_state = AIState.DRAW_AQUARIUM
		return

	# Priority 4: Reveal a Hermit Crab.
	if face_down_aquariums > 0 and can_flip_aquarium():
		print("[AI] Decision: Flip an Aquarium card.")
		current_state = AIState.FLIP_AQUARIUM
		return

	# Priority 5: Activate available abilities.
	if find_card(ABILITY) != -1 and revealed_hermit_crabs > 0:
		print("[AI] Decision: Activate a Hermit Crab ability.")
		current_state = AIState.ACTIVATE_ABILITY
		return

	# No more valid actions.
	print("[AI] No more valid actions available.")
	current_state = AIState.END_TURN


# ============================================================
# PLAY CRABITAT
# ============================================================

func play_crabitat():

	var index = find_card(CRABITAT)

	if index == -1:
		current_state = AIState.EVALUATE_HAND
		return

	var card = hand[index]

	print("\n[AI] Playing Crabitat: ", card.name)

	hand.remove_at(index)

	crabitat_cards_in_play += 1

	print("[AI] Crabitat cards in habitat: ",
		crabitat_cards_in_play)

	current_state = AIState.EVALUATE_HAND


# ============================================================
# COMBO VALIDATION
# ============================================================

func can_play_combo() -> bool:

	# SAMPLE RULE:
	# Each Combo requires two previously unused Crabitat cards.
	#
	# Replace this with actual Crabitat matching rules later.

	var required_crabitats = (combo_cards_in_play + 1) * 2

	return crabitat_cards_in_play >= required_crabitats


# ============================================================
# PLAY COMBO
# ============================================================

func play_combo():

	var index = find_card(COMBO)

	if index == -1 or not can_play_combo():
		current_state = AIState.EVALUATE_HAND
		return

	var card = hand[index]

	print("\n[AI] Playing Combo: ", card.name)

	hand.remove_at(index)

	combo_cards_in_play += 1

	print("[AI] Valid Combo established.")
	print("[AI] Combos in play: ", combo_cards_in_play)

	current_state = AIState.EVALUATE_HAND


# ============================================================
# AQUARIUM VALIDATION
# ============================================================

func can_draw_aquarium() -> bool:

	# First Aquarium is free.
	if aquarium_cards_in_play == 0:
		return true

	# Additional Aquariums require:
	# 1. One Combo per Aquarium already in play.
	# 2. One available action point.

	if combo_cards_in_play < aquarium_cards_in_play:
		print("[AI] Cannot draw Aquarium: Insufficient Combos.")
		return false

	if action_points < 1:
		print("[AI] Cannot draw Aquarium: Insufficient AP.")
		return false

	return true


# ============================================================
# DRAW AQUARIUM
# ============================================================

func draw_aquarium():

	if not can_draw_aquarium():
		current_state = AIState.EVALUATE_HAND
		return

	var index = find_card(AQUARIUM)

	if index == -1:
		current_state = AIState.EVALUATE_HAND
		return

	var card = hand[index]

	print("\n[AI] Drawing Aquarium: ", card.name)

	hand.remove_at(index)

	# Additional Aquarium draws cost one AP.
	if aquarium_cards_in_play > 0:
		action_points -= 1
		print("[AI] Spent 1 AP drawing Aquarium.")

	aquarium_cards_in_play += 1
	face_down_aquariums += 1

	print("[AI] Aquariums in play: ",
		aquarium_cards_in_play)

	print("[AI] Remaining AP: ", action_points)

	current_state = AIState.EVALUATE_HAND


# ============================================================
# AQUARIUM FLIP VALIDATION
# ============================================================

func can_flip_aquarium() -> bool:

	# First revealed Hermit Crab is free.
	if revealed_hermit_crabs == 0:
		return true

	# Subsequent flips cost one AP.
	return action_points >= 1


# ============================================================
# FLIP AQUARIUM
# ============================================================

func flip_aquarium():

	if face_down_aquariums <= 0 or not can_flip_aquarium():
		current_state = AIState.EVALUATE_HAND
		return

	print("\n[AI] Flipping Aquarium card.")

	# Subsequent Hermit Crab reveals cost one AP.
	if revealed_hermit_crabs > 0:
		action_points -= 1
		print("[AI] Spent 1 AP flipping Aquarium.")

	face_down_aquariums -= 1
	revealed_hermit_crabs += 1

	print("[AI] Hermit Crab revealed!")
	print("[AI] Revealed Hermit Crabs: ",
		revealed_hermit_crabs)

	print("[AI] Remaining AP: ", action_points)

	current_state = AIState.EVALUATE_HAND


# ============================================================
# HERMIT CRAB ABILITIES
# ============================================================

func activate_ability():

	var index = find_card(ABILITY)

	if index == -1 or revealed_hermit_crabs == 0:
		current_state = AIState.EVALUATE_HAND
		return

	var card = hand[index]

	print("\n[AI] Activating ability: ", card.name)

	# Placeholder ability resolution.
	# Actual ability effects will be implemented later.

	print("[AI] Ability requirements satisfied.")
	print("[AI] Ability effect simulated successfully.")

	hand.remove_at(index)

	current_state = AIState.EVALUATE_HAND


# ============================================================
# HAND SEARCH
# ============================================================

func find_card(card_type: int) -> int:

	for i in range(hand.size()):

		if hand[i].type == card_type:
			return i

	return -1


# ============================================================
# END TURN
# ============================================================

func end_turn():

	print("\n========================================")
	print("              AI TURN END")
	print("========================================")

	print("\nRemaining Hand:")

	for card in hand:
		print(" - ", card.name)

	print("\nFinal Board State:")

	print("Crabitat Cards: ", crabitat_cards_in_play)
	print("Combo Cards: ", combo_cards_in_play)
	print("Aquarium Cards: ", aquarium_cards_in_play)
	print("Revealed Hermit Crabs: ", revealed_hermit_crabs)
	print("Face-Down Aquariums: ", face_down_aquariums)

	print("\nRemaining Action Points: ", action_points)

	print("\n[AI] Turn completed successfully.")

	set_process(false)
