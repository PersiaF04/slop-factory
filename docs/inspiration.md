# GitHub inspiration survey (2026-12-25)

A survey of open-source Roblox projects for ideas worth bringing into the factory (epic #16;
UI patterns feed the engagement UI kit, #295 parts 17-23). Stars and last push were read from the
GitHub API on 2026-12-25. Each licence was read from the repo's LICENSE file, not just the API label.

## Licence rules

| Licence | What we may do |
| --- | --- |
| MIT, Apache-2.0, BSD, ISC, Unlicense | Adopt as a dependency, or adapt code with attribution in [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md) |
| MPL-2.0 | Adopt unmodified as a dependency (file-level copyleft: any change to an MPL file stays MPL and is published). Patterns we rewrite from scratch need no notice |
| GPL, AGPL, no licence | **Ideas only.** Never copy code; rewrite the pattern from scratch from a description, not from the source |
| Any | Never copy art, images, icons, sounds, fonts, game names or characters |

Verdicts: **adopt** (a pinned dependency through `tools/vendor.sh`), **adapt** (write our own
version of the pattern and credit the source), **idea** (pattern only, nothing copied), **skip**.

## Repos reviewed

| Repo | Stars | Last push | Licence | What it does well | Verdict |
| --- | ---: | --- | --- | --- | --- |
| **UI libraries and kits** | | | | | |
| [dphfox/Fusion](https://github.com/dphfox/Fusion) | 843 | 2026-02-02 | MIT | Reactive state (`Value`, `Computed`, `Spring`, `Tween`) bound to Instances | idea: our kit stays plain Instances; borrow the `Computed` idea for derived labels |
| [centau/vide](https://github.com/centau/vide) | 379 | 2026-10-26 | MIT | Tiny fine-grained reactive UI, sources and effects, no virtual tree | idea (same as Fusion) |
| [jsdotlua/react-lua](https://github.com/jsdotlua/react-lua) | 590 | 2025-05-23 | MIT | React 17 for Luau, used by Roblox's own UI | skip: too heavy for 12 small templates |
| [SirMallard/Iris](https://github.com/SirMallard/Iris) | 377 | 2026-12-12 | MIT | Immediate-mode debug UI: windows, sliders, tables, plots in a few lines | **adopt** for a DEV-only tuning overlay |
| [1ForeverHD/TopbarPlus](https://github.com/1ForeverHD/TopbarPlus) | 260 | 2026-11-20 | MPL-2.0 | Topbar icons with notice counts, dropdowns, captions, gamepad selection, follows Roblox's topbar insets | **adopt** unmodified (MPL) for menu buttons |
| [ryanlua/satchel](https://github.com/ryanlua/satchel) | 150 | 2026-12-21 | MPL-2.0 | Backpack/hotbar replacement: big slots, drag reorder, search, gamepad | idea: v1 is unmaintained (README points to a v2 successor); write our own hotbar model |
| [loneka/onyx-ui](https://github.com/loneka/onyx-ui) | 60 | 2026-02-09 | MIT | Fusion component set whose theme derives every size from a few base values | adapt the base-unit theming idea into `Style` |
| [BrookenRecord/flow](https://github.com/BrookenRecord/flow) | 57 | 2026-12-24 | MIT | CSS flex, block and grid layout in pure Luau, checked against Chrome | idea: UIGridLayout covers our index grids today |
| [flipbook-labs/flipbook](https://github.com/flipbook-labs/flipbook) | 131 | 2026-12-24 | MIT | Storybook plugin: preview a UI component in every state inside Studio | **adopt** as a dev plugin; add story files for kit modules |
| [TemporaryLooker22/Stud-UI-Clean-Roblox](https://github.com/TemporaryLooker22/Stud-UI-Clean-Roblox) | 155 | 2026-10-19 | MIT | Agent skill and Luau kit for chunky simulator UI | **skip**: by its own README it rebuilds one shipped game's look and ships 1022 icon asset ids; that breaks our original-look rule |
| [Footagesus/WindUI](https://github.com/Footagesus/WindUI) | 411 | 2026-10-07 | MIT | UI library for exploit script hubs | skip: exploit tooling |
| **Animation, tween, spring** | | | | | |
| [fraktality/spr](https://github.com/fraktality/spr) | 152 | 2024-07-31 | MIT | Analytical spring solver tuned by damping ratio and frequency; never blows up | **adapt** into a pure `Spring` module |
| [littensy/ripple](https://github.com/littensy/ripple) | 148 | 2026-07-18 | MIT | react-spring-style motion: named spring configs, tweens, many datatypes | adapt its named-preset idea into `Style` motion presets |
| [Reselim/Flipper](https://github.com/Reselim/Flipper) | 145 | 2021-11-25 | MIT | Motor and goal objects for springs | skip: unmaintained; spr's solver is better |
| [ffrostfall/crunchyroll](https://github.com/ffrostfall/crunchyroll) | 101 | 2025-12-13 | MIT | Solves rig poses from animation tracks without an Animator | idea: still poses for viewport cards in reveal and index screens |
| **State and data** | | | | | |
| [MadStudioRoblox/ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) | 386 | 2025-07-31 | Apache-2.0 | Session-locked periodic saves | already adopted (`tools/vendor.sh`, 1.0.3) |
| [paradoxum-games/lyra](https://github.com/paradoxum-games/lyra) | 164 | 2026-03-25 | MIT | Session locking plus multi-player transactions, migrations, sharding | adapt its transaction pattern for trades |
| [littensy/charm](https://github.com/littensy/charm) | 283 | 2026-11-27 | MIT | Atomic state with server-to-client sync | idea: revisit if client HUD state grows |
| [cxmeel/sift](https://github.com/cxmeel/sift) | 96 | 2026-12-08 | MIT | Immutable table helpers | skip: not needed |
| **Networking** | | | | | |
| [red-blox/zap](https://github.com/red-blox/zap) | 194 | 2026-06-23 | MIT | IDL compiler: one schema file, typed buffer-packed remotes both ends | idea: declare remote argument types once |
| [1Axen/blink](https://github.com/1Axen/blink) | 213 | 2026-12-11 | MIT | Same idea as Zap, with validation built into the generated code | idea (with Zap) |
| [ffrostfall/ByteNet](https://github.com/ffrostfall/ByteNet) | 192 | 2025-08-01 | MIT | Runtime-defined packets serialised into buffers | skip: our remotes are low-rate; validation matters more than bytes |
| [Data-Oriented-House/Squash](https://github.com/Data-Oriented-House/Squash) | 69 | 2026-01-04 | MIT | Compact SerDes for Roblox types | skip for now |
| **ECS** | | | | | |
| [Ukendio/jecs](https://github.com/Ukendio/jecs) | 492 | 2026-12-04 | MIT | Fast archetype ECS with relationships | idea: only if defense crowds outgrow plain tables |
| [centau/ecr](https://github.com/centau/ecr) | 62 | 2026-09-03 | MIT | Sparse-set ECS | skip |
| [evaera/matter](https://github.com/evaera/matter) | 142 | 2024-07-16 | MIT | ECS with a debugger; archived | skip |
| **Utility** | | | | | |
| [Sleitnick/RbxUtil](https://github.com/Sleitnick/RbxUtil) | 489 | 2026-12-18 | MIT | Trove, Signal, Comm, Timer, TableUtil | adapt Trove into a cleanup bag |
| [howmanysmall/Janitor](https://github.com/howmanysmall/Janitor) | 158 | 2026-07-28 | MIT | Same job as Trove, keyed cleanup | idea (merged with Trove) |
| [evaera/roblox-lua-promise](https://github.com/evaera/roblox-lua-promise) | 363 | 2024-08-06 | MIT | Promises with cancellation | skip: our async paths are few and plain |
| [stravant/goodsignal](https://github.com/stravant/goodsignal) | 75 | 2025-08-28 | MIT | Pure-Luau Signal matching RBXScriptSignal | skip: callbacks suffice |
| [LDGerrits/QuickZone](https://github.com/LDGerrits/QuickZone) | 70 | 2026-12-06 | MIT | Physics-free zones with a per-frame time budget | adapt: replace `.Touched` pads |
| [Quenty/NevermoreEngine](https://github.com/Quenty/NevermoreEngine) | 655 | 2026-12-17 | MIT | Hundreds of game modules | idea: too big to adopt; a reference |
| [evaera/Cmdr](https://github.com/evaera/Cmdr) | 569 | 2026-11-26 | MIT | Typed admin command console | skip for now: Iris overlay covers DEV tuning |
| **Testing and tooling** | | | | | |
| [jsdotlua/jest-lua](https://github.com/jsdotlua/jest-lua) | n/a | n/a | MIT | Jest for Luau | already adopted (3.10.0) |
| [Roblox/testez](https://github.com/Roblox/testez) | 212 | 2024-03-05 | Apache-2.0 | BDD tests; archived | skip: superseded by Jest |
| [rojo-rbx/rojo](https://github.com/rojo-rbx/rojo) | 2015 | 2026-12-19 | MPL-2.0 | Filesystem sync | already our build tool |
| [UpliftGames/wally](https://github.com/UpliftGames/wally) | 538 | 2026-10-12 | MPL-2.0 | Package manager | skip: `tools/vendor.sh` pins with checksums |
| [pesde-pkg/pesde](https://github.com/pesde-pkg/pesde) | 142 | 2026-12-25 | MIT | Package manager for many Luau runtimes | skip (same reason) |
| **Games and kits in our genres** | | | | | |
| [littensy/slither](https://github.com/littensy/slither) | 201 | 2026-03-01 | MIT | A whole casual game with calm menus and springy transitions | idea: menu motion and palette discipline (not its palette or art) |
| [frrazer/roblox-game-boilerplate](https://github.com/frrazer/roblox-game-boilerplate) | 143 | 2026-12-22 | Unlicense | Agent-ready Rojo boilerplate | skip: we already have this; its vendored parts keep their own licences |
| [luaupawed/roblox-movement-system](https://github.com/luaupawed/roblox-movement-system) | 54 | 2026-12-16 | MIT | Sprint/stamina state machine with named speed multipliers | adapt named multipliers and stamina |
| [0jewell/td-kit](https://github.com/0jewell/td-kit) | 4 | 2025-12-06 | MIT | Tower defense paths and range checks | skip: our defense `Rules` already targets first, strongest and closest |
| [NatroTeam/NatroMacro](https://github.com/NatroTeam/NatroMacro) | 2524 | 2026-04-27 | GPL-3.0 | Macro for a commercial game | skip: automation for someone else's game |

Not reviewed in depth: the many "2026" repos with near-identical star counts (about 70) and
SEO-style descriptions, script hubs, executors, game copiers and asset dumpers. Open-source full
games in our genres (simulator, tycoon, obby, tower defense, RNG) with a real licence barely exist on
GitHub: most are unlicensed uploads or cheats, so genre ideas keep coming from `docs/benchmarks/`.

## UI patterns for the engagement kit (#295 parts 17-23)

Patterns only. Colours, fonts and shapes come from our `Style` presets; timings below are our
starting values, to tune in playtests.

- **Motion (all parts):** move from fixed TweenInfo to springs set by damping ratio and frequency
  (spr). Name presets per moment the way ripple names configs: `pop` (damping 0.5, 4 Hz, overshoot
  on number pops), `panel` (0.8, 3 Hz, menu open and close), `bar` (1.0, 2 Hz, no overshoot for
  progress fills), `toast` (0.75, 2.5 Hz, slide in). Reduced motion snaps to the target, as
  `Accessibility.tween` does today.
- **17 Goal rail:** fill bars with the critically damped `bar` spring so progress never jumps; on
  completion a single `pop` on the row, then the next goal slides in with `panel`.
- **18 Reward layer:** the rolling counter becomes a spring towards the new total (a burst of coins
  keeps retargeting instead of queueing tweens). Reveal cards scale from 0.6 with `pop`; rarer
  ranks wait longer before the flip (already in `RewardFx.revealSeconds`). Pet portraits on cards
  can use posed still frames (crunchyroll's idea) instead of a live Animator per viewport.
- **19 Attention cues:** TopbarPlus "notices": a numbered badge on a topbar icon that clears when the
  menu opens. Our `Cues` state decides the count; the icon only shows it. Keep the 3-visible cap.
- **20 Session hooks:** the streak calendar and event banner open from a topbar icon with a caption
  ("Daily reward ready") rather than covering the screen on every join after the first.
- **21 Index, shop and profile:** Satchel-style grid slots (big square cells, owned vs silhouette,
  a count chip in the corner, search on desktop only). Shop pages as tabs with a featured card
  first; onyx-ui's idea that padding, corner radius and stroke all derive from one base unit keeps
  every screen consistent when `Layout.scale` changes.
- **Mobile and console:** a hotbar of at most 6 touch slots of 64 px or more along the bottom safe
  area, number keys on desktop and bumpers to cycle on gamepad (Satchel). Topbar icons are already
  gamepad-selectable in TopbarPlus.
- **Notifications:** one stack, top centre, at most 3, newest on top, 3 s each, slide with
  `toast`; other players' rare pulls go to the same stack (social proof), never a modal.
- **Tooling:** a flipbook story per kit module (each state: empty, nearly done, complete, reduced
  motion) so a reviewer can see the UI without a playtest; an Iris overlay in DEV places only, for
  live economy numbers.

## Follow-up issues

Filed with the `overnight` label and listed under "GitHub inspiration (2026-12-25)" in epic #16.
