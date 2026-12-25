--!strict
-- Placement rules behind the scorecard's Devices item (#295): a client's ScreenGui keeps
-- the safe area (ScreenInsets = CoreUISafeInsets, never IgnoreGuiInset), and every HUD
-- element is placed through a src/shared/Slots.luau slot (device/Fit) rather than a UDim2
-- position written in the client, so Fit can lay it out at phone, tablet and console.
-- Lines in the world (Billboard, StudsOffset) and `-- device-check: ignore` lines are skipped.
local Placement = {}

function Placement.check(source: string): { string }
	local findings = {}
	if not string.find(source, "ScreenInsets%s*=%s*Enum%.ScreenInsets%.CoreUISafeInsets") then
		table.insert(findings, "ScreenGui does not set ScreenInsets = CoreUISafeInsets")
	end
	local n = 0
	for line in string.gmatch(source .. "\n", "([^\n]*)\n") do
		n += 1
		if string.find(line, "IgnoreGuiInset%s*=%s*true") then
			table.insert(findings, `line {n}: IgnoreGuiInset puts UI under the top bar`)
		end
		if
			string.find(line, "device%-check: ignore")
			or string.find(line, "Billboard")
			or string.find(line, "StudsOffset")
		then
			continue
		end
		-- A UDim2 position, or a UDim2 passed as an argument (a helper's position and size):
		-- one not straight after `=`, nor in the value list of a plain multiple assignment.
		local placed = string.find(line, "Position") and string.find(line, "UDim2%.")
		for at in string.gmatch(line, "()UDim2%.") do
			local before = string.gsub(string.sub(line, 1, at - 1), "%s+$", "")
			local rhs = string.match(before, "=([^=]*),$")
			local open = rhs
				and select(2, string.gsub(rhs, "%(", ""))
					- select(2, string.gsub(rhs, "%)", ""))
			placed = placed or not (string.sub(before, -1) == "=" or (rhs and open == 0))
		end
		if placed then
			table.insert(findings, `line {n}: place it through a Slots.luau slot (device/Fit)`)
		end
	end
	return findings
end

return Placement
