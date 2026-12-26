# Art-first worlds

A game's whole map can be generated art instead of the template's primitive world (#755). The spec names one Model asset. The server loads it once with `InsertService:LoadAsset`, parents it to Workspace as `Map`, and skips the template's world builder. Gameplay hooks onto tagged marker parts inside the map through `packages/framework/src/Markers.luau`. Templates without a map hand their own anchors to `Markers.anchors` and keep working unchanged.

## 1. Generate the world in Studio

Generate the islands, terrain pieces and props with the Studio MCP generators from our own prompts. Original art only: never name or copy another game, franchise or character. Group everything under one Model. Keep it light (under 5k parts) and StreamingEnabled-friendly.

## 2. Add marker parts

Add a small anchored Part (or an Attachment) where each piece of gameplay goes. Tag it in the Tag Editor (CollectionService):

| Tag | Required | Attribute |
| --- | --- | --- |
| `Spawn` | exactly one (a Part gets a SpawnLocation added at it) | |
| `TrainPad` | exactly one | |
| `HatchStation` | exactly one | |
| `Shop` | exactly one | |
| `ZoneSpawn` | one per spec zone | `zone`: the zone's number, 1 for the first in `zones` |
| `ZoneGate` | optional | `zone` |
| `Bounds` | optional | |

At load, marker parts become invisible, non-collidable and out of raycasts. To keep one visible (a glowing pad, say), give it the attribute `visible = true`. `Markers.validate(model, zoneCount)` lists missing, duplicate and zoneless markers; run it in the Studio command bar before uploading.

## 3. Upload and wire it up

Publish the Model as a group-owned Model asset, put its id in the spec, then regenerate with `lune run tools/factory new <template> games/<name>/spec.yaml`:

```yaml
world: { map: 123456789 }
art: { pets: { gale_moth: 123456790 } } # optional: generated pet models by collectible id
```

Ids must be at least 1000000. Pets with an id in `art.pets` (or a flat `art` id from `factory art`) are drawn from their model, preloaded in the background so equipping never waits on it (a ball shows until it is in): it is cloned, scaled with `Model:ScaleTo` to the pet's size (2 studs for the simulator), pivoted beside the owner and welded on. A pet without an id keeps its placeholder ball.

**When something is wrong:** if the map fails to load (moderation pending, not owned by the game's group) or lacks a required marker, the server warns once with the reason and builds the template's primitive world instead: a game never breaks. A pet model that fails to load falls back to its ball.
