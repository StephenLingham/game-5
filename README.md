# Spellgarden

Spellgarden is a third-person arena game where a team of mages casts automatically while you move, dodge, and collect crystals.

Use **WASD** to move. Click to look around with the mouse, or turn with the left and right arrow keys. **Space** jumps, **E** dashes, and **P** pauses. Choose **Exit Game** from the pause menu to end the session.

Start in the circular **Mage Hall**. Walk up to an unlocked mage and press **F** to select your starter. Stand on a locked mage's floor pad to pay their price in crystals. The portal leads to the **Spell Shop** and **Arena Grounds**. Your unlocked roster, partial payments, and starter choice save between visits.

| Key | Mage | Unlock | Starting weapon | Passive | Ultimate |
| --- | --- | --- | --- | --- | --- |
| 1 | Fire | Available from the start | Fireball | +1% team spell damage per level | Meteor Shower drops five explosive meteors |
| 2 | Frost | 12 green crystals | Frost Bolt | +1% team attack speed per level | Frost Nova damages and freezes every enemy for 3 seconds |
| 3 | Arcane | 16 blue crystals | Arcane Field | +1% team spell size per level | Gravity Well pulls nearby enemies into a vortex |
| 4 | Lightning | 16 violet crystals | Lightning Bolt | +1 team projectile or orb every 3 levels | Thunder Judgment deals 50% of every enemy's maximum HP |
| 5 | Dark | 20 amber crystals | Spinning Orbs | +1 team bounce every 3 levels | Soul Reap marks and executes one random enemy |

Walk through an open arena arch with your starter. Collect XP orbs to recruit unlocked mages, add purchased spells to spare slots, or upgrade equipped spells. You can recruit up to three teammates per visit. Each mage brings a rank-one starting spell and a party-wide aura. The mages share movement, health, and XP, and each aims from their place in the formation. Spells can reach rank 10, and stat cards roll from Common to Legendary.

Use **1–5** to cast individual ultimates or **Q** to cast all ready ultimates together. Each mage's ultimate starts charging when they join and becomes ready after 24 seconds. Each one cools down independently.

You can leave through the entrance at any time and keep the crystals you've collected. Surviving **2:00** opens the next arena and pulls in every crystal still on the ground.

The final wave begins at **1:30**. Each arena brings denser waves, faster runners, and wider guardian slams than the one before it. Defeating the guardian slows the runners and reinforcements. Regular enemies and the guardian draw from the same crystal budget, sized to the cheapest mage or spell still locked for that arena's color. A clear pays any unearned part of the budget.

Zap is available on a fresh save. Stand on a spell tile in the **Spell Shop** between visits to spend crystals and add that spell to your future level-up choices. Mage recruits take priority for open spell slots. To start over, press **Esc** between visits and choose **Reset all progress**.

Step onto the **Layout Lab** portal in the Spell Shop to reach a circular practice hub. Eight open doors lead to wedge-shaped practice arenas, two at each campaign difficulty. Use your saved starter, unlocked mages, and purchased spells. Practice rewards stay in the lab. The center portal returns to the Spell Shop.

| Arena order | Crystals | Spell prices |
| --- | --- | --- |
| 1 | Green | Fireball 12, Arcane Missile 24, Spinning Orbs 34 |
| 2 | Blue | Frost Bolt 16, Ice Shard 30 |
| 3 | Violet | Arcane Field 16, Arcane Bolt 26 |
| 4 | Amber | Fire Blast 16, Tornado 30 |

Build the Web release with `godot --headless --path . --export-release Web docs/index.html`, then run `./tools/export_web.ps1 -StampOnly` to version the pack URL. GitHub Pages serves the complete `docs/` directory.
