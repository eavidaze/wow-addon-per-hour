# Gold tracking

Gold participates in the same Start / Pause / Resume / Finish period as XP,
honor and reputation. The dashboard shows estimated net g/h or g/m; Session
Details keeps copper precision, composition and recorded events.

## What counts

| Event | Effect |
| --- | --- |
| Money looted by the player, including party share | Add only the player's amount, excluding guild deposits. |
| Looted items and item rewards | Add selected unit quote times quantity when received. |
| Quest money | Add the moneyReward from QUEST_TURNED_IN. |
| Items delivered to a completed quest | Subtract confirmed required quantity at recorded acquisition values or a fresh old-stock quote. |
| Consumable, class reagent, ammunition or pet food actually used | Subtract the confirmed consumed units at recorded acquisition values, or quote unmatched old stock at use. |
| Personal repair | Subtract actual money debit matched to the native repair action. |
| Paid taxi flight | Subtract actual debit matched to the selected route. |

Selling an item already valued at collection never counts again. Ordinary wallet
changes, sales, trades, mail, purchases, buybacks, crafting, bank transfers and
guild-funded repairs are excluded. Purchases are not also deducted: a consumable
is valued when used. This measures estimated farming value, not cash profit or
purchase-cost accounting.

## Prices and session-local stock

The default priority is TSM DBMarket -> Auctionator last scan -> Vendor, with vendor
as the minimum. Providers are optional. Gray items always use vendor value.
Binding/quality/quest-item metadata controls market eligibility. Prices use integer
copper; invalid, unavailable or restricted market values fall through. Missing
native metadata stays pending; missing market data uses vendor immediately.

In Settings > Gold, **Use vendor prices only** values items at their native sell
price without querying TSM or Auctionator. The per-character preference defaults
off and takes effect immediately for new item records, including within the same
session. Recorded income and expenses keep their prices. Pending records retain
the pricing choice accepted with the original event, including across reload.
Expenses reuse acquisition values when available; unmatched old stock uses the
choice active when the expense is recorded. Unsellable items with a known zero
vendor price are omitted in vendor mode; missing native data remains pending.

Accepted quotes stay fixed. Pending accepted entries can settle while the session
remains open, including pause and recovery, without adding a second income event.
Known zero-value items are omitted; missing data is not treated as zero.

Item-data replies settle pending receipts and load missing spell metadata only
for the corresponding carried item. Resolved metadata is reused while the same
item link remains in the bags; duplicate replies never rescan the inventory.
Unrelated lookups, such as auction-house results, do not rescan bags. Newly carried
items reported by the native item count before BAG_UPDATE_DELAYED share one deferred
inventory scan per burst. A player cast flushes that discovery before matching its
consumable baseline, and a native bag update supersedes the queued scan. Bag
notifications and lifecycle/action reconciliation remain responsible for count losses.

The ledger allocates acquisitions FIFO within the current session. Observed bag
losses that are not expenses retire available lots, without changing collection
income. Replacements do not inherit a departed unit's acquisition value. Expenses
can contain several saved price/source parts, with separate old-stock provenance.

There is no stock ledger shared across finalized sessions. A potion valued at
10 g in A and used in B at a 12 g quote costs an estimated 12 g in B. Deleting or
expiring A has no effect on B.

## Capture boundaries

Loot and reward messages use the client's localized self formats. Bag additions
alone never create income. Native mail/trade/vendor/bank contexts suppress external
pushed receipts, including a short grace period after closing their windows.

Consumables require a successful matching player cast and observed item-count
loss. Failed uses, ambiguous item/spell losses and ordinary bag changes do not
establish consumption. Cast and bag order can vary; channels remain eligible when
interrupted after successful use.

Class abilities use the rules in `src/modules/Consumption.lua`, including buff
reagents, portals/teleports, utility spells, Rebirth and Warlock summons. Native
localized spell names cover additional ranks/overrides of the listed abilities.
Feed Pet matches only carried items the current pet can eat, including raw food.
Ranged attacks match equipped ammunition, retaining its identity for the final
projectile even if the native slot empties before the cast-success notification.
Direct item-use matching also includes trade goods such as engineering explosives.

Every route requires actual inventory loss. Reagent Economy and other free uses
create no expense. Purchases remain excluded; their items can become expenses
when later consumed. Reincarnation additionally observes the native self-resurrection
action and requires successful revival plus Ankh loss within two seconds.
Consecutive casts/shots keep separate evidence; each observed item loss can fund
only one expense, including when cast and quest-delivery evidence overlap. Each
successful action authorizes one unit, never arbitrary losses of the same item.
Ambiguous or unconfirmed losses remain excluded. These additions reuse the existing
`consumable` journal source, pricing, inclusion controls and saved format; no data
or settings migration is performed.

Quest deliveries require the native required item links/quantities, the same
QUEST_TURNED_IN quest ID and a full observed inventory loss. Bag evidence can
precede completion or follow within two seconds. Confirmed deliveries retain their
deadline across pause/world transitions, but missing or ambiguous evidence does not
create a speculative expense. Consumed/delivered acquisitions retain their original
unit prices and source parts.

Repair/taxi secure post-hooks only observe existing game actions. They require a
matching money debit within two seconds; Per Hour never initiates a transaction.
Guild repair, failed action, unmatched debit or expired intent does not count.

Paused/offline/new actions during verification are excluded. Pending values for
already accepted events remain owned by their original open session.

## Freeze, persistence and Details

Finish archives immediately and freezes captured prices and events. Unknown prices or confirmation
evidence are excluded, with Incomplete · frozen on Gold. A late reply cannot alter
the archive, revive a deleted record or create old income in the next session.
The result can be above or below fully observed value because unknown expenses
are also excluded.

The new current checkpoint stores Gold context under
PerHourRevampSession.current.modules.Gold. Gold context version 2 retains the full
active journal and inventory-loss evidence needed to restore FIFO; its included
amounts must match the saved summary. The revamp never imports pre-revamp SavedVariables.

Finalized records live in PerHourRevampHistory version 2 by character. History
keeps 100 sessions with complete Gold aggregates and reputation segments for the
latest 20. Gold aggregates include the whole session, without a 1,000-event cutoff,
and survive reputation detail expiry. Full current data necessary for FIFO and
pending prices stays in the active checkpoint; individual Gold events are not archived.

Session Details combines Gold with XP, honor and every tracked reputation faction.
The card shows estimated net total followed by (inc - exp), plus the rate, with
numeric composition in its tooltip.
Income and Expenses split the former Gold tab. Their rows group retained journal
entries by item ID and direction, or non-item source (Dropped/Reward coins,
repairs and transport). Last shows the latest occurrence; Count sums item units
or counts non-item occurrences. Income is sorted by highest accumulated known
value; Expenses by largest cost. Grouping sums recorded amounts and preserves
pending/excluded flags, source quotes and quest identities. It does not alter
the journal, FIFO or captured prices. Native
item tooltips and single-quest tooltips remain available; multi-quest groups show
their quest count. Rendering never calls market providers.

Both grids pin Sum above the Total column and keep column headers fixed while
only body rows scroll. Sum includes all known, included values in that tab.
An asterisk identifies unresolved/frozen excluded prices; the tooltip explains why.
Unavailable item totals show a dash rather than a fabricated zero. Item/source icons and quest markers
remain; direction arrows are redundant with the Income/Expenses tabs and omitted.

Each item row has an inclusion checkbox. Unchecking it ignores every occurrence
of that item ID in this session and direction, across link variants, loot and
rewards or consumption and quest delivery. Future accepted occurrences in an
open session follow the choice. Income and Expenses choices are independent.
Ignored rows stay visible, dimmed and marked Ignored, with their recorded value;
check again to restore. Coins, repairs and transport are not item exclusions.
Net Gold, composition, rates, History and comparison reflect included values.
Restoring never queries current prices or changes FIFO allocations. Choices
persist across pause/reload and remain editable after Finish; other sessions
are independent. Late price replies still cannot change finalized amounts.

The temporary migration from v1 archives is isolated in
`src/stores/GoldAggregateMigration.lua`. Complete journals become aggregates;
limited/expired or inconsistent journals keep their summary without item edits.
See [stores.md](stores.md#temporary-v1-migration-and-removal) for removal instructions.

## Validation

Run lua tests/forever.lua with Lua 5.1. The preserved Gold/provider regressions cover
localized loot, rewards, external transfers, expenses, FIFO retirement, pending
entries, quest deliveries, pause/load/save boundaries and source reconstruction.
Vendor-mode cases cover the Settings control, character preference, zero market
API calls, pending receipts, FIFO and old-stock expenses, reload and policy changes
within one session. Existing market-aware entries without a policy keep automatic
pricing; no new data migration is performed.
Item-data regressions cover bursts of 42,000 unrelated and cached carried-item
replies without bag scans, including paused sessions. Late metadata loads once per
carried item; discoveries before bag notifications share one scan. Cases also
cover immediate consumption before deferred discovery and pending receipts
settling after removal or pause.
Consumption regressions cover class reagents, raw pet food, arrows/bullets,
consecutive and overlapping uses, duplicate GUIDs, free/failed actions, final
projectiles, native Reincarnation, external contexts, FIFO, pending prices and reload.
Revamp cases additionally cover shared controls, frozen incomplete archives,
independent stock between sessions and retention.

In Forever, test solo/group loot, guild deposits, quest rewards and item deliveries,
food/potions through bags/actions/macros, class reagent ranks, Reagent Economy,
Hunter shots (including the last projectile), Feed Pet with raw/prepared food,
Reincarnation with/without an Ankh, canceled/failed actions, personal/guild
repair and taxi routes. Repeat with no market addon and with installed optional
providers. Verify actual order of native bag/cast/quest/money events, hidden capture,
reload/logout, tooltips, scrolling and copper values. These remain client checks.
Also compare auction-house opening/searching and repeatedly opening bags, with
and without Bagnon/BagBrother, during running and paused sessions. Simulated event
counts do not establish actual client FPS.

API references: [item prices and spells](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua),
[quest item receipts](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/LootDocumentation.lua),
[quest rewards](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua),
[native required quest items](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/QuestFrame.lua),
[native quest item links](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/QuestInfo.lua),
[cast events](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua),
[native repair actions](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/MerchantFrame.xml)
and [native taxi actions](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_UIPanels_Game/Shared/TaxiFrame.xml).

Consumption API references: [native spell names and ranged auto attacks](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellDocumentation.lua),
[pet food eligibility](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/PetInfoDocumentation.lua)
and [native self-resurrection actions/events](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/DeathInfoDocumentation.lua).

Clock reference: [native time APIs](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SystemTimeDocumentation.lua).

Pricing references: [TSM addon API](https://support.tradeskillmaster.com/en_US/api-documentation/what-is-the-tsm-addon-api-and-how-do-i-use-it),
[TSM source definitions](https://support.tradeskillmaster.com/en_US/custom-strings/which-price-sources-can-i-use-and-what-do-they-mean).
Provider signatures were also checked in the published Forever-compatible
[Auctionator 349](https://www.curseforge.com/wow/addons/auctionator/files/9690303)
(`Source/API/v1/GetAuctionPrice.lua`) and
[TSM 4.15.9](https://www.curseforge.com/wow/addons/tradeskill-master/files/9718554)
(`App/API.lua`) packages. These packages were inspected, not loaded into the game.
