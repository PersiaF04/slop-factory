-- ThumbPad (#1199): the mobile action buttons' rules. The jump button's path in the
-- PlayerModule's TouchGui, a cooldown that drains from full to ready, and the ring's two legs
-- that always add up to what is left. The new jump and glide icons are their own art.
local ThumbPad = require("../templates/simulator/src/shared/ThumbPad")
local Icons = require("../templates/simulator/src/shared/Icons")

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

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

	t.test("a cooldown drains from full at the press to empty when ready", function()
		t.expect(ThumbPad.left(10, 10, 2) == 1, "just pressed")
		t.expect(near(ThumbPad.left(10, 10.5, 2), 0.75), "a quarter gone")
		t.expect(ThumbPad.left(10, 12, 2) == 0, "ready")
		t.expect(ThumbPad.left(10, 30, 2) == 0, "long ready stays empty")
		t.expect(ThumbPad.left(10, 9, 2) == 1, "a clock behind the press is still full")
		t.expect(ThumbPad.left(10, 10, 0) == 0, "no cooldown is ready at once")
	end)

	t.test("the ring's two legs add up to what is left, left half first", function()
		local first, second = ThumbPad.legs(1, 0.2)
		t.expect(near(first, 0.1) and near(second, 0.1), "a full ring: half each")
		first, second = ThumbPad.legs(0.25, 2)
		t.expect(first == 0 and near(second, 0.5), "under half: the right half only")
		first, second = ThumbPad.legs(0.75, 2)
		t.expect(near(first, 0.5) and near(second, 1), "over half: both legs")
		first, second = ThumbPad.legs(2, -1)
		t.expect(first == 0 and second == 0, "bad input never runs backwards")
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
