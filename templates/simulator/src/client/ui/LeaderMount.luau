--!strict
-- LeaderMount (#1210): puts the leaderboards card (LeaderPanel) in its menu card. Replies on
-- LeaderboardSync fill it; opening the card (its menu button, L or ButtonX) shows the board
-- on top and asks the server only when that board's reply is stale. The server decides every
-- score; this only asks and draws. One connection each, made once for the session.
--
--   require(script.ui.LeaderMount).mount(env, { card = boardCard, list = boardList })

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LeaderMount = {}

function LeaderMount.mount(env: any, o: { card: any, list: any, toggle: () -> () }): any
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local request = remotes:WaitForChild("LeaderboardRequest") :: RemoteEvent
	local sync = remotes:WaitForChild("LeaderboardSync") :: RemoteEvent
	local Device = require(ReplicatedStorage.Framework.device.Device) :: any
	local Actions = require(ReplicatedStorage.Framework.device.Actions) :: any
	local logic = require(ReplicatedStorage.Simulator.HubBoards) :: any
	local panel = (require(script.Parent.LeaderPanel) :: any).new(env, {
		logic = logic,
		theme = require(ReplicatedStorage.Simulator.Theme) :: any,
		rows = require(script.Parent.LeaderRows) :: any,
		phone = Device.read().smallScreen,
		abbreviate = (require(ReplicatedStorage.Simulator.Rules) :: any).abbreviate,
		tap = function(button: any, fn: () -> ())
			button.Activated:Connect(fn)
		end,
		ask = function(boardId: string)
			request:FireServer(boardId, 1)
		end,
		now = os.clock,
		delay = function(seconds: number, fn: () -> ())
			task.delay(seconds, fn)
		end,
	})
	panel.root.Parent = o.list
	sync.OnClientEvent:Connect(panel.show)
	o.card:GetPropertyChangedSignal("Visible"):Connect(function()
		if o.card.Visible then
			panel.open()
		end
	end)
	Actions.bind(ContextActionService, "LeaderboardsMenu", {
		title = logic.TEXT.title,
		keyboard = { Enum.KeyCode.L },
		gamepad = { Enum.KeyCode.ButtonX },
		menu = true,
	}, function(state: any)
		if state == Enum.UserInputState.Begin then -- the press only: the release would close it
			o.toggle()
		end
	end)
	return panel
end

return LeaderMount
