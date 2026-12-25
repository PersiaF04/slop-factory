# Research actions audit

What the factory has done with the December 2026 research ([growth](2026-12-growth.md), [engagement](2026-12-engagement.md), [market](../market/2026-12-market.md), [launch](2026-12-launch.md)), audited against `main` on 2026-12-25. Recommendations repeated across reports are merged into one row.

Status is strict: **DONE** means code plus a test cover every part; a doc that mentions it is not enough. **PARTIAL** says what is missing. **OWNER** needs the owner (money, accounts, Studio, posting, ad budget) and sits on epic #16's owner checklist. **REJECTED** conflicts with [AGENTS.md](../../AGENTS.md).

| Status | Count |
| --- | --- |
| DONE | 4 |
| PARTIAL | 35 |
| NOT DONE | 12 |
| OWNER | 5 |
| REJECTED | 1 |
| **Total** | **57** |

Source keys: **G** growth "Recommendations as buildable issues" #n, **GE** growth "Executive summary" #n, **E** engagement Part 1 rule #n, **R** engagement Part 3 rule id, **M** market (heat map, mechanic trends, saturation warnings), **L** launch "Top 10 recommendations" #n, **LR** launch "Policy risks".

| # | Recommendation | Source | Status | Evidence / what is missing |
| --- | --- | --- | --- | --- |
| A01 | Distinctness gate: near-duplicate specs fail with a similarity report | L1, G1, GE1, M saturation 1 | PARTIAL | `tools/factory/distinct.luau`, `tests/Distinct.spec.luau` (#148) compare loop and words. Missing: title and asset-set similarity, a per-pair similarity report. Thumbnail phash not done. |
| A02 | IP lint: franchise, character and technique denylist; seeded "Rasengan" fails | G2, GE6, LR IP | PARTIAL | `tools/factory/ipguard.luau`, `ip-blocklist.txt`, `tests/IpGuard.spec.luau`. Missing: audio-fingerprint check. |
| A03 | Original-IP bible per anime game; publish fails without it | G3 | PARTIAL | `tools/factory/cast.luau`, `tests/Cast.spec.luau` give names and powers. Missing: world and faction bible in the spec, publish gate. |
| A04 | Steal/defend/revenge module with counterplay window and notification | G4, L4 | PARTIAL | Collector `Heist.luau`, `StealShield.luau` (`tests/Heist.spec.luau`). Missing: victim notified when the grab starts, revenge, a framework module other templates can use. |
| A05 | Trade escrow with `IsPaidItemTradingAllowed`, base visits, invites, friend-join bonus | L4 | DONE | `Trades.luau`, `Visits.luau`, `Invites.luau`, `FriendBonus.luau` with specs (#159, #162, #346, #348). |
| A06 | Rare-reveal: server-wide announce plus a 3-5 s framed reveal for rolls at a configurable rarity | G5 | PARTIAL | `RewardFx.luau` toast and reveal card (#481, #521), `Moments`. Missing: configurable rarity threshold, 3-5 s reveal. |
| A07 | Combat feel: anticipation/impact/recovery, hit-stop (heavy ≥60 ms), shake by weight, reduced-shake setting | G6, GE7 | PARTIAL | `Feedback.luau`, `Accessibility.luau` reduced motion (specs). Missing: hit-stop, per-move phases, shake by weight. |
| A08 | Awakening meter filled by hits; bounded transform changing ≥2 stats with a timer | G7 | PARTIAL | `Transform.luau`, `tests/Transform.spec.luau`, fighter (#264). Missing: meter filled by hits, ≥2 stats per form, on-screen timer. |
| A09 | VFX readability budget: 10 ultimates ≥30 FPS on low end; hit particles clear ≤1.0 s | G8 | NOT DONE | Only low-end particle drop in `Feedback.luau`; nothing asserts the budget. |
| A10 | Transparent gacha: odds, pity count and carry-over rule shown; displayed odds equal server table; policy check on every paid roll | G9, L5, E14, R14, R14b, R14c | PARTIAL | `Odds.luau`, `RandomPolicy.luau`, `tests/Odds.spec.luau`, `OddsGate.spec.luau`, `RandomPolicy.spec.luau` (#93, #320). Missing: pity carry-over rule shown, test that every paid-roll server calls `RandomPolicy`. |
| A11 | No engineered near-miss shown above the true rate | R14d | PARTIAL | No fake reels. rng's "So close!" banner is tied to pity progress, not roll closeness; no lint bounds near-miss displays. |
| A12 | Cosmetic-only ranks: a test scans rank rewards for stats; rank badge over head | G10 | NOT DONE | No rank-reward scan, no overhead rank badge. |
| A13 | Telemetry funnel tagged by source and device; D1/D7/D28 by source | G11, L3 | PARTIAL | `Analytics.luau` funnel events, `tools/dashboard` (`tests/Analytics.spec.luau`, `Dashboard.spec.luau`). Missing: device tag, retention by source, D28. |
| A14 | Daily kill/iterate/keep/scale after ≥1,000 first plays, posted with denominators | G12, L2, GE4 | PARTIAL | `tools/analytics/verdict.luau`, `job.luau`, nightly `analytics.yml` (#94, #137, #163). Missing: iterate and scale verdicts, 1,000-play minimum (500 today), decision posted with denominators. |
| A15 | Ad test runner capped at $25-50; ad cohorts never mixed into organic | G13, L8, GE2 | PARTIAL | `tools/factory/budget.luau` caps (`tests/Budget.spec.luau`). Missing: separate ad cohort in analytics and dashboard. Launching campaigns needs the owner's budget. |
| A16 | Release cadence controller: ≤N live games in iteration; launch blocked until each has a verdict | G14 | NOT DONE | Nothing limits live games. |
| A17 | Standout Games nomination draft for keep/scale games | G15, M platform | NOT DONE | No generator. Submitting stays with the owner. |
| A18 | Auto clips: server tags reveal/steal/fail/ragdoll; 9:16 15-30 s, event in first 2 s, name on screen by 1.5 s | G16, L9 | PARTIAL | `Moments.luau`, `tools/trailer/clips.luau` (`tests/TrailerClips.spec.luau`). Missing: fail and ragdoll kinds, name-by-1.5 s check. Capture is a Studio step. |
| A19 | Per-clip share links; report joins views with attributed new users and D1 | G17, L9, GE9 | PARTIAL | `tools/trailer/attribution.luau` (#296), ClipJoin (#299), plays per clip (#331). Missing: views import and per-clip D1 report. |
| A20 | Weekly quota of 3-5 clip concepts per live game, rotating formats | G18 | PARTIAL | `tools/trailer/calendar.luau` (`tests/TrailerCalendar.spec.luau`). Missing: weekly quota and format rotation. |
| A21 | Clip compliance gate: "Ad" overlay plus paid-partnership flag; AI labels; YouTube audience recorded | G19, GE facts | PARTIAL | AI flag in `export.luau`/`youtube.luau`, audience in `tier.luau` (specs). Missing: paid "Ad" overlay and partnership flag. |
| A22 | Creator bounty campaigns ≤$1 per 1,000 views with caps | G20, GE9 | OWNER | Needs the owner's money and a creator platform account. |
| A23 | Older-skew template on R15, unrestricted, US 18+ spend reported apart | G21, GE10 | PARTIAL | `tools/factory/audience.luau` teen and mature tiers. Missing: R15 forced in generated places, separate 18+ spend report. |
| A24 | Phone-first UI lint: thumbstick/jump zones, `CoreUISafeInsets`, minimum target size | G22 | PARTIAL | 44 pt lint in `tests/device/Rules.luau`, `tests/UiGate.spec.luau`. Missing: thumbstick/jump zone overlap check, safe-inset check. |
| A25 | Controller-only playthrough; every modal sets initial selection and closes with B | G23 | NOT DONE | Only a lint that inputs have gamepad bindings. |
| A26 | Low-end soak: 15 min, no OOM, under draw-call and triangle budget | G24 | PARTIAL | Static part budget (`tests/DeviceCheck.spec.luau`). Missing: soak run and draw-call budget (needs a real device or place). |
| A27 | 3-5 thumbnails from real gameplay, link per channel, title burned into trailer | L9, LR thumbnails | DONE | `tools/trailer/thumbnails.luau`, `attribution.luau`, `plan.luau` with `TrailerThumbnails`, `TrailerAttribution`, `TrailerPlan` specs (#97). |
| A28 | Real-place Jest Roblox in CI via Luau Execution; separate publish key | L10 | DONE | `tools/luau-exec`, `tests/LuauExec.spec.luau`, `EngineShard.spec.luau`, `ci.yml` engine-tests with its own key (#96). |
| A29 | Standard price ladder R$49/99/199/499; Managed Pricing; subscriptions for winners | L6 | PARTIAL | Specs carry `price`; `tools/factory/ladder.luau` refuses off-ladder prices without a `priceReason`, and the scorecard checks each golden (#684). Managed Pricing and subscriptions are the owner's. |
| A30 | Rewarded video ads behind a flag at 2,000+ monthly visitors | L7, M ads | OWNER | `docs/decisions.md` limits money to passes and products; the owner decides first (epic #16 owner list). |
| A31 | Maturity answers from the spec; Minimal/Mild; re-rate on change | LR rating | PARTIAL | `tools/publish/maturity.luau`, `tests/Maturity.spec.luau` (#319). Missing: re-rate flag when answers change. |
| A32 | Publish only what passes private playtests (1,000 R$ fee) | LR fee | PARTIAL | Publish needs `check` (bot playtests). Missing: live publish gated on the private-place run. The fee is the owner's. |
| A33 | First reward ≤10 s, first purchase ≤30 s, core loop ≤60 s | E1, R01, R01b, L3 | PARTIAL | `Playtest.luau` fails a bot game over 30 s to first reward or to first purchase or upgrade, and reports R01 (10 s) as a measured line per bot (`tests/PlaytestGate.spec.luau`, #686). Missing: core loop ≤60 s. |
| A34 | First-play bounce before 180 s under 25% | E2, R02 | NOT DONE | No bounce metric or threshold. |
| A35 | Unlock gap ≤90 s in minutes 0-10, ≤180 s in 10-30 | E3, R03, R03b | PARTIAL | `tools/sim` flat 300 s dead zone (`tests/Sim.spec.luau`). Missing: time-tiered gaps. |
| A36 | Session end shows next goal with an ETA within 20% | E4, R04, R04b | PARTIAL | `SessionHooks.summary` shows the gap (#656, #672). Missing: ETA. |
| A37 | Endowed progress: first track starts 10-20% full | E5, R05 | NOT DONE | Nothing pre-fills a track. |
| A38 | Collections N/M with closest set highlighted; a set completable in session 1 | E6, R06 | PARTIAL | rng `Rules.setLine` (`tests/RngSets.spec.luau`). Missing: other collection templates. |
| A39 | Per-copy cost growth 1.07-1.15; dead gap ≤5 min / ≤15 min | E7, R07-R07c | PARTIAL | Dead zone 300 s in `tools/sim`. Missing: cost growth lint. |
| A40 | First rebirth 20-40 min; rebuild ≤33%; preview before confirm | E8, R08-R08c | PARTIAL | `tools/sim` payback ≤1,800 s. Missing: 20-40 min window, rebuild ratio, preview. |
| A41 | Median week-1 session 12-20 min; no AFK design beyond 60 min/day | E9, R09, R09b | PARTIAL | Dashboard mean session. Missing: median, band in the verdict. |
| A42 | 7-day path; a missed day pauses, never resets; 1-2 free freezes | E10, R10, R10b | PARTIAL | `DailyStreak.luau` `pause` option (#664), 7-day calendar. Missing: pause by default, freezes. |
| A43 | Offline cap ≥8 h, upgradable to 24 h, shown on exit | E11, R11 | PARTIAL | `SessionHooks.AWAY_CAP_SECONDS` 8 h. Missing: cap on the exit summary, 24 h upgrade. |
| A44 | First co-play ≤5 min; co-op reward ≥1.25× each; no solo penalty | E12, R12, R12b | PARTIAL | `FriendBonus.luau` is additive (no solo penalty). Missing: ≥1.25× floor, co-play time metric. |
| A45 | Weekly beat, major update ≤6 weeks, server event at least hourly for 3-10 min | E13, R13-R13c, M events | PARTIAL | Simulator and grow events within the rule. Missing: a check across templates (fighter runs every 3 h). Weekly beat is telemetry. |
| A46 | ≤1 notification a day on real events; no opt-in rewards; no purchase countdowns; stopping point ≤20 min | E15, R15-R15d | NOT DONE | No notification helper or lint. |
| A47 | Machine-loadable `engagement_rules` loaded by code | Engagement Part 3 | NOT DONE | The YAML lives only in the report; `tools/sim` reads its own `rules.json`. |
| A48 | Genre heat, rising mechanics and saturated loops drive idea ranking | M heat map, trends, saturation | DONE | `tools/factory/market.luau`, `ideas/rank.luau`, `tests/IdeasMarket.spec.luau`, `IdeasRank.spec.luau`, `Market.spec.luau` (#294, #363). |
| A49 | Games work without chat: pings or emotes | M rising mechanics | NOT DONE | No pings, emotes or quick-chat module. |
| A50 | Every game ships a persistent progression number and a timed-event slot | M implication | PARTIAL | Scorecard return hooks need LiveOps. Missing: a check that each template shows a progression number. |
| A51 | Judge games on 28-day retention | M platform, GE1 | NOT DONE | `query.luau` fetches D30, but the verdict and dashboard ignore it. |
| A52 | Never buy traffic; bots only in private places | LR bots | OWNER | Bots run only offline and in the private test place; buying traffic is the owner's call. |
| A53 | Human review of AI content; disclose interactive AI | LR AI | PARTIAL | AI flags on posts (`TrailerExport.spec.luau`), human approval to post. Missing: review gate for generated art before publish. |
| A54 | Influencer contracts require #ad | LR influencers | OWNER | Contracts are the owner's. |
| A55 | Under-16 route (ID, 2FA, 100 engaged plays) only for winners | LR audience | OWNER | Account steps. `audience.luau` and `maturity.luau` map tiers. |
| A56 | Portfolio cadence of about a game a week on shared systems | GE5 | PARTIAL | Pipeline idea → approve → generate → publish (`tests/FactoryGolden.spec.luau`). Missing: cadence tracking (see A16). |
| A57 | Licensed anime IP through the License Manager | GE6 | REJECTED | AGENTS.md: original games only, never a franchise's names or characters. |
