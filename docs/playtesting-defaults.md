# Provisional playtesting defaults

These are starting values and content for implementation, not final design
decisions. Adjust them after playtesting. The agreed rules in
[skills](./skills.md), [magic](./magic.md), [infusions](./infusions.md) and
[gauntlet.md](../gauntlet.md) take precedence; follow the
[implementation plan](./skill-magic-infusion-plan.md) for sequencing.

## Skill grid

### Node costs and bonuses

| Node | SP | Effect |
|---|---:|---|
| HP | 2 | +10 maximum HP |
| MP | 2 | +5 maximum MP |
| STR, DEF, AGL or LCK | 2 | +2 to the stat |
| Tactics row | 3 | +1 row, up to 10 total |
| Item capacity | 3 | +1 maximum of the specified item for the party |
| Infusion slot | 3 | +1 primary-weapon slot, up to 5 total |
| Job weapon power | 2 | +2% primary-weapon POW |
| Job magic strength | 2 | +2% MAG for damage spells of all schools |

Spell-node costs are listed below. Slot, weapon-power and magic-strength
bonuses from both jobs apply to the primary weapon or all damage spells.
Add percentages of the same kind together; for example, two +2% magic-strength
nodes and one +10% matching magic infusion would produce 114% effective MAG for
that school's damage spells. Magic infusions are not yet implemented and remain
school-specific. Strength Infusions and job weapon-power nodes add together
similarly for weapon POW. Magic bonuses do not affect weapon attacks.

Starting MAG is 10 for Hero and Warrior and 15 for Mage, with growth of 2, 1
and 4 per level respectively. Each selected mage job adds 5 base MAG; weapon
jobs add none. Both job bonuses apply before magic-strength node percentages.

Increasing maximum HP or MP does not automatically restore the increase.
An item-capacity increase changes that item's maximum immediately; the extra
item is supplied on the next normal replenishment. Each character can learn
each item node, so a party of three can add up to three to each item's maximum.

### Core layout

Use the six stat types on the first ring, so all are initially reachable.
For the second ring, use the four remaining HP, MP, STR and DEF nodes, five
tactics nodes, and one node each for potion, hi-potion and revive capacity.
This keeps the agreed 18-cell core; AGL and LCK have one core node each, while
the other four stats have two. This distribution is provisional.

### Job areas

Each unlocked job area contains 36 cells including three infusion-slot nodes.
These content counts are provisional:

| Job | Spell nodes | Technique nodes | Stat nodes | Magic-strength nodes | Weapon-power nodes | Slot nodes |
|---|---:|---:|---:|---:|---:|---:|
| Knight | 0 | 2 | 18 | 0 | 13 | 3 |
| Two-handed job | 0 | 2 | 18 | 0 | 13 | 3 |
| Archer | 0 | 2 | 18 | 0 | 13 | 3 |
| Green Mage | 13 | 0 | 12 | 8 | 0 | 3 |
| Blue Mage | 10 | 0 | 12 | 11 | 0 | 3 |
| Red Mage | 12 | 0 | 12 | 9 | 0 | 3 |

For each weapon job's 18 stat nodes, use six HP, four STR, four DEF, two AGL,
one MP and one LCK. For each mage's 12 stat nodes, use four MP, three AGL,
three LCK, one HP and one DEF. Use the same per-node bonuses as the core.
Weapon-power nodes from a secondary weapon job also improve the primary
weapon's POW; this is a provisional way to make both jobs useful.

Place the three slot nodes on the outermost ring, and arrange the remaining
nodes so each has a path from the core that never requires a slot node.
Validate connectivity for both halves with all slot nodes blocked. A precise
cell-by-cell arrangement and a name for the two-handed job remain content work.

## Techniques

Each technique costs 3 SP to learn. All use the primary weapon's range and
normal physical hit, critical and sleep-waking rules, even when learned from a
secondary job. Multipliers apply to weapon attack power before enemy defense.
Techniques do not restore MP; ordinary damaging attacks still restore 2 MP.

| Job | Technique | Effect | MP | Charge |
|---|---|---|---:|---:|
| Knight | Disrupting Strike | 1x hit; reset an active enemy charge | 12 | 0.8 s |
| Knight | Weakening Strike | 1x hit; enemy attack power -25% for 12 s | 16 | 0.9 s |
| Two-handed | Heavy Blow | 1.5x hit | 20 | 1.2 s |
| Two-handed | Sweeping Strike | 0.8x hit per enemy within 3 units of target | 24 | 1.2 s |
| Archer | Pinning Shot | 1x hit; enemy charge speed -50% for 12 s | 16 | 0.9 s |
| Archer | Piercing Shot | 1x hit, ignoring 50% of enemy DEF | 16 | 0.9 s |

Statuses and disruption require positive damage; reapplying a status refreshes
its timer. Repeated interruptions are allowed. A disruptive hit still resolves
and costs MP if the enemy has finished charging. Status timers pause with the
game and clear with other enemy statuses. Enemy info shows weakened as `WK` and
pinned as `PN`. Pinning does not affect movement.

Select Techniques from the command menu, then a learned ability and enemy in
weapon range. Tactics can charge while approaching an out-of-range target;
an invalid target or insufficient MP cancels without spending MP. Tactics use
Disrupting Strike only against a charging enemy, skip already-weakened or
pinned targets, and require two living enemies in the sweep's 3-unit radius.
Use Enemy - Highest DEF to target the enemy with the most DEF. Put Attack
after technique rows to fall back when a technique cannot be used.

## Weapons

Initial base values, in Godot world units for range:

| Weapon | POW | Range |
|---|---:|---:|
| Dagger | 5 | 2.5 |
| One-handed sword | 12 | 2.5 |
| Two-handed sword | 16 | 3.0 |
| Bow | 9 | 12.0 |
| Rod | 4 | 2.5 |
| Orb | 3 | 2.5 |
| Staff | 7 | 2.5 |

The primary job replaces the dagger and determines the attack weapon; the
second job does not replace it. The bow is ranged. Tune these values and
animations together rather than treating range as just a UI label.

## Magic

### MP restoration

- Refill MP at arena entry, after applying any arena-clear level-ups.
- No passive regeneration or spell refunds. A weapon attack that deals damage
  restores 2 MP to its user, capped at maximum MP.
- Mid-arena level-ups do not restore MP. Items and ineffective attacks do not
  restore MP.

### Offensive families

Use this table for each four-level elemental or Astra family. A spell's node
cost is separate from its MP cost. All-enemy versions target valid enemies
within 5 world units of the selected enemy.

| Level | Target | Power multiplier | MP | Charge | Node SP |
|---|---|---:|---:|---:|---:|
| 1 | Single enemy | 1.0 | 6 | 1.25 s | 2 |
| 2 | Enemies in radius | 1.0 | 12 | 2.0 s | 4 |
| 3 | Single enemy | 1.75 | 24 | 3.0 s | 4 |
| 4 | Enemies in radius | 1.75 | 44 | 4.0 s | 8 |

For each target, use the following provisional damage calculation:

1. `effective_mag = (MAG + job_MAG_bonuses) * (1 + magic_node_bonus + matching_infusion_bonus)`.
   The infusion bonus is planned, not yet implemented.
2. `power = (2 * effective_mag + 1.5 * caster_level) * spell_multiplier`.
3. Multiply power by independent random variance in `[0.9, 1.1]`, then
   subtract half the target's DEF. Clamp this pre-affinity damage to at least 1.
4. Multiply by the target's elemental affinity, or by 1 for non-elemental
   spells. Apply the agreed affinity rules, including immunity and absorption;
   never turn an immune result into minimum damage.
5. Round the absolute result down to an integer, with a minimum of 1 only when
   the unrounded magnitude is nonzero. Positive results deal damage; negative
   results heal up to maximum HP.
6. Roll a critical hit independently for each target using the caster's LCK.
   Multiply positive damage by 1.5 and round down on a critical hit; immunity
   and absorption are unaffected. See [character stats](../gauntlet.md#character-stats)
   for the chance formula.

For example, at effective MAG 10 and level 1, the unvaried tier-1 power before defense is
21.5; tier 3 is 37.625. The level 2 and 4 versions use the same respective
power per target, although variance and defenses can make actual results
different. Keep intermediate values fractional until the final rounding.

### Healing, status and arcane spells

| Spell | Target/effect | MP | Charge | Node SP |
|---|---|---:|---:|---:|
| Cure | One living ally; 25% max HP | 6 | 2.0 s | 2 |
| Curara | One living ally; 50% max HP | 12 | 2.5 s | 4 |
| Curom | One living ally; 100% max HP | 24 | 3.0 s | 8 |
| Shell | One living ally; 1.5x DEF for 30 s | 10 | 2.0 s | 3 |
| Arise | One KO ally; revive at 25% max HP | 18 | 3.0 s | 4 |
| Darkness | One enemy; weapon accuracy 0 for 30 s | 10 | 2.0 s | 3 |
| Sleep | One enemy; sleep for up to 30 s | 12 | 2.5 s | 4 |
| Umbra | One enemy; non-elemental damage, 2.25x power | 25 | 3.0 s | Infusion |
| Lux | One enemy; non-elemental damage, 3.0x power | 40 | 3.5 s | Infusion |

Round percentage healing down and restore at least 1 HP for a valid target,
never above max HP. Cure healing and Arise are not improved by Green
Infusions. Arcane uses the damage calculation above with MAG and all learned
magic-strength nodes, but no Red/Green/Blue infusion bonus.

### Range and resolution

- Default spell cast range: 12 world units from caster to selected target,
  measured separately from the 5-unit all-enemy radius. Check valid target
  and range at selection and again when the charge completes.
- While charging, approach a target outside cast range. If the timer completes
  first, wait until the target is in range before resolving. Spend MP once on
  successful resolution, not on selection; cancel without spending it if the
  selected enemy is defeated. Cancel without spending it if another selected
  target becomes invalid or MP is no longer sufficient.
- Use the target's position at resolution as the radius center. Include the
  selected enemy and other valid living enemies in the radius; never charge MP
  per target. Apply damage, affinity and killing-blow EXP separately to each.
- Display unavailable spells and their costs clearly; tactics skip spells that
  are unlearned, unaffordable or lack a valid target.

## Infusion acquisition and inventory

- Normal enemy: 5% chance of one infusion on defeat. Roll once per enemy,
  independent of who lands the killing blow.
- Boss: one guaranteed infusion on defeat, instead of the normal enemy drop
  roll. Implement this when boss encounters are added.
- For both, choose uniformly from the 12 currently listed types: Strength,
  Red/Green/Blue Magic, the six elements, Light and Dark. Do not silently
  exclude an infusion because the party cannot currently use it.
- Drops enter the shared party inventory automatically. Equipping consumes one
  inventory copy; removing it returns one. Replacing an occupied slot returns
  the old infusion and equips the new one in the same operation. Duplicate
  non-power infusions are allowed but have no additional effect.
- Starting inventory contains no infusions. Use deterministic random seeds in
  tests; playtest drop frequency before adjusting rates or adding rarity.

## Initial affinity examples

Use neutral affinity for unspecified elements and apply the one-absorption
limit per enemy. These examples exercise the system without implying every
enemy must have an affinity:

| Enemy | Weakness | Resistance | Absorption | Immunity |
|---|---|---|---|---|
| Skeleton Minion | None | None | None | None |
| Skeleton Warrior | None | None | None | None |
| Skeleton Rogue | Fire | Ice | None | None |
| Skeleton Mage | Random, or none | None | Random, or none | Random, or none |

Apply each distinct element's multiplier once and multiply them together.
For example, Fire + Ice against the Skeleton gives `1.5 * 0.5 = 0.75`.
Each slime independently chooses one element and either weakness, absorption,
or immunity at spawn; all other elements are neutral.

## Playtest checks

- Reach useful core nodes with the initial 5 SP; compare tactics and item
  purchases against stat purchases. Check the level 5 and 20 job paths and
  ensure capped slot nodes do not block access to other skills.
- Compare melee and bow effectiveness, spell damage and MP use at several
  levels. Check the 5-unit area radius in the current 20-unit arena and tune
  it if multi-target spells rarely hit multiple enemies.
- Check the party can recover after several encounters, that healing is useful
  without making items irrelevant, and that Shell, Darkness and Sleep are
  useful without eliminating combat pressure.
- Track infusions earned per arena and time until a character can equip one;
  verify the guaranteed boss reward when bosses exist. Try duplicate power
  infusions and mixed-element attacks against resistance, weakness, immunity
  and absorption.
- Keep any changes here explicitly provisional until the numbers and layouts
  are accepted and incorporated into the main design documents.
