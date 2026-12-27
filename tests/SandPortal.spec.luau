-- The Swirling Sand-Portal (#1017): shown in the event, it hops once eventPlaceIds.dune is set.
local Rules = require("../templates/simulator/src/shared/Rules")
local SandPortal = require("../templates/simulator/src/server/SandPortal")

local function signal()
	local s = { fns = {} }
	s.Connect = function(_, fn)
		table.insert(s.fns, fn)
	end
	return s
end

local function rig(placeId: number?, on: boolean)
	local swirl, hops, state = nil, {}, { on = on, now = 0 }
	local cf = setmetatable({}, {
		__mul = function(a)
			return a
		end,
	})
	local function any()
		return cf
	end
	local rbx = {
		Instance = {
			new = function()
				return setmetatable({ Triggered = signal(), Touched = signal() }, {
					__newindex = function(item, key, value)
						rawset(item, key, value)
						swirl = if key == "Name" and value == "Swirl" then item else swirl
					end,
				})
			end,
		},
		Vector3 = { new = any },
		CFrame = { new = any, Angles = any },
		Color3 = { fromRGB = any },
		Enum = { Material = {}, PartType = {}, KeyCode = {} },
	}
	local portal = SandPortal.start(
		{
			rbx = rbx,
			on = function()
				return state.on
			end,
			placeId = placeId,
			teleport = function(id, player)
				table.insert(hops, { id = id, player = player })
			end,
			playerOf = function(hit)
				return hit.player
			end,
		},
		cf,
		"hub",
		Rules.DUNE_TEXT,
		function()
			return state.now
		end
	)
	return portal, swirl, hops, state
end

return function(t)
	t.test("with the place id set, a walk-in or the prompt hops there, 5 s apart", function()
		local portal, swirl, hops, state = rig(4242, true)
		t.expect(portal.model.Parent == "hub" and portal.prompt.ActionText == Rules.DUNE_TEXT.go)
		swirl.Touched.fns[1]({ player = "ada" })
		t.expect(#hops == 1 and hops[1].id == 4242 and hops[1].player == "ada")
		portal.prompt.Triggered.fns[1]("ada")
		t.expect(#hops == 1, "a second try inside 5 s waits")
		state.now = 5
		portal.prompt.Triggered.fns[1]("ada")
		swirl.Touched.fns[1]({}) -- a part that isn't a player's
		t.expect(#hops == 2)
	end)
	t.test("with no place id it shows, says it opens soon and moves nobody", function()
		local portal, _, hops = rig(nil, true)
		t.expect(portal.model.Parent == "hub" and portal.prompt.ActionText == Rules.DUNE_TEXT.soon)
		portal.hop("ada")
		t.expect(#hops == 0)
	end)
	t.test("outside the event it hides and never hops", function()
		local portal, _, hops, state = rig(4242, false)
		t.expect(portal.model.Parent == nil)
		portal.hop("ada")
		t.expect(#hops == 0)
		state.on = true
		portal.refresh()
		t.expect(portal.model.Parent == "hub", "the window opens: it appears")
	end)
	t.test("it stands on the plaza beside the bridge's line, ring and all", function()
		for _, heading in { { X = 1, Z = 0 }, { X = 0.6, Z = -0.8 }, { X = 0, Z = -1 } } do
			local spot = SandPortal.spot({ X = 500, Y = 100, Z = 500 }, heading, 30)
			local dx, dz = spot.X - 500, spot.Z - 500
			t.expect(math.sqrt(dx * dx + dz * dz) + 9 <= 30, "its 9-stud ring stays over the floor")
			local off = math.abs(dx * heading.Z - dz * heading.X) -- distance from the bridge's line
			t.expect(off >= 6 + 8, "clear of the 12-stud bridge, ring and all")
		end
	end)
	t.test("the hub hops with a player list and survives a failed teleport", function()
		local fs = require("@lune/fs")
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		t.expect(string.find(server, "TeleportAsync(placeId, { player })", 1, true), "a list")
		t.expect(not string.find(server, "TeleportAsync(placeId, player)", 1, true), "never one")
		t.expect(string.find(server, "local ok, err = pcall(function()", 1, true), "pcall'd")
	end)
end
