--!strict
-- Analytics events. Builds plain records and hands them to a sink; the default sink
-- forwards them to AnalyticsService. Event names are documented in docs/analytics.md.

export type Event = { kind: string, name: string, value: number?, fields: { [string]: any }? }
export type Sink = (player: any, event: Event) -> ()

local Analytics = {}

Analytics.ONBOARDING = { "Joined", "FirstCollect", "FirstUpgrade", "FirstPurchase", "FirstRebirth" }
Analytics.CUSTOM = { "Rebirth", "Purchase", "SessionEnded", "RemoteRejected" }

local function robloxSink(player: any, event: Event)
	local service = (game :: any):GetService("AnalyticsService")
	local f: { [string]: any } = event.fields or {}
	if event.kind == "onboarding" then
		service:LogOnboardingFunnelStepEvent(player, event.value, event.name)
	elseif event.kind == "economy" then
		local flow = (Enum :: any).AnalyticsEconomyFlowType[f.flow]
		service:LogEconomyEvent(player, flow, f.currency, event.value, f.balance, event.name, f.sku)
	else
		service:LogCustomEvent(player, event.name, event.value)
	end
end

function Analytics.new(sink: Sink?, clock: (() -> number)?)
	local send = sink or robloxSink
	local now = clock or os.clock
	local stepsDone: { [any]: { [number]: boolean } } = {}
	local joinedAt: { [any]: number } = {}
	local self = {}

	-- Each onboarding step is logged at most once per player per server.
	function self.onboarding(player: any, stepName: string)
		local step = table.find(Analytics.ONBOARDING, stepName)
		assert(step, `unknown onboarding step {stepName}`)
		local done: { [number]: boolean } = stepsDone[player] or {}
		stepsDone[player] = done
		if not done[step] then
			done[step] = true
			send(player, { kind = "onboarding", name = stepName, value = step })
		end
	end

	-- flow is "Source" (earned) or "Sink" (spent); transaction e.g. "Gameplay", "Shop".
	function self.economy(
		player: any,
		flow: string,
		currency: string,
		amount: number,
		balance: number,
		transaction: string,
		sku: string?
	)
		assert(flow == "Source" or flow == "Sink", "flow must be Source or Sink")
		local fields = { flow = flow, currency = currency, balance = balance, sku = sku }
		send(player, { kind = "economy", name = transaction, value = amount, fields = fields })
	end

	function self.custom(player: any, name: string, value: number?)
		assert(table.find(Analytics.CUSTOM, name), `undocumented event {name}`)
		send(player, { kind = "custom", name = name, value = value })
	end

	function self.joined(player: any)
		joinedAt[player] = now()
		self.onboarding(player, "Joined")
	end

	-- Logs session length in seconds and forgets the player.
	function self.left(player: any)
		local started = joinedAt[player]
		if started then
			self.custom(player, "SessionEnded", now() - started)
		end
		joinedAt[player], stepsDone[player] = nil, nil
	end

	return self
end

return Analytics
