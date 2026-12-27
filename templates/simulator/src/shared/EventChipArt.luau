--!strict
-- Event chip medallions (#1188): original paper-cut art for the Breeze Rush, Gust Hour,
-- 2x Breeze and 2x Luck chips, in the shared/Icons format (Scale on a round coin, centre
-- anchored, `r` degrees, `tone` a Theme token) so client/ui/IconArt builds them like every
-- other HUD icon. The coin's token (`chit`) is also the chip's colour: its edge and timer tag.

local function p(
	x: number,
	y: number,
	w: number,
	h: number,
	r: number,
	tone: string,
	round: boolean?
)
	return table.freeze({ x = x, y = y, w = w, h = h, r = r, tone = tone, round = round })
end
local function art(chit: string, pieces: { any }): any
	return table.freeze({ chit = chit, pieces = table.freeze(pieces) })
end

return table.freeze({
	rush = art("skyDeep", { -- a race pennant on its pole, a paper stripe across the flag
		p(0.36, 0.52, 0.06, 0.56, 0, "paper"),
		p(0.55, 0.37, 0.34, 0.24, 0, "close"),
		p(0.55, 0.37, 0.3, 0.05, 0, "paper"),
		p(0.36, 0.79, 0.22, 0.06, 0, "paper", true),
	}),
	gust = art("premium", { -- a striped wind sock streaming off its post
		p(0.25, 0.52, 0.06, 0.5, 0, "ink"),
		p(0.41, 0.42, 0.2, 0.26, -8, "close"),
		p(0.57, 0.44, 0.16, 0.2, -8, "paper"),
		p(0.71, 0.47, 0.14, 0.14, -8, "close"),
	}),
	breeze = art("buy", { -- two gusts and a rising arrow: Breeze doubled
		p(0.42, 0.38, 0.4, 0.1, 0, "paper", true),
		p(0.38, 0.6, 0.34, 0.1, 0, "paper", true),
		p(0.7, 0.55, 0.08, 0.32, 0, "ink"),
		p(0.7, 0.38, 0.17, 0.17, 45, "ink"),
	}),
	luck = art("accent", { -- a four-leaf clover with its stem
		p(0.5, 0.34, 0.24, 0.24, 0, "buy", true),
		p(0.34, 0.5, 0.24, 0.24, 0, "buy", true),
		p(0.66, 0.5, 0.24, 0.24, 0, "buy", true),
		p(0.5, 0.66, 0.24, 0.24, 0, "buy", true),
		p(0.58, 0.76, 0.05, 0.18, -30, "ink"),
	}),
})
