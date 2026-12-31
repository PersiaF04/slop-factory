--!strict
-- HatchMount (#1140): builds the hatch reveal once (HatchStage on the FX layer, CritterView,
-- HatchMoves, HatchPlayer) and wires it to the engine, so init.client.luau only mounts it and
-- pushes each sync's fresh critters: `HatchMount.mount(env, d).push(cards, autoHatching)`.
-- Skip binds through device/Actions (Enter, gamepad B; the scrim and Skip are the touch
-- targets), the frame hook is PreRender, and a pad's selection lands on Skip.
local CritterCell = require("./CritterCell")
local CritterView = require("./CritterView")
local HatchMoves = require("./HatchMoves")
local HatchPlayer = require("./HatchPlayer")
local HatchStage = require("./HatchStage")
local Motion = require("./Motion")

local HatchMount = {}

HatchMount.ACTION = "HatchSkip"
HatchMount.PUNCH = 3 -- degrees of FOV kick when a rare shell tears
HatchMount.SHAKE = 0.8 -- degrees of screen wobble with it

function HatchMount.mount(env: any, d: any)
	local run, cas = d.game:GetService("RunService"), d.game:GetService("ContextActionService")
	local rbx = table.clone(env.rbx) -- every global the hatch modules read: env.rbx's and d.rbx's (#1425)
	for k, v in d.rbx do
		rbx[k] = v
	end
	local function load(module: any): any -- a ModuleScript in play, the module itself in specs
		return if type(module) == "table" then module else require(module) :: any
	end
	local theme, rules = load(d.sim.Theme), load(d.sim.HatchReveal)
	local phone = d.device.read().smallScreen
	local text = { skip = d.text.hatchSkip, ok = d.text.hatchOk }
	local models = d.game:GetService("ReplicatedStorage"):FindFirstChild("PetMeshes")
	local look = { rbx = rbx, theme = theme, layer = d.layer, place = d.place, phone = phone }
	look.skipText, look.cue = text.skip, env.rarityCue -- cue: the cells' colour-blind patterns
	local stage = HatchStage.new(look)
	local view = CritterView.new({ rbx = rbx, fx = env.fx, models = models })
	local moves = HatchMoves.new({
		rbx = rbx,
		stage = stage,
		motion = env.motion,
		view = view,
		rules = rules,
		text = text,
		sfx = d.sfx,
		portrait = function(): boolean
			local size = d.game.Workspace.CurrentCamera.ViewportSize
			return size.Y > size.X
		end,
		punch = function()
			env.camera.punch(HatchMount.PUNCH)
			env.camera.shake(HatchMount.SHAKE)
		end,
		cell = function(opts: any): any
			opts.tag.rarity = opts.tag.word -- the colour-blind pattern for this rarity (#1196)
			return (CritterCell.new(look, opts))
		end,
	})
	local Enum = rbx.Enum
	local hatch = HatchPlayer.new({
		rules = rules,
		stage = stage,
		motion = env.motion,
		moves = moves,
		presets = Motion.HATCH,
		text = text,
		rare = HatchMoves.rare,
		fast = function(): boolean
			return d.player:GetAttribute("FastHatch") == true
		end,
		report = function(skipped: boolean) -- the HatchSeen funnel (server: analytics only)
			local seen = d.remotes:FindFirstChild("HatchSeen")
			if seen then
				seen:FireServer(skipped)
			end
		end,
		toast = d.toast,
		on = d.on or function(node: any, event: string, fn: () -> ())
			node[event]:Connect(fn) -- the stage lives as long as the client: never disconnected
		end,
		onStep = function(fn: (number) -> ()): () -> ()
			local c = run.PreRender:Connect(fn)
			return function()
				c:Disconnect()
			end
		end,
		bindSkip = function(skip: () -> ()): () -> ()
			d.actions.bind(cas, HatchMount.ACTION, {
				title = text.skip,
				keyboard = { Enum.KeyCode.Return },
				gamepad = { Enum.KeyCode.ButtonB },
				menu = true, -- the scrim and Skip are the touch targets
			}, function(state: any)
				if state == Enum.UserInputState.Begin then
					skip()
				end
			end)
			return function()
				d.actions.unbind(cas, HatchMount.ACTION)
			end
		end,
		focus = function(button: any)
			if d.device.read().gamepad then
				d.game:GetService("GuiService").SelectedObject = button
			end
		end,
	})
	-- Own pulls skip the server-wide banner while a card is up: FxPool has one viewport, and
	-- the reveal's spin is the better seat for your own critter (RewardToast follows the sync).
	local api = { push = hatch.push }
	function api.banner(event: any): boolean
		return not (stage.root.Visible and event.player == d.player.DisplayName)
	end
	return table.freeze(api)
end

return table.freeze(HatchMount)
