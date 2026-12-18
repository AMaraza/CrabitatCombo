extends Node2D

const CARD_SCENE_PATH = "res://Gameplay/Feature/Scenes/Card.tscn"
const CARD_DATABASE_PATH = "res://card_database.gd"
const CARD_DRAW_SPEED = 0.3
const DECK_POSITION = [1325, 700]

@onready var count_label: Label = get_node_or_null("CountLabel")
# Reference to the CardMovement script to access the shared 'card_slots' array
@onready var card_movement = $"../CardMovement"
@onready var rule_validator = $"../RuleValidator"

var card_database
var discard_deck = []
var current_card = 0
var playing_deck = []

# Tracks if we are still dealing the setup card
var is_initial_deal: bool = true


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	card_database = preload(CARD_DATABASE_PATH)
	populate_deck()
	#populate_spoofed_deck()
	
	# Use deferred call to give other modes (like PlayerHand) a fram to initialize
	# their sizes and variables before drawing cards.
	deal_starting_hermit.call_deferred()


# Helper function to track the number of cards in deck
func update_deck_count() -> void:
	if count_label:
		count_label.text = str(playing_deck.size())


func deal_starting_hermit():
	var starting_hermit_crab_size = 1
	
	for i in range(starting_hermit_crab_size):
		# Wait so that dealing can be seen better
		await get_tree().create_timer(0.15).timeout
		
		# Find the first Hermit Crab card inside the playing deck
		var starting_hermit = null
		for card in playing_deck:
			if card is HermitCardData:
				starting_hermit = card
				break # Found one, stop searching
		
		# Enforce a safety check so it stops looping if the deck runs dry
		if playing_deck.size() > 0:
			# The initial setup card is drawn face up (face_down = false)
			draw_card(starting_hermit, false)
		else:
			print("Stopped dealing: Deck ran ouf of cards during setup!")
			break
	
	# Initial setup is complete. Any future clicks draw face down.
	is_initial_deal = false


func populate_deck():
	playing_deck.clear()
	
	var card_pools = [
		card_database.HERMIT_CRABS
	]
	
	for card_pool in card_pools:
		for card in card_pool:
			for i in range(card.number_in_deck):
				playing_deck.append(card)
			
	playing_deck.shuffle()
	update_deck_count()


func populate_spoofed_deck():
	playing_deck.clear()
	
	playing_deck.append(card_database.HERMIT_CRABS[19]) # Starting face-up crab: Australian
	playing_deck.append(card_database.HERMIT_CRABS[1])
	playing_deck.append(card_database.HERMIT_CRABS[2])
	update_deck_count()


func draw_card(card_drawn = null, face_down: bool = true):
	# If no slots are available, stop immediately
	var target_slot = find_empty_habitat_slot()
	if target_slot == null:
		print("Cannot draw: All habitat slots are full!")
		return # Exit the function completely and nothing happens
	
	# Check to make sure the deck itself isn't empty
	if playing_deck.size() == 0:
		print("Cannot draw: Aquarium deck empty")
		return # Exit the function completely and nothing happens
	
	# --- VALIDATE COMBO CONDITION IF CLICKED MANUALLY ---
	var valid_combo_card: Node2D = null
	if not is_initial_deal:
		# Find an available combo card instance that hasn't been used yet
		valid_combo_card = get_unused_combo_card_on_field()
		if valid_combo_card == null:
			print("Cannot draw: No unused combo card is currently slotted in the playing area!")
			return # Exit early, nothing happens
	
	# All checks passed! Now safe to consume the combo draw
	if valid_combo_card != null:
		# Mark this specific card as used before proceeding with the draw
		valid_combo_card.has_used_combo_draw = true
		rule_validator.show_event_feedback("Used " + valid_combo_card.card_data.card_name + " to draw an Aquarium card!")

	# If no specific card was passed, default to drawing the top card
	if card_drawn == null:
		card_drawn = playing_deck[0]
	
	# Proceed with drawing since it is verified that a slot is open
	playing_deck.erase(card_drawn)
	
	# --- SAFE ACCESS CARD TYPE AND NUMBER ---
	var type_name = "HERMIT_CRAB"
	if card_drawn is HermitCardData:
		print("Successfully drew card: ", card_drawn.card_name, " | Type: ", type_name, 
	 " | Hermit Crab Order Number: ", card_drawn.order_numer)
	# -----------------------------
	
	# If last card drawn from the deck, disable deck
	if playing_deck.size() == 0:
		var col_shape = get_node_or_null("Area2D/CollisionShape2D")
		if col_shape:
			col_shape.disabled = true
		
		var deck_sprite = get_node_or_null("AquariumDeckImage") 
		if deck_sprite:
			deck_sprite.visible = false
	
	# Instantiate visual card representation
	var card_scene = preload(CARD_SCENE_PATH)
	var new_card = card_scene.instantiate()
	new_card.card_data = card_drawn
	
	# Apply visibility rule right away before moving the card (animate = false on spawn)
	new_card.set_face_down(face_down, false)
	
	# Draw from the deck location set at the const DECK_POSITION
	new_card.global_position = Vector2(DECK_POSITION[0], DECK_POSITION[1])
	
	# Use the image from the card JUST drawn
	new_card.card_image.texture = card_drawn.card_image

	$"../CardMovement".add_child(new_card)
	new_card.name = "Card"
	
	# --- ROUTING LOGIC TO HABITAT SLOT ---
	# Lock the slot and lock the card into position
	target_slot.card_in_slot = true
	target_slot.card = new_card # Link the physical card to the slot
	new_card.card_in_slot = target_slot
	
	# Check what hermit crab is revealed for possible extra playing slot
	if not face_down:
		var hermit_mgr = get_node_or_null("../HermitAbilityManager")
		if hermit_mgr:
			hermit_mgr.on_hermit_revealed(new_card)
	
	# Animate/snap the card directly to the slot position
	var tween = get_tree().create_tween()
	# Match the field scale used when card is placed
	var field_scale = $"../CardMovement".PLAYING_FIELD_SCALE
	
	tween.parallel().tween_property(new_card, "position", target_slot.position, CARD_DRAW_SPEED)
	tween.parallel().tween_property(new_card, "scale", Vector2(field_scale, field_scale), CARD_DRAW_SPEED)

	# Turn off card collision so it acts like a placed card
	# --- Commented out so that habitat cards can still be hovered over and clicked ---
	# new_card.get_node("Area2D/CollisionShape2D").disabled = true
	
	update_deck_count()
	rule_validator.refresh_board_visuals()


func find_empty_habitat_slot():
	# Loop through its children to find a matching empty habitat slot
	for slot in $"../HabitatArea".get_children():
		# Checks if slot has a variable called "habitat_slot" in it, 
		# that it is habitat slot, and no card is already assigned
		if "habitat_slot" in slot and slot.habitat_slot and not slot.card_in_slot:
			return slot
	return null


# Returns the physical Card node if an unused combo exists, otherwise returns null
func get_unused_combo_card_on_field() -> Node2D:
	if card_movement and card_movement.card_slots:
		for slot in card_movement.card_slots:
			if slot.card != null and "card_data" in slot.card and slot.card.card_data:
				# CardType.COMBO_CARD is index 1, and check our new instance flag
				if slot.card.card_data.card_type == 1 and not slot.card.has_used_combo_draw:
					return slot.card # Return the actual Card instance node
	return null


# Triggered whenever the user clicks on the physical deck Area2D
func _on_deck_clicked():
	# Since setup is over, is_initial_deal is false, drawing face down automatically
	draw_card(null, !is_initial_deal)
