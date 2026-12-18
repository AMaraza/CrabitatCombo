extends Node2D

signal hovered_over_card
signal hovered_off_card

var hand_position
var card_in_slot = null
var card_data: Resource
var is_face_down: bool = false
# Tracks if combo card already gave a draw for aquarium deck
var has_used_combo_draw: bool = false
var flip_tween: Tween
var has_used_ability_this_turn: bool = false
var pulse_tween: Tween

@onready var outline_rect: ColorRect = get_node_or_null("OutlineRect")
@export var card_image: Sprite2D
# Reference to Aquarium card back
@export var card_back_texture: Texture2D = preload("res://Gameplay/Feature/Assets/AquariumCardBack.png")
@export var main_deck_back_texture: Texture2D = preload("res://Gameplay/Feature/Assets/CardBack.png")

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# All cards must be a child of CardMovement or this will error
	get_parent().connect_card_signals(self)
	update_visuals()


# Per-Turn tracking & Cyan/Gold ready outline
func set_hermit_ability_ready(is_ready: bool) -> void:
	# Swap portrait outline dimensions to landscape for horizontal Hermit Crab cards
	if is_ready and outline_rect.size.y > outline_rect.size.x:
		outline_rect.size = Vector2(outline_rect.size.y, outline_rect.size.x)
		outline_rect.position = -outline_rect.size / 2.0
		outline_rect.color = Color(0.2, 0.9, 1.0, 1.0) if is_ready else Color(0.3, 1.0, 0.3, 1.0)
		outline_rect.visible = is_ready


func set_face_down(face_down: bool, animate: bool = true) -> void:
	# Inital spawning of crab is instant and adopting adds card flip animation
	if is_face_down == face_down and not animate:
		update_visuals()
		return
	
	is_face_down = face_down
	
	if not animate or not is_inside_tree():
		update_visuals()
		return
	
	if flip_tween and flip_tween.is_running():
		flip_tween.kill()
	
	var default_scale = 0.8 if card_in_slot == null else 0.6
	var target_scale_x = abs(scale.x) if scale.x != 0 else default_scale
	var input_mgr = get_node_or_null("../../TurnManager")
	if input_mgr and input_mgr.has_method("begin_animation"):
		input_mgr.begin_animation()
	
	flip_tween = create_tween()
	# Sets first half of the flip to start slowly and accelerate as the card turns edge-on
	flip_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# Shrinks the card's horizontal scale making the card appear to rotate perpendicular
	flip_tween.tween_property(self, "scale:x", 0.0, 0.18)
	# When the card shrinks to 0, swaps the sprite texture between the card back and hermit front
	flip_tween.tween_callback(update_visuals)
	# Changes the curve for the second half so the card decelerates smoothly as it finishes turning face-up
	flip_tween.set_ease(Tween.EASE_OUT)
	# Expands the card back out to its normal width over 0.11 seconds, revealing the new texture
	flip_tween.tween_property(self, "scale:x", target_scale_x, 0.18)
	# Once the card is fully expanded, notifies TurnManager of animation completion and unlocks player input
	flip_tween.tween_callback(func():
		if input_mgr and input_mgr.has_method("end_animation"):
			input_mgr.end_animation()
	)


func update_visuals() -> void:
	if not card_image:
		return
	
	# Rotate from vertical to horizontal to match habitat card
	if card_data is HermitCardData:
		var col_shape = get_node_or_null("Area2D/CollisionShape2D")
		if col_shape:
			col_shape.rotation = PI / 2.0
	
	if is_face_down:
		if card_data is HermitCardData:
			card_image.texture = card_back_texture
		else:
			card_image.texture = main_deck_back_texture
	elif card_data:
		card_image.texture = card_data.card_image


func set_playable_state(can_play: bool) -> void:
	if card_in_slot != null:
		modulate = Color.WHITE
		return
	modulate = Color.WHITE if can_play else Color(0.6, 0.6, 0.65, 1.0)


func set_combo_draw_ready(is_ready: bool) -> void:
	# Subtle golden tint on slotted Combo cards that still have an unused Aquarium draw
	if card_image:
		card_image.modulate = Color(1.25, 1.15, 0.7) if is_ready else Color.WHITE


# Helper method for use with outline shader attached to CardImage Material
func set_outline(enabled: bool) -> void:
	#if outline_rect:
		#outline_rect.visible = enabled
	if pulse_tween and pulse_tween.is_running():
		pulse_tween.kill()
		
	if not outline_rect:
		return
		
	if enabled:
		outline_rect.color = Color(0.25, 1.0, 0.35, 1.0)
		outline_rect.visible = true
		
		# Gently pulse both the outline opacity and the slotted card's scale
		var base_scale := Vector2(0.6, 0.6)
		var pulse_scale := Vector2(0.66, 0.66)
		scale = base_scale
		
		pulse_tween = create_tween().set_loops()
		pulse_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		pulse_tween.tween_property(self, "scale", pulse_scale, 0.45)
		pulse_tween.parallel().tween_property(outline_rect, "modulate:a", 0.35, 0.45)
		pulse_tween.tween_property(self, "scale", base_scale, 0.45)
		pulse_tween.parallel().tween_property(outline_rect, "modulate:a", 1.0, 0.45)
	else:
		outline_rect.visible = false
		outline_rect.modulate.a = 1.0
		if card_in_slot != null and not ("habitat_slot" in card_in_slot and card_in_slot.habitat_slot):
			scale = Vector2(0.6, 0.6)


func _on_area_2d_mouse_entered() -> void:
	emit_signal("hovered_over_card", self)


func _on_area_2d_mouse_exited() -> void:
	emit_signal("hovered_off_card", self)
