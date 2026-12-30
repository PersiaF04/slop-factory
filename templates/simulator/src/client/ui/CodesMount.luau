--!strict
-- CodesMount (#1211): puts the Codes panel in its menu card: the code ticket (CodeTicket),
-- the redeemed stub strip (CodeStubs) the ticket feeds, and, when the spec pays one, the
-- group card (GroupCard). It wires their signals, pcall'd remote calls and Roblox's join
-- prompt; opening the card logs the funnel. The server decides every reward. One connection
-- each, made once for the session (the HUD never resets on spawn).
--
--   require(script.ui.CodesMount).mount(env, { card = codesCard, list = codesList })

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CodesMount = {}

function CodesMount.mount(env: any, o: { card: any, list: any })
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local funnel = remotes:WaitForChild("CodesFunnel") :: RemoteEvent
	local Config = require(ReplicatedStorage.Simulator.Config) :: any
	local desk = require(ReplicatedStorage.Simulator.CodeDesk) :: any
	local Device = require(ReplicatedStorage.Framework.device.Device) :: any
	local player = Players.LocalPlayer
	local view = {
		rbx = env.rbx,
		theme = require(ReplicatedStorage.Simulator.Theme),
		motion = env.motion,
		fx = env.fx,
		phone = Device.read().smallScreen,
	}
	local function bind(inst: any, signal: string, fn: (...any) -> ()): () -> ()
		local source = if signal == "Text"
			then inst:GetPropertyChangedSignal("Text")
			else inst[signal]
		local c = source:Connect(fn)
		return function()
			c:Disconnect()
		end
	end
	local function invoke(remote: any, ...: any): any
		local ok, reply = pcall(remote.InvokeServer, remote, ...)
		return if ok then reply else nil -- the panel reads nil as "try again"
	end
	local redeem = remotes:WaitForChild("RedeemCode")
	local stubs = (require(script.Parent.CodeStubs) :: any).new(view, { desk = desk })
	stubs.frame.LayoutOrder, stubs.frame.Parent = 2, o.list
	local ticket = (require(script.Parent.CodeTicket) :: any).new(view, {
		desk = desk,
		config = Config,
		icons = require(ReplicatedStorage.Simulator.Icons),
		bind = bind,
		redeem = function(code: string)
			return invoke(redeem, code)
		end,
		redeemed = stubs.add,
		spawn = task.spawn,
	})
	ticket.frame.LayoutOrder, ticket.frame.Parent = 1, o.list

	task.spawn(function() -- the group card waits on its remote, off the mount path
		local spec = Config.social and Config.social.groupReward
		local owner = if game.CreatorType == Enum.CreatorType.Group then "Group" else "User"
		local groupId = desk.groupId(spec, owner, game.CreatorId)
		local claim = groupId and remotes:WaitForChild("ClaimGroupReward", 10)
		if claim then
			local group = (require(script.Parent.GroupCard) :: any).new(view, {
				desk = desk,
				icons = require(ReplicatedStorage.Simulator.Icons),
				prize = spec,
				bind = bind,
				claim = function()
					return invoke(claim)
				end,
				join = function()
					funnel:FireServer("join")
					pcall(GroupService.PromptJoinAsync, GroupService, groupId)
				end,
				member = function()
					local ok, yes = pcall(player.IsInGroup, player, groupId)
					return if ok then yes else nil
				end,
				claimed = function()
					return player:GetAttribute("GroupClaimed") == true
				end,
				spawn = task.spawn,
			})
			group.frame.LayoutOrder, group.frame.Parent = 3, o.list
			player:GetAttributeChangedSignal("GroupClaimed"):Connect(group.refresh)
		end
	end)
	o.card:GetPropertyChangedSignal("Visible"):Connect(function()
		if o.card.Visible then
			funnel:FireServer("open")
		end
	end)
end

return table.freeze(CodesMount)
