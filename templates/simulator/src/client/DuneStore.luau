--!strict
-- The dune HUD's shop card (#1017): the Dune Critter Egg's odds (shown, as for any random item),
-- pity and hatch-1/3, then the dune kites to buy, equip or put away. Buttons only send intents.
local DuneStore = {}

export type Deps = {
	cards: any, -- DuneCards.start's: card, row, toggle
	hud: any, -- DuneHud.start's: pill
	rules: any,
	event: any, -- the dune event
	slots: any,
	remotes: any,
	player: any,
	onAttr: (player: any, name: string, fn: () -> ()) -> (),
	bind: (button: any, fn: () -> ()) -> (),
}

function DuneStore.start(deps: Deps): any
	local rules, event, cards, player = deps.rules, deps.event, deps.cards, deps.player
	local text, egg, currency = rules.DUNE_TEXT, deps.event.egg, deps.event.currency
	local shop = cards.card("Shop")
	local function fire(name: string, ...: any)
		deps.remotes:WaitForChild(name):FireServer(...)
	end
	local function price(n: number): string
		return `{rules.abbreviate(n)} {currency}`
	end
	local function render()
		for _, child in shop:GetChildren() do
			if child:IsA("Frame") and child.Name ~= "Close" then
				child:Destroy()
			end
		end
		local i = 0
		local function row(line: string, action: string?, fn: (() -> ())?)
			i += 1
			cards.row(shop, i, line, action, fn)
		end
		row(text.oddsTitle)
		for _, critter in egg.critters do
			row(string.format(text.odds, critter.name, critter.odds, critter.power))
		end
		local floor = egg.pity.atLeast
		for _, critter in egg.critters do
			floor = if critter.id == egg.pity.atLeast then critter.name else floor
		end
		local left = player:GetAttribute("EventPity") or egg.pity.every
		row(string.format(text.pity, egg.pity.every, floor, left))
		if left <= 1 then -- the next roll is only among the pity critter and rarer, reweighted
			local from, total, parts = false, 0, {}
			for _, critter in egg.critters do
				from = from or critter.id == egg.pity.atLeast
				total += if from then critter.odds else 0
			end
			from = false
			for _, critter in egg.critters do
				from = from or critter.id == egg.pity.atLeast
				if from then
					table.insert(
						parts,
						`{critter.name} {math.floor(critter.odds / total * 1000 + 0.5) / 10}%`
					)
				end
			end
			row(string.format(text.pityOdds, table.concat(parts, " · ")))
		end
		row(string.format(text.hatchOne, price(egg.cost)), text.hatchGo, function()
			fire("HatchEventEgg", false)
		end)
		row(string.format(text.hatchThree, price(egg.triple)), text.hatchGo, function()
			fire("HatchEventEgg", true)
		end)
		local owned = string.split(player:GetAttribute("EventKites") or "", ",")
		local flying = player:GetAttribute("EventKite")
		for _, kite in event.kites do
			local mine, up = table.find(owned, kite.id) ~= nil, flying == kite.id
			local line =
				`{string.format(text.kite, kite.name, kite.bonus)} · {kite.perk} · {price(
					kite.cost
				)}`
			local action = if up then text.flying elseif mine then text.equip else text.buy
			row(line, action, function()
				if mine then
					fire("EquipEventKite", if up then nil else kite.id)
				else
					fire("BuyEventKite", kite.id)
				end
			end)
		end
	end
	for _, attr in { "EventKites", "EventKite", "EventPity" } do
		deps.onAttr(player, attr, render)
	end
	render()
	local button = deps.hud.pill("ShopButton", deps.slots.duneShop, "#8c5a2b", nil, "shop")
	button.Text = text.shop
	deps.bind(button, function()
		cards.toggle(shop)
	end)
	return { shop = shop, render = render }
end

return DuneStore
