-- The Patchwork Sky's apply step (#981): it builds the plan, and its restore undoes all of it.
local roblox = require("@lune/roblox")
local Config = require("../games/kite-rush/Config")
local Patchwork = require("../templates/simulator/src/server/Patchwork")

local v, cf = roblox.Vector3.new, roblox.CFrame.new

-- Lune's Model has no PivotTo, so an island here is a stand-in that records its pivot.
local function island(at: any): any
	local self = { pivot = at }
	function self:PivotTo(to: any)
		self.pivot = to
	end
	return self
end

return function(t)
	t.test("apply moves islands, landings and the sky; the restore puts back every one", function()
		local hub, two = island(cf(0, 100, 300)), island(cf(800, 150, -200))
		local landing = roblox.Instance.new("Part")
		landing.CFrame = cf(833, 150, -231) * roblox.CFrame.Angles(0, 1, 0)
		local start = landing.CFrame
		local lighting, world = roblox.Instance.new("Lighting"), roblox.Instance.new("Model")
		local old = roblox.Instance.new("Atmosphere")
		old.Parent, lighting.ClockTime = lighting, 14
		local plan = Patchwork.plan(roblox, Config, true, {
			{
				id = 1,
				pivot = hub.pivot,
				centre = v(0, 100, 300),
				radius = 390,
				anchor = v(0, 100, 300),
			},
			{
				id = 2,
				pivot = two.pivot,
				centre = v(800, 150, -200),
				radius = 600,
				anchor = v(833, 150, -231),
			},
		}, { { island = 1, at = v(308, 101, 138), toward = v(-1, 0, 0) } }) :: any
		local found = { models = { hub, two }, landings = { { zone = 2, part = landing } } }
		local restore = Patchwork.apply(roblox, plan, found, lighting, world)

		t.expect(
			hub.pivot == plan.islands[1].to and two.pivot == plan.islands[2].to,
			"islands moved"
		)
		t.expect(
			landing.CFrame ~= start and landing.CFrame.Rotation == start.Rotation,
			"upright landing"
		)
		local sky = world:FindFirstChild("PatchworkSky") :: any
		t.expect(
			sky and sky:FindFirstChild("SovereignFortress") and sky:FindFirstChild("StitchLadder")
		)
		t.expect(
			#sky:FindFirstChild("Seam"):GetTags() == 0 and sky:FindFirstChild("SeamRamp") ~= nil,
			"seams"
		)
		local chunks = 0
		for _, child in sky:GetChildren() do
			chunks += if child:HasTag("PatchworkChunk") then 1 else 0
		end
		t.expect(chunks == 5, "five chunks")
		t.expect(
			old.Parent == nil and lighting:FindFirstChild("PatchworkAtmosphere") ~= nil,
			"storm"
		)
		t.expect(lighting:FindFirstChildOfClass("ColorCorrectionEffect") ~= nil, "graded")
		t.expect(
			math.abs(lighting.ClockTime - Patchwork.SKY.Lighting.ClockTime) < 1e-3,
			"stormy hour"
		)

		restore()
		t.expect(hub.pivot == cf(0, 100, 300) and two.pivot == cf(800, 150, -200), "islands back")
		t.expect(landing.CFrame == start, "landing back exactly")
		t.expect(world:FindFirstChild("PatchworkSky") == nil, "everything built is gone")
		t.expect(old.Parent == lighting and #lighting:GetChildren() == 1, "the old sky is back")
		t.expect(lighting.ClockTime == 14, "the old hour is back")
	end)
end
