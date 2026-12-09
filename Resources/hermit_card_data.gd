extends Resource

class_name HermitCardData

enum AbilityTrigger {
	ACTIVATED,			# Player clicks the revealed Hermit Crab on their turn (Australian, Blueberry)
	START_OF_TURN,		# Triggers automatically at the start of turn before drawing (Cavipe, Ecuadorian)
	PASSIVE,			# Ongoing rule bonus while revealed (Purple Pincher, Ruggie)
	REACTIVE			# Triggers when a specific event happens (Strawberry)
}

@export var card_name: String
@export var number_in_deck: int
@export var actions_to_play: int
@export var order_numer: int
@export var card_image: Texture2D

# Dual-side properties
@export var aquarium_side_name: String = "Aquarium Card"
@export var aquarium_side_image: Texture2D

# --- Hermit Crab Ability Properties ---
@export_multiline var ability_description: String = ""
@export var ability_trigger: AbilityTrigger = AbilityTrigger.ACTIVATED
@export var once_per_turn: bool = true
@export var ability_id: String = ""
# "australian", "blueberry", "cavipe", "ecuadorian", "purple_pincher", "ruggie", "strawberry"
