-- Disposable server receipt. The hashes identify the exact B3D ranges and PNG
-- checked by build.py. Luanti's graphical mesh decoder runs on the client.
local prefix = "[r91_model] "
local mod = core.get_current_modname()
local folder = core.get_modpath(mod)
local cast = dofile(folder .. "/catalog.lua")
local media = core.get_modpath("grug_mobs")

local function verify_file(path, sha)
	local file = assert(io.open(media .. "/" .. path, "rb"))
	local data = file:read("*a")
	file:close()
	assert(core.sha1(data) == sha, path .. " digest mismatch")
end

for _, row in ipairs(cast) do
	verify_file("models/" .. row.mesh, row.b3d_sha1)
	verify_file("textures/" .. row.texture, row.png_sha1)
	for _, media_row in ipairs(row.extra_media) do verify_file(media_row[1], media_row[2]) end
	core.register_entity(mod .. ":" .. row.id, {
		initial_properties = {
			visual = "mesh", mesh = row.mesh, textures = {row.texture},
			visual_size = {x = 1, y = 1, z = 1}, collisionbox = row.collision,
			selectionbox = row.selection, physical = false, static_save = false,
		},
	})
end


for _, suffix in ipairs({"statue", "statue_broken"}) do
	core.register_node(mod .. ":" .. suffix, {
		description = "Cathedral stone", drawtype = "mesh",
		mesh = "grug_mobs_nether_gargoyle_" .. suffix .. ".b3d",
		tiles = {"grug_mobs_nether_gargoyle.png"}, paramtype = "light",
		paramtype2 = "facedir", walkable = false, sunlight_propagates = true,
	})
end

local function play(row, at, finished)
	local obj = assert(core.add_entity(at, mod .. ":" .. row.id))
	local got = obj:get_properties()
	assert(got.mesh == row.mesh and got.textures[1] == row.texture)
	assert(got.selectionbox.rotate and got.visual_size.x == 1 and got.visual_size.y == 1)
	for i = 1, 6 do
		assert(math.abs(got.collisionbox[i] - row.collision[i]) < 0.0001)
		assert(math.abs(got.selectionbox[i] - row.selection[i]) < 0.0001)
	end
	local function next_clip(i)
		local clip = row.clips[i]
		if not clip then
			obj:remove()
			finished()
			return
		end
		local name, first, last, fps, loop = unpack(clip)
		obj:set_animation({x = first, y = last}, fps, 0, loop)
		local range, speed, _, looping = obj:get_animation()
		assert(range.x == first and range.y == last and speed == fps and looping == loop)
		core.log("action", prefix .. row.id .. " " .. name .. " " .. first .. ".." .. last)
		core.after((last - first + 1) / fps, next_clip, i + 1)
	end
	next_clip(1)
end

local function start(observer)
	local center = {x = 0, y = 1024, z = 0}
	core.emerge_area(center, center, function(_, action, remaining)
		assert(action ~= core.EMERGE_ERRORED and action ~= core.EMERGE_CANCELLED)
		if remaining > 0 then return end
		core.after(0, function()
			assert(core.forceload_block(center, true))
			if observer then
				local player = assert(core.get_player_by_name(observer))
				player:set_pos(vector.offset(center, 8, 2, 14))
				player:set_look_horizontal(math.pi)
				player:set_look_vertical(0.15)
				player:set_physics_override({gravity = 0})
				core.set_timeofday(0.5)
			end
			local left = #cast
			local function finished()
				left = left - 1
				if left > 0 then return end
				core.forceload_free_block(center, true)
				core.log("action", prefix .. "PASS " .. #cast .. " entities")
				core.request_shutdown("Model probe complete", false, 0)
			end
			for i, row in ipairs(cast) do
				play(row, vector.offset(center, i * 4, 1, 4), finished)
			end
		end)
	end)
end

-- tools/r91_model/capture.sh adds this marker to its staged copy: frozen key
-- poses in a studio, for screenshots (capture.lua), instead of the receipt.
local studio = io.open(folder .. "/capture_studio", "rb")
if studio then
	studio:close()
	dofile(folder .. "/capture.lua")(cast, mod)
	return
end

-- An isolated graphical run adds this marker to its staged probe copy. Let the
-- observer finish joining before starting the same scene in the client's view.
local marker = io.open(folder .. "/wait_for_client", "rb")
if marker then
	marker:close()
	local started = false
	core.register_chatcommand("r91_models", {
		description = "Watch the Nether models play every clip",
		func = function(name)
			if started then return false, "Already playing" end
			if not core.get_player_by_name(name) then return false, "Join the studio first" end
			started = true
			start(name)
			return true
		end,
	})
else
	core.after(0, start)
end
