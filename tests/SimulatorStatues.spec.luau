-- Top-3 statues (#888): podiums beside spawn label the leaderboard's top entries and carry
-- a rig per userId, rebuilt only when the userId changes.
local rbx = require("@lune/roblox")
local Statues = require("../templates/simulator/src/server/Statues")
local Rules = require("../templates/simulator/src/shared/Rules")

local palette = { ground = { 60, 60, 70 }, accent = { 255, 200, 60 } }

local function rig()
	local described, modelled = {}, {}
	local built = Statues.start({
		rbx = rbx,
		rules = Rules,
		palette = palette,
		nameOf = function(userId)
			return `Player{userId}`
		end,
		describe = function(userId)
			table.insert(described, userId)
			return { userId = userId }
		end,
		modelOf = function(desc)
			table.insert(modelled, desc.userId)
			local model = rbx.Instance.new("Model")
			model.Name = `Rig{desc.userId}`
			local root = rbx.Instance.new("Part")
			root.Name, root.Parent = "HumanoidRootPart", model
			model.PrimaryPart = root
			return model
		end,
		place = function(model, cf)
			model.PrimaryPart.CFrame = cf
		end,
	})
	built.root.Parent = rbx.Instance.new("Folder")
	return built, described, modelled
end

return function(t)
	t.test("podiums label the top three and rig them once each", function()
		local built, described, modelled = rig()
		built.refresh({
			{ userId = 11, score = 1500, rank = 1 },
			{ userId = 22, score = 900, rank = 2 },
		})
		local first = built.root:FindFirstChild("Podium1")
		local third = built.root:FindFirstChild("Podium3")
		t.expect(first ~= nil and third ~= nil, "three podiums built")
		local label = (first :: any).BillboardGui.TextLabel.Text
		t.expect(label == "#1 Player11 - 1.5K", label)
		t.expect(
			(third :: any).BillboardGui.TextLabel.Text == "#3",
			"empty podium shows just its rank"
		)
		t.expect(#described == 2 and #modelled == 2, "one describe/modelOf per entry")
	end)

	t.test("a refresh with the same leaders keeps rigs; a new leader rebuilds theirs", function()
		local built, described, modelled = rig()
		local entries = { { userId = 11, score = 1500, rank = 1 } }
		built.refresh(entries)
		built.refresh(entries)
		t.expect(#described == 1 and #modelled == 1, "same userId keeps the rig")
		built.refresh({ { userId = 33, score = 2000, rank = 1 } })
		t.expect(#described == 2 and #modelled == 2, "a new leader rebuilds the podium")
		t.expect(
			built.root:FindFirstChild("Rig33") ~= nil and built.root:FindFirstChild("Rig11") == nil
		)
	end)
end
