<div align="center">

# slop-factory

[![CI](https://github.com/PersiaF04/slop-factory/actions/workflows/ci.yml/badge.svg)](https://github.com/PersiaF04/slop-factory/actions/workflows/ci.yml)
![kind: product](https://img.shields.io/badge/kind-product-blue)
![Luau](https://img.shields.io/badge/language-Luau-00a2ff)
![Roblox](https://img.shields.io/badge/platform-Roblox-black)

Game factory: original Roblox simulator, tycoon, obby and collector games from specs.

</div>

## At a glance

![slop-factory overview: specs feed the factory CLI, which instantiates genre templates on the framework; CI builds and publishes to Roblox](docs/architecture/overview.svg)

Edit [`overview.excalidraw`](docs/architecture/overview.excalidraw) in Excalidraw and re-export the SVG. More detail: the [C4 views](docs/architecture/c4.md) and the [architecture model](docs/architecture/architecture.yaml).

## The idea

Most hit Roblox games share a handful of proven loops: collect, upgrade, rebirth, show off. slop-factory keeps those loops in one tested Luau framework and a few genre templates, so a new game is a short `spec.yaml` instead of a new codebase. Every game is original: genres and mechanics are shared, names, characters, art and sounds are not.

## The factory loop

1. **Spec**: the owner writes `games/<name>/spec.yaml` (genre, theme, currencies, items, prices).
2. **Generate**: `lune run tools/factory new simulator games/<name>/spec.yaml` validates the spec (errors name the field) and writes the game's `Config.luau` and Rojo project, reusing the template and framework.
3. **Check**: CI formats, lints, type-checks, tests and builds the `.rbxl` with Rojo.
4. **Publish**: CI uploads assets and publishes the place through Roblox Open Cloud.
5. **Measure**: the winners dashboard (`lune run tools/dashboard <export.json> build/dashboard.html`) shows retention, session length and Robux per DAU per game with a keep/iterate/kill hint.
6. **Publish**: CI publishes each game with Open Cloud (`lune run tools/publish <dev|live> spec.yaml place.rbxl [--dry-run]`): `main` goes to the DEV place, `v*` tags to the live place, never on pull requests. Set the `ROBLOX_OPEN_CLOUD_KEY` secret and a `publish: {universeId, devPlaceId, livePlaceId}` block in the spec; without them it skips with a notice.

## Develop

See [AGENTS.md](AGENTS.md) for the working agreement and local checks, and [docs/decisions.md](docs/decisions.md) for why things are the way they are.
