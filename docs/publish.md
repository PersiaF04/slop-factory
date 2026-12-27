# Publish and back up

Back to the [README](../README.md).

## Publish

CI publishes each game with a `publish` block (universe and place ids in its spec) through Roblox Open Cloud: the DEV place on a push to main, the live place on a `v*` tag, never on a pull request. It then creates any spec badge without a `badgeId` (free badges only, one per game and badge however often it runs) and prints the new ids to add to the spec. The job summary lists the maturity label to expect and the questionnaire answers the spec decides (violence by template, paid random items from the template's roll sources, paid item trading from `social.paidTrading`), each saying where it came from, for the owner to confirm in Creator Hub; nothing is auto-submitted. It skips with a notice when the `ROBLOX_OPEN_CLOUD_KEY` secret is absent. A live publish (and its dry run) is refused while any product, pass or badge id is a placeholder (below 1000000) or repeated, naming each spec path to replace; a dev publish only warns. Try it with `lune run tools/publish <slug> dev dry-run` (the bare word reaches the script through `tools/args.luau`; lune claims `--dry-run` for itself). `lune run tools/factory art <template> games/<name>/spec.yaml -- --init` writes a starter `games/<name>/art/art.yaml` listing every model slot, and [docs/art.md](art.md) covers modelling and exporting the original models in Blender; `lune run tools/factory art <template> games/<name>/spec.yaml` then uploads them and writes their ids into the spec. Templates fall back to placeholder blocks without them. A whole map made as generated art goes in `world.map` ([docs/art-worlds.md](art-worlds.md)).

## Upload assets

`factory assets` needs the Open Cloud key, which only CI holds, so the **Upload assets** workflow (Actions > Upload assets, `workflow_dispatch` only) runs it for one game. It uploads the icon, thumbnail and paper art the spec has no id for yet to the experience's owner (read from Roblox's public games API by `publish.universeId`), regenerates the game, and pushes the new ids to an `assets/<slug>-<run id>` branch. Open the PR from that branch yourself: CI doesn't run on PRs the workflow's token opens. It never generates SFX, and ids the spec already has are kept.

## Back up

A nightly workflow snapshots every published game's save DataStore through Open Cloud (`lune run tools/backup <slug> <out.json>`) and keeps it as a private 90-day artifact. To roll back, download the snapshot and run `lune run tools/backup restore <slug> <snapshot.json> [userId]` to see what it would overwrite, then again with `confirm` (players out of the game, or their live session saves over it). Old-save fixtures in `tests/fixtures/saves/` gate every schema change.
