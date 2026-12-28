--!strict
-- Critter Defence's drones (#1611 redesign): pooled client models that draw the server's
-- march. Each DefenceSync enemy `{ id, typeId, route, d, hp, maxHp, boss, flying }` claims a
-- pooled body built from a few reused clockwork parts (Iron Sovereign, our own lore) and is
-- moved once per render with BulkMoveTo through DefenceLayout.at. Health bars come from a
-- 30-BillboardGui pool and only show once a drone is damaged. No server-side models; the
-- client only draws.
--
--   local drones = DefenceDrones.mount(env, { rbx = env.rbx, parent = Workspace, layout = DefenceLayout })
--   sync.OnClientEvent:Connect(drones.render) -- each state push places the pool

local DefenceDrones = {}

DefenceDrones.BODIES = 40 -- most live bodies the pool draws (the server's pool matches)
DefenceDrones.BARS = 30 -- pooled BillboardGui health bars
DefenceDrones.PARK = { 0, -400, 0 } -- where idle bodies wait, far under the plateau

-- Per-type look: a few parts in the Iron Sovereign clockwork style, readable at a glance.
-- Each part: { class, shape|nil, size, offset, colour }. `lift` floats the root over the
-- seam (gliders fly high); `bar` is the health bar's height in studs.
-- A part spec is a mixed tuple, so it is typed loosely: { class, shape?, size, offset, colour }.
type Look = { lift: number, bar: number, parts: { { any } } }
type Bar = { gui: any, fill: any, held: number? }

local LOOK: { [string]: Look } = {
	scout = {
		lift = 1.5,
		bar = 4,
		parts = {
			{ "Part", "Ball", { 2, 2, 2 }, { 0, 0, 0 }, "#8c9aa8" },
			{ "Part", "Cylinder", { 1.4, 0.4, 0.4 }, { 0, 1.4, 0 }, "#d8b13c" },
		},
	},
	runner = {
		lift = 1.4,
		bar = 4,
		parts = {
			{ "WedgePart", nil, { 1.6, 1.2, 3 }, { 0, 0, 0 }, "#b8722c" },
			{ "Part", "Ball", { 0.9, 0.9, 0.9 }, { 0, 0.9, -1 }, "#8c9aa8" },
		},
	},
	plated = {
		lift = 2,
		bar = 5.5,
		parts = {
			{ "Part", "Block", { 3.4, 3, 4 }, { 0, 0, 0 }, "#5b6470" },
			{ "Part", "Block", { 3.8, 0.7, 4.4 }, { 0, 1.8, 0 }, "#8c9aa8" },
			{ "Part", "Block", { 3.8, 0.7, 4.4 }, { 0, -1.8, 0 }, "#8c9aa8" },
		},
	},
	glider = {
		lift = 9,
		bar = 5,
		parts = {
			{ "Part", "Ball", { 1.4, 1.4, 1.4 }, { 0, 0, 0 }, "#d8b13c" },
			{ "Part", "Block", { 6, 0.25, 1.6 }, { 0, 0.4, 0 }, "#8c9aa8" },
		},
	},
	mite = {
		lift = 0.9,
		bar = 2.5,
		parts = {
			{ "Part", "Ball", { 1.1, 1.1, 1.1 }, { 0, 0, 0 }, "#b8722c" },
		},
	},
	aegis = {
		lift = 1.8,
		bar = 5,
		parts = {
			{ "Part", "Block", { 2.6, 2.6, 2.6 }, { 0, 0, 0 }, "#5b6470" },
			{ "Part", "Cylinder", { 0.4, 4, 4 }, { 0, 0, -2 }, "#7fd0e8" }, -- the front shield disc
		},
	},
	medic = {
		lift = 1.6,
		bar = 4.5,
		parts = {
			{ "Part", "Ball", { 2.2, 2.2, 2.2 }, { 0, 0, 0 }, "#7fc46b" },
			{ "Part", "Block", { 0.5, 2.4, 0.5 }, { 0, 1.6, 0 }, "#d8b13c" },
			{ "Part", "Block", { 2.4, 0.5, 0.5 }, { 0, 1.6, 0 }, "#d8b13c" },
		},
	},
	walker = { -- the boss: a hull on four piston legs, three times anything else's size
		lift = 4.5,
		bar = 9,
		parts = {
			{ "Part", "Block", { 9, 4, 12 }, { 0, 0, 0 }, "#3d434e" },
			{ "Part", "Block", { 1.4, 5, 1.4 }, { -3, -4, -4 }, "#8c9aa8" },
			{ "Part", "Block", { 1.4, 5, 1.4 }, { 3, -4, -4 }, "#8c9aa8" },
			{ "Part", "Block", { 1.4, 5, 1.4 }, { -3, -4, 4 }, "#8c9aa8" },
			{ "Part", "Block", { 1.4, 5, 1.4 }, { 3, -4, 4 }, "#8c9aa8" },
			{ "Part", "Cylinder", { 2, 3, 3 }, { 0, 3, -5 }, "#d8b13c" }, -- the crown eye
		},
	},
}
DefenceDrones.LOOK = table.freeze(LOOK)

export type Deps = {
	rbx: any, -- Instance/Vector3/CFrame/Color3/Enum/UDim2
	parent: any, -- where drone models and bars live (workspace or a folder)
	layout: any, -- shared/DefenceLayout
	bulkMove: ((parts: { any }, cframes: { any }) -> ())?, -- workspace.BulkMoveTo
}

-- Which sync ids are new or gone since the last render (pure; specs drive it).
function DefenceDrones.diff(state: any, seen: { [number]: boolean }): ({ number }, { number })
	local arrived, gone, ids = {}, {}, {}
	for _, e in state.enemies or {} do
		ids[e.id] = true
		if not seen[e.id] then
			table.insert(arrived, e.id)
		end
	end
	for id in seen do
		if not ids[id] then
			table.insert(gone, id)
		end
	end
	return arrived, gone
end

-- The drone root's CFrame at route distance `d`, nose along the seam's heading.
function DefenceDrones.frame(look: any, layout: any, rbx: any, route: string?, d: number): any
	local x, z, hx, hz = layout.at(route or "main", d)
	local v = rbx.Vector3.new
	return rbx.CFrame.lookAt(v(x, look.lift, z), v(x + hx, look.lift, z + hz))
end

-- One pooled body: a Model of the look's parts; offsets are read back once for moving.
function DefenceDrones.build(look: any, rbx: any, typeId: string): any
	local model, parts = rbx.Instance.new("Model"), {}
	model.Name = `Drone_{typeId}`
	local v = rbx.Vector3.new
	for _, spec in look.parts do
		local part = rbx.Instance.new(spec[1])
		part.Anchored, part.CanCollide = true, false
		if spec[2] then
			part.Shape = rbx.Enum.PartType[spec[2]]
		end
		part.Size = v(spec[3][1], spec[3][2], spec[3][3])
		part.Color = rbx.Color3.fromHex(spec[5])
		part.Parent = model
		table.insert(parts, {
			part = part,
			offset = rbx.CFrame.new(spec[4][1], spec[4][2], spec[4][3]),
		})
	end
	return { model = model, parts = parts, typeId = typeId }
end

function DefenceDrones.mount(_env: any, deps: Deps)
	local rbx, layout = deps.rbx, deps.layout
	local UDim2 = rbx.UDim2 -- bar sizes only; the bars live in the world, not the HUD
	local bulkMove = deps.bulkMove
		or function(parts: { any }, cframes: { any })
			workspace:BulkMoveTo(parts, cframes, rbx.Enum.BulkMoveMode.FireCFrameChanged)
		end
	local park = rbx.CFrame.new(table.unpack(DefenceDrones.PARK))
	local bodies, free, made = {}, {}, 0 -- bodies[id] = body; free[typeId] = { body }
	local barPool: { Bar }, barOwner: { [number]: Bar } = {}, {} -- barOwner[enemyId] = pool entry

	local function claim(e: any): any?
		local look = DefenceDrones.LOOK[e.typeId]
		if not look then
			return nil
		end
		local stash = free[e.typeId]
		local body = stash and table.remove(stash)
		if not body then
			if made >= DefenceDrones.BODIES then
				return nil -- the pool's spent: a late drone just isn't drawn
			end
			made += 1
			body = DefenceDrones.build(look, rbx, e.typeId)
			body.model.Parent = deps.parent
		end
		return body
	end

	local function release(id: number, body: any, moves: { any }, cframes: { any })
		for _, slot in body.parts do
			table.insert(moves, slot.part)
			table.insert(cframes, park)
		end
		bodies[id] = nil
		free[body.typeId] = free[body.typeId] or {}
		table.insert(free[body.typeId], body)
		local bar = barOwner[id]
		if bar then
			bar.gui.Enabled, bar.held, barOwner[id] = false, nil, nil
		end
	end

	local api = {}

	-- A live body's lead part (the hit flash's Adornee), or nil.
	function api.body(id: number): any?
		local body = bodies[id]
		return body and body.parts[1].part
	end

	-- One DefenceSync state push: claim, place, bar, release, one bulk move.
	function api.render(state: any)
		local moves, cframes, live = {}, {}, {}
		for _, e in state.enemies or {} do
			live[e.id] = true
			local body = bodies[e.id] or claim(e)
			bodies[e.id] = body or bodies[e.id]
			local look = body and DefenceDrones.LOOK[e.typeId]
			if body and look then
				local root = DefenceDrones.frame(look, layout, rbx, e.route, e.d)
				for _, slot in body.parts do
					table.insert(moves, slot.part)
					table.insert(cframes, root * slot.offset)
				end
				if e.hp < e.maxHp then -- damaged drones earn a bar; full ones show none
					local bar = barOwner[e.id]
					if not bar then
						for _, b in barPool do
							if not b.held then
								bar, b.held = b, e.id
								b.gui.Enabled, b.gui.Adornee = true, body.parts[1].part
								b.gui.StudsOffset = rbx.Vector3.new(0, look.bar, 0)
								barOwner[e.id] = b
								break
							end
						end
					end
					if bar then
						local left = math.max(e.hp / e.maxHp, 0)
						bar.fill.Size = UDim2.new(left, 0, 1, 0)
					end
				end
			end
		end
		for id, body in bodies do
			if not live[id] then
				release(id, body, moves, cframes)
			end
		end
		if #moves > 0 then
			bulkMove(moves, cframes)
		end
	end

	-- The bar pool is built once: 30 paper-chip gauges parked invisible until a drone bleeds.
	for _ = 1, DefenceDrones.BARS do
		local gui = rbx.Instance.new("BillboardGui")
		gui.Enabled, gui.Size = false, UDim2.new(5, 0, 0.7, 0)
		gui.MaxDistance = 120
		local back = rbx.Instance.new("Frame")
		back.Size, back.BackgroundColor3 = UDim2.new(1, 0, 1, 0), rbx.Color3.fromHex("#1e223c")
		back.Parent = gui
		local fill = rbx.Instance.new("Frame")
		fill.Size, fill.BackgroundColor3 = UDim2.new(1, 0, 1, 0), rbx.Color3.fromHex("#ff8a3d")
		fill.Parent = back
		gui.Parent = deps.parent
		table.insert(barPool, { gui = gui, fill = fill, held = nil })
	end
	return api
end

return table.freeze(DefenceDrones)
