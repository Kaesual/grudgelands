-- Disposable Round 90 ENTRY site probe (never shipped), staged by
-- tools/r90_entry/sites.sh. No client: once the zone authority answers it
-- emerges the rift site's surroundings, runs the rift portal's real search
-- (grug_nether_portal.rules with the shipped rift_world), counts every
-- candidate that fits and every refusal's reason, logs the place the game
-- would choose and the ground the search saw (GROUND lines: x from -48 to 48
-- per z, heights relative to the anchor, x = no ground, ? = not loaded), then
-- shuts the server down. Writes nothing to the world.
local P = "[r90site] "
local function log(fmt, ...) core.log("action", P .. fmt:format(...)) end
local started, t = false, 0
core.register_globalstep(function(dtime)
	t = t + dtime
	if started or t < 2 then return end
	local s = grug_mobs.rift_site()
	if not s then return end
	started = true
	local a = s.anchor
	local R = grug_nether_portal.rules
	local reach = R.RING_MAX + R.FRONT + 3
	log("seed %s anchor %d,%d,%d", core.get_mapgen_setting("seed"), a.x, a.y, a.z)
	core.emerge_area({x = a.x - reach, y = a.y - R.SCAN - 1, z = a.z - reach},
		{x = a.x + reach, y = a.y + R.SCAN + 5, z = a.z + reach}, function(_, _, remaining)
		if remaining > 0 then return end
		core.after(0, function()
			local w = grug_nether_portal.rift_world(a)
			local cands = R.rift_candidates(a)
			local facing = (R.RING_MAX - R.RING_MIN + 1) * R.DIRECTIONS
			local fits, fits_facing, reasons, first = 0, 0, {}, nil
			for i, c in ipairs(cands) do
				local placement, why = R.judge(c, w)
				if placement then
					fits = fits + 1
					if i <= facing then fits_facing = fits_facing + 1 end
					if not first then first = {i = i, p = placement} end
				else
					reasons[why] = (reasons[why] or 0) + 1
				end
			end
			if first then
				local b = first.p.base
				log("RESULT fit: %d of %d candidates (%d facing the site); chosen #%d at %d,%d,%d " ..
					"(%s, %d), %.1f nodes from the spot, %d foundation nodes; refusals: %s", fits,
					#cands, fits_facing, first.i, b.x, b.y, b.z, first.p.axis, first.p.side,
					math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2), #first.p.fill, R.reasons_text(reasons))
			else
				log("RESULT none: 0 of %d candidates fit; refusals: %s", #cands, R.reasons_text(reasons))
			end
			for dz = -48, 48 do
				local row = {}
				for dx = -48, 48 do
					local g = w.ground(a.x + dx, a.z + dz)
					row[#row + 1] = g == nil and "?" or (g == false and "x" or tostring(g - a.y))
				end
				log("GROUND %d %s", dz, table.concat(row, " "))
			end
			log("shutdown")
			core.request_shutdown("site probe done", false, 0)
		end)
	end)
end)
