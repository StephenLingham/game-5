# Spellgarden

Spellgarden is a third-person arena game where a wizard casts automatically while you move, dodge, and collect crystals.

Use **WASD** to move. Click to look around with the mouse, or turn with the left and right arrow keys. **Space** jumps, **E** dashes, and **P** pauses. Choose **Exit Game** from the pause menu to end the session.

Follow the aisle from the **Spell Shop** into the **Arena Grounds**, with two arenas on each side of the avenue. Walk through an open arch to start a visit with one random unlocked spell. Gold XP orbs open the **Spell Shop** during the visit. Each level, choose one card to add a spell or upgrade a spell you have. Stat upgrade cards roll from Common to Legendary, with a 1% Legendary chance per card. You can carry up to four spells, and each spell can reach rank 10.

You can leave through the same arch at any time and keep the crystals you've collected. Build toward three spells to weather the first arena's final wave. Earn green crystals on early visits to unlock Fireball and Arcane Missile. Surviving **2:00** opens the next arena and pulls in every crystal still on the ground.

The final wave begins at **1:30**. Each arena brings denser waves, faster runners, and wider guardian slams than the one before it. Defeating the guardian slows the runners and reinforcements. Save a dash for its slam. Regular enemies and the guardian draw from the same crystal budget, sized to the cheapest spell still locked for that arena's color. A clear pays any unearned part of the budget.

Zap is the only spell unlocked on a fresh save. Stand on a spell tile in the **Spell Shop** to spend the matching crystals and unlock it for future visits. Crystal balances, partial payments, and unlocks save automatically. To start over, press **Esc** in the shop or grounds and choose **Reset all progress**.

Step onto the **Layout Lab** portal behind the starting spot in the Spell Shop to reach a circular hub. Eight open doors lead to wedge-shaped practice arenas, two at each campaign difficulty. Practice runs use your unlocked spells. Their crystals and clears belong to the practice run. The portal at the center of the hub returns to the Spell Shop.

| Arena order | Crystals | Spell prices |
| --- | --- | --- |
| 1 | Green | Fireball 12, Arcane Missile 24, Spinning Orbs 34 |
| 2 | Blue | Frost Bolt 16, Ice Shard 30 |
| 3 | Violet | Arcane Field 16, Arcane Bolt 26 |
| 4 | Amber | Fire Blast 16, Tornado 30 |

Build the Web release with `godot --headless --path . --export-release Web docs/index.html`, then run `./tools/export_web.ps1 -StampOnly` to version the pack URL. GitHub Pages serves the complete `docs/` directory.
