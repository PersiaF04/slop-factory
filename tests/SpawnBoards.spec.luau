-- Spawn boards (#888): the friend sign's text, the countdown to the next update and the top-3
-- podium the statues show.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Rules = require("../templates/simulator/src/shared/Rules")
local SpawnBoards = require("../templates/simulator/src/server/SpawnBoards")

local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()

return function(t)
	t.test("kite-rush counts down to the Tempest weekend", function()
		local update = Rules.nextUpdate(config)
		t.expect(update and update.at == config.event.starts and update.name ~= "", "the update")
		t.expect(update.eventId == nil, "no Experience Event id yet: no Notify Me prompt")
	end)

	t.test("the countdown reads days, then a clock, then out now", function()
		t.expect(Rules.countdown(1000 + 2 * 86400 + 3 * 3600 + 4 * 60 + 5, 1000) == "2d 03:04:05")
		t.expect(Rules.countdown(1000 + 59, 1000) == "00:00:59")
		t.expect(Rules.countdown(1000, 1000) == Rules.BOARD_TEXT.out)
		t.expect(Rules.countdown(900, 1000) == Rules.BOARD_TEXT.out)
	end)

	t.test("the friend sign states the spec's bonus", function()
		t.expect(Rules.friendSign(config) == "+10% Breeze for each friend in this server (up to 3)")
		local plain = table.clone(config)
		plain.social = nil
		t.expect(Rules.friendSign(plain) == nil, "no friend bonus, no sign")
	end)

	t.test("the podium keeps ranks 1 to 3", function()
		local entries = {}
		for rank = 1, 10 do
			table.insert(entries, { userId = rank * 11, score = 100 - rank, rank = rank })
		end
		local top = Rules.podium(entries)
		t.expect(#top == 3 and top[1].userId == 11 and top[3].userId == 33, "three statues")
		t.expect(#Rules.podium({ entries[2] }) == 0 and Rules.podium({ entries[2] })[2], "gaps")
	end)

	t.test("the boards stand at spawn; the countdown ticks; NotifyMe needs an event id", function()
		local spawn = roblox.CFrame.new(0, 10, 0)
		local built = SpawnBoards.build(config, Rules, roblox, roblox.Instance.new("Folder"), spawn)
		t.expect(built.friend.Text == Rules.friendSign(config), "the friend sign")
		t.expect(#built.pedestals == 3 and built.prompt == nil, "three pedestals, no prompt yet")
		SpawnBoards.tick(config, Rules, built, config.nextUpdate.at - 61)
		t.expect(built.update.Text:find("00:01:01", 1, true) ~= nil, built.update.Text)
		local evented = table.clone(config)
		evented.nextUpdate = { name = "Soon", at = 0, eventId = "123" }
		local folder = roblox.Instance.new("Folder")
		local with = SpawnBoards.build(evented, Rules, roblox, folder, spawn)
		t.expect(with.prompt and with.prompt.Name == "NotifyMe", "a NotifyMe prompt")
		t.expect(with.prompt.Parent.Name == "UpdateBoard", "on the board")
	end)

	t.test("statues follow the podium and keep unchanged ranks", function()
		local built = SpawnBoards.build(
			config,
			Rules,
			roblox,
			roblox.Instance.new("Folder"),
			roblox.CFrame.new()
		)
		local made = 0
		local deps = {
			rbx = roblox,
			pivot = function(model, at)
				model.PrimaryPart.CFrame = at
			end,
			avatar = function(userId)
				made += 1
				local model = roblox.Instance.new("Model")
				local part = roblox.Instance.new("Part")
				part.Parent, model.PrimaryPart = model, part
				roblox.Instance.new("Humanoid").Parent = model
				return if userId == 99 then nil else model
			end,
			name = function(userId)
				return `P{userId}`
			end,
		}
		local entries = {
			{ userId = 1, score = 9, rank = 1 },
			{ userId = 2, score = 8, rank = 2 },
			{ userId = 3, score = 7, rank = 3 },
		}
		SpawnBoards.statues(Rules, built, entries, deps)
		t.expect(made == 3 and built.shown[1].model.Name == "#1 P1", "three statues")
		t.expect(built.shown[1].model:FindFirstChildOfClass("Humanoid").DisplayName == "#1 P1")
		local part = built.shown[1].model.PrimaryPart
		t.expect(part.Anchored and part.CFrame.Position.Y > built.pedestals[1].CFrame.Position.Y)
		entries[3] = { userId = 99, score = 7, rank = 3 }
		SpawnBoards.statues(Rules, built, { entries[1], entries[2], entries[3] }, deps)
		t.expect(
			made == 4 and built.shown[3] == nil,
			"only the changed rank reloads; a failed load clears it"
		)
		SpawnBoards.statues(Rules, built, {}, deps)
		t.expect(built.shown[1] == nil and #built.model:GetChildren() == 5, "an empty board clears")
	end)
end
