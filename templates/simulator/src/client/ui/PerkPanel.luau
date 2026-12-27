--!strict
-- PerkPanel (#1179): mounts the perk tree in the Perks card. PerkTreeView's strip and the
-- PerkTip tooltip go first in the card's list, above the passes. Taps ask the server
-- (BuyPerk) and the Perk_<id> attributes it sets, or a move in the tree currency's balance,
-- repaint the tree; a granted level bursts its kite. A spec with no perkTree mounts nothing.
--
--   require(script.ui.PerkPanel).mount(env, { config = Config, list = perksList, have = have })

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local PerkPanel = {}

function PerkPanel.mount(env: any, o: { config: any, list: any, have: (string) -> number }): any?
	local tree = o.config.perkTree
	if not tree then
		return nil
	end
	local player, ui = Players.LocalPlayer, script.Parent
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local Device = require(ReplicatedStorage.Framework.device.Device) :: any
	local deps: any = {
		rbx = table.clone(env.rbx), -- plus Font, below
		theme = require(ReplicatedStorage.Simulator.Theme) :: any,
		tree = require(ReplicatedStorage.Simulator.PerkTree) :: any,
		kite = require(ui.PerkKite) :: any,
		strings = require(ui.PerkStrings) :: any,
		motion = env.motion,
		fx = env.fx,
		phone = Device.read().smallScreen,
		abbreviate = (require(ReplicatedStorage.Simulator.Rules) :: any).abbreviate,
	}
	deps.rbx.Font = Font
	function deps.onTap(button: any, fn: () -> ())
		local c = button.Activated:Connect(fn)
		return function()
			c:Disconnect()
		end
	end
	function deps.ask(id: string) -- the server decides; a place without the tree ignores it
		local buyPerk = remotes:FindFirstChild("BuyPerk") :: RemoteEvent?
		if buyPerk then
			buyPerk:FireServer(id)
		end
	end
	function deps.balance(): number
		return o.have(tree.currency)
	end
	function deps.level(id: string): number
		return (player:GetAttribute(`Perk_{id}`) :: number?) or 0
	end
	local tip = (require(ui.PerkTip) :: any).new(deps)
	deps.onSelect = tip.show
	local view = (require(ui.PerkTreeView) :: any).new(deps, o.config)
	view.frame.LayoutOrder, tip.frame.LayoutOrder = -2, -1
	view.frame.Parent, tip.frame.Parent = o.list, o.list
	player.AttributeChanged:Connect(function(name)
		if string.sub(name, 1, 5) == "Perk_" then
			view.refresh()
		end
	end)
	task.spawn(function() -- the balance: repaint affordability whenever it moves
		local value = player:WaitForChild("leaderstats"):WaitForChild(tree.currency) :: IntValue
		value.Changed:Connect(view.refresh)
		view.refresh()
	end)
	return view
end

return PerkPanel
