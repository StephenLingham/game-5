# Spellgarden

Spellgarden is a third-person arena game where a team of mages casts automatically while you move, dodge, and collect crystals.

Use **WASD** or the **arrow keys** to move relative to the camera. Click the game view, then move the mouse left or right to orbit the team or up and down to tilt the view within its 30°–70° range. The camera stays the same distance from the team near walls. Your mages aim and cast automatically. **Space** jumps, **E** dashes in your last movement direction, and **P** pauses. Use the arrow keys and **Enter** to choose menu options.

Start in the circular **Mage Hall**. Walk up to an unlocked mage and press **F** to select your starter. Stand on a locked mage's floor pad to pay their price in crystals. The portal leads to the **Crossroads** and **Arena Grounds**. Your unlocked roster, partial payments, and starter choice save between visits.

| Mage | Unlock | Starting weapon | Passive | Ultimate |
| --- | --- | --- | --- | --- |
| Fire | Available from the start | Fireball | +1% team spell damage per level | Meteor Shower drops five explosive meteors |
| Frost | 12 green crystals | Frost Bolt | +1% team attack speed per level | Frost Nova damages and freezes every enemy for 3 seconds |
| Arcane | 16 blue crystals | Arcane Field | +1% team spell size per level | Gravity Well pulls nearby enemies into a vortex |
| Lightning | 16 violet crystals | Lightning Bolt | +1 team projectile or orb every 3 levels | Thunder Judgment deals 50% of every enemy's maximum HP |
| Dark | 20 amber crystals | Spinning Orbs | +1 team bounce every 3 levels | Soul Reap marks and executes one random enemy |

Enter an arena with your starter and their signature weapon. Collect XP orbs to open the level-up shop. Recruit up to three teammates from your unlocked roster or upgrade the weapons your team already carries. Each recruit brings their own rank-one weapon and a party-wide aura. The mages share movement, health, and XP. With four mages, the newest recruit stands in the middle of a triangle. Each mage faces their target, and the team spreads its aim across enemies within reach. Weapons can reach rank 10, and stat cards roll from Common to Legendary.

Use **1** for your starter's ultimate and **2–4** for your recruits' ultimates in the order they joined. Press **Q** to cast all ready ultimates together. Each mage's ultimate starts charging when they join and becomes ready after 24 seconds. Each one cools down independently.

You can leave through the entrance at any time and keep the crystals you've collected. Surviving **2:00** opens the next arena and pulls in every crystal still on the ground.

The final wave begins at **1:30**. Each arena brings denser waves, faster runners, and wider guardian slams than the one before it. Defeating the guardian slows the runners and reinforcements. Regular enemies and the guardian draw from the same crystal budget, sized to the Mage Hall price for that arena's color. A clear pays any unearned part of the budget.

To start over, press **Esc** between visits and choose **Reset all progress**.

Step onto the **Layout Lab** portal in the Crossroads to reach a circular practice hub. Eight open doors lead to wedge-shaped practice arenas, two at each campaign difficulty. Practice uses your saved starter and unlocked mage roster. Practice rewards stay in the lab. The center portal returns to the Crossroads.

Build the Web release with `godot --headless --path . --export-release Web docs/index.html`, then run `./tools/export_web.ps1 -StampOnly` to version the pack URL. GitHub Pages serves the complete `docs/` directory.
