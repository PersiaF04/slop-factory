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
		options.handler(player, ...)
	end
end

return Remote
