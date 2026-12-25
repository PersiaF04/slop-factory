--!strict
-- Shared scaffolding for the kit's flipbook stories (#588): a titled column of
-- labelled sections; `lines` fills a section with text rows. Studio only — the
-- stories never ship in a template place.

local StoryKit = {}

local function flow(parent: Instance, padding: number)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder, layout.Padding = Enum.SortOrder.LayoutOrder, UDim.new(0, padding)
	layout.Parent = parent
end

local function label(parent: Instance, name: string, text: string, order: number)
	local row = Instance.new("TextLabel")
	row.Name, row.Text = name, text
	row.BackgroundTransparency, row.Size = 1, UDim2.new(1, 0, 0, 16)
	row.TextXAlignment, row.LayoutOrder = Enum.TextXAlignment.Left, order
	row.Parent = parent
end

-- A full-width auto-sized sheet; `section(name)` adds a labelled block and returns it.
function StoryKit.sheet(title: string): (GuiObject, (name: string) -> GuiObject)
	local root = Instance.new("Frame")
	root.Name, root.BackgroundTransparency = `Story:{title}`, 1
	root.AutomaticSize, root.Size = Enum.AutomaticSize.Y, UDim2.fromScale(1, 0)
	flow(root, 10)
	local order = 0
	return root,
		function(name: string)
			order += 1
			local block = Instance.new("Frame")
			block.Name, block.BackgroundTransparency = name, 1
			block.AutomaticSize, block.Size = Enum.AutomaticSize.Y, UDim2.fromScale(1, 0)
			block.LayoutOrder = order
			flow(block, 2)
			label(block, "Title", `— {name} —`, 0)
			block.Parent = root
			return block
		end
end

function StoryKit.lines(parent: GuiObject, texts: { string })
	for index, text in texts do
		label(parent, `Row{index}`, text, index)
	end
end

return StoryKit
