# Spellgarden

Spellgarden is a third-person arena game where a wizard casts automatically while you move, dodge, and collect crystals.

Use **WASD** to move. Click to look around with the mouse, or turn with the left and right arrow keys. **Space** jumps, **E** dashes, and **P** pauses. Choose **Exit Game** from the pause menu to end the session.

Press **Tab** between arena visits to open **Mage Team**. Select one to four unlocked mages. You control the first mage you select, and the whole team contributes its weapons, passives, and ultimates. Your team saves automatically.

| Key | Mage | Unlock | Starting weapon | Passive | Ultimate |
| --- | --- | --- | --- | --- | --- |
| 1 | Fire | Available from the start | Fireball | +1% team spell damage per level | Meteor Shower drops five explosive meteors |
| 2 | Frost | Clear Verdant Ruins | Frost Bolt | +1% team attack speed per level | Frost Nova damages and freezes every enemy for 3 seconds |
| 3 | Arcane | Clear Azure Basin | Arcane Field | +1% team spell size per level | Gravity Well pulls nearby enemies into a vortex |
| 4 | Lightning | Clear Amethyst Court | Lightning Bolt | +1 Lightning Bolt projectile every 3 levels | Thunder Judgment deals 50% of every enemy's maximum HP |
| 5 | Dark | Defeat the Cinder Sovereign | Spinning Orbs | +1 Spinning Orbs bounce every 3 levels | Soul Reap marks and executes one random enemy |

Follow the aisle into the **Arena Grounds** and walk through an open arch to begin. Each mage equips their starting weapon at rank 1 and fills one of the team's four spell slots. Collect gold XP orbs to add a purchased spell to a spare slot or upgrade an equipped spell. Stat upgrade cards roll from Common to Legendary, and spells can reach rank 10. Use the number keys to cast your team's ultimates. They first charge after 24 seconds, and each cast puts the whole team on a 12-second cooldown in addition to the mage's own recovery time.

You can leave through the entrance at any time and keep the crystals you've collected. Surviving **2:00** opens the next arena and pulls in every crystal still on the ground.

The final wave begins at **1:30**. Each arena brings denser waves, faster runners, and wider guardian slams than the one before it. Defeating the guardian slows the runners and reinforcements. Save a dash for its slam. Regular enemies and the guardian draw from the same crystal budget, sized to the cheapest spell still locked for that arena's color. A clear pays any unearned part of the budget.

Zap is available in the level-up shop on a fresh save. Stand on a spell tile in the **Spell Shop** between visits to spend crystals and add that spell to your future level-up choices. Mages always bring their starting weapons. Crystal balances, partial payments, and unlocks save automatically. To start over, press **Esc** in the shop or grounds and choose **Reset all progress**.

Step onto the **Layout Lab** portal behind the starting spot in the Spell Shop to reach a circular hub. Eight open doors lead to wedge-shaped practice arenas, two at each campaign difficulty. Practice runs use your team and unlocked spells. Their rewards stay in the lab. The portal at the center of the hub returns to the Spell Shop.

| Arena order | Crystals | Spell prices |
| --- | --- | --- |
| 1 | Green | Fireball 12, Arcane Missile 24, Spinning Orbs 34 |
| 2 | Blue | Frost Bolt 16, Ice Shard 30 |
| 3 | Violet | Arcane Field 16, Arcane Bolt 26 |
| 4 | Amber | Fire Blast 16, Tornado 30 |

Build the Web release with `godot --headless --path . --export-release Web docs/index.html`, then run `./tools/export_web.ps1 -StampOnly` to version the pack URL. GitHub Pages serves the complete `docs/` directory.
