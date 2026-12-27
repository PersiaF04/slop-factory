-- ThumbPad (#1199): the mobile action buttons' rules. The jump button's path in the
-- PlayerModule's TouchGui, the medallion's fit and sink, and the new jump and glide icons,
-- each its own art.
local ThumbPad = require("../templates/simulator/src/shared/ThumbPad")
local Icons = require("../templates/simulator/src/shared/Icons")

local function node(name: string, kids: { any }?): any
	local n = { Name = name }
	function n:FindFirstChild(want: string): any?
		for _, kid in kids or {} do
			if kid.Name == want then
				return kid
			end
		end
		return nil
	end
	return n
end

return function(t)
	t.test("find walks to the PlayerModule's jump button, nil until it exists", function()
		local button = node("JumpButton")
		local gui =
			node("PlayerGui", { node("TouchGui", { node("TouchControlFrame", { button }) }) })
		t.expect(ThumbPad.find(gui, ThumbPad.JUMP) == button, "the jump button")
		local bare = node("PlayerGui", { node("TouchGui") })
		t.expect(ThumbPad.find(bare, ThumbPad.JUMP) == nil, "no frame yet: nil")
		t.expect(ThumbPad.find(node("PlayerGui"), ThumbPad.JUMP) == nil, "no TouchGui: nil")
	end)

	t.test("the medallion stays on the hit area and a press sink is small", function()
		t.expect(ThumbPad.ART > 0.5 and ThumbPad.ART <= 0.9, "the rim inside the button")
		t.expect(ThumbPad.SINK > 0 and ThumbPad.SINK <= 0.1, "a sink, not a jump")
	end)

	t.test("jump and glide draw their own icons", function()
		for _, name in { "jump", "glide" } do
			local art = Icons.ART[name]
			t.expect(art ~= nil, `{name} has art`)
			for other, icon in Icons.ART do
				t.expect(other == name or icon ~= art, `{name} is not {other}`)
			end
		end
		t.expect(Icons.ART.jump.chit ~= Icons.ART.glide.chit, "jump and glide differ at a glance")
	end)
end
