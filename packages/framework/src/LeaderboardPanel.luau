--!strict
-- Client leaderboard panel (#323): a button opens a panel with one tab per configured
-- board; the tab fires `LeaderboardRequest` and the `LeaderboardSync` reply fills the
-- rows — top page, then the caller's own row when off the page. Opened by touch or a
-- device/Actions binding. Roblox globals go through .ui so specs mount fake Instances.

local LeaderboardPanel = {}

LeaderboardPanel.STRINGS = {
	open = "Ranks",
	title = "Leaderboards",
	you = "You",
	empty = "No scores yet",
}

export type Board = { id: string, title: string }
export type Config = { boards: { Board }, openKey: string?, openPad: string? }
export type Host = { gui: any, cas: any? }

-- Every Roblox global the panel needs, swappable in specs.
LeaderboardPanel.ui = {
	scale = function(x: number, y: number)
		return (UDim2 :: any).fromScale(x, y)
	end,
	udim = function(x: number, y: number)
		return (UDim :: any).new(x, y)
	end,
	vec = function(x: number, y: number)
		return (Vector2 :: any).new(x, y)
	end,
	enum = function(set: string, name: string)
		return (Enum :: any)[set][name]
	end,
	make = function(className: string, props: { [string]: any }, parent: any): any
		local node = (Instance :: any).new(className)
		for key, value in props do
			node[key] = value
		end
		node.Parent = parent
		return node
	end,
	clear = function(parent: any)
		for _, child in parent:GetChildren() do
			child:Destroy()
		end
	end,
}

-- Row labels for a sync payload: the page's entries, then the caller's own row marked
-- `you` when it did not make the page.
function LeaderboardPanel.rows(payload: any): { string }
	local strings = LeaderboardPanel.STRINGS
	local mine = payload.mine
	local texts, onPage = {}, false
	for _, entry in payload.entries or {} do
		table.insert(texts, `#{entry.rank}  {entry.userId}  {entry.score}`)
		if mine and entry.userId == mine.userId then
			onPage = true
		end
	end
	if #texts == 0 then
		texts[1] = strings.empty
	end
	if mine and not onPage then
		table.insert(texts, `{strings.you} #{mine.rank}  {mine.score}`)
	end
	return texts
end

return LeaderboardPanel
