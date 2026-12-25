--!strict
-- Collection and status screens (#295 part 21): the collection index, the profile card
-- other players see in-world, and the leaderboard panel that always shows your own rank.
-- Pure view models; strings come from StatusScreens.TEXT for the string table.

export type Item = { id: string, name: string, rarity: string }
export type Set_ = { name: string, items: { Item }, bonus: string? }
export type Entry = { name: string, score: number }

local StatusScreens = {}

StatusScreens.TEXT = {
	hidden = "???", -- a silhouette's stand-in name until the item is owned
	count = "%d/%d",
	percent = "%d%%",
	gap = "%d to go", -- points behind the rank above
	top = "You're at the top!",
	board = "%d to the board", -- points short of the last visible spot
	rank = "Rank %s",
	title = '"%s"',
}

-- One index row per set: silhouette for unowned items, completion % and the bonus preview.
function StatusScreens.index(sets: { Set_ }, owned: { [string]: boolean })
	local rows = {}
	for _, set in sets do
		local entries, have = {}, 0
		for _, item in set.items do
			local got = owned[item.id] == true
			have += if got then 1 else 0
			table.insert(entries, {
				text = if got then item.name else StatusScreens.TEXT.hidden,
				rarity = item.rarity,
				silhouette = not got,
			})
		end
		table.insert(rows, {
			name = set.name,
			count = string.format(StatusScreens.TEXT.count, have, #set.items),
			percent = if #set.items > 0 then math.floor(have / #set.items * 100 + 0.5) else 100,
			bonus = set.bonus,
			entries = entries,
		})
	end
	return rows
end

-- The card other players see: rank, rarest items and the earned title.
function StatusScreens.profile(
	player: { name: string, rank: string, title: string?, rarest: { Item }? }
)
	local rarest = {}
	local items: { Item } = player.rarest or {}
	for _, item in items do
		table.insert(rarest, `{item.name} ({item.rarity})`)
	end
	return {
		name = player.name,
		rank = string.format(StatusScreens.TEXT.rank, player.rank),
		title = player.title and string.format(StatusScreens.TEXT.title, player.title) or nil,
		rarest = rarest,
	}
end

-- A leaderboard panel: the top rows plus your own row pinned underneath, always —
-- on the board it shows the gap to the next rank, off it the points to reach the board.
function StatusScreens.board(entries: { Entry }, me: { name: string, score: number })
	local rows, mine = {}, nil
	for rank, entry in entries do
		table.insert(rows, { rank = rank, name = entry.name, score = entry.score })
		if entry.name == me.name then
			mine = rank
		end
	end
	local gap
	if mine == nil then
		gap = if #entries > 0
			then string.format(StatusScreens.TEXT.board, entries[#entries].score - me.score + 1)
			else StatusScreens.TEXT.top
	elseif mine == 1 then
		gap = StatusScreens.TEXT.top
	else
		gap = string.format(StatusScreens.TEXT.gap, entries[mine - 1].score - me.score)
	end
	return { rows = rows, me = { rank = mine, score = me.score, gap = gap } }
end

return StatusScreens
