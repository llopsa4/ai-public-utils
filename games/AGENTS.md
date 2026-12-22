# Games

Rules that apply only to the games in this folder. The repository-wide rules (pushing, working with
the user, shared memory) are in the [repository instructions](../AGENTS.md).

Before working on a game, from either launch directory, follow its entry file. Each game owns its own
rules; nothing in one game's guides applies to another.

| Game | Entry | Notes |
| --- | --- | --- |
| Adventure (`adventure/`) | [adventure/AGENTS.md](adventure/AGENTS.md) | point-and-click game for desktop browsers (The Rift: Ashlands); Codex + Claude |
| Kota (`kota/`) | [kota/AGENTS.md](kota/AGENTS.md) | Brotato-style 2D top-down arena survivor for smartphones and tablets about Dakota culture (Lakota and Nakota later); Codex + Claude |
| Survival (`survival/`) | [survival/AGENTS.md](survival/AGENTS.md) | desktop Stronghold-style camp-management game about a fictional Dakota camp; Codex + Claude |
| Dead Woods (`zombie/`) | [zombie/AGENTS.md](zombie/AGENTS.md) | desktop isometric zombie survival: camp hub + Commandos-style stealth missions; Codex + Claude |
| Dead Woods 3D (`dw/`) | [dw/AGENTS.md](dw/AGENTS.md) | standalone Godot and Blender remake for Windows; Codex + Claude |
| Last Perimeter (`rts/`) | [rts/AGENTS.md](rts/AGENTS.md) | desktop north-up zombie-survival RTS with high-angle buildings; independent of Dead Woods; Codex + Claude |
| FFCardGame (`FFCardGame/`) | its private, gitignored `AGENTS.md` | card-combat subgame serving Adventure |
| Turtle Tactics (`turtle-tactics/`) | [turtle-tactics/AGENTS.md](turtle-tactics/AGENTS.md) | top-down turn-based squad tactics with original turtle ninjas, allies and a canal-boathouse hideout; Codex + Claude |
| Platform (`platform/`) | [platform/AGENTS.md](platform/AGENTS.md) | 3D side-view WW2 platformer with firearms for Windows (Godot, Blender, Quaternius); Codex + Claude |
| 1714 (`1714/`) | [1714/AGENTS.md](1714/AGENTS.md) | isometric realistic base-defense game for Windows about the 1714 war in Catalonia (Godot, Blender); Codex + Claude |
| Odiyan (`odiyan/`) | [odiyan/AGENTS.md](odiyan/AGENTS.md) | 3D tactical espionage game for Windows (Godot, Blender, Quaternius); Codex + Claude |
| Downlink (`downlink/`) | [downlink/AGENTS.md](downlink/AGENTS.md) | isometric squad roguelite for Windows: remote-piloted drone ships, charge-bar abilities, roles and paradigm shifts (Godot, Blender, CC0); Codex + Claude |
| High Ground (`high-ground/`) | [high-ground/AGENTS.md](high-ground/AGENTS.md) | 3D isometric squad survivor for Windows: hover robots, solo and squad movement, directional posts and elevated perches (Godot); Codex + Claude |
| Red Earth (`stealth/`) | [stealth/AGENTS.md](stealth/AGENTS.md) | PS1-inspired 3D stealth-action game for Windows, set in the Vietnam War (Godot, Blender, Quaternius); Codex + Claude |
| Coronela (`coronela/`) | [coronela/AGENTS.md](coronela/AGENTS.md) | story-led turn-based squad tactics for Windows with a realistic look: an invented Coronela squad in the 1714 siege of Barcelona; independent of 1714 (Godot, Blender); Codex + Claude |

**Target hardware:** the desktop games are developed and played on one low-power laptop (Intel
i7-8550U, integrated UHD 620, 24 GB RAM). Read [HARDWARE.md](HARDWARE.md) for the specs and the
performance budgets before designing rendering, art resolution or entity counts, and
[STEAM-DECK.md](STEAM-DECK.md) for how it compares with a Steam Deck. A game links to these files for its
performance target instead of copying them. Kota (phones and tablets) is outside this target.

The games are independent: nothing in one game's guides applies to the other. They share only the
Codex/Claude collaboration procedure, [WORKFLOW.md](WORKFLOW.md) (modes, ownership, handoff files,
approval); each game owns its request, design and art guides. Each game has its own skills, named
after it (`adventure-…`, `kota-…`), in `<game>/.claude/skills/` (Claude) and `<game>/.agents/skills/`
(Codex), kept identical. A skill holds discovery metadata and a link only; it owns no procedure.
There are no games-wide skills: launch from the game folder (`games/<game>/`) to use its skills.

A game's own docs reach this folder with `../` (for example `../WORKFLOW.md`) and the repository root
with `../../` (for example `../../AGENTS.md`).
