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
| `LevelUp` | The training upgrade level just bought (the level-up celebration's moment, #1185) |
| `Purchase` | Robux spent on a granted product or pass |
| `SessionEnded` | Session length in seconds |
| `SessionUnder3m`, `Session3to8m`, `Session8to12m`, `Session12to20m`, `SessionOver20m` | 1 per session, in the band its length falls in (`Analytics.SESSION_BANDS`). The nightly verdict reads the counts as bounce before 180 s and the median session band |
| `RemoteRejected` | 1 per rejected remote call (from `Remote.guard` `onReject`) |
| `TimeToFirstReward` | Seconds from `Joined` to `FirstCollect` (a collect, or `Onboarding`'s guaranteed reward), once per player |
| `TutorialDropOff` | On leaving before `FirstUpgrade` (the tutorial's end): the last funnel step reached in order (1 = only joined) |
| `OnboardingStep` | `Onboarding`: index of the highlighted step the player just completed |
| `Transformed` | Fighter: 1 per transformation started |
| `TierUnlocked` | Fighter: index (1 = first) of a transformation tier just earned |
| `SpinWon` | Simulator: the prize-wheel tier just paid (1 = most common, as in `Rules.SPIN.prizes`) |
| `RaidJoined` | Simulator: a player's first hit on a Sovereign raid shield this hour (the raid funnel's entry) |
| `RaidWon` | Simulator: the raid was won; value is the player's damage dealt (shield taps) |
| `RaidLost` | Simulator: the raid ran out of time; value is the player's damage dealt |
| `AfkOrbPopped` | Simulator AFK island: a Breeze Pop orb tapped; value is the trains it paid (#1190) |
| `AfkLeft` | Simulator AFK island: Back tapped; value is the visit's seconds so far (#1190) |
| `LeaderboardViewed` | Simulator: the server answered a leaderboard panel request; value is the board (1 Top Breeze, 2 Most Rebirths, 3 Best Combo, 0 any other board) |
| `LeaderboardBest` | Simulator: a hub leaderboard score grew during the session and was written; value is the new score |
| `PaidRandomRestricted` | Simulator: 1 when PolicyService restricts a player's paid random items (`ArePaidRandomItemsRestricted`), once a session: the odds card swaps the hatch for direct buys (#1208) |
| `SpinFixed` | Simulator: 1 when a PolicyService-restricted player spends a bought Extra Spin, which pays `DailySpin.fixed` instead of a roll (#1566) |
| `WelcomeShown` | Simulator: the welcome-back card opened on join with held away pay (#1187); value is the minutes away |
| `WelcomeClaimed` | Simulator: the player claimed the welcome-back pay; value is its multiplier (1, or 2 with the pass that doubles Breeze) |
| `WelcomeAutoPaid` | Simulator: the server paid an unclaimed welcome-back card itself (after the wait, or on leave); 1 each |
| `ActionStackOpened` | Simulator: a right-hand action stack tile was tapped (#1206), at most once per tile per 2 s; value is the tile (1 Rebirth, 2 Quests, 3 Journey) |
| `ActionStackRebirthReady` | Simulator: the Rebirth tile was tapped while the server's save could afford the rebirth (its ready glow lit); 1 each |
| `ZoneBarOpened` | Simulator: 1 each time the HUD's zone bar was tapped to open Journey (#1205; `StackTap` `zonebar`, at most once per 2 s) |
| `ZoneBarReady` | Simulator: the zone bar was tapped while the server's save could unlock the next zone (its 100% glow lit); 1 each |
| `PadNavStarted` | Simulator: a player's first gamepad navigation intent this session (#1195), the funnel's top; 1 each |
| `PadCardOpened` | Simulator: a menu card opened under the gamepad and took the selection, at most once per 2 s; 1 each |
| `PadBackClosed` | Simulator: B closed the open menu card, at most once per 2 s; 1 each |
| `MiniMapShown` | Simulator: the HUD minimap first showed this session (#1200); value is its look (1 the paper card on desktop and console, 2 the compass strip on touch screens) |
| `DailyStreak` | The streak day just paid by `DailyStreak.claim` (1 = first day), also sent by `LiveOps` for a `ClaimStreak` intent |
| `Evolved` | Raise: 1 per evolution |
| `Released` | Raise: sanctuary size after a release; tame: blessings after a release |
| `Tamed` | Tame: 1 per creature tamed |
| `Traded` | Tame: 1 per completed trade, for each side |
| `OfflineBond` | Tame: bond earned while away, paid on join |
| `DailyQuestClaimed` / `WeeklyQuestClaimed` | Simulator: how many of that period's quests are claimed now (1 = first), the quest board's funnel |
| `PerkBought` | Simulator: the perk tree node's new level after a `BuyPerk` (#1179); the Gems spent log as a `PerkTree` economy sink with the node id as its sku |
| `ZoneMapOpened` | Simulator: 1 each time the Journey zone map opens (`MapOpen`, rate-limited) |
| `ZoneGateUnlock` / `ZoneGateTravel` | Simulator: index in the spec of the zone a hub gate's prompt asked to buy, or a prompt or its veil asked to fly to (`GateUsed`, rate-limited, analytics only: `UnlockZone` and `EnterZone` check the save, #1193) |
| `ZoneMapFlew` | Simulator: index in the spec of an unlocked zone flown to from the map (`MapFly`) |
| `FriendsInServer` | Simulator: friends in the server the friend boost counts, each time it changes (#1212) |
| `InvitePrompted` | Simulator: 1 each time the friends chip opens the Roblox invite prompt (`InvitePrompt`, rate-limited) |
| `InviteSent` | Simulator: 1 when that prompt closed having invited someone (`InvitePrompt`, rate-limited) |
| `CodesOpened` | Simulator: 1 each time the Codes panel opens (`CodesFunnel`, rate-limited, #1211) |
| `CodeRedeemed` | Simulator: 1 for each code `RedeemCode` pays (its currency also logs a `Code` economy Source) |
| `CodeRejected` | Simulator: 1 for each unknown, expired or used code `RedeemCode` refuses |
| `GroupJoinPrompted` | Simulator: 1 each time the group card opens the Roblox join prompt (`CodesFunnel`) |
| `GroupRewardClaimed` | Simulator: 1 when `ClaimGroupReward` pays a group member, once per save (a `GroupReward` economy Source) |
| `GroupRewardNotMember` | Simulator: 1 when a non-member taps Claim (the join funnel's drop-off) |
| `PartyInServer` | Simulator: on join, the other members of the player's Roblox party already in the server |
| `KiteLockerOpened` | Simulator: 1 each time the Kite Locker opens (`KiteLockerOpen`, rate-limited, #1191) |
| `KiteEquipped` | Simulator: the event kite's index in the spec's event kites after an `EquipEventKite`, 0 for back to the tier kite |
| `CritterEquipBest` | Simulator: critters worn after an `EquipBest` (#1209) |
| `CritterLocked` | Simulator: critters one `LockCritters` locked, 0 for an unlock (#1209) |
| `CritterReleased` | Simulator: critters one `ReleaseCritters` let go, never equipped, locked or offered ones (#1209) |
| `RarePull` | Simulator: the rarity rank (2 = the first past the commonest) of a pull announced server-wide by the rare-pull banner |
| `IndexZoneComplete` | Simulator: complete zone pages of the Critter Index after a hatch filled one (#1177) |
| `HatchRevealWatched` | Simulator: 1 when a player's hatch reveal played to its end (client `HatchSeen` report, within 30 s of their hatch, #1140) |
| `HatchRevealSkipped` | Simulator: 1 when a player skipped their hatch reveal (Skip or a tap; same report) |
| `AchievementUnlocked` | Simulator: the place in `shared/Achievements.list` of a badge or milestone the server just stamped (#1201) |
| `AchievementsEarned` | Simulator: the save's achievements earned so far, logged with each new one (#1201) |
| `SettingChanged` | Simulator: the Accessibility setting a player changed, as its index in `Accessibility.KEYS` (1 text size ... 7 colour-blind cues, #1196) |
| `DuelWon` | Fighter: coins a duel win paid (0 past the daily cap) |
| `RaidCleared` | Fighter: the cleared raid boss's index in the spec, logged for the last hitter |
| `OnboardingDone` | `Onboarding`: seconds from start to finishing the last step |
| `OnboardingSkipped` | `Onboarding`: 1 when a returning player skips it |
| `OnboardingDropOff` | `Onboarding`: steps completed when the player left mid-onboarding |
| `OnboardingSkipButton` | `Onboarding`: the step a new player was on when they tapped Skip (#1213) |
| `ClipJoin` | 1 when a player joins through a promo post's deep link; custom fields `platform` (CustomField01) and `clip` variant id (CustomField02) from its `launchData` |
| `FunnelJoined`, `FunnelTrained`, `FunnelHatched`, `FunnelMinigame`, `FunnelRebirth` | Simulator: the first-session funnel (#1756), each once ever per save (`server/Funnel`, kept in `data.funnel` so a rejoin doesn't re-fire); value is the step's order, 1-5 |
| `TutorStarted`, `TutorFinished`, `TutorSkipped` | Simulator: each minigame's locked tutorial (#1756), once per game per save (`server/Funnel.tutor`, marks kept in `data.funnel`); value is the game's index in `MinigameList.TEXT.rows`. A skip is leaving the run or the game mid-tutorial — the only server-side not-finished signal |

## Errors

`Errors` (in `packages/framework`) reports live script errors, on the server and on each client. Each distinct error is sent once per 60-second window, at most 10 distinct errors are sent per window, and at most 50 are sent over a session. Repeats and rate-limited errors are counted into one summary at the end of the window. Every event carries `version` (the game version) and `place` (the place id).

| Name | Value | Fields |
| --- | --- | --- |
| `ScriptError` | 1 | `signature` (script and line kept, other numbers as `#`, plus the top trace line), `message` (first 200 characters), `version`, `place` |
| `ErrorsSuppressed` | Reports held back in the window that ended | `version`, `place` |

Every template's server and client calls `Errors.startLive()`. It reports `ScriptContext.Error` and errors raised in any `Remote.guard` handler, which are caught with a traceback. `AnalyticsService:LogCustomEvent` is server-only, so a client forwards its deduped reports over the `ErrorReport` RemoteEvent (made by the server's `startLive` in ReplicatedStorage). The server takes them through `Remote.guard` (schema, a 12-call bucket refilled at one call per 5 seconds, forgotten on leave), drops repeats of the same player and signature within the minute, and logs them against the reporting player. The server's own errors go against one player and are dropped while the server is empty. The fields go in `CustomField01` (signature), `CustomField02` (version, the place's `PlaceVersion`) and `CustomField03` (place id).

The winners dashboard (`tools/dashboard`) reads `errors` per day and `releases` (`{ date, version }`) per game from the export. It shows errors per 1000 DAU and flags `spike after <version>` when the latest release's rate is over twice the rate before it.
