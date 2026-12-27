--!strict
-- Store emblems (#1184): original paper-craft icons for the Robux store page, cut from simple
-- shapes instead of emoji or placeholder decals. Each emblem is a tinted paper token holding a
-- few ink-outlined cut-outs. Pure data in a 0..1 square, so a spec checks bounds and that every
-- colour is a Theme token; client/ui/StoreArt builds the instances.
-- A shape is { kind, x, y, w, h, rotation, token }: centre and size in Scale of the token,
-- degrees, and a Theme.base colour name. kind: "disc" (round), "box" (soft corners), "ring".

export type Shape = { any }
export type Emblem = { tint: string, shapes: { Shape } }

local Emblems: { [string]: Emblem } = {
	breeze = {
		tint = "skyDeep",
		shapes = {
			{ "box", 0.46, 0.32, 0.56, 0.1, 0, "chalk" },
			{ "box", 0.4, 0.5, 0.6, 0.1, 0, "chalk" },
			{ "box", 0.54, 0.68, 0.5, 0.1, 0, "chalk" },
			{ "ring", 0.78, 0.3, 0.16, 0.16, 0, "chalk" },
		},
	},
	luck = {
		tint = "buy",
		shapes = {
			{ "box", 0.56, 0.72, 0.06, 0.3, -25, "paper" },
			{ "disc", 0.38, 0.38, 0.28, 0.28, 0, "paper" },
			{ "disc", 0.62, 0.38, 0.28, 0.28, 0, "paper" },
			{ "disc", 0.38, 0.6, 0.28, 0.28, 0, "paper" },
			{ "disc", 0.62, 0.6, 0.28, 0.28, 0, "paper" },
		},
	},
	vip = {
		tint = "skyDeep",
		shapes = {
			{ "box", 0.3, 0.46, 0.18, 0.18, 45, "premium" },
			{ "box", 0.7, 0.46, 0.18, 0.18, 45, "premium" },
			{ "box", 0.5, 0.38, 0.22, 0.22, 45, "premium" },
			{ "box", 0.5, 0.64, 0.6, 0.16, 0, "premium" },
			{ "disc", 0.5, 0.64, 0.1, 0.1, 0, "close" },
		},
	},
	auto = {
		tint = "accent",
		shapes = {
			{ "box", 0.5, 0.5, 0.7, 0.14, 0, "chalk" },
			{ "box", 0.5, 0.5, 0.7, 0.14, 45, "chalk" },
			{ "box", 0.5, 0.5, 0.7, 0.14, 90, "chalk" },
			{ "box", 0.5, 0.5, 0.7, 0.14, 135, "chalk" },
			{ "disc", 0.5, 0.5, 0.46, 0.46, 0, "chalk" },
			{ "disc", 0.5, 0.5, 0.18, 0.18, 0, "accent" },
		},
	},
	slots = {
		tint = "skyDeep",
		shapes = {
			{ "box", 0.24, 0.56, 0.22, 0.22, 0, "paper" },
			{ "box", 0.5, 0.56, 0.22, 0.22, 0, "paper" },
			{ "box", 0.76, 0.56, 0.22, 0.22, 0, "paper" },
			{ "box", 0.76, 0.24, 0.24, 0.07, 0, "buy" },
			{ "box", 0.76, 0.24, 0.07, 0.24, 0, "buy" },
		},
	},
	hatch = {
		tint = "skyDeep",
		shapes = {
			{ "disc", 0.5, 0.54, 0.5, 0.64, 0, "paper" },
			{ "box", 0.4, 0.5, 0.14, 0.05, 30, "kraft" },
			{ "box", 0.5, 0.5, 0.14, 0.05, -30, "kraft" },
			{ "box", 0.6, 0.5, 0.14, 0.05, 30, "kraft" },
		},
	},
	rebirth = {
		tint = "skyDeep",
		shapes = {
			{ "box", 0.5, 0.5, 0.5, 0.5, 0, "premium" },
			{ "box", 0.5, 0.5, 0.5, 0.5, 45, "premium" },
			{ "disc", 0.5, 0.5, 0.2, 0.2, 0, "paper" },
		},
	},
	warp = {
		tint = "skyDeep",
		shapes = {
			{ "ring", 0.5, 0.5, 0.7, 0.7, 0, "sky" },
			{ "ring", 0.5, 0.5, 0.48, 0.48, 0, "chalk" },
			{ "disc", 0.5, 0.5, 0.24, 0.24, 0, "premium" },
		},
	},
	static = {
		tint = "ink",
		shapes = {
			{ "box", 0.58, 0.32, 0.16, 0.4, 20, "premium" },
			{ "box", 0.42, 0.68, 0.16, 0.4, 20, "premium" },
			{ "box", 0.5, 0.5, 0.36, 0.1, -10, "premium" },
		},
	},
	trail = {
		tint = "ink",
		shapes = {
			{ "box", 0.43, 0.4, 0.8, 0.1, -35, "close" },
			{ "box", 0.5, 0.5, 0.8, 0.1, -35, "premium" },
			{ "box", 0.57, 0.6, 0.8, 0.1, -35, "buy" },
			{ "box", 0.78, 0.24, 0.2, 0.2, 45, "accent" },
		},
	},
	gems = {
		tint = "skyDeep",
		shapes = {
			{ "box", 0.5, 0.5, 0.5, 0.5, 45, "sky" },
			{ "box", 0.42, 0.42, 0.14, 0.14, 45, "chalk" },
		},
	},
	crate = {
		tint = "ink",
		shapes = {
			{ "box", 0.5, 0.56, 0.62, 0.48, 0, "kraft" },
			{ "box", 0.5, 0.56, 0.1, 0.48, 0, "accent" },
			{ "box", 0.5, 0.32, 0.7, 0.12, 0, "kraft" },
			{ "disc", 0.5, 0.56, 0.16, 0.16, 0, "chalk" },
		},
	},
	spin = {
		tint = "accent",
		shapes = {
			{ "disc", 0.5, 0.54, 0.66, 0.66, 0, "paper" },
			{ "box", 0.5, 0.54, 0.62, 0.05, 0, "accent" },
			{ "box", 0.5, 0.54, 0.62, 0.05, 60, "accent" },
			{ "box", 0.5, 0.54, 0.62, 0.05, 120, "accent" },
			{ "disc", 0.5, 0.54, 0.16, 0.16, 0, "premium" },
			{ "box", 0.5, 0.16, 0.14, 0.14, 45, "close" },
		},
	},
	revive = {
		tint = "close",
		shapes = {
			{ "box", 0.5, 0.56, 0.34, 0.34, 45, "paper" },
			{ "disc", 0.38, 0.42, 0.3, 0.3, 0, "paper" },
			{ "disc", 0.62, 0.42, 0.3, 0.3, 0, "paper" },
		},
	},
	skip = {
		tint = "skyDeep",
		shapes = {
			{ "box", 0.38, 0.41, 0.08, 0.3, -45, "chalk" },
			{ "box", 0.38, 0.59, 0.08, 0.3, 45, "chalk" },
			{ "box", 0.6, 0.41, 0.08, 0.3, -45, "chalk" },
			{ "box", 0.6, 0.59, 0.08, 0.3, 45, "chalk" },
		},
	},
}

return table.freeze(Emblems)
