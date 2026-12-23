--!strict
-- Server-side checks for RemoteEvent arguments. Clients send intents; never trust
-- their shape or range. Every check rejects NaN and infinities.

export type Check = (value: any) -> boolean

local Validate = {}

local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) ~= math.huge
end

function Validate.number(min: number, max: number): Check
	return function(value)
		return finite(value) and value >= min and value <= max
	end
end

function Validate.integer(min: number, max: number): Check
	return function(value)
		return finite(value) and value % 1 == 0 and value >= min and value <= max
	end
end

function Validate.string(maxLength: number): Check
	return function(value)
		return type(value) == "string" and #value <= maxLength and utf8.len(value) ~= nil
	end
end

function Validate.boolean(): Check
	return function(value)
		return type(value) == "boolean"
	end
end

function Validate.oneOf(options: { any }): Check
	return function(value)
		return table.find(options, value) ~= nil
	end
end

-- Checks a remote's arguments against `checks`, one per position. Extra or
-- missing arguments are rejected. Returns ok and, on failure, a reason.
function Validate.args(checks: { Check }, ...: any): (boolean, string?)
	local count = select("#", ...)
	if count ~= #checks then
		return false, `expected {#checks} arguments, got {count}`
	end
	for index, check in checks do
		if not check((select(index, ...))) then
			return false, `argument {index} is invalid`
		end
	end
	return true, nil
end

return Validate
