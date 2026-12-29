# Factory CLI and tools

Each Luau tool runs from the repo root through lune, and the two `.sh` scripts run directly. Back to the [README](../README.md).

## Tools

| Tool | What it does | Detail |
| --- | --- | --- |
| `tools/factory` | Spec to game: `init`, `new`, `art`, `ideas`, `approve`, `market`, `retro`, `promo plan` | [below](#generate); `art <slug>`: [art kits](art-kits.md) |
| `tools/sim` | Plays a game's economy for 7 virtual days and flags breaks | [checks.md](checks.md#check) |
| `tools/scorecard` | Scores every template against the #295 bar | [checks.md](checks.md#template-scorecard) |
| `tools/luau-exec` | Runs the Jest Roblox suites in a test place over Open Cloud | [checks.md](checks.md#check) |
| `tools/publish` | Publishes a game to Roblox through Open Cloud | [publish.md](publish.md#publish) |
| `tools/args.luau` | Reads bare-word flags such as `dry-run` past lune's own parser | [publish.md](publish.md#publish) |
| `tools/backup` | Snapshots and restores a game's save DataStore | [publish.md](publish.md#back-up) |
| `tools/dashboard` | Renders the winners dashboard | [measure.md](measure.md#measure) |
| `tools/analytics` | Nightly kill, iterate or keep report | [measure.md](measure.md#decide) |
| `tools/trailer` | Trailers, clip series, thumbnails, export, judge and posting | [promote.md](promote.md) |
| `tools/skit` | Skit shot lists, voices and the four-Short skit edit | [promote.md](promote.md#skits) |
| `tools/liveops` | Validates and writes a game's live config | [liveops.md](liveops.md) |
| `tools/vendor.sh` | Fetches pinned third-party Luau into `vendor/` | [checks.md](checks.md#local-checks-and-third-party-code) |
| `tools/ci-tools.sh` | Installs the pinned toolchain in CI | [checks.md](checks.md#local-checks-and-third-party-code) |
| `tools/blender` | Headless Blender critter kit: shared palette, recipes, renders and the game FBX | [tools/blender/critters](../tools/blender/critters) |
| `tools/capture` | Captures a PR's Kite Rush build in Studio via its MCP server and posts the shots (Windows laptop, Node 22) | [tools/capture](../tools/capture/README.md) |

## Generate

Start a new game with `lune run tools/factory init <template> <slug>`: it writes `games/<slug>/spec.yaml` from the template's sample loop, with a comment per field, a stub `promo` and `comedy` block and every name to invent marked `TODO` (`validate` and `new` list each as `still a TODO: <path>`; it never overwrites an existing folder). Then `lune run tools/factory new <template> games/<name>/spec.yaml` (any template with a schema in `tools/factory/schemas/`; see [Templates](templates.md)) validates the spec (errors name the field) and writes the game's `Config.luau`, `Localization.csv` (every player-facing name, plus optional `translations` overrides, for Roblox translation) and Rojo project, reusing the template and framework. `lune run tools/factory art <slug>` lists the art-kit pieces to generate for the game and writes `games/<slug>/art.prompts.json` ([art kits](art-kits.md)).

## Draft the next games

`lune run tools/factory ideas <trends.yaml> [build/analytics.json]` ranks templates by the trend notes (`rising` formats and unique-mechanic hooks) and the latest keep/kill verdicts, then drafts one spec per hook with invented names, its hook as `uniqueMechanic`, and its own numbers. Only drafts that pass the spec schema and the distinctness gate are kept; they go to `games/_drafts/` for the owner to review. (`lune run tools/factory distinct` prints every pair of games' similarity, loop, words, title and assets, and fails on a near-duplicate, a title sharing half its words or a half-shared asset set.) `lune run tools/factory approve <draft-slug>` re-checks a draft against today's games (schema, distinctness, IP guard, content lint), then moves it to `games/<slug>/` and generates it. A refused draft stays put, with the gate's message. It also waits while `cadence.max_live_in_iteration` (5 in [`factory.yaml`](../factory.yaml)) published games still lack a kill or scale verdict in `docs/retros/`, so launches never outrun decisions. For a game whose retro record says `scale`, `lune run tools/factory standout <slug>` prints a Standout Games nomination draft (its `uniqueMechanic` and the numbers behind the verdict) for the owner to check and submit in Creator Hub. Nothing is published. Sample input: `tests/fixtures/ideas/`. The Roblox market brief, [`docs/market/market.yaml`](market/market.yaml) (each genre's `heat` 1-5 with its `evidence_date`, `rising_mechanics`, `saturated_loops`, `as_of`; genres and mechanics only, never a game to copy), is checked against `tools/factory/market.schema.json` by `lune run tests`; it starts as a neutral seed until the owner's research lands. `ideas` reads it (an invalid brief stops it): each genre's heat moves its score by 0.1 a point from 3, hooks on a rising mechanic are drafted first, and a hook built on a saturated loop is skipped unless its `uniqueMechanic` says the twist ("but ...", "instead ..."). Each draft records the brief's `as_of` and its genre's heat as `market`, which the dashboard shows beside the game's verdict. `lune run tools/factory market [market.yaml]` is its staleness gate: CI warns when `as_of` is over 45 days old and fails at 90, so the brief can't silently rot. `ideas` also runs the budget guard (`tools/factory/budget.luau`): it warns when a game's `ad_spend_usd` in its retro record (`docs/retros/<slug>.yaml`) is over the per-game ad cap, or a launch month's total is over the monthly cap (root [`factory.yaml`](../factory.yaml) `ads`: `per_game_cap` $50, `monthly_cap` $150 by default), and when a template's last three games were killed it suggests switching to the hottest other genre in the market brief. It only records and recommends; the owner approves every spend.
