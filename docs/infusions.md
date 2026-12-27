Infusions
---------

Infusions are special (non-combat) items that enhance a weapon.
They are obtained from enemy drops and boss rewards.
Acquired infusions appear in a brief on-screen notice; simultaneous rewards
are shown in order.

Each weapon has number of infusion slots, and more can be added by activating
these nodes in the skill grid. The basic dagger weapon has 1 slot. The
job specific weapons start with 2, and go up to 5.
Slot nodes from either job increase the primary weapon's slots. Once it has
5 slots, no further infusion slot nodes can be learned.
When the first job's weapon replaces the dagger, an infusion in the dagger's
slot automatically transfers to the new weapon.

The player can infuse their weapon by placing an infusion item into a slot, and
then the infusion's effect is applied. Effects don't usually add to stats (these
are inmproved by levelling up or using the skill grid). MOst directly increase 
weapion power (POW) or add an element to the attack.
Unequipped infusions are held in a shared party inventory. Infusions can be
removed freely and returned to that inventory for reuse.
In the paused menu's Infusions screen, use left/right to select a weapon slot.
Press right past the last slot to browse the inventory without equipping; left
from the first column or Backspace / Circle returns to the weapon slots.
Alternatively, press Enter / X on a weapon slot to choose an infusion to equip.
Navigate the inventory with the D-pad or arrow keys, then press Enter / X to
equip it, replacing any infusion already in the slot. Backspace / Circle
cancels the choice or returns to the menu.
Press R / Square to remove an equipped infusion; Q/E or L1/R1 switches characters.
Multiple copies of the same infusion can be equipped on a weapon. Only
power-increasing infusions have stacking effects, and their percentage bonuses
add together. Tier 1 power infusions give +10% per copy. Duplicate elemental
and spell-granting infusions do not add another effect of the same type.
If different elemental infusions are equipped, weapon attacks carry all of
their elements. Multiply the target's affinity for each element together to
determine the attack's total affinity multiplier, applying each distinct
element's affinity only once (see [elements](../gauntlet.md#elements)).

List
----

* Red Magic Infusion - increases effective MAG for red magic spells
* Green Magic Infusion - increases effective MAG for green damage spells, but
  not Cure/Curara/Curom, Shell or Arise
* Blue Magic Infusion - increases effective MAG for blue damage spells, but
  not Darkness or Sleep
* Strength Infusion - increases the weapon's POW
* elemental infusions - one for each element, adds the specific element to
  a weapon attack
    * Fire, Ice, Water, Lightning, Air, Earth
* Light Infusion - allows the character to use Lux (Arcane magic)
* Dark Infusion - allows the character to use Umbra (Arcane magic)
* TODO - additional infusions

Lux and Umbra are available only while their corresponding infusion is equipped.
Red, Green and Blue Magic Infusions do not increase Arcane spell power.

Fusion
------

All tiers appear together in the scrollable inventory, with tier badges.
Select an infusion in the inventory and press Square / R to open the fusion
confirmation dialog. Confirm or cancel in the dialog. Fusion is irreversible
and uses only unequipped copies in the shared inventory. Three identical
infusions produce one infusion of the next tier, up to tier 3; three tier-2
copies are required for one tier-3 copy. Enemy and boss drops remain tier 1.

| Infusion | Tier 1 | Tier 2 | Tier 3 |
|---|---|---|---|
| Strength | +10% POW | +20% POW | +30% POW |
| Red, Green, Blue | +10% effective MAG | +20% effective MAG | +30% effective MAG |
| Elemental | Element | Element, +5% POW | Element, +10% POW |
| Light, Dark | Grants its spell | Grants its spell, +10% spell power | Grants its spell, +20% spell power |

Strength and magic bonuses add across equipped copies. For each elemental or
spell infusion type, only the highest equipped tier applies; different
elemental types' POW bonuses add together. Light boosts only Lux, and Dark
boosts only Umbra. Fusion changes are saved at the next normal arena-clear
checkpoint, not immediately.