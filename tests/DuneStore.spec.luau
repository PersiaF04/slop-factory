-- The dune shop card (#1017): egg odds and pity, hatch intents, kites Buy -> Equip -> Flying.
local roblox = require("@lune/roblox")
local Config = require("../games/kite-rush/Config")
local DuneStore = require("../templates/simulator/src/client/DuneStore")
local Rules = require("../templates/simulator/src/shared/Rules")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig()
	local r =
		{ fired = {}, rows = {}, bound = {}, menus = {}, player = roblox.Instance.new("Folder") }
	local cards = {
		card = function()
			local frame = roblox.Instance.new("Frame")
			frame.Visible = false -- like DuneCards.card: shut until its menu opens it
			return frame
		end,
		row = function(_, i, line, action, fn, look)
			r.rows[i] = {
				line = line,
				action = action,
				fn = fn,
				look = look or {},
				node = roblox.Instance.new("Frame"),
			}
			return r.rows[i].node
		end,
		toggle = function(shop, show)
			shop.Visible = if show == nil then not shop.Visible else show
		end,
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
	r.view = {
		shows = {},
		drops = 0,
		show = function(parent, id) -- CritterView's plain-function field, not a method
			table.insert(r.view.shows, { parent = parent, id = id })
			return true
		end,
		drop = function()
			r.view.drops += 1
		end,
		turn = function(angle)
			r.view.angle = angle
		end,
	}
	r.store = DuneStore.start({
		cards = cards,
		hud = {
			menu = function(...)
				table.insert(r.menus, table.pack(...))
			end,
		},
		rules = Rules,
		event = Rules.eventView(Config, "dune").event,
		slots = {},
		remotes = remotes,
		player = r.player,
		rbx = roblox,
		view = r.view,
		onAttr = function() end,
		-- Lune hands back a fresh proxy per FindFirstChild, so Instances can't key a table:
		-- the bound callbacks keep their order instead (one per critter row).
		bind = function(_, fn)
			table.insert(r.bound, fn)
		end,
	})
	return r
end

return function(t)
	t.test("odds, pity and the hatch buttons", function()
		local r = rig()
		t.expect(r.rows[3].line == "Spice-Mouse 50% · ×0.8 power", r.rows[3].line)
		t.expect(
			r.rows[7].line == "Baby Mega-Wurm 0.1% · ×5 power",
			"the secret one's odds shown too"
		)
		t.expect(
			r.rows[8].line == "Every 25th hatch: Nomad-Hawk or rarer · 25 to go",
			r.rows[8].line
		)
		r.rows[9].fn()
		r.rows[10].fn()
		t.expect(
			r.fired[1][2] == false
				and r.fired[2][2] == true
				and r.rows[10].line == "Hatch 3 · 4.2K Spice"
		)
	end)
	t.test("kite rows go Buy, Equip, Flying with the attributes", function()
		local r = rig()
		t.expect(r.rows[11].line == Rules.DUNE_TEXT.kitesTitle and r.rows[11].look.heading)
		local thopter = r.rows[12]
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
		t.expect(thopter.look.role == "buy", "Buy is the green buy role")
		r.player:SetAttribute("EventKites", "thopter,frisbee")
		r.store.render()
		t.expect(r.rows[12].action == Rules.DUNE_TEXT.equip)
		t.expect(r.rows[12].look.role == "skyDeep", "Equip is secondary")
		r.rows[12].fn()
		t.expect(r.fired[2][1] == "EquipEventKite" and r.fired[2][2] == "thopter")
		r.player:SetAttribute("EventKite", "thopter")
		r.store.render()
		r.rows[12].fn()
		t.expect(r.rows[12].action == Rules.DUNE_TEXT.flying and r.fired[3][2] == nil, "put away")
	end)
	t.test("at one hatch to go, the guaranteed roll's own odds show", function()
		local r = rig()
		t.expect(
			r.rows[2].line == Rules.DUNE_TEXT.oddsTitle,
			"the base odds are labelled per hatch"
		)
		r.player:SetAttribute("EventPity", 1)
		r.store.render()
		local line = r.rows[9].line
		t.expect(
			line
				== "Next hatch is guaranteed: Nomad-Hawk 70% · Mini-Thopter 29.5% · Baby Mega-Wurm 0.5%",
			line
		)
	end)
	-- #1164: real rows — a rarity word on each critter, a heading per section, green Hatch.
	t.test("critter rows carry a rarity tag; hatch rows are buy buttons", function()
		local r = rig()
		t.expect(r.rows[2].look.heading, "the odds section has a heading")
		local want = { "common", "common", "rare", "legendary", "secret" }
		for k, tier in want do
			local look = r.rows[k + 2].look
			t.expect(look.tag == Rules.DUNE_TEXT.tiers[tier], `{k}: {look.tag}`)
			t.expect(look.tagOn and Theme.base[look.tagOn], "on a token colour")
		end
		t.expect(DuneStore.tier({ odds = 0.5 }) == "mythic", "rare odds without the secret flag")
		t.expect(r.rows[9].look.role == "buy" and r.rows[10].look.role == "buy")
	end)
	-- #1164: the pooled ViewportFrame previews the picked critter, leased only while open.
	t.test("a critter row taps to preview its model; the lease follows the card", function()
		local r = rig()
		local shop = r.store.shop
		local preview = shop:FindFirstChild("Preview")
		t.expect(preview ~= nil and preview.LayoutOrder == 1, "the box sits under Close")
		t.expect(#r.view.shows == 0, "nothing leased while the card is shut")
		local open = r.menus[1][4] -- the Shop menu's toggle callback
		open()
		t.expect(
			#r.view.shows == 1
				and r.view.shows[1].parent == preview
				and r.view.shows[1].id == "spice_mouse",
			"the first critter shows on open"
		)
		local tap = r.rows[4].node:FindFirstChild("Tap") -- Sand-Beetle
		t.expect(tap ~= nil and #r.bound == 5, "one tappable cover per critter row")
		r.bound[2]() -- Spice-Mouse is first, Sand-Beetle second
		t.expect(r.view.shows[2].id == "sand_beetle", "the tap swaps the model")
		r.store.spin(1.7)
		t.expect(r.view.angle == 1.7, "the caller's frame loop turns it")
		open() -- close: the viewport goes back to the pool
		t.expect(r.view.drops == 1)
		r.store.render() -- the preview box survives row rebuilds
		t.expect(shop:FindFirstChild("Preview") ~= nil, "Preview kept through render")
	end)
end
