-- Teleport hops (#1756): a refused TeleportAsync retries with a doubling wait, a hop that
-- never lands warns every try then fires one "nudge" toast, and the hop writes no state —
-- the module never sees a save handle, so a failed hop can leave nothing half-updated.
local fs = require("@lune/fs")
local Teleport = require("../templates/simulator/src/server/Teleport")

local function rig(outcomes: { boolean })
	local r = { calls = {}, waits = {}, warns = {}, toasts = {}, i = 0 }
	local service = {}
	function service.TeleportAsync(_, placeId: number, players: { any })
		r.i += 1
		table.insert(r.calls, { placeId = placeId, players = players })
		if not outcomes[r.i] then
			error("service down", 0) -- a refused or failed hop, pcall'd like the real one
		end
	end
	local teleport = Teleport.new({
		service = service,
		wait = function(seconds)
			table.insert(r.waits, seconds)
		end,
		warn = function(text)
			table.insert(r.warns, text)
		end,
		notice = function(player, text, seconds)
			table.insert(r.toasts, { player = player, text = text, seconds = seconds })
		end,
	})
	return r, teleport
end

return function(t)
	t.test("a first-try hop calls TeleportAsync once, with a player list", function()
		local r, teleport = rig({ true })
		teleport(4242, "ada")
		t.expect(#r.calls == 1, "one attempt")
		t.expect(r.calls[1].players[1] == "ada", "a list of players")
		t.expect(#r.waits == 0 and #r.warns == 0 and #r.toasts == 0, "no retry, no toast")
	end)

	t.test("a failed hop retries with a growing wait until it lands", function()
		local r, teleport = rig({ false, false, true })
		teleport(4242, "ada")
		t.expect(#r.calls == 3, "two retries")
		t.expect(#r.waits == 2 and r.waits[1] == 2 and r.waits[2] == 4, "2s then 4s")
		t.expect(#r.warns == 2, "each miss warned")
		t.expect(#r.toasts == 0, "it landed: no toast")
	end)

	t.test("a hop that never lands is bounded, then toasts once", function()
		local r, teleport = rig({ false, false, false, false, false, false })
		teleport(4242, "ada")
		t.expect(#r.calls == 1 + Teleport.RETRIES, "first try plus bounded retries")
		t.expect(#r.waits == Teleport.RETRIES and r.waits[3] == 8, "2, 4, 8 — then it stops")
		t.expect(#r.warns == 1 + Teleport.RETRIES, "every try warned")
		t.expect(#r.toasts == 1, "one toast on the final failure")
		t.expect(
			r.toasts[1].player == "ada"
				and r.toasts[1].text == Teleport.TEXT.failed
				and r.toasts[1].seconds == Teleport.SHOW,
			"the nudge names the player, the line and its seconds"
		)
	end)

	t.test("the hop's module never touches stored state", function()
		local source = fs.readFile("templates/simulator/src/server/Teleport.luau")
		t.expect(not string.find(source, "saves", 1, true), "no save handle")
		t.expect(not string.find(source, "economy", 1, true), "no wallet")
		t.expect(not string.find(source, "%f[%w]data%.%w", 1), "no save field writes")
	end)

	t.test("the template wires it to the Hooks nudge every place shares", function()
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		t.expect(
			string.find(server, 'hooks:FireClient(player, "nudge", seconds, text)', 1, true),
			"the failure lands as a nudge toast"
		)
		-- `hooks` must exist before the AFK and dune branches' early returns: their hops
		-- home ride the same teleport and their clients toast on it too.
		local hooksAt = string.find(server, 'hooks.Name, hooks.Parent = "Hooks", remotes', 1, true)
		local afkAt = string.find(server, "afkPlaceId == game.PlaceId", 1, true)
		local duneAt = string.find(server, "if rush.inDune then", 1, true)
		t.expect(
			hooksAt ~= nil
				and afkAt ~= nil
				and duneAt ~= nil
				and hooksAt < afkAt
				and hooksAt < duneAt,
			"the remote is made ahead of both early returns"
		)
		local afk = fs.readFile("templates/simulator/src/client/AfkHud.luau")
		local dune = fs.readFile("templates/simulator/src/client/DuneHud.luau")
		t.expect(string.find(afk, 'WaitForChild("Hooks")', 1, true), "the island listens")
		t.expect(string.find(dune, 'WaitForChild("Hooks")', 1, true), "the dune listens")
	end)
end
