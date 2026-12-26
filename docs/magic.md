Magic
-----

There are 4 classes of magic: green, blue, red, arcane

Many spells come in multiple levels of strength. They use a common root
with suffixes to indicate the level. The second level spell has the same strength as
first level, but targets all enemies in range. The fourth level is the same as third, but
targets all enemies in range.
For these all-enemy spells, range is measured from the selected enemy: the
spell affects valid enemies within a radius of that target.
The all-enemy versions cost more MP than their corresponding single-target
versions.
If a selected enemy is defeated while a spell is charging, the spell is
cancelled without spending MP.

Characters start without spells, including the character named Mage. Job spells
are learned through the skill grid; Pyre is learned through the Red Mage grid.
Higher-level spell nodes have no separate prerequisite requiring earlier spell
levels; the normal grid-adjacency and SP rules apply.
The six elemental spell families, non-elemental Astra family, healing and
status spells are playable. Select Magic, then a school and a learned spell.
An unlearned or unaffordable spell cannot be cast.
Manual spell selection requires a target in range; tactics can approach an
out-of-range target while charging. A spell is cancelled without spending MP if
its selected target becomes invalid or the caster no longer has enough MP.
Damage spells spend MP when launched, then deal damage when their projectiles
reach each target. Projectiles track moving targets; if a target disappears or
the projectile expires before reaching it, that target takes no damage.
Magic damage uses MAG rather than STR. Magic-strength nodes from either job
increase MAG for damage spells of every school; they do not affect weapon
attacks or fixed-percentage healing. Flat MAG nodes increase the character's
MAG stat before those percentage bonuses are applied.

MP is refilled when entering a new arena. There is no passive MP regeneration or
spell refund. A normal weapon attack that deals damage restores 2 MP to its user, up to
their maximum; ineffective attacks and items do not restore MP. Level-ups restore
HP but do not refill MP during an encounter. Spell costs and timings are
provisional; see [playtesting defaults](./playtesting-defaults.md).
Physical techniques consume MP and do not restore it.

Reapplying Shell, Darkness or Sleep refreshes its duration to 30 seconds; their
effects do not stack. Status timers pause while the game is paused.
Beneficial status effects are removed when a character is KO'd and are not
restored on revival. All status effects are cleared when the party enters the
next arena. Tactics skip an already-affected target, while manual casts can
refresh an effect. The party HUD shows Shell as `SH`; enemy info shows
Darkness and Sleep as `BL` and `SL`.

Green Magic
-----------

Green magic is earth and water elemental, with healing and protective spells.

* Terra/Terris/Terara/Terrom: earth element damage
* Aqua/Aquis/Aquara/Aquom: water element damage
* Cure/Curara/Curom: restore health (25%, 50% and 100% - all levels are single target)
* Shell: increase defense by 1.5x for 30s (damage after defense is rounded down)
* Arise: restore KO character to 25% health

Green Magic Infusions increase damage spell power, but do not affect the fixed
healing percentages of Cure/Curara/Curom, Shell or Arise.

Blue Magic
----------

Blue magic is air and ice elemental, with status effects (beneficial for
the party and harmful for enemies).

* Gale/Galis/Galara/Galom: air element damage
* Frost/Frostis/Frostara/Frostom: ice element damage
* Darkness: reduces an enemy's weapon-attack accuracy to 0 for 30s
* Sleep: stops an enemy from performing any actions for 30s (or until hit by a weapon attack)

An enemy affected by Darkness always misses weapon attacks. Normally, enemy
weapon hit chance is `100 / (100 + target AGL)`.
Sleep pauses an enemy's current charge, which resumes when it wakes. Any
successful weapon hit wakes the enemy, even if the attack is absorbed or deals
no damage.
Blue Magic Infusions increase damage spell power, but do not affect Darkness
or Sleep.

Red Magic
---------

Red magic is lightning and fire elemental, with purely offensive spells.

* Bolt/Boltis/Boltara/Boltom: lightning element damage
* Pyre/Pyris/Pyrara/Pyrom: fire element damage
* Astra/Astris/Astrara/Astrom: non-elemental damage

Arcane Magic
------------

Arcane magic is the top tier magic,

* Umbra: non-elemental damage
* Lux: ultimate non-elemental damage

Umbra and Lux are available only while a Dark Infusion or Light Infusion,
respectively, is equipped. See [infusions](./infusions.md).
