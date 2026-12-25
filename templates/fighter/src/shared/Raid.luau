--!strict
-- Transformation and PvE raid bosses, all on the server. Clients send "transform" and
-- "hit <technique>" intents; the server checks unlocks, pacing and its own clock, keeps the
-- boss's health, and pays every fighter who dealt damage exactly once when the boss falls.
-- Transformations use the framework's Transform, passed in once with Raid.use
-- (ReplicatedStorage.Framework.Transform in game), like the other kits.
local Rules = require("./Rules")

local Raid = {}
local Transform: any = nil

function Raid.use(module: any)
	Transform = module
end

-- The spec's avatar tiers (#208 part 8) as a Transform config; a single-form spec is one tier
-- unlocked at its total, with no charge-up.
function Raid.forms(config: any): any
	local form = config.transformation
	if form.tiers then
		return { charge = form.charge or 1, tiers = form.tiers }
	end
	local only = { id = "form", name = form.name, multiplier = form.multiplier, aura = "ember" }
	only.seconds, only.cooldown, only.unlock = form.seconds, form.cooldown, { total = form.total }
	-- No palette: the client shows the style's own aura and leaves the avatar's colours alone.
	return { charge = 0, tiers = { only } }
end

-- The save's transformation state, created on first use (older saves have none).
local function saved(data: any): any
	data.transform = data.transform or Transform.defaults()
	return data.transform
end

-- Records a milestone (a rank or raid boss id) and unlocks any tiers now earned.
function Raid.earn(config: any, data: any, milestone: string?): { string }
	local total = Rules.total(config, data)
	if milestone then
		return Transform.reach(Raid.forms(config), saved(data), milestone, total)
	end
	return Transform.refresh(Raid.forms(config), saved(data), total)
end

local function strongest(config: any, data: any): string
	local forms, best = Raid.forms(config), nil
	for _, tier in forms.tiers do
		best = if saved(data).unlocked[tier.id] then tier.id else best
	end
	return best or forms.tiers[1].id
end

-- Starts tier `id` (default: the strongest unlocked) if it is earned and off cooldown.
function Raid.transform(config: any, data: any, now: number, id: string?): (boolean, string?)
	Raid.earn(config, data, Rules.rank(config, Rules.total(config, data)).id)
	local ok, reason =
		Transform.start(Raid.forms(config), saved(data), id or strongest(config, data), now)
	if ok then
		data.transformedAt = now
	end
	return ok,
		if reason == "locked"
			then "not strong enough"
			elseif reason == "busy" then "cooling down"
			else reason
end

-- The Instant Transform product: the strongest unlocked tier (else the first) now, whatever
-- the unlocks or cooldown. Granted through Receipts, so each purchase applies once; never yields.
function Raid.force(config: any, data: any, now: number): boolean
	local transform = saved(data)
	transform.tier, transform.at = strongest(config, data), now
	data.transformedAt = now
	return true
end

-- Action product handlers for Monetization (#3). Fighter's live here, not in Rules, because
-- the transform is Raid's (Rules cannot require Raid back). Receipts runs them with the save
-- it records the purchase in, so they are pure and never yield. `now` is the server clock.
function Raid.actions(config: any, now: () -> number): { [string]: (any, any, any) -> boolean }
	return {
		transform = function(_, data)
			return Raid.force(config, data, now())
		end,
	}
end

-- Training and damage multiplier from an active transformation (1 otherwise).
function Raid.multiplier(config: any, data: any, now: number): number
	return Transform.multiplier(Raid.forms(config), saved(data), now)
end

export type State = { boss: any, health: number, damage: { [any]: number }, paid: { [any]: boolean } }

function Raid.start(boss: any): State
	return { boss = boss, health = boss.health, damage = {}, paid = {} }
end

-- One server-paced hit with an unlocked technique; returns the damage dealt.
function Raid.hit(
	config: any,
	state: State,
	data: any,
	player: any,
	id: string,
	now: number
): (number, string?)
	if state.health <= 0 then
		return 0, "already defeated"
	elseif data.hitAt and now >= data.hitAt and now - data.hitAt < config.attack.cooldown then
		return 0, "too fast"
	end
	for _, technique in Rules.techniques(config, data) do
		if technique.id == id then
			local amount =
				math.min(state.health, technique.damage * Raid.multiplier(config, data, now))
			state.health -= amount
			state.damage[player] = (state.damage[player] or 0) + amount
			data.hitAt = now
			return amount
		end
	end
	return 0, "technique locked"
end

-- Rewards still owed once the boss has fallen: one per fighter who dealt damage, marked paid
-- as they are returned, so calling it again never pays twice.
function Raid.rewards(state: State): { { player: any, amount: number } }
	local owed = {}
	if state.health > 0 then
		return owed
	end
	for player in state.damage do
		if not state.paid[player] then
			state.paid[player] = true
			table.insert(owed, { player = player, amount = state.boss.reward })
		end
	end
	return owed
end

return Raid
