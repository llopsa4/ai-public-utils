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
Start with `local/README-genealogia.md`, then from `local/`:

```
python cerca.py estat [id]    resume point, gaps, open items, last searches, suggested person
python cerca.py local <id>    search the saved text, offline
python <family>/genera_arbre.py --overwrite    check the data and regenerate the tree
python prova_dades.py         tests
```

- One file per person, `local/<family>/persones/<id>.md`; an ID never changes. Relationships are only
  in `familia.toml`, sources and scans only in `fonts.toml`.
- Only the `Fitxa` section reaches the tree. `Fitxa` and `familia.toml` change only after the user
  approves a finding.
- Record every search (also failed and blocked ones) and every finding in the person's file as you
  go. Archive knowledge goes in `local/FONTS-CONSULTA.md`.
- Commit changes in `local/`'s private Git.
- Data and notes are written in Catalan.
