--!strict
-- RebirthMount (#1145): puts the rebirth ceremony (client/ui/RebirthFold) on the Transition
-- layer and decides when it plays: only a rebirth the player asked for in the last few
-- seconds (shared/RebirthFold.shouldPlay), never a save load or place hop. Return / B skip it,
-- bound only while it shows. The server decides the rebirth; this only shows it.
--
--   env.rebirthFold = require(script.ui.RebirthMount).mount(env)
--   env.rebirthFold.asked()               -- as the Rebirth remote fires
--   env.rebirthFold.climb(before, after)  -- on every Rebirths attribute change

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RebirthMount = {}

function RebirthMount.mount(env: any)
	local Config = require(ReplicatedStorage.Simulator.Config) :: any
	local Rules = require(ReplicatedStorage.Simulator.Rules) :: any
	local RebirthFold = require(ReplicatedStorage.Simulator.RebirthFold)
	local Actions = require(ReplicatedStorage.Framework.device.Actions) :: any
	local Device = require(ReplicatedStorage.Framework.device.Device) :: any
	local card = require(script.Parent.RebirthFold).new({
		rbx = env.rbx,
		motion = env.motion,
		fx = env.fx,
		camera = env.camera,
		delay = task.delay,
		connect = function(skipTarget, fn)
			skipTarget.Activated:Connect(fn)
		end,
	}, {
		theme = require(ReplicatedStorage.Simulator.Theme),
		rules = RebirthFold,
		phone = Device.read().smallScreen,
	})
	card.root.Parent = env.layers.get("Transition")
	local function bindSkip(skip: () -> ())
		Actions.bind(ContextActionService, "RebirthFoldSkip", {
			title = RebirthFold.TEXT.skip,
			keyboard = { Enum.KeyCode.Return },
			gamepad = { Enum.KeyCode.ButtonB },
			menu = true, -- the sheet itself is the touch target
		}, function(state)
			if state == Enum.UserInputState.Begin then
				skip()
			end
		end)
		return function()
			Actions.unbind(ContextActionService, "RebirthFoldSkip")
		end
	end
	local askedAt: number? = nil
	return table.freeze({
		asked = function()
			askedAt = os.clock()
		end,
		climb = function(from: number?, to: number?)
			if not RebirthFold.shouldPlay(from, to, askedAt, os.clock()) then
				return
			end
			local now = to :: number
			local rung = RebirthFold.rung(Config, from :: number, now)
			askedAt = nil -- one ask, one ceremony
			card.play(
				RebirthFold.plan({
					to = now,
					multiplier = Rules.times(Rules.rebirthMultiplier(Config, now)),
					currency = Config.train.currency,
					perk = rung and Rules.perkLine(rung),
				}),
				bindSkip
			)
		end,
	})
end

return RebirthMount
