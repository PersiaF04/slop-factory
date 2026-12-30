--!strict
-- AtlasMount (#1756 E2): the Sky Atlas card. The map (ui/AtlasMap) fills it; an open node's
-- tap shows its level card (ui/AtlasLevelCard), whose Play names only the level on AtlasPlay
-- (the server checks it and moves the player; the GoReply toast says why not). AtlasSync
-- { at, stars by tostring(n) } repaints; AtlasHello asks for the first paint.
local AtlasMount = {}

-- The live game's side: remotes, Config's episodes and the menu's art.
function AtlasMount.roblox(env: any): any
	local RS = game:GetService("ReplicatedStorage")
	local remotes = RS:WaitForChild("Remotes")
	local panel = (require(script.Parent.MinigamesPanel) :: any).roblox(env)
	local config = require(RS.Simulator.Config) :: any
	return {
		Theme = require(RS.Simulator.Theme),
		Atlas = (require(RS.Simulator.AtlasEpisodes) :: any).new(config.atlas),
		list = require(RS.Simulator.MinigameList),
		abbreviate = (require(RS.Simulator.Rules) :: any).abbreviate,
		icon = panel.icon,
		tap = panel.tap,
		size = function(): (number, number)
			local view = (workspace.CurrentCamera :: Camera).ViewportSize
			return view.X, view.Y
		end,
		play = function(n: number)
			(remotes:WaitForChild("AtlasPlay") :: RemoteEvent):FireServer(n)
		end,
		hello = function()
			(remotes:WaitForChild("AtlasHello") :: RemoteEvent):FireServer()
		end,
		synced = function(fn: (payload: any) -> ())
			(remotes:WaitForChild("AtlasSync") :: RemoteEvent).OnClientEvent:Connect(fn)
		end,
	}
end

function AtlasMount.mount(env: any, o: { card: any, list: any }, d: any?): any
	local live = d or AtlasMount.roblox(env)
	local rbx, tokens, view = env.rbx, live.Theme.base, live.Atlas
	local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
	local map = (require("./AtlasMap") :: any).mount({
		rbx = rbx,
		Theme = live.Theme,
		tokens = tokens,
		Atlas = view,
		seed = view.seed,
		icon = live.icon,
		tap = live.tap,
		layer = o.list.Parent, -- beside the card's list, which the map replaces
	})
	map.root.Size = UDim2.fromScale(1, 1)
	o.list.Visible = false
	local card = (require("./AtlasLevelCard") :: any).new({
		rbx = rbx,
		tokens = tokens,
		Theme = live.Theme,
		Atlas = view,
		abbreviate = live.abbreviate,
		list = live.list,
		icon = live.icon,
		tap = live.tap,
		layer = o.card,
	})
	card.root.AnchorPoint = Vector2.new(0.5, 0.5)
	card.root.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (centred in the card Slots.panel places)
	card.root.ZIndex, card.root.Visible = 20, false
	local stars: { [number]: number } = {}
	local picked = 1
	map.onPick(function(n: number)
		picked = n
		card.fit(live.size())
		card.set(view.level(n), { stars = stars[n] or 0, held = stars[n] or 0 })
		card.root.Visible = true
	end)
	card.onPlay(function()
		card.root.Visible, o.card.Visible = false, false -- the player is on their way
		live.play(picked)
	end)
	live.synced(function(payload: any) -- each sync brings the next level's kite into view
		stars = {}
		for key, k in payload.stars or {} do
			stars[tonumber(key) :: number] = k
		end
		map.set({ at = payload.at, stars = stars })
		map.scrollTo(payload.at)
	end)
	live.hello()
	return { map = map, card = card }
end

-- The Play card's Sky Atlas button and the card it toggles, from init's list, button and roots.
function AtlasMount.card(env: any, kit: any, at: any): any
	local RS = game:GetService("ReplicatedStorage")
	local Panels = require(RS.Framework.Panels) :: any
	local text = (require(RS.Simulator.Rules) :: any).MENU_TEXT.atlas
	local card, body = kit.list(text, kit.hue)
	kit.roots.atlas = card
	kit.button(text, at, function()
		Panels.toggle(kit.roots, "atlas")
	end, kit.hue)
	return AtlasMount.mount(env, { card = card, list = body })
end

return table.freeze(AtlasMount)
