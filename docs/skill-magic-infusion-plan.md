# Skill grid, magic and weapon infusions: implementation plan

## Scope and starting point

This plan brings together [skills](./skills.md), [magic](./magic.md),
[infusions](./infusions.md) and the related combat, tactics and UI TODOs in
[gauntlet.md](../gauntlet.md). Implement in the order below: the grid supplies
jobs and learned abilities; the combat system consumes them; infusions then
modify that same combat system. Each phase should leave existing attack, item,
charging and tactics behavior playable.

The current prototype has character levels, SP, a playable core skill grid,
expandable tactics rows and weapon POW/range. It has job selection, checkpoint
saves, offensive spell families, healing, status effects and elemental combat
affinities. Infusion inventory is not implemented yet.

## Decisions to settle before the affected phase

- **Grid content and costs (phases 1-3):** Choose SP costs and stat bonus
  amounts, job-node layouts, and the remaining job-specific skills.
  Decide which two stats lose one core upgrade. The two-handed job still needs
  a name. Skill-node costs range from 1 to 5 SP by node type; job selection is
  free and does not require adjacency, but job nodes must be reached through
  learned core nodes.
- **Job selection (phase 3):** The second job must differ from the first, and
  job selections are permanent.
- **Infusion slots (phases 3 and 7):** Job weapons start with two slots and
  have a five-slot maximum; each job has three additional slot nodes. Nodes
  from either job increase the primary weapon's slots, but cannot be learned
  at the cap. Grid layouts must provide alternate routes around blocked slot
  nodes. An infusion equipped on the dagger transfers automatically to the
  first job's weapon.
- **Magic rules (phases 4-6):** Set spell MP costs, charge times, ranges,
  damage/healing rounding and magic scaling. Magic damage uses MAG, with
  magic-strength nodes applying to every school.
  All-enemy spells affect valid
  enemies within a radius of the selected enemy and cost more MP than their
  corresponding single-target spells; set the radius and costs. Define
  species-specific enemy affinities; an enemy can absorb at most one element.
  Player weapon attacks always hit; enemy weapon hit chance is
  `100 / (100 + target AGL)`, except Darkness makes them miss. Reapplying Shell, Darkness
  or Sleep refreshes its 30-second
  duration without stacking its effect; timers pause with the game. Beneficial
  statuses are removed on KO and do not return on revival; all statuses clear
  when the party enters the next arena.
- **Existing Fire prototype (phase 4):** Characters, including Mage, start
  without spells. Replace the prototype Fire spell with Pyre, learned through
  the Red Mage grid. Existing Fire tactics must not bypass that requirement;
  make any migrated unavailable tactic visible to the player.
- **Infusion rules and supply (phase 7):** Duplicate copies can be equipped,
  but only power-increasing infusions stack, with additive percentage bonuses.
  Each power-increasing infusion gives +10% per copy; Strength applies this to
  weapon POW and magic infusions apply it to effective MAG for matching spells.
  Weapon attacks carry all equipped elements; distinct elemental affinities
  multiply together once each. Define drop/reward rates and
  replacement behavior. Unequipped infusions use a shared party inventory;
  removed infusions return there for reuse. Red/Green/Blue infusions do not boost Arcane; Light/Dark grant their
  spell only while equipped. Green infusions boost damage, but not fixed Cure
  healing, Shell or Arise; Blue infusions boost damage, but not Darkness or
  Sleep.
  Infusions come from enemy drops and boss rewards; bosses are not implemented
  yet, so enemy drops provide the initial acquisition path.

Use the starting values and content in
[playtesting defaults](./playtesting-defaults.md) where applicable, keeping
them explicitly provisional rather than treating them as established design.

## 1. Progression and grid data

- Add per-character SP, learned node IDs and job selections, separate from the
  shared definitions of grid nodes and jobs. Start with 5 SP at level 1 and
  award 2 SP for **each** level gained; account for an EXP award that crosses
  multiple levels and retain existing stat growth and HP healing on level-up.
- Define stable IDs, hex coordinates/neighbors, node costs and effects. The
  portrait cell starts active; only an unlearned, visible node adjacent to an
  active cell and affordable with current SP can be learned. Deduct SP and
  apply each effect exactly once. Job-selection cells are an exception: they
  cost no SP and are available at the required level without adjacency.
- Define the core as the first two rings: 18 cells comprising five tactic-row
  upgrades, ten stat upgrades and three party-wide item capacity upgrades, one
  each for potion, hi-potion and revive. Each character can learn each
  capacity node; its effect increases that item's maximum replenished on each
  level by one per learner.
- Test ring counts and adjacency, exact-cost and insufficient-SP purchases,
  repeated purchases, individual character state and multiple level-ups.

The phase 1 data and focused headless tests are implemented. Selecting a job
records the selection, but weapon changes and outer job areas are phase 3.

## 2. Playable core grid

- Add Skills to the main menu and a paused grid screen. Show the portrait,
  character and SP, node names/effects/costs, learned/available/locked states,
  and navigable hex positions. Support keyboard and gamepad, character
  switching and return to the main menu without accidentally unpausing.
- Apply stat bonuses and refresh visible HP/MP maxima. Replace the tactics
  editor's fixed five-row limit with each character's unlocked count: start at
  five and reach at most ten, preserving configured rows and cursor bounds.
- Wire the item-capacity nodes to the shared item inventory and arena
  replenishment; ensure bonuses from all three characters accumulate once per
  item type.
- Verify a player can navigate and purchase the 18 core nodes, see their
  effects, switch characters, and use newly unlocked tactic rows.

The core grid screen, tactics rows and party item-capacity integration are
implemented. Job selection and the outer job areas remain for phase 3.

## 3. Jobs, outer grid and weapons

- At character levels 5 and 20, enable primary and secondary job selection
  from the portrait; selecting a job costs no SP and reveals that half of the
  grid. The first job
  is primary and determines the weapon and attack; the second must be different
  and supplies its own skills without replacing the primary weapon. Choices
  are permanent. Job selection does not provide an active starting point:
  learning job nodes requires a path through the core. Characters start with
  a dagger.
- Model three outer rings as 72 cells, 36 per semicircular half. Populate
  layouts from job definitions, with spell-level nodes, stat nodes and
  infusion-slot nodes as specified. Ensure other skills remain reachable when
  infusion-slot nodes are blocked at the cap. Use the provisional job-node
  counts in the playtesting defaults while the remaining content and exact
  layouts are refined.
- Add the six job/weapon mappings: Knight/one-handed sword, unnamed
  two-handed job/two-handed sword, Archer/bow, Green Mage/rod, Blue Mage/orb,
  and Red Mage/staff. Define POW and ranges from the relative strengths in
  gauntlet.md, and route attacks through the equipped primary weapon.
- Record learned spell and infusion-slot effects even before their combat/UI
  phases are complete. Verify level gates, both halves, connectivity, a second
  job not changing the weapon, and independent builds for all characters.

Implemented: shared job and weapon definitions now drive level-gated, permanent
job selection; the first job equips its weapon and the second leaves it intact.
Selecting jobs reveals the corresponding generated outer half. Outer-grid
purchases apply stat and weapon-power bonuses, record spells and magic bonuses,
and enforce the five-slot cap while leaving the other nodes reachable. Focused
headless tests cover both halves, purchases and weapon mappings; run them when
Godot is available in the validation environment.

## 4. Shared magic and combat foundation

- Replace the hard-coded Fire paths with spell definitions keyed by stable IDs:
  school, level, target type, range, MP cost, charge duration, element and
  effect. Use the same learned/available ability checks, targeting and action
  execution for manual commands and tactics. Replace Fire with job-gated Pyre
  and handle existing Fire tactics explicitly. MP recovery now comes from
  damaging weapon attacks, not spells.
- Extend the command menu to select learned spells by school, show MP costs and
  reject unavailable or unaffordable choices. Route hostile, living-ally and
  KO-ally spells to appropriate target selection; support all-enemy spells
  around the selected enemy without applying their cost once per target.
  If a selected enemy is defeated while charging, cancel without spending MP.
  Revalidate targets and MP when a charge resolves; define other
  cancellation/invalid-target behavior consistently.
- Extend tactic action selection and evaluation for learned spells, valid
  target types, MP and implicit conditions such as healing only injured
  allies or reviving KO allies. Unusable tactics must fall through to later
  rows. Keep attack/item behavior and the existing charge and targeting-arc
  conventions intact.
- Add a shared damage resolution path for physical and spell attacks, with
  optional element and enemy affinity: resistance halves damage, weakness
  multiplies it by 1.5, immunity multiplies it by zero, and absorption
  multiplies it by -1. Multiply affinities for multi-element attacks, once per
  distinct element; a negative result heals instead. Non-elemental damage
  bypasses affinity. Enforce at most one absorbed element per enemy.
  Preserve correct death, healing, floating-number and killing-blow EXP
  behavior, including multi-target attacks.
- Test manual and tactics paths, invalid targets, MP spent once, affinity
  outcomes and regression of existing attack/item actions.

Implemented: learned Pyre uses the shared spell, targeting and tactics paths;
legacy Fire tactics migrate to Pyre without bypassing its unlock. The shared
combat path supports elemental affinities and area resolution. Healing and
status effects remain in phase 6.

## 5. Offensive spell families

- Add the six elemental families: Terra/Terris/Terara/Terrom (earth),
  Aqua/Aquis/Aquara/Aquom (water), Gale/Galis/Galara/Galom (air),
  Frost/Frostis/Frostara/Frostom (ice), Bolt/Boltis/Boltara/Boltom
  (lightning), and Pyre/Pyris/Pyrara/Pyrom (fire).
- Add Astra/Astris/Astrara/Astrom as Red Mage non-elemental damage. In each
  four-level family, level 2 has level 1's strength but hits all enemies in
  range; level 4 similarly matches level 3's strength and hits all in range.
  Unlock each level through its job-grid cell, not merely by choosing the job;
  no separate preceding-spell-level prerequisite applies.
- Implement the related gauntlet.md TODOs for more spells and suitable spell
  visuals, reusing the existing projectile/arc where appropriate. Test both
  strengths, single/all targeting, each element and the non-elemental family.

Implemented: all seven offensive families use learned grid nodes, shared
casting and tactics, per-element visuals, and the provisional costs and
damage values. Long spell and tactics lists keep the selected option visible.

## 6. Healing, protection and status effects

- Add Green Mage Cure/Curara/Curom (single-target healing for 25%/50%/100%
  max HP), Shell (1.5x defense for 30 seconds), and Arise (revive at 25% HP).
  Connect each to its learned grid node.
- Add Blue Mage Darkness (enemy weapon-attack accuracy 0 for 30 seconds) and Sleep (enemy
  cannot act for 30 seconds or until hit by a weapon attack). Sleep pauses an
  existing charge and it resumes on waking. Any successful weapon hit wakes
  the target, including an absorbed or zero-damage hit. Implement timed status
  state, combat effects and status icons in the character info UI, as called
  for by the gauntlet.md status-effects TODO.
- Define and test interactions with pause, expiration, repeated application,
  KO/revive and arena transitions. Reapplication refreshes the 30-second timer
  without stacking. Check healing caps, correct ally targeting, sleeping enemy
  action suppression, paused charge and weapon-hit wake-up.

Implemented: Green healing, Shell and Arise and Blue Darkness and Sleep use
the shared spell and tactics systems. Timed status badges, enemy hit chance,
pause, KO, revival and arena-reset behavior are in place.

## 7. Infusions and arcane magic

- Add a shared, non-combat infusion inventory and an accessible equipment screen for
  placing/removing owned infusion items in weapon slots. Start daggers at one
  slot and job weapons at two; apply purchased slot nodes according to the
  five-slot cap. Transfer a dagger's equipped infusion to the first job's
  weapon. Add enemy drops and, when bosses exist, boss rewards. Show slots,
  effects, ownership and reasons a change is blocked.
- Apply Strength to weapon POW and the red/green/blue infusions to effective
  MAG for their respective damage spells (Green does not affect fixed Cure
  healing, Shell or Arise; Blue does not affect Darkness or Sleep). Apply
  Fire/Ice/Water/Lightning/Air/Earth infusions to weapon attack elements
  through the shared affinity path. Apply and remove effects exactly once;
  duplicate power infusion percentage bonuses add together, while
  duplicate element or spell grants add no extra effect.
- Add Light and Dark infusions and their granted arcane spells Lux and Umbra,
  both non-elemental, with Lux the ultimate spell. Make them usable via manual
  commands and tactics only while their corresponding infusion is equipped.
- Verify inventory conservation, slot limits across job changes, equipping and
  removal, blocked slot-node purchases at the cap, elemental
  resistance/weakness/absorption, magic-strength bonuses and arcane availability.
  Do not make infusions ordinary consumable combat items.

## 8. Integration, persistence and playtesting

- Exercise a full progression path from dagger and core nodes through level 5
  primary job, learned spell or weapon skills, infusions, and level 20 secondary
  job. Test party-wide item bonuses and mixed character builds alongside manual
  commands and tactics.
- Checkpoint saves already persist SP, learned nodes, jobs and tactic rows
  using stable IDs. Extend the versioned format for infusion inventory and
  equipped slots when those features exist, without duplicating effects or
  items. Existing Fire tactics already migrate when loaded. See
  [saving](./saving.md).
- Run focused automated checks for progression, grid connectivity, targeting,
  statuses and infusion effects, plus a Godot headless project/import check and
  keyboard/gamepad playthrough. Tune provisional costs and values after the
  gameplay rules are decided.

Arena variety, bosses, rest stops, shops, unrelated tactic conditions, audio
and general visual polish remain separate gauntlet.md TODOs; they are not
prerequisites unless later chosen as the infusion acquisition path.
