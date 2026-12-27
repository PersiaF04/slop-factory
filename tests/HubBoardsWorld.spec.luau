-- The hub's in-world leaderboards (#1210) under the Lune roblox library: three paper boards
-- face the pad with ten rows each, medals on the top three, and a rewrite hides unused rows.
local roblox = require("@lune/roblox")
local HubBoards = require("../templates/simulator/src/shared/HubBoards")
local Theme = require("../templates/simulator/src/shared/Theme")
local World = require("../templates/simulator/src/server/HubBoardsWorld")

return function(t)
	local rbx = roblox
	local function build()
		local root = roblox.Instance.new("Folder")
		return World.build(rbx, Theme, HubBoards, root, roblox.CFrame.new(0, 10, 0)), root
	end

	t.test("one paper board per board, facing the pad, seven parts each", function()
		local built, root = build()
		local parts = 0
		for _, d in root:GetDescendants() do
			parts += if d:IsA("BasePart") then 1 else 0
		end
		t.expect(parts == 7 * #HubBoards.BOARDS, `parts {parts}`)
		for _, def in HubBoards.BOARDS do
			local board = built[def.id]
			t.expect(board and #board.rows == HubBoards.TOP, def.id)
			local paper = board.model:FindFirstChild("Paper")
			local at = paper.CFrame.Position
			local toPad = (roblox.Vector3.new(0, at.Y, 0) - at).Unit
			t.expect(paper.CFrame.LookVector:Dot(toPad) > 0.95, `{def.id} faces the pad`)
			local title = board.model.Ribbon
				:FindFirstChildOfClass("SurfaceGui")
				:FindFirstChildOfClass("TextLabel")
			t.expect(title.Text == HubBoards.TEXT[def.id])
		end
	end)

	t.test("show fills rows with medals and hides the rest", function()
		local built = build()
		local board = built.topBreeze
		local entries =
			{ { userId = 1, score = 900, rank = 1 }, { userId = 2, score = 50, rank = 2 } }
		local rows = HubBoards.rows(entries, { ["1"] = "Ada" }, nil, tostring)
		World.show(rbx, Theme, HubBoards, board, rows)
		local first = board.rows[1]
		t.expect(first.name.Text == "Ada" and first.score.Text == "900" and first.rank.Text == "#1")
		t.expect(first.disc.BackgroundTransparency == 0 and board.rows[2].name.Text == "Flyer")
		t.expect(not board.rows[3].frame.Visible and board.note.Text == HubBoards.TEXT.updates)
		World.show(rbx, Theme, HubBoards, board, {})
		t.expect(not first.frame.Visible and board.note.Text == HubBoards.TEXT.empty)
	end)

	t.test("the minute refresh reads each board's page and names it in one batch", function()
		local built, asked = build(), nil
		local page = { { userId = 7, score = 3, rank = 1 } }
		local hub = {
			boards = {},
			names = function(ids)
				asked = ids
				return { ["7"] = "Kit" }
			end,
		}
		for _, def in HubBoards.BOARDS do
			hub.boards[def.id] = {
				top = function()
					return page
				end,
			}
		end
		World.refresh(rbx, Theme, HubBoards, built, hub, tostring)
		t.expect(asked[1] == 7 and built.topCombo.rows[1].name.Text == "Kit")
	end)
end
