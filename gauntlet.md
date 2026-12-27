Game Outline
============

I want to create a video game.
It will be 3D, using a game engine that is free for open source usage.
The game is an RPG/battle arena hybrid, a bit like a gauntlet or "trial" game.
Single player, no networking or multiplayer is needed.

**Engine:** Godot 4.7 (GDScript)

UI setup
--------

The UI uses the [gohud](https://thruthesky.github.io/gohud/) add-on with its
`medieval_dark` preset. Initialize the submodule after cloning, then import:

```sh
git submodule update --init --recursive
godot --headless --path . --import
```

Use gohud widgets and styling for game UI. The custom skill-grid drawing and
world-space combat indicators remain Godot-native where gohud has no equivalent.
Use gohud text roles and theme colors rather than hard-coded fonts, sizes, or text colors,
except for the fixed-size text drawn inside skill-grid hexagons.
The editor plugin is optional. To preview gohud's medieval example or widget gallery,
open `addons/gohud/examples/medieval/medieval.tscn` or
`addons/gohud/examples/gallery/gallery.tscn` in Godot and run the scene (F6).
The project-local gohud agent skill is in `.agents/skills/gohud`; start a new agent
session after installation to make it available.

Gameplay
--------

The gameplay involved entering an arena and defeating one or more enemies; once the enemies
are defeated a glowing portal opens near the north wall. Walking the party leader into the
portal advances to the next arena.

The arenas should be selected from a variety of shapes eg. round, square, semicircular;
with a variety of terrains, eg. grassy, snow, indoor castle, desert. (Currently only a square
grassy arena is implemented.)

The enemies are chosen at random, and get harder as the player progresses through the stages.
Enemy HP, strength, and defense scale with the current stage. The number of enemies
increases early on, then varies from two to four per arena. Goblins charge quickly,
Orc Brutes are slow and durable, Skeleton Archers fight at range, and Slimes have
unpredictable elemental affinities. Movement speeds are fixed by species: Goblins 3.0,
Orc Brutes 1.75, Skeleton Archers 2.5, and Slimes 2.35 units per second.
Encounters alternate clustered and spread formations. Every 10 stages, one larger,
labelled boss of a random existing species appears with zero to two regular enemies.
The boss has twice the species' HP and 50% more attack power and defense, rounded
up where needed.

After defeating the boss (and before starting the first arena), there is a "rest stop" arena
where players can replenish items, and purchase new weapons, accessories and spells (not yet implemented).

Between stages, the party is fully healed (including reviving any KO'd members),
MP is refilled, and all items are replenished to their maximum counts.

If all three party members are defeated, the player returns to the stage after the
last boss they passed (or stage 1 if none), fully healed with MP and items restored.
Earned character progression is retained.

Player Characters
-----------------

The player controls a party of 3 characters with different appearances. One character is
the party leader (but may be switched during play) and is directly controlled by the player.
When idle, the other characters follow behind and to either side of the current leader,
forming a V relative to the leader's facing direction.
Hero, Warrior, and Mage use the KayKit knight, barbarian, and mage models, respectively,
with movement, action, and death animations. Enemy appearances remain placeholders.
Camera is third person, hovering above the party leader to see an area of the battle arena.

Combat
------

Combat is a realtime/turn based hybrid. Each character chooses an action (either by automation
called "tactics" to be described later) or by directly player input. The character then waits
a charging time depending on the action chosen, when the charge is complete they perform the action.
The loop then repeats. Enemies also follow the same process, but their actions are programmed by
automation only.

If the player selects an action for a character while another is charging, then the charge is cancelled
and the new action starts to charge; there is no credit for the partial charge.

After an action completes, subsequent automated actions are selected by the tactics engine; attacks
do not repeat independently of tactics. The next automated action is selected about one second
after the action animation finishes. Party weapon attacks charge for 0.6 seconds.

Player character weapon attacks always hit. Enemy weapon attacks have a hit
chance of `100 / (100 + target AGL)`; an enemy affected by Darkness always
misses its weapon attacks.

Active status effects appear as icons above floating HP bars and in the party or
selected-enemy status panel; hovering over a panel icon describes the effect.
The party panel reserves space for one icon per character. If characters gain
multiple simultaneous statuses, choose a way to display them in that space.

Characters and enemies should move during the charging phase to remain within range of the target of the action.
The party leader can be moved manually by the player and this overrides the automatic movement temporarily.
Other characters only returns to their formation behind party leader if they are not charging or performing
an action.

When a character or enemy begins charging an action, a coloured arc is drawn between the attacker and
the target — blue for player characters attacking, orange for enemies, green for item usage. The arc
follows both combatants, appears as a ribbon with soft edges, and fades out over 2 seconds.
It disappears early if either combatant is removed.

All party members (including the leader) follow their configured tactics whenever they are idle.
The default tactic for every character is "Enemy - Closest → Attack". Manual commands issued to
any party member via the command menu take precedence — tactics only fire when that character is idle.
Moving the leader with the left stick overrides the automatic charge movement temporarily.

Controls
--------
The game should use a gamepad for input (with keyboard for backup).

| Action | Gamepad | Keyboard |
|--------|---------|----------|
| Move party leader | Left stick | WASD |
| Camera orbit | Right stick | HJKL (H left, J down, K up, L right) |
| Menu navigation | D-pad | Arrow keys |
| Confirm | Cross (X) | Enter |
| Back | Circle | Backspace |
| Enemy select next/prev | D-pad left/right | Left/right arrows |
| Leader switch next/prev | D-pad up/down | Up/down arrows |
| Open main menu | Triangle | M |
| Actions: switch character | L1 / R1 | Q / E |
| Tactics: switch character | L1 / R1 | Q / E |
| Skills / Party: switch character | L1 / R1 | Q / E |
| Tactics: move row down | Square | S |
| Quit game | — | Escape |

The camera follows the party leader with smooth exponential interpolation and a raised pivot
point to avoid floor clipping. The camera ignores collisions with its current leader while
still avoiding walls and other obstacles. When the player moves, the camera gradually drags behind the movement
direction. The right stick (or HJKL) can manually orbit the camera; it auto-recentres when
the player moves.

Pressing left/right enters enemy selection mode. Each press moves to the next enemy in
the arena placing a circle/cursor on them and displaying info at the top left of the screen.

Pressing up/down instantly switches the party leader to the next/previous alive character.
The camera glides smoothly to the new leader. The leader's row in the character info panel
is highlighted with a blue background.

Pressing A opens the command selection window. A menu appears at the bottom left with the
available combat actions. Selection in this menu uses up/down and A to confirm, B to cancel.
The selected character starts as the party leader and is marked by a cursor above them.
L1/R1 or Q/E cycles through living party members without changing the leader; switching
returns any submenu to the new character's top-level actions. Browsing or cancelling leaves
existing charges intact; confirming a valid action and target replaces that character's charge.
The game pauses while the menu is open. The menu stays open (showing the selected action
highlighted in green) while choosing a target. For actions that need a target, use the
circle/cursor — left/right for enemies, up/down for party members.
Camera orbit controls remain available while action menus and target selection are open,
but not while the main menu is open. When selecting an enemy for an action, the camera
swings horizontally around the leader towards the selected enemy and returns to its
previous view when the target is confirmed or cancelled.

UI
--
The UI contains 5 main areas.

 * top left is the info area; this shows info about a selected enemy when in selection mode, or choosing
   a target in command mode.
 * top right shows the current stage number.
 * bottom left is for the command selection window which only appears in this mode (after pressing A).
   The menu supports submenus (e.g. Item opens a list of available items with counts).
 * bottom right is the character info area. This area shows one horizontal row per character with:
     * a small bar showing the name of the action being charged and its progress — yellow while
       charging, green while the action is executing
     * Character's name (cyan for the party leader, yellow with ">" prefix when selected as target)
     * Character's hit points (HP) — text overlaid on the bar
     * Character's mana points (MP) — text overlaid on the bar
     * The party leader's row has a blue-tinted background highlight
     * Status badges, such as `SH` for Shell
 * immediately left of the character info area are item slots with current-stock badges; empty slots are disabled.

Additionally:
 * Billboarded HP bars float above each character (blue) and enemy (orange) in the 3D world.
 * Floating damage numbers appear above targets when hit — blue for damage to enemies, orange for
   damage to characters, green with a "+" prefix for healing.

Character Stats
---------------

Characters have the following stats:
* hit point (HP)
* mana points (MP)
* strength (STR)
* magic strength (MAG)
* defense (DEF)
* agility (AGL)
* luck (LCK)

Luck determines the critical-hit chance for weapon attacks and damaging spells,
including enemy attacks. The chance is `clamp(0.01 + (LCK - 5) * 0.99 / 212, 0, 1)`:
starting LCK 5 gives 1%, and LCK 217 gives 100%. The latter is the Mage's
level-100 LCK with the core and two mage-job Luck bonuses. Each target of an
area spell is rolled separately. Critical hits multiply positive damage by 1.5
after defense and affinity, rounding down; immunity and absorption are unchanged.

Characters also have a level (LVL) and experience (EXP).
Characters have skill points (SP) they can spend to learn new skills.

Experience & Levelling
----------------------

Characters earn EXP in two ways:
* **Killing blow** — the character who lands the killing blow on an enemy earns
  EXP equal to 10 x the enemy's stage
* **Arena clear bonus** — when the last enemy is defeated, each living party
  member earns `floor(15 × log₂(stage + 1))` EXP before the checkpoint is saved.
  Stages 1, 10 and 100 award 15, 51 and 99 EXP respectively.

EXP needed to level up: 50 x level^1.5 (e.g. level 1→2 needs 50, level 2→3 needs 141,
level 3→4 needs 260, etc.)

On level up, the character's stats increase by fixed growth rates that differ per
character, and HP is restored to max. MP is not refilled by a level-up.

| Stat Growth | Hero | Warrior | Mage |
|-------------|------|---------|------|
| HP          | +12  | +15     | +8   |
| MP          | +4   | +2      | +8   |
| STR         | +3   | +4      | +1   |
| MAG         | +2   | +1      | +4   |
| DEF         | +2   | +3      | +1   |
| AGL         | +2   | +1      | +3   |
| LCK         | +1   | +1      | +2   |

Starting MAG is 10 for Hero and Warrior, and 15 for Mage. Each selected
mage job adds 5 base MAG; weapon jobs add none. Magic-strength skill nodes
increase MAG by 2% each for damage spells of every school.

A "LEVEL UP!" floating number appears above the character in yellow when they level up.
The character info panel shows each character's level next to their name and an EXP bar
showing progress toward the next level.

Every level gained, the character gets 2 skill points (SP) to spend.

Combat Actions
--------------

The combat actions are:
* attack - use the character's weapon to attack the enemy (info about weapons and damage later)
* magic - opens a submenu (info about all spells later)
  * red magic - offensive magic
  * green magic - healing and protective magic
  * blue magic - status effects and debuffs
  * arcane magic - top tier ultimate spells
* item - use an item (all items later)

Weapons & Attacking
-------------------

Characters each get one weapon and all start with a dagger.
The dagger is a close range weapon and has a low power (POW) stat.
Other weapons have higher power stats.

Weapon is automatically changed when the character selects their primary job.
Green mage: rod - low power stat
Blue mage: orb - very low power stat
Red mage: staff - medium power stat
Knight: One-handed sword - high power stat
<to be decided>: two-handed sword - highest power stat
Archer: bow - medium power stat

Magic
-----
See [magic.md](docs/magic.md)

Elements
--------
Some enemies have elemental affinity. This means they might be resistant to a particular
element (dealing half damage), or even absorb that element (damage heals instead). Enemies may also have a weakness for a specific element, causing it to do 1.5x damange.
Enemies may also be immune to an element, causing it to deal no damage.

Elemental affinities are multipliers: resistance is x0.5, absorption is x-1,
weakness is x1.5, immunity is x0, and a neutral affinity is x1. For an attack
with multiple elements, multiply the affinities together to obtain the total
multiplier, applying each distinct element's affinity once even if that element
has multiple infusions. A negative result heals instead of dealing damage.
An enemy can absorb at most one element.
Elemental affinities are usually fixed by enemy type or species. Each slime
instead absorbs, is immune to, or is weak to one randomly chosen element when
it spawns; its other elements are neutral.
The selected enemy's info panel shows its weaknesses, resistances, immunities,
and absorptions; elements not listed are neutral.

The elements are earth, water/aqua, lightning/thunder, fire, air/aero and ice/blizzard.
(Some elements have slightly different names when naming spells).
They come in opposed pairs:
* earth <-> air
* water <-> lightning
* fire <-> ice

Items
-----

Items are used via the command menu's Item submenu. The player selects an item, then selects
a party member to use it on. The character charges the item use for 0.45 seconds (75% of an attack)
and a green arc is shown between the user and the target.

Items are replenished to their maximum counts after advancing to the next arena.

* potion (x3) - restores 25% of the character's HP
* hi-potion (x1) - restores 50% of the character's HP
* revive (x1) - restores a KOed character to 25% HP; the character reappears at the
  location where they were defeated

Status Effects
--------------
None for now

Main Menu
---------
The main menu, opened by Triangle on a PlayStation controller or M on the keyboard.
It shows the characters with their stats and selected jobs on the right, and the menu entries
on the left.

Show the following entries:
 * Tactics - open tactics editor
 * Skills - open the skill grid
 * Party - view each character's vitals, jobs, weapon and attributes

The Party screen starts with the leader. L1/R1 or Q/E switches characters, and
Circle/Backspace returns to the menu. Its radar uses a shared scale across the
party and shows effective MAG; the outer-ring value is displayed alongside it.
Weapon POW includes skill and infusion bonuses; icons show its active elements.
The Party, Skills and Tactics screens show the selected character in a floating
preview at the top left. The character cheers when selected, then idles while the menu is open.

Saving
------

Choose one of ten save slots on startup. The game automatically saves an
arena-clear checkpoint in human-editable JSON; see [saving](docs/saving.md)
for locations, editing instructions, and checkpoint behavior.


Tactics - Character "AI"
------------------------

Each character has a set of tactics that the player can set.
A tactic is a condition and action pair. They are evaluated from top
to bottom whenever a character needs to pick their next action.
The first condition that is satisfied causes that action to be chosen.
Conditions also have an implied target; for example, "Enemy - Closest" 
implicitly targets the closest enemy, and "Ally - HP < 50%" implicily
targets the party member with less than 50% HP.

There is a menu entry for customising tactic in the main menu.
When selected, it opens the tactics editor.

The editor shows the list of tactics as a grid, for now with 5 rows; all initially are
empty. A cursor points to one of the cells of this grid and can be moved with the d-pad
(or arrow keys). X/Cross will select the current cell and perform an action.

Each row has 3 columns:
 1. an on/off toggle - selecting will toggle this row (off rows are skipped when selecting
    actions)
 2. the condition - selecting this will open a submenu to choose a condition
 3. the action - selecting will open a submenu to choose an action

Condition and action choices appear to the right of the grid and scroll when needed.
Circle returns from a choice list to the grid without changing the selection.
Circle returns to the main menu.

The tactics menu also shows the current character being edited, and the shoulder buttons
(L1/R1 on playstation, and Q/E on keyboard) can be used to switch between characters.

Tactics - Conditions
--------------------

Conditions are as follows:
* Enemy - Any: triggers is any enemy is detected, selects one at random
* Enemy - Closest: triggers if an enemy is detected, selects the closest
* Enemy - Party Leader Target: targets the last enemy selected by the current
    party leader, until that enemy dies, leaves the arena, or the leader targets another enemy
* Enemy - HP < 50%: targets the living enemy with the lowest HP percentage below 50%.
* Enemy - Group of 2+: targets a living enemy with another living enemy within
    the 5-unit area-spell radius.
* Enemy - Weak to <element>: targets a living enemy weak to the chosen element
    (earth, water, lightning, fire, air, or ice). If none match, the next tactic is tried.
* Enemy - Vulnerable to <element>: targets a living enemy that is weak, resistant,
    or neutral to the chosen element, but not immune or absorbing.
* Enemy - Highest HP / Lowest HP: targets a living enemy with the highest / lowest
    current HP amount. If that target cannot receive the action, the next tactic is tried.
* Enemy - Highest DEF: targets the living enemy with the highest defense.
* Enemy - Sleeping / Blinded: targets a living enemy affected by Sleep / Darkness.
* Enemy - Not Sleeping: targets a living enemy not affected by Sleep.

* Ally - KO: ally has 0 hp
* Ally - HP < 75%: ally less than 75% HP
* Ally - HP < 50%: ally less than 50% HP
* Ally - Any: trigger if any ally makes sense for the selected action (see the
  note about implicit conditions in the Tactics - Actions heading)

For Enemy condition, color the whole row in pale red; for Ally conditions use
pale blue. Rows that are toggelled off (or have no condition set) use Gray.

Tactics - Actions
-----------------

Actions are as follows:
* Attack - use the attack action
* Item: <item> - one action per item in the game, uses the specific item
* Magic: <spell> - one action per spell in the game
* Technique: <technique> - one action per learned physical technique

Some actions also include an implicit condition which is AND-ed with the
chosen condition. For example, items like potions will not be used
if the target already has 100% HP; item like revive (not implemented yet) will not
get used if the character is not KO'ed (0 HP). Items will only be selected for
use if the pary has enough in inventory.
Technique tactics also check their target's status or nearby enemies where
appropriate; see [playtesting defaults](docs/playtesting-defaults.md#techniques).

Skills
------

See [skill grid](docs/skills.md)

Remaining TODOs
===============

Combat & Actions
----------------
* Add infusion-granted arcane spells.
* Character stats screen in main menu (stats on right side)

Arenas & Progression
--------------------
* Multiple arena shapes (round, square, semicircular)
* Multiple terrain types (grassy, snow, indoor castle, desert)
* Boss enemies every 10 stages (much stronger than normal)
* Rest stop arena after boss (replenish items, purchase weapons/accessories/spells)
* Arena variety selection (random or sequential)

Tactics
-------
* More conditions (e.g. "Enemy - Weakest", "Ally - Being Targeted")
* More actions as they are added (spells, defend, etc.)
* Save/load tactic configurations

Visual & Audio
--------------
* Low-poly character and enemy models (currently colored capsules)
* Attack/hit/death animations
* Sound effects and background music
* Particle effects for attacks, healing, portal
* Arena environment decoration (trees, rocks, torches, etc.)

UI & Polish
-----------
* Main menu character stats panel (right side)
* Damage/heal number animations (scale bounce, etc.)
* Screen shake on hits
* Battle start/end transitions