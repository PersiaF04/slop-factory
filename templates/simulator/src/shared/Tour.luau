--!strict
-- Tour (#1213): the first-time onboarding flow's steps, in order: Train, the first upgrade, the
-- first egg, equipping a critter and the first paid zone. The server runs them through the
-- framework Onboarding (saved in data.tour, skippable) and the client points a paper hand at
-- each. Pure: the server passes the save, so a step done another way (an egg hatched before
-- the upgrade, a critter equipped before its step) is caught up, never asked for twice.

local Tour = {}

-- LocalizationService-ready format strings: %s is a spec name (currency, upgrade, zone).
Tour.TEXT = table.freeze({
	Train = "Tap Train to earn %s",
	Upgrade = "Buy a %s to train faster",
	HatchEgg = "Hatch an egg for your first critter",
	Equip = "Equip your critter so it trains with you",
	Zone = "Unlock %s for a bigger boost",
	nextGoal = "Unlock %s",
	skip = "Skip tour",
})

-- The `nth` zone a player pays for (default the first), or nil when the spec has fewer.
function Tour.firstZone(config: any, nth: number?): any?
	local left = nth or 1
	for _, zone in config.zones do
		if zone.cost > 0 then
			left -= 1
			if left == 0 then
				return zone
			end
		end
	end
	return nil
end

-- A running minigame suspends the tour (#1862): true while the session attribute holds a
-- non-empty id, so the hand, ring, Skip chip and hint stay down until it clears.
function Tour.paused(player: any, attr: string): boolean
	local id = player:GetAttribute(attr)
	return type(id) == "string" and id ~= ""
end

-- Onboarding's step list for this spec.
function Tour.steps(config: any): { { id: string, hint: string } }
	local T, zone = Tour.TEXT, Tour.firstZone(config)
	local steps = {
		{ id = "Train", hint = string.format(T.Train, config.train.currency) },
		{ id = "Upgrade", hint = string.format(T.Upgrade, config.upgrade.name) }, -- #888: by 45 s
		{ id = "HatchEgg", hint = T.HatchEgg },
		{ id = "Equip", hint = T.Equip },
	}
	if zone then
		table.insert(steps, { id = "Zone", hint = string.format(T.Zone, zone.name) })
	end
	return steps
end

-- After the tour: the paid zone past the one it asked for, or no goal when there is none.
function Tour.nextGoal(config: any): string?
	local zone = Tour.firstZone(config, 2)
	return zone and string.format(Tour.TEXT.nextGoal, zone.name)
end

-- The steps the save shows done already, in order; Onboarding ignores all but the current one,
-- so passing each in turn catches a flow up. `equipped` is the count of equipped critters.
function Tour.reached(config: any, data: any, equipped: number): { string }
	local ids = {}
	if (data.upgrade or 0) > 0 then -- bought before Train (a Daily claim can pay for it)
		table.insert(ids, "Upgrade")
	end
	if (data.hatched or 0) > 0 then
		table.insert(ids, "HatchEgg")
	end
	if equipped > 0 then
		table.insert(ids, "Equip")
	end
	local zone = Tour.firstZone(config)
	if zone and data.zones and data.zones[zone.id] == true then
		table.insert(ids, "Zone")
	end
	return ids
end

-- What the client's paper hand points at for a step: the control itself once its card is open,
-- else the menu button that opens the card. `open` says which cards show (shop, pets).
local CARD = table.freeze({ Upgrade = "shop", HatchEgg = "shop", Zone = "shop", Equip = "pets" })
local CONTROL = table.freeze({
	Train = "train",
	Upgrade = "upgrade",
	HatchEgg = "egg",
	Equip = "pet",
	Zone = "zone",
})
function Tour.target(step: string?, open: { [string]: boolean }): string?
	local card = step and CARD[step]
	if card and not open[card] then
		return card
	end
	return step and CONTROL[step]
end

-- Where the hand goes for a target rect {x, y, w, h} on a `height`-tall layer: under it,
-- fingertip up, or over it, pointing down, when the target sits in the lower half. When `width`
-- is passed, `x` is clamped within `[halfHand, width - halfHand]` so narrow screens never clip it.
function Tour.place(
	rect: { x: number, y: number, w: number, h: number },
	height: number,
	width: number?,
	halfHand: number?
)
	local down = rect.y + rect.h / 2 > height / 2
	local x = rect.x + rect.w / 2
	if width and width > 0 then
		local pad = math.min(halfHand or 24, width / 2)
		x = math.clamp(x, pad, width - pad)
	end
	local y = math.clamp(if down then rect.y else rect.y + rect.h, 0, height)
	return { x = x, y = y, down = down }
end

return Tour
