--!strict
-- WelcomeHold (#1187, part of #1175): the welcome-back card's server side. The away pay is
-- HELD on join (Hooks "welcome": amount, seconds, x2 with the pass that doubles Breeze) and
-- paid once, as the server's own number under "Offline": on a WelcomeClaim intent, after
-- WelcomeBack.AUTO_CLAIM s or on leave. While held, data.lastSeen keeps the old time.
local WelcomeHold = {}

export type Deps = {
	rules: any, -- ReplicatedStorage.Simulator.WelcomeBack
	config: any, -- the game Config (its passes, its train currency)
	offline: any, -- Rules.OFFLINE: the away time's cap and minimum
	hooks: any, -- the Hooks RemoteEvent
	remote: (name: string, schema: { any }, handler: (Player, any, ...any) -> ()) -> (),
	data: (Player) -> any, -- saves.get
	economy: any,
	owns: (Player, number) -> boolean, -- the cached pass lookup
	analytics: any,
	quest: (Player, any, string, number) -> (), -- questProgress: the pay counts as "earn"
	delay: (number, () -> ()) -> (), -- task.delay
}

function WelcomeHold.start(deps: Deps)
	local W, currency = deps.rules, deps.config.train.currency
	local passId = W.doublePass(deps.config)
	local holds: { [Player]: any } = {}
	local function pay(player: Player, data: any, how: string)
		local held = holds[player]
		holds[player] = nil
		if not (held and data) then
			return
		end
		local amount = W.payout(held, passId ~= nil and deps.owns(player, passId :: number))
		data.lastSeen = os.time()
		local delta = { currency = currency, amount = amount, reason = "Offline" }
		if not deps.economy:apply(player, data, delta) then
			return
		end
		deps.quest(player, data, "earn", amount)
		local balance = deps.economy:balance(data, currency)
		deps.analytics.economy(player, "Source", currency, amount, balance, "Gameplay", "Offline")
		if how == "claim" then
			deps.analytics.custom(player, "WelcomeClaimed", amount // held.amount)
		else
			deps.analytics.custom(player, "WelcomeAutoPaid", 1)
		end
		deps.hooks:FireClient(player, "welcomePaid", amount)
	end
	local self = {}
	-- Hold `amount` for the card; false (nothing held) when there is nothing to pay.
	function self.join(player: Player, data: any, amount: number, now: number): boolean
		local seconds = W.awaySeconds(data.lastSeen, now, deps.offline)
		local double = passId ~= nil and deps.owns(player, passId :: number)
		local held = W.hold(amount, seconds, double, now)
		if not held then
			return false
		end
		holds[player] = held
		deps.hooks:FireClient(player, "welcome", amount, seconds, double)
		deps.analytics.custom(player, "WelcomeShown", seconds // 60)
		deps.delay(W.AUTO_CLAIM, function()
			if holds[player] == held then
				pay(player, deps.data(player), "auto")
			end
		end)
		return true
	end
	function self.held(player: Player): boolean
		return holds[player] ~= nil
	end
	function self.leave(player: Player)
		pay(player, deps.data(player), "leave")
	end
	deps.remote("WelcomeClaim", {}, function(player, data)
		pay(player, data, "claim")
	end)
	return self
end

return table.freeze(WelcomeHold)
