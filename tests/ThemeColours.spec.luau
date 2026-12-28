-- UI colours come from Theme tokens (Theme.luau: "No hard-coded colours or sizes in
-- components"), so a palette round re-skins every panel at once. A hex literal in a UI module
-- bypasses that: #1812 and #1801 shipped cream and brown hexes that fought Persia's HUD rounds
-- (#1616, "no grey/cream"). The baseline is the literal "#rrggbb" count each UI module still
-- has (hue tables from those rounds), a ceiling: a new literal fails, and modules not listed
-- must have none. Lower a number when a file sheds its literals (a ceiling, not an exact
-- count, so parallel PRs that remove literals never fail each other).
local fs = require("@lune/fs")

local UI = "templates/simulator/src/client/ui"
local BASELINE = {
	["ActionTile.luau"] = 8,
	["ShopPanel.luau"] = 5,
	["MinigamesPanel.luau"] = 10,
	["DefenceUpgrade.luau"] = 3, -- CREAM and friends: #1812's polish takes these to tokens
	["CloseStyle.luau"] = 2,
	["Toasts.luau"] = 1,
	["ToastCard.luau"] = 1,
	["SpinReveal.luau"] = 1,
	["PaperPanel.luau"] = 1,
	["HatchStage.luau"] = 1,
	["CritterSlot.luau"] = 1,
	["CritterPlate.luau"] = 1,
	["CritterCell.luau"] = 1,
}

local function count(source: string): number
	local n = 0
	for _ in string.gmatch(source, '"#%x%x%x%x%x%x"') do
		n += 1
	end
	return n
end

return function(t)
	t.test("counts quoted hex colours only", function()
		t.expect(
			count('a = "#f6dc9a"\nb = Theme.base.kraft\nc = "#12ab" d = "#FFAA00"') == 2,
			"two literals"
		)
	end)

	t.test("UI modules take colours from Theme tokens, not hex literals", function()
		local bad = {}
		for _, file in fs.readDir(UI) do
			if string.sub(file, -5) == ".luau" then
				local n, allowed = count(fs.readFile(`{UI}/{file}`)), BASELINE[file] or 0
				if n > allowed then
					table.insert(bad, `{file}: {n} hex colours, ceiling {allowed}`)
				end
			end
		end
		t.expect(#bad == 0, "use Theme tokens:\n" .. table.concat(bad, "\n"))
	end)
end
