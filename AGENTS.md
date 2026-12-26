# Working agreement

Applies to every human and agent working in this repo.

## How we work

- **The requested approach is binding.** If an issue names a tool, layout or design, use it. Disagree in the PR, don't silently swap.
- **KISS.** The simplest thing that meets the acceptance criteria. No speculative abstractions.
- **Tests with every change.** New behaviour ships with a Lune spec in `tests/`. Never weaken lint, types or tests to get green.
- **Honest validation.** Say what you ran and what you didn't. Never claim green you have not seen.
- **Conventional Commits** (`feat(framework): ...`, `fix: ...`, `chore: ...`, `ci: ...`, `docs: ...`).
- **Small PRs.** 50-150 changed lines, never over 200 including tests. Bigger work is a stacked series; each part green on its own. Generated outputs the specs regenerate and golden-test (`games/*/Config.luau`, `Localization.csv`, `art.prompts.json`, `default.project.json`) and lockfiles do not count toward the cap. PR bodies start `Closes #N` (stack: `Part k/n of #N`).
- **Docs move with code.** A new box or arrow updates `docs/architecture/` and the README in the same PR.

## Content rules

- Original games only. Genres and mechanics are fine; never a specific game's name, characters, art, sounds or look.
- `THIRD_PARTY_NOTICES.md` stays true (`tests/ThirdPartyNotices.spec.luau`): every package `tools/vendor.sh` vendors has a Dependencies row with the same name and version, every file crediting `Adapted from <url>` in its header has an Adapted row, and licences are limited to MIT, Apache-2.0, BSD, ISC, MPL-2.0 or Unlicense (GPL sources are ideas only).
- R15 avatars by default. Robux-only monetization.
- Player-facing text comes from the spec (its `name` fields feed `Localization.csv`) or a string table, never a `Text = "..."` literal in a client: `tests/HardcodedUi.spec.luau` fails on new ones.
- No secrets in the repo. The Open Cloud key is the `ROBLOX_OPEN_CLOUD_KEY` CI secret.

## Server authority

The server owns currency, inventory and purchases. Clients send intents, never results. Developer product receipts are granted exactly once (see #3).

## Devices

Every game plays on phones, tablets, desktop and console from the first build; most players are on phones.

- Read the device from `packages/framework/src/device/Device` (touch, gamepad, small screen, low end, layout preset); never sniff UserInputService in a template.
- Bind every action through `device/Actions`: a keyboard or mouse input, a gamepad input and a touch button. No keyboard-only or hover-only interactions.
- Size UI with Scale, `UIScale` from `device/Layout.scale`, and keep it inside `Layout.safeArea`. Touch targets at least 44x44, text never below 14 on phones (`UITextSizeConstraint`).
- Keep templates within the part budget, StreamingEnabled on, effects that drop on low frame rates, no per-frame RemoteEvents.
- `lune run tests` enforces the static rules (`tests/device/Rules.luau`). `-- device-check: ignore` needs a reason in the same comment.
- Every template runs `Onboarding` on its server (steps from its Config, a guaranteed first reward, a skip for returning saves) and mounts `OnboardingHint` on its client; add it to `WIRED` in `tests/Onboarding.spec.luau`.
- A template PR that adds or changes UI includes Studio Device Emulator screenshots for an iPhone-size phone, an iPad-size tablet, a 1080p desktop and a console (10-foot) view, plus a gamepad pass.

## Layout

| Path | What |
| --- | --- |
| `packages/framework/` | Shared Luau framework (saves, economy, monetization, ...) |
| `templates/` | Genre templates built on the framework |
| `games/` | One folder per game: `spec.yaml` plus generated `Config.luau` and `default.project.json` (golden-tested) |
| `tools/factory/` | Lune CLI: `spec.yaml` -> game project |
| `vendor/` | Third-party Luau fetched by `tools/vendor.sh` (not committed) |
| `tests/` | Lune specs, run with `lune run tests` |
| `docs/` | Decisions and architecture model |

## Local checks

```sh
rokit install
tools/vendor.sh   # pinned third-party Luau (ProfileStore, Jest Roblox via npm + darklua, TopbarPlus by tag) into vendor/
stylua --check . && selene packages templates tests tools
rojo build -o build/slop-factory.rbxl
rojo build templates/simulator -o build/simulator.rbxl   # likewise for each template
lune run tests
```
