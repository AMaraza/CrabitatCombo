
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
	{"name": "Chirping Crab", "type": ABILITY},
	{"name": "Trap Card", "type": TRAP}
]


# ============================================================
# AQUARIUM DECK
# ============================================================

var aquarium_deck: Array = [
	{"name": "Aquarium 1"},
	{"name": "Aquarium 2"},
	{"name": "Aquarium 3"},
	{"name": "Aquarium 4"},
	{"name": "Aquarium 5"}
]


# ============================================================
# PLAYING AREA
# ============================================================

var crabitat_cards_in_play: int = 0
var combo_cards_in_play: int = 0

# Starting Aquarium and Hermit Crab are already revealed.
var aquarium_cards_in_play: int = 1
var face_down_aquariums: int = 0
var revealed_hermit_crabs: int = 1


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

	print("\nStarting Board:")
	print("Aquariums: ", aquarium_cards_in_play)
	print("Revealed Hermit Crabs: ", revealed_hermit_crabs)

	print("\nAquarium Deck: ", aquarium_deck.size(), " cards")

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
# EVALUATE AVAILABLE ACTIONS
# ============================================================

func evaluate_hand():

	print("\n[AI] Evaluating available actions...")

	# Priority 1: Play Crabitat cards.
	if find_card(CRABITAT) != -1:
		print("[AI] Decision: Play Crabitat card.")
		current_state = AIState.PLAY_CRABITAT
		return

	# Priority 2: Play valid Combo cards.
	if find_card(COMBO) != -1 and can_play_combo():
		print("[AI] Decision: Play Combo card.")
		current_state = AIState.PLAY_COMBO
		return

	# Priority 3: Consider drawing an Aquarium.
	if can_draw_aquarium():
		print("[AI] Decision: Draw Aquarium card.")
		current_state = AIState.DRAW_AQUARIUM
		return

	# Priority 4: Consider flipping an Aquarium.
	if can_flip_aquarium():
		print("[AI] Decision: Reveal Hermit Crab.")
		current_state = AIState.FLIP_AQUARIUM
		return

	# Priority 5: Activate available abilities.
	if find_card(ABILITY) != -1 and revealed_hermit_crabs > 0:
		print("[AI] Decision: Activate Hermit Crab ability.")
		current_state = AIState.ACTIVATE_ABILITY
		return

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
	# Each Combo requires two previously unused
	# Crabitat cards.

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
# AQUARIUM DRAW VALIDATION
# ============================================================

func can_draw_aquarium() -> bool:

	if aquarium_deck.is_empty():
		return false

	# Every additional Aquarium requires one Combo
	# per Aquarium already in the habitat.

	if combo_cards_in_play < aquarium_cards_in_play:
		print("[AI] Cannot draw Aquarium: Insufficient Combos.")
		return false

	# Every additional Aquarium costs one AP.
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

	print("\n[AI] Drawing Aquarium from deck.")

	var card = aquarium_deck.pop_front()

	# All Aquarium draws during gameplay cost one AP.
	action_points -= 1

	# Place Aquarium face-down in habitat.
	face_down_aquariums += 1
	aquarium_cards_in_play += 1

	print("[AI] Placed ", card.name, " face-down in habitat.")

	print("[AI] Aquariums in play: ", aquarium_cards_in_play)
	print("[AI] Remaining AP: ", action_points)

	current_state = AIState.EVALUATE_HAND


# ============================================================
# AQUARIUM FLIP VALIDATION
# ============================================================

func can_flip_aquarium() -> bool:

	if face_down_aquariums <= 0:
		return false

	# Starting Hermit Crab is already revealed.
	# Every subsequent flip costs one AP.

	return action_points >= 1


# ============================================================
# FLIP AQUARIUM
# ============================================================

func flip_aquarium():

	if not can_flip_aquarium():
		current_state = AIState.EVALUATE_HAND
		return

	print("\n[AI] Flipping Aquarium card.")

	action_points -= 1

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

	print("\nAquarium Deck Remaining: ", aquarium_deck.size())
	print("Remaining Action Points: ", action_points)

	print("\n[AI] Turn completed successfully.")

	set_process(false)
