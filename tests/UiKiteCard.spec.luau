-- Kite Locker cells (#1191): every state names itself in words on a ribbon that reads, and a
-- locked kite sits under the kraft veil.
local KiteCard = require("../templates/simulator/src/client/ui/KiteCard")
local KiteLocker = require("../templates/simulator/src/shared/KiteLocker")
local Theme = require("../templates/simulator/src/shared/Theme")

local TEXT = KiteLocker.TEXT

return function(t)
	local states = {
		{ entry = { owned = true, flying = true }, status = TEXT.flying, ribbon = "buy" },
		{ entry = { owned = true }, status = TEXT.equip, ribbon = "accent" },
		{ entry = { owned = true, outgrown = true }, status = TEXT.outgrown, ribbon = "kraft" },
		{ entry = { owned = false }, status = TEXT.locked, ribbon = "ink" },
	}
	t.test("each state has its own word and ribbon, readable at 4.5:1", function()
		for _, s in states do
			local look = KiteCard.look(Theme, Theme.base, s.entry, TEXT)
			t.expect(look.status == s.status and look.ribbon == s.ribbon, s.status)
			local fill = (Theme.base :: any)[look.ribbon]
			t.expect(Theme.contrast(look.ribbonInk, fill) >= 4.5, `{s.status} reads`)
			t.expect(look.veiled == not s.entry.owned, `{s.status} veil`)
			t.expect(look.face == (if s.entry.owned then "paper" else "kraft"), `{s.status} face`)
		end
	end)

	t.test("an event theme restyles the ribbon and keeps it readable", function()
		local tokens = Theme.event(Theme.base, "#7a3cff")
		local look = KiteCard.look(Theme, tokens, { owned = true }, TEXT)
		t.expect(Theme.contrast(look.ribbonInk, tokens.accent) >= 4.5, "event ribbon reads")
	end)
end
