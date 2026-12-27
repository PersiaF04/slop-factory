--!strict
-- EventMount (#1145, change 14 of #1131): a weekend event restyles the HUD without touching
-- component code. Once a second tick(now) reads shared/EventLook (the server's own event
-- window) and wears its tokens through client/ui/EventDress. While the event runs, a scan of
-- the given roots dresses every surface still painted in the base accent or kraft (and the
-- text on an accent), so components built before or during the event take its hue, and an
-- end cross-fades them back. tick() returns the ribbon toast for the notice line: the title
-- and an honest countdown, its tab in the event hue. Display only; the server owns the event.
--   EventMount.mount({ dress, look = EventLook, config, rules, theme, Color3, placeId, name,
--   	roots = () -> { Instance } }).tick(now) -> ribbon text?, tab hex?  (for note("event", ...))
local EventMount = {}

EventMount.RESCAN = 15 -- seconds between scans for new base surfaces while the event runs
-- The classes whose text is dressed with their accent surface (they create nothing here).
EventMount.TEXTY = table.freeze({ TextLabel = true, TextButton = true, TextBox = true })

-- The ribbon for a look: its two lines and tab hue, or nil when nothing is on or coming.
function EventMount.ribbon(look: any, eventLook: any, name: string): (string?, string?)
	if look.phase == "off" then
		return nil, nil
	end
	local title, clock = eventLook.ribbon(look, name)
	return if clock then `{title}\n{clock}` else title, look.tokens.accent
end

function EventMount.mount(d: any)
	local base = d.theme.base
	local hex = function(token: string): any
		return d.Color3.fromHex(token)
	end
	local accent, kraft = hex(base.accent), hex(base.kraft)
	local onAccent = hex(d.theme.textOn(base, "accent"))
	local scanned = -math.huge

	-- Dress every GuiObject under the roots still in a base surface colour.
	local function scan()
		for _, root in d.roots() do
			for _, g in root:GetDescendants() do
				if not g:IsA("GuiObject") or d.dress.has(g) then
					continue
				end
				local bg = g.BackgroundColor3
				if bg == accent then
					d.dress.add(g, "BackgroundColor3", "accent")
					if EventMount.TEXTY[g.ClassName] and g.TextColor3 == onAccent then
						d.dress.add(g, "TextColor3", "onAccent")
					end
				elseif bg == kraft then
					d.dress.add(g, "BackgroundColor3", "kraft")
				end
			end
		end
	end

	return table.freeze({
		tick = function(now: number): (string?, string?)
			local look = d.look.state(d.config, now, d.placeId, d.rules)
			if look.phase == "on" and now - scanned >= EventMount.RESCAN then
				scanned = now
				scan() -- before the first wear these fade over; later ones take the event at once
			elseif look.phase ~= "on" then
				scanned = -math.huge
			end
			d.dress.wear(look.tokens)
			return EventMount.ribbon(look, d.look, d.name)
		end,
	})
end

return table.freeze(EventMount)
