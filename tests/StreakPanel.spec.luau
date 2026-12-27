-- StreakPanel (#334): its texts, and the panel mounted on fake Instances (no Roblox globals).
local StreakPanel = require("../packages/framework/src/StreakPanel")

local function signal()
	local handlers = {}
	return {
		Connect = function(_, fn)
			table.insert(handlers, fn)
			return {
				Disconnect = function()
					local i = table.find(handlers, fn)
					if i then
						table.remove(handlers, i)
					end
				end,
			}
		end,
		fire = function(...)
			for _, fn in handlers do
				fn(...)
			end
		end,
		live = function()
			return #handlers
		end,
	}
end

-- Fake ui: every node is a table of its props with an Activated signal and its children.
StreakPanel.ui = {
	scale = function(x, y)
		return { x, y }
	end,
	vec = function(x, y)
		return { x = x, y = y }
	end,
	offset = function(px)
		return { offset = px }
	end,
	key = function(name)
		return name
	end,
	began = function()
		return "Begin"
	end,
	make = function(className, props, parent)
		local node: any = table.clone(props)
		node.ClassName, node.Activated, node.children = className, signal(), {}
		node.Destroy = function()
			local i = parent and table.find(parent.children, node)
			if i then
				table.remove(parent.children, i)
			end
		end
		if parent then
			table.insert(parent.children, node)
		end
		return node
	end,
}

local function view(ready: boolean, day: number, events: { any }?): any
	return {
		ready = ready,
		day = day,
		reward = if ready then 10 * day else 0,
		rewards = { 10, 20, 30 },
		events = events or {},
		now = 1000,
	}
end

return function(t)
	t.test("lines mark today's day, the claim and the event's time left", function()
		local lines = StreakPanel.lines(
			view(true, 2, { { id = "frost", endsAt = 1000 + 3600 + 300 } }),
			StreakPanel.STRINGS
		)
		t.expect(lines.days[2] == "> Day 2: 20" and lines.days[1] == "Day 1: 10")
		t.expect(lines.claim == "Claim 20" and lines.event == "frost ends in 1h 5m", lines.event)
		local done = StreakPanel.lines(view(false, 4), StreakPanel.STRINGS)
		t.expect(
			done.claim == "Come back tomorrow"
				and done.days[1] == "> Day 1: 10"
				and done.event == ""
		)
		t.expect(StreakPanel.duration(30) == "30s" and StreakPanel.duration(-5) == "0s")
	end)

	t.test("mounts with 44 pt targets, opens on a ready claim, taps send the intent", function()
		local fired, bound = 0, {}
		local remotes = {
			ClaimStreak = {
				FireServer = function()
					fired += 1
				end,
			},
			StreakSync = { OnClientEvent = signal() },
		}
		local unbound = {}
		local cas = {
			BindAction = function(_, name, fn, _, ...)
				bound[name] = { fn = fn, inputs = { ... } }
			end,
			SetTitle = function() end,
			UnbindAction = function(_, name)
				unbound[name] = true
			end,
		}
		local panel = StreakPanel.mount(remotes, nil, { gui = { children = {} }, cas = cas :: any })
		for _, button in { panel.open, panel.claim } do
			local min = button.children[2]
			t.expect(
				min.ClassName == "UISizeConstraint" and min.MinSize.x == 44 and min.MinSize.y == 44
			)
		end
		t.expect(not panel.root.Visible)
		-- Style tokens (#589): at the classic unit the 14 px text floor is unchanged.
		local corner, list = panel.root.children[1], panel.root.children[2]
		t.expect(corner.ClassName == "UICorner" and corner.CornerRadius.offset == 8)
		t.expect(list.ClassName == "UIListLayout" and list.Padding.offset == 8)
		t.expect(panel.claim.children[1].MinTextSize == 14)
		remotes.StreakSync.OnClientEvent.fire(view(true, 1, { { id = "frost", endsAt = 1090 } }))
		t.expect(panel.root.Visible and panel.claim.Text == "Claim 10" and #panel.days == 3)
		t.expect(panel.event.Text == "frost ends in 1m")
		panel.claim.Activated.fire()
		t.expect(fired == 1)
		remotes.StreakSync.OnClientEvent.fire(view(false, 1))
		t.expect(panel.claim.Text == "Come back tomorrow" and #panel.days == 3)
		bound.DailyStreak.fn("DailyStreak", "Begin")
		bound.DailyStreak.fn("DailyStreak", "End")
		t.expect(not panel.root.Visible, "the action toggles once per press")
		t.expect(bound.DailyStreak.inputs[1] == "F3" and bound.DailyStreak.inputs[2] == "ButtonL1")
		t.expect(unbound.DailyStreak == nil, "the binding stays up while mounted")
	end)

	t.test("unmount drops every connection and remount is clean (#581)", function()
		local gui = { children = {} }
		local remotes = {
			ClaimStreak = { FireServer = function() end },
			StreakSync = { OnClientEvent = signal() },
		}
		local sync = remotes.StreakSync.OnClientEvent
		StreakPanel.mount(remotes, nil, { gui = gui, cas = nil }).unmount()
		t.expect(sync.live() == 0 and #gui.children == 0, "sync drops with the nodes")
		StreakPanel.mount(remotes, nil, { gui = gui, cas = nil })
		t.expect(sync.live() == 1 and #gui.children > 0, "a remount is clean")
	end)

	t.test(
		"a menu-hosted panel draws no button and stays closed on a ready claim (#722)",
		function()
			local gui = { children = {} }
			local remotes = {
				ClaimStreak = { FireServer = function() end },
				StreakSync = { OnClientEvent = signal() },
			}
			local panel = StreakPanel.mount(remotes, nil, { gui = gui, menu = true })
			t.expect(panel.open == nil and #gui.children == 1, "only the panel itself")
			remotes.StreakSync.OnClientEvent.fire(view(true, 1))
			t.expect(not panel.root.Visible, "a waiting claim never opens it on join")
			panel.toggle()
			t.expect(panel.root.Visible and panel.claim.Text == "Claim 10", "the menu opens it")
		end
	)

	t.test(
		"a widget mounted after the join sync still gets the view, and every later one",
		function()
			local remotes = {
				ClaimStreak = { FireServer = function() end },
				StreakSync = { OnClientEvent = signal() },
			}
			local panel = StreakPanel.mount(remotes, nil, { gui = { children = {} }, menu = true })
			remotes.StreakSync.OnClientEvent.fire(view(true, 1))
			local seen = {}
			panel.watch(function(v)
				table.insert(seen, v.day)
			end)
			remotes.StreakSync.OnClientEvent.fire(view(false, 2))
			t.expect(table.concat(seen, ",") == "1,2", table.concat(seen, ","))
		end
	)
end
