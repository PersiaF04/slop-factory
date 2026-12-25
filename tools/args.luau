--!strict
-- CLI flags for `lune run tools/<name> ...` (#351): lune 0.8.9 eats anything starting
-- with `--` as its own option unless a `--` separator is used, so usage lines teach the
-- bare word (`dry-run`); the `-- --dry-run` form is still honoured for muscle memory.
local Args = {}

function Args.dryRun(args: { string }): boolean
	return table.find(args, "dry-run") ~= nil or table.find(args, "--dry-run") ~= nil
end

return Args
