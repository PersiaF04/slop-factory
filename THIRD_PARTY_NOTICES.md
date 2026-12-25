# Third-party notices

Code we use or adapt from other projects, with its licence. Survey and verdicts:
[docs/inspiration.md](docs/inspiration.md).

Rules:

- **Adopt** (a dependency, unmodified): pin the version and checksum in `tools/vendor.sh`, which
  also copies the upstream licence into `vendor/` next to the code. List it under Dependencies.
- **Adapt** (our own code following someone's pattern or code): MIT, Apache-2.0, BSD, ISC, MPL-2.0
  and Unlicense only. Credit the source in a header comment of the file and list it under Adapted.
- **GPL, AGPL or no licence:** ideas only. Nothing is copied, so nothing is listed here.
- Never art, images, icons, sounds, fonts, game names or characters from any repo.

## Dependencies

| Name | Version | Licence | Copyright | Source | Licence text |
| --- | --- | --- | --- | --- | --- |
| ProfileStore | 1.0.3 | Apache-2.0 | loleris (MadStudioRoblox) | [MadStudioRoblox/ProfileStore](https://github.com/MadStudioRoblox/ProfileStore), via npm `@rbxts/profile-store` | `vendor/ProfileStore.LICENSE` |
| Jest Roblox | 3.10.0 | MIT | Copyright (c) 2017-2023 Roblox Corporation | [jsdotlua/jest-lua](https://github.com/jsdotlua/jest-lua), via npm `@jsdotlua/jest` | `vendor/Jest.LICENSE` (every package in the tree) |
| Iris | 2.5.1 | MIT | Copyright (c) 2024 Michael_48 | [SirMallard/Iris](https://github.com/SirMallard/Iris), tag `v2.5.1` | `vendor/Iris.LICENSE` (DEV places only: the template Studio projects map it, golden games never do) |
| TopbarPlus | 3.5.0 | MPL-2.0 | ForeverHD and HD Admin (bundles Janitor and GoodSignal, MIT) | [1ForeverHD/TopbarPlus](https://github.com/1ForeverHD/TopbarPlus), tag `v3.5.0` | `vendor/TopbarPlus.LICENSE` (files unmodified, `Attribute.lua` included, as its credit terms ask) |

## Adapted

| Our file | Adapted from | Licence | Copyright | What we took |
| --- | --- | --- | --- | --- |
| `packages/framework/src/Cleanup.luau` | [Sleitnick/RbxUtil](https://github.com/Sleitnick/RbxUtil) `Trove`; [howmanysmall/Janitor](https://github.com/howmanysmall/Janitor) | MIT | Copyright (c) 2026 Stephen Leitnick | The cleanup-bag shape: add connections, Instances, functions and threads, release newest-first |
| `packages/framework/src/Movement.luau` | [luaupawed/roblox-movement-system](https://github.com/luaupawed/roblox-movement-system) | MIT | Copyright (c) 2026 luaupawed | Named speed multipliers and a stamina-backed sprint state; no IK (R6-only there, R15 here) |
| `packages/framework/src/Spring.luau` | [fraktality/spr](https://github.com/fraktality/spr) | MIT | Copyright (c) 2023 Fractality | damping-ratio + frequency tuning model; closed-form step is ours |
| `packages/framework/src/Style.luau` (size tokens, `MOTION`) | [loneka/onyx-ui](https://github.com/loneka/onyx-ui); [littensy/ripple](https://github.com/littensy/ripple) | MIT | Copyright (c) 2024 Avafe; Copyright (c) 2025 littensy | onyx-ui: spacing, corner radius, stroke and text sizes all derive from one base unit. ripple: named spring configs per kind of motion. Ideas only; no code |
| `packages/framework/src/Trades.luau` (trade journal) | [paradoxum-games/lyra](https://github.com/paradoxum-games/lyra) | MIT | Copyright (c) 2024 Paradoxum Games | The idea of journalling a multi-profile transaction so a crash can be finished from the record; our own code |
| `packages/framework/src/Zones.luau` | [LDGerrits/QuickZone](https://github.com/LDGerrits/QuickZone) | MIT | Copyright (c) 2026 Loek Gerrits | Physics-free zones: box/ball containment tests and a polled enter/exit diff instead of `.Touched`; no code |
