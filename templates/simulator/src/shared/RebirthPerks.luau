--!strict
-- The rebirth perks ladder (#976): milestone rungs from spec `rebirth.perks` (each
-- { at, perk, amount? }, applied stacked) plus a generated silly title every 50 past
-- rebirth 100. Pure maths — the server applies `forRebirths`; the Rebirth card shows `next`.

local RebirthPerks = {}

-- The cycling titles generated past 100 (#976); "Cosmic Rebirth" is the 100 rung itself.
RebirthPerks.TITLES = {
	"Breeze Lord",
	"Wind Emperor",
	"Supreme Leader of Weather",
	"The Draught Itself",
}
RebirthPerks.TITLE_AT = 100
RebirthPerks.TITLE_EVERY = 50

local function ladder(config: any): { any }
	return (config.rebirth and config.rebirth.perks or {}) :: { any }
end

-- Everything a rebirth count holds, stacked: `slots`/`spins` count their rungs, `eggLuck`
-- sums amounts, the rest are flags. `cosmic` marks the 100 rung (its zone gate is the
-- zone's own `rebirths` rule, #793).
function RebirthPerks.forRebirths(config: any, rebirths: number): any
	local held = {
		slots = 0,
		autoTrain = false,
		eggLuck = 0,
		kiteTrail = false,
		spins = 0,
		goldenBreeze = false,
		cosmic = false,
	}
	for _, rung in ladder(config) do
		if (rung.at :: number) <= rebirths then
			local perk, amount = rung.perk :: string, rung.amount or 1
			if perk == "critterSlot" then
				held.slots += amount
			elseif perk == "eggLuck" then
				held.eggLuck += amount
			elseif perk == "dailySpin" then
				held.spins += amount
			elseif perk == "autoTrain" then
				held.autoTrain = true
			elseif perk == "kiteTrail" then
				held.kiteTrail = true
			elseif perk == "goldenBreeze" then
				held.goldenBreeze = true
			elseif perk == "cosmicRebirth" then
				held.cosmic = true
			end
		end
	end
	return held
end

-- The title a count earns: spec `title` rungs below 100 are sticky — the highest earned
-- rung wins (#888) — "Cosmic Rebirth" at 100, then a cycling title every 50 (#976).
function RebirthPerks.title(config: any, rebirths: number): string?
	if rebirths == RebirthPerks.TITLE_AT then
		return "Cosmic Rebirth"
	end
	if rebirths > RebirthPerks.TITLE_AT then
		-- Sticky like the spec rungs: between milestones the last earned title shows.
		local at = RebirthPerks.TITLE_AT
			+ (rebirths - RebirthPerks.TITLE_AT)
				// RebirthPerks.TITLE_EVERY
				* RebirthPerks.TITLE_EVERY
		if at == RebirthPerks.TITLE_AT then
			return "Cosmic Rebirth"
		end
		local titles = RebirthPerks.TITLES
		return titles[((at // RebirthPerks.TITLE_EVERY - 3) % #titles) + 1]
	end
	local earned: any = nil
	for _, rung in ladder(config) do
		if
			rung.perk == "title"
			and (rung.at :: number) <= rebirths
			and (not earned or rung.at > earned.at)
		then
			earned = rung
		end
	end
	return earned and earned.name or nil
end

-- The next rung after `rebirths`: the nearest unearned milestone, or the next generated
-- title once the listed ladder is climbed. nil when the spec has no perks at all.
function RebirthPerks.next(config: any, rebirths: number): any?
	local best: any = nil
	for _, rung in ladder(config) do
		if (rung.at :: number) > rebirths and (not best or rung.at < best.at) then
			best = rung
		end
	end
	if best then
		return best
	end
	if #ladder(config) == 0 then
		return nil
	end
	local at = math.max(
		RebirthPerks.TITLE_AT + RebirthPerks.TITLE_EVERY,
		(rebirths // RebirthPerks.TITLE_EVERY + 1) * RebirthPerks.TITLE_EVERY
	)
	return { at = at, perk = "title" }
end

return RebirthPerks
