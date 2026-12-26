-- The dune shop card (#1017): egg odds and pity, hatch intents, kites Buy -> Equip -> Flying.
local roblox = require("@lune/roblox")
local Config = require("../games/kite-rush/Config")
local DuneStore = require("../templates/simulator/src/client/DuneStore")
local Rules = require("../templates/simulator/src/shared/Rules")

local function rig()
	local r = { fired = {}, rows = {}, player = roblox.Instance.new("Folder") }
	local cards = {
		card = function()
			return roblox.Instance.new("Folder")
		end,
		row = function(_, i, line, action, fn)
			r.rows[i] = { line = line, action = action, fn = fn }
		end,
		toggle = function() end,
	}
	local remotes = {
		WaitForChild = function(_, name)
			return {
				FireServer = function(_, ...)
					table.insert(r.fired, { name, ... })
				end,
			}
		end,
	}
	r.store = DuneStore.start({
		cards = cards,
		hud = { pill = table.pack },
		rules = Rules,
		event = Rules.eventView(Config, "dune").event,
		slots = {},
		remotes = remotes,
		player = r.player,
		onAttr = function() end,
		bind = function() end,
	})
	return r
end

return function(t)
	t.test("odds, pity and the hatch buttons", function()
		local r = rig()
		t.expect(r.rows[1].line == "Spice-Mouse 50% · ×0.8 power", r.rows[1].line)
		t.expect(
			r.rows[5].line == "Baby Mega-Wurm 0.1% · ×5 power",
			"the secret one's odds shown too"
		)
		t.expect(
			r.rows[6].line == "Every 25th hatch: Nomad-Hawk or rarer · 25 to go",
			r.rows[6].line
		)
		r.rows[7].fn()
		r.rows[8].fn()
		t.expect(
			r.fired[1][2] == false
				and r.fired[2][2] == true
				and r.rows[8].line == "Hatch 3 · 4.2K Spice"
		)
	end)
	t.test("kite rows go Buy, Equip, Flying with the attributes", function()
		local r = rig()
		local thopter = r.rows[9]
		t.expect(
			string.find(
				thopter.line,
				"Thopter-Wing ×1.5 · Glide 1.8x faster sideways · 5.0K Spice",
				1,
				true
			)
		)
		thopter.fn()
		t.expect(thopter.action == Rules.DUNE_TEXT.buy and r.fired[1][1] == "BuyEventKite")
		r.player:SetAttribute("EventKites", "thopter,frisbee")
		r.store.render()
		t.expect(r.rows[9].action == Rules.DUNE_TEXT.equip)
		r.rows[9].fn()
		t.expect(r.fired[2][1] == "EquipEventKite" and r.fired[2][2] == "thopter")
		r.player:SetAttribute("EventKite", "thopter")
		r.store.render()
		r.rows[9].fn()
		t.expect(r.rows[9].action == Rules.DUNE_TEXT.flying and r.fired[3][2] == nil, "put away")
	end)
end
