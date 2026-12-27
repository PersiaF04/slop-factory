-- Player-facing UI text must come from the spec or string tables, so it can be translated (#156).
-- The baseline records the hard-coded `Text = "..."` lines each client still has. It only goes
-- down: a new hard-coded string fails, and so does a file that dropped below its baseline.
-- Templates not listed here (every new one) must have none.
local fs = require("@lune/fs")
local Localization = require("../tools/factory/localization")

local BASELINE = {
	collector = 1,
	defense = 1,
	grow = 2,
	obby = 1,
	simulator = 0,
	tame = 1,
	tycoon = 2,
}

return function(t)
	t.test("flags literal UI text but not text built from the spec", function()
		local source = table.concat({
			'b.Text = "Rebirth"',
			"status.Text = `Crops: {n}`",
			"coins.Text = `{Config.coins}: {balance}`",
			"label({ Text = item.name })",
			'box.PlaceholderText = "Search"',
			'x.Text = "42%"',
			'local name = "Plot"',
		}, "\n")
		t.expect(table.concat(Localization.hardcoded(source), ",") == "1,2,5")
	end)

	for _, template in fs.readDir("templates") do
		local client = `templates/{template}/src/client`
		if fs.isDir(client) then
			t.test(`{template}: no new hard-coded UI text`, function()
				local found = {}
				local function scan(dir: string, prefix: string)
					for _, file in fs.readDir(dir) do
						local path = `{dir}/{file}`
						if fs.isDir(path) then
							scan(path, `{prefix}{file}/`) -- client/ui/ and other folders
							continue
						end
						for _, line in Localization.hardcoded(fs.readFile(path)) do
							table.insert(found, `{prefix}{file}:{line}`)
						end
					end
				end
				scan(client, "")
				local allowed = BASELINE[template] or 0
				t.expect(
					#found <= allowed,
					`{#found} hard-coded strings (baseline {allowed}): {table.concat(found, ", ")}; use the spec or a string table`
				)
				t.expect(
					#found >= allowed,
					`down to {#found}: lower BASELINE.{template} to {#found}`
				)
			end)
		end
	end
end
