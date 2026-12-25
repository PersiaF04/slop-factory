# Owner's guide: idea to a posted clip

One walkthrough of the whole loop for a single game, `<slug>`, on template
`<template>` (see the [README](../README.md#templates) table). Every command is
copy-pasteable; `<placeholder>` parts are yours to fill. Anything that spends
money or changes a live game prints what it would do first — the owner approves
every spend and publish.

## 0. One-time setup

```sh
rokit install          # lune, stylua, selene, rojo at the pinned versions
tools/vendor.sh        # pinned third-party Luau into vendor/
```

Secrets live as CI environment secrets, never in the repo:
`ROBLOX_OPEN_CLOUD_KEY` (publish, live-ops, backups, analytics),
`ELEVENLABS_API_KEY` (voice-over and SFX in promo renders),
`ANTHROPIC_API_KEY` (the clip laugh judge) and the `YOUTUBE_*` trio (uploads).
Every tool skips or dry-runs cleanly when its key is absent.

## 1. Spec

```sh
lune run tools/factory init <template> <slug>
```

Writes `games/<slug>/spec.yaml` with a comment per field and each name to
invent marked `TODO`. Edit it: names, prices, `uniqueMechanic`, `promo` brief.

```sh
lune run tools/factory validate <template> games/<slug>/spec.yaml
```

Prints each `still a TODO: <path>` or the first schema error naming the field.

## 2. Generate

```sh
lune run tools/factory new <template> games/<slug>/spec.yaml
```

Writes `Config.luau`, `Localization.csv` and the Rojo project under
`games/<slug>/`. Then prove it locally:

```sh
lune run tests
lune run tools/sim -- games/<slug>/spec.yaml --days 7
rojo build games/<slug> -o build/<slug>.rbxl
```

`tests` prints the spec results; `sim` prints a bot's 7-day economy (purchases,
first rebirth, waits over five minutes) and exits 1 on any break; `rojo build`
writes the place file.

## 3. Playtest on each device

Open `build/<slug>.rbxl` in Roblox Studio and run Play Solo in the Device
Emulator for an iPhone-size phone, an iPad-size tablet, 1080p desktop and a
console (10-foot) view, plus a gamepad pass. Touch targets must be at least
44 pt and every action must answer through a keyboard, gamepad and touch input.

To preview the engagement kit's panels without a play session, install the
[flipbook](https://github.com/flipbook-labs/flipbook) Studio plugin (MIT,
dev tooling only — it never ships in a build). `rojo serve` the root project
and pick a story under `FrameworkStories`: every kit module renders its
empty, nearly-done, complete and reduced-motion states in one sheet.

## 4. Publish dev

Give the spec a `publish` block (universe and place ids from Creator Hub), then:

```sh
lune run tools/publish <slug> dev dry-run
```

Prints the upload it would make and any placeholder or repeated product, pass
or badge ids to replace. The real publish is CI's: merge to main for the DEV
place, tag `v*` for live.

## 5. Art

```sh
lune run tools/factory art <template> games/<slug>/spec.yaml -- --init
lune run tools/factory art <template> games/<slug>/spec.yaml
```

The first writes a starter `games/<slug>/art/art.yaml` listing every model slot
(see [docs/art.md](art.md) for the Blender export path); the second uploads
originals and writes their ids back into the spec.

## 6. Captures

Follow [docs/capture.md](capture.md): toggle `PromoCapture` in Studio, save
`moment-N.mp4` per filmed beat, keep the Output log, then:

```sh
lune run tools/trailer/timeline <output.log> <timeline.json>
```

Prints the moment timeline the render plans use.

## 7. Clips

```sh
lune run tools/trailer games/<slug>/spec.yaml build/trailer.json
lune run tools/trailer/series games/<slug>/spec.yaml build/clips
lune run tools/trailer/thumbs games/<slug>/spec.yaml <captures> build/thumbs
```

Plan a trailer, a 5-10 clip series and thumbnails — each prints its plan JSON.
Render them with the Remotion composition (`cd tools/trailer && npm install &&
npm run render -- out.mp4 --props=<plan.json>`; `npm run render:series -- <clips dir> <out dir>` renders a whole series to `<id>.mp4`, skipping up-to-date videos (`--force` re-renders); `npm run still` for thumbs).
Then judge, export and schedule:

```sh
lune run tools/trailer/judge games/<slug>/spec.yaml
lune run tools/trailer/export games/<slug>/spec.yaml
lune run tools/factory promo plan games/<slug>/spec.yaml
```

`judge` scores every clip and cuts the weakest third; `export` writes the
per-platform manifests (file, caption, hashtags, attribution code); `promo plan`
prints the posting calendar and checklist. Nothing is posted automatically:

```sh
lune run tools/trailer/post games/<slug>/spec.yaml <videos>
```

Uploads private Shorts once the laugh export's `viewer` is `approved` — a dry
run otherwise. `lune run tools/trailer/upload games/<slug>/spec.yaml build/thumbs`
sets the live place's detail-page thumbnails.

## 8. Measure and decide

```sh
lune run tools/analytics build/analytics.json
lune run tools/dashboard <export.json> build/dashboard.html [analytics.json]
```

`analytics` prints each published game's D1/D7 retention, ARPDAU, DAU and
script-error count with a scale/keep/iterate/kill/watch mark; `dashboard` renders the same
plus per-clip joins. After 7 days live:

```sh
lune run tools/factory retro <slug> -- --dry-run
lune run tools/factory/retroboard
```

`retro` writes `docs/retros/<slug>.yaml` (pulling numbers from Open Cloud when
the key exists, asking otherwise); `retroboard` regenerates the scoreboard.

## 9. Run it live

```sh
lune run tools/liveops <slug> <config.json> dry-run
lune run tools/liveops <slug> <config.json>
```

Writes a `LiveConfig` (events, boosts, streak rewards) the servers poll without
republishing; `tools/liveops/sample.json` is the shape to copy. Backups run
nightly; to roll back:

```sh
lune run tools/backup restore <slug> <snapshot.json>
```

Prints what it would overwrite; re-run with `confirm` to apply.

## 10. Next games

```sh
lune run tools/factory ideas <trends.yaml>
lune run tools/factory market
lune run tools/factory approve <draft-slug>
lune run tools/scorecard
```

`ideas` drafts spec candidates into `games/_drafts/` (ranked by market heat,
trend hooks and keep/kill history, with the budget guard's warnings); `market`
is the brief's staleness gate; `approve` re-checks a draft and generates it;
`scorecard` scores every template against the #295 strength bar.
