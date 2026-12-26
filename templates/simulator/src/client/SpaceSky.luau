--!strict
-- The space layer's client side (#977): while the local player's root is at island height
-- (Space.isHigh) the Lighting turns midnight with a starry Sky, restored when they drop
-- back below the layer. While on an island flagged `lowGravity` (Moon Bounce House)
-- workspace.Gravity drops to LOW_GRAVITY — a per-player override, client-side only.
-- Deps are injected so specs run it under Lune.
local SpaceSky = {}

SpaceSky.LOW_GRAVITY = 60 -- floaty moon hops; # tuned in #975
SpaceSky.STARS = 5000

export type Deps = {
	config: any,
	space: any, -- the shared Space module
	lighting: any, -- Lighting: ClockTime/FogEnd/FogColor/Ambient read and written
	skyParent: any, -- the Sky instance's parent (Lighting in play)
	workspace: any, -- .Gravity read and written
	player: any,
	rbx: any, -- Instance/Color3
	onStep: (fn: () -> ()) -> (), -- RunService.Heartbeat in play; captured in specs
}

function SpaceSky.start(deps: Deps): any
	local space, lighting, workspace, player, rbx =
		deps.space, deps.lighting, deps.workspace, deps.player, deps.rbx
	local normal = workspace.Gravity
	local day = {}
	local st: { space: boolean, sky: any } = { space = false, sky = nil }

	local function apply()
		day.clockTime, day.fogEnd, day.fogColor, day.ambient =
			lighting.ClockTime, lighting.FogEnd, lighting.FogColor, lighting.Ambient
		lighting.ClockTime, lighting.FogEnd = 0, 100000
		lighting.FogColor = rbx.Color3.new(0.02, 0.02, 0.06)
		lighting.Ambient = rbx.Color3.new(0.1, 0.1, 0.18)
		st.sky = rbx.Instance.new("Sky")
		st.sky.Name, st.sky.StarCount = "SpaceSky", SpaceSky.STARS
		st.sky.Parent = deps.skyParent
	end
	local function restore()
		lighting.ClockTime, lighting.FogEnd = day.clockTime, day.fogEnd
		lighting.FogColor, lighting.Ambient = day.fogColor, day.ambient
		if st.sky then
			st.sky:Destroy()
			st.sky = nil
		end
	end

	local function tick()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local pos = root and root.Position
		local high = pos ~= nil and space.isHigh(pos.Y)
		if high ~= st.space then
			st.space = high
			if high then
				apply()
			else
				restore()
			end
		end
		local zone = pos and space.at(deps.config, pos)
		local want = if zone and zone.lowGravity then SpaceSky.LOW_GRAVITY else normal
		if workspace.Gravity ~= want then
			workspace.Gravity = want
		end
	end
	deps.onStep(tick)
	return st
end

return SpaceSky
