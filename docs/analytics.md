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
