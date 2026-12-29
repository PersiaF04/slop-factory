-- UiJourneyTrack (#1756): the journey card's virtualised reward track — a 50-node list
-- costs POOL row frames however long it is, the window follows the scroll, rows paint by
-- claim state, and a settle snaps the canvas to a row edge.
local roblox = require("@lune/roblox")
local Theme = require("../templates/simulator/src/shared/Theme")
local JourneyTrack = require("../templates/simulator/src/client/ui/JourneyTrack")

local function rig(total: number?)
	local parent = roblox.Instance.new("Frame")
	local track = JourneyTrack.new({ rbx = roblox }, {
		parent = parent,
		order = 1,
		total = total or 50,
		theme = Theme,
		fmt = function(k)
			return `Step {k}: +{k * 100} Breeze`
		end,
		delay = function(_, f)
			f() -- the spec settles at once
		end,
	})
	return track
end

local function rowText(track: any, k: number): string?
	for _, row in track.scroll:GetChildren() do
		local line = row:FindFirstChildOfClass("TextLabel")
		if row.Visible and line and line.Text:find(`Step {k}:`) then
			return line.Text
		end
	end
	return nil
end

return function(t)
	t.test("a long track costs the row pool, not a row per node", function()
		local track = rig(50)
		track.set(1)
		t.expect(track.live() <= JourneyTrack.POOL, `live rows {track.live()} within the pool`)
	end)

	t.test("the window follows the scroll: node 30's row exists after scrolling", function()
		local track = rig(50)
		track.set(1)
		t.expect(rowText(track, 30) == nil, "node 30 stays uninstantiated at the top")
		track.scrollTo(30)
		t.expect(rowText(track, 30) ~= nil, "node 30 paints inside the window")
		t.expect(track.live() <= JourneyTrack.POOL, "still pooled mid-track")
	end)

	t.test("a settle snaps the canvas to the nearest row edge", function()
		local track = rig(50)
		track.set(1)
		track.scroll.CanvasPosition = roblox.Vector2.new(0, JourneyTrack.ROW * 1.7)
		track.sync()
		t.expect(
			track.scroll.CanvasPosition.Y == JourneyTrack.ROW * 2,
			`snapped to {JourneyTrack.ROW * 2}`
		)
		t.expect(JourneyTrack.snap(0) == 0, "snap's floor")
		t.expect(JourneyTrack.snap(JourneyTrack.ROW * 0.4) == 0, "under half a row snaps back")
	end)

	t.test("claimed rows dim, the next node takes the accent edge", function()
		local track = rig(50)
		track.set(4)
		local seenNext = false
		for _, row in track.scroll:GetChildren() do
			local line = row:FindFirstChildOfClass("TextLabel")
			if row.Visible and line then
				if line.Text:find("Step 2:") then
					t.expect(line.TextTransparency > 0.3, "a claimed step reads as done")
				elseif line.Text:find("Step 4:") then
					seenNext = true
					t.expect(
						(row:FindFirstChildOfClass("UIStroke") :: any).Color
							== roblox.Color3.fromHex(Theme.base.accent),
						"the next step carries the accent edge"
					)
				end
			end
		end
		t.expect(seenNext, "the next step is in the window")
	end)
end
