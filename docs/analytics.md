# Analytics events

Sent through `Analytics` in `packages/framework` to Roblox AnalyticsService. Tests fail if an event used in code is missing here.

## Onboarding funnel (once per player per server, in order)

| Step | Name | When |
| --- | --- | --- |
| 1 | `Joined` | Player joins |
| 2 | `FirstCollect` | First item or currency collected |
| 3 | `FirstUpgrade` | First upgrade bought with in-game currency |
| 4 | `FirstPurchase` | First Robux purchase granted |
| 5 | `FirstRebirth` | First rebirth |

## Economy

`economy(player, flow, currency, amount, balance, transaction, sku?)`: `flow` is `Source` or `Sink`; `transaction` is an AnalyticsService transaction type name such as `Gameplay`, `Shop` or `IAP`.

## Custom

| Name | Value |
| --- | --- |
| `Rebirth` | Rebirth count after the rebirth |
| `Purchase` | Robux spent on a granted product or pass |
| `SessionEnded` | Session length in seconds |
| `RemoteRejected` | 1 per rejected remote call (from `Remote.guard` `onReject`) |

## Errors

`Errors` (in `packages/framework`) reports live-server script errors. Each distinct error is sent once per 60-second window, and at most 10 distinct errors are sent per window. Repeats and rate-limited errors are counted into one summary at the end of the window. Every event carries `version` (the game version) and `place` (the place id).

| Name | Value | Fields |
| --- | --- | --- |
| `ScriptError` | 1 | `signature` (script and line kept, other numbers as `#`, plus the top trace line), `message` (first 200 characters), `version`, `place` |
| `ErrorsSuppressed` | Reports held back in the window that ended | `version`, `place` |
