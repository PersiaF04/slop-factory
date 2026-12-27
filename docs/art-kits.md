# Art kits: what to generate for a game

An art kit is the set of original models that replace a template's placeholder parts. The factory lists the pieces to make, so building a kit is a factory step and not hand work. To make the models and get them into a game, see [Art: from Blender to a game](art.md). Back to the [factory CLI](factory-cli.md).

## List the pieces

```sh
lune run tools/factory art <slug>
```

This prints one piece per world anchor and writes `games/<slug>/art.prompts.json`. Each piece has:

- `anchor`: where the piece goes in the world. Anchors are the marker names from #755: `Spawn`, `TrainPad`, `HatchStation`, `Shop` and `ZoneGate:<n>`. There are also `Plaza` and `Zone:<n>` islands and one model per creature or item: `Pet:<id>`, `Collectible:<id>` or `Enemy:<id>`. A simulator also lists its store art as `Store:<key>`: the icon and the thumbnails, where `<key>` is the spec's `assets` key.
- `tool`: how to make it. A `scene` is a whole area made with a scene generator, a `mesh` is one model, `procedural` means parts built and tinted in game, and an `image` is a flat picture from an image generator.
- `prompt`: the text prompt. It is built from the spec's theme colours, game name, zone names and creature names.
- `size`: the bounding box in studs (`x, y, z`), the space the anchor fills in the world. For an `image` it is the width and height in pixels.

The file is sorted by anchor and golden-tested: `lune run tests` fails when it no longer matches a fresh run. After you change a spec or a template's list, run the command again.

## Where the lists come from

A template can describe its own pieces in `templates/<t>/art.luau` (simulator so far). Each piece there is sized to its anchor in the template's `World.luau`, and `tests/SimulatorArt.spec.luau` keeps the sizes in step. Every other template gets the default in `tools/factory/art/prompts.luau`: a spawn pad, one area per spec zone and one model per collectible and enemy. To add a template's own list, write its `art.luau` and add it to `Prompts.TEMPLATES`.

## Original only

Prompts describe things in our own words and use only the spec's names, which the spec IP guard has already checked. They never name an existing game, franchise, character or brand. `tests/ArtPrompts.spec.luau` checks every game's prompts against the IP guard list plus a list of game, studio and brand names. A prompt that matches either list fails the run.
