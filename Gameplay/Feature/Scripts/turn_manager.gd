extends Node2D

signal turn_changed(is_player_turn: bool)

enum TurnOwner { PLAYER, BOT}
var current_turn: TurnOwner = TurnOwner.PLAYER
var active_opponents: Array[String] = []

@onready var action_points = $"../ActionPoints"
@onready var end_turn_button = $"../EndTurnButton"
@onready var adopt_crab_button = $"../AdoptCrabButton"
@onready var draw_discard_button = $"../DrawDiscardButton"
@onready var redraw_hand_button = $"../RedrawHandButton"
@onready var draw_deck = $"../DrawDeck"
@onready var turn_status_label: Label = get_node_or_null("../CanvasLayer/TurnStatusLabel")

# Reference for popup
@onready var turn_popup_label: Label = $"../CanvasLayer/TurnPopupLabel"
var popup_tween: Tween
var is_game_over: bool = false
var is_first_turn: bool = true
var active_animations: int = 0

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if turn_popup_label:
		turn_popup_label.visible = false
	start_player_turn()


# Animation tracking so that players cannot accidently 
# click decks or drag cards mid-animation
func begin_animation() -> void:
	active_animations += 1


func end_animation() -> void:
	active_animations = max(0, active_animations - 1)


func is_animating() -> bool:
	return active_animations > 0


# Displays a temporary banner message on screen with a smooth fade
func show_turn_popup(message: String, duration: float = 1.5) -> void:
	if not turn_popup_label:
		print(message)
		return
	
	# Cancel any previous popup animation still running
	if popup_tween and popup_tween.is_running():
		popup_tween.kill()
	
	turn_popup_label.text = message
	turn_popup_label.visible = true
	turn_popup_label.modulate.a = 0.0
	
	popup_tween = create_tween()
	# Fade in over 0.2 seconds
	popup_tween.tween_property(turn_popup_label, "modulate:a", 1.0, 0.2)
	# Stay visible on screen
	popup_tween.tween_interval(duration)
	# Fade out over 0.3 seconds
	popup_tween.tween_property(turn_popup_label, "modulate:a", 0.0, 0.3)
	# Hide node completely when finished
	popup_tween.tween_callback(func(): turn_popup_label.visible = false)



# Starts the player's turn, unlocks controls, and refills action points
func start_player_turn() -> void:
	current_turn = TurnOwner.PLAYER
	set_player_controls_enabled(true)
	
	if turn_status_label:
		turn_status_label.text = "Active Turn: Player 1"
	
	if action_points:
		action_points.reset_action_points()
	
	# Reset cooldowns & run start-of-turn abilities
	var hermit_mgr = get_node_or_null("../HermitAbilityManager")
	if hermit_mgr:
		hermit_mgr.on_turn_started()
	
	# Skip on the very first turn since DrawDeck.deal_starting_hand() handles Turn 1
	if is_first_turn:
		is_first_turn = false
	elif draw_deck:
		if hermit_mgr:
			hermit_mgr.process_start_of_turn_abilities(func(): draw_deck.refill_hand_to_limit())
		else:
			draw_deck.refill_hand_to_limit()
	
	emit_signal("turn_changed", true)
	show_turn_popup("PLAYER'S TURN")


func _on_end_turn_button_pressed() -> void:
	# Prevent clicking if it's already not the player's turn
	if current_turn != TurnOwner.PLAYER or is_game_over:
		return
	
	print("Player ended their turn.")
	#start_bot_turn()
	
	# Immediately start the next player turn for single-player testing/play
	start_player_turn()


# Lock player controls and run bot's turn
func start_bot_turn() -> void:
	current_turn = TurnOwner.BOT
	set_player_controls_enabled(false)	
	emit_signal("turn_changed", false)
	show_turn_popup("BOT'S TURN")
	
	if turn_status_label:
		turn_status_label.text = "Active Turn: Bot"
	
	# Simulate bot thinking/taking actions
	await get_tree().create_timer(2.0).timeout
	
	print("Bot finished its turn and passed back to player.")
	start_player_turn()


# Enables or disables UI buttons during opponent turns
func set_player_controls_enabled(enabled: bool) -> void:
	if end_turn_button:
		end_turn_button.disabled = not enabled
	if adopt_crab_button:
		adopt_crab_button.disabled = not enabled
	if redraw_hand_button:
		redraw_hand_button.disabled = not enabled


# Helper function for other scripts to check before allowing clicks or drags
func is_player_turn() -> bool:
	return current_turn == TurnOwner.PLAYER and not is_game_over and active_animations == 0


# Helper function to return the current list of opponents
func get_active_opponents() -> Array[String]:
	return active_opponents


# Optional helper if an opponent gets eliminated or leaves later in the game
func remove_opponent(opponent_name: String) -> void:
	active_opponents.erase(opponent_name)
