--!strict
-- OddsBoard (#1208, part of #1175): the odds board's pure rules. Every paid random item (a zone
-- egg whose currency Robux can buy, the event's critter egg) shows its odds table before the
-- player pays, each row in hundredths of a percent adding up to exactly 100.00%. PolicyService
-- (ArePaidRandomItemsRestricted, the server's EggRestricted attribute) decides what a
-- restricted player sees instead: a zone egg's hatch is replaced by the pick-your-critter
-- direct buys, and an event egg with no direct buy is hidden. The server enforces both; this
-- only lays out what the client shows. `odds` is framework Odds (shared/ cannot reach it).
--
--   local board = OddsBoard.zone(Odds, Config, eggId, luck)
--   OddsBoard.mode(board, restricted) --> "odds" | "direct" | "hidden"

local Rules = require("./Rules")

-- Player-facing copy, LocalizationService-ready: the client formats these, never literals.
local OddsBoard = {}
OddsBoard.TEXT = table.freeze({
	title = "%s odds",
	percent = "%d.%02d%%",
	direct = "Pick your critter",
	directNote = "Hatching is off here: choose the exact critter you want.",
	luck = "Luck ×%s",
	secret = "Secret",
})
-- The thinnest bar a row keeps, so a 0.10% secret still shows a sliver of colour.
OddsBoard.MIN_FILL = 0.04

export type Row = { name: string, hundredths: number, percent: string, fill: number, secret: boolean }
export type Board = { id: string, name: string, paid: boolean, direct: boolean, rows: { Row } }

function OddsBoard.percent(hundredths: number): string
	return string.format(OddsBoard.TEXT.percent, hundredths // 100, hundredths % 100)
end

-- Odds.rows over `weights`, each with its percent text and a bar fill relative to the likeliest
-- row (1 for it, never under MIN_FILL).
local function rows(odds: any, weights: { any }, secret: { [string]: boolean }): { Row }
	local out, top = {}, 1
	for _, row in odds.rows(weights) do
		top = math.max(top, row.hundredths)
		table.insert(out, { name = row.name, hundredths = row.hundredths } :: any)
	end
	for _, row in out do
		row.percent = OddsBoard.percent(row.hundredths)
		row.fill = math.max(OddsBoard.MIN_FILL, row.hundredths / top)
		row.secret = secret[row.name] == true
	end
	return out
end

-- A zone egg's board, by rarity, with this player's luck boost (the odds the server rolls).
-- Restricted players buy its critters directly (RandomPolicy.directPrice), so `direct`.
function OddsBoard.zone(odds: any, config: any, eggId: string, luck: number): Board
	local name = eggId
	for _, egg in Rules.eggs(config) do
		name = if egg.id == eggId then egg.name else name
	end
	local weights = odds.weights(Rules.eggPool(config, eggId).rarities, luck)
	local paid = Rules.isPaid(config, config.egg.currency)
	return { id = eggId, name = name, paid = paid, direct = true, rows = rows(odds, weights, {}) }
end

-- An event critter egg's board (`event.egg`: critters with percentage odds), by critter. Paid
-- when the event's currency sells for Robux; it has no direct buy.
function OddsBoard.event(odds: any, config: any, egg: any, currency: string): Board
	local weights, secret = {}, {}
	for _, critter in egg.critters do
		table.insert(weights, { name = critter.name, weight = critter.odds })
		secret[critter.name] = critter.secret == true
	end
	local paid = Rules.isPaid(config, currency)
	return {
		id = "event",
		name = egg.name,
		paid = paid,
		direct = false,
		rows = rows(odds, weights, secret),
	}
end

-- Every board a game can show at `luck`: each zone egg, then each event's critter egg.
function OddsBoard.all(odds: any, config: any, luck: number): { Board }
	local boards = {}
	for _, egg in Rules.eggs(config) do
		table.insert(boards, OddsBoard.zone(odds, config, egg.id, luck))
	end
	local events = table.clone(config.events or {})
	if config.event then
		table.insert(events, 1, config.event)
	end
	for _, event in events do
		if event.egg then
			table.insert(boards, OddsBoard.event(odds, config, event.egg, event.currency))
		end
	end
	return boards
end

-- What the client shows for a board: its odds and hatch; for a restricted player and a paid
-- egg, the direct buys in its place ("direct") or nothing ("hidden").
function OddsBoard.mode(board: Board, restricted: boolean): "odds" | "direct" | "hidden"
	if not (board.paid and restricted) then
		return "odds"
	end
	return if board.direct then "direct" else "hidden"
end

return OddsBoard
