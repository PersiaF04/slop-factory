-- tools/capture scenarios (#1756): every scenario and device snippet compiles as Luau with the
-- shared prelude, and names only known devices and datamodels, so a laptop run never dies on a typo.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")

local DIR = "tools/capture/scenarios"
local MODELS = { Edit = true, Client = true, Server = true }

local function text(luauField: any): string
	return if type(luauField) == "table" then table.concat(luauField, "\n") else luauField
end

return function(t)
	local prelude = fs.readFile(`{DIR}/_lib.luau`)
	local devices = serde.decode("json", fs.readFile("tools/capture/devices.json"))
	local function compiles(label: string, body: string)
		local ok, err =
			pcall(luau.compile, `local DEVICE = ""\nlocal function _()\n{prelude}\n{body}\nend`)
		t.expect(ok, `{label}: {err}`)
	end
	t.test("the device setter compiles and every device has a name", function()
		compiles("devices.json", text(devices.luau))
		for id, device in devices.list do
			t.expect(type(device.name) == "string", `device {id} has no name`)
		end
	end)
	t.test("every scenario's setup and assertions compile", function()
		local count = 0
		for _, file in fs.readDir(DIR) do
			if string.match(file, "%.json$") then
				count += 1
				local raw = serde.decode("json", fs.readFile(`{DIR}/{file}`))
				for _, list in { raw.setup or {}, raw.assert or {} } do
					for i, step in list do
						t.expect(
							MODELS[step.datamodel or "Client"],
							`{file}[{i}]: datamodel {step.datamodel}`
						)
						compiles(`{file}[{i}]`, text(step.luau))
					end
				end
				for _, shot in raw.shots or {} do
					t.expect(devices.list[shot.device], `{file}: unknown device {shot.device}`)
				end
			end
		end
		t.expect(count >= 10, `only {count} scenarios`)
	end)
end
