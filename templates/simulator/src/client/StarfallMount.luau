--!strict
-- Starfall Catch's client (#1807 cutover): StarfallView draws the round's drops from the
-- hub's "catch" Sync and claims catches on MinigameCatch; CatchHud (when installed) draws the
-- server's `hud`; the result card's Again / Leave ride MinigameIntent. StarfallLift carries
-- the player up the bowl's vents and lets them glide. Nothing here scores.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local StarfallMount = {}

function StarfallMount.mount(env: any, remotes: any, bowl: Model)
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Lift = require(script.Parent.StarfallLift)
	local phone = require(Framework.device.Device).read().smallScreen
	local catch, intent =
		remotes:WaitForChild("MinigameCatch"), remotes:WaitForChild("MinigameIntent")
	local pivot = bowl:GetPivot()
	local player = game:GetService("Players").LocalPlayer
	local function root(): BasePart?
		local c = player.Character
		return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	local function local_(p: Vector3): { number }
		local q = pivot:PointToObjectSpace(p)
		return { q.X, q.Y, q.Z }
	end
	local vents = {}
	for _, col in (bowl:WaitForChild("Vents") :: Instance):GetChildren() do
		local c = local_((col :: BasePart).Position)
		table.insert(
			vents,
			{ c[1], c[3], (col :: BasePart).Size.Y / 2, (col:GetAttribute("Top") :: number?) or 30 }
		)
	end
	local view = require(script.Parent.StarfallView).mount({
		rbx = env.rbx,
		S = require(Sim.Starfall),
		drops = require(script.Parent.StarfallDrops),
		parent = workspace,
		bowl = function()
			return pivot
		end,
		now = function()
			return workspace:GetServerTimeNow()
		end,
		where = function()
			local r = root()
			return if r then local_(r.Position) else nil
		end,
		touch = phone,
		claim = function(i: number)
			catch:FireServer(i)
		end,
		meshes = ReplicatedStorage:FindFirstChild("StarfallMeshes"),
		tokens = require(Sim.Theme).base,
		lite = env.motion and env.motion.lite,
		bulkMove = function(parts, cframes)
			workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		end,
	})
	require(script.Parent.StarfallTutor).mount(env, remotes, view)
	local hudModule = script.Parent.ui:FindFirstChild("CatchHud")
	local hud = hudModule
		and (require :: any)(hudModule).mount({
			rbx = env.rbx,
			theme = require(Sim.Theme),
			Fit = require(Framework.device.Fit),
			slot = (require(Sim.Slots) :: any).mgCatch,
			layer = env.layers.get("Game"),
			motion = env.motion,
			delay = task.delay,
			fmt = require(Sim.Rules).abbreviate,
			phone = phone,
		})
	local inRound = false
	remotes:WaitForChild("MinigameSync").OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" or state.id ~= "catch" then
			return
		end
		inRound = state.phase == "intro" or state.phase == "play"
		view.render(if inRound then state else nil)
		if hud then
			hud.render(if state.phase == "play" then state.hud else nil)
		end
	end)
	RunService.PreSimulation:Connect(function()
		-- Outside a round the root lookup is the only cost: check the flag first.
		if not inRound then
			return
		end
		local found = root()
		if not found then
			return
		end
		local r: BasePart = found :: BasePart
		view.step()
		local v = r.AssemblyLinearVelocity
		local vy = Lift.velocity(vents, local_(r.Position), v.Y)
		if vy ~= v.Y then
			r.AssemblyLinearVelocity = Vector3.new(v.X, vy, v.Z)
		end
	end)
	return {
		view = view,
		again = function()
			intent:FireServer("again")
		end,
		leave = function()
			intent:FireServer("leave")
		end,
	}
end

return StarfallMount
