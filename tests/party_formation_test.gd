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
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)
	for member in game.party:
		member.set_physics_process(false)
		member.tactics[0].enabled = false
	for enemy in game.enemies:
		enemy.set_physics_process(false)

	for leader_index in range(3):
		game._switch_leader(leader_index)
		var leader := game.party[leader_index]
		leader.position = Vector3(1, 0.5, 2)
		leader.rotation.y = PI / 2.0
		leader.velocity = Vector3(3, 0, 4)
		var slots := [Vector3(-1.5, 0, -1.5), Vector3(1.5, 0, -1.5)]
		var followers: Array[PlayerCharacter] = []
		for i in range(3):
			if i != leader_index:
				followers.append(game.party[i])
		for slot in range(2):
			followers[slot].position = leader.position + slots[slot].rotated(Vector3.UP, leader.rotation.y)
			followers[slot].velocity = Vector3.ZERO
		game._handle_follower_formation(0.016)
		_check(leader.velocity == Vector3(3, 0, 4), "Formation must not control the leader")
		for follower in followers:
			_check(follower.velocity.is_zero_approx(), "Follower should stop in its rotated slot for leader %d" % leader_index)
		for follower in followers:
			follower.position = leader.position
		game._handle_follower_formation(0.016)
		for slot in range(2):
			var expected: Vector3 = slots[slot].rotated(Vector3.UP, leader.rotation.y).normalized()
			_check(followers[slot].velocity.normalized().is_equal_approx(expected), "Follower should move behind the current leader into its own slot")

	var leader := game.party[game.party_leader_index]
	var charging := game.party[0]
	var acting := game.party[1]
	var enemy := game.enemies[0]
	charging.position = Vector3.ZERO
	enemy.position = Vector3(8, 0, 0)
	charging.start_charge("attack", enemy, 10.0)
	charging._handle_charging(0.1)
	var charge_velocity := charging.velocity
	acting.state = PlayerCharacter.State.ACTING
	acting.velocity = Vector3(0, 0, 2)
	game._handle_follower_formation(0.016)
	_check(charge_velocity.x > 0 and charging.velocity == charge_velocity, "Formation must not override enemy approach")
	_check(acting.velocity == Vector3(0, 0, 2), "Formation must not override acting movement")
	charging.cancel_charge()
	acting.state = PlayerCharacter.State.IDLE

	# Run the real process and physics loops until both followers reach their slots.
	leader.position = Vector3(0, 0.5, 0)
	leader.rotation.y = 0.0
	leader.velocity = Vector3.ZERO
	charging.position = Vector3(-4, 0.5, -4)
	acting.position = Vector3(4, 0.5, -4)
	for member in game.party:
		member.velocity = Vector3.ZERO
		member.set_physics_process(true)
	game.set_process(true)
	for i in range(180):
		await physics_frame
	for slot in range(2):
		var expected := leader.global_position + Vector3(-1.5 if slot == 0 else 1.5, 0, -1.5)
		var distance := Vector2(game.party[slot].global_position.x - expected.x, game.party[slot].global_position.z - expected.z).length()
		_check(distance <= 1.05, "Idle follower should reach its V formation slot (distance %.2f)" % distance)

	game.queue_free()
	if failures == 0:
		print("Party formation tests passed")
		quit(0)
	else:
		push_error("%d party formation test(s) failed" % failures)
		quit(1)
