<div align="center">

# slop-factory

[![CI](https://github.com/PersiaF04/slop-factory/actions/workflows/ci.yml/badge.svg)](https://github.com/PersiaF04/slop-factory/actions/workflows/ci.yml)
![kind: product](https://img.shields.io/badge/kind-product-blue)
![Luau](https://img.shields.io/badge/language-Luau-00a2ff)
![Roblox](https://img.shields.io/badge/platform-Roblox-black)

Game factory: original Roblox simulator, tycoon, obby, collector, grow-a-garden, raise-a-creature, tame, rng, tower defense, rpg and fighter games, in a classic or anime style, from specs.

</div>

## At a glance

![slop-factory overview: seven layers down one spine, read top to bottom. Ideas (market brief, idea ranking, game specs) send spec drafts to the Factory CLI, which builds each game from genre templates on the shared framework; every change passes the Quality gate (checks and bot playtests run by GitHub Actions, economy sim, scorecard); Ship publishes green builds to Roblox and runs live ops; Promote films the built game into trailers and clips with AI voice and a laugh score and posts YouTube Shorts; Learn turns Roblox numbers into kill, iterate or keep and a retro per game, and one arrow loops back to rank the next ideas. Dashed boxes are outside services; orange owner approves tags mark the three decisions the owner makes: spec drafts, releases and posts](docs/architecture/overview.svg)

Edit [`overview.excalidraw`](docs/architecture/overview.excalidraw) in Excalidraw and re-export the SVG. More detail: the [C4 views](docs/architecture/c4.md) and the [architecture model](docs/architecture/architecture.yaml).

## The idea

Most hit Roblox games share a few proven loops: collect, upgrade, rebirth, show off.
slop-factory keeps those loops in one tested Luau framework and a set of genre templates.
A new game is a short `spec.yaml`, not a new codebase.
Every game is original: genres and mechanics are shared, names, characters, art and sounds are not.

## The factory loop

The [owner's guide](docs/owner-guide.md) walks one game through every step.

1. **Spec**: the owner writes the game's names, prices and one unique mechanic in a spec. `lune run tools/factory init <template> <slug>` ([spec fields](docs/spec.md))
2. **Generate**: the factory checks the spec and writes the game's config and Rojo project. `lune run tools/factory new <template> games/<slug>/spec.yaml` ([factory CLI](docs/factory-cli.md#generate))
3. **Check**: CI lints, tests, playtests with bots (each must buy or upgrade within 30 s; its first reward is reported against R01's 10 s) and simulates 7 days of each economy that has a sim model. `lune run tools/sim -- games/<slug>/spec.yaml --days 7` ([checks](docs/checks.md))
4. **Publish**: CI publishes the DEV place on merge and the live place on a `v*` tag. `lune run tools/publish <slug> dev dry-run` ([publish](docs/publish.md#publish))
5. **Back up**: a nightly job snapshots every published game's saves. `lune run tools/backup <slug> <out.json>` ([back up](docs/publish.md#back-up))
6. **Measure**: a dashboard shows retention, session length and Robux per player for each game. `lune run tools/dashboard <export.json> build/dashboard.html` ([measure](docs/measure.md#measure))
7. **Decide**: a nightly report marks each game kill, iterate or keep, and each game gets a retro. `lune run tools/analytics build/analytics.json` ([decide](docs/measure.md#decide))
8. **Promote**: the factory plans trailers and short clips from real gameplay, then exports and posts them. `lune run tools/trailer games/<slug>/spec.yaml build/trailer.json` ([promote](docs/promote.md))
9. **Run live ops**: daily streaks and timed events change without a republish. `lune run tools/liveops <slug> <config.json>` ([live ops](docs/liveops.md))
10. **Draft the next games**: the factory ranks ideas by trends and results and drafts new specs for review. `lune run tools/factory ideas <trends.yaml>` ([factory CLI](docs/factory-cli.md#draft-the-next-games))

The factory only records and recommends. The owner approves every spec, release, post and spend.

## Templates

| Template | Genre | What the player does | Status |
| --- | --- | --- | --- |
| `simulator` | Simulator | Trains, hatches pets from eggs, unlocks zones and rebirths | Bot and economy sim pass |
| `tycoon` | Tycoon | Buys droppers on a plot, collects idle cash and rebirths; its world and themed sky build from the spec at server start | Bot and economy sim pass |
| `obby` | Obstacle course | Climbs hazard stages, unlocks trails and races timed laps | Bot and economy sim pass |
| `collector` | Collector | Buys characters off a belt, guards a base, steals and trades | Bot and economy sim pass |
| `grow` | Grow a garden | Plants seeds, harvests crops, chases rare mutations | Bot and economy sim pass |
| `raise` | Raise a creature | Cares for a creature that grows, evolves and is released | No playtest bot or sim model yet |
| `tame` | Tame | Tames wild creatures, builds a roster and bonds with them | No playtest bot yet |
| `rng` | RNG | Rolls for rarities with published odds, luck and pity | Bot and economy sim pass |
| `defense` | Tower defense | Places units, survives waves and summons new units; its gate, portal and themed sky build from the spec at server start | Bot and economy sim pass |
| `rpg` | RPG | Picks a class, levels up, quests and runs dungeons | Bot and economy sim pass |
| `fighter` | Fighter | Trains stats, learns techniques, transforms and raids bosses | Bot and economy sim pass |

Every template's full loop is in [docs/templates.md](docs/templates.md). Kite Rush flies its kite through Sky Rings: a ring trail opens above the train pad every minute and pays a Breeze shower. Two players whose kites fly close tangle into a short timing duel whose winner gets a small Breeze bonus (a duel bar pops up for both; tap it, or press F or ButtonR2). From Storm Peak, Kite Dive drops you high over the hub: dive through a ring trail (look down to tuck, look out to carve), open the kite at the right height for a Perfect, Good or Late flare (the Open kite button, Space/F or ButtonA/R2), and glide onto the target pad for Breeze and a spot on the 10-minute best-dive board; the server times the dive and judges every ring, the flare and the landing from its own samples. The paper-craft sky look coming to Kite Rush's HUD (torn-paper sails on swaying string, a bow-tail level bar) starts in the framework's [paper-craft sky kit](docs/framework.md#paper-craft-sky-kit). Its score against the strength bar is in [the scorecard](docs/scorecard.md).

## Quick start

From a clean clone, build the sample simulator game, `kite-rush`:

```sh
rokit install
tools/vendor.sh
lune run tools/factory new simulator games/kite-rush/spec.yaml
lune run tests
rojo build games/kite-rush -o build/kite-rush.rbxl
```

Open `build/kite-rush.rbxl` in Roblox Studio and press Play.
To start your own game, run `lune run tools/factory init <template> <slug>` and fill in every `TODO`.

## Docs

- [Owner's guide](docs/owner-guide.md): one game from idea to a posted clip
- [Spec fields](docs/spec.md): every field a spec takes, per template
- [Factory CLI and tools](docs/factory-cli.md): every tool and command
- [Checks](docs/checks.md): CI, the economy sim, the scorecard and bot playtests
- [Publish and back up](docs/publish.md) and [live ops](docs/liveops.md)
- [Measure and decide](docs/measure.md): the dashboard, analytics and retros
- [Promote](docs/promote.md): trailers, clips, export, the laugh judge and posting
- [Templates](docs/templates.md) and the [framework](docs/framework.md) they share
- [Architecture](docs/architecture/c4.md), [decisions](docs/decisions.md) and [receipts](docs/receipts.md)

## Develop

```sh
stylua --check . && selene packages templates tests tools
lune run tests
```

- CI runs these checks, builds every template and game with Rojo, and runs the engine tests through `tools/luau-exec`.
- `tools/ci-tools.sh` installs the pinned toolchain in CI. `lune run tools/scorecard` rewrites [the scorecard](docs/scorecard.md).
- Third-party code and its licences are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
- `tests/Readme.spec.luau` checks this README and the docs it links. See [AGENTS.md](AGENTS.md) for the working agreement before you open a PR.
