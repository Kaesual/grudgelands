--
-- Round 91.1 lane TEXTS: the character's next story quest (round91.1-plan.md
-- §3 "TEXTS, the personal line", ruling 4). The Nether portal's refusal for
-- Isquarre names it in a second line (grug_nether_portal). The pure half
-- (chain, next, line) takes the quest definitions, the character's state and
-- level and calls no `core`; tools/r911_texts/portable_test.lua drives it.
-- `player_line` is the engine half. Plain Lua 5.1, no globals.
--
local S = {}

-- The story of a finale: the finale's chain of prerequisites (a quest's
-- `prerequisites`, its data's `requires`), depth first, each quest's
-- prerequisites in the data's order before it, every quest once, the finale
-- last. `quests` maps an id to its definition; an unknown id is skipped.
function S.chain(quests, finale)
	local out, seen = {}, {}
	local function visit(id)
		if seen[id] or not quests[id] then return end
		seen[id] = true
		for _, prior in ipairs(quests[id].prerequisites or {}) do visit(prior) end
		out[#out + 1] = id
	end
	visit(finale)
	return out
end

-- The character's next story quest towards `finale`, or nil while it holds
-- the finale (in the log or turned in) or the finale is unknown.
-- `held(id)` answers "active", "completed" or nil; `level` is the
-- character's. Returns {def, how}: how = "active" (a quest of the story is
-- in the log: the first such), else for the first quest of the chain not
-- turned in "open" (it may take it now) or "level" (below the level it
-- opens at, `def.min_level`).
function S.next(quests, finale, held, level)
	if not quests[finale] or held(finale) then return nil end
	local chain = S.chain(quests, finale)
	for _, id in ipairs(chain) do
		if held(id) == "active" then return {def = quests[id], how = "active"} end
	end
	for _, id in ipairs(chain) do
		if not held(id) then
			local def = quests[id]
			return {def = def, how = (level or 0) < (def.min_level or 1) and "level" or "open"}
		end
	end
	return nil
end

local function round(n) return math.floor(n + 0.5) end

-- The giver's part: "<NPC>, <settlement> (x, z)", each piece left out when
-- unknown. `giver` = {name, settlement, x, z}, any field nil.
local function giver_text(giver)
	local text = giver.name or ""
	if giver.settlement then
		text = text ~= "" and (text .. ", " .. giver.settlement) or giver.settlement
	end
	if giver.x and giver.z then
		local at = ("(%d, %d)"):format(round(giver.x), round(giver.z))
		text = text ~= "" and (text .. " " .. at) or at
	end
	return text
end

-- The line for `found` (S.next's answer) and its quest's giver, or nil.
function S.line(found, giver)
	if not found then return nil end
	local title = found.def.title
	if found.how == "active" then
		return ("Continue your story quest: %s."):format(title)
	end
	local where = giver_text(giver or {})
	local subject = where ~= "" and (title .. " – " .. where) or title
	if found.how == "level" then
		return ("Your next story quest opens at level %d: %s."):format(found.def.min_level, subject)
	end
	return ("Your next story quest: %s."):format(subject)
end

-- The engine half: the line for `player` towards `finale`, or nil. The
-- giver is the quest's first giver (`def.npc`), its place the settlement
-- socket it stands on (labels.lua Q.giver_position).
local settlement_names
function S.player_line(player, finale)
	local Q = grug_quests
	local found = S.next(Q.registered_quests, finale, function(id) return Q.quest_held(player, id) end,
		grug_xp.get_level(player))
	if not found or found.how == "active" then return S.line(found) end
	if not settlement_names then
		settlement_names = {}
		for _, row in ipairs(grug_core.settlement_socket_settlements()) do
			settlement_names[row.key] = row.display_name
		end
	end
	local npc_id = found.def.npc
	local npc = npc_id and Q.registered_npcs[npc_id]
	local pos = npc_id and Q.giver_position(npc_id)
	return S.line(found, {name = npc and npc.title, settlement = npc and settlement_names[npc.settlement],
		x = pos and pos.x, z = pos and pos.z})
end

return S
