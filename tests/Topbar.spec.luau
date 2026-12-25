local fs = require("@lune/fs")
local Cues = require("../packages/framework/src/Cues")
local Topbar = require("../packages/framework/src/Topbar")

local MENUS = {
	{ id = "menu:shop", label = "Shop", open = function() end },
	{ id = "menu:index", label = "Index", open = function() end },
}

-- A TopbarPlus Icon stand-in that keeps a notice count and its selected handler.
local FakeIcon = {}
function FakeIcon.new()
	local icon = { notices = 0, endNotices = {} }
	function icon:setLabel(text)
		self.label = text
	end
	function icon:setImage(id)
		self.image = id
	end
	function icon:oneClick(on)
		self.oneClicked = on
	end
	function icon:bindEvent(name, fn)
		self[name] = fn
	end
	function icon:notify(clear)
		assert(clear == self.endNotices, "notices clear only through clearNotices")
		self.notices += 1
	end
	function icon:clearNotices()
		self.notices = 0
	end
	return icon
end

return function(t)
	t.test("counts are the visible cues per menu, capped by Cues", function()
		local state = Cues.new()
		local cues = {
			Cues.dot("a", "menu:index"),
			Cues.dot("b", "menu:index"),
			Cues.upgrade("menu:shop"),
			Cues.dot("c", "menu:index"),
			Cues.dot("d", "menu:elsewhere"),
		}
		local counts = Topbar.counts(state, cues, MENUS)
		t.expect(counts["menu:shop"] == 1, "the upgrade pulse outranks the dots")
		t.expect(counts["menu:index"] == 2, "never more than Cues.MAX_VISIBLE in all")
		t.expect(counts["menu:elsewhere"] == nil, "a menu with no icon gets no count")
	end)

	t.test("opening a menu acts on all its cues, shown or not", function()
		local state = Cues.new()
		local cues = { Cues.dot("a", "menu:index"), Cues.dot("b", "menu:index") }
		Topbar.opened(state, cues, "menu:index")
		t.expect(Topbar.counts(state, cues, MENUS)["menu:index"] == 0)
		table.insert(cues, Cues.dot("new", "menu:index"))
		t.expect(Topbar.counts(state, cues, MENUS)["menu:index"] == 1, "a new entry dots again")
	end)

	t.test("mounted icons show the counts and clear on open", function()
		local state, opened = Cues.new(), {}
		local cues = { Cues.dot("a", "menu:index"), Cues.upgrade("menu:shop") }
		local menus = table.clone(MENUS)
		menus[2] = {
			id = "menu:index",
			label = "Index",
			image = 123,
			open = function()
				table.insert(opened, "index")
			end,
		}
		local mounted = Topbar.mount(FakeIcon, menus, state, function()
			return cues
		end)
		local index = mounted.icons["menu:index"]
		t.expect(index.label == "Index" and index.image == 123 and index.oneClicked)
		t.expect(index.notices == 1 and mounted.icons["menu:shop"].notices == 1)
		index.selected()
		t.expect(opened[1] == "index" and index.notices == 0, "opening clears its count")
		t.expect(mounted.icons["menu:shop"].notices == 1, "other menus keep theirs")
		table.insert(cues, Cues.dot("b", "menu:index"))
		mounted.sync()
		t.expect(index.notices == 1, "sync shows what arrived since")
	end)

	t.test("simulator mounts the index and daily icons over the vendored TopbarPlus", function()
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(string.find(client, "require(ReplicatedStorage.Vendor.TopbarPlus)", 1, true))
		t.expect(string.find(client, "Topbar.mount(\n\tTopbarPlus,", 1, true), "mounted over it")
		for _, menu in { "menu:index", "menu:daily" } do
			t.expect(string.find(client, `id = "{menu}"`, 1, true), `{menu} icon`)
		end
		local project = fs.readFile("templates/simulator/default.project.json")
		t.expect(string.find(project, "../../vendor/TopbarPlus", 1, true), "the place carries it")
	end)
end
