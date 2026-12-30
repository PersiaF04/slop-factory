-- ConnLeaks (#1756): mount + unmount a view CYCLES times; every handle it takes on objects
-- that outlive it — player/service signals, caller-owned seams — must come back on destroy;
-- a growth is a leak. Connections on the view's own tree die with it and are not counted.
local FakeUi = require("./FakeUi")
local Config = require("../games/kite-rush/Config")
local roblox = require("@lune/roblox")
local ui = "../templates/simulator/src/client/ui/"
local ActionStack = require(ui .. "ActionStack")
local CodeTicket = require(ui .. "CodeTicket")
local FriendsChip = require(ui .. "FriendsChip")
local GroupCard = require(ui .. "GroupCard")
local IconArt = require(ui .. "IconArt")
local KiteButton = require(ui .. "KiteButton")
local PerkKite = require(ui .. "PerkKite")
local PerkStrings = require(ui .. "PerkStrings")
local PerkTip = require(ui .. "PerkTip")
local PerkTreeView = require(ui .. "PerkTreeView")
local ZoneHud = require(ui .. "ZoneHud")
local StackRules = require("../templates/simulator/src/shared/ActionStack")
local CodeDesk = require("../templates/simulator/src/shared/CodeDesk")
local FriendParty = require("../templates/simulator/src/shared/FriendParty")
local Icons = require("../templates/simulator/src/shared/Icons")
local KiteSail = require("../templates/simulator/src/shared/KiteSail")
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
			-- Motion off, so a spring snaps to each value with no render-step hook to count.
			spring = function(_: number, onValue: (number) -> ())
				return { snap = onValue, set = onValue, stop = function() end }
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

	t.test("FriendsChip: player, players and social handles all release", function()
		local l, rbx = ledger(), FakeUi.world()
		local zone = l.signal()
		local player = {
			GetAttribute = function()
				return nil
			end,
			GetAttributeChangedSignal = function()
				return zone
			end,
		}
		local players = {
			GetPlayers = function()
				return {}
			end,
			PlayerAdded = l.signal(),
			PlayerRemoving = l.signal(),
		}
		local social = {
			GameInvitePromptClosed = l.signal(),
			CanSendGameInviteAsync = function()
				return true
			end,
		}
		local env = {
			rbx = rbx,
			motion = l.motion(),
			fx = {
				centre = function()
					return nil
				end,
				coins = function() end,
			},
		}
		for _ = 1, CYCLES do
			FriendsChip.mount({
				env = env,
				theme = Theme,
				icons = Icons,
				iconArt = IconArt,
				rules = FriendParty,
				spec = Config.social.friendBonus,
				player = player,
				players = players,
				social = social,
				remote = {
					FireServer = function() end,
				},
				parent = nil,
				place = function() end,
				spawn = function(fn)
					fn()
				end,
			}).destroy()
		end
		flat(l, "FriendsChip")
	end)

	t.test("KiteButton: the press hook releases", function()
		local l, rbx = ledger(), FakeUi.world()
		rbx.ColorSequenceKeypoint = roblox.ColorSequenceKeypoint
		local deps = {
			rbx = rbx,
			motion = l.motion(),
			theme = Theme,
			sail = KiteSail,
			sway = function(_: string, clock: number, wind: number)
				return clock * wind
			end,
			minText = 14,
		}
		for _ = 1, CYCLES do
			local k = KiteButton.new(deps, { name = "Shop", text = "Shop", onTap = function() end })
			k.destroy()
		end
		flat(l, "KiteButton")
	end)

	t.test("PerkTip: the press and tap hooks release", function()
		local l, rbx = ledger(), FakeUi.world()
		local env = {
			rbx = rbx,
			theme = Theme,
			motion = l.motion(),
			phone = true,
			onTap = function()
				return l.unhook()
			end,
			ask = function() end,
		}
		for _ = 1, CYCLES do
			PerkTip.new(env).destroy()
		end
		flat(l, "PerkTip")
	end)

	t.test("CodeTicket and GroupCard: the press and every bind release", function()
		local l = ledger()
		local env = {
			rbx = roblox,
			theme = Theme,
			motion = l.motion(),
			fx = {
				centre = function() end,
				coins = function() end,
			},
			phone = true,
		}
		for _ = 1, CYCLES do
			CodeTicket.new(env, {
				desk = CodeDesk,
				config = Config,
				icons = Icons,
				bind = function()
					return l.unhook()
				end,
				redeem = function()
					return nil
				end,
				spawn = function(fn)
					fn()
				end,
			}).destroy()
			GroupCard.new(env, {
				desk = CodeDesk,
				icons = Icons,
				prize = Config.social.groupReward,
				bind = function()
					return l.unhook()
				end,
				claim = function()
					return nil
				end,
				join = function() end,
				member = function()
					return true
				end,
				claimed = function()
					return false
				end,
				spawn = function(fn)
					fn()
				end,
			}).destroy()
		end
		flat(l, "CodeTicket+GroupCard")
	end)
end
