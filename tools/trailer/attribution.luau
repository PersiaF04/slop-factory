--!strict
-- Clip attribution (#205 part 7): every exported post carries a code naming its platform and
-- clip variant, and, once the spec has a live place, a Roblox deep link that passes the code
-- as launchData. The game reads it from the joining player's join data and logs it, so the
-- dashboard can count plays per platform per clip. Codes never hold anything personal.
local Attribution = {}

Attribution.PREFIX = "clip"

-- "clip:<platform>:<variant id>", e.g. "clip:tiktok:kite-rush-1-hook-payoff-a".
function Attribution.code(platform: string, variant: string): string
	assert(string.match(platform, "^%w+$"), `bad platform {platform}`)
	assert(string.match(variant, "^[%w%-]+$"), `bad variant id {variant}`)
	return `{Attribution.PREFIX}:{platform}:{variant}`
end

-- The platform and variant id in a code, or nil for anything else (a friend's invite, junk).
function Attribution.parse(code: string?): (string?, string?)
	if type(code) ~= "string" then
		return nil, nil
	end
	return string.match(code, `^{Attribution.PREFIX}:(%w+):([%w%-]+)$`)
end

local function encode(text: string): string
	return (
		string.gsub(text, "[^%w%-_%.~]", function(char)
			return string.format("%%%02X", string.byte(char))
		end)
	)
end

-- The deep link into the live place with the code as launchData, or nil before the game has
-- a live place (the post then carries the code alone).
function Attribution.link(spec: any, code: string): string?
	local placeId = spec.publish and spec.publish.livePlaceId
	if not placeId then
		return nil
	end
	return `https://www.roblox.com/games/start?placeId={placeId}&launchData={encode(code)}`
end

return Attribution
