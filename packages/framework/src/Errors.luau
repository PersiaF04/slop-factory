--!strict
-- Live error reports, on the server and on each client. Each distinct error (its signature)
-- is sent once per window, at most `perWindow` distinct errors per window are sent, and at
-- most `perSession` are sent over the whole session. Everything held back (repeats and
-- rate-limited errors) is counted and sent as one summary when the window ends. Events
-- carry the game version and place so the dashboard can rate errors per release.

export type Event = { name: string, value: number, fields: { [string]: any } }
export type Options = {
	send: (event: Event) -> (),
	clock: () -> number,
	version: string,
	place: number,
	window: number?,
	perWindow: number?,
	perSession: number?,
}

local RateLimit = require("./RateLimit")
local Remote = require("./Remote")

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
	local perSession = options.perSession or 50
	local current, sent, held, total = -1, 0, 0, 0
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
		if seen[signature] or sent >= perWindow or total >= perSession then
			held += 1
			return
		end
		seen[signature], sent, total = true, sent + 1, total + 1
		local extra = { signature = signature, message = string.sub(message, 1, 200) }
		options.send({ name = "ScriptError", value = 1, fields = fields(extra) })
	end

	return self
end

-- Trims to at most `bytes` without splitting a UTF-8 character (the remote schema rejects one).
local function clip(text: string, bytes: number): string
	local cut = math.min(#text, bytes)
	while cut > 0 and utf8.len(string.sub(text, 1, cut)) == nil do
		cut -= 1
	end
	return string.sub(text, 1, cut)
end

-- Live wiring: ScriptContext.Error and every guarded remote feed one reporter. AnalyticsService
-- is server-only, so a client forwards its deduped reports over `remote` (#2127 follow-up) and
-- the server logs them against the reporting player, rate-limited and deduped per window. The
-- server's own reports go against its first player (dropped while the server is empty).
-- `remote` returns the ErrorReport RemoteEvent (nil until it replicates). Services are passed
-- in for tests.
function Errors.start(live: {
	scriptContext: any,
	analytics: any,
	players: any,
	fieldKeys: { any },
	clock: () -> number,
	version: string,
	place: number,
	remote: (() -> any)?,
})
	local function log(player: any, name: string, value: number, signature: string)
		local keys = live.fieldKeys
		live.analytics:LogCustomEvent(player, name, value, {
			[keys[1]] = signature,
			[keys[2]] = live.version,
			[keys[3]] = tostring(live.place),
		})
	end
	local client = live.players.LocalPlayer ~= nil
	local reporter = Errors.new({
		clock = live.clock,
		version = live.version,
		place = live.place,
		send = function(event)
			local signature = event.fields.signature or ""
			if client then
				local remote = live.remote and live.remote()
				if remote then
					remote:FireServer(event.name, event.value, clip(signature, 300))
				end
				return
			end
			local player = live.players:GetPlayers()[1]
			if player then
				log(player, event.name, event.value, signature)
			end
		end,
	})
	live.scriptContext.Error:Connect(function(message: string, trace: string)
		reporter.report(message, trace)
	end)
	Remote.onError = reporter.report
	local inbox = not client and live.remote and live.remote()
	if inbox then
		-- A client sends at most perWindow (10) errors and one summary a minute.
		local limiter, seen, window = RateLimit.new(12, 0.2), {}, -1
		inbox.OnServerEvent:Connect(Remote.guard({
			checks = Remote.schema({
				"enum(ScriptError|ErrorsSuppressed)",
				"integer(1,10000)",
				"string(0,300)",
			}),
			limiter = limiter,
			handler = function(player: any, name: string, value: number, signature: string)
				local now = math.floor(live.clock() / 60)
				if now ~= window then
					seen, window = {}, now
				end
				local key = `{player.UserId}|{name}|{signature}`
				if not seen[key] then
					seen[key] = true
					log(player, name, value, signature)
				end
			end,
		}))
		Remote.forgetOnLeave(limiter, live.players)
	end
	return reporter
end

-- Errors.start on a live server or client, reading the services, PlaceVersion and PlaceId.
function Errors.startLive()
	local g = game :: any
	local keys = (Enum :: any).AnalyticsCustomFieldKeys
	local shared = g:GetService("ReplicatedStorage")
	if g:GetService("RunService"):IsServer() and not shared:FindFirstChild("ErrorReport") then
		local remote = Instance.new("RemoteEvent")
		remote.Name, remote.Parent = "ErrorReport", shared
	end
	return Errors.start({
		scriptContext = g:GetService("ScriptContext"),
		analytics = g:GetService("AnalyticsService"),
		players = g:GetService("Players"),
		fieldKeys = { keys.CustomField01, keys.CustomField02, keys.CustomField03 },
		clock = os.time,
		version = tostring(g.PlaceVersion),
		place = g.PlaceId,
		remote = function()
			return shared:FindFirstChild("ErrorReport")
		end,
	})
end

return Errors
