--!strict
-- RaceMinimap (#1756): the Sky Race's progress strip — a slim bar across the top
-- band while a round runs, eight dots ordered by progress, the local player gold.
-- Player dots read the stamped RaceLap/RaceNext attributes (deps.prog, #1902 R14).
local PaperKit = require("./PaperKit")
local RaceMinimap = {}

RaceMinimap.RACERS = 8

-- A racer's fraction of the race (0..1): finishers pin at the line; a bot's
-- spline u counts laps already, a person steps by gate index in the lap.
function RaceMinimap.u(e: any, cps: number, laps: number): number
	if e.place then
		return 1
	end
	local total = if type(e.u) == "number"
		then e.u
		else (math.max(1, e.lap or 1) - 1) + (math.max(1, e.next or 1) - 1) / cps
	return math.clamp(total / laps, 0, 1)
end

function RaceMinimap.new(d: any)
	local rbx, Theme = d.rbx, d.theme
	local K, k = Theme.base, PaperKit.new({ rbx = rbx, theme = Theme, phone = d.phone })
	local UDim2, M, S = rbx.UDim2, 0.035, d.S -- M: the dots' run inside the round ends
	local function at(o: any, x: number, y: number, w: number, h: number): any
		o.Position, o.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h) -- device-check: ignore (inside the slot-placed strip)
		return o
	end
	local bar = k.box(d.layer, K.ink, Theme.radius.large, Theme.stroke.hairline)
	bar.Name, bar.Visible, bar.BackgroundTransparency = "RaceMinimap", false, 0.25
	d.fit(bar, d.slots.raceMinimap)
	local dots = {}
	for i = 1, RaceMinimap.RACERS do
		local dot = k.box(bar, K.sky, -1, Theme.stroke.hairline) -- a round dot
		dot.Name, dot.AnchorPoint = `Dot{i}`, rbx.Vector2.new(0.5, 0.5)
		at(dot, M, 0.5, 0.04, 0.7)
		rbx.Instance.new("UIAspectRatioConstraint").Parent = dot -- keep it square
		dots[i] = dot
	end
	local api = { root = bar }
	function api.render(state: any)
		local list = state and (state.racers or state.order)
		local run = state and (state.phase == "racing" or state.phase == "count")
		if not list or not run or state.result ~= nil then
			bar.Visible = false
			return
		end
		bar.Visible = true
		-- Field order, leader first: players read the stamps through d.prog.
		local field = {}
		for _, e in list do
			local lap, gate = e.lap, e.next
			if e.bot ~= true and d.prog then
				lap, gate = d.prog(e.name) -- RaceLap/RaceNext: server truth
			end
			local entry = { lap = lap or e.lap, next = gate or e.next, u = e.u, place = e.place }
			field[#field + 1] =
				{ u = RaceMinimap.u(entry, S.CHECKPOINTS, S.LAPS), me = e.self == true }
		end
		table.sort(field, function(a: any, b: any)
			return a.u > b.u -- leader first
		end)
		for i = 1, RaceMinimap.RACERS do
			local dot, e = dots[i], field[i]
			dot.Visible = e ~= nil
			if e then
				dot.Position = UDim2.fromScale(M + e.u * (1 - 2 * M), 0.5) -- device-check: ignore (a dot on the strip)
				dot.BackgroundColor3 = k.hex(if e.me then K.premium else K.sky)
				dot.ZIndex = if e.me then 3 else 2
			end
		end
	end
	return api
end

function RaceMinimap.mount(env: any)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Players = game:GetService("Players")
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local strip = RaceMinimap.new({
		rbx = env.rbx,
		theme = require(Sim.Theme),
		phone = require(Framework.device.Device).read().smallScreen,
		layer = env.layers.get("Game"),
		fit = require(Framework.device.Fit).apply,
		slots = require(Sim.Slots),
		S = require(Sim.RaceTrack),
		prog = function(name: string?) -- the player's RaceLap/RaceNext stamps
			local p = name and Players:FindFirstChild(name)
			return p and p:GetAttribute("RaceLap"), p and p:GetAttribute("RaceNext")
		end,
	})
	local last: any = nil
	ReplicatedStorage:WaitForChild("Remotes")
		:WaitForChild("MinigameSync").OnClientEvent
		:Connect(function(state: any)
			if type(state) == "table" and state.id == "race" then
				last = state
				strip.render(last)
			end
		end)
	-- A stamp lands between the 1 s sync pushes: repaint so a gate pass shows at once.
	local me = env.player or Players.LocalPlayer
	for _, attr in { "RaceLap", "RaceNext" } do
		me:GetAttributeChangedSignal(attr):Connect(function()
			strip.render(last)
		end)
	end
	return strip
end

return table.freeze(RaceMinimap)
