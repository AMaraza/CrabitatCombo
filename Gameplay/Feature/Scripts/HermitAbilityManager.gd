extends Node2D

@onready var turn_manager = $"../TurnManager"
@onready var action_points = $"../ActionPoints"
@onready var card_movement = $"../CardMovement"
@onready var player_hand = $"../PlayerHand"
@onready var draw_deck = $"../DrawDeck"
@onready var habitat_area = $"../HabitatArea"
@onready var rule_validator = $"../RuleValidator"
@onready var main_discard_slot = $"../DiscardPiles/MainDeckDiscard"
@onready var choice_panel = get_node_or_null("../CanvasLayer/TargetSelectorPanel")
@onready var prompt_label: Label = get_node_or_null("../CanvasLayer/TargetSelectorPanel/VBoxContainer/PromptLabel")
@onready var button_container: Container = get_node_or_null("../CanvasLayer/TargetSelectorPanel/VBoxContainer/ButtonContainer")

# Stores { "card": Node2D, "owner": String } shared across all references
static var discard_stack: Array[Dictionary] = []

# Allows direct card selection for abilities that call for picking a card from your hand
var pending_hand_selection: Callable = Callable()

## Mostly for using the ability from blueberry or use with australian
#func _ready() -> void:
	## Temporary test helper: pre-populate discard pile with a Bot-owned card
	#spawn_spoofed_discard_cards.call_deferred()


func spawn_spoofed_discard_cards() -> void:
	if not card_movement:
		print("Spoof Discard Error: card_movement is null")
		return
		
	var discard_node = main_discard_slot
	if not discard_node:
		discard_node = card_movement.get_node_or_null("../DiscardPiles/MainDeckDiscard")
	if not discard_node:
		print("Spoof Discard Error: MainDeckDiscard node not found!")
		return
		
	var db = preload("res://card_database.gd")
	var card_scene = preload("res://Gameplay/Feature/Scenes/Card.tscn")
	
	# Spawn 1 Bot-owned card on top of the discard pile so Blueberry can draw it
	var test_card = card_scene.instantiate()
	test_card.card_data = db.CRABITAT_CARDS[2] # e.g., Cholla Wood
	test_card.position = discard_node.position
	test_card.scale = Vector2(card_movement.CARD_NORMAL_SCALE, card_movement.CARD_NORMAL_SCALE)
	card_movement.discard_z_index_tracker += 1
	test_card.z_index = card_movement.discard_z_index_tracker
	test_card.card_in_slot = discard_node
	
	card_movement.add_child(test_card)
	test_card.get_node("Area2D/CollisionShape2D").disabled = true
	print("Spoofed discard card spawned: ", test_card.card_data.card_name)
	
	# Register as "BOT" so Blueberry recognizes it wasn't placed by you
	register_discarded_card(test_card, "BOT")


# Register discarded cards so Australian & Blueberry can inspect the top of the discard pile
func register_discarded_card(card: Node2D, owner_id: String = "") -> void:
	if not is_instance_valid(card):
		return
	# Remove existing entry if re-discarded so it moves cleanly to the top
	for i in range(discard_stack.size() - 1, -1, -1):
		if discard_stack[i]["card"] == card:
			discard_stack.remove_at(i)
			
	if owner_id == "":
		owner_id = "PLAYER" if (turn_manager and turn_manager.current_turn == turn_manager.TurnOwner.PLAYER) else "BOT"
		
	discard_stack.append({ "card": card, "owner": owner_id })


# Reset per-turn cooldowns & update ready outlines at the start of a player's turn
func on_turn_started() -> void:
	if not habitat_area:
		return
	for slot in habitat_area.get_children():
		if "habitat_slot" in slot and slot.habitat_slot and is_instance_valid(slot.card):
			slot.card.has_used_ability_this_turn = false
	refresh_hermit_indicators()


# Updates cyan outlines on all revealed Hermit Crabs that can currently be activated
func refresh_hermit_indicators() -> void:
	if not habitat_area:
		return
	for slot in habitat_area.get_children():
		if "habitat_slot" in slot and slot.habitat_slot and is_instance_valid(slot.card):
			var crab = slot.card
			if crab.is_face_down or not (crab.card_data is HermitCardData):
				crab.set_hermit_ability_ready(false)
				continue
			var data: HermitCardData = crab.card_data
			var can_click = (data.ability_trigger == HermitCardData.AbilityTrigger.ACTIVATED) and not crab.has_used_ability_this_turn
			crab.set_hermit_ability_ready(can_click)


# Called when a Hermit Crab is flipped face_up (adopted)
func on_hermit_revealed(crab_card: Node2D) -> void:
	if not is_instance_valid(crab_card) or not (crab_card.card_data is HermitCardData):
		return
	var data: HermitCardData = crab_card.card_data
	
	# Passive: Ruggie unlocks 1 extra Crabitat slot on the table
	if data.ability_id == "ruggie":
		unlock_extra_field_slot()
		rule_validator.show_event_feedback("Ruggie Passive Active: +1 Crabitat Slot on the table!")
	elif data.ability_id == "purple_pincher":
		rule_validator.show_event_feedback("Purple Pincher Passive Active: Max hand size +1!")
	
	refresh_hermit_indicators()


# --- VALIDATE & ACTIVATE CLICKED HERMIT CRAB ABILITY ---
func try_activate_crab_ability(crab_card: Node2D) -> void:
	if turn_manager and not turn_manager.is_player_turn():
		return
	if crab_card.is_face_down:
		rule_validator.show_rejection_feedback("Adopt (reveal) this Hermit Crab before using its ability!")
		return
	if not (crab_card.card_data is HermitCardData):
		return
	
	var data: HermitCardData = crab_card.card_data
	if data.ability_trigger != HermitCardData.AbilityTrigger.ACTIVATED:
		rule_validator.show_event_feedback(data.card_name + "'s ability is " + data.ability_description, Color(0.4, 0.95, 1.0), 3.0)
		return
	if data.once_per_turn and crab_card.has_used_ability_this_turn:
		rule_validator.show_rejection_feedback(data.card_name + "'s ability was already used this turn!")
		return
	
	match data.ability_id:
		"australian":
			_activate_australian(crab_card)
		"blueberry":
			_activate_blueberry(crab_card)
		_:
			rule_validator.show_rejection_feedback("Ability ID not configured on " + data.card_name)


# AUSTRALIAN: Discard a Crabitat card and replace it with the top Crabitat card in the discard pile
func _activate_australian(crab_card: Node2D) -> void:
	var top_discard_crabitat: Node2D = null
	for i in range(discard_stack.size() - 1, - 1, - 1):
		var entry = discard_stack[i]
		var c = entry["card"]
		if is_instance_valid(c) and c.card_data and c.card_data.card_type == CardData.CardType.CRABITAT_CARD:
			top_discard_crabitat = c
			break
	
	if top_discard_crabitat == null:
		rule_validator.show_rejection_feedback("No Crabitat card in the discard pile to swap with!")
		return
	
	# Verify the player has at least 1 Crabitat card in hand before entering selection mode
	var has_hand_crabitat: bool = false
	for c in player_hand.player_hand:
		if is_instance_valid(c) and c.card_data and c.card_data.card_type == CardData.CardType.CRABITAT_CARD:
			has_hand_crabitat = true
			break
			
	if not has_hand_crabitat:
		rule_validator.show_rejection_feedback("You need a Crabitat card in your hand to swap!")
		return
		
	_prompt_australian_hand_pick(crab_card, top_discard_crabitat)


func _prompt_australian_hand_pick(crab_card: Node2D, top_discard_crabitat: Node2D) -> void:
	start_hand_card_selection(
		"Australian: Click a Crabitat card in your hand to swap with " + top_discard_crabitat.card_data.card_name + " (or Cancel).",
		func(chosen_card: Node2D):
			# Validate that the clicked hand card is actually a Crabitat card
			if not is_instance_valid(chosen_card) or chosen_card.card_data == null or chosen_card.card_data.card_type != CardData.CardType.CRABITAT_CARD:
				rule_validator.show_rejection_feedback("Must select a Crabitat card from your hand!")
				_prompt_australian_hand_pick(crab_card, top_discard_crabitat)
				return
				
			crab_card.has_used_ability_this_turn = true
			refresh_hermit_indicators()
			
			# Discard chosen hand card
			player_hand.remove_card_from_hand(chosen_card)
			card_movement.animate_card_to_discard(chosen_card)
			
			# Retrieve top Crabitat card from discard pile into hand
			for i in range(discard_stack.size() - 1, -1, -1):
				if discard_stack[i]["card"] == top_discard_crabitat:
					discard_stack.remove_at(i)
					break
					
			top_discard_crabitat.card_in_slot = null
			var col = top_discard_crabitat.get_node_or_null("Area2D/CollisionShape2D")
			if col:
				col.disabled = false
			top_discard_crabitat.z_index = 10
			player_hand.add_card_to_hand(top_discard_crabitat, card_movement.CARD_DEFAULT_SPEED)
			rule_validator.show_event_feedback("Australian: Swapped for " + top_discard_crabitat.card_data.card_name + "!"),
		func():
			pass,
		"Cancel"
	)


# BLUEBERRY: Choose to draw 1 card from the top of the discard pile
func _activate_blueberry(crab_card: Node2D) -> void:
	while not discard_stack.is_empty() and not is_instance_valid(discard_stack.back()["card"]):
		discard_stack.pop_back()
	
	if discard_stack.is_empty():
		rule_validator.show_rejection_feedback("The discard pile is empty!")
		return
	
	var top_entry: Dictionary = discard_stack.back()
	var top_card: Node2D = top_entry["card"]
	
	# Enforce rule: cannot draw a card placed by yourself when opponents are active
	if top_entry["owner"] == "PLAYER":
		rule_validator.show_rejection_feedback("Blueberry can only draw the top discard card if it wasn't placed by you!")
		return
		
	var options: Array[Dictionary] = [
		{
			"label": "Draw " + top_card.card_data.card_name + " from Discard",
			"callback": func():
				crab_card.has_used_ability_this_turn = true
				refresh_hermit_indicators()
				discard_stack.pop_back()
				top_card.card_in_slot = null
				var col = top_card.get_node_or_null("Area2D/CollisionShape2D")
				if col:
					col.disabled = false
				top_card.z_index = 10
				player_hand.add_card_to_hand(top_card, card_movement.CARD_DEFAULT_SPEED)
				rule_validator.show_event_feedback("Blueberry: Drew " + top_card.card_data.card_name + " from discard!")},
			{ "label": "Cancel", "callback": func(): pass }
	]
	_show_choice_popup("Blueberry: Draw top discard card (" + top_card.card_data.card_name + ")?", options)


# --- START OF TURN TRIGGERS (CAVIPE & ECUADORIAN) ---
func process_start_of_turn_abilities(on_complete: Callable) -> void:
	var has_cavipe = _has_revealed_crab("cavipe")
	var has_ecuadorian = _has_revealed_crab("ecuadorian")
	
	# Chain Ecuadorian (peek top deck) -> Cavipe (discard before drawing) -> Refill Hand
	if has_ecuadorian and draw_deck and draw_deck.playing_deck.size() > 0:
		_prompt_ecuadorian(func():
			if has_cavipe and player_hand and not player_hand.player_hand.is_empty():
				_prompt_cavipe(on_complete)
			else:
				on_complete.call()
		)
	elif has_cavipe and player_hand and not player_hand.player_hand.is_empty():
		_prompt_cavipe(on_complete)
	else:
		on_complete.call()


# ECUADORIAN: Look at top card of Draw Deck and choose to place it on bottom before drawing
func _prompt_ecuadorian(next_step: Callable) -> void:
	var top_card_data: CardData = draw_deck.playing_deck[0]
	var options: Array[Dictionary] = [
		{
			"label": "Keep on Top",
			"callback": func():
				rule_validator.show_event_feedback("Ecuadorian: Kept " + top_card_data.card_name + " on top.")
				next_step.call()},
		{
			"label": "Move to Bottom",
			"callback": func():
				draw_deck.playing_deck.remove_at(0)
				draw_deck.playing_deck.append(top_card_data)
				rule_validator.show_event_feedback("Ecuadorian: Moved " + top_card_data.card_name + " to bottom of deck.")
				next_step.call()}
	]
	_show_choice_popup("Ecuadorian Ability: Top Card of Draw Deck", options, top_card_data.card_image)


# CAVIPE: Choose to discard 1 card at the start of your turn before drawing
func _prompt_cavipe(next_step: Callable) -> void:
	start_hand_card_selection(
		"Cavipe Ability: Click a card in your hand to discard before drawing (or Skip).",
		func(chosen_card: Node2D):
			player_hand.remove_card_from_hand(chosen_card)
			card_movement.animate_card_to_discard(chosen_card)
			rule_validator.show_event_feedback("Cavipe: Discarded " + chosen_card.card_data.card_name + " before drawing.")
			next_step.call(),
		func():
			next_step.call(),
		"Skip Discard"
	)


# --- PASSIVES (PURPLE PINCHER & RUGGIE) ---
func get_bonus_hand_size() -> int:
	return _count_revealed_crab("purple_pincher")


func unlock_extra_field_slot() -> void:
	if not card_movement:
		print("Ruggie Error: card_movement not found!")
		return
		
	var active_slots = card_movement.get_active_playing_field_slots()
	if active_slots.is_empty():
		return
		
	# Sort left-to-right so we grab the rightmost slot as our template
	active_slots.sort_custom(func(a, b): return a.position.x < b.position.x)
	var template = active_slots.back()
	
	var new_slot = template.duplicate()
	new_slot.name = "ExtraCrabitatSlot_" + str(active_slots.size() + 1)
	new_slot.card = null
	new_slot.card_in_slot = false
	new_slot.visible = true
	# Place it one spacing unit to the right of the last slot so sort_custom orders it cleanly at the end
	new_slot.position = Vector2(template.position.x + card_movement.field_slot_spacing, template.position.y)
	
	template.get_parent().add_child(new_slot)
	card_movement.card_slots.append(new_slot)
	card_movement.recenter_playing_field_slots(0.25)


# --- REACTIVE (STRAWBERRY) ---
# Processes a list of discarded cards sequentially and enforces once-per-turn per revealed
func handle_crabitat_discards(cards: Array[Node2D]) -> void:
	if cards.is_empty():
		return
		
	var current_card: Node2D = cards[0]
	var remaining_cards: Array[Node2D] = cards.slice(1)
	
	if not is_instance_valid(current_card) or current_card.card_data == null:
		handle_crabitat_discards(remaining_cards)
		return
	
	var available_strawberry: Node2D = _get_available_revealed_crab("strawberry")
	var is_eligible: bool = (
		available_strawberry != null
		and current_card.card_data.card_type == CardData.CardType.CRABITAT_CARD
		and current_card.card_data.card_name.to_lower() != "wild"
	)
	
	if not is_eligible:
		card_movement.animate_card_to_discard(current_card)
		handle_crabitat_discards(remaining_cards)
		return
		
	var c_name: String = current_card.card_data.card_name
	var options: Array[Dictionary] = [
		{
			"label": "Return " + c_name + " to Hand",
			"callback": func():
				# Mark this Strawberry as used for the turn
				if is_instance_valid(available_strawberry):
					available_strawberry.has_used_ability_this_turn = true
				refresh_hermit_indicators()
				
				current_card.card_in_slot = null
				var col = current_card.get_node_or_null("Area2D/CollisionShape2D")
				if col:
					col.disabled = false
				current_card.z_index = 10
				player_hand.add_card_to_hand(current_card, card_movement.CARD_DEFAULT_SPEED)
				rule_validator.show_event_feedback("Strawberry: Returned " + c_name + " to your hand!")
				handle_crabitat_discards(remaining_cards)},
		{
			"label": "Send " + c_name + " to Discard Pile",
			"callback": func():
				card_movement.animate_card_to_discard(current_card)
				handle_crabitat_discards(remaining_cards)}
	]
	_show_choice_popup("Strawberry Ability: Keep '" + c_name + "' in your hand instead of discarding?", options)


func start_hand_card_selection(prompt_text: String, on_card_chosen: Callable, 
			on_skip_or_cancel: Callable, skip_label: String = "Skip") -> void:
	pending_hand_selection = on_card_chosen
	
	if choice_panel and prompt_label and button_container:
		# Allow mouse clicks on empty/background areas of the panel to pass through to cards in hand
		choice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		prompt_label.text = prompt_text
		for child in button_container.get_children():
			child.queue_free()
			
		var skip_btn = Button.new()
		skip_btn.text = skip_label
		skip_btn.pressed.connect(func():
			pending_hand_selection = Callable()
			choice_panel.mouse_filter = Control.MOUSE_FILTER_STOP
			choice_panel.visible = false
			on_skip_or_cancel.call()
		)
		button_container.add_child(skip_btn)
		choice_panel.visible = true


# Called by InputManager when the player clicks a card in their hand during selection mode
func handle_hand_card_clicked(card: Node2D) -> bool:
	if not pending_hand_selection.is_valid():
		return false
	if not is_instance_valid(card) or card.card_in_slot != null:
		return true # Consume the click without dragging

	var callback = pending_hand_selection
	pending_hand_selection = Callable()
	if choice_panel:
		choice_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		choice_panel.visible = false

	callback.call(card)
	return true


# --- HELPERS ---
func _has_revealed_crab(target_id: String) -> bool:
	return _count_revealed_crab(target_id) > 0


func _count_revealed_crab(target_id: String) -> int:
	var count = 0
	if not habitat_area:
		return count
	for slot in habitat_area.get_children():
		if "habitat_slot" in slot and slot.habitat_slot and is_instance_valid(slot.card):
			if not slot.card.is_face_down and slot.card.card_data is HermitCardData:
				if slot.card.card_data.ability_id == target_id:
					count += 1
	return count


# Finds a revealed crab that has not had its ability used
func _get_available_revealed_crab(target_id: String) -> Node2D:
	if not habitat_area:
		return null
	for slot in habitat_area.get_children():
		if "habitat_slot" in slot and slot.habitat_slot and is_instance_valid(slot.card):
			if not slot.card.is_face_down and slot.card.card_data is HermitCardData:
				if slot.card.card_data.ability_id == target_id and not slot.card.has_used_ability_this_turn:
					return slot.card
	return null


func _show_choice_popup(prompt_text: String, options: Array[Dictionary], preview_texture: Texture2D = null) -> void:
		if not choice_panel or not prompt_label or not button_container:
			return
		
		if turn_manager:
			turn_manager.begin_animation()
		
		prompt_label.text = prompt_text
		
		# Find or create a TextureRect to display the peeked card image
		var vbox = prompt_label.get_parent()
		var preview_rect: TextureRect = vbox.get_node_or_null("CardPreviewRect")
		if not preview_rect:
			preview_rect = TextureRect.new()
			preview_rect.name = "CardPreviewRect"
			preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			preview_rect.custom_minimum_size = Vector2(180, 250) # Adjust size to fit your UI
			preview_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			vbox.add_child(preview_rect)
			vbox.move_child(preview_rect, prompt_label.get_index() + 1)
		
		if preview_rect:
			preview_rect.texture = preview_texture
			preview_rect.visible = true
		else:
			preview_rect.visible = false
		
		for child in button_container.get_children():
			child.queue_free()
		
		for opt in options:
			var btn = Button.new()
			btn.text = opt["label"]
			var cb: Callable = opt["callback"]
			btn.pressed.connect(func():
				preview_rect.visible = false
				choice_panel.visible = false
				if turn_manager:
					turn_manager.end_animation()
				cb.call()
			)
			button_container.add_child(btn)
		
		choice_panel.visible = true
