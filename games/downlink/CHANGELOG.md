# Changelog

## 2026-12-16

- D1 adds Downlink's grey startup scene and a standalone Windows x64 export.
- D2 adds the fixed isometric canyon greybox, a hovering ship and pixelated rendering.

## 2026-12-17

- D3 lets you fly the leader ship: WASD with drift, nose toward the mouse, a Space dash with
  brief invulnerability, and rebindable controls.
- D4 adds the missile launcher: left click fires a homing missile toward the cursor for one
  segment of a 3-segment charge bar that refills over time. Ships now have hull points. The HUD
  shows the bar and the hull, and two grey practice targets stand in for the enemies until D5.

## 2026-12-18

- D5 adds three enemy fighters. They circle the leader at range, make strafing runs firing slow
  bolts that a dash dodges, then pull away and circle again. Each has a hull bar, and the practice
  targets are gone.
- D6 replaces the ship stand-ins with a teal leader and amber fighters with emissive thrusters.

## 2026-12-18

- D9 adds the opening radio briefing: Ines Varga speaks three lines in a box at the top of the
  screen while the room waits. Enter, Space or click moves on, and Escape skips. A grey placeholder
  portrait stands in until the real one is approved.
- The leader's nose now turns toward the direction you press, at 180° per second, so a full
  reversal takes 1 second. Missiles still fly toward the mouse cursor.
- D8 adds Ines Varga's neutral, worried and angry portraits, with talking frames.
- D10 adds the title screen and the Room clear and Link lost screens. Either ending offers
  Restart and Quit.
- Downlink joins the Windows Game Library launcher's catalog (ID `downlink`). Its user data lives
  in a fixed `Downlink` folder under `%APPDATA%`.
- D12 gives the canyon textured cliffs, a dry riverbed, scanned rock cover and scattered wreckage,
  and adds worn-metal finishes to the leader and fighters.
- D13 gives the combat HUD, briefing, menus and mission results a pixel console theme with teal
  missile charge, amber hostile hull bars and a teal reticle.
- D14 moves the title menu into a live canyon scene with a hovering leader, a smoking wreck,
  drifting dust and a pixel Downlink wordmark.
- D15c replaces the leader and fighters with larger, original ducted-fan VTOL drones.
- D16 adds combat effects. Missiles get a model, a nozzle flare and a smoke trail, and they
  explode with a camera shake and leave scorch marks that fade. Enemy bolts are glowing amber
  slugs that spark on impact. Hits flash the hull white. Destroyed fighters explode, throw debris
  and leave a smoking wreck. Losing the leader ends in a teal static burst before Link lost. The
  dash leaves a teal streak and a dust puff. Fans spin, exhaust grows with speed, and fast flight
  kicks up dust.
- D20 installs the approved combat HUD with distinct empty, recharging and ready missile cells,
  a ready reticle notch, a steady amber warning at or below 25% hull, and brighter damaged
  hostile hull bars.
- The native reticle now scales immediately when the window is resized in either charge state.
- D24 installs the glass cockpit across combat, the title, briefing, and both results.
  Edge instruments show hull, missile charge, dash, heading and ground speed. Aiming near
  a fighter displays its hull and distance. Critical hull adds a warning at the top.
- The approved floating combat HUD opens up the canyon view and marks direct hits on the lead
  drone schematic. In D26, ships trail thin smoke at 66% hull and heavy smoke with sputtering
  exhaust at 33%. The cockpit warning and red damage tint follow the 33% threshold.

## 2026-12-19

- D28 adds route choice: from room 4, a cleared room lights two exit beacons, Upgrade and Repair,
  each with a grey icon. Upgrade pauses on a panel to pick one of three boosts for the rest of
  the run (hull plating, fast charge, heavy warhead or quick dash). Repair restores 40% hull.

- D34 gives the turret, interceptor and heavy gunship their final models, lights exit beacons with distinct reward glyphs, and adds a tracer, muzzle flash and impact sparks to the autocannon.
- D35 packages the seven-room Canyons run for local Windows playtesting, including route rewards,
  the autocannon and Ines's radio calls.
- D39 adds saving: the game keeps Salvage, rooms cleared, unlocks and heard radio lines in one save
  file. The title offers Continue and New game (which asks before erasing a save). Quitting in the
  middle of a run counts as a link drop on the next launch, and the Salvage is kept.
- D40 adds the surface base: after a run (Link lost or Canyons clear) a report shows rooms cleared,
  enemies destroyed and Salvage recovered, and Return to base lands the drone on a canyon shelf with
  five grey buildings. Weapons are locked there. Hovering on the Launch pad for 1.5 seconds starts the next
  run, and the Fabricator opens on the first arrival. Continue on the title now lands at the base.
- D41 adds a pause menu: Esc pauses behind a glass panel with Resume, Abandon run (in a run) and Quit to
  title. Abandon run goes straight to the Link lost report and keeps the Salvage. Quit to title saves the
  run as a link drop. Esc still skips a dialogue instead of pausing.

- D44 replaces the surface base's grey stand-ins with five finished buildings. The Fabricator
  opens its blast shutter and lights up in teal. Dust drifts past the sealed buildings, and
  the launch pad lights its countdown ring as the drone hovers.
- D43 gives Ines her lines at the base. The first arrival after a run plays two or three lines (one version
  for Link lost, one for Canyons clear) that explain Salvage and point out the Fabricator. The first
  Fabricator panel brings one line about permanent upgrades before it opens. The full opening briefing now
  plays only on a save's first launch, and every later launch plays one short line from a pool of five,
  never the same twice in a row.
- D42 adds the Fabricator. Flying into its zone at the base opens a glass panel with four permanent
  upgrade tracks of three ranks each (hull plating, charge cells, dash coils, field repair), bought with
  Salvage at 30, 60 and 100. Ranks apply in every room of every run, stack with the run's own boosts and
  are saved with each purchase. Esc or Close shuts the panel and nudges the drone back out.

- D45 packages the surface-base loop, Fabricator upgrades and Ines’s new lines for a
  local Windows playtest with a separate save profile.
- Dash dust now starts on the floor beneath the ship where the dash begins.
- F9 opens a debug panel that can destroy all enemy waves in the current room.
- All seven Canyons rooms and the surface base have five times the playable area. The camera
  follows the ship at the original zoom, and markers point to off-screen objectives.
- The player ship accelerates 50% faster from a standstill.
- The player ship cruises at up to 15 m/s. The base buildings are farther apart, and the
  Fabricator opens its upgrade panel when the drone reaches the smaller area by its door.
- Rooms now have their own exit positions near the fight. Room 3's turrets are closer together.
- Route rewards appear before entering a beacon. An Upgrade beacon shows the same three options
  the selection panel will offer. Repair shows how much hull it can restore.
- The run report shows the Salvage balance and the cheapest remaining Fabricator rank. Purchase
  buttons name the next rank, and each track shows its effect per rank.
- The finale gunship brakes, lights its sponsons and previews five amber bolt lanes before firing.
  The lanes stop at cover or bolt range, and alternating volleys shift by half a gap. Wreck smoke
  fades after the crash while the wreck stays in the room.
