# tools/capture: Studio captures for a PR

Work in progress (#1756). `node tools/capture <pr> [--scenario name ...]` will build a PR's Kite Rush place on the Windows laptop, capture it in Roblox Studio through Studio's built-in MCP server, and post the shots on the PR. So far it parses the arguments and loads scenarios. A scenario is data in `scenarios/*.json`: setup Luau, one shot per device from `devices.json`, and assertions. `scenarios/_lib.luau` is prepended to each snippet. Shipped: `hub-idle`, every minigame entry (`mg-defence`, `mg-race`, `mg-dive`, `mg-rings`, `mg-tangle`, `mg-gust`, `mg-obby`, `mg-raid`) and `atlas-map`. `lune run tests` compiles every snippet (`tests/CaptureScenarios.spec.luau`).

It is Node 22 because the pinned Lune 0.8.9 can only spawn a process and wait for it to exit (`process.spawn`). It has no streaming stdin/stdout, and an MCP stdio client needs both.

Tests: `npm install --prefix tools/capture --no-package-lock`, then `npm test --prefix tools/capture` (also a step of the `trailer` CI job).
