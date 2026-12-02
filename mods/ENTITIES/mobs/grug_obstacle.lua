-- GRUG PATCH: the bounded A* budget, the negative path cache and the
-- collision-box cache shared by the real attack path (mobs/grug_nav.lua,
-- combat_stats.md section 4) and its pure-Lua regression tests.

local obstacle = {
	-- Round 30 P2 (perf review 2026-10 #4): A* time per server step, in
	-- microseconds, instead of a fixed number of searches. A no-path search
	-- cost 2-3 ms at Round 30's padding of 24, a found path 14-211 us.
	path_budget_us = 3000,
	-- Negative path cache: after a no-path result the mob waits before it
	-- searches the same pair of nodes again (seconds, per consecutive
	-- failure, the last one repeated, capped).
	no_path_waits = {1, 2, 4, 8},
	no_path_wait_cap = 10,
}

-- Microseconds spent on A* in the current server step, and the running
-- estimate of one search (used to grant queued requests at step start).
local path_spent_us = 0
local path_granted_us = 0
local path_cost_estimate_us = 1000
local path_queue = {}
local path_queue_head = 1
local path_entries = setmetatable({}, {__mode = "k"})
local path_generation = 0
-- Server steps since load (begin_server_step), the clock of attack_sight.
local server_step = 0

local function copy_pos(pos)
	if not pos then return end
	return {x = pos.x, y = pos.y, z = pos.z}
end

function obstacle.copy_pos(pos)
	return copy_pos(pos)
end

--
-- Collision boxes without get_properties() (Round 30 P2, perf review 2026-10
-- #6): every get_properties() call builds the whole property table (about
-- 2.8 KB of garbage). A mobs_redo mob carries its live box in `_grug_cbox`
-- (api.lua writes it wherever it sets the collisionbox); a player's box is
-- read once per server step.
--
local player_boxes = {}
local player_boxes_used = false

function obstacle.mob_cbox(self)
	return self._grug_cbox or self.object:get_properties().collisionbox
end

function obstacle.object_cbox(object)
	local ent = object:get_luaentity()
	local box = ent and ent._grug_cbox
	if box then return box end
	if object:is_player() then
		box = player_boxes[object]
		if not box then
			box = object:get_properties().collisionbox
			player_boxes[object] = box
			player_boxes_used = true
		end
		return box
	end
	return object:get_properties().collisionbox
end

-- GRUG PATCH (Round 42 NV1, ruling 20): the physics box of a mob taller than
-- two nodes is cut to just under two, so it walks through a 2-high doorway;
-- its look and its selection box stay (the head clips through a lintel).
-- Fliers keep their box. `box` itself is never changed: the full box stays
-- the saved base (base_colbox) a later rescale starts from.
obstacle.PHYSICS_HEIGHT = 1.95

function obstacle.physics_box(box, self)
	if not box or box[5] - box[2] <= 2 or (self and (self.fly or self.keep_flying)) then
		return box
	end
	return {box[1], box[2], box[3], box[4], box[2] + obstacle.PHYSICS_HEIGHT, box[6]}
end

function obstacle.path_request_current(temp, generation)
	local entry = path_entries[temp]
	return entry ~= nil and entry.active == true
		and entry.generation == generation
end

function obstacle.cancel_path_request(temp)
	local entry = path_entries[temp]
	if not entry then return end
	path_entries[temp] = nil
	entry.active = false
	entry.temp = nil
end

local function discard_invalid_queue_head()
	while path_queue_head <= #path_queue do
		local entry = path_queue[path_queue_head]
		local temp = entry and entry.temp
		if temp and entry.status == "queued"
		and obstacle.path_request_current(temp, entry.generation) then
			return
		end
		if entry then entry.temp = nil end
		path_queue[path_queue_head] = false
		path_queue_head = path_queue_head + 1
	end
	path_queue = {}
	path_queue_head = 1
end

local function new_path_request(temp)
	path_generation = path_generation + 1
	local entry = {
		active = true,
		generation = path_generation,
		status = "queued",
		temp = temp,
	}
	path_entries[temp] = entry
	return entry
end

function obstacle.begin_server_step()
	server_step = server_step + 1
	if player_boxes_used then
		for object in pairs(player_boxes) do player_boxes[object] = nil end
		player_boxes_used = false
	end
	-- A grant belongs to one server step. If its mob stopped requesting before
	-- claiming it, invalidate the grant without retaining the mob's temp table.
	for temp, entry in pairs(path_entries) do
		if entry.status == "granted" then
			obstacle.cancel_path_request(temp)
		end
	end

	-- Queued requests are granted against the estimated cost of a search;
	-- what they really spend is added as they run (note_path_cost).
	path_spent_us = 0
	path_granted_us = 0
	discard_invalid_queue_head()
	while path_granted_us < obstacle.path_budget_us
	and path_queue_head <= #path_queue do
		local entry = path_queue[path_queue_head]
		path_queue[path_queue_head] = false
		path_queue_head = path_queue_head + 1
		local temp = entry.temp
		if temp and entry.status == "queued"
		and obstacle.path_request_current(temp, entry.generation) then
			entry.temp = nil
			entry.status = "granted"
			entry.grant_us = path_cost_estimate_us
			path_granted_us = path_granted_us + entry.grant_us
		end
		discard_invalid_queue_head()
	end
end

-- The measured duration of one A* search (microseconds) against this step's
-- budget, and into the running estimate the queue grants with.
function obstacle.note_path_cost(us)
	us = us > 0 and us or 0
	path_spent_us = path_spent_us + us
	path_cost_estimate_us = path_cost_estimate_us * 0.75 + us * 0.25
	if path_cost_estimate_us < 50 then path_cost_estimate_us = 50 end
end

function obstacle.claim_path_budget(temp)
	local entry = path_entries[temp]
	if entry then
		if entry.status ~= "granted"
		or not obstacle.path_request_current(temp, entry.generation) then
			return false, entry.generation
		end
		local generation = entry.generation
		-- The grant's reservation turns into the search's real cost.
		path_granted_us = path_granted_us - (entry.grant_us or 0)
		obstacle.cancel_path_request(temp)
		return true, generation
	end

	discard_invalid_queue_head()
	entry = new_path_request(temp)
	if path_queue_head > #path_queue
	and path_spent_us + path_granted_us < obstacle.path_budget_us then
		local generation = entry.generation
		obstacle.cancel_path_request(temp)
		return true, generation
	end

	path_queue[#path_queue + 1] = entry
	return false, entry.generation
end

--
-- Negative path cache (Round 30 P2, perf review 2026-10 #4).
--
-- A no-path search explores the whole search box, so repeating it for an
-- unreachable target (a closed house, a pillar, a boat) cost 2-3 ms every
-- couple of seconds, forever. `temp.grug_no_path` remembers the last failed
-- search: the target (an object or a key), the mob's and the target's node
-- and how many searches in a row failed while the target's node stayed the
-- same.
--   * The next search for the same two nodes waits 1, 2, 4, 8 s after the
--     1st, 2nd, 3rd, 4th failure (capped); a changed node of either side lifts
--     the wait, since that is a different search.
--   * A target that changes node starts the count again.
-- Giving a target up is the caller's: grug_nav counts its own failures
-- (Round 42; the gate's own give-up went in Round 42 CL).
-- Nodes are rounded positions; `now` is in seconds.
--

local function node_of(pos)
	return math.floor(pos.x + 0.5), math.floor(pos.y + 0.5),
		math.floor(pos.z + 0.5)
end

-- "search" or "wait" (back-off running).
function obstacle.no_path_gate(temp, now, target, mob_pos, target_pos)
	local state = temp.grug_no_path
	if not state then return "search" end
	local tx, ty, tz = node_of(target_pos)
	if state.target ~= target or state.tx ~= tx or state.ty ~= ty
	or state.tz ~= tz then
		temp.grug_no_path = nil
		return "search"
	end
	local mx, my, mz = node_of(mob_pos)
	if now < state.until_time and state.mx == mx and state.my == my
	and state.mz == mz then
		return "wait"
	end
	return "search"
end

-- Record a search result. `mob_pos`/`target_pos` are the search's ends.
function obstacle.note_search_result(temp, now, target, mob_pos, target_pos,
		has_path)
	if has_path then
		temp.grug_no_path = nil
		return
	end
	local tx, ty, tz = node_of(target_pos)
	local mx, my, mz = node_of(mob_pos)
	local state = temp.grug_no_path
	local fails = 1
	if state and state.target == target and state.tx == tx
	and state.ty == ty and state.tz == tz then
		fails = state.fails + 1
	end
	local waits = obstacle.no_path_waits
	local wait = waits[math.min(fails, #waits)]
	if wait > obstacle.no_path_wait_cap then wait = obstacle.no_path_wait_cap end
	temp.grug_no_path = {target = target, fails = fails,
		until_time = now + wait, mx = mx, my = my, mz = mz,
		tx = tx, ty = ty, tz = tz}
end

-- core.find_path refuses a walkable source or destination node
-- (src/pathfinder.cpp, "Destination is walkable"). A player standing on a
-- bottom slab, a lower stair step or snow dust stands inside a walkable
-- node: the search aims at the node above it (grug_nav moves the mob's own
-- start out of a walkable node). `source` and `dest` are rounded node
-- positions; `dest` may be lifted in place. False when an end is still
-- walkable: such a search cannot succeed and is not run; grug_nav counts it
-- as a failed search (Round 42, NV0 finding F7: never a silent loop).
function obstacle.fit_path_ends(source, dest, walkable)
	if walkable(dest) then
		dest.y = dest.y + 1
	end
	return not walkable(dest) and not walkable(source)
end

function obstacle.forget_no_path(temp)
	temp.grug_no_path = nil
end

--
-- GRUG PATCH (Round 78 BOSS, round78-plan.md ruling 6 and §3.1): a ground
-- mob measures melee edge to edge. The gap is the horizontal distance
-- between the two collision boxes (centres minus both radii, negative when
-- they overlap); a height difference of up to STEP_ALLOWANCE between the
-- feet costs nothing (a target one node up on a step or down in a hole is
-- still in melee), a larger one counts whole (a player three nodes up on a
-- tower is out of an ordinary mob's reach, as before). The reach keeps its old meaning against a
-- player-sized body: `reach` origin to origin minus the mob's REGISTERED
-- radius and BODY_RADIUS, so an ordinary mob reaches exactly as far as
-- before on level ground, while an elite's or a rare's grown body (the
-- tier scale, levels.lua) reaches as far past its own edge as the normal
-- body does: its hits still land at the stop gap. The contact run stops at
-- STOP_GAP (at most 60 % of the edge reach, so a short reach still keeps a
-- fleeing target in reach). Fliers keep upstream's 3D origin distance.
--
obstacle.BODY_RADIUS = 0.3 -- a player's radius: the body `reach` was set against
obstacle.STOP_GAP = 1 -- nodes edge to edge where the contact run stops
obstacle.STEP_ALLOWANCE = 1.1 -- nodes of height difference that cost nothing
-- (a step, with room for a box that reaches a little below its feet)

local function box_radius(box)
	return math.max(-box[1], box[4], -box[3], box[6])
end
obstacle.box_radius = box_radius

-- The edge distance (gap and the height beyond the step allowance) and the
-- horizontal gap of a mob at `pos` to `target` at `target_pos`.
function obstacle.edge_distance(self, pos, target_pos, target)
	local box = obstacle.mob_cbox(self)
	local tbox = obstacle.object_cbox(target)
	local dx, dz = target_pos.x - pos.x, target_pos.z - pos.z
	local gap = math.sqrt(dx * dx + dz * dz) - box_radius(box) - box_radius(tbox)
	local dy = math.abs(target_pos.y + tbox[2] - pos.y - box[2])
	local h = gap > 0 and gap or 0
	if dy > obstacle.STEP_ALLOWANCE then return math.sqrt(h * h + dy * dy), gap end
	return h, gap
end

-- The melee reach edge to edge (never below 0).
function obstacle.edge_reach(self)
	local props = self.initial_properties
	local base = props and props.collisionbox or obstacle.mob_cbox(self)
	local reach = (self.reach or 0) - box_radius(base) - obstacle.BODY_RADIUS
	return reach > 0 and reach or 0
end

-- One attack step's melee measures: the distance its reach is tested
-- against, the gap its contact run stops at, the reach and the stop gap.
-- A flier keeps upstream's origin distance and the 60 % contact run.
function obstacle.melee_measure(self, pos, target_pos, dist)
	if self.fly then
		local reach = self.reach or 0
		return dist, dist, reach, reach * 0.6
	end
	local edge, gap = obstacle.edge_distance(self, pos, target_pos, self.attack)
	local reach = obstacle.edge_reach(self)
	-- GRUG PATCH (Round 89.2 FLINT): a body whose front reaches past its square
	-- box (Flintback's snout) stops farther off: `_grug_stop_gap` on its
	-- prototype replaces the rule (its file shows the swings still land).
	return edge, gap, reach, self._grug_stop_gap or math.min(obstacle.STOP_GAP, reach * 0.6)
end

-- The contact run: on while the target is hidden or the gap is wider than
-- the stop gap.
function obstacle.should_close_contact(gap, stop, target_visible)
	return not target_visible or gap > stop
end

function obstacle.target_visible(self, mob_pos, target_pos, ground_melee)
	local mob_eye = copy_pos(mob_pos)
	local target_eye = copy_pos(target_pos)
	if not mob_eye or not target_eye then return false end

	if not ground_melee then
		mob_eye.y = mob_eye.y + 0.5
		target_eye.y = target_eye.y + 0.5
		return self:line_of_sight(mob_eye, target_eye) == true
	end

	local cbox = obstacle.mob_cbox(self)
	mob_eye.y = mob_eye.y + cbox[2] + ((cbox[5] - cbox[2]) * 0.9)
	cbox = obstacle.object_cbox(self.attack)
	target_eye.y = target_eye.y + cbox[2] + ((cbox[5] - cbox[2]) * 0.9)
	return self:line_of_sight(target_eye, mob_eye) == true
end

-- GRUG PATCH (Round 81 MOBRUN, X4-04): the attack state's sight ray is cast
-- at most once every SIGHT_STEPS server steps per mob instead of on every
-- step. A cast answers its own step and the next SIGHT_STEPS - 1 steps for
-- the same target (about 0.27 s at the default 0.09 s step); a new target or
-- an older answer casts again. A reused answer only steers: the chase, the
-- contact run, the navigation, the ranged mode and the patience clock may
-- notice a new wall or an opened gap two steps late. What acts on sight never
-- takes a reused answer: a melee strike casts again unless this very step
-- cast (strike_target_visible), and a mob that explodes casts every step (its
-- fuse). So no hit lands through a wall that the ray on every step would have
-- seen. A shot needs no fresh answer: its arrow is a body a wall stops.
obstacle.SIGHT_STEPS = 3

local function cast_sight(self, mob_pos, target_pos, ground_melee)
	local visible = obstacle.target_visible(self, mob_pos, target_pos, ground_melee)
	local temp = self.temp
	if temp then
		local sight = temp.grug_sight
		if not sight then
			sight = {}
			temp.grug_sight = sight
		end
		sight.target, sight.step, sight.visible = self.attack, server_step, visible
	end
	return visible
end

function obstacle.attack_sight(self, mob_pos, target_pos, ground_melee)
	local sight = self.temp and self.temp.grug_sight
	if sight and sight.target == self.attack and self.attack_type ~= "explode"
	and server_step - sight.step < obstacle.SIGHT_STEPS then
		return sight.visible
	end
	return cast_sight(self, mob_pos, target_pos, ground_melee)
end

function obstacle.strike_target_visible(self, mob_pos, target_pos,
		common_visible, ground_melee)
	if not common_visible then return false end
	if not ground_melee then
		return obstacle.target_visible(self, mob_pos, target_pos, true)
	end
	local sight = self.temp and self.temp.grug_sight
	if sight and sight.target == self.attack and sight.step == server_step then
		return sight.visible == true
	end
	return cast_sight(self, mob_pos, target_pos, true) == true
end

function obstacle.try_melee_attack(args)
	if not args.ready or not args.in_reach then return false, false end
	if not args.target_visible then return false, false end
	if args.custom_attack and not args.custom_attack() then return false, true end
	args.punch()
	return true, true
end

return obstacle
