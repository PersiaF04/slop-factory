# Art: from Blender to a game

Templates show placeholder blocks until a game has its own models. This guide covers getting a game's original models from Blender into the game. For the list of pieces to make, with a prompt and a size for each, see [art kits](art-kits.md).

## 1. Start the manifest

```sh
lune run tools/factory art <template> games/<name>/spec.yaml -- --init
```

This writes `games/<name>/art/art.yaml` with one entry for each model slot in the spec (every collectible and enemy id), each naming the FBX file to export. Lune needs the `--` before `--init`. It never overwrites an existing manifest. A game with no slots (obby, tycoon and raise today) gets an empty list and keeps its placeholder blocks.

Each entry is `{ id, file, scale, colours }`:
- `file` is an `.fbx` inside `art/`.
- `scale` (above 0, up to 100) multiplies the model's size.
- `colours` is optional: the model's palette as `#rrggbb`.

## 2. Model in Blender

- **Original only.** Model every creature, item and enemy yourself (or generate it from our own prompts). Never trace, rip or "inspired-by" copy a model, character, logo or look from another game, film or anime, even renamed. Genres and mechanics are shared; art is not.
- **Size:** keep Blender's unit scale at 1.0 and model at the size you want in the game, about 1 m for 3 studs. Apply all transforms (Ctrl+A, All Transforms) before export. Fix any leftover size with `scale` in `art.yaml`, not in the export settings.
- **Triangle budget:** most players are on phones. Aim for under 2,000 triangles for a collectible and under 5,000 for an enemy or boss. Roblox refuses any single mesh over 20,000.
- **Materials:** one material per part with flat colours or a single small texture (512 px or less). Put the palette in `colours` so the style pack can tint it.
- **Characters** use the R15 rig: the Roblox R15 armature with its 15 standard parts and bone names, so the avatar animations play. Turn off Add Leaf Bones.

## 3. Export

Use File > Export > FBX with these settings:
- Selected Objects only (Mesh, plus Armature for rigged characters)
- Apply Scalings: FBX All
- Forward: -Z Forward, Up: Y Up
- Apply Unit: on
- Apply Transform: on

Save the file as `games/<name>/art/<file>.fbx`, named as in `art.yaml`.

## 4. Upload

```sh
ROBLOX_OPEN_CLOUD_KEY=... ROBLOX_CREATOR_USER_ID=... \
  lune run tools/factory art <template> games/<name>/spec.yaml
lune run tools/factory new <template> games/<name>/spec.yaml
```

The first command checks the manifest and uploads each model that has no id yet as a Roblox Model through Open Cloud. It then writes the ids into the spec's `art:` map. The second regenerates `Config.luau`. A template that reads `Config.art` through the framework `Models` loads the model and falls back to its placeholder block if loading fails. Use `ROBLOX_CREATOR_GROUP_ID` instead to upload to a group. Keep the key out of the repo.

Roblox moderates each upload, so a model can take a few minutes to load in game.
