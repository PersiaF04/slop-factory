-- docs/kite-rush/store.md (#1568): the store page text Persia pastes into Creator Hub stays
-- inside Roblox's limits, names only the game's own zones and passes the IP guard.
local fs = require("@lune/fs")
local IpGuard = require("../tools/factory/ipguard")
local Spec = require("../tools/factory/spec")

local function section(text: string, heading: string): string
	local body = string.match(text, `\n## {heading}\n\n(.-)\n\n`)
		or string.match(text, `\n## {heading}\n\n(.-)\n?$`)
	return body or ""
end

return function(t)
	local text = fs.readFile("docs/kite-rush/store.md")
	local description = string.match(text, "\n## Description\n\n```text\n(.-)\n```") or ""
	local tagline, genre = section(text, "Tagline"), section(text, "Genre")

	t.test("description, tagline and genre fit the store page", function()
		local length = utf8.len(description) or math.huge
		t.expect(length > 300 and length <= 1000, `description is {length} characters`)
		t.expect(#tagline > 0 and #tagline <= 60, `tagline "{tagline}"`)
		t.expect(genre == "Simulation > Incremental Simulator", `genre "{genre}"`)
	end)

	t.test("its ladder of skies names 8 Kite Rush zones", function()
		local spec = Spec.parse(fs.readFile("games/kite-rush/spec.yaml"), "simulator")
		local zones = {}
		for _, zone in spec.zones do
			zones[zone.name] = true
		end
		local named = string.match(description, "skies: (.-)%.\n") or ""
		local count = 0
		for zone in zones do
			if string.find(named, zone, 1, true) then
				count += 1
			end
		end
		t.expect(count == 8, `names 8 zones ({count})`)
	end)

	t.test("passes the IP guard", function()
		local blocklist = IpGuard.parse(fs.readFile("tools/factory/ip-blocklist.txt"))
		local errors = IpGuard.check({ tagline = tagline, description = description }, blocklist)
		t.expect(#errors == 0, table.concat(errors, "\n"))
	end)
end
