# CLAUDE.md

**Black Box Chess of SPLORR!!**: find hidden chess pieces from how many attack each square. Odin compiled to `js_wasm32`, a DOM page (no canvas).

`DESIGN.md` says what the user decided and what the agent filled in. The vault at `/home/yermom/git/bok-of-splorr/splorr/` holds the standing rules for all SPLORR!! games; read its `Home.md` first. The game note is `Games/Black Box Chess of SPLORR!!.md`.

## Commands

```bash
tools/test.sh            # rules, solver and screens natively, then the wasm build
tools/build.sh [--size]  # wasm build into build/web
tools/serve.sh           # build and serve on http://localhost:${PORT:-8000}/
tools/pages.sh           # tests, size build, copy into docs/ for GitHub Pages; never commits or pushes
```

## Architecture (package `black_box_chess` in `odin/`)

- `rules.odin`: the pure game. Squares are bits in a `u64`; `Board` holds what each piece reaches and what lies between two squares.
- `solver.odin`: every way the pieces could stand. The dealer uses it so that no board needs a guess, and so does "Ask". It keeps its list in one global, so tests run on one thread.
- `screens.odin`: the view model (`make_view`, `cell`, `click`) and all wording.
- `web.odin` (`#+build js`): hands the view to the page and saves after every click as raw bytes. **Raise `VERSION` whenever `Game` changes.**
- `web/index.html`: `KIND`, `FLAG`, `PIECE` and the action numbers must match `screens.odin`; `the_page_tables_match` pins them.

## Rules

- On GitHub Pages since December 26, 2026: https://playdeezgames.github.io/black-box-chess-of-splorr/ (public repo, `main` `/docs`). To update it run `tools/pages.sh`, commit `docs/` and push, on the user's word. No itch.io page yet; first release booked February 18, 2027 (Coxswain 117).
- Never `git push` or ship unless the user says so.
- In page copy it is a "Metaphor", never a "Game".
