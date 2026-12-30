-- Localization coverage (#1756): HardcodedUi guards `Text = "..."`; this spec guards every
-- other player-facing string in the simulator client. A phrase-like literal (a letter next
-- to a space, or ending a sentence) must sit in a keyed string-table entry — `key = "..."`,
-- the Rules.*_TEXT / module TEXT convention — or be allowlisted below with a reason.
-- Single-word text ("Equipped") looks identical to instance names: review owns those.
-- It also fails any games/*/Localization.csv that repeats a Source, its de-facto key.
local fs = require("@lune/fs")
local Rules = require("../templates/simulator/src/shared/Rules")

local CLIENT = "templates/simulator/src/client"

-- Non-linguistic literals allowed inline, each with a reason; a stale entry fails.
local ALLOWLIST = {
	['{prize}\\n<font size="{Theme.size("body", d.phone)}">{odds}</font>'] = "rich-text shell; the words are interpolated",
	['<font color="%s">×%s</font>'] = "rich-text shell around a ×N count",
}
-- `Module:` / `Module.fn:` prefixes every assert/error diagnostic — console, not a label.
local DIAGNOSTIC = "^%u[%w_%.]*:%s"

-- Each phrase-like literal on one line, as {lit, at, keyed}.
local function phrases(line: string): { { lit: string, at: number, keyed: boolean } }
	local out, pos = {}, 1
	while true do
		local at, stop, _, lit = string.find(line, "([\"`'])(.-)%1", pos)
		if not at then
			return out
		end
		pos = stop + 1
		local face = string.gsub(lit, "%b{}", "")
		local phrase = string.find(face, "%a%s")
			or string.find(face, "%s%a")
			or string.find(face, "%a%s*[!?]%s*$")
		if phrase then
			local before = string.sub(line, 1, at - 1)
			local keyed = string.match(before, "[%a_][%w_%.]*%s*=%s*$")
				or string.match(before, "%[%s*[\"'][^\"']*[\"']%s*%]%s*=%s*$")
			table.insert(out, { lit = lit, at = at, keyed = keyed ~= nil })
		end
	end
end

-- Line without its trailing comment; " ' ` literals are honoured (no long brackets here).
local function code(line: string): string
	local i, quote = 1, nil :: string?
	while i <= #line do
		local c = string.sub(line, i, i)
		if quote then
			if c == "\\" then
				i += 1
			elseif c == quote then
				quote = nil
			end
		elseif c == '"' or c == "'" or c == "`" then
			quote = c
		elseif string.sub(line, i, i + 1) == "--" then
			return string.sub(line, 1, i - 1)
		end
		i += 1
	end
	return line
end

-- Phrase literals in a file that sit outside a string-table entry or the allowlist.
local function violations(path: string, found: { string }, seen: { [string]: boolean })
	local n = 0
	for line in string.gmatch(fs.readFile(path) .. "\n", "(.-)\n") do
		n += 1
		for _, hit in phrases(code(line)) do
			seen[hit.lit] = true
			if
				not hit.keyed
				and not ALLOWLIST[hit.lit]
				and not string.match(hit.lit, DIAGNOSTIC)
			then
				table.insert(found, `{path}:{n}: {hit.lit}`)
			end
		end
	end
end

-- The Source (second) field of a csv row; a "quoted" cell escapes " as "" and may hold ,.
local function sourceOf(row: string): string
	local rest = string.sub(row, (string.find(row, ",", 1, true) or 0) + 1)
	if string.sub(rest, 1, 1) ~= '"' then
		return string.match(rest, "^[^,]*") or ""
	end
	local out, i = {}, 2
	while i <= #rest do
		local c = string.sub(rest, i, i)
		if c ~= '"' then
			table.insert(out, c)
		elseif string.sub(rest, i + 1, i + 1) == '"' then
			table.insert(out, '"')
			i += 1
		else
			break -- the bare quote closes the cell
		end
		i += 1
	end
	return table.concat(out)
end

local function duplicates(csv: string): { string }
	local seen, dupes, header = {}, {}, true
	for row in string.gmatch(csv .. "\n", "(.-)\n") do
		if header then
			header = false
		elseif row ~= "" then
			local source = sourceOf(row)
			if seen[source] then
				table.insert(dupes, source)
			end
			seen[source] = true
		end
	end
	return dupes
end

return function(t)
	t.test("flags loose phrases, not keyed entries, names, comments or diagnostics", function()
		local source = table.concat({
			'buy.Text = "Need more breeze"', -- keyed `Text =` is HardcodedUi's job
			'toast("You did it")',
			'fill("Frame", root, "Card")', -- one word: an instance name, not a phrase
			"tile(name, `Lv {n} up`)",
			'assert(ok, "Hud: bad state")', -- a diagnostic, not UI text
			'-- heading(p, "Old plan")', -- a quoted phrase inside a comment
			'heading = "Reset camera"',
		}, "\n")
		local hit = {}
		for line in string.gmatch(source .. "\n", "(.-)\n") do
			for _, p in phrases(code(line)) do
				if not p.keyed and not ALLOWLIST[p.lit] and not string.match(p.lit, DIAGNOSTIC) then
					table.insert(hit, p.lit)
				end
			end
		end
		t.expect(table.concat(hit, "|") == "You did it|Lv {n} up")
	end)

	t.test("simulator client: phrases are in string tables or the allowlist", function()
		local found, seen = {}, {}
		local function walk(dir: string)
			for _, file in fs.readDir(dir) do
				local path = `{dir}/{file}`
				if fs.isDir(path) then
					walk(path)
				elseif string.match(file, "%.luau$") then
					violations(path, found, seen)
				end
			end
		end
		walk(CLIENT)
		t.expect(#found == 0, `loose phrase literals: {table.concat(found, "; ")}`)
		for lit in ALLOWLIST do
			t.expect(seen[lit], `stale allowlist entry: {lit}`)
		end
	end)

	t.test("needsMore reads the price button's Need prefix", function()
		t.expect(Rules.needsMore("Need 120") and not Rules.needsMore("120"))
	end)

	t.test("duplicate sources are caught through quoting and escaped quotes", function()
		local csv = table.concat({
			"Key,Source,Context",
			',"Seeds, Tools & ""More""",',
			",Plain,",
			',"Seeds, Tools & ""More""",',
		}, "\n") .. "\n"
		t.expect(table.concat(duplicates(csv), ",") == 'Seeds, Tools & "More"')
	end)

	for _, slug in fs.readDir("games") do
		local path = `games/{slug}/Localization.csv`
		if fs.isFile(path) then
			t.test(`{slug}: Localization.csv has no duplicate sources`, function()
				local dupes = duplicates(fs.readFile(path))
				t.expect(#dupes == 0, `duplicated: {table.concat(dupes, ", ")}`)
			end)
		end
	end
end
