# Checkpoint saves

On startup, choose one of ten numbered slots with the keyboard or gamepad.
An empty slot starts a new game; an occupied slot loads its checkpoint.
The game awards the arena-clear EXP bonus to living party members and saves
automatically after the last enemy is defeated and the portal opens. A new game
has no save until its first arena is cleared. It does not save
when you exit, enter another arena, change skills or tactics, use items, or make
other changes after the portal opens. Loading restores the cleared arena with no
enemies and its portal ready; positions, action charges and targeting are not saved.
A brief "Game saved" message appears at the top left after each successful save.
Temporary status effects are not saved and are cleared at arena entry or load.
After game over, play resumes at the stage after the last passed boss (or stage
1 before the first boss), retaining earned progression and restoring HP, MP and
items. The previous checkpoint remains on disk until another arena is cleared.

The slot picker displays the actual save directory. By default it is:

- Linux: `~/.local/share/godot/app_userdata/Gauntlet/saves/`
- Windows: `%APPDATA%\Godot\app_userdata\Gauntlet\saves\`
- macOS: `~/Library/Application Support/Godot/app_userdata/Gauntlet/saves/`

Each slot is a plain UTF-8 JSON file, `slot_01.json` through `slot_10.json`.
Edit a file while the game is closed, then select that slot on startup. A
later checkpoint replaces the file, so keep a copy elsewhere if you want to
preserve a particular setup. An invalid or unreadable slot is not overwritten
when selected: the picker shows the error and lets you correct the file and
retry. If an automatic write fails during play, an error is displayed and
the previous checkpoint is retained.

## Fields

JSON keys and IDs are case-sensitive. Each file contains:

- `version`: format version; currently `5`. Versions 1–4 are migrated on load.
- `arena`: positive arena number.
- `leader`: `hero`, `warrior`, or `mage`; the leader must have positive HP.
- `characters`: exactly three entries, in `hero`, `warrior`, `mage` order.
- `items`: current counts for `potion`, `hi_potion`, and `revive`.
- `infusions`: shared inventory counts keyed by infusion ID. Tier 1 uses the
  original ID (such as `fire`); upgraded tiers use `_t2` or `_t3` (such as
  `fire_t2`). Counts default to zero when missing.

Except for `mp_regen_progress`, numeric character fields and the arena number
must be whole numbers no greater than 1,000,000. Level, arena, and base
`max_hp` must be positive; the other numeric character fields must be nonnegative.

Each character entry contains:

- `id`, `level`, `experience`, and `skill_points`. Experience must be below
  the amount needed for the next level.
- `base_stats`: `max_hp`, `max_mp`, `strength`, `magic`, `defense`, `agility`, `luck`.
  These are **level-adjusted stats before skill-node bonuses**. Changing
  `level` alone does not recalculate them. The game adds the effects of
  learned stat nodes when loading.
- `growth`: `growth_hp`, `growth_mp`, `growth_str`, `growth_mag`, `growth_def`,
  `growth_agl`, `growth_lck`; these increments apply to future level-ups.
- `current_hp`, `current_mp`: checkpoint values, no greater than the
  corresponding derived maximum. Zero HP means the character is KO.
- Legacy `mp_regen_progress`, if present, must be from 0 inclusive to 1
  exclusive; it is ignored because passive MP regeneration has been removed.
  New checkpoints omit it.
- `primary_job`, `secondary_job`: empty strings or IDs `knight`,
  `two_handed_sword`, `archer`, `green_mage`, `blue_mage`, `red_mage`.
  A primary job requires level 5; a different secondary requires level 20.
  The primary job determines the weapon. Each mage job adds 5 MAG; the bonus is
  derived from the job, not included in `base_stats.magic`.
- `equipped_infusions`: infusion IDs in weapon-slot order, including empty
  strings for empty slots. Tier 2 and 3 use the same suffixes as the inventory.
- `learned_nodes`: an array of unique skill-node IDs. IDs and their effects
  are defined in [skill_grid.gd](../resources/skill_grid.gd). Core IDs include
  `hp_1`, `str_1`, `tactic_1`, and `potion_capacity`. Job IDs use
  `<slot>_<job>_<node>`, for example `1_green_mage_spell_terra` or
  `2_knight_weapon_1` or `2_knight_technique_disrupting_strike`. Slot 1 is the
  primary job; slot 2 is the secondary.
  Editing can grant nodes without adjacency or SP purchase history, but job
  nodes must belong to selected jobs and no more than three infusion-slot
  nodes may be learned across both jobs.
  Future technique placeholders cannot be learned.
- `tactics`: ordered objects with boolean `enabled`, string `condition`, and
  string `action`. Include at least the number of rows unlocked by learned
  tactic nodes, and at most ten. Extra configured rows are retained.
  When loading a version 1 or 2 save, rows beyond the newly unlocked limit
  are discarded; save the old file separately before loading if they are needed.

Valid tactic conditions are `none`, `enemy_any`, `enemy_closest`,
`enemy_leader_target`, `enemy_weak_to_earth`, `enemy_weak_to_water`,
`enemy_weak_to_lightning`, `enemy_weak_to_fire`, `enemy_weak_to_air`,
`enemy_weak_to_ice`, `enemy_vulnerable_to_earth`, `enemy_vulnerable_to_water`,
`enemy_vulnerable_to_lightning`, `enemy_vulnerable_to_fire`, `enemy_vulnerable_to_air`,
`enemy_vulnerable_to_ice`, `enemy_highest_hp`, `enemy_lowest_hp`, `enemy_highest_def`, `enemy_sleeping`,
`enemy_blinded`, `enemy_not_sleeping`, `enemy_hp_lt_50`, `enemy_clustered`, `ally_ko`, `ally_hp_lt_75`, `ally_hp_lt_50`, and
`ally_any`. Actions are `none`, `attack`, `item_potion`, `item_hi_potion`,
`item_revive`, and `spell_<id>` for any spell defined in the spell catalog,
for example `spell_pyre`, plus `technique_<id>` for any technique in the
catalog, for example `technique_disrupting_strike`. The retired prototype action `spell_fire` is
migrated to `spell_pyre` on load, keeping the row's enabled state. Spell rows
for unlearned spells are kept and shown as unavailable in the tactics editor,
but omitted from the action picker. Technique rows follow the same rule.
The tactic is skipped until its spell or technique is learned and affordable.

Item maximums, tactic-row capacity, weapon power bonuses, spell unlocks and
infusion slot counts are derived from learned nodes; do not add them as
separate save fields. Item counts must not exceed the derived maximum.
For version 1 saves lacking MAG fields, MAG is reconstructed from the
character's starting MAG and default growth for its saved level. Reconstructed
MAG is capped at 1,000,000. For versions 1 and 2, retired grid nodes are removed
and their original SP costs refunded; subsequent checkpoints use version 5.
The game validates all fields before changing live state. Older saves preserve
their base-tier infusions and start with no upgraded infusions.
