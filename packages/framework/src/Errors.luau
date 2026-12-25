--!strict
-- Live-server error reports. Each distinct error (its signature) is sent once per window,
-- at most `perWindow` distinct errors per window are sent, and everything held back
-- (repeats and rate-limited errors) is counted and sent as one summary when the window
-- ends. Events carry the game version and place so the dashboard can rate errors per release.

export type Event = { name: string, value: number, fields: { [string]: any } }
export type Options = {
	send: (event: Event) -> (),
	clock: () -> number,
	version: string,
	place: number,
	window: number?,
	perWindow: number?,
}

local Errors = {}

-- Groups reports of the same bug: keeps the script path and line ("Script:12:") and
-- replaces every other number (ids, amounts, indexes) with "#".
function Errors.signature(message: string, trace: string?): string
	local where, rest = string.match(message, "^([^:]+:%d+:)(.*)$")
	local text = (where or "") .. string.gsub(rest or message, "%d+", "#")
	local top = trace and string.match(trace, "^[^\n]+")
	return if top then `{text} @ {top}` else text
end

function Errors.new(options: Options)
	local window = options.window or 60
	local perWindow = options.perWindow or 10
	local current, sent, held = -1, 0, 0
	local seen: { [string]: boolean } = {}
	local self = {}

	local function fields(extra: { [string]: any }): { [string]: any }
		extra.version, extra.place = options.version, options.place
		return extra
	end

	-- Sends the held-back count for the window that just ended and starts a new one.
	function self.flush()
		if held > 0 then
			options.send({ name = "ErrorsSuppressed", value = held, fields = fields({}) })
		end
		sent, held, seen = 0, 0, {}
	end

	function self.report(message: string, trace: string?)
		local bucket = math.floor(options.clock() / window)
		if bucket ~= current then
			self.flush()
			current = bucket
		end
		local signature = Errors.signature(message, trace)
		if seen[signature] or sent >= perWindow then
			held += 1
			return
		end
		seen[signature], sent = true, sent + 1
		local extra = { signature = signature, message = string.sub(message, 1, 200) }
		options.send({ name = "ScriptError", value = 1, fields = fields(extra) })
	end

	return self
end

return Errors
