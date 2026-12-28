-- TanglePill (#1756 T3, #1827): the Duel? pill over a tapped kite invites on tap, then
-- waits with a ring draining INVITE_TTL; clear hides it.
local FakeUi = require("./FakeUi")
local TangleMatch = require("../templates/simulator/src/shared/TangleMatch")
local TanglePill = require("../templates/simulator/src/client/ui/TanglePill")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig()
	local rbx, made = FakeUi.world()
	local calls, drains = {}, {}
	local api = TanglePill.mount({
		rbx = rbx,
		theme = Theme,
		layer = {},
		phone = true,
		S = TangleMatch,
		ring = function()
			return {
				drain = function(t)
					table.insert(drains, t)
				end,
				stop = function() end,
				fill = function() end,
			}
		end,
		invite = function(id)
			table.insert(calls, id)
		end,
		at = function()
			return { x = 0.5, y = 0.4 }
		end,
	})
	return { api = api, made = made, calls = calls, drains = drains }
end

local function find(r: any, name: string): any
	for _, n in r.made do
		if n.Name == name then
			return n
		end
	end
	return nil
end

return function(t)
	t.test("the Duel? pill invites on tap, then waits with a draining ring", function()
		local r = rig()
		r.api.duel({ id = 7, name = "Sky Ace" })
		local pill = find(r, "DuelPill")
		t.expect(pill.Visible and find(r, "Text").Text == "Duel?", "the pill shows")
		pill.Activated:Fire()
		t.expect(r.calls[1] == 7, "invite(7)")
		t.expect(find(r, "Text").Text == "Waiting…", "the pill waits")
		t.expect(r.drains[1] == TangleMatch.INVITE_TTL, "the ring drains the TTL")
		r.api.clear()
		t.expect(pill.Visible == false, "clear hides the pill")
	end)
end
