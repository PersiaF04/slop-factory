--!strict
-- Static device rules for template UI code (CI cannot emulate devices). Line based on purpose:
-- templates build their UI in Luau, so we read the source. A line ending in
-- `-- device-check: ignore` is whitelisted.

export type Finding = { path: string, line: number, rule: string, message: string }

local Rules = {}

Rules.MIN_TOUCH = 44
Rules.IGNORE = "device%-check: ignore"

local function num(s: string): number
	return tonumber((string.gsub(s, "%s", ""))) or 0
end

-- Is a `UDim2.new(...)` argument list (or fromOffset) free of any Scale component?
local function offsetOnly(line: string): boolean
	if string.find(line, "%a*Size%s*=%s*UDim2%.fromOffset%(") then
		return true
	end
	local xs, _, ys = string.match(line, "%a*Size%s*=%s*UDim2%.new%(([^,]+),([^,]+),([^,]+),")
	return xs ~= nil and num(xs) == 0 and num(ys :: string) == 0
end

function Rules.check(path: string, source: string): { Finding }
	local findings: { Finding } = {}
	local function add(line: number, rule: string, message: string)
		table.insert(findings, { path = path, line = line, rule = rule, message = message })
	end
	local createsButton = string.find(source, '"TextButton"')
		or string.find(source, '"ImageButton"')
	local hasGamepad = string.find(source, "Enum%.KeyCode%.Button") ~= nil
	local touchFloor = false
	local n = 0
	for line in string.gmatch(source .. "\n", "([^\n]*)\n") do
		n += 1
		if
			string.find(line, Rules.IGNORE)
			or string.find(line, "Billboard")
			or string.find(line, "StudsOffset")
		then
			continue
		end
		if offsetOnly(line) then
			add(n, "offset-only", "size uses Offset only; give it a Scale component")
		end
		local mx, my = string.match(line, "MinSize[%w%.,%s]*=%s*Vector2%.new%(([^,]+),([^)]+)%)")
		if mx then
			if num(mx) < Rules.MIN_TOUCH or num(my :: string) < Rules.MIN_TOUCH then
				add(n, "touch-target", `MinSize below {Rules.MIN_TOUCH}x{Rules.MIN_TOUCH}`)
			else
				touchFloor = true
			end
		end
		local oy = string.match(line, "Size%s*=%s*UDim2%.new%([^,]+,[^,]+,%s*0%s*,([^)]+)%)")
		if oy and num(oy) >= Rules.MIN_TOUCH then
			touchFloor = true
		end
		local key = string.match(line, "Enum%.KeyCode%.(%w+)")
		local keyboardKey = key ~= nil
			and not string.find(key, "^Button")
			and not string.find(key, "^DPad")
		if (keyboardKey or string.find(line, "Enum%.UserInputType%.Mouse")) and not hasGamepad then
			add(
				n,
				"keyboard-only",
				"keyboard or mouse input with no gamepad binding; use device/Actions"
			)
		end
		if string.find(line, "%.MouseEnter") or string.find(line, "%.MouseMoved") then
			add(n, "hover-only", "hover has no touch or gamepad equivalent")
		end
		if string.find(line, "Selectable%s*=%s*false") then
			add(
				n,
				"gamepad-select",
				"the element can never take the pad selection; a sink may ignore this with a reason"
			)
		end
	end
	if createsButton and not touchFloor then
		add(
			1,
			"touch-target",
			`buttons have no {Rules.MIN_TOUCH} pt minimum (UISizeConstraint or Offset height)`
		)
	end
	return findings
end

-- Parts a source creates or declares, for the per-template budget report.
function Rules.parts(source: string): number
	local _, code = string.gsub(source, 'Instance%.new%("Part"', "")
	local _, json = string.gsub(source, '"%$className"%s*:%s*"Part"', "")
	return code + json
end

return Rules
