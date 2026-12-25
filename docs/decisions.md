# Decisions

Short records, newest last. Change a decision by adding a new entry that supersedes it.

1. **Luau + Rojo.** All game code is Luau in files, synced and built with Rojo. No Studio-only scripts.
2. **Git is the source of truth.** Places are built from the repo; nothing edited in Studio is kept unless it is committed back.
3. **Open Cloud publishing.** CI publishes built places and uploads assets through Roblox Open Cloud. The API key lives only in CI secrets.
4. **Robux-only monetization.** Game passes and developer products; no external payments, no paid random items without disclosed odds.
5. **R15 by default.** Templates assume R15 avatars unless a spec says otherwise.
6. **Vendored libraries are fetched, not committed.** `tools/vendor.sh` downloads pinned versions and checks their SHA-256 into `vendor/`. Saves use ProfileStore (Apache-2.0) for session locking, wrapped by `Saves` so templates never call it directly.
7. **The factory is Lune/Luau.** One language for games, tests and tooling; Lune reads YAML, writes files and runs the specs. Generated `games/<slug>/Config.luau` and `default.project.json` are committed (git stays the source of truth) and a golden test fails when they drift from their spec.

## CI runs on the self-hosted harmony runner (2026-12-25)

Hosted Actions minutes for this private repo are billed, and the account hit its limit, so CI runs on the free ARM64 runner on the harmony server. `tools/ci-tools.sh` installs the `rokit.toml` versions for the runner's CPU. Rojo moved to 7.8.1, the first pinned line with an ARM64 build. Selene publishes no ARM64 build, and the luau-lsp 1.32.0 "arm64" release holds an x86_64 binary, so the runner host provides selene 0.27.1 and luau-lsp 1.32.0 compiled from source.

## Trailers render with Remotion, without a lockfile (2026-12-25)

Issue #15 asks for Remotion, so the trailer kit is the repo's one Node project: Lune plans the trailer from the spec (`tools/trailer/plan.luau`), Remotion renders it. Its direct dependencies are pinned to exact versions in `tools/trailer/package.json` (a test enforces it) and no `package-lock.json` is committed: a lockfile is thousands of generated lines, over the PR size limit.

## Nightly keep / watch / kill rule (2026-12-25)

Large Roblox games median D1 10.3% and D7 1.6%. After 1,000 first plays a game is **kill** below D1 5%, **keep** at D1 ≥ 10% with an 8 min median session, **scale** when a keep also has D7 ≥ 3%, D30 at half of D7 or more, under 25% bounce before 180 s and a 12-20 min median session, and **iterate** otherwise or while its cohort is smaller (#680, the rule in `docs/research/2026-12-growth.md`). The numbers live in `tools/analytics/thresholds.json` so they can be tuned without code changes (#94).

## Engine tests use their own Open Cloud key (2026-12-25)

Lune specs can't reach real engine services, so CI also runs Jest Roblox suites inside a private test place through Open Cloud Luau Execution (`tools/luau-exec`, the `engine-tests` job). That job uses a separate `ROBLOX_TEST_KEY`, scoped only to the test universe (place version write and Luau Execution task write). `ROBLOX_OPEN_CLOUD_KEY` stays the only key that can publish games. A leaked or misused test key can't touch a live game, and pull requests never see the publishing key. The test place ids are repository variables (`ROBLOX_TEST_UNIVERSE_ID`, `ROBLOX_TEST_PLACE_ID`). Without the secret (forks, or before the key exists), the job only runs its dry run.

## Player text is filtered on the server (2026-12-25)

Any player-typed text shown to others goes through the framework `Text` module (TextService filtering, hidden on failure). `tests/TextGate.spec.luau` fails a template that takes typed text (a `TextBox`) without calling `Text` on its server, or that shows a box's text as-is (#150).

## Translations come from the spec (2026-12-25)

Most players don't read English. `factory new` writes each game's `Localization.csv`, which Rojo mounts as a LocalizationTable in `LocalizationService`. It has one row per player-facing `name` in the spec, keyed by its English source text, which is what Roblox automatic translation matches. A spec may add hand-written overrides under `translations` (source text -> locale -> text), and a typo in a source text or a malformed locale fails validation. Open Cloud has no API to switch on automatic translation, so the owner turns it on once per experience in the Creator Dashboard (Localization -> Automatic translation).

## Save fixtures gate schema changes (2026-12-25)

Every template that saves keeps one real-shaped old save per `saveVersion` in `tests/fixtures/saves/<template>/v<N>.json`. Fixtures are append-only. `SaveFixtures.spec` migrates each to the current version and fails on a missing, stale or wrong-typed field, and requires the newest fixture to match today's defaults. So a defaults change needs a `saveVersion` bump, a migration in the template's `Rules.migrations`, passed to `SaveSchema.new` in its server, and a new fixture (#155).

## Every game names its unique mechanic (2026-12-25)

Roblox bans repeatedly uploading identical or nearly identical experiences and gives non-unique games less discovery, and one strike hits the whole account. So every spec, whatever its template, must carry `uniqueMechanic`: one sentence (20+ characters) on what this game does that our other games don't. `tools/factory/spec.luau` adds the field to every template's schema, so a new template cannot leave it out. A game that cannot name one should ship as a mode of an existing game instead.

## Distinctness gate: 50% similarity fails (2026-12-25)

`tests/Distinct.spec.luau` scores every pair of games in `games/` with `tools/factory/distinct.luau` and fails CI at **50%** or more. The score is the mean of two Jaccard similarities over the spec (name, slug, saves, publish and asset ids left out): the *loop* (template plus every number and flag, by field path) and the *words* (every string, plus its words, including `uniqueMechanic`). A renamed copy scores about 94%, a reskin that renames everything but keeps the numbers about 73%, a same-template game with its own loop about 13%, and games on different templates under 6%. A game that fails should ship as a mode of the game it copies.

## Audience tiers map to Roblox maturity labels (2026-12-25)

Every spec may set `audience` (default `all-ages`); `tools/factory/audience.luau` holds the tier table the content lint and the publish step read (#206). The mapping follows Roblox's current content maturity labels (Creator Hub, Maturity & Compliance questionnaire):

| Tier | Roblox label | Who sees it | Content ceiling |
| --- | --- | --- | --- |
| `all-ages` | Mild | Roblox Kids (5-8), Select (9-15), everyone | repeated mild violence, mild crude humour; layered jokes (slapstick for kids, irony and deadpan on top) |
| `teen` | Moderate | Select (9-15) and 16+ | moderate violence, moderate crude humour, roasting characters; no strong language |
| `mature` | Restricted | ID-verified 18+ only | strong violence, strong language, romantic themes; never hateful, sexual or aimed at real people |

Roblox raised Restricted from 17+ to 18+, so `mature` means 18+ even though #206 says 17+. The questionnaire is always answered by the owner; the factory only records the expected answers. Mature games and their clips are never targeted at minors.

## IP guard: anime-inspired, never anime-derived (2026-12-25)

Anime games on Roblox are often taken down by copyright claims, so `tests/IpGuard.spec.luau` checks every string in every spec (names, units, moves, places, voice lines, captions; publish and asset ids left out) with `tools/factory/ipguard.luau` against `tools/factory/ip-blocklist.txt`: well-known titles, characters, clans and signature techniques. Runs of one to four words are compared with case, spaces and punctuation ignored, and entries of 5+ letters allow one typo (9+ allow two), so spaced or misspelt copies still fail. Everyday English words are kept off the list to avoid false hits. Genre conventions (auras, ranked tiers, named moves, transformations) stay allowed. Names alone are not enough for transformations, so any spec table with a `palette` of `hair` and `aura` colours (a transformation tier) is also checked against the form recipes in `tools/factory/ip-forms.txt`: when both colours are within 80 (straight-line RGB) of a well-known power-up form, it fails, whatever the tier is called. One matching colour alone passes.

## Jest Roblox is vendored from npm and converted by darklua (2026-12-25)

The Wally registry is not reachable from every agent sandbox, but npm is, and jsdotlua publishes Jest Roblox 3.10.0 there. Its modules require each other by string path (`@pkg/@jsdotlua/...`), which a place can't resolve, so `tools/vendor.sh` runs darklua (pinned in `rokit.toml`) to rewrite them to instance paths and writes the tree to `vendor/Jest`. Ranges in the npm packages float, so one SHA-256 over the whole resolved tree pins it: any changed dependency fails the vendor step until it is reviewed and the hash updated. `tests/Vendor.spec.luau` fails if a live string require survives (#96).

## The engine test place enables loadstring (2026-12-25)

Jest Roblox loads each suite with `loadstring` when `debug.loadmodule` is unavailable, so `tests/engine/default.project.json` sets `ServerScriptService.LoadStringEnabled`. Only that private test place sets it; no game or template project does. `EngineTests` splits the suites across shards round-robin by name and passes Jest a `testPathPattern` for its share, because Jest Roblox has not ported `--shard` (#96).

## Anime style by audience tier (2026-12-25)

`style: anime` stays all-ages by default (#208). `Style.forAudience` tones the preset down at Roblox's *Mild* violence label (all-ages): impact frames of 0.04 s at most, title cards of 2 s at most, and no red auras. Teen (*Moderate*) and mature get the full shounen-style effects. The framework keeps its own tier-to-violence table because games run without the factory; `tests/Style.spec.luau` checks it against `tools/factory/audience.luau`.

## A Robux product that changes random odds is a paid random item (2026-12-25)

A Robux product that changes the odds of a random outcome counts as a paid random item, even when the roll itself is free (#320). The rng template's Luck Potion is one: restricted players (PolicyService `ArePaidRandomItemsRestricted`, a failed lookup counts as restricted) get no potion button, the server refuses to prompt them, and a potion receipt is not granted until the server knows the player may buy it (it stays `NotProcessedYet`, so Roblox refunds it if that never happens). `Rules.rollSources` marks the roll paid while a potion is active, so the odds gate requires the Odds UI with the boosted odds.
