# Quiet Auditorium / 고요한 객석

## Art direction and sound decision

A pocket-sized, art-deco auditorium program: midnight blue ink, brass linework, velvet coral danger, jade quiet seats, aisle inlays, radial brass emitters and upholstered numerical seat medallions. All board illustration is original procedural drawing in `Game.gd`; no external image or music assets. A brief brass propagation ring follows committed moves; dashed least-loss routes and grey numerical preview appear before placement. The game is **intentionally silent** so the numbers carry the entire puzzle without requiring hearing. The visible silence toggle stores the accessibility preference but does not produce audio in either state. Do not describe it as a synthesized soundtrack.

## Rules

Six curated 6×6 boards. Each emitter starts at intensity 6. The cheapest orthogonal path costs 1 to enter ordinary floor/seat cells, 3 to enter a panel, and cannot enter a wall. Each seat sums `max(0, 6 − least_path_cost)` from each emitter; displayed value is capped at 9. All seats must have actual exposure ≤2. Panels go only on empty floors, toggle off by tapping the same tile, and cannot exceed the board tray. No random levels. Board par values are 1, 2, 2, 3, 3, 3. Board 1 has a one-move lesson; board 2 has two isolated competing aisles. Each board was generated from a known witness and independently exhaustively checked by the Godot solver; board 1 and board 3 have multiple winning arrangements.

## Controls and flow

Title → playable first lesson → six acts → individual success and next → finale → replay or act select. Click/tap a floor cell to place/remove. Mouse hover previews a placement; keyboard arrows move the focus and Enter/Space toggles. Undo `Z`, reset `R`, pause `P`/Escape, silence `M`, plus always-visible buttons. Touch handles taps directly and disables emulated mouse-from-touch to prevent duplicate toggles. The best unlocked act and silence preference persist in `user://quiet_auditorium.json`; save failure does not block play. Tap targets are 58 logical px for the main controls at the 480px design width; actual mobile rendered dimensions still need browser verification. No screen reader integration.

## Build and verification

Godot **4.7.2.stable.official** on macOS:

```sh
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/run.gd
godot --headless --path . --quit-after 12
godot --headless --path . --export-release Web web/index.html
python3 -m http.server 18765 --directory web
```

Actual local runs: import succeeded with no logged errors; automated run **95 checks, 0 failures** including weighted routes, absorber removal, multiple emitters/exposure display cap, ≤2 and zero-panel cases, board solver minima/witnesses, undo/reset, completion and re-entry, silence invariance and save round-trip. Headless scene launch exited cleanly. Web export returned 0 and produced `web/index.html`, `.pck`, `.wasm` and JS/asset companions (about 40 MB total). Local HTTP returned 200 for the index. Browser automation loaded the page and found its canvas, but screenshot capture twice timed out; actual desktop/touch rendering and input **are not independently verified** and remain a release gate. No publication was done.

## Assets and licenses

- `assets/NanumMyeongjo-Regular.ttf` — Nanum Myeongjo from Google Fonts (`google/fonts`, `ofl/nanummyeongjo`), SIL Open Font License 1.1; full license is bundled at `assets/OFL.txt`. Bundled Korean/Latin glyph font is used for every UI label. `fc-query` identified `NanumMyeongjo,나눔명조` Regular.
- Graphics are code-authored original vector primitives and geometry; no third-party images, textures, or sounds.
- Godot runtime in the Web export follows Godot's own MIT license. No API keys, telemetry, remote requests or service dependencies are authored in the game.

The `web/` folder is a local release build, not a deployment. This directory has no Git repository.
