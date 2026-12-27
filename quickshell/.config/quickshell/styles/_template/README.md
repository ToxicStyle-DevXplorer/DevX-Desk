# DevX Style Pack Template

Create a new Style Pack in under 1 minute:

1. Copy this folder to `quickshell/.config/quickshell/styles/<your_id>/` (folder names starting with `_` are ignored by the scanner).
2. Edit `style.json`:
   - `id`: lowercase `[a-z0-9_-]` identifier.
   - `extends`: inherit from any built-in preset (`system`, `oneui`, `material`, `coloros`, `hyperos`, `ios`, `nothing`, `fluent`, `macos`, `gnome`, `kde`, `lite`) and override only the fields you want.
   - `layout`: declarative geometry/placement overrides (e.g. `layout.bar.edge: "right"`, `width`, `margin`, `autoHide`).
   - `lockscreen`: register custom `.qml` lockscreens under `lockscreen/` (`onlyForStyle: true` makes them exclusive to this pack) and optionally set `defaultLockStyle`.
   - `overrides`: drop any `<Slot>.qml` into `overrides/` (e.g. `overrides/Bar.qml`) or declare relative paths in `overrides` — `StyleSlot_UX` auto-loads them and safely falls back to the built-in component on any QML error.
3. Open **Settings → Appearance** and click **↻ Rescan styles** (no Quickshell restart needed).
