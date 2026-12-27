extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	var game := GameManager.new()
	for character_name in ["Hero", "Warrior", "Mage"]:
		var member := game._create_player_character(character_name, Color.RED)
		root.add_child(member)
		member.set_physics_process(false)
		var model := member.get_node("Model")
		var player := member.animation_player
		_check(model.scene_file_path.ends_with({"Hero": "Knight.glb", "Warrior": "Barbarian.glb", "Mage": "Mage.glb"}[character_name]), "%s should have its matching model" % character_name)
		_check(member.portrait_color == Color.RED, "Skill portrait should retain its party color")
		for slot_name in ["handslot_l", "handslot_r"]:
			var slot := model.find_child(slot_name, true, false)
			for equipment in slot.get_children():
				_check(equipment.visible == (equipment.name in GameManager.PARTY_EQUIPMENT[character_name]), "Only selected equipment should be visible")
		_check(player.current_animation == &"Idle", "A living character starts idle")
		member.velocity = Vector3.RIGHT
		member._update_visual_animation()
		_check(player.current_animation == &"Walking_A" and member.rotation.y > 0.0, "Movement should walk and turn toward velocity")
		member.velocity = Vector3.ZERO
		member._update_visual_animation()
		_check(player.current_animation == &"Idle", "Stopping should return to idle")
		player.advance(player.current_animation_length + 0.1)
		member._update_visual_animation()
		_check(player.current_animation == &"Idle" and player.is_playing(), "Idle should restart when its non-looping imported clip ends")
		var target := Node3D.new()
		target.position = Vector3(3, 0, 0)
		root.add_child(target)
		member.rotation.y = 0.0
		member.velocity = Vector3.BACK
		member.start_charge("attack", target, 1.0)
		member._update_visual_animation()
		_check(is_equal_approx(member.rotation.y, lerp_angle(0.0, PI / 2.0, 0.15)), "Charging should turn toward the target instead of the movement direction")
		member._execute_action()
		_check(player.current_animation == &"1H_Melee_Attack_Chop" and is_equal_approx(member.rotation.y, PI / 2.0), "Attacking should face the target and play the attack")
		_check(is_equal_approx(player.speed_scale, player.get_animation(&"1H_Melee_Attack_Chop").length / member.acting_duration), "Attack should fit the existing action duration")
		member._handle_acting(member.acting_duration)
		member._update_visual_animation()
		_check(player.current_animation == &"Idle", "Completed actions return to idle")
		member.start_charge("magic:pyre", target, 1.0)
		member._update_visual_animation()
		_check(player.current_animation == &"Spellcasting" and player.get_animation(&"Spellcasting").loop_mode == Animation.LOOP_LINEAR, "Charging magic should loop the spellcasting animation")
		player.advance(player.current_animation_length + 0.1)
		member._update_visual_animation()
		_check(player.current_animation == &"Spellcasting" and player.is_playing(), "Spellcasting should continue looping until the action executes")
		member._play_action_animation("magic:pyre")
		_check(player.current_animation == &"Spellcast_Shoot" and player.get_animation(&"Spellcast_Shoot").loop_mode == Animation.LOOP_NONE, "Magic should play the one-shot spellcast clip")
		member.cancel_charge()
		member._play_action_animation("item:potion")
		_check(player.current_animation == &"Use_Item", "Items should use the item clip")
		member.take_hit(1000)
		_check(member.state == PlayerCharacter.State.DEAD and player.current_animation == &"Death_A", "Death should play the death clip")
		member.revive(0.25)
		_check(member.state == PlayerCharacter.State.IDLE and player.current_animation == &"Idle", "Revive should interrupt death and return to idle")
		await create_timer(0.9).timeout
		_check(member.position.y == 0.0 and member.rotation.z == 0.0, "Revive should not leave a pending death movement")
		member.stats.current_hp = 0
		player.play(&"Death_A")
		player.seek(player.get_animation(&"Death_A").length, true)
		var skeleton := model.get_node("Rig/Skeleton3D") as Skeleton3D
		var death_pose := skeleton.get_bone_pose(skeleton.find_bone("hips"))
		player.play(&"Idle")
		player.seek(0.0, true)
		game._reset_member_for_arena(member, 0)
		_check(player.assigned_animation == &"Death_A" and not player.is_playing() and is_equal_approx(player.current_animation_position, player.current_animation_length), "Restored KO members should display the final death pose")
		_check(skeleton.get_bone_pose(skeleton.find_bone("hips")).is_equal_approx(death_pose), "Restoring a KO member should apply the death pose to its skeleton")
		member.stats.current_hp = 1
		member.state = PlayerCharacter.State.IDLE
		member.reset_visual_state()
		_check(player.current_animation == &"Idle" and player.is_playing(), "Arena reset should restore living animation")
		target.free()
		member.free()
	game.free()
	if failures == 0:
		print("Party animation tests passed")
		quit(0)
	else:
		push_error("%d party animation test(s) failed" % failures)
		quit(1)
