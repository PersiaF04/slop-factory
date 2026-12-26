# Receipts and action products

How a Robux purchase becomes a grant, exactly once.

## The exactly-once guarantee

`MarketplaceService.ProcessReceipt` calls our handler again when a session ends before the
receipt was confirmed, and Roblox can retry a receipt at any time. `packages/framework/src/Receipts.luau`
answers `PurchaseGranted` only after the grant and the purchase record are written to the
buyer's save in the same step — no yield between them — so a retried receipt is recognised
and never granted twice.

`Receipts.new(options)` builds the handler:

- `products`: `ProductId` -> product definition from the game's spec.
- `getData(userId)`: the buyer's live save, or nil if they are not in this server
  (`NotProcessedYet`, Roblox retries later).
- `grant(userId, data, product)`: applies the product to the save without yielding;
  returns false to ask for a retry.
- `confirmSaved(userId, purchaseId)`: optional; yields until the save holding the
  purchase id is persisted. Without it the handler grants optimistically and the
  in-save history still dedupes retries.
- `historySize`: how many granted purchase ids a save keeps (default 100).

The handler returns the name of an `Enum.ProductPurchaseDecision` — `"PurchaseGranted"`
or `"NotProcessedYet"` — and the server wiring maps it to the enum.

## Product kinds

A spec's `monetization.products` grants in two shapes:

- `grant: { currency, amount }` pays a currency amount into the save.
- `grant: { action }` names a template-defined action (for example kettle-spirit-academy's
  `transform`). Action handlers live in the template's pure `Rules.actions` (or kit
  module) table — `Kit.actions(config, rng)` returns `{ [action]: (player, data) -> boolean }`
  — so they are testable without the engine. `tests/GameReceipts.spec.luau` runs every
  game's action products through a fake world and checks the grant applies exactly once
  across repeats and retries.

A product or pass with `id: 0` is not created on Roblox yet. `Catalogue` validates it but
leaves it out of its index, so no receipt, prompt or ownership lookup reaches it; the Perks
card shows it as "Soon". Paste the real id into the spec and regenerate to sell it.

An action that can't apply when the receipt lands is refunded in kind rather than retried
forever. Kite Rush's Raid Revive, bought as a raid ends, grants a Breeze Crate's 600 s of
income instead (`Rules.REVIVE_REFUND`).

## What CI checks

`tests/GameReceipts.spec.luau` pushes every game's real currency products through the
receipt flow: granted once after the save, repeats and retries never grant twice, and
product and pass ids are unique per game. The publish gate refuses a live publish while
any product, pass or badge id is a placeholder (below `Publish.MIN_ID`) or repeated
(`tools/publish/publish.luau`).
