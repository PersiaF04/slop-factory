--!strict
-- OddsShelf (#1208, part of #1175): the shop's odds, on OddsCards. The shown zone egg's card
-- (first, above its direct buys) and, while the event runs, the event critter egg's card
-- (last), each with its pity line on its foot. Both are built once and only retextured by shelf.refresh, so the shop's
-- own refresh, which rebuilds its rows, must keep them (shelf.owns).
--
--   local shelf = OddsShelf.mount({ rbx = rbx, Theme = Theme, motion = motion, phone = phone,
--     Odds = Odds, OddsBoard = OddsBoard, config = Config, colour = RewardFx.rarityColour,
--     parent = oddsSection })
--   shelf.refresh(eggId, luck, { restricted = r, eventOn = on, feet = { zone = s, event = s } })
local OddsCard = require("./OddsCard")
local OddsShelf = {}
OddsShelf.ORDER = { zone = -1, event = 1000 } -- LayoutOrder: around the shop's own odds rows

function OddsShelf.mount(d: any): any
	local Odds, OddsBoard, config = d.Odds, d.OddsBoard, d.config
	local ladder: { any } = {} -- the event egg's rows, commonest first: its colours by rank
	local function card(rarities: { any }?, order: number): any
		local c = OddsCard.new({
			rbx = d.rbx,
			Theme = d.Theme,
			Text = OddsBoard.TEXT,
			motion = d.motion,
			phone = d.phone,
			tint = function(row: any): string -- a rarity's colour; an event critter's by rank
				return d.colour(rarities or ladder, row.name)
			end,
		})
		c.root.LayoutOrder, c.root.Parent = order, d.parent
		return c
	end
	local zone = card(config.collection.rarities, OddsShelf.ORDER.zone)
	local event = card(nil, OddsShelf.ORDER.event)

	local shelf = {}
	function shelf.owns(node: any): boolean
		return node == zone.root or node == event.root
	end
	-- `feet`: each card's pity line (Rules.PITY_TEXT, TEMPEST_TEXT.pity), shown under its rows.
	function shelf.refresh(eggId: string, luck: number, s: any)
		local board = OddsBoard.zone(Odds, config, eggId, luck)
		board.foot = s.feet.zone
		zone.set(board, OddsBoard.mode(board, s.restricted), luck)
		local egg = config.event and config.event.egg
		if not (egg and s.eventOn) then
			event.root.Visible = false
			return
		end
		local eventBoard = OddsBoard.event(Odds, config, egg, config.event.currency)
		ladder, eventBoard.foot = eventBoard.rows, s.feet.event
		event.set(eventBoard, OddsBoard.mode(eventBoard, s.restricted), 1)
	end
	return shelf
end

return OddsShelf
