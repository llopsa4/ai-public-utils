# Family tree (`arbre/`)

Two parts with different rules:

- **Tracked here:** the viewer published on GitHub Pages: a family menu (`index.html`), one
  password-protected tree per family (`llop/`, `agramunt/`), `acces.*`, `scripts/`, `tests/`. See
  [README.md](README.md).
- **`local/`:** the research and the editable data. It is excluded from this repository and has its
  own private Git with no remote. It exists only on this PC; if it is missing, say so and do not
  reconstruct family data from elsewhere.

## Privacy

- Never put names, dates, places or other family data in tracked files, commit messages of this
  repository, or pull requests. The only exception is the two surnames that identify the trees.
- Never add a remote to `local/`, and never publish or share anything from it.
- Running `scripts/preparar.mjs` (it asks for the password) is the user's job. Push only as the root
  [AGENTS.md](../AGENTS.md) says.
- Do not research a person marked as possibly living unless the user names them and confirms.
- Do not bypass verification checks or send messages or requests to anyone; draft them for the user.
  Downloads need the user's approval.

## Working with the data

To research a person, use the `arbre-cerca` skill (procedure: `local/CERCA.md`).
File formats are in `local/README-genealogia.md`; open only the section you need. From `local/`:

```
python cerca.py estat [id]    resume point, gaps, unread sources, open items, last searches; suggested people
python cerca.py decisions     findings awaiting approval
python cerca.py sessio        searches that need the user's login
python cerca.py cua [name]    progress of a whole-branch search
python cerca.py local <id>    search the saved text, offline
python <family>/genera_arbre.py --overwrite    check the data and regenerate the tree
python prova_dades.py         tests
```

- One file per person, `local/<family>/persones/<id>.md`; an ID never changes. Relationships are only
  in `familia.toml`, one file per source in `cites/`, and one per
  scan, with its transcription, in `escaneigs/`.
- Only the `Fitxa` section reaches the tree. `Fitxa` and `familia.toml` change only after the user
  approves a finding.
- Record every search (also failed and blocked ones) and every finding in the person's file as you
  go. Archive knowledge goes in `local/consulta/`, one file per archive; the index is
  `local/FONTS-CONSULTA.md`. Open only the archives you need.
- Commit changes in `local/`'s private Git, with `sessions.py desa` (below).
- Data and notes are written in Catalan.

## Several sessions at once

Claude and Codex sessions share `local/`. From `local/`, before writing anything:

1. `python sessions.py nova claude` (or `codex`), once per session; use the name it prints as `NOM`.
2. `python sessions.py agafa <id> --sessio NOM` before researching a person. If another session has
   them, do not work on them: tell the user.
3. Any file outside `persones/`, `cites/`, `escaneigs/`, `fonts/` and `bustia/` is shared: `agafa compartit --sessio NOM`,
   re-read the file, edit, check, commit. Never hold this lock while waiting for the user.
4. Commit only your own files: `python sessions.py desa --sessio NOM -m "…" FILES`. Never
   `git add -A`, `git commit -a`, `--no-verify`, or stash, revert or commit another session's changes.
5. A finding about a person reserved elsewhere goes in a note: `sessions.py nota`.
6. `python sessions.py deixa <id> --sessio NOM` when finished.

Large changes to the tree code go in a separate worktree and are merged after the user approves the
generated tree. Details: `local/README-genealogia.md`, «Diverses sessions alhora».
