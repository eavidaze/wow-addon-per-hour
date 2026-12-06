# CurseForge listing

Copy-ready listing text; the release workflow does not update the website fields.

## Project name

Per Hour - XP, Honor, Reputation & Gold Tracker

## Summary

Track XP, honor, reputation and estimated net gold per hour or minute in WoW Forever. Review Gold income and expenses, exclude item types and compare sessions.

## Description

### Per Hour - WoW Forever

See what your farming sessions earn with **XP, Honor Points, reputation and
estimated net gold** in one dashboard.

#### Your progress at a glance

- **One session:** Start, Pause and Resume all metrics together. Finish saves the result in History with recorded prices frozen; Discard & Reset clears the current session without saving.
- **Your layout:** Full, Extended or Focused; reorder metrics, choose /h or /m, and move or hide the dashboard.
- **Milestones:** independently show estimates for your next level and reputation standing, plus an XP gauge with ten scales.
- **Reputation by faction:** change the watched faction during a session. Each faction keeps its totals, tracked time and rates.
- **Session:** review all metrics, grouped Gold Income and Expenses with separate sums, and item/quest tooltips with recorded price sources.
- **Choose what counts:** exclude an item type from one session's Gold income or expenses, then restore it using the original prices. Works in current and saved sessions; totals and rates update together.
- **History and Compare:** name your sessions, consult other characters and compare hourly XP, Gold, honor and tracked factions across two saved results.
- **Clear capture status:** unavailable, partial, pending and frozen incomplete values remain visible.

#### Start tracking

1. Left-click the minimap clock to show the dashboard and press **Start**.
2. Right-click the clock, or type `/perhour`, for **Settings**.
3. Use **Current Session** on the dashboard, or right-click a readout, to review the current session.
4. Choose **Finish & Save** on the dashboard or **Finish Session** in the current
   Session window, keep or edit the suggested title, and confirm to save the result.
   Use **Discard & Reset** to discard the current session instead. Open **History**
   directly from the dashboard to rename, delete or compare saved sessions.
5. In **Income** or **Expenses**, uncheck an item to exclude every occurrence of
   its type in that session and direction. Ignored rows stay visible; check again
   to restore them. New occurrences in an open session follow the same choice.

Use `/perhour xp`, `/perhour gold`, `/perhour honor` or `/perhour rep` to show the
same dashboard. `/perhour help` describes the commands. Broker displays share the
minimap actions; LibDBIcon organizers can manage the launcher.

Closing the dashboard keeps capture running. Pause excludes time and gains until
Resume. Normal logout/login restores the session paused; a verified `/reload`
restores its previous state. Offline and loading time are excluded. Uncertain
continuity requires review before Resume, with partial coverage indicated.

The top-left **Layout** button cycles Focused, Extended and Full, matching the
selector in Settings. Left-drag a readout to move the dashboard. In Focused,
hover the panel to show its side controls; Start/Pause/Resume stays visible.

At maximum level, the Experience settings section is hidden along with its XP
speedometer and estimate controls. Saved XP preferences are preserved; reputation
settings remain available.

Settings uses a fixed window with scrolling and collapsible sections. General
and Metrics Order open by default; click the other headers to see their controls.
At maximum level, metric selectors omit Experience and offer one Tertiary position.

New session names use the starting area and a counter, such as `Elwynn Forest - 1`.
The counter starts at 1 per character and advances only when saving the complete
unchanged suggestion. Custom names, discarded sessions and later renames leave it
unchanged. Start and finish dates remain available separately; existing names are
preserved without a new migration.

Gold includes looted money, quest rewards and collected items, subtracting
consumables, class reagents, ammunition and pet food when consumed, plus
quest-delivered items, personal repairs and paid flights. Item prices
use optional **TSM DBMarket > Auctionator last scan > vendor** by default, with
vendor as the minimum. Enable **Settings > Gold > Use vendor prices only** to
skip market integrations for new item records immediately, even during a session.
The character preference preserves earlier prices and recorded history. Gray
items use vendor value. Quotes remain fixed; expenses reuse session-local
acquisition values when available. Transfers, mail, purchases and
vendor-sale receipts are excluded. Supplies count when consumed, including
items already in your bags; buying them does not count. Gold is estimated farming value.

Finish excludes unresolved Gold values and freezes recorded prices. History
retains **100 sessions per character with complete Gold item totals**, without a
1,000-event cutoff. Reputation segment details remain available for the latest
**20**. Existing sessions migrate automatically; older sessions with incomplete
item histories keep their original summary without item editing.
Announce in the current Session window shares a selected metric to the chat
channel you choose.

The revamp starts with fresh preferences and history; earlier tracker data is not
imported. The interface and number formatting use English.

[Usage guide](https://github.com/eavidaze/wow-addon-per-hour#readme)
· [Feedback and bug reports](https://github.com/eavidaze/wow-addon-per-hour/issues)
