# Per Hour - WoW Forever

Measure XP, estimated net Gold, honor and reputation in one shared activity session.
Targets **WoW Forever (Interface 16001)**. Native rendering and event ordering
still require in-game validation.

## Install

Extract into `_forever_\Interface\AddOns\per-hour`, with `per-hour.toc` directly
inside that folder, then restart WoW and enable the addon.
For a linked development checkout on Windows, run `.\scripts\install.ps1` once.

**Updating to the revamp:** previous tracker sessions and preferences are not
imported. The revamp starts with its own defaults and empty history.

## Use

- Left-click the minimap clock to show/hide Per Hour; right-click opens Settings.
- Start / Pause / Resume controls every metric together. Hidden panels keep capturing.
- Finish & Save on the tracker or Finish Session in the current Session window lets you edit the title, confirms saving to History and waits for another Start.
- Current Session on the tracker opens metrics, reputation by faction and grouped Gold Income/Expenses. Uncheck an item to exclude its type from that session's Gold calculation; check it again to restore it, including in saved sessions.
- Discard & Reset confirms discarding the current session without saving and waits for Start.
- Suggested names use the starting area and a counter; only saving the complete unchanged suggestion advances it.
- History opens saved sessions, supports Rename and confirmed Delete, and compares two
  selected sessions with all metrics. Its character selector can show other characters.
- The top-left Layout button cycles Focused / Extended / Full; drag readouts with the left button to move the dashboard, or right-click them for Current Session.
- Settings controls layout, metric order, /h or /m, duration,
  separate XP/reputation estimates, XP speedometer and watched faction.
  Click section headers to expand or collapse their controls; scroll when needed.
  Gold > Use vendor prices only changes new item valuations immediately, preserving recorded prices.
  XP settings hide at maximum level. Use metric selectors or arrows to reorder.
- Changing faction preserves earlier results. None stops only reputation capture.
- Reload restores the verified state; normal logout returns to a paused session.
- /perhour opens Settings; /perhour xp|gold|honor|rep shows the shared panel.
- Session > Announce shares a live metric only after selecting a chat channel.

History keeps 100 sessions per character with complete Gold item totals; reputation
segment details remain available for the latest 20. Finish freezes unresolved Gold as incomplete.
Existing sessions migrate automatically; incomplete older item histories keep their
summary without item editing.
See [usage and in-game test checklist](docs/panels.md),
[Gold accounting](docs/gold-tracking.md) and [session continuity](docs/session-continuity.md).

## Development

Run from the repository root:

    lua tests/forever.lua          # Lua 5.1
    .\scripts\package.ps1          # Local ZIP in dist\

If Lua is unavailable, install the optional development runtime with
python -m pip install --target dist/runtime lupa, then run
python scripts/lua51.py tests/forever.lua. This executes actual Lua 5.1;
the runtime is excluded from the addon package.
See [architecture](docs/stores.md) and [releasing](docs/releasing.md).

Original author: José Júnior. Thanks to Zwietabak and AssisrMatheus. [MIT license](LICENSE).
