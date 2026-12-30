-- ConnLeaks (#1756): mount + unmount a view CYCLES times; every handle it takes on objects
-- that outlive it — player/service signals, caller-owned seams — must come back on destroy;
-- a growth is a leak. Connections on the view's own tree die with it and are not counted.
local FakeUi = require("./FakeUi")
local Config = require("../games/kite-rush/Config")
local roblox = require("@lune/roblox")
local ui = "../templates/simulator/src/client/ui/"
local ActionStack = require(ui .. "ActionStack")
local IconArt = require(ui .. "IconArt")
local PerkKite = require(ui .. "PerkKite")
local PerkStrings = require(ui .. "PerkStrings")
local PerkTreeView = require(ui .. "PerkTreeView")
local ZoneHud = require(ui .. "ZoneHud")
local StackRules = require("../templates/simulator/src/shared/ActionStack")
local Icons = require("../templates/simulator/src/shared/Icons")
local PerkTree = require("../templates/simulator/src/shared/PerkTree")
local Theme = require("../templates/simulator/src/shared/Theme")
local ZoneTheme = require("../templates/simulator/src/shared/ZoneTheme")

local CYCLES = 50

-- Counted handles: conn() a Disconnect-able, unhook() a plain-function disconnect, signal()
-- a signal whose connections count while they live, motion() an env.motion whose press pays
-- back through unhook.
local function ledger()
	local l = { live = 0 }
	local function count()
		l.live += 1
		local done = false
		return function()
			if not done then
				done, l.live = true, l.live - 1
			end
		end
	end
	function l.conn()
		return { Disconnect = count() }
	end
	l.unhook = count
	function l.signal()
		local s = { fns = {} }
		function s:Connect(fn)
			table.insert(s.fns, fn)
			local off = count()
			return {
				Disconnect = function()
					off()
					local i = table.find(s.fns, fn)
					if i then
						table.remove(s.fns, i)
					end
				end,
			}
		end
		function s:Once(fn)
			local c
			c = s:Connect(function(...)
				fn(...)
				c:Disconnect()
			end)
			return c
		end
		function s:Fire(...)
			for _, fn in table.clone(s.fns) do
				fn(...)
			end
		end
		return s
	end
	function l.motion()
		return {
			press = function()
				return l.unhook()
			end,
			scale = function() end,
			tween = function() end,
			open = function() end,
			close = function(_: any, fn: () -> ())
				if fn then
					fn()
				end
			end,
			enabled = function()
				return false
			end,
		}
	end
	return l
end

return function(t)
	local function flat(l: any, name: string)
		t.expect(l.live == 0, `{name}: {l.live} handles live after {CYCLES} mount/destroy`)
	end

	t.test("ActionStack: the size watch and each tile's press come back", function()
		local l, rbx = ledger(), FakeUi.world()
		local tile = {
			rbx = rbx,
			motion = l.motion(),
			theme = Theme,
			icons = Icons,
			iconArt = IconArt,
			rules = StackRules,
			minText = 14,
			phone = true,
		}
		for _ = 1, CYCLES do
			local stack = ActionStack.mount({
				tile = tile,
				parent = rbx.Instance.new("ScreenGui"),
				place = function() end,
				watch = function()
					return l.conn()
				end,
			})
			stack.add("quests", "Quests", function() end)
			stack.destroy()
		end
		flat(l, "ActionStack")
	end)

	t.test("PerkTreeView: every kite's press and tap release", function()
		local l = ledger()
		local env = {
			rbx = roblox,
			theme = Theme,
			tree = PerkTree,
			kite = PerkKite,
			strings = PerkStrings,
			motion = l.motion(),
			fx = {},
			onSelect = function() end,
			onTap = function()
				return l.unhook()
			end,
			balance = function()
				return 0
			end,
			level = function()
				return 0
			end,
			abbreviate = tostring,
		}
		for _ = 1, CYCLES do
			PerkTreeView.new(env, Config).destroy()
		end
		flat(l, "PerkTreeView")
	end)

	t.test("ZoneHud: the zone watch and a surviving element's Destroying tie release", function()
		local l = ledger()
		local env = {
			player = {
				GetAttribute = function()
					return nil
				end,
				GetAttributeChangedSignal = function()
					return l.signal()
				end,
			},
			config = Config,
			zoneTheme = ZoneTheme,
			theme = Theme,
			motion = l.motion(),
			Color3 = roblox.Color3,
		}
		local target = { Destroying = l.signal() } -- a HUD element that outlives a rebuilt hud
		for _ = 1, CYCLES do
			local hud = ZoneHud.mount(env)
			hud.add(target, "BackgroundColor3", "sky")
			hud.destroy()
		end
		flat(l, "ZoneHud")
		target.Destroying:Fire() -- the element finally dies: nothing left to fire
		flat(l, "ZoneHud")
	end)
end
