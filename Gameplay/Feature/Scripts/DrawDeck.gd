extends Node2D

const CARD_SCENE_PATH = "res://Gameplay/Feature/Scenes/Card.tscn"
const CARD_DATABASE_PATH = "res://card_database.gd"
const CARD_DRAW_SPEED = 0.3
const DECK_POSITION = [1100, 700]
const MAX_HAND_SIZE: int = 6

var card_database
var discard_deck = []
#var current_card = 0
var playing_deck = []

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	card_database = preload(CARD_DATABASE_PATH)
	#populate_deck()
	populate_spoofed_deck()
	
	# Use deferred call to give other modes (like PlayerHand) a fram to initialize
	# their sizes and variables before drawing cards.
	deal_starting_hand.call_deferred()


func deal_starting_hand():
	var starting_hand_size = 6
	
	#print("Dealing starting hand of ", starting_hand_size, " cards...")
	
	for i in range(starting_hand_size):
		# Wait so that dealing can be seen better
		await get_tree().create_timer(0.15).timeout
		# Enforce a safety check so it stops looping if the deck runs dry
		if playing_deck.size() > 0:
			draw_card()
		else:
			#print("Stopped dealing: Deck ran ouf of cards during setup!")
			break


func refill_hand_to_limit() -> void:
	var player_hand = $"../PlayerHand"
	if not player_hand:
		return
	
	var cards_needed: int = MAX_HAND_SIZE - player_hand.player_hand.size()
	
	if cards_needed <= 0:
		return
	
	for i in range(cards_needed):
		await get_tree().create_timer(0.15).timeout
		if playing_deck.size() > 0:
			draw_card()
		else:
			# Deck empty
			break


func populate_deck():
	playing_deck.clear()
	
	var card_pools = [
		card_database.CRABITAT_CARDS,
		card_database.COMBO_CARDS,
		card_database.ABILITY_CARDS,
		card_database.TRAP_CARDS
	]
	
	for card_pool in card_pools:
		for card in card_pool:
			for i in range(card.number_in_deck):
				playing_deck.append(card)
			
	playing_deck.shuffle()
	
func populate_spoofed_deck():
	playing_deck.clear()
	
	playing_deck.append(card_database.CRABITAT_CARDS[13])
	playing_deck.append(card_database.CRABITAT_CARDS[1])
	playing_deck.append(card_database.CRABITAT_CARDS[4])
	playing_deck.append(card_database.CRABITAT_CARDS[11])
	playing_deck.append(card_database.COMBO_CARDS[6])
	playing_deck.append(card_database.COMBO_CARDS[7])
	playing_deck.append(card_database.CRABITAT_CARDS[0])


func draw_card():
	var current_player_script = GameManager.players[GameManager.player_turn]
	
	var card_drawn: CardData = playing_deck[0]
	playing_deck.erase(card_drawn)
	
	# --- ACCESS CARD TYPE TEST ---
	#var type_index = card_drawn.card_type
	#var type_name = CardData.CardType.keys()[type_index]
	#print("Successfully drew card: ", card_drawn.card_name, " | Type: ", type_name)
	# -----------------------------
	
	# If last card drawn from the deck, disable deck
	if playing_deck.size() == 0:
		$Area2D/CollisionShape2D.disabled = true
		$DrawDeckImage.visible = false
	
	# Instantiate visual card representation
	var card_scene = preload(CARD_SCENE_PATH)
	var new_card = card_scene.instantiate()
	new_card.card_data = card_drawn
	new_card.z_index = 500 # Render above playing field cards while flying to hand
	
	# Start face-down on the deck without playing a flip animation yet
	new_card.set_face_down(true, false)
	
	# Draw from the deck location set at the const DECK_POSITION
	new_card.global_position = Vector2(DECK_POSITION[0], DECK_POSITION[1])
	
	## Use the image from the card JUST drawn
	#new_card.card_image.texture = card_drawn.card_image

	$"../CardMovement".add_child(new_card)
	new_card.name = "Card"
	$"../PlayerHand".add_card_to_hand(new_card, CARD_DRAW_SPEED)
	current_player_script.cards_in_hand += 1
	
	# Flip to the front side as the card lands in the player's hand
	get_tree().create_timer(CARD_DRAW_SPEED).timeout.connect(func():
		if is_instance_valid(new_card):
			new_card.z_index = 10
			new_card.set_face_down(false, true)
	)
	#var max_cards = playing_deck.size()
	#
	#if current_card < max_cards - 1:
		##print(playing_deck[current_card])
		#current_card += 1
		#discard_deck.append(playing_deck[current_card])
	#else:
		#print("deck empty")
		#current_card = 0
