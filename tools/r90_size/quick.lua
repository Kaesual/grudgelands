-- Round 90 lane SIZE: a quick look at a size from the layout's graph alone (no nodes):
-- whether layouts build, how many attempts, the caverns, and the hall-to-altar route by
-- the caverns' centres (a floor way or a descent: the centres' horizontal distance; a ramp:
-- its turns round the walkway's middle plus both connectors). A guide for choosing sizes;
-- route.lua measures the real route on the nodes.
--   luajit tools/r90_size/quick.lua <repo> <size> <n layouts>
local repo, size_name, count = arg[1], arg[2], tonumber(arg[3] or 12)
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
local SIZES = dofile(repo .. "/tools/r90_size/sizes.lua")
local over = assert(SIZES[size_name], "no size " .. tostring(size_name))
local o = {level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)}
for k, v in pairs(over) do o[k] = v end
local p = N.params(o)
local sqrt = math.sqrt
local lens, hops, cav, fails, att, packs, lurks, onp = {}, {}, {}, 0, 0, {}, {}, {}
local t0 = os.clock()
for i = 1, count do
	local L, why = N.build(p, N.seed_text(tostring(1000 + i * 7919), i % 5, 1))
	if not L then
		fails = fails + 1
		print("no layout:", why:sub(1, 300))
	else
		att = att + L.attempt
		local by = N.site_index(L)
		local turns = {}
		for _, sh in ipairs(L.shapes) do if sh.t == "ramp" then turns[sh.edge] = sh.loops end end
		local adj = {}
		for _, w in ipairs(L.ways) do
			local a, b = by[w.a], by[w.b]
			local d
			if w.t == "ramp" then
				d = 2 * math.pi * p.ramp_mid * (turns[w.id] or 4) + 2 * (p.ramp_corner * 1.414 - 8)
			else
				d = sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
			end
			adj[w.a] = adj[w.a] or {}; adj[w.b] = adj[w.b] or {}
			table.insert(adj[w.a], {w.b, d}); table.insert(adj[w.b], {w.a, d})
		end
		local dist, prev, done = {[L.hall.site] = 0}, {}, {}
		while true do
			local best, bid
			for id, d in pairs(dist) do if not done[id] and (not best or d < best) then best, bid = d, id end end
			if not bid then break end
			done[bid] = true
			for _, e in ipairs(adj[bid] or {}) do
				local nd = best + e[2]
				if not dist[e[1]] or nd < dist[e[1]] then dist[e[1]], prev[e[1]] = nd, bid end
			end
		end
		local h, cur, on = 0, L.altar, {}
		while cur do on[cur] = true; cur = prev[cur]; h = h + 1 end
		local np = 0
		for _, pk in ipairs(L.placements.packs) do if on[pk.site] then np = np + 1 end end
		lens[#lens + 1], hops[#hops + 1], cav[#cav + 1] = dist[L.altar] or -1, h, #L.sites
		packs[#packs + 1], lurks[#lurks + 1], onp[#onp + 1] = #L.placements.packs, #L.placements.lurks, np
		print(("%s: attempt %d, %d sites, altar on floor %d, graph route %.0f over %d sites, packs %d (on route %d), worms %d"):format(
			L.seed, L.attempt, #L.sites, by[L.altar].k, dist[L.altar] or -1, h, #L.placements.packs, np,
			#L.placements.lurks))
	end
end
table.sort(lens)
print(("%s: %d built, %d failed, %d extra attempts, graph route min %.0f median %.0f max %.0f, %.2f s"):format(
	size_name, #lens, fails, att, lens[1] or 0, lens[math.ceil(#lens / 2)] or 0, lens[#lens] or 0, os.clock() - t0))
