-- README freshness: every template is named in README.md, every tool in docs/factory-cli.md and
-- every spec field in docs/spec.md (both linked from it), and the tagline names every genre
-- template and every non-default style.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Style = require("../packages/framework/src/Style")

local SCHEMAS = "tools/factory/schemas"
-- Fields tools/factory/spec.luau adds to every template's schema.
local SHARED_FIELDS = { "uniqueMechanic", "audience", "style", "promo", "social" }
-- The README and the detail docs it moved its long sections into.
local DOCS = {
	"README.md",
	"docs/owner-guide.md",
	"docs/spec.md",
	"docs/factory-cli.md",
	"docs/checks.md",
	"docs/publish.md",
	"docs/measure.md",
	"docs/promote.md",
	"docs/liveops.md",
	"docs/templates.md",
	"docs/framework.md",
}

local function sorted(names: { string }): { string }
	table.sort(names)
	return names
end

return function(t)
	local readme = fs.readFile("README.md")
	local tagline = string.lower(string.match(readme, "\n([^\n]*from specs%.)\n") or "")

	local function mentions(text: string, word: string): boolean
		return string.find(text, `%f[%w]{word}%f[%W]`) ~= nil
	end

	t.test("README has a tagline", function()
		t.expect(tagline ~= "", "README.md lacks the '... from specs.' tagline")
	end)

	t.test("README lists each template once in the template table", function()
		local rows = {}
		for name in string.gmatch(readme, "\n| `(%l+)` |") do
			t.expect(
				not rows[name],
				`README.md lists template \`{name}\` twice; keep the newer row`
			)
			rows[name] = true
		end
	end)

	t.test("README names every template, also in the tagline", function()
		for _, name in sorted(fs.readDir("templates")) do
			t.expect(
				string.find(readme, `\`{name}\``, 1, true),
				`README.md lacks template \`{name}\``
			)
			t.expect(mentions(tagline, name), `README tagline lacks the {name} genre`)
		end
	end)

	t.test("README tagline names every non-default style", function()
		for _, name in Style.NAMES do
			t.expect(
				name == "classic" or mentions(tagline, name),
				`README tagline lacks the {name} style`
			)
		end
	end)

	-- The tool index and the spec field list moved out of the README into docs it links.
	local function linked(doc: string)
		t.expect(
			string.find(readme, `(docs/{doc})`, 1, true)
				or string.find(readme, `(docs/{doc}#`, 1, true),
			`README.md lacks a link to docs/{doc}`
		)
		return fs.readFile(`docs/{doc}`)
	end

	t.test("docs/factory-cli.md, linked from the README, names every tool", function()
		local cli = linked("factory-cli.md")
		for _, name in sorted(fs.readDir("tools")) do
			t.expect(
				string.find(cli, `tools/{name}`, 1, true),
				`docs/factory-cli.md lacks tools/{name}`
			)
		end
	end)

	t.test("docs/spec.md, linked from the README, names every spec field", function()
		local spec = linked("spec.md")
		local fields = table.clone(SHARED_FIELDS)
		for _, file in sorted(fs.readDir(SCHEMAS)) do
			local schema = serde.decode("json", fs.readFile(`{SCHEMAS}/{file}`))
			for field in schema.properties do
				table.insert(fields, field)
			end
		end
		for _, field in fields do
			t.expect(
				string.find(spec, `\`{field}\``, 1, true),
				`docs/spec.md lacks spec field \`{field}\``
			)
		end
	end)

	-- Every `lune run tools/...` command in the docs must still resolve: the tool
	-- directory or file exists, a `tools/<tool>/<sub>` path names a real file, and
	-- each bare-word argument is a subcommand named in the tool's own sources or a
	-- game slug (catches a renamed or removed command, like the `--dry-run` drift).
	-- Commands are read out of backtick spans and standalone lines only, so prose
	-- words after a command are never mistaken for its arguments.
	t.test("documented lune commands still exist", function()
		for _, doc in DOCS do
			local text = fs.readFile(doc)
			local commands = {}
			for cmd in string.gmatch(text, "`(lune run tools/[^`\n]+)`") do
				commands[cmd] = true
			end
			for cmd in string.gmatch(text, "\n%s*(lune run tools/[^\n`]+)") do
				commands[cmd] = true
			end
			for cmd in commands do
				local tool = string.match(cmd, "lune run tools/([%w_%-]+)")
				local toolPath = `tools/{tool}`
				local toolPat = string.gsub(tool, "%-", "%%-")
				t.expect(
					fs.isDir(toolPath) or fs.isFile(`{toolPath}.luau`),
					`{doc}: lune run tools/{tool} has no matching tool`
				)
				local sub = string.match(cmd, `lune run tools/{toolPat}/([%w_%-]+)`)
				if sub then
					t.expect(
						fs.isFile(`{toolPath}/{sub}.luau`)
							or fs.isFile(`{toolPath}/{sub}/init.luau`)
							or fs.isDir(`{toolPath}/{sub}`),
						`{doc}: tools/{tool}/{sub} does not exist`
					)
				end
				local source = ""
				if fs.isDir(toolPath) then
					for _, file in fs.readDir(toolPath) do
						local path = `{toolPath}/{file}`
						if string.match(file, "%.luau$") and fs.isFile(path) then
							source ..= fs.readFile(path)
						end
					end
				else
					source = fs.readFile(`{toolPath}.luau`)
				end
				local rest = string.match(cmd, `lune run tools/{toolPat}[%w_%-/]*(.*)`)
				for token in string.gmatch(rest or "", "%S+") do
					local word = string.match(token, "^(%a[%a%-]+)$")
					if word then
						t.expect(
							string.find(source, word, 1, true) ~= nil or fs.isDir(`games/{word}`),
							`{doc}: tools/{tool} has no \`{word}\` subcommand`
						)
					end
				end
			end
		end
	end)

	t.test("every relative link in the README and its detail docs resolves", function()
		for _, doc in DOCS do
			local dir = string.match(doc, "^(.*)/") or "."
			for target in string.gmatch(fs.readFile(doc), "%]%(([^)%s]+)%)") do
				local path = string.match(target, "^([^#]*)")
				if path ~= "" and not string.match(path, "^%a+:") then
					local full = `{dir}/{path}`
					t.expect(
						fs.isFile(full) or fs.isDir(full),
						`{doc}: link {target} does not resolve`
					)
				end
			end
		end
	end)

	t.test("the factory loop numbers each step once, in order", function()
		-- A union merge that keeps both sides of a step leaves it twice; one line per step.
		local loop = string.match(readme, "## The factory loop\n(.-)\n## ") or ""
		local steps = {}
		for n in string.gmatch("\n" .. loop, "\n(%d+)%. %*%*") do
			table.insert(steps, tonumber(n))
		end
		t.expect(#steps > 0, "README.md lacks the factory loop steps")
		for i, n in steps do
			t.expect(n == i, `factory loop step {i} is numbered {n}: keep the newer copy only`)
		end
	end)

	t.test("no README paragraph opens twice (a union merge kept both copies)", function()
		local seen = {}
		for line in string.gmatch(readme, "[^\n]+") do
			local opening = string.sub(line, 1, 60)
			if #line > 200 then -- prose paragraphs, not table rows or headings
				t.expect(not seen[opening], `two paragraphs open "{opening}": merge them into one`)
				seen[opening] = true
			end
		end
	end)
end
