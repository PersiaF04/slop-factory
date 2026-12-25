--!strict
-- Wraps a RemoteEvent handler with a rate limit and argument checks:
--   remote.OnServerEvent:Connect(Remote.guard({ ... }))
-- The handler only runs for well-formed, in-budget calls.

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
