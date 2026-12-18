-- Round 91.1 lane CHEST portable test (round91.1-plan.md rulings 8-10, §3 and
-- §4 CHEST). Loads the REAL default/functions.lua (can_interact_with_node,
-- the rule of before), default/containers.lua (locked_access, THE ownership
-- question; Sort, the label, the upgrade), default/chests.lua (the locked
-- chest's callbacks and its open variant), the REAL claim model
-- (grug_housing/registry.lua) and the REAL interaction guard and chest rule
-- (grug_housing/interaction.lua, installed as at the first server step)
-- under a small fake engine, and checks every action (open, take, put,
-- move, sort, label, upgrade, dig when empty) of every actor against a
-- locked chest placed by each of them:
--   A  an account claim (ruling 8): two members, a non-member character of
--      the same account, a permitted stranger ("everything") and a stranger,
--      in a draft of the account stone (each placer only), the activated
--      claim fuelled and empty (the members and nobody else, whoever placed
--      the chest; nothing is written) and after the stone is gone (each
--      placer again); the open variant; protection_bypass;
--   B  the takeover in a personal claim (ruling 10): a draft and an empty
--      claim take nothing over; inside the active claim the claim owner
--      takes over a chest whose owner holds no permission at the first
--      access (right-click, a take, digging), the owner field and the hover
--      text follow, one action line; a chest of a player with "interact" or
--      "everything" stays theirs, and falls to the claim owner once the
--      permission is taken away; a player with "everything" never takes
--      over; a taken-over chest stays the claim owner's when the fuel ends;
--   O  outside any claim a locked chest answers its owner as before.
--
-- Usage (repo root): luajit tools/r911_chest/portable_test.lua [repo]

local repo = arg and arg[1] or "."

local failures, checks = 0, 0
local function check(ok, label)
	checks = checks + 1
	if not ok then
		failures = failures + 1
		print("FAIL " .. label)
	end
	return ok
end
local function eq(actual, expected, label)
	return check(actual == expected, label .. " (got " .. ("%q"):format(tostring(actual)) ..
		", expected " .. ("%q"):format(tostring(expected)) .. ")")
end

------------------------------------------------------------------------------
-- The fake engine.
------------------------------------------------------------------------------
local function noop() end

local function key(pos) return pos.x .. "," .. pos.y .. "," .. pos.z end

local ItemStackMT = {}
ItemStackMT.__index = ItemStackMT
function ItemStack(spec)
	if type(spec) == "table" then spec = spec:to_string() end
	local name, count = tostring(spec or ""):match("^(%S*)%s*(%d*)")
	count = tonumber(count) or (name ~= "" and 1 or 0)
	if name == "" then count = 0 end
	return setmetatable({name = name, count = count}, ItemStackMT)
end
function ItemStackMT:get_name() return self.name end
function ItemStackMT:get_count() return self.count end
function ItemStackMT:is_empty() return self.count == 0 end
function ItemStackMT:take_item(n)
	n = math.min(n or 1, self.count)
	self.count = self.count - n
	if self.count == 0 then self.name = "" end
	return ItemStack(n > 0 and (self.name .. " " .. n) or "")
end
function ItemStackMT:to_string()
	return self.count == 0 and "" or (self.name .. " " .. self.count)
end

local function new_inventory()
	local lists = {}
	local inv = {}
	function inv:set_size(list, size)
		lists[list] = lists[list] or {}
		for i = 1, size do lists[list][i] = lists[list][i] or ItemStack("") end
		for i = size + 1, #lists[list] do lists[list][i] = nil end
	end
	function inv:get_size(list) return lists[list] and #lists[list] or 0 end
	function inv:get_list(list) return lists[list] end
	function inv:get_stack(list, i) return ItemStack(lists[list][i]) end
	function inv:set_stack(list, i, stack) lists[list][i] = ItemStack(stack) end
	function inv:is_empty(list)
		for _, stack in ipairs(lists[list] or {}) do
			if not stack:is_empty() then return false end
		end
		return true
	end
	return inv
end

local nodes, metas = {}, {}
local function new_meta()
	local fields, inv = {}, new_inventory()
	return {
		get_string = function(_, k) return fields[k] or "" end,
		set_string = function(_, k, v) fields[k] = v ~= "" and v or nil end,
		get_inventory = function() return inv end,
	}
end
local function meta_at(pos)
	local k = key(pos)
	metas[k] = metas[k] or new_meta()
	return metas[k]
end

local afters, logs, privs = {}, {}, {}
local mods_loaded, receive_fields = {}, {}
local registered_nodes = {air = {name = "air", drawtype = "airlike"}}
local players = {}

core = setmetatable({
	registered_nodes = registered_nodes,
	registered_items = {},
	register_node = function(name, def)
		name = name:gsub("^:", "")
		def.name = name
		registered_nodes[name] = def
	end,
	register_on_player_receive_fields = function(fn) receive_fields[#receive_fields + 1] = fn end,
	register_on_mods_loaded = function(fn) mods_loaded[#mods_loaded + 1] = fn end,
	after = function(_, fn, ...) afters[#afters + 1] = {fn = fn, args = {...}} end,
	get_node = function(pos) return nodes[key(pos)] or {name = "air", param2 = 0} end,
	swap_node = function(pos, node) nodes[key(pos)] = {name = node.name, param2 = node.param2} end,
	get_meta = meta_at,
	log = function(level, text) logs[#logs + 1] = level .. ": " .. text end,
	pos_to_string = function(pos) return "(" .. pos.x .. "," .. pos.y .. "," .. pos.z .. ")" end,
	check_player_privs = function(who, priv)
		local name = type(who) == "string" and who or who:get_player_name()
		return privs[name] ~= nil and privs[name][priv] == true
	end,
	get_item_group = function() return 0 end,
	get_us_time = function() return 0 end,
	settings = {get_bool = function(_, _, fallback) return fallback end, get = function() return nil end},
	formspec_escape = function(s) return s end,
	strip_colors = function(s) return s end,
	get_player_by_name = function(name) return players[name] end,
	get_translator = function()
		return function(s, ...)
			local args = {...}
			return (s:gsub("@(%d)", function(i) return tostring(args[tonumber(i)]) end))
		end
	end,
}, {__index = function() return noop end})
minetest = core

function table.copy(t, seen)
	if type(t) ~= "table" then return t end
	seen = seen or {}
	if seen[t] then return seen[t] end
	local out = {}
	seen[t] = out
	for k, v in pairs(t) do out[table.copy(k, seen)] = table.copy(v, seen) end
	return setmetatable(out, getmetatable(t))
end
vector = {
	equals = function(a, b) return a.x == b.x and a.y == b.y and a.z == b.z end,
	distance = function(a, b)
		local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
		return math.sqrt(dx * dx + dy * dy + dz * dz)
	end,
}

local function run_afters()
	while #afters > 0 do
		local job = table.remove(afters, 1)
		job.fn(unpack(job.args))
	end
end

-- The game's mods the files reach at run time.
local sorts = 0
grug_inventory = {
	SORT_COOLDOWN_US = 1,
	consume_lists = function() return {"main"} end,
	sort_list = function() sorts = sorts + 1 end,
}
local guards = {}
grug_core = {
	register_interaction_guard = function(fn) guards[#guards + 1] = fn end,
	register_protection_reason = noop,
	-- grug_core/protection.lua: a guard's refusal yields to protection_bypass.
	interaction_guarded = function(pos, name)
		for _, guard in ipairs(guards) do
			if guard(pos, name) then return not core.check_player_privs(name, "protection_bypass") end
		end
		return false
	end,
	feed = noop,
}

-- The claims: the REAL model on a memory store and a clock.
local store, clock = {}, 1000000
local M = dofile(repo .. "/mods/PLAYER/grug_housing/registry.lua")({
	storage = {
		get_string = function(k) return store[k] or "" end,
		set_string = function(k, v) store[k] = v ~= "" and v or nil end,
		keys = function()
			local out = {}
			for k in pairs(store) do out[#out + 1] = k end
			table.sort(out)
			return out
		end,
	},
	now = function() return clock end,
})
-- api.lua's one-line wrappers over the model.
grug_housing = {claim_at = M.claim_at, is_active = M.is_active, is_draft = M.is_draft,
	permission = M.permission, is_owner = M.is_owner,
	STONE_ITEMS = {["grug_housing:claim_stone"] = "", ["grug_housing:account_stone"] = "account"}}
dofile(repo .. "/mods/PLAYER/grug_housing/interaction.lua")
core.is_protected = function(pos, name)
	if core.check_player_privs(name, "protection_bypass") then return false end
	return (M.protects(pos, name, function() return false end))
end

-- The real default files.
default = {get_translator = core.get_translator()}
dofile(repo .. "/mods/BASE/default/functions.lua")
default.node_formspec = {max_distance = 10, retarget = noop, refresh = noop}
dofile(repo .. "/mods/BASE/default/containers.lua")
dofile(repo .. "/mods/BASE/default/chests.lua")
-- The form's look is tested elsewhere (tools/r67_containers).
default.chest.get_chest_formspec = function() return "form" end
local C = default.containers
check(type(C.locked_access) == "function", "the one ownership question exists")

-- The mods-loaded phase and the first server step: the guard wraps every
-- node, the locked chests and their open variants included.
for _, fn in ipairs(mods_loaded) do fn() end
run_afters()
check(grug_housing.interaction_guard_report ~= nil, "the interaction guard is installed")

------------------------------------------------------------------------------
-- Players, chests and the eight actions.
------------------------------------------------------------------------------
local function new_player(name)
	local inv = new_inventory()
	inv:set_size("main", 8)
	local p = {
		get_player_name = function() return name end,
		is_player = function() return true end,
		get_pos = function() return {x = 0, y = 0, z = 0} end,
		get_inventory = function() return inv end,
		get_wielded_item = function() return ItemStack("") end,
	}
	players[name] = p
	return p
end

local LOCKED = "default:chest_locked"
local function place_locked(placer, pos)
	nodes[key(pos)] = {name = LOCKED, param2 = 0}
	metas[key(pos)] = nil
	local def = registered_nodes[LOCKED]
	def.on_construct(pos)
	def.after_place_node(pos, placer)
	return pos
end
local function owner_of(pos) return meta_at(pos):get_string("owner") end
local function node_def(pos) return registered_nodes[core.get_node(pos).name] end

local ACTIONS = {"open", "take", "put", "move", "sort", "label", "upgrade", "dig"}
local function act(action, pos, player)
	local name = player:get_player_name()
	local def = node_def(pos)
	local inv = meta_at(pos):get_inventory()
	player.get_pos = function() return {x = pos.x + 1, y = pos.y, z = pos.z} end
	if action == "open" then
		default.chest.open_chests[name] = nil
		def.on_rightclick(pos, core.get_node(pos), player, ItemStack(""))
		afters = {}
		local opened = default.chest.open_chests[name] ~= nil
		default.chest.open_chests[name] = nil
		nodes[key(pos)].name = LOCKED -- the lid closes again
		return opened
	elseif action == "take" then
		return def.allow_metadata_inventory_take(pos, "main", 1, ItemStack("s:gold 3"), player) > 0
	elseif action == "put" then
		return def.allow_metadata_inventory_put(pos, "main", 1, ItemStack("s:gold 3"), player) > 0
	elseif action == "move" then
		return def.allow_metadata_inventory_move(pos, "main", 1, "main", 2, 3, player) > 0
	elseif action == "sort" then
		local before = sorts
		C.receive(pos, player, {[C.FIELDS.sort] = "Sort"}, {})
		return sorts > before
	elseif action == "label" then
		meta_at(pos):set_string(C.LABEL_KEY, "")
		C.receive(pos, player, {[C.FIELDS.label] = "Mine", [C.FIELDS.save] = "Save"}, {})
		local done = meta_at(pos):get_string(C.LABEL_KEY) == "Mine"
		meta_at(pos):set_string(C.LABEL_KEY, "")
		return done
	elseif action == "upgrade" then
		player:get_inventory():set_stack("main", 1, ItemStack("grug_materials:steel_bar 8"))
		C.upgrade(pos, player, 2)
		local done = core.get_node(pos).name == LOCKED .. "_steel"
		player:get_inventory():set_stack("main", 1, ItemStack(""))
		nodes[key(pos)].name = LOCKED -- back to the first tier
		inv:set_size("main", 32)
		C.update_infotext(pos)
		return done
	elseif action == "dig" then
		-- core.node_dig: the node's can_dig, then the protection check.
		inv:set_stack("main", 1, ItemStack(""))
		return def.can_dig(pos, player) == true and not core.is_protected(pos, name)
	end
end

-- Every action of every actor against every chest; `want(actor, placer)`.
local function sweep(label, actors, chests, want)
	for _, chest in ipairs(chests) do
		for _, actor in ipairs(actors) do
			local expected = want(actor:get_player_name(), chest.placer)
			for _, action in ipairs(ACTIONS) do
				eq(act(action, chest.pos, actor), expected, ("%s: %s, %s on %s's chest"):format(
					label, actor:get_player_name(), action, chest.placer))
			end
		end
		eq(owner_of(chest.pos), chest.placer, label .. ": the owner field of " .. chest.placer ..
			"'s chest is unchanged")
	end
end

local function log_count(pattern)
	local n = 0
	for _, line in ipairs(logs) do
		if line:find(pattern, 1, true) then n = n + 1 end
	end
	return n
end

------------------------------------------------------------------------------
-- A. The account claim (ruling 8).
------------------------------------------------------------------------------
do
	local OWNER = M.owner_text("acc1", "accord")
	local mem1, mem2 = new_player("mem1"), new_player("mem2")
	local alt = new_player("alt") -- the same account, a personal character
	local friend, stranger = new_player("friend"), new_player("stranger")
	M.join("mem1", OWNER)
	M.join("mem2", OWNER)
	local actors = {mem1, mem2, alt, friend, stranger}
	local members = {mem1 = true, mem2 = true}

	-- The draft of the account stone: it decides nothing.
	local stone = {x = 10, y = 0, z = 10}
	local draft = M.create("mem1", stone, M.ACCOUNT)
	check(M.is_draft(draft), "A the account stone's draft")
	local chests = {}
	for i, placer in ipairs({mem1, alt, friend, stranger}) do
		chests[i] = {placer = placer:get_player_name(),
			pos = place_locked(placer, {x = 2 + 3 * i, y = 1, z = 20})}
	end
	sweep("A draft", actors, chests, function(actor, placer) return actor == placer end)

	-- Activated: the members and nobody else, fuelled ...
	eq(M.activate(draft, 5), 5, "A the account claim activated")
	eq(draft.owner, OWNER, "A ...owned by the account")
	M.set_permission(draft, "friend", "everything")
	check(M.is_active(draft), "A fuelled")
	sweep("A fuelled", actors, chests, function(actor) return members[actor] == true end)

	-- ... and empty: the stone stands, nothing protects, the chest stays the
	-- members'.
	clock = draft.paid_until + 1
	check(not M.is_active(draft) and M.claim_at(stone) == draft, "A empty, the stone stands")
	sweep("A empty", actors, chests, function(actor) return members[actor] == true end)
	eq(log_count("takes over"), 0, "A nothing taken over, nothing logged")
	eq(meta_at(chests[3].pos):get_string("infotext"), "Locked Chest (owned by friend)",
		"A the hover text still names the placer")

	-- The open variant answers the same (the right-click swaps to it).
	local pos = chests[3].pos
	nodes[key(pos)].name = LOCKED .. "_open"
	eq(registered_nodes[LOCKED .. "_open"].allow_metadata_inventory_take(pos, "main", 1,
		ItemStack("s:gold 1"), friend), 0, "A the open variant refuses its placer")
	eq(registered_nodes[LOCKED .. "_open"].allow_metadata_inventory_take(pos, "main", 1,
		ItemStack("s:gold 1"), mem2), 1, "A the open variant answers a member")
	nodes[key(pos)].name = LOCKED

	-- protection_bypass passes as before.
	local admin = new_player("admin")
	privs.admin = {protection_bypass = true}
	for _, action in ipairs(ACTIONS) do
		eq(act(action, chests[4].pos, admin), true, "A protection_bypass: " .. action)
	end
	eq(owner_of(chests[4].pos), "stranger", "A ...and takes nothing over")

	-- The stone gone: every chest answers its placer again.
	M.remove(draft, "picked_up")
	check(M.claim_at(stone) == nil, "A the stone is gone")
	sweep("A gone", actors, chests, function(actor, placer) return actor == placer end)
end

------------------------------------------------------------------------------
-- B. The takeover in a personal claim (ruling 10).
------------------------------------------------------------------------------
do
	clock = 2000000
	local claimer = new_player("claimer")
	local helper, pal = new_player("helper"), new_player("pal")
	local outsider, other = new_player("outsider"), new_player("other")
	local actors = {claimer, helper, pal, outsider, other}
	M.issue("claimer", 30, false)
	local stone = {x = 10, y = 0, z = 1000}
	local claim = M.create("claimer", stone, "")
	local function at(i) return {x = 3 * i, y = 1, z = 990} end
	local chests = {}
	for i, placer in ipairs({claimer, helper, pal, outsider}) do
		chests[i] = {placer = placer:get_player_name(), pos = place_locked(placer, at(i))}
	end
	local own, helps, pals, outs = chests[1], chests[2], chests[3], chests[4]

	-- A draft takes nothing over.
	sweep("B draft", actors, chests, function(actor, placer) return actor == placer end)

	M.activate(claim, 5)
	M.set_permission(claim, "helper", "interact")
	M.set_permission(claim, "pal", "everything")
	check(M.is_active(claim), "B active")

	-- Permitted players' chests stay theirs; the claim owner keeps its own.
	local function owner_only_rule(label, chest, owner)
		for _, actor in ipairs(actors) do
			local name = actor:get_player_name()
			for _, action in ipairs(ACTIONS) do
				-- "interact" builds and digs nothing in the claim (housing.md §6.2).
				local want = name == owner and not (action == "dig" and name == "helper")
				eq(act(action, chest.pos, actor), want,
					("B %s: %s, %s"):format(label, name, action))
			end
		end
		eq(owner_of(chest.pos), owner, "B " .. label .. ": the owner field")
	end
	owner_only_rule("the claim owner's own chest", own, "claimer")
	owner_only_rule("the chest of a player with interact", helps, "helper")
	owner_only_rule("the chest of a player with everything", pals, "pal")

	-- A chest whose owner holds no permission: nobody else takes it over,
	-- not the player with "everything", not its owner (the guard and the
	-- rule refuse it).
	for _, actor in ipairs({pal, helper, outsider, other}) do
		for _, action in ipairs(ACTIONS) do
			eq(act(action, outs.pos, actor), false,
				("B outsider's chest: %s, %s refused"):format(actor:get_player_name(), action))
		end
	end
	eq(owner_of(outs.pos), "outsider", "B ...and nobody took it over")
	eq(log_count("takes over"), 0, "B ...no takeover logged")

	-- The claim owner's first access takes it over (the right-click).
	eq(act("open", outs.pos, claimer), true, "B the claim owner opens the outsider's chest")
	eq(owner_of(outs.pos), "claimer", "B the owner field is the claim owner's")
	eq(meta_at(outs.pos):get_string("infotext"), "Locked Chest (owned by claimer)",
		"B the hover text follows")
	eq(log_count("action: claimer takes over the locked chest of outsider at (12,1,990)"), 1,
		"B one action line records it")
	for _, action in ipairs(ACTIONS) do
		eq(act(action, outs.pos, claimer), true, "B the claim owner then: " .. action)
		eq(act(action, outs.pos, outsider), false, "B the former owner then: " .. action)
	end
	eq(log_count("takes over"), 1, "B later accesses log nothing")

	-- A take and digging take over too (first access by another path).
	local by_take = {placer = "outsider", pos = place_locked(outsider, at(6))}
	eq(act("take", by_take.pos, claimer), true, "B a take by the claim owner")
	eq(owner_of(by_take.pos), "claimer", "B ...takes the chest over")
	local by_dig = {placer = "other", pos = place_locked(other, at(7))}
	eq(act("dig", by_dig.pos, claimer), true, "B the claim owner digs an empty chest")
	eq(owner_of(by_dig.pos), "claimer", "B ...taken over first")

	-- A permission taken away: the chest falls to the claim owner.
	M.set_permission(claim, "helper", nil)
	eq(act("open", helps.pos, helper), false, "B the former helper is refused")
	eq(owner_of(helps.pos), "helper", "B ...which takes nothing over")
	eq(act("sort", helps.pos, claimer), true, "B the claim owner sorts it")
	eq(owner_of(helps.pos), "claimer", "B ...and takes it over")
	eq(meta_at(helps.pos):get_string("infotext"), "Locked Chest (owned by claimer)",
		"B ...the hover text follows")
	-- "everything" never takes over, also a chest that falls.
	local late = {placer = "other", pos = place_locked(other, at(8))}
	eq(act("open", late.pos, pal), false, "B the player with everything is refused")
	eq(act("label", late.pos, pal), false, "B ...also for the label")
	eq(owner_of(late.pos), "other", "B ...and takes nothing over")

	-- An empty claim takes nothing over; a chest taken over stays.
	clock = claim.paid_until + 1
	check(not M.is_active(claim), "B the claim is empty")
	local empty = {placer = "other", pos = place_locked(other, at(9))}
	sweep("B empty", actors, {empty, late}, function(actor, placer) return actor == placer end)
	eq(owner_of(outs.pos), "claimer", "B a taken-over chest stays the claim owner's")
	eq(act("open", outs.pos, outsider), false, "B ...its former owner stays refused")
	eq(act("open", outs.pos, claimer), true, "B ...its new owner opens it")
	-- The upgrade keeps the new owner.
	claimer:get_inventory():set_stack("main", 1, ItemStack("grug_materials:steel_bar 8"))
	eq(C.upgrade(outs.pos, claimer, 2), true, "B the claim owner upgrades the chest")
	eq(owner_of(outs.pos), "claimer", "B ...its owner stays")
end

------------------------------------------------------------------------------
-- O. Outside any claim: as before.
------------------------------------------------------------------------------
do
	local solo, passer = new_player("solo"), new_player("passer")
	local chest = {placer = "solo", pos = place_locked(solo, {x = 5000, y = 0, z = 5000})}
	check(M.claim_at(chest.pos) == nil, "O no claim there")
	sweep("O", {solo, passer}, {chest}, function(actor, placer) return actor == placer end)
	eq(meta_at(chest.pos):get_string("infotext"), "Locked Chest (owned by solo)", "O the hover text")
end

if failures > 0 then
	print(("R911 CHEST PORTABLE FAIL %d of %d checks"):format(failures, checks))
	error("R911 CHEST portable fixture failed")
end
print(("R911 CHEST PORTABLE PASS checks=%d"):format(checks))
