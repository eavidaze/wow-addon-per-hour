# Session architecture and persistent stores

The revamp starts in new SavedVariables. It never imports or rewrites the
pre-revamp tracker sessions or settings.

| SavedVariable | Scope | Contents |
| --- | --- | --- |
| PerHourRevampSettings | Character | Version 1 display preferences, order, visibility, position, minimap angle. |
| PerHourRevampSession | Character | Version 2 current checkpoint, ID sequence, next session number and recoverable invalid data. |
| PerHourRevampHistory | Account | Version 2 character directory and independently retained archived sessions. |

Only SettingsStore.lua and SessionStore.lua access these globals. Account history
uses player GUIDs, with realm/name fallback, so same-named characters on different
realms remain separate. History can inspect one character or all characters.
On Forever, both values returned by UnitName("player") are name components:
first name and surname. BindCharacter stores their space-separated full name in
the existing name field; realm comes independently from GetRealmName(). GUIDs
and the existing fallback keys are unchanged. Normal login/Start binding refreshes
the current character's name; no migration scans or rewrites archived records.
History and Details share the same label, omitting the realm separator when the
client supplies an empty realm. See the [observed Forever API behavior](https://github.com/ATTWoWAddon/AllTheThings/issues/2630).

## Responsibilities

| File | Responsibility |
| --- | --- |
| core/Session.lua | One clock, shared lifecycle, checkpoints, continuity verification, snapshots and finalization. |
| core/Capture.lua | Per-module event frames and one running-session sampling timer. |
| modules/*.lua | Interpret native XP, currency, faction and farming events; Gold owns session-local FIFO accounting. |
| modules/BaseModule.lua | Common lifecycle status, estimates, rates and explicit announcements. |
| pricing/*.lua | Quote selection and recorded valuation parts; independent of presentation. |
| stores/*.lua | Validate/save preferences, checkpoints and bounded history. |
| core/MetricFormat.lua | Shared full/compact amounts, rates, flags, dates and fixed-font ellipsis. |
| core/Dashboard.lua | Focused/Extended/Full layout and session controls. |
| core/SettingsPanel.lua | Native form fields, metric swapping and faction selector. |
| core/SessionPanels.lua | History, Details and comparison coordination, Rename, Delete and Finish confirmation. |
| core/Bootstrap.lua | Initialize stores, module state, capture frames and views once. |

Modules keep capture state in State and the event frame in View.
They do not own a session clock, independent session store or independent window.
The session mirrors authoritative duration into each metric; Reputation uses the
sum of its selected faction's measured intervals for its rate and estimate.

A checkpoint contains a summary record, full module capture contexts and a
played-time reference. The version 2 active Gold context retains the full journal
for FIFO and pending prices, plus an ignored-item map keyed by item ID and direction.
This capture context is distinct from finalized aggregates, not a legacy archive
format. Checkpoints are copied at explicit
lifecycle/save boundaries; normal timer ticks do not deep-copy the ledger.

## Frozen records and retention

Finish samples the boundary once, creates a detached summary and Gold aggregates,
then resets capture state for the next Start. Late callbacks cannot modify the
archived snapshot or resurrect deleted records. Unknown prices/confirmations are
excluded and the Gold metric is marked incomplete/frozen.

Each character retains 100 completed sessions with complete Gold aggregates by
item ID/direction or non-item source/direction. Individual Gold events are not
archived, and there is no 1,000-event limit on these aggregates or live Details.
Reputation segment details remain limited to the latest 20 sessions; their expiry
does not remove Gold aggregates or item inclusion choices. Summaries retain faction totals and
tracked durations, Gold composition, start metadata, flags and context.

An item's inclusion can change in a running, paused or finalized session. All
occurrences of that item type in one direction share the choice, including future
occurrences in an open session. Original amounts, quotes and stock allocations
remain intact. Effective composition and total drive dashboard rates, Details,
History, comparison and announcements. Restoring uses recorded prices.

## Temporary v1 migration and removal

All conversion from the previous event archive format is isolated in
`src/stores/GoldAggregateMigration.lua`. `SessionStore:Init` calls it in a marked
TEMPORARY block before enforcing version 2. It runs only on version 1 containers:

- Complete archived journals become aggregates only when their composition and
  total exactly match the preserved summary.
- Truncated, expired or unreadable journals become summary-only version 2 records;
  they cannot be edited by item. Their original summary is preserved.
- Old archive events and their retention flag are removed after conversion.
- Open Gold contexts retain their full FIFO journal, upgrade to version 2 and
  receive an empty ignored-item map. Ordinary restore still validates that journal.
- Account migration covers all characters. Each character's open checkpoint
  migrates when that character loads. Settings and pre-revamp stores are untouched.

The interface, calculations and ordinary record validation read only the new
archive format. `goldGroups=nil` means item totals are unavailable; it is also the
normal representation for a recovered summary whose capture context is damaged.

To end migration support in a future version, remove exactly:

1. `src/stores/GoldAggregateMigration.lua`.
2. Its Script entry in `src/stores/Init.xml`.
3. The marked TEMPORARY block in `SessionStore:Init`.
4. `tests/gold-aggregate-migration.lua` and its invocation in `tests/forever.lua`.

Keep version 2 checks. After this removal, a player who skips the migration-capable
version loses version 1 session/history containers when upgrading; communicate
this in that release's notes. No deadline or automatic timed deletion is used.

Names are independent from IDs. Duplicate names are valid, Rename trims outer
whitespace and accepts up to 80 UTF-8 characters, and renaming never changes
retention order. Delete removes only the selected stored record after confirmation.

New titles use `<starting area> - <number>`. `nextSessionNumber` is a character-scoped
counter in PerHourRevampSession; an absent value means 1. Start only reads it.
Archiving increments the counter only when the saved title exactly matches the
suggestion for the starting area and current counter. In that case it stores
`number` on the record and persists its successor as the next counter.
The Finish dialog compares the complete input before trimming; even added outer
whitespace does not consume the suggestion counter.
Any custom title, including a changed numeric suffix, leaves the counter unchanged
and does not assign `number`. Discard, canceled confirmation, post-save Rename
and Delete do not change it.
Duplicate numbers are allowed; no history scan searches for unused numbers.
The existing ID sequence remains independent and can advance on discarded sessions.
Existing records and current titles are not rewritten or backfilled, and the store
version is unchanged. `startedAt` and `finishedAt` remain independent timestamps.

## Unreadable data

Record validation keeps invalid records out of rates and comparison. Unreadable
current checkpoints are preserved in a recovery field. A malformed module context
isolates that metric for the remainder of the session while preserving readable
summary data; healthy modules can continue. It remains unavailable/partial and
Gold finalizes as incomplete. The isolated state survives another checkpoint/reload.
Ordinary recovery never converts malformed contexts or invents missing data.

Run lua tests/forever.lua with Lua 5.1. The fixture loads the real TOC/XML,
native component contracts and embedded libraries; it does not validate drawing
or native event delivery inside the game.
