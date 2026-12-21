# High Ground design

## 1. Prototype

High Ground is a single-player Windows survivor game with an orthographic isometric camera that follows the selected robot at a fixed zoom. Start a 90-second test run with the Booster Trike and finish with three machines. Directly pilot them, move them together, and set up automatic crossfire from ground cover and raised perches across the arena.

Use built-in primitive art and simple recruitment, upgrade and results panels. Enemy attacks, defeat conditions, narrative dialogue and permanent progression are deferred. The working title is High Ground.

## 2. Squad movement

| Input | Behavior |
| --- | --- |
| WASD | Move in screen-relative ground directions. In solo mode, steer the active robot. In squad mode, give the same input to every unposted robot. Each handles its own collisions. |
| 1–3 | Select a recruited robot by roster slot, including a posted robot. The camera moves to the selected robot at the same zoom. Empty slots have no effect. Switching preserves positions, orders and cooldowns. |
| Tab | Toggle solo and squad movement. Selection stays on the same robot. |
| Space | Dash the active unposted robot in solo mode, or every eligible unposted robot in squad mode. Each robot uses its own cooldown and movement input or last heading. |

Unselected robots in solo mode stay where they are and continue firing. The run starts in solo mode with the starter selected. A posted robot stays at its assigned position until recalled. Squad movement has no automatic regrouping or teleporting when robots take different routes around obstacles.

## 3. Posts and high ground

- **E** posts the active mobile robot where it stands. Its aim points toward the cursor projected onto its current movement plane.
- **Right-click** an empty marked perch to start an order for the active mobile robot. Preview the cone with the mouse, then **left-click** to confirm. The robot boosts up, settles in the slot and watches the chosen direction. **Esc** cancels the preview. Resolve a zero-length aim direction using the robot's last heading.
- A perch has one slot. Reserve it on confirmation, block overlapping orders, and release it when recall descent finishes. Reject a new move, dash or post command during ascent or descent. The player can still switch selection.
- **R** recalls the active posted robot. A ground post clears immediately. A perched robot descends to its marked ground landing point and becomes mobile on arrival. Recall affects the active robot in either movement mode.
- A post shows a 90-degree firing cone centered on its chosen direction. Perches remain visibly distinct from ordinary cover and provide elevation for clear shots over low blockers.

## 4. Autofire and moving targets

Each robot resolves its own range, cooldown and target. Mobile and unposted idle robots fire in any direction. Posted robots shoot only within their cone. Choose the nearest valid target by horizontal distance, break ties by spawn order, and require a clear 3D line from weapon to target. A shot cannot pass through an arena structure. Hold fire when no valid target is available. Transitioning robots keep their current fire cooldown and resume targeting when they settle.

Use harmless blocks that spawn on clear ground about 12 m from the selected robot. When that robot is perched, use its ground marker as the spawn center. Blocks approach the nearest ground-level robot. When all robots are perched, blocks approach the foot of the nearest occupied perch. Blocks cannot climb, disappear when destroyed, and never attack. Track targets destroyed once per block for the results panel.

## 5. Recruitment and upgrades

- Start with the balanced Booster Trike in slot 1. It drives on its wheels and lifts for perch moves. The recruit pool contains the hovering Split-tail Interceptor for faster fire, plus the heavy-hit and long-range variants. All share the movement controls, dash and both autofire modes.
- At **15 and 50 seconds**, pause and offer two distinct unowned variants drawn at random. The choice fills the next slot, spawns on clear ground near the active robot, and joins without changing selection. It inherits every squad upgrade already earned.
- At **35 and 70 seconds**, pause and offer one squad upgrade and one individual upgrade. Draw squad effects from damage and range, and individual effects from fire rate and dash cooldown. Pick the recipient by roster slot for an individual upgrade. An earned effect cannot appear again in the same run. Squad and personal effects stay active together.
- The HUD shows elapsed time, movement mode, robot slots, active selection, post state, dash readiness and earned upgrades. Choice panels suspend gameplay and the run clock until selection is complete.
- At **90 seconds**, show targets destroyed and offer restart. Restart clears recruitment, upgrades, posts, targets, cooldowns and elapsed time. Normal runs draw a fresh seed. The test entry point can supply a fixed seed.

## 6. Starting tuning defaults

These are initial test values. Tune them after the corresponding unit is playable.

- Use a 76 × 76 m playable floor with ten 2 m high perches and low cover distributed throughout. Spawn up to 30 targets, including in the performance scenario.
- Give robots a 5 m/s cruising speed, a 0.25 s dash at 15 m/s, and a 1.5 s dash cooldown. Dash cannot go through solid geometry.
- Start the balanced robot at 8 m range, 1 damage and a 0.5 s shot interval. Use 0.35 s for the faster-fire variant, 2 damage for the heavy variant, and 11 m for the long-range variant. Give target blocks 3 HP and 2 m/s movement.
- Apply squad upgrades as +1 damage or +2 m range. Apply individual upgrades by reducing shot interval or dash cooldown by 20 percent.
