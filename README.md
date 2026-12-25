<div align="center">

# slop-factory

[![CI](https://github.com/PersiaF04/slop-factory/actions/workflows/ci.yml/badge.svg)](https://github.com/PersiaF04/slop-factory/actions/workflows/ci.yml)
![kind: product](https://img.shields.io/badge/kind-product-blue)
![Luau](https://img.shields.io/badge/language-Luau-00a2ff)
![Roblox](https://img.shields.io/badge/platform-Roblox-black)

Game factory: original Roblox simulator, tycoon, obby, collector, grow-a-garden, raise-a-creature, tame, rng, tower defense, rpg and fighter games, in a classic or anime style, from specs.

</div>

## At a glance

![slop-factory overview: specs feed the factory CLI, which instantiates genre templates on the framework; CI builds and publishes to Roblox](docs/architecture/overview.svg)

Edit [`overview.excalidraw`](docs/architecture/overview.excalidraw) in Excalidraw and re-export the SVG. More detail: the [C4 views](docs/architecture/c4.md) and the [architecture model](docs/architecture/architecture.yaml).

## The idea

Most hit Roblox games share a handful of proven loops: collect, upgrade, rebirth, show off. slop-factory keeps those loops in one tested Luau framework and a few genre templates, so a new game is a short `spec.yaml` instead of a new codebase. Every game is original: genres and mechanics are shared, names, characters, art and sounds are not. The IP guard (`tests/IpGuard.spec.luau`) fails any spec whose names come too close to a well-known anime's, or whose transformation palette copies a known form's hair and aura colours.

## The factory loop

1. **Spec**: the owner writes `games/<name>/spec.yaml` (genre, theme, currencies, items, prices, optional badges and leaderboards, and an optional `audience` tier: `all-ages`, `teen` or `mature`, and an optional `style`: `classic` or `anime`) and its `uniqueMechanic`: one sentence on what no other game of ours does. Any spec may add an optional `social` block (friend bonus, invite rewards, base visits, steal shield, paid-item trading) to turn on the framework's social loops. Every spec also carries a `promo` brief for short-form clips (tone, three or more opening hooks, the moments worth filming); it stays out of the generated `Config.luau`.
2. **Generate**: `lune run tools/factory new <template> games/<name>/spec.yaml` (any template with a schema in `tools/factory/schemas/`; see [Templates](#templates)) validates the spec (errors name the field) and writes the game's `Config.luau`, `Localization.csv` (every player-facing name, plus optional `translations` overrides, for Roblox translation) and Rojo project, reusing the template and framework.
3. **Check**: CI formats, lints, type-checks, tests and builds the `.rbxl` with Rojo, checks every theme keeps HUD text at WCAG 4.5:1 contrast (`Contrast` palette gate), checks every template against the static device rules (no Offset-only sizes, 44 pt touch targets, no keyboard-only input, a part budget), simulates every golden game's economy (`lune run tools/sim -- games/<name>/spec.yaml --days 7` prints the purchases, the first rebirth and each break, exiting 1 on any; a greedy new player plays a template's economy for 7 virtual days against the curve rules in `tools/sim/rules.json`, flagging any wait over 5 minutes with nothing to buy or unlock, income growing over 20x in a day, and a rebirth that does not earn back its income within one session; every golden game whose template has a model in `tools/sim/models/` must pass, except games listed in `pendingLift` until their template's #295 lift, which must still fail so the list cannot go stale), then runs the Jest Roblox suites in `tests/engine` in a private test place through Open Cloud Luau Execution (`tools/luau-exec`, its own narrow key).
4. **Publish**: CI publishes each game with a `publish` block (universe and place ids in its spec) through Roblox Open Cloud: the DEV place on a push to main, the live place on a `v*` tag, never on a pull request. It then creates any spec badge without a `badgeId` (free badges only, one per game and badge however often it runs) and prints the new ids to add to the spec. It skips with a notice when the `ROBLOX_OPEN_CLOUD_KEY` secret is absent. Try it with `lune run tools/publish <slug> dev --dry-run`. `lune run tools/factory art <template> games/<name>/spec.yaml` uploads the game's original models (listed in `games/<name>/art/art.yaml`) and writes their ids into the spec; templates fall back to placeholder blocks without them.
5. **Back up**: a nightly workflow snapshots every published game's save DataStore through Open Cloud (`lune run tools/backup <slug> <out.json>`) and keeps it as a private 90-day artifact. To roll back, download the snapshot and run `lune run tools/backup restore <slug> <snapshot.json> [userId]` to see what it would overwrite, then again with `confirm` (players out of the game, or their live session saves over it). Old-save fixtures in `tests/fixtures/saves/` gate every schema change.
6. **Measure**: the winners dashboard (`lune run tools/dashboard <export.json> build/dashboard.html [analytics.json]`; the nightly job in step 7 writes the export and renders `build/dashboard.html` into its `analytics` artifact) shows retention, session length, Robux per DAU and script errors per 1k DAU per game (flagging an error spike after the latest release) with a keep/iterate/kill hint, plus the plays each promo clip brought per platform (from the `ClipJoin` events its deep link's `launchData` logs).
7. **Decide**: a nightly workflow (`lune run tools/analytics build/analytics.json`) asks the Analytics Query API for each published game's D1/D7 retention, ARPDAU, DAU and `ScriptError` count and marks it keep, watch or kill (thresholds in `tools/analytics/thresholds.json`). Beside the report it writes `build/dashboard-export.json` in the dashboard's format (that day's DAU, Robux, errors and cohort, plus releases from the repo's `v*` tags), and the workflow renders the dashboard from both. It skips with a notice when the key is absent.
8. **Promote**: `lune run tools/trailer games/<name>/spec.yaml build/trailer.json` plans a 15-30 s vertical trailer (opening on the `peak` gameplay capture behind the title, with `Search "<exact title>" on Roblox` burned over every shot; genre hooks, the rarest collectibles, call to action) for the Remotion composition to render (`cd tools/trailer && npm install && npm run render -- out.mp4 --props=<plan.json>`). With `ELEVENLABS_API_KEY` set the plan also gets an original voice-over and transition SFX; `lune run tools/trailer/thumbs <spec.yaml> <captures dir> build/thumbs` plans 3-5 thumbnails from real gameplay captures (only the exact game name on top) for `npm run still`. `lune run tools/trailer/upload <spec.yaml> build/thumbs` uploads the rendered `thumb-N.png` files and sets them as the live place's detail-page thumbnails (needs `ROBLOX_OPEN_CLOUD_KEY` and `ROBLOX_CREATOR_USER_ID` or `_GROUP_ID`). CI renders a sample trailer and thumbnails as the `trailer` artifact. `lune run tools/trailer/series games/<name>/spec.yaml build/clips` writes a 5-10 clip series (hook -> payoff, reveal, before/after, rate-my, challenge) from the spec's `promo` brief, rendered by the same composition with captions kept inside the TikTok, Reels and Shorts safe zones; with `ELEVENLABS_API_KEY` set each clip also gets its own original voice-over reading its captions. Every clip comes in three named opening variants (`-a`, `-b`, `-c`) for A/B tests, and `lune run tools/trailer/export games/<name>/spec.yaml` writes `out/promo/<slug>/<platform>/manifest.json` for TikTok, Reels and Shorts (file, cover frame, title, caption, hashtags, AI-content flag, and the audience setting the owner applies on each platform: 18+ for `mature` games, whose captions also say so, and an attribution code `clip:<platform>:<variant>` that becomes a Roblox deep link's `launchData` once the spec has a `publish.livePlaceId`); nothing is posted, and paid targeting stays the owner's call. The stock clip hooks and the laugh judge's audience follow the spec's `audience` tier (`tools/trailer/tier.luau`). `lune run tools/factory promo plan games/<name>/spec.yaml` schedules them (a launch burst, then one post per platform a day, -a variants before their -b and -c openings) into `out/promo/<slug>/calendar.json` and a posting `checklist.md`. `lune run tools/trailer/post games/<name>/spec.yaml <videos>` posts the rendered Shorts to YouTube, private until the owner makes them public, with the synthetic-media disclosure; without the `YOUTUBE_CLIENT_ID`, `YOUTUBE_CLIENT_SECRET` and `YOUTUBE_REFRESH_TOKEN` secrets it only lists what it would post. Before that, `lune run tools/trailer/judge games/<name>/spec.yaml` runs the laugh test: a Claude judge (`ANTHROPIC_API_KEY`) scores every clip for funny and kid-safe, the unsafe clips and the weakest third are cut from the export, and `post` stays a dry run until a real viewer sets `viewer` to `approved` in `out/promo/<slug>/laugh.json`.
9. **Run live ops**: the framework pays daily login streaks and runs scheduled events (boosts, limited items, weekend presets) from a remote config, so prices, odds and events change without republishing. `lune run tools/liveops <slug> <config.json>` validates the config and writes it to the game's `LiveConfig` DataStore; servers keep the last good config if the store is unreachable.
10. **Draft the next games**: `lune run tools/factory ideas <trends.yaml> [build/analytics.json]` ranks templates by the trend notes (`rising` formats and unique-mechanic hooks) and the latest keep/kill verdicts, then drafts one spec per hook with invented names, its hook as `uniqueMechanic`, and its own numbers. Only drafts that pass the spec schema and the distinctness gate are kept; they go to `games/_drafts/` for the owner to approve. Nothing is published. Sample input: `tests/fixtures/ideas/`. The Roblox market brief, [`docs/market/market.yaml`](docs/market/market.yaml) (each genre's `heat` 1-5 with its `evidence_date`, `rising_mechanics`, `saturated_loops`, `as_of`; genres and mechanics only, never a game to copy), is checked against `tools/factory/market.schema.json` by `lune run tests`; it starts as a neutral seed until the owner's research lands, and the ideas step will read it. `lune run tools/factory market [market.yaml]` is its staleness gate: CI warns when `as_of` is over 45 days old and fails at 90, so the brief can't silently rot.

## Templates

| Template | Loop |
| --- | --- |
| `simulator` | train, hatch eggs, unlock zones, rebirth, a global rebirth leaderboard with your gap to the top 10 |
| `tycoon` | buy droppers and buttons on a plot, idle cash, rebirth |
| `obby` | stages with lava and spinner hazards, ordered checkpoints, a death counter, trails unlocked on the climb |
| `collector` | collect off a belt into a base, lock it, steal and trade |
| `grow` | plant seeds in plots, weather mutations, restocks, always a next and a longer goal on the HUD |
| `raise` | care for a creature that grows and evolves, release it to the sanctuary for a lasting bonus |
| `tame` | tame wild creatures with a meter, build a roster and bond, always a next and a longer goal on the HUD |
| `rng` | roll for rarities with published odds, luck and pity |
| `defense` | tower defense: place a loadout, survive waves, always a next and a longer goal on the HUD |
| `rpg` | classes, levels, abilities, gear drops, quests, parties and dungeons |
| `fighter` | train stats, climb ranks, unlock original techniques, earn avatar transformation tiers (ranks, raid clears), raid bosses |

Each genre's benchmark in [`docs/benchmarks/`](docs/benchmarks/) lists the mechanics players expect from it today (every template has one, and a `uniqueMechanic` of its own); `tests/Benchmarks.spec.luau` fails when a template lacks one, except gaps that name the #295 part lifting that template.

The compulsion UI kit starts with `GoalRail` (`packages/framework/src/GoalRail.luau`): the always-visible stack of the next, soon and session goals, whose bars ease toward live progress, pulse near completion and celebrate it before the next goal slides in — the rail is never empty.

## Spec fields

Every spec takes `uniqueMechanic`, `promo` (`tone`, `hooks`, `moments`), `comedy` (a one-line absurd `premise`, a `cast` with a comic flaw each, five or more running `gags`, and funny `fails`; kid-safe, kept out of `Config.luau`), optional `audience`, `style` and `social` (`friendBonus`, `invites`, `visits`, `stealShield`, `paidTrading`), plus `template`, `name`, `slug`, `theme`, `saveVersion`, `monetization` and `art`. Per template (schemas in `tools/factory/schemas/`):

- `simulator`: `currencies`, `train`, `zones`, `egg`, `collection`, `inventory`, `rebirth`, `assets`, `publish`
- `tycoon`: `currencies`, `cash`, `plots`, `buttons`, `idle`, `rebirth`
- `obby`: `stages`, `trails`, `assets`, `publish`
- `collector`: `currencies`, `cash`, `base`, `belt`, `collection`, `lock`, `steal`, `trade`
- `grow`: `currencies`, `coins`, `plots`, `seeds`, `slots`, `mutations`, `weather`, `expansion`, `restockSeconds`
- `raise`: `currencies`, `coins`, `creature`, `care`, `growth`, `stages`, `evolutions`, `items`, `lineage` (release an evolved creature to hatch a new baby with a lasting coin and growth bonus), `returns` (a daily login streak, an overnight share of coins and a weekend event boost); the raise server also reads `social.friendBonus` (friends in the server speed coins and growth)
- `tame`: `zones`, `roster`, `taming`, `bond`, `collection`
- `rng`: `roll`, `luck`, `pity`, `collection`
- `fighter`: `currencies`, `coins`, `stats`, `train`, `ranks`, `techniques`, `transformation` (one form, or a `charge` and 3+ avatar `tiers`, each with a `palette`, `aura` shape and `unlock` by total, boss losses or a rank or raid milestone), `attack`, `raids`
- `rpg`: `xp`, `statPointsPerLevel`, `classes`, `scaling`, `abilities`, `enemyReach`, `enemies`, `zones`, `gear`, `board`, `pickups`, `npcs`, `quests`, `party`, `dungeons`
- `defense`: `currencies`, `map`, `enemies`, `waves`, `levels`, `difficulties`, `loadout`, `summon`, `collection`, `match`, `rewards`

## Develop

See [AGENTS.md](AGENTS.md) for the working agreement and local checks (`tools/ci-tools.sh` installs the pinned toolchain in CI, `tools/vendor.sh` fetches pinned third-party Luau), and [docs/decisions.md](docs/decisions.md) for why things are the way they are. `tests/Readme.spec.luau` fails when a template, tool or spec field is missing from this README.

**Template scorecard:** `lune run tools/scorecard` scores every template against the [#295](https://github.com/PersiaF04/slop-factory/issues/295) strength bar (time to fun, session goals, progression curve, return hooks, social pull, game feel, monetisation, genre benchmark, devices) and writes [the scorecard](docs/scorecard.md). An item with no measuring tool yet fails and names the tool it waits on; rerun it after a template change (`tests/Scorecard.spec.luau` fails when a template or bar item is missing from it).
