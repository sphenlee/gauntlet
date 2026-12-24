class_name EnemyInfoPanel
extends PanelContainer

var name_label: Label
var hp_bar: GoBar
var hp_label: Label
var stats_label: Label
var affinities_label: Label
var status_label: Label

func setup() -> void:
	GoStyle.style_hud_panel(self)
	var vbox = VBoxContainer.new()
	add_child(vbox)

	name_label = GoStyle.one_line(GoStyle.label(""))
	vbox.add_child(name_label)

	hp_bar = GoBar.new()
	hp_bar.custom_minimum_size = Vector2(180, 10)
	hp_bar.readout = GoBar.Readout.NONE
	hp_bar.ink = GoUi.color(GoTheme.DANGER_FILL)
	vbox.add_child(hp_bar)

	hp_label = GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_COMPACT))
	vbox.add_child(hp_label)

	stats_label = GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_COMPACT))
	vbox.add_child(stats_label)

	status_label = GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_COMPACT))
	status_label.tooltip_text = "BL: Darkness (blind); SL: Sleep; WK: Weakened; PN: Pinned"
	vbox.add_child(status_label)

	affinities_label = GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_COMPACT))
	vbox.add_child(affinities_label)

	visible = false

func show_enemy(enemy: Enemy) -> void:
	if not is_instance_valid(enemy) or not enemy.stats:
		hide_panel()
		return
	visible = true
	name_label.text = enemy.stats.character_name
	hp_bar.set_values(enemy.stats.current_hp, enemy.stats.max_hp, false)
	hp_label.text = "HP: %d/%d" % [enemy.stats.current_hp, enemy.stats.max_hp]
	stats_label.text = "STR:%d DEF:%d AGL:%d" % [enemy.stats.strength, enemy.stats.defense, enemy.stats.agility]
	var statuses: Array[String] = []
	if enemy.darkness_remaining > 0.0:
		statuses.append("[BL]")
	if enemy.sleep_remaining > 0.0:
		statuses.append("[SL]")
	if enemy.weakened_remaining > 0.0:
		statuses.append("[WK]")
	if enemy.pinned_remaining > 0.0:
		statuses.append("[PN]")
	status_label.text = " ".join(statuses)
	var affinities := enemy.affinities
	var elements := affinities.keys()
	elements.sort()
	var lines: Array[String] = []
	for affinity in [CombatDamage.Affinity.WEAK, CombatDamage.Affinity.RESISTANT, CombatDamage.Affinity.IMMUNE, CombatDamage.Affinity.ABSORB]:
		var names: Array[String] = []
		for element in elements:
			if affinities[element] == affinity:
				names.append(String(element).capitalize())
		if not names.is_empty():
			var heading: String = {
				CombatDamage.Affinity.WEAK: "Weak",
				CombatDamage.Affinity.RESISTANT: "Resist",
				CombatDamage.Affinity.IMMUNE: "Immune",
				CombatDamage.Affinity.ABSORB: "Absorb",
			}[affinity]
			lines.append("%s: %s" % [heading, ", ".join(names)])
	affinities_label.text = "\n".join(lines) if not lines.is_empty() else "Affinities: Neutral"

func hide_panel() -> void:
	visible = false
