Skills
------

Characters learn new skills from the skill grid. This is a hexagonal grid where each
cell is a learnable skill or bonus.

The grid is divided into 3 areas - initially only the central area is visible.
This area contains things shared by all characters: eg. strength boosts, HP bosts,
additional tactic rows, usage of basic accessories (TODO).

The left and right halves ("semicircular arcs") then fit around this central core and can
be activated when the character reaches level 5 and then 20. At these levels the character can
choose a job (up to 2 jobs per character). The selected job determines which skills
and bonuses appear in the left and right halves.
The second job must be different from the first. Job selections are permanent.
Selecting a job does not cost SP or require an adjacent learned cell; reaching
the required level is enough. Selecting it does not create an active starting
point in the job area: job nodes must be reached through learned core nodes.

The central cell just shows the character portait. This cell starts "active", so the first
layer out are available to activate.

Jobs
----

Each job specialises in one area. The first job selected determines the character's primary
attack, and the second job is secondary.

* Knight (One handed sword)
* <to be decided> (Two handed sword)
* Archer
* Green Mage
* Blue Mage
* Red Mage

The magic jobs have cells for each level of each spell, magic strength bonuses, MP increases, etc..
The weapon jobs have cells for physical techniques, weapon usage, strength bonuses, HP increases etc...
Each job also has a few cells for adding infusion slots to their weapon. (See [infusions](./infusions.md))
Future technique cells are visible but cannot be learned until their techniques are implemented.

The green mage uses a rod, the blue mage uses an orb, and the red mage uses a staff.
The weapon jobs use a sword, two-handed sword and a bow.
Characters use a dagger before they select their primary job.

Learning Skills
---------------

Each cell has an SP (skill point) cost from 1 to 5 SP, depending on the kind
of node. Only cells adjacent to a learned skill are available to
learn. The player moves a cursor around the grid and can select skills if they have enough SP.
After learning a skill, the SP is deducted, and the adjacent cells are made available.
Characters start with 5 SP at level 1 and gain 2 SP for each level gained.

Open Skills from the main menu. Use the D-pad or arrow keys to navigate the grid, X/Enter
to learn a skill, and L1/R1 or Q/E to switch characters. At level 5, confirm
on the portrait and use left/right to choose a permanent primary job. At level
20, confirm on the portrait again to choose a different secondary job.
The portrait details describe job selection; character attributes and weapon
details are available from the Party screen in the main menu.
Circle/Backspace returns to the main menu. The screen shows each node's cost, effect
and availability; spell nodes also show their tier, targets, effect and MP cost.
Technique nodes show their effect, MP cost and charge time.
Selecting a job reveals its half of the outer grid.

Infusion slot nodes from either job can increase the primary weapon's slots, but
cannot be learned once that weapon has reached its maximum of 5 slots.
Grid layouts must provide alternate routes so a blocked infusion slot node
does not make other skills unreachable.

Specific Layout
---------------

Example of the grid showing the initial 2 layers (before any jobs are unlocked).
Job selection is made from the portrait at the appropriate level; it does not
cost SP or require adjacency.
```
           __
        __/  \__
     __/  \__/  \__
    /  \__/  \__/  \
 __ \__/  \__/  \__/ __
/  \/  \__/  \__/  \/  \
\__/\__/  \__/  \__/\__/
    /  \__/  \__/  \
    \__/  \__/  \__/
       \__/  \__/
          \__/
```

The first 2 layers (18 cells) have:
* 3 tactics slots (taking the initial 5 up to 8); each job grid adds one more
* 12 general stat upgrades, including two flat MAG +2 upgrades
* 3 party-wide item capacity upgrades, one each for potion, hi-potion and
  revive: each increases that item's maximum restored at each level by 1.
  Potion capacity is available immediately; hi-potion and revive are in the next ring.

The next 3 layers (72 cells total, 36 cells for each semicircular half) are for the job specific cells.
Mage spell families are grouped by direction: tier 1 spells are in the inner
job ring, tiers 2 and 3 in the middle ring, and tier 4 in the outer ring.
Standalone spells do not have a tier-based placement.

=== One handed sword
* upgrades for stats, mostly HP, STR, DEF
* 3 additional infusion slots
* 1 tactic slot, 4 weapon POW +2% upgrades
* Disrupting Strike, Weakening Strike and 8 future techniques

=== Two-handed sword
* upgrades for stats, mostly HP, STR, DEF
* 3 additional infusion slots
* 1 tactic slot, 4 weapon POW +2% upgrades
* Heavy Blow, Sweeping Strike and 8 future techniques

=== Archer
* upgrades for stats, mostly HP, STR, DEF
* 3 additional infusion slots
* 1 tactic slot, 4 weapon POW +2% upgrades
* Pinning Shot, Piercing Shot and 8 future techniques

=== Green Mage
* the Green Magic spells (see [magic](./magic.md))
* upgrades for stats, mostly MP, AGL, LCK, including 4 flat MAG +2 nodes
* 1 tactic slot, 3 magic strength +2% upgrades
* 3 additional infusion slots

=== Blue Mage
* the Blue Magic spells (see [magic](./magic.md))
* upgrades for stats, mostly MP, AGL, LCK, including 4 flat MAG +2 nodes
* 1 tactic slot, 6 magic strength +2% upgrades
* 3 additional infusion slots
* (rest to be decided and added here)

=== Red Mage
* the Red Magic spells (see [magic](./magic.md))
* upgrades for stats, mostly MP, AGL, LCK, including 4 flat MAG +2 nodes
* 1 tactic slot, 4 magic strength +2% upgrades
* 3 additional infusion slots
* (rest to be decided and added here)

Other ideas for skills:
* 