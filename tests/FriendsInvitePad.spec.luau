-- The Friends tile's gamepad reach (#1562, Devin review of #1624): FriendsChip tells its tile
-- whether Roblox lets invites open, and init makes the tile selectable only when they can.
local fs = require("@lune/fs")
local FakeUi = require("./FakeUi")
local FriendsChip = require("../templates/simulator/src/client/ui/FriendsChip")
local FriendParty = require("../templates/simulator/src/shared/FriendParty")
local Theme = require("../templates/simulator/src/shared/Theme")
local Icons = require("../templates/simulator/src/shared/Icons")

local function mount(can: boolean): { boolean }
	local rbx = FakeUi.world()
	local told = {}
	local function icon(): any
		return { frame = rbx.Instance.new("Frame"), bump = function() end, wobble = function() end }
	end
	local player = {
		GetAttribute = function()
			return 0
		end,
		GetAttributeChangedSignal = function()
			return FakeUi.signal()
		end,
	}
	local motion = {
		press = function()
			return function() end
		end,
		scale = function() end,
		open = function() end,
	}
	FriendsChip.mount({
		env = { rbx = rbx, motion = motion, fx = {} },
		theme = Theme,
		icons = Icons,
		iconArt = { new = icon },
		rules = FriendParty,
		spec = { perFriend = 0.1, maxFriends = 5 },
		player = player,
		players = {
			GetPlayers = function()
				return {}
			end,
			PlayerAdded = FakeUi.signal(),
			PlayerRemoving = FakeUi.signal(),
		},
		social = {
			CanSendGameInviteAsync = function()
				return can
			end,
			GameInvitePromptClosed = FakeUi.signal(),
		},
		remote = { FireServer = function() end },
		parent = nil,
		place = function() end,
		spawn = function(fn: () -> ())
			fn()
		end,
		onInvite = function(ok: boolean)
			table.insert(told, ok)
		end,
	})
	return told
end

return function(t)
	t.test("FriendsChip tells its tile when invites are denied or open", function()
		local denied, open = mount(false), mount(true)
		t.expect(#denied == 1 and denied[1] == false, "denied: told false")
		t.expect(#open == 1 and open[1] == true, "open: told true")
	end)

	t.test("init's Friends tile takes its gamepad reach from the invite check", function()
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		local at = init:find("ui.FriendsChip", 1, true)
		t.expect(at ~= nil, "init mounts FriendsChip")
		local block = init:sub(at :: number, (at :: number) + 1200)
		t.expect(
			block:find("friendsTile.button.Selectable = invitable", 1, true) ~= nil,
			"on create"
		)
		t.expect(block:find("onInvite = function(can: boolean)", 1, true) ~= nil, "on the check")
		t.expect(block:find("friendsTile.button.Selectable = can", 1, true) ~= nil, "on a result")
	end)
end
