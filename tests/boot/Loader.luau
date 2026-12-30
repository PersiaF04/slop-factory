-- Boot harness (#1756): a template's place from its default.project.json as @lune/roblox
-- Instances (Rojo's file rules), whose modules load with Roblox's globals: `game`,
-- `workspace`, `script`, and instance and relative string `require`.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local serde = require("@lune/serde")

local Loader = {}

local KIND = { client = "LocalScript", server = "Script" }

-- WaitForChild (@lune/roblox has none): the child, nil on a timeout, else the loader's `missing`
-- hook (an error where Roblox would hang). Lune panics on implementMethod inside a require.
local active: any = nil
local function install()
	roblox.implementMethod("Instance", "WaitForChild", function(inst, name: string, wait: number?)
		local child = inst:FindFirstChild(name)
		return if child or wait then child else active.missing(inst, name)
	end)
end

-- "X.client.luau" -> "X", "LocalScript"; "X.luau" -> "X", "ModuleScript"; else nil.
local function scriptName(file: string): (string?, string?)
	local base, kind = string.match(file, "^(.-)%.(%a+)%.luau?$")
	if base and KIND[kind] then
		return base, KIND[kind]
	end
	base = string.match(file, "^(.-)%.luau?$")
	return base, if base then "ModuleScript" else nil
end

-- A Rojo `$path`: a script file (its source in Source), or a folder of them.
local function build(name: string, path: string): any
	local inst
	if fs.isFile(path) then
		local _, class = scriptName(string.match(path, "[^/]+$") :: string)
		inst = roblox.Instance.new(class or "ModuleScript")
		inst.Source = fs.readFile(path)
	else
		for _, file in fs.readDir(path) do
			local base, class = scriptName(file)
			if base == "init" then
				inst = roblox.Instance.new(class)
				inst.Source = fs.readFile(`{path}/{file}`)
			end
		end
		inst = inst or roblox.Instance.new("Folder")
		for _, file in fs.readDir(path) do
			local base = if fs.isDir(`{path}/{file}`) then file else scriptName(file)
			if base and base ~= "init" then
				build(base, `{path}/{file}`).Parent = inst
			end
		end
	end
	inst.Name = name
	return inst
end

-- Each `$path` is read and built once; every place gets its own clone (the boot specs build
-- the same trees dozens of times, and the disk reads were a third of their time).
local built: { [string]: any } = {}

-- The place: a DataModel of the project's tree, minus a `$path` not on disk (unvendored).
function Loader.place(project: string): any
	local root = string.match(project, "^(.*)/[^/]+$") or "."
	local game = roblox.Instance.new("DataModel")
	local function node(name: string, spec: any, parent: any)
		local inst, path = nil, spec["$path"] and `{root}/{spec["$path"]}`
		if parent == game then
			inst = game:GetService(spec["$className"] or name)
		elseif path then
			if not fs.isFile(path) and not fs.isDir(path) then
				return
			end
			built[path] = built[path] or build(name, path)
			inst = built[path]:Clone()
			inst.Name = name
		else
			inst = roblox.Instance.new(spec["$className"] or "Folder")
			inst.Name = name
		end
		for key, child in spec do
			if string.sub(key, 1, 1) ~= "$" then
				node(key, child, inst)
			end
		end
		if parent ~= game then
			inst.Parent = parent
		end
	end
	for key, child in serde.decode("json", fs.readFile(project)).tree do
		if string.sub(key, 1, 1) ~= "$" then
			node(key, child, game)
		end
	end
	return game
end

-- A loader over one place. `globals` adds or overrides Roblox globals (task, services).
function Loader.new(project: string, globals: { [string]: any }?)
	if not active then
		install()
	end
	local game = Loader.place(project)
	local self = { game = game, env = { game = game, workspace = game:GetService("Workspace") } }
	for name, value in roblox do -- the datatypes and Enum; not the lowercase file helpers
		self.env[name] = if string.match(name, "^%u") then value else nil
	end
	for key, value in globals or {} do
		self.env[key] = value
	end
	self.fixes = {} :: { [string]: (any) -> () } -- by module path, run once it has loaded
	function self.missing(inst: any, name: string): any
		error(`infinite yield: {inst:GetFullName()}:WaitForChild("{name}")`, 3)
	end
	active = self

	local cache = {}
	-- Roblox's string require: "./X" and "../X" from script.Parent.
	local function resolve(from: any, path: string): any
		local at = from.Parent
		for _, part in string.split(path, "/") do
			if part == ".." then
				at = at.Parent
			elseif part ~= "." then
				at = at:FindFirstChild(part)
				assert(at, `require("{path}") from {from:GetFullName()}: no {part}`)
			end
		end
		return at
	end
	local function require(from: any, target: any): any
		target = if type(target) == "string" then resolve(from, target) else target
		assert(target:IsA("ModuleScript"), `require: {target:GetFullName()} is not a module`)
		local key = target:GetFullName()
		if cache[key] == nil then
			cache[key] = self.load(target)()
			local fix = self.fixes[key]
			if fix then
				fix(cache[key])
			end
		end
		return cache[key]
	end
	-- A script's body as a function, run in its own copy of the globals.
	function self.load(inst: any): () -> any
		local scope = table.clone(self.env) -- luau.load reads the table, not an __index chain
		scope.script = inst
		scope.require = function(target: any): any
			return require(inst, target)
		end
		return luau.load(
				inst.Source,
				{ debugName = inst:GetFullName(), environment = scope }
			) :: any
	end
	function self.require(inst: any): any
		return require(inst, inst)
	end
	return self
end

return Loader
