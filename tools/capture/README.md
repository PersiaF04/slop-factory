# tools/capture: Studio captures for a PR

Runs on the Windows laptop with Roblox Studio. One command builds a PR's Kite Rush place, opens it in its own Studio window, drives Studio through its built-in MCP server, and posts the screenshots on the PR (#1756: every visual PR is captured in Studio before merge).

```powershell
cd C:\path\to\slop-factory          # the laptop's main checkout, up to date
npm install --prefix tools/capture --no-package-lock   # once, and after package.json changes
node tools/capture 1957             # every scenario
node tools/capture 1957 --scenario mg-race --scenario atlas-map --no-post
```

Options: `--scenario <name>` (repeat; default all), `--vendor <dir>` (or `CAPTURE_VENDOR`; default `vendor\` of the checkout), `--repo owner/name` (default `PersiaF04/slop-factory`), `--no-post` (write files only), `--keep` (keep the worktree). Exit code 0 when every shot passes, 1 when any fails, 2 when the capture could not run.

## What it does

1. **Build** (`build.mjs`): takes `%TEMP%\slop-capture\capture.lock` (one capture at a time; a stale lock from a dead process is taken over), fetches `refs/pull/<n>/head`, makes a fresh worktree `%TEMP%\slop-capture\pr-<n>` with `core.autocrlf=false`, copies `vendor\` in if missing, runs `lune run tools/factory new simulator games/kite-rush/spec.yaml` and `rojo build games/kite-rush/default.project.json -o %TEMP%\slop-capture\pr-<n>.rbxl`.
2. **Studio**: starts the exe named in `%TEMP%\studio-exe.txt` on that file, maximised. When done it stops only Studio processes whose command line contains that `.rbxl` path. Other Studio windows are never touched.
3. **MCP** (`mcp.mjs`): starts `cmd.exe /c %LOCALAPPDATA%\Roblox\mcp.bat` as an MCP stdio server (official SDK client), reads `tools/list`, and fits each call to the schema it reports (argument names and enum spellings come from the schema, not from this code). `list_roblox_studios` is polled until a studio's entry names `pr-<n>.rbxl`, and that id is sent on every call that takes one. Tools used: `start_stop_play`, `execute_luau` (Client/Server/Edit), `screen_capture`, `get_console_output`.
4. **Scenarios** (`run.mjs`): Play on, wait for a character, then per scenario: setup snippets, one shot per device (device switch, optional camera, wait, capture), assertions, and the console lines it added. Play off at the end.
5. **Output**: `captures\pr-<n>\` gets `<scenario>-<device>.png`, `sheet.png` (contact sheet, a row per scenario, framed green or red) and `console-errors.txt`. Those files become one parentless commit force-pushed to the `captures/pr-<n>` branch. A PR comment then shows a table (scenario, device, pass/fail, errors) and the sheet, linked by raw URL at that commit. It needs `git push` and `gh api` working on the laptop, and no other secrets.

## Scenarios

`scenarios/*.json`, one per scenario (the file name is its name):

```json
{
	"title": "Kite Race entry",
	"wait": 3,
	"setup": [{ "name": "Go race", "datamodel": "Client", "luau": "return go(\"race\")" }],
	"shots": [{ "device": "phone", "wait": 2, "camera": { "at": [0, 80, 60], "look": [0, 0, 0] } }],
	"assert": [{ "name": "server root near RacePad", "datamodel": "Server", "luau": "return near(\"RacePad\", 40)" }]
}
```

- `luau` is a string or an array of lines. It returns `ok, why`. Returning nothing counts as ok, and a thrown error counts as a fail. `scenarios/_lib.luau` is prepended to it: `waitFor(fn, timeout)`, `player()`, `root()`, `go(id)` (fires `GoMinigame` and waits for its `GoReply`), `near(name, studs)`.
- `shots` defaults to every device in `devices.json` at the scenario's `wait` (default 2 s). `camera` makes the client camera Scriptable for that shot.
- Every scenario also fails on new console error lines.
- Shipped: `hub-idle`, `mg-defence`, `mg-race`, `mg-dive`, `mg-rings`, `mg-tangle`, `mg-gust` (Starfall), `mg-obby`, `mg-raid`, `atlas-map`. Scenarios share one Play session in file order, so a Go refusal such as `closed` (a timed window) shows up as a failed setup with its reason.

`devices.json` lists the devices (`phone`: Samsung Galaxy A06 800x360, `iphone`: iPhone 17 Pro, `desktop`: HD 1080) and the Luau that switches them through `StudioDeviceSimulatorService`. **That setter is unverified.** The snippet tries several method names and says which worked. If every shot fails with `device ...: no device setter worked`, fix the snippet in `devices.json`. Nothing else needs to change.

## Why Node

The pinned Lune 0.8.9 can only spawn a process and wait for it to exit (`process.spawn`). It has no streaming stdin/stdout, and an MCP stdio client must keep both open for the whole session. Node 22 with the official MCP SDK (`@modelcontextprotocol/sdk`) and `pngjs` for the contact sheet is the smallest dependable stack. No WSL, and one Studio window per capture.

## Checks

`node --test 'tools/capture/test/*.test.mjs'` (after the npm install) covers arg parsing, scenario loading, MCP stdio framing against a fake server (`test/fake-studio.mjs`), schema fitting, the build and Studio commands, the contact sheet and the PR comment. `lune run tests` compiles every scenario snippet (`tests/CaptureScenarios.spec.luau`). Studio itself only runs on the laptop.
