--!strict
-- Overhead titles (#888): an earned title floats above a player's head as "[Title]". The
-- server already stamps the attributes — RebirthTitle for the rebirth ladder (RebirthPerks),
-- EventTitle for an event quest's title reward — so this only reads them: EventTitle wins
-- when both are set, since an event quest is the harder earn. One BillboardGui per character,
-- rebuilt on respawn; no gui while a player has earned nothing. Deps keep it Lune-testable.
local OverheadTitles = {}

OverheadTitles.ATTRS = { "EventTitle", "RebirthTitle" } -- first set wins

-- The title a player shows: the first non-empty attribute in ATTRS order, else nil.
function OverheadTitles.titleOf(get: (attr: string) -> any): string?
	for _, attr in OverheadTitles.ATTRS do
		local value = get(attr)
		if type(value) == "string" and value ~= "" then
			return value
		end
	end
	return nil
end

function OverheadTitles.textOf(title: string?): string
	return if title then `[{title}]` else ""
end

function OverheadTitles.mount(
	deps: {
		rbx: any,
		players: any, -- Players service
		theme: any,
		font: any, -- Enum.Font for the label
	}
)
	local rbx = deps.rbx
	local UDim2 = rbx.UDim2 -- device-check: ignore (world UI: sized inside a BillboardGui)

	local function dress(head: any, player: any)
		local gui = rbx.Instance.new("BillboardGui")
		gui.Name, gui.AlwaysOnTop = "OverheadTitle", false
		gui.Size, gui.StudsOffsetWorldSpace = UDim2.new(8, 0, 1, 0), rbx.Vector3.new(0, 2.2, 0)
		gui.Adornee = head
		local label = rbx.Instance.new("TextLabel")
		label.Name, label.Size, label.BackgroundTransparency = "Title", UDim2.fromScale(1, 1), 1
		label.TextScaled, label.Font = true, deps.font
		label.TextColor3, label.TextStrokeTransparency = rbx.Color3.fromHex(deps.theme.accent), 0
		label.Parent = gui

		local function refresh()
			label.Text = OverheadTitles.textOf(OverheadTitles.titleOf(function(attr)
				return player:GetAttribute(attr)
			end))
			gui.Enabled = label.Text ~= ""
		end
		for _, attr in OverheadTitles.ATTRS do
			player:GetAttributeChangedSignal(attr):Connect(refresh)
		end
		refresh()
		gui.Parent = head
	end

	local function watch(player: any)
		local function onCharacter(character: any)
			local head = character:WaitForChild("Head", 10)
			if head then
				dress(head, player)
			end
		end
		player.CharacterAdded:Connect(onCharacter)
		if player.Character then
			onCharacter(player.Character)
		end
	end

	for _, player in deps.players:GetPlayers() do
		watch(player)
	end
	deps.players.PlayerAdded:Connect(watch)
end

return OverheadTitles
