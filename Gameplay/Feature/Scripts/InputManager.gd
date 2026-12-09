extends Node2D

signal left_mouse_button_clicked
signal left_mouse_button_released

const COLLISION_MASK_CARD = 1
# Area2D collision layer and mask set to 3 but comes across as 4
const COLLISION_MASK_DRAW_DECK = 4
const COLLISION_MASK_AQUA_DECK = 8

var card_manager_reference
var draw_deck_reference
var aquarium_deck_reference

func _ready() -> void:
	card_manager_reference = $"../CardMovement"
	draw_deck_reference = $"../DrawDeck"
	aquarium_deck_reference = $"../AquariumDeck"


func _input(event):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.is_pressed():
			emit_signal("left_mouse_button_clicked")
			raycast_at_cursor()
		else:
			emit_signal("left_mouse_button_released")


func raycast_at_cursor():
	# Block all card dragging and deck clicking if it is not the player's turn
	var turn_manager = get_node_or_null("../TurnManager")
	if turn_manager and not turn_manager.is_player_turn():
		return
	
	# Find HermitAbilityManager reliably regardless of Scene Tree nesting
	var hermit_mgr = get_node_or_null("../HermitAbilityManager")
	if not hermit_mgr and get_tree().current_scene:
		hermit_mgr = get_tree().current_scene.find_child("HermitAbilityManager", true, false)
	var is_selecting_hand_card: bool = hermit_mgr != null and hermit_mgr.pending_hand_selection.is_valid()
	
	# Block board clicks while the target selection UI is open
	var target_selector = get_node_or_null("../CanvasLayer/TargetSelectorPanel")
	if target_selector and target_selector.visible and not is_selecting_hand_card:
		return
	
	var space_state = get_world_2d().direct_space_state
	var parameters = PhysicsPointQueryParameters2D.new()
	parameters.position = get_global_mouse_position()
	parameters.collide_with_areas = true
	var result = space_state.intersect_point(parameters)
	
	if result.size() > 0:
		# If selecting a card in hand (Cavipe or Australian), check ALL hits under cursor for a hand card
		if is_selecting_hand_card:
			for hit in result:
				if hit.collider.collision_mask & COLLISION_MASK_CARD:
					var clicked_card = hit.collider.get_parent()
					if clicked_card and clicked_card.card_in_slot == null:
						hermit_mgr.handle_hand_card_clicked(clicked_card)
						return
			$"../RuleValidator".show_rejection_feedback("Click a card in your hand!")
			return
		# Normal board clicks: loop through hits to find a Card first (so HabitatSlot doesn't block it!)
		for hit in result:
			if hit.collider.collision_mask & COLLISION_MASK_CARD:
				var card_found = hit.collider.get_parent()
				if card_found:
					# Check if player clicked a Hermit Crab in the Habitat Area
					if card_found.card_in_slot != null and "habitat_slot" in card_found.card_in_slot and card_found.card_in_slot.habitat_slot:
						if hermit_mgr:
							hermit_mgr.try_activate_crab_ability(card_found)
						else:
							print("Error: HermitAbilityManager node not found in scene!")
						return
		
		var result_collision_mask = result[0].collider.collision_mask
		# Card clicked use bitwise AND (&) to see if the specific layer flag is set
		if result_collision_mask & COLLISION_MASK_CARD:
			var card_found = result[0].collider.get_parent()
			if card_found:
				# If Cavipe (or another ability) is waiting for the player to click a card in hand
				if is_selecting_hand_card:
					if card_found.card_in_slot == null:
						hermit_mgr.handle_hand_card_clicked(card_found)
					else:
						$"../RuleValidator".show_rejection_feedback("Click a card in your hand!")
					return
					
				# Check if this is a Combo Card in hand with a valid combo ready on the field
				if card_found.card_in_slot == null and card_found.card_data.card_type == CardData.CardType.COMBO_CARD:
					if card_manager_reference.get_matching_combo_slots(card_found).size() >= 2:
						card_manager_reference.play_combo_card_from_hand(card_found)
						return
				
				# Default behavior: drag card (for Crabitat placement or discarding)
				card_manager_reference.start_drag(card_found)
		# Deck clicked
		elif result_collision_mask & COLLISION_MASK_DRAW_DECK:
			var rule_validator = $"../RuleValidator"
			var check = rule_validator.can_draw_main_deck()
			if check.valid:
				$"../ActionPoints".consume_draw_or_discard_action()
				draw_deck_reference.draw_card()
			else:
				rule_validator.show_rejection_feedback(check.reason)
		# Aquarium Deck clicked
		elif result_collision_mask & COLLISION_MASK_AQUA_DECK:
			var rule_validator = $"../RuleValidator"
			var check = rule_validator.can_draw_aquarium_deck()
			if check.valid:
				# Use the updated logic inside AquariumDeck which enforces the combo validation check
				aquarium_deck_reference.draw_card(null, !aquarium_deck_reference.is_initial_deal)
			else:
				rule_validator.show_rejection_feedback(check.reason)
