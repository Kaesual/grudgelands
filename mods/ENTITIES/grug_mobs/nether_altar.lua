-- The Tithe Altar's arena (Round 91 lane ALTAR; the boss design
-- r91/boss/yokehorn-encounter.md sections 1.1, 1.5, 3 and 5.3, round91-plan.md section 4
-- ALTAR, rulings 2.3 and 2.6): the summoning and the encounter's boundary. The boss and
-- his adds are the boss lane's; this file knows no boss, only the hooks one registers.
--
-- ONE ALTAR, ONE STATE. The layout's altar (grug_mapgen.nether.altar: the long hall's
-- plateau, path, shelves, landing, beach and LAVA's box; the node grug_nether:tithe_altar
-- at its `node`) has one state: idle -> summoning -> fight -> clearing -> idle.
--   * the offering: a right-click on the altar with A.PRICE branded coins in hand, only
--     while idle. Every test that can refuse comes first; then, in the same callback, the
--     coins are taken from that stack, the state changes and the open offering is written
--     (OPEN_KEY), so two offerings in one server step take one price: the second hears
--     "The altar is still warm." and keeps its coins. The offering opens a demonic lava
--     session over the arena's box (grug_nether.demonic_lava, a height grid read once),
--     removes every torch in the box through the torch rule (grug_nether.remove_torch: a
--     torch cell stays dry, docs/technical/nether-demonic-lava.md) and schedules the path
--     and its shelves to turn to lava at the closure, "until drained";
--   * the WARNING seconds: lines to the hall, embers along the path; anyone may leave or
--     come;
--   * the closure: the roster is taken (every living player on the plateau, its shelves
--     and landing, of either faction, standing or in the air over it); a player on or over
--     the path is moved to the beach. The fight begins only when LAVA's report shows the
--     path written whole and the roster holds someone; otherwise the summoning is
--     cancelled: the lava drains at once, the coins go back to the offerer, a line says
--     why;
--   * the fight: the boss's `summon` hook. Once a second the roster is looked at: a
--     roster player who died stays on it (credited at a kill), one who logged out or left
--     the arena alive (Return Home, any teleport) leaves it; when no roster player is
--     alive in the arena, the attempt is a wipe. Any other living player in the arena
--     (one who joined there, one who waded the lava) is moved to the beach;
--   * the end (A.finish): the boss's `clear` hook, the ledger reset, the plateau's lava
--     now and the path's PATH_DRAIN seconds later; a kill and a wipe spend the coins
--     (ruling 2.3.1), a cancel and a boss lost without a death give them back; clearing
--     until the last cell is gone, then idle.
--
-- THE BOUNDARY besides the closure:
--   * a joiner on the plateau or the path while a fight runs is moved to the beach in the
--     join callback, before the first server step (grug_core.cancel_dash, then set_pos);
--   * while the altar is not idle, no creature of the Nether's cast targets or enters the
--     plateau, path or shelves: grug_mobs.nether_reaches (the cast's reach, which its
--     target veto, punch rule and leash ask, nether_places.lua) answers false for a player
--     there and for a creature standing there;
--   * while the altar is not idle, no torch is placed in the arena's box (a hint says why);
--   * the encounter's own creatures target only roster players in the arena, and a hit on
--     them from anyone else does nothing ("Out of its reach"): A.guard.
--
-- SAVED STATE (grug_mobs' mod storage; upgrade contract sections 6.2 and 6.4):
--   yokehorn_open              {offerer, price, time} from the offering to the attempt's
--                              end. A start that finds it (a crash or a restart in any
--                              state) turns it into a refund; the Nether reset's clear does
--                              the same first. The map reset keeps it for that start
--                              (map_reset.lua).
--   yokehorn_refund:<player>   branded coins owed, given at that player's next join (what
--                              does not fit stays owed). Coins are not Nether-bound: both
--                              resets keep it. A character's deletion clears it
--                              (grug_mobs.forget_character, grug_core.character_delete).
-- Not saved: the state, the roster, the session's lava (its sweep), the boss.
--
-- THE BOSS LANE'S API (A = grug_mobs.nether_altar):
--   A.register_boss({summon = fn(A) -> true | false, clear = fn(A, why)})
--       Once. `summon` at the closure starts the fight (the column, the rise; false:
--       cancelled, coins back); `clear` at the attempt's end takes back whatever the boss
--       left (the boss, the adds, statuses, his own lava through A.session()); why =
--       "kill", "wipe", "cancel" or "gone"; called for every summon that was called (one
--       that answered false too), never before one. The coins are settled before it runs.
--   A.state() -> "idle" | "summoning" | "fight" | "clearing"
--   A.hall() -> the layout's altar table (read-only) or nil; A.session() -> the open LAVA
--       session (fight, clearing) or nil
--   A.roster() -> {name -> "in" | "dead"}; A.players() -> the roster players alive in the
--       arena (the kit's `players`); A.targetable(player) -> bool
--   A.register_on_roster(fn(name, why)): a roster player died ("dead") or left the fight
--       ("left" logout, "teleport", "moved" any other way out of the arena)
--   A.attempt() -> the attempt's number, raised at every closure (adds and timers compare)
--   A.guard(entity_name): the target veto and the punch rule on a registered entity; it
--       wraps the prototype's on_punch, so a per-instance on_punch must call through
--   A.boss_died(self) -> bool: settles by roster (the ledger `A.BOSS_ID`, the reward
--       kind "nether", the 24-hour lockout; bosses.lua) and ends the attempt as "kill"
--   A.finish(why) -> bool: ends the attempt ("wipe", "gone", "cancel"); the arena calls
--       it itself for a wipe
--   A.line(text): a warning line to the hall's players; A.hall_players()
--   A.on_plateau(pos), A.on_path(pos), A.inside(pos), A.inside_r(): the geometry
--
-- Cost: nothing while idle but one comparison a server step; a running attempt looks at
-- the players in the hall every CHECK seconds.
local A = {}
grug_mobs.nether_altar = A

A.NODE = "grug_nether:tithe_altar"
A.COIN = grug_mobs.nether_cast.COIN
A.PRICE = 40           -- branded coins a summoning (ruling 2.3.1)
A.WARNING = 6          -- seconds from the offering to the closure
A.CLOSE_WAIT = 2       -- seconds the path's lava may take after the closure to come whole
A.PATH_DRAIN = 10      -- the path's lava outlives the plateau's by this at an attempt's end
A.CHECK = 1            -- seconds between two looks at the roster
A.STEP = 0.2           -- the arena's step while not idle
A.BOSS_ID = "nether:yokehorn"
A.OPEN_KEY = "yokehorn_open"
A.REFUND_KEY = "yokehorn_refund:"
-- The space of the fight round the plateau: the whole lake a player can wade, the bound of
-- the pool's natural outline the generator publishes (the altar data's `pool_hi`,
-- N.HALL.POOL_HI: the outline runs 23.5 .. 29 from the centre since Round 91.1, 20.5 .. 26
-- before) and this margin (a body in the outermost cell stands up to 0.5 past its centre), rows below
-- the rim and over it (the column's top, a jump).
A.INSIDE_MARGIN = 2
A.INSIDE_DOWN, A.INSIDE_UP = 6, 14
-- The hall for the lines: along the axis from behind the beach's return point to the
-- lake's far side, across the corridor (its walls 9 .. 13 from the axis) and the beach; the
-- whole lake round the plateau (the arena's radius); rows.
A.HALL_BACK, A.HALL_WIDE, A.HALL_ROWS = 14, 24, 20

local storage = grug_mobs.storage
local L = grug_nether.demonic_lava
local floor, sqrt = math.floor, math.sqrt

local function now() return L.now() end
-- The height grid of the arena's box (LAVA's VoxelManip read); a fixture replaces it.
A.read_heights = function(minp, maxp) return L.read_heights(minp, maxp) end

-- ---- the geometry ------------------------------------------------------------------

local function col(x, z) return floor(x + 0.5) .. "," .. floor(z + 0.5) end

local geo -- false: no hall in this layout
-- The hall's cells by column: `stand` (plateau, its shelves, the landing: the roster's
-- ground) and `path` (the path and its shelves), each the feet row of the column.
local function geometry()
	if geo ~= nil then return geo or nil end
	local nether = rawget(_G, "grug_mapgen") and grug_mapgen.nether
	local d = nether and nether.altar
	if type(d) ~= "table" or not d.centre then
		geo = false
		return nil
	end
	assert(type(d.pool_hi) == "number", "the altar's data has no pool_hi")
	local g = {d = d, stand = {}, path = {}, path_list = {}, box = d.box,
		inside_r = d.pool_hi + A.INSIDE_MARGIN}
	local function add(set, c) set[col(c.x, c.z)] = c.y end
	for _, c in ipairs(d.plateau) do add(g.stand, c) end
	for _, c in ipairs(d.landing or {}) do add(g.stand, c) end
	-- the altar's own column: its table top is one jump over the rim, so a player standing
	-- on it stands in the arena like any other (the cell over the node; Round 91 whole-round
	-- review M1)
	if d.node then add(g.stand, {x = d.node.x, y = d.node.y + 1, z = d.node.z}) end
	for _, c in ipairs(d.path) do add(g.path, c) end
	for _, sh in ipairs(d.shelves or {}) do
		for _, c in ipairs(sh.cells) do add(sh.kind == "path" and g.path or g.stand, c) end
	end
	for key in pairs(g.path) do g.path_list[#g.path_list + 1] = key end
	table.sort(g.path_list)
	local ax, az = d.axis.x, d.axis.z
	g.ax, g.az = ax, az
	-- the beach's u (its return point), the path's ends
	local function u_of(p) return (p.x - d.centre.x) * ax + (p.z - d.centre.z) * az end
	g.beach_u = u_of(d.beach)
	g.path_from, g.path_to = math.huge, -math.huge
	for _, c in ipairs(d.path) do
		local u = u_of(c)
		if u < g.path_from then g.path_from = u end
		if u > g.path_to then g.path_to = u end
	end
	geo = g
	return g
end
-- A fixture builds the hall anew.
function A.reset_geometry() geo = nil end

function A.hall()
	local g = geometry()
	return g and g.d or nil
end

-- Whether pos (a body's feet, a float position) stands on or over a column of `set`.
local function over(set, pos)
	local y = set[col(pos.x, pos.z)]
	if not y then return false end
	local dy = pos.y - y
	return dy >= -1.5 and dy <= A.INSIDE_UP
end

function A.on_plateau(pos)
	local g = pos and geometry()
	return g ~= nil and over(g.stand, pos)
end

function A.on_path(pos)
	local g = pos and geometry()
	return g ~= nil and over(g.path, pos)
end

-- The fight's space: round the plateau within the lake's outline, or on or over the path.
function A.inside(pos)
	local g = pos and geometry()
	if not g then return false end
	local c = g.d.centre
	local dy = pos.y - c.y
	if dy < -A.INSIDE_DOWN or dy > A.INSIDE_UP then return false end
	local dx, dz = pos.x - c.x, pos.z - c.z
	if dx * dx + dz * dz <= g.inside_r * g.inside_r then return true end
	return over(g.path, pos)
end

-- The arena's radius round the plateau's centre (pool_hi and the margin), or nil.
function A.inside_r()
	local g = geometry()
	return g and g.inside_r or nil
end

local function in_box(pos)
	local g = geometry()
	if not (g and pos) then return false end
	local a, b = g.box.min, g.box.max
	local x, y, z = floor(pos.x + 0.5), floor(pos.y + 0.5), floor(pos.z + 0.5)
	return x >= a.x and x <= b.x and y >= a.y and y <= b.y and z >= a.z and z <= b.z
end
A.in_box = in_box

-- The players of the hall, for the lines.
function A.hall_players()
	local g = geometry()
	local out = {}
	if not g then return out end
	local c, r = g.d.centre, g.inside_r
	for _, player in ipairs(core.get_connected_players()) do
		local p = player:get_pos()
		if p and math.abs(p.y - c.y) <= A.HALL_ROWS then
			local dx, dz = p.x - c.x, p.z - c.z
			local u, v = dx * g.ax + dz * g.az, dz * g.ax - dx * g.az
			if (u >= g.beach_u - A.HALL_BACK and u <= r and math.abs(v) <= A.HALL_WIDE) or
					dx * dx + dz * dz <= r * r then
				out[#out + 1] = player
			end
		end
	end
	return out
end

function A.line(text)
	return grug_core.warning_line(A.hall_players(), text)
end

-- ---- the state ---------------------------------------------------------------------

-- state, t0 (the offering on L.now()), offerer, session, report (the path's), expected
-- (the path's cells), roster {name -> "in" | "dead"}, closed (the roster was taken),
-- summoned (the boss's summon was called), started (it answered: the fight runs)
local S = {state = "idle", roster = {}}
local hooks
-- The attempt's number: raised at every closure, so an add or a timer of an earlier
-- attempt can tell it is stale (compare with A.attempt()).
local attempt = 0

function A.state() return S.state end
function A.roster() return S.roster end
function A.attempt() return attempt end

-- fn(name, why) when a roster player leaves the fight or dies, why: "dead" (died),
-- "left" (logged out), "teleport" (a teleport took it out of the arena alive), "moved"
-- (found alive outside the arena by the once-a-second look: any other way out). After
-- "dead" the name stays on the roster (credited at a kill); after the others it is gone.
local roster_callbacks = {}
function A.register_on_roster(fn)
	roster_callbacks[#roster_callbacks + 1] = fn
end
local function roster_change(name, why)
	if why == "dead" then S.roster[name] = "dead" else S.roster[name] = nil end
	for _, fn in ipairs(roster_callbacks) do fn(name, why) end
end
function A.session()
	if S.state == "fight" or S.state == "clearing" then return S.session end
	return nil
end

function A.register_boss(def)
	assert(type(def) == "table" and type(def.summon) == "function", "a boss needs summon")
	assert(hooks == nil, "the altar has its boss already")
	hooks = def
end
-- A fixture registers its stand-in anew.
function A.forget_boss() hooks = nil end

local function alive(player) return player ~= nil and player:get_hp() > 0 end

function A.players()
	local out = {}
	if S.state ~= "fight" then return out end
	for name, st in pairs(S.roster) do
		local player = st == "in" and core.get_player_by_name(name) or nil
		if alive(player) and A.inside(player:get_pos()) then out[#out + 1] = player end
	end
	table.sort(out, function(a, b) return a:get_player_name() < b:get_player_name() end)
	return out
end

function A.targetable(player)
	if S.state ~= "fight" or not alive(player) then return false end
	return S.roster[player:get_player_name()] == "in" and A.inside(player:get_pos())
end

-- ---- refunds -----------------------------------------------------------------------

-- Branded coins owed to `name`, added to what it is owed already.
local function owe(name, count)
	if type(name) ~= "string" or name == "" or (tonumber(count) or 0) <= 0 then return end
	local key = A.REFUND_KEY .. name
	storage:set_int(key, storage:get_int(key) + floor(count))
end
A.owe = owe

-- What `player` is owed goes into its inventory now; what does not fit stays owed.
function A.deliver(player)
	local name = player:get_player_name()
	local key = A.REFUND_KEY .. name
	local owed = storage:get_int(key)
	if owed <= 0 then return 0 end
	local max = ItemStack(A.COIN):get_stack_max()
	local given = 0
	while owed > 0 do
		local n = math.min(owed, max)
		local leftover = grug_inventory.give(player, ItemStack(A.COIN .. " " .. n))
		local taken = n - leftover:get_count()
		given, owed = given + taken, owed - taken
		if taken < n then break end
	end
	storage:set_string(key, owed > 0 and tostring(owed) or "")
	if given > 0 then grug_core.feed_item(player, ItemStack(A.COIN), given) end
	if owed > 0 then
		grug_core.feed(player, "notice", "The altar still owes you " .. owed ..
			" branded coins: free inventory space, then rejoin.", "altar_refund")
	end
	return given
end

-- The open offering becomes a refund to its offerer (a start, the Nether reset, a cancel).
local function refund_open()
	local rec = core.deserialize(storage:get_string(A.OPEN_KEY) or "")
	if type(rec) == "table" then owe(rec.offerer, rec.price) end
	storage:set_string(A.OPEN_KEY, "")
	return type(rec) == "table" and rec or nil
end
A.refund_open = refund_open

-- The deletion of a character (grug_core.character_delete, the module guide's rule for a
-- store keyed by a character): what the altar owes it goes, and an open offering it made
-- keeps no offerer, so no refund is ever made out to a later character of the name.
-- Idempotent, works offline. grug_mobs' one store keyed by a character: its other
-- records are keyed by places, actors and bosses (map_reset.lua, nether_places.lua).
function grug_mobs.forget_character(name)
	storage:set_string(A.REFUND_KEY .. name, "")
	local rec = core.deserialize(storage:get_string(A.OPEN_KEY))
	if type(rec) == "table" and rec.offerer == name then
		rec.offerer = ""
		storage:set_string(A.OPEN_KEY, core.serialize(rec))
	end
	if S.offerer == name then S.offerer = nil end
end

-- The Nether reset's world part (refund first, then the record goes), and every start: a
-- fight never outlives the server.
grug_core.nether_reset.clear("grug_mobs yokehorn_open", refund_open)
refund_open()

-- ---- effects -----------------------------------------------------------------------

-- Embers along the path's two edges during the warning, twice a second, a mote every
-- EMBER_SPACING nodes (34 / 3 = 12 a line: about 50 alive, about 290 over the warning).
local EMBER_SPACING = 3
grug_core.particles.register("nether_altar_embers", function(frame)
	local n = 2
	if frame.from and frame.to then
		n = math.max(2, math.min(16, math.ceil(vector.distance(frame.from, frame.to) / EMBER_SPACING) + 1))
	end
	return {{kind = "single", n = n, color = "#ff6a1a", mote = true, blend = "add", glow = 12,
		shape = {"line", "frame"}, vel = {{0, 0.4, 0}, {0, 1, 0}}, exp = {0.8, 1.2},
		size = {2, 3}}}
end, {from = {x = 0, y = 0, z = 0}, to = {x = 0, y = 0, z = 34}})
-- The altar's slot glows while it takes the coins (about 30 over the warning).
grug_core.particles.register("nether_altar_glow", {{kind = "spawner", n = 3, time = 1,
	color = "#ffa040", mote = true, blend = "add", glow = 14,
	shape = {"box", {-0.2, 0.35, -0.2}, {0.2, 0.45, 0.2}}, vel = {{-0.1, 0.3, -0.1},
	{0.1, 0.7, 0.1}}, exp = {0.6, 1}, size = {1.5, 2.5}}})

local function embers(g)
	local d, c = g.d, g.d.centre
	local y = c.y - 0.4
	for _, v in ipairs({-1.5, 1.5}) do
		local function at(u)
			return {x = c.x + u * g.ax - v * g.az, y = y, z = c.z + u * g.az + v * g.ax}
		end
		grug_core.particles.play("nether_altar_embers", {from = at(g.path_from), to = at(g.path_to)})
	end
	grug_core.particles.play("nether_altar_glow", {caster = d.node})
end

-- ---- moving a player out ----------------------------------------------------------

-- To the beach's return point: a dash ends first (an attached player ignores set_pos).
local function to_beach(player)
	local g = geometry()
	if not g then return end
	if grug_core.cancel_dash then grug_core.cancel_dash(player) end
	local b = g.d.beach
	player:set_pos({x = b.x, y = b.y - 0.45, z = b.z})
end
A.to_beach = to_beach

-- ---- the attempt -------------------------------------------------------------------

local function flash(player, text) grug_core.flash(player, text) end

local function reset_attempt()
	S.state, S.roster, S.closed, S.started, S.summoned = "idle", {}, false, false, false
	S.t0, S.offerer, S.session, S.report, S.expected, S.last_check = nil, nil, nil, nil, nil, nil
	S.burn_said, S.next_ember, S.ending = nil, nil, nil
end

-- Gives the open offering back to its offerer, now when online.
local function give_back()
	local rec = refund_open()
	local player = rec and core.get_player_by_name(rec.offerer)
	if player then A.deliver(player) end
end

-- Ends the attempt: "kill" and "wipe" spend the coins, "cancel" and "gone" give them back.
-- Once: a boss hook that removes the boss re-enters here from his on_deactivate ("gone")
-- while the state is still "fight"; the ending flag answers that call false (Round 91
-- BOSS, from ALTAR's delta review).
function A.finish(why)
	if S.ending or (S.state ~= "summoning" and S.state ~= "fight") then return false end
	S.ending = true
	-- The coins first (spent, or back to the offerer), so a boss hook that fails below can
	-- neither refund a kill already paid nor leave a record for a cancel.
	if why == "kill" or why == "wipe" then
		storage:set_string(A.OPEN_KEY, "")
	else
		give_back()
	end
	-- Every summon that was called is cleared: one that answered false may have spawned.
	if S.summoned and hooks and hooks.clear then hooks.clear(A, why) end
	if why ~= "kill" then grug_mobs.boss_attempt_reset(A.BOSS_ID) end
	local s, t = S.session, now()
	if s then
		if S.started then
			-- the plateau's lava now, the path's (the way back) PATH_DRAIN later
			local g = geometry()
			L.drain(s, t, function(r) return not g.path[r.x .. "," .. r.z] end)
			L.close(s, t + A.PATH_DRAIN)
		else
			L.close(s, t)
		end
	end
	S.state, S.roster, S.ending = "clearing", {}, nil
	core.log("action", ("[grug_mobs] the Tithe Altar's attempt ends: %s"):format(why))
	return true
end

local REFUSE_WARM = "The altar is still warm."
local REFUSE_PRICE = "The altar asks for " .. A.PRICE .. " branded coins in one stack."

-- The right-click (the node's on_rightclick): returns the wielded stack.
function A.offer(pos, node, clicker, itemstack)
	if not (clicker and clicker.is_player and clicker:is_player()) then return itemstack end
	local g = geometry()
	if not g or not hooks then
		flash(clicker, "The altar is cold.")
		return itemstack
	end
	if S.state ~= "idle" then
		flash(clicker, REFUSE_WARM)
		return itemstack
	end
	if not itemstack or itemstack:get_name() ~= A.COIN or itemstack:get_count() < A.PRICE then
		flash(clicker, REFUSE_PRICE)
		return itemstack
	end
	local heights = A.read_heights(g.box.min, g.box.max)
	local s = L.open({minp = g.box.min, maxp = g.box.max, heights = heights})
	if not s then
		flash(clicker, REFUSE_WARM)
		return itemstack
	end
	-- From here on nothing refuses: the price, the state and the record in this callback.
	local name = clicker:get_player_name()
	local t = now()
	S.state, S.t0, S.offerer, S.session = "summoning", t, name, s
	S.roster, S.closed, S.started, S.summoned = {}, false, false, false
	-- Every torch in the box goes (a torch cell stays dry), by the torch rule's own removal.
	local found = core.find_nodes_in_area(g.box.min, g.box.max, {"group:torch"}) or {}
	for _, p in ipairs(found) do grug_nether.remove_torch(p) end
	-- The path and its shelves turn to lava at the closure, until drained.
	local cells = {}
	for _, key in ipairs(g.path_list) do
		local x, z = key:match("^(-?%d+),(-?%d+)$")
		local feet = L.feet(s, tonumber(x), tonumber(z))
		if feet then cells[#cells + 1] = feet end
	end
	S.expected = #g.path_list
	local _, report = L.fill(s, cells, t + A.WARNING, math.huge)
	S.report = report
	S.next_ember = t
	A.line("The altar takes the coins. The lake answers.")
	core.log("action", ("[grug_mobs] %s offers %d branded coins at the Tithe Altar; %d torches " ..
		"removed, %d of %d path cells scheduled"):format(name, A.PRICE, #found, #cells, S.expected))
	-- Last: the record, then the coins leave with the returned stack. An error before here
	-- takes no coins and leaves no record.
	storage:set_string(A.OPEN_KEY, core.serialize({offerer = name, price = A.PRICE,
		time = os.time()}))
	itemstack:take_item(A.PRICE)
	return itemstack
end

-- The closure's second half: the fight, or a cancel and why.
local function close_or_cancel()
	local report = S.report
	local whole = report.taken == S.expected and report.written + report.joined == report.taken
	local why
	if not next(S.roster) then
		why = "Nobody stands on the plateau: the altar returns the coins."
	elseif not whole then
		why = "The lava does not close the path: the altar returns the coins."
	end
	if not why then
		grug_mobs.boss_attempt_reset(A.BOSS_ID)
		S.state, S.started, S.summoned = "fight", true, true
		if hooks.summon(A) == false then
			S.started = false
			why = "The lake does not answer: the altar returns the coins."
		end
	end
	if why then
		A.line(why)
		A.finish("cancel")
		core.log("action", ("[grug_mobs] the summoning is cancelled: %s (path %d written, %d " ..
			"joined, %d skipped of %d)"):format(why, report.written, report.joined,
			#report.skipped, S.expected))
		return
	end
	A.line("The way back is lava now.")
end

-- The roster at the closure: every living player on the plateau; one on the path goes.
local function take_roster()
	for _, player in ipairs(core.get_connected_players()) do
		local p = player:get_pos()
		if alive(player) and p then
			if A.on_plateau(p) then
				S.roster[player:get_player_name()] = "in"
			elseif A.on_path(p) then
				to_beach(player)
			end
		end
	end
	S.closed = true
	attempt = attempt + 1
end

-- Once a CHECK: the roster, outsiders in the arena, the wipe.
local function check_fight()
	local any = false
	local changes = {}
	for name, st in pairs(S.roster) do
		local player = core.get_player_by_name(name)
		if not player then
			changes[#changes + 1] = {name, "left"}
		elseif st == "in" then
			if not alive(player) then
				changes[#changes + 1] = {name, "dead"}
			elseif not A.inside(player:get_pos()) then
				changes[#changes + 1] = {name, "moved"}
			else
				any = true
			end
		end
	end
	table.sort(changes, function(a, b) return a[1] < b[1] end)
	for _, c in ipairs(changes) do roster_change(c[1], c[2]) end
	for _, player in ipairs(core.get_connected_players()) do
		local name = player:get_player_name()
		if not S.roster[name] and alive(player) and A.inside(player:get_pos()) then
			to_beach(player)
		end
	end
	if not any then A.finish("wipe") end
end

local clock = 0
function A.step(dtime)
	if S.state == "idle" then return end
	clock = clock + dtime
	if clock < A.STEP then return end
	clock = 0
	local t = now()
	if S.state == "summoning" then
		if t < S.t0 + A.WARNING then
			if t >= S.next_ember then
				local g = geometry()
				if g then embers(g) end
				S.next_ember = S.next_ember + 0.5
			end
			if not S.burn_said and t >= S.t0 + A.WARNING / 3 then
				S.burn_said = true
				A.line("The path begins to burn.")
			end
			return
		end
		if not S.closed then take_roster() end
		local r = S.report
		if r.written + r.joined + #r.skipped >= r.taken or t >= S.t0 + A.WARNING + A.CLOSE_WAIT then
			S.burn_said = nil
			close_or_cancel()
			S.last_check = t
		end
	elseif S.state == "fight" then
		if t >= (S.last_check or 0) + A.CHECK then
			S.last_check = t
			check_fight()
		end
	elseif S.state == "clearing" then
		local live, pending = L.count(S.session)
		if S.session.closed and live == 0 and pending == 0 then
			reset_attempt()
			core.log("action", "[grug_mobs] the Tithe Altar is idle")
		end
	end
end
core.register_globalstep(function(dtime) A.step(dtime) end)

-- The boss's death: the settle by roster, then the attempt's end.
function A.boss_died(self)
	if S.state ~= "fight" then return false end
	local names = {}
	for name in pairs(S.roster) do names[#names + 1] = name end
	table.sort(names)
	grug_mobs.boss_settle(A.BOSS_ID, self, nil, nil, names)
	return A.finish("kill")
end

-- ---- the players' events -----------------------------------------------------------

core.register_on_joinplayer(function(player)
	A.deliver(player)
	if S.state == "fight" and A.inside(player:get_pos()) then to_beach(player) end
end)

core.register_on_leaveplayer(function(player)
	local name = player:get_player_name()
	if S.roster[name] then roster_change(name, "left") end
end)

core.register_on_dieplayer(function(player)
	local name = player:get_player_name()
	if S.roster[name] == "in" then roster_change(name, "dead") end
end)

-- A teleport that takes a roster player out of the arena takes it off the roster at once
-- (grug_home's every teleport: Return Home, the waystones).
core.register_on_mods_loaded(function()
	local home = rawget(_G, "grug_home")
	if home and home.register_on_teleport then
		home.register_on_teleport(function(player)
			local name = player:get_player_name()
			if S.roster[name] == "in" and not A.inside(player:get_pos()) then
				roster_change(name, "teleport")
			end
		end)
	end
end)

-- ---- the arena's calm, its torches, the encounter's own creatures -----------------

-- The cast's reach (nether_mobs.lua; its target veto, punch rule and leash ask it): while
-- the altar is not idle, nobody on the plateau, path or shelves is reached, and a creature
-- standing there reaches nobody (its leash takes it home).
local function closed_to_creatures(pos)
	return pos ~= nil and (A.on_plateau(pos) or A.on_path(pos))
end
local reaches = grug_mobs.nether_reaches
function grug_mobs.nether_reaches(self, pp)
	if S.state ~= "idle" and (closed_to_creatures(pp) or
			closed_to_creatures(self.object and self.object:get_pos())) then
		return false
	end
	return reaches(self, pp)
end

-- No torch into the arena's box while the altar is not idle (a torch cell stays dry).
local TORCH_REFUSED = "The altar's heat snuffs the torch."
local item_place_node = core.item_place_node
function core.item_place_node(itemstack, placer, pointed_thing, ...)
	if S.state ~= "idle" and pointed_thing and pointed_thing.type == "node" and itemstack and
			core.get_item_group(itemstack:get_name(), "torch") > 0 and
			(in_box(pointed_thing.above) or in_box(pointed_thing.under)) then
		if placer and placer.is_player and placer:is_player() then
			grug_core.feed(placer, "combat", TORCH_REFUSED, "placement")
		end
		return itemstack, nil
	end
	return item_place_node(itemstack, placer, pointed_thing, ...)
end
A.TORCH_REFUSED = TORCH_REFUSED

-- The hint to a player whose hit on the encounter does nothing, at most once in HINT_US.
local HINT_US = 3000000
local OUT_OF_REACH = "Out of its reach"
local hinted = {}
core.register_on_leaveplayer(function(player) hinted[player:get_player_name()] = nil end)

-- The encounter's own creature `name` (registered): it targets only A.targetable players,
-- and a player's hit from anyone else does nothing.
function A.guard(name)
	local prototype = assert(core.registered_entities[name], name)
	prototype._grug_target_veto = function(_, player) return not A.targetable(player) end
	local resolve = prototype.on_punch
	prototype.on_punch = function(self, hitter, ...)
		if hitter and core.is_player(hitter) and not A.targetable(hitter) then
			local who, t = hitter:get_player_name(), core.get_us_time()
			if not hinted[who] or t - hinted[who] >= HINT_US then
				hinted[who] = t
				grug_core.flash(hitter, OUT_OF_REACH)
			end
			return true
		end
		return resolve(self, hitter, ...)
	end
end

-- The altar's right-click.
if core.registered_nodes[A.NODE] then
	core.override_item(A.NODE, {on_rightclick = function(pos, node, clicker, itemstack)
		return A.offer(pos, node, clicker, itemstack)
	end})
end
