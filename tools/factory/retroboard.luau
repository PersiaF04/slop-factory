-- lune run tools/factory/retroboard [out.md]: the retro scoreboard (#487) from docs/retros/*.yaml.
local fs = require("@lune/fs")
local process = require("@lune/process")
local Retro = require("./retro")

local records, errors = Retro.loadAll()
if #errors > 0 then
	print(table.concat(errors, "\n"))
	process.exit(1)
end
local out = process.args[1] or `{Retro.DIR}/README.md`
if not fs.isDir(Retro.DIR) then
	fs.writeDir(Retro.DIR)
end
fs.writeFile(out, Retro.board(records))
print(`wrote {out}`)
