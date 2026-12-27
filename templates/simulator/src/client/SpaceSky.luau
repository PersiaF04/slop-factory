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
	-- Eases each swap (#1142: Motion's "grade" tween, night blue to black): returns the tween,
	-- or nil when it set the goal at once. Without it the swap is instant.
	set: ((lighting: any, goal: { [string]: any }) -> any?)?,
}

function SpaceSky.start(deps: Deps): any
	local space, lighting, workspace, player, rbx =
		deps.space, deps.lighting, deps.workspace, deps.player, deps.rbx
	local normal = workspace.Gravity
	local day = {}
	local st: { space: boolean, sky: any } = { space = false, sky = nil }

	local pending: any = nil -- a swap still easing: the Lighting is not the day look mid-way
	local function put(goal: { [string]: any })
		local tween = deps.set and deps.set(lighting, goal)
		if not deps.set then
			for k, v in goal do
				lighting[k] = v
			end
		end
		pending = tween
		if tween then
			tween.Completed:Once(function()
				if pending == tween then
					pending = nil
				end
			end)
		end
	end

	local function apply()
		if not pending then -- back up mid-way down: keep the day look already saved
			day.ClockTime, day.FogEnd, day.FogColor, day.Ambient =
				lighting.ClockTime, lighting.FogEnd, lighting.FogColor, lighting.Ambient
		end
		put({
			ClockTime = 0,
			FogEnd = 100000,
			FogColor = rbx.Color3.new(0.02, 0.02, 0.06),
			Ambient = rbx.Color3.new(0.1, 0.1, 0.18),
		})
		st.sky = rbx.Instance.new("Sky")
		st.sky.Name, st.sky.StarCount = "SpaceSky", SpaceSky.STARS
		st.sky.Parent = deps.skyParent
	end
	local function restore()
		put(table.clone(day))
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
