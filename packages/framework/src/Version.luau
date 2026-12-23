--!strict
-- Semantic version helpers. Pure Luau: no Roblox services, so Lune can test it.

export type Version = { major: number, minor: number, patch: number }

local Version = {}

Version.FRAMEWORK = "0.1.0"

function Version.parse(text: string): Version?
	local major, minor, patch = string.match(text, "^(%d+)%.(%d+)%.(%d+)$")
	if not major then
		return nil
	end
	return {
		major = tonumber(major) :: number,
		minor = tonumber(minor) :: number,
		patch = tonumber(patch) :: number,
	}
end

-- Returns -1, 0 or 1 like a comparator.
function Version.compare(a: Version, b: Version): number
	for _, key in { "major", "minor", "patch" } do
		local x, y = (a :: any)[key], (b :: any)[key]
		if x ~= y then
			return if x < y then -1 else 1
		end
	end
	return 0
end

return Version
