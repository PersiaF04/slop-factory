-- HatchMount (#1140): the hatch reveal mounts on real modules with engine fakes: the merged
-- rbx carries every global the modules read (#1425), Skip binds through device/Actions only
-- while a card is up, a pad lands on Skip, and own pulls skip the banner during a card.
local roblox = require("@lune/roblox")
local Actions = require("../packages/framework/src/device/Actions")
local HatchMount = require("../templates/simulator/src/client/ui/HatchMount")
local HatchReveal = require("../templates/simulator/src/shared/HatchReveal")
local Theme = require("../templates/simulator/src/shared/Theme")
local FakeUi = require("./FakeUi")

local function nop() end
local function const(value: any)
	return function()
		return value
	end
end
local function rig()
	local bound, gui, cas = {}, { SelectedObject = nil }, { SetTitle = nop }
	function cas.BindAction(_, name)
		bound[name] = true
	end
	function cas.UnbindAction(_, name)
		bound[name] = nil
	end
	local services = { RunService = { PreRender = FakeUi.signal() }, ContextActionService = cas }
	services.GuiService, services.ReplicatedStorage = gui, roblox.Instance.new("Folder")
	local game = { Workspace = { CurrentCamera = { ViewportSize = roblox.Vector2.new(390, 844) } } }
	function game.GetService(_, name)
		return services[name]
	end
	local motion = { scale = nop, tween = nop, enabled = const(false), scaleOf = const({}) }
	function motion.close(_, done)
		done()
	end
	local device = { read = const({ smallScreen = true, gamepad = true }) }
	local player = { DisplayName = "Kiter", GetAttribute = const(false) }
	-- The client's env.rbx keys (init.client.luau); the mount adds Vector3 and CFrame itself.
	local env = { rbx = {}, motion = motion, fx = { lease = nop }, camera = { punch = nop } }
	for _, k in { "Instance", "Vector2", "UDim2", "UDim", "Color3", "Enum", "Font" } do
		env.rbx[k] = (roblox :: any)[k]
	end
	env.rbx.NumberSequence, env.rbx.NumberSequenceKeypoint =
		roblox.NumberSequence, roblox.NumberSequenceKeypoint
	local hatch = HatchMount.mount(env, {
		sim = { Theme = Theme, HatchReveal = HatchReveal },
		rbx = { Vector3 = roblox.Vector3, CFrame = roblox.CFrame },
		text = { hatchSkip = "Skip", hatchOk = "Nice!" },
		layer = roblox.Instance.new("Frame"),
		place = nop,
		device = device,
		player = player,
		remotes = roblox.Instance.new("Folder"),
		sfx = nop,
		actions = Actions,
		game = game,
		toast = nop,
		on = nop, -- Lune instances have no events
	})
	return hatch, bound, gui, services
end

local CARD = { id = "moth", name = "Gale Moth", word = "Rare", hex = "#2457a6", rank = 3, top = 5 }

return function(t)
	t.test("a card binds Skip, focuses it for a pad, and holds the banner for own pulls", function()
		local hatch, bound, gui = rig()
		t.expect(hatch.banner({ player = "Kiter" }), "no card: the banner shows")
		hatch.push({ table.clone(CARD) }, false)
		t.expect(bound[HatchMount.ACTION] and gui.SelectedObject ~= nil, "Skip bound and focused")
		t.expect(not hatch.banner({ player = "Kiter" }), "own pull: the reveal has the viewport")
		t.expect(hatch.banner({ player = "Someone" }), "anyone else's still shows")
	end)

	t.test("gated, the card holds on its frame hook and lets go when it ends", function()
		local hatch, bound, _, services = rig()
		hatch.push({ table.clone(CARD) }, false)
		for _ = 1, 200 do
			services.RunService.PreRender:Fire(0.05)
		end
		t.expect(not bound[HatchMount.ACTION], "unbound after the card")
		t.expect(#services.RunService.PreRender.fns == 0, "the frame hook is gone")
	end)
end
