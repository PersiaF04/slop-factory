--!strict
-- Wraps a RemoteEvent handler with a rate limit and argument checks:
--   remote.OnServerEvent:Connect(Remote.guard({ ... }))
-- The handler only runs for well-formed, in-budget calls. `checks` comes from Remote.schema
-- (a compact declaration) or a hand-written list of Validate checks.

local RateLimit = require("./RateLimit")
local Validate = require("./Validate")

export type Options = {
	checks: { Validate.Check },
	limiter: RateLimit.RateLimit,
	handler: (player: any, ...any) -> (),
	onReject: ((player: any, reason: string) -> ())?,
}

local Remote = {}

-- Set by Errors.start: handler errors are caught and reported (with a traceback) instead of
-- ending the call silently, so every guarded remote is a wrapped remote.
Remote.onError = nil :: ((message: string, trace: string) -> ())?

local function bounds(decl: string, args: string): (number, number)
	local lo, hi = string.match(args, "^%s*(%-?[%d%.]+)%s*,%s*(%-?[%d%.]+)%s*$")
	local min, max = tonumber(lo), tonumber(hi)
	if not min or not max or min > max then
		error(`Remote.schema: bad bounds in "{decl}"`, 4)
	end
	return min :: number, max :: number
end

-- One declaration without its "?": the Validate check it stands for.
local function parse(decl: string, body: string): Validate.Check
	if body == "boolean" then
		return Validate.boolean()
	end
	local kind, args = string.match(body, "^(%a+)%((.*)%)$")
	if kind == "enum" and args then
		local options = string.split(args, "|")
		for _, option in options do
			if option == "" then
				error(`Remote.schema: empty option in "{decl}"`, 3)
			end
		end
		return Validate.oneOf(options)
	elseif kind == "integer" and args then
		return Validate.integer(bounds(decl, args))
	elseif kind == "number" and args then
		return Validate.number(bounds(decl, args))
	elseif kind == "string" and args then
		local min, max = bounds(decl, args)
		return function(value)
			return type(value) == "string"
				and #value >= min
				and #value <= max
				and utf8.len(value) ~= nil
		end
	end
	error(`Remote.schema: unknown type "{decl}"`, 3)
end

-- Builds a remote's checks from one declaration per argument (#582; declaring a remote's
-- types once is an idea from red-blox/zap and 1Axen/blink, both MIT; no code taken):
-- "string(min,max)" (length in bytes, valid UTF-8), "integer(min,max)", "number(min,max)"
-- (finite only), "boolean", "enum(a|b|c)", each with a trailing "?" when it may be nil.
-- A Check function passes through as-is. Extra arguments are rejected (Validate.args).
-- A malformed declaration errors here, when the server loads, never per call.
function Remote.schema(decls: { any }): { Validate.Check }
	local checks: { Validate.Check } = {}
	for _, decl in decls do
		if type(decl) == "function" then
			table.insert(checks, decl)
			continue
		end
		local body, optional = string.match(tostring(decl), "^(.-)(%??)$")
		local check = parse(tostring(decl), body or "")
		if optional == "?" then
			table.insert(checks, function(value)
				return value == nil or check(value)
			end)
		else
			table.insert(checks, check)
		end
	end
	return checks
end

-- Wires `limiter:forget` to Players.PlayerRemoving so a leaving player's bucket is freed
-- instead of the table growing for the server's lifetime (#2107 findings). `players` is
-- injected in specs; nil means the Players service when there is a game (Roblox), else
-- nothing to connect to (Lune).
function Remote.forgetOnLeave(limiter: RateLimit.RateLimit, players: any?)
	local service = players or ((game :: any) and (game :: any):GetService("Players"))
	if service then
		service.PlayerRemoving:Connect(function(player: any)
			limiter:forget(player.UserId)
		end)
	end
end

function Remote.guard(options: Options): (player: any, ...any) -> ()
	local function reject(player: any, reason: string)
		if options.onReject then
			options.onReject(player, reason)
		end
	end

	return function(player: any, ...: any)
		if not options.limiter:allow(player.UserId) then
			return reject(player, "rate limited")
		end
		local ok, reason = Validate.args(options.checks, ...)
		if not ok then
			return reject(player, reason :: string)
		end
		local report = Remote.onError
		if report then
			local args = table.pack(...)
			xpcall(function()
				options.handler(player, table.unpack(args, 1, args.n))
			end, function(message)
				report(tostring(message), debug.traceback(nil, 2))
			end)
		else
			options.handler(player, ...)
		end
	end
end

return Remote
