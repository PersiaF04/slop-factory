--!strict
-- Standout Games nomination draft (growth research rec 15; Home's curated slot for novel games):
-- for a game whose retro record says scale, a Markdown draft with its novelty statement (the
-- spec's `uniqueMechanic`) and the numbers behind the verdict. The owner reviews it and submits
-- it in Creator Hub; nothing here sends anything.
local Standout = {}

local function pct(rate: number): string
	return string.format("%.1f%%", rate * 100)
end

-- The draft, or nil and why there is none.
function Standout.draft(spec: any, record: any?): (string?, string?)
	if not record then
		return nil, `{spec.slug}: no results record in docs/retros/; run factory retro first`
	elseif record.verdict ~= "scale" then
		return nil, `{spec.slug}: verdict is {record.verdict}; only a scale game is nominated`
	elseif type(spec.uniqueMechanic) ~= "string" or spec.uniqueMechanic == "" then
		return nil, `{spec.slug}: the spec has no uniqueMechanic to nominate it on`
	end
	return table.concat({
		`# Standout Games nomination: {spec.name}`,
		"",
		`**What no other game does:** {spec.uniqueMechanic}`,
		"",
		`- Genre template: {spec.template}; launched {record.launched}`,
		`- D1 retention {pct(record.d1_retention)}, D7 {pct(record.d7_retention)}`,
		`- Average session {record.avg_session_minutes} min; {record.robux_per_visit} Robux per visit`,
		"",
		"Draft for the owner: check every claim, then submit it in Creator Hub.",
	}, "\n"),
		nil
end

return Standout
