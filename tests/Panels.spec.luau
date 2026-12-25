-- Panels (#722): every menu panel starts closed and at most one is open at a time.
local Panels = require("../packages/framework/src/Panels")

return function(t)
	t.test("panels start closed; opening one by any route closes the others", function()
		local watchers = {}
		local roots = { shop = { Visible = true }, pets = { Visible = true }, daily = {} }
		Panels.exclusive(roots, function(root, fn)
			watchers[root] = fn
		end)
		t.expect(not roots.shop.Visible and not roots.pets.Visible and not roots.daily.Visible)
		Panels.toggle(roots, "shop")
		t.expect(roots.shop.Visible and not roots.pets.Visible, "the menu opens one")
		roots.daily.Visible = true -- a key or gamepad binding opened it
		watchers[roots.daily]()
		t.expect(roots.daily.Visible and not roots.shop.Visible, "the binding closes the rest")
		Panels.toggle(roots, "daily")
		t.expect(not roots.daily.Visible and not roots.shop.Visible, "a second tap closes it")
	end)
end
