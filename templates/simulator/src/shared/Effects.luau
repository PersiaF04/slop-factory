--!strict
-- Effects: Auto / Full / Lite (#1146, change 15 of #1131): which effects level the client runs,
-- from the player's saved choice (Accessibility's `effects`, validated by the server) and the
-- device's Roblox graphics setting. Pure, so a Lune spec checks it; the client feeds the result
-- to Motion.setLite, the one gate every tween and FxPool burst goes through.
--
--   local lite = Effects.lite(settings.effects, UserGameSettings.SavedQualityLevel.Name)
--   motion.setLite(lite)
--   button.Text = Effects.label(settings.effects, lite)

local Effects = {}

-- The order a tap cycles through, from the default.
Effects.MODES = table.freeze({ "auto", "full", "lite" })

-- Explicit graphics levels below this run Lite on Auto. "Automatic" (most phones, and the
-- default) leans Lite too: game scripts can't read the live level, so assume the low end.
Effects.FULL_FROM = 5

Effects.STRINGS = table.freeze({
	effects = "Effects",
	auto = "Auto",
	full = "Full",
	lite = "Lite",
})

-- The saved choice, or "auto" for anything else (an older save, a bad value).
function Effects.mode(saved: any): string
	return if table.find(Effects.MODES, saved) then saved else "auto"
end

-- True when Lite should run. `quality` is SavedQualityLevel's Enum name: "Automatic" or
-- "QualityLevel1".."QualityLevel10".
function Effects.lite(saved: any, quality: string?): boolean
	local mode = Effects.mode(saved)
	if mode ~= "auto" then
		return mode == "lite"
	end
	local level = tonumber(string.match(quality or "", "^QualityLevel(%d+)$"))
	return level == nil or level < Effects.FULL_FROM
end

-- What Full may spend on the world's ambient effects, by graphics level (#1569). `rate`
-- scales every WorldFx emitter's authored Rate; `lights` is how many tagged lights stay on,
-- nearest the camera first. Lite spends nothing (WorldFx turns all of them off). A player
-- who forces Full on Automatic or a low level gets the LOW tier: their choice, the phone's
-- budget. The numbers are pinned in tests/Effects.spec.luau.
Effects.BUDGET = table.freeze({
	low = table.freeze({ rate = 0.5, lights = 6 }), -- Automatic, levels 1-4
	mid = table.freeze({ rate = 0.75, lights = 12 }), -- levels 5-7
	high = table.freeze({ rate = 1, lights = 24 }), -- levels 8-10
})
Effects.HIGH_FROM = 8

-- The BUDGET tier for SavedQualityLevel's Enum name.
function Effects.budget(quality: string?): { rate: number, lights: number }
	local level = tonumber(string.match(quality or "", "^QualityLevel(%d+)$"))
	if level == nil or level < Effects.FULL_FROM then
		return Effects.BUDGET.low
	end
	return if level < Effects.HIGH_FROM then Effects.BUDGET.mid else Effects.BUDGET.high
end

-- The value a tap sends next.
function Effects.next(saved: any): string
	local i = table.find(Effects.MODES, Effects.mode(saved)) :: number
	return Effects.MODES[i % #Effects.MODES + 1]
end

-- "Effects: Full", or "Effects: Auto (Lite)" so Auto says what it picked.
function Effects.label(saved: any, lite: boolean, strings: typeof(Effects.STRINGS)?): string
	local s = strings or Effects.STRINGS
	local mode = Effects.mode(saved)
	local text = `{s.effects}: {(s :: any)[mode]}`
	if mode == "auto" then
		text ..= ` ({if lite then s.lite else s.full})`
	end
	return text
end

return table.freeze(Effects)
