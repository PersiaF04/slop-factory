-- PaperUi (#852 C): sails on string and the bow-tail level bar, built from PaperCraft shapes.
local roblox = require("@lune/roblox")
local PaperCraft = require("../packages/framework/src/PaperCraft")
local PaperUi = require("../packages/framework/src/PaperUi")
local Theme = require("../packages/framework/src/Theme")

-- Lune has no GUI events: record what PaperUi connects so a spec can fire it.
local wired: { { node: any, event: string, fn: (...any) -> () } } = {}
local function fire(node: any, event: string, ...: any)
	for _, w in wired do
		if w.node == node and w.event == event then
			w.fn(...)
		end
	end
end

return function(t)
	local env = {
		rbx = roblox,
		theme = Theme.fromSpec({ primary = "#4dabf7", accent = "#ffd43b" }),
		on = function(node: any, event: string, fn: any)
			table.insert(wired, { node = node, event = event, fn = fn })
		end,
	}

	t.test("a sail leans, tears, is stitched and hangs on a string", function()
		local sail, body = PaperUi.sail(env, { name = "Shop", title = "Shop" })
		-- Rotation is a float32 on the instance.
		t.expect(math.abs(sail.Rotation - PaperCraft.tilt("Shop")) < 1e-4, "leans by its seed")
		local tear = sail:FindFirstChild("Tear")
		local depths = PaperCraft.tear("Shop", PaperUi.WIDTH)
		t.expect(#tear:GetChildren() == #depths, "one notch per torn step")
		for _, notch in tear:GetChildren() do
			local d = notch.Size.Y.Offset
			t.expect(d >= PaperCraft.NOTCH.min and d <= PaperCraft.NOTCH.max, `notch depth {d}`)
		end
		local dashes = #PaperCraft.stitches(PaperUi.WIDTH, 6, 4)
		t.expect(#sail:FindFirstChild("Stitch"):GetChildren() == dashes, "a stitched line")
		local cord = sail:FindFirstChild("String")
		t.expect(
			cord.AnchorPoint.Y == 1 and cord.Position.Y.Scale == 0,
			"string rises from the top"
		)
		t.expect(cord.Size.Y.Offset == PaperUi.STRING, "string length")
		t.expect(body:FindFirstChild("Title").Text == "Shop", "the title is the caller's text")
		t.expect(sail:FindFirstChildOfClass("UIStroke") ~= nil, "the dark outline")
	end)

	t.test("a sail swings on its string and settles back in calm air", function()
		local sail, _, sway = PaperUi.sail(env, { name = "Eggs" })
		local tilt = PaperCraft.tilt("Eggs")
		local moved = false
		for step = 1, 20 do
			sway(step / 10, 1)
			t.expect(math.abs(sail.Rotation - tilt) <= PaperCraft.SWAY + 1e-6, "within the swing")
			moved = moved or math.abs(sail.Rotation - tilt) > 0.1
		end
		t.expect(moved, "full wind swings it")
		sway(3, 0)
		t.expect(math.abs(sail.Rotation - tilt) < 1e-6, "calm air leaves the lean alone")
	end)

	t.test("sailDress hangs a hem, stitch and cord on a panel without tilting it", function()
		local card = roblox.Instance.new("Frame")
		card.BackgroundColor3 = roblox.Color3.fromHex("#1b3654")
		card.Rotation = 7
		local sway = PaperUi.sailDress(env, card, "Shop", "#1b3654")
		local hem = card:FindFirstChild("Tear")
		t.expect(#hem:GetChildren() == #PaperCraft.tear("Shop", PaperUi.WIDTH), "torn hem")
		for _, notch in hem:GetChildren() do
			t.expect(notch.BackgroundColor3 == card.BackgroundColor3, "hem keeps the card colour")
		end
		t.expect(#card:FindFirstChild("Stitch"):GetChildren() > 0, "stitched line")
		local cord = card:FindFirstChild("String")
		t.expect(cord.Size.Y.Offset == PaperUi.STRING, "the cord")
		t.expect(card.Rotation == 7, "the card itself is untouched")
		local moved = false
		for step = 1, 20 do
			sway(step / 10, 1)
			t.expect(math.abs(cord.Rotation) <= PaperCraft.SWAY + 1e-6, "within the swing")
			moved = moved or math.abs(cord.Rotation) > 0.1
		end
		t.expect(moved, "wind swings only the cord")
		sway(3, 0)
		t.expect(cord.Rotation == 0, "calm air stills the cord")
	end)

	t.test("the bow tail fills bow by bow", function()
		local tail, set = PaperUi.bowTail(env, { count = 5 })
		local function fill(i: number): number
			return tail:FindFirstChild(`Bow{i}`):FindFirstChild("Fill").Size.X.Scale
		end
		t.expect(fill(1) == 0 and fill(5) == 0, "starts empty")
		set(0.5)
		t.expect(fill(1) == 1 and fill(2) == 1, "two whole bows")
		t.expect(math.abs(fill(3) - 0.5) < 1e-4, "the third half tied")
		t.expect(fill(4) == 0 and fill(5) == 0, "the rest empty")
		set(1)
		t.expect(fill(5) == 1, "a full bar ties every bow")
		set(0)
		t.expect(fill(1) == 0, "a new level empties it")
	end)

	t.test("a kite button is a diamond sail that tugs down its string when pressed", function()
		local tapped = 0
		local wrap, b, flutter = PaperUi.kiteButton(env, {
			name = "Train",
			text = "Train",
			onTap = function()
				tapped += 1
			end,
		})
		local kite = wrap:FindFirstChild("Kite")
		t.expect(
			kite.Rotation == 45 and kite:FindFirstChildOfClass("UIStroke"),
			"an outlined diamond"
		)
		t.expect(wrap:FindFirstChild("Bow").Position.Y.Scale == 1, "a bow hangs below")
		t.expect(
			b.Text == "Train" and b.BackgroundTransparency == 1,
			"the label floats on the kite"
		)
		fire(b, "InputBegan", { UserInputState = roblox.Enum.UserInputState.Begin })
		t.expect(kite.Position.Y.Offset == PaperUi.TUG, "press tugs the kite down")
		t.expect(math.abs(b:FindFirstChildOfClass("UIScale").Scale - 0.94) < 1e-4, "and shrinks it")
		fire(b, "InputEnded")
		t.expect(kite.Position.Y.Offset == 0, "release lets it fly back")
		fire(b, "Activated")
		t.expect(tapped == 1, "tap runs onTap")
		flutter(0.7, 1)
		t.expect(math.abs(kite.Rotation - 45) <= PaperCraft.SWAY + 1e-4, "flutters within the sway")
		flutter(0.7, 0)
		t.expect(math.abs(kite.Rotation - 45) < 1e-4, "still in calm air")
	end)

	t.test("under: the kite sits in the top square, the label in the strip below (#962)", function()
		local wrap, b = PaperUi.kiteButton(env, { name = "Shop", text = "Shop", under = true })
		local kite, u = wrap:FindFirstChild("Kite"), PaperUi.UNDER
		t.expect(math.abs(kite.Position.Y.Scale - u.y) < 1e-6, "kite rides the upper square")
		-- The turned square's lowest corner stays above the label strip, and its top on screen.
		local half = kite.Size.Y.Scale * math.sqrt(2) / 2
		t.expect(u.y + half <= u.label and u.y - half >= 0, "the diamond never touches the label")
		t.expect(b.TextYAlignment == roblox.Enum.TextYAlignment.Bottom, "the label sits under it")
		local pad = b:FindFirstChildOfClass("UIPadding")
		t.expect(pad and math.abs(pad.PaddingTop.Scale - u.label) < 1e-6, "text kept in the strip")
		local bow = wrap:FindFirstChild("Bow").Position.Y.Scale
		t.expect(bow > u.y + half - 0.05 and bow < u.label, "bow between kite and text")
		fire(b, "InputBegan", { UserInputState = roblox.Enum.UserInputState.Begin })
		t.expect(
			math.abs(kite.Position.Y.Scale - u.y) < 1e-6 and kite.Position.Y.Offset == PaperUi.TUG
		)
		fire(b, "InputEnded")
		t.expect(
			math.abs(kite.Position.Y.Scale - u.y) < 1e-6 and kite.Position.Y.Offset == 0,
			"release returns to the under centre, not the default"
		)
	end)

	t.test("the journey path fills claimed nodes, the next by its progress, and claims", function()
		local claims = 0
		local path, set = PaperUi.journeyPath(env, {
			name = "Journey",
			size = 5,
			claimText = "Claim",
			onClaim = function()
				claims += 1
			end,
		})
		local function node(i: number): any
			return path:FindFirstChild("Track"):FindFirstChild(`Node{i}`)
		end
		local function fill(i: number): number
			return node(i):FindFirstChild("Fill").Size.X.Scale
		end
		local claim = path:FindFirstChild("Claim")
		t.expect(claim.Size.Y.Offset >= 44, "a touch-size Claim kite")
		t.expect(not claim.Visible, "hidden before the first set")
		set(10, false, 0.25, 50, "+5 Gems")
		t.expect(node(1):FindFirstChild("Number").Text == "9", "the claimed node 9 behind")
		t.expect(fill(1) == 1, "claimed is filled")
		t.expect(math.abs(fill(2) - 0.25) < 1e-4, "the next fills by its progress")
		t.expect(fill(3) == 0 and fill(5) == 0, "later nodes wait")
		t.expect(path:FindFirstChild("Prize").Text == "+5 Gems", "the next prize in view")
		t.expect(not claim.Visible, "no Claim before the node is reached")
		set(10, true, 1, 50, "+5 Gems")
		t.expect(claim.Visible, "Claim shows once reached")
		local button = claim:FindFirstChildOfClass("TextButton")
		t.expect(button.Text == "Claim", "the caller's text")
		fire(button, "Activated")
		t.expect(claims == 1, "tap claims")
		set(nil, false, 1, 50, nil)
		t.expect(node(5):FindFirstChild("Number").Text == "50" and fill(5) == 1, "all claimed")
		set(2, false, 0, 3, nil)
		t.expect(not node(4).Visible and not node(5).Visible, "no nodes past a short track")
	end)
end
