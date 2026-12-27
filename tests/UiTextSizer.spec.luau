-- TextSizer (#1196): the Text size setting grows every HUD and panel label, never moves one at
-- 100 %, leaves the Settings card to size itself, and keeps a builder's re-size.
local TextScale = require("../templates/simulator/src/shared/TextScale")
local TextSizer = require("../templates/simulator/src/client/ui/TextSizer")

local function node(class: string, props: { [string]: any }?): any
	local n: any = { ClassName = class, TextSize = 14, TextScaled = false, kids = {} }
	for k, v in props or {} do
		n[k] = v
	end
	function n:FindFirstChildOfClass(c)
		for _, kid in self.kids do
			if kid.ClassName == c then
				return kid
			end
		end
		return nil
	end
	function n:IsDescendantOf(a)
		local p = self.Parent
		while p do
			if p == a then
				return true
			end
			p = p.Parent
		end
		return false
	end
	return n
end
local function root(nodes: { any }): any
	local r = node("ScreenGui")
	r.added = nil
	for _, n in nodes do
		n.Parent = n.Parent or r
	end
	function r:GetDescendants()
		return nodes
	end
	r.DescendantAdded = {
		Connect = function(_, fn)
			r.added = fn
			return {
				Disconnect = function()
					r.added = nil
				end,
			}
		end,
	}
	return r
end
local fakeInstance = {
	new = function(class)
		local c = node(class, { MinTextSize = 1, MaxTextSize = 100 })
		setmetatable(c, {
			__newindex = function(self, k, v)
				if k == "Parent" then
					table.insert(v.kids, self)
				end
				rawset(self, k, v)
			end,
		})
		return c
	end,
}

return function(t)
	t.test("TextSizer grows known labels, skips the Settings card, keeps a re-size", function()
		local label = node("TextLabel", { TextSize = 18 })
		local scaled = node("TextButton", { TextScaled = true })
		local card = node("Frame")
		local row = node("TextButton", { TextSize = 20, Parent = card })
		local frame = node("Frame")
		local hud = root({ label, scaled, card, row, frame })
		local deferred = {}
		local sizer = TextSizer.mount({
			roots = { hud },
			skip = card,
			rules = TextScale,
			Instance = fakeInstance,
			defer = function(fn, n)
				table.insert(deferred, function()
					fn(n)
				end)
			end,
		})
		sizer.apply(1)
		t.expect(label.TextSize == 18 and #scaled.kids == 0, "100 % moves nothing")
		sizer.apply(1.5)
		t.expect(label.TextSize == 27 and row.TextSize == 20, "grown; the card sizes itself")
		local c = scaled:FindFirstChildOfClass("UITextSizeConstraint")
		t.expect(c and c.MinTextSize == 21 and c.MaxTextSize == 100, "TextScaled floor lifted")

		local late = node("TextLabel", { TextSize = 16, Parent = hud })
		hud.added(late)
		late.TextSize = 24 -- its builder finishes before the deferred pass
		deferred[1]()
		t.expect(late.TextSize == 36, "a label that lands later learns its finished size")

		label.TextSize = 30 -- its builder re-sized it while at 150 %
		sizer.apply(1)
		t.expect(label.TextSize == 30 and c.MinTextSize == 1, "a re-size is the new base")
		sizer.stop()
		t.expect(hud.added == nil, "stop disconnects")
	end)
end
