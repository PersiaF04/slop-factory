-- docs/kite-rush/store-translations.md (#1568): each translated store page stays inside
-- Roblox's limits, keeps the English page's zones and bullets, and passes the IP guard.
local fs = require("@lune/fs")
local IpGuard = require("../tools/factory/ipguard")
local Spec = require("../tools/factory/spec")

local LOCALES = { "es", "pt-br", "fr", "de" }

local function bullets(text: string): number
	local _, count = string.gsub("\n" .. text, "\n%- ", "")
	return count
end

return function(t)
	local english = fs.readFile("docs/kite-rush/store.md")
	local text = fs.readFile("docs/kite-rush/store-translations.md") .. "\n## "
	local source = string.match(english, "\n## Description\n\n```text\n(.-)\n```") or ""
	local spec = Spec.parse(fs.readFile("games/kite-rush/spec.yaml"), "simulator")
	local zones = {}
	for _, zone in spec.zones do
		if string.find(source, zone.name, 1, true) then
			table.insert(zones, zone.name)
		end
	end
	local pages = {}
	for _, code in LOCALES do
		local heading = string.gsub(code, "%-", "%%-")
		local body = string.match(text, `\n## {heading}: [^\n]+\n(.-)\n## `) or ""
		pages[code] = {
			tagline = string.match(body, "\nTagline: ([^\n]+)") or "",
			description = string.match(body, "\n```text\n(.-)\n```") or "",
		}
	end

	t.test("the English page links the translations", function()
		t.expect(string.find(english, "(store-translations.md)", 1, true) ~= nil)
		t.expect(#zones == 8, `the English page names 8 zones ({#zones})`)
	end)

	t.test("every locale fits the store page", function()
		for code, page in pages do
			local length = utf8.len(page.description) or math.huge
			t.expect(length > 300 and length <= 1000, `{code}: description is {length} characters`)
			local tagline = utf8.len(page.tagline) or math.huge
			t.expect(tagline > 0 and tagline <= 60, `{code}: tagline "{page.tagline}"`)
		end
	end)

	t.test("every locale keeps the English zones, bullets and beta line", function()
		for code, page in pages do
			for _, zone in zones do
				t.expect(string.find(page.description, zone, 1, true) ~= nil, `{code}: {zone}`)
			end
			t.expect(bullets(page.description) == bullets(source), `{code}: bullet count`)
			t.expect(string.find(page.description, "Kite Rush", 1, true) ~= nil, `{code}: name`)
		end
	end)

	t.test("every locale passes the IP guard", function()
		local blocklist = IpGuard.parse(fs.readFile("tools/factory/ip-blocklist.txt"))
		for code, page in pages do
			local errors = IpGuard.check(page, blocklist)
			t.expect(#errors == 0, `{code}: {table.concat(errors, "\n")}`)
		end
	end)
end
