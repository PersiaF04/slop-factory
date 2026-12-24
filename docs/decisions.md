# Decisions

Short records, newest last. Change a decision by adding a new entry that supersedes it.

1. **Luau + Rojo.** All game code is Luau in files, synced and built with Rojo. No Studio-only scripts.
2. **Git is the source of truth.** Places are built from the repo; nothing edited in Studio is kept unless it is committed back.
3. **Open Cloud publishing.** CI publishes built places and uploads assets through Roblox Open Cloud. The API key lives only in CI secrets.
4. **Robux-only monetization.** Game passes and developer products; no external payments, no paid random items without disclosed odds.
5. **R15 by default.** Templates assume R15 avatars unless a spec says otherwise.
6. **Vendored libraries are fetched, not committed.** `tools/vendor.sh` downloads pinned versions and checks their SHA-256 into `vendor/`. Saves use ProfileStore (Apache-2.0) for session locking, wrapped by `Saves` so templates never call it directly.
7. **The factory is Lune/Luau.** One language for games, tests and tooling; Lune reads YAML, writes files and runs the specs. Generated `games/<slug>/Config.luau` and `default.project.json` are committed (git stays the source of truth) and a golden test fails when they drift from their spec.

## Publishing

Open Cloud place publishing lives in `tools/publish` with injected HTTP, so tests and `--dry-run` never hit the network. The CI `publish` job is skipped on pull requests and skips with a notice when `ROBLOX_OPEN_CLOUD_KEY` is absent. Games without a `publish` spec block are skipped.
