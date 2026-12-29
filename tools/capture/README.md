# tools/capture: Studio captures for a PR

Work in progress (#1756). `node tools/capture <pr> [--scenario name ...]` will build a PR's Kite Rush place on the Windows laptop, capture it in Roblox Studio through Studio's built-in MCP server, and post the shots on the PR. This part parses the arguments.

It is Node 22 because the pinned Lune 0.8.9 can only spawn a process and wait for it to exit (`process.spawn`). It has no streaming stdin/stdout, and an MCP stdio client needs both.

Tests: `npm install --prefix tools/capture --no-package-lock`, then `npm test --prefix tools/capture` (also a step of the `trailer` CI job).
