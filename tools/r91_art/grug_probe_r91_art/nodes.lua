-- Match the owning place mod's fixed/decor helpers in the isolated studio.
return function(dir, ns)
	local function fixed(def)
		def.is_ground_content = false
		def.diggable = false
		def.drop = ""
		def.on_blast = function() end
		def.groups = {not_in_creative_inventory = 1}
		def.sounds = default.node_sound_stone_defaults()
		return def
	end
	local function decor(def)
		def.paramtype = "light"
		def.sunlight_propagates = true
		def.paramtype2 = "facedir"
		return fixed(def)
	end
	local function box(...) return {type = "fixed", fixed = {...}} end
	dofile(dir .. "/camp.lua")(core.register_node, decor, box, ns)
	dofile(dir .. "/bridge.lua")(core.register_node, fixed, decor, box, ns)
end
