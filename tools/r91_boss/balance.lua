-- Round 91 BOSS: the boss design's balance model (r91/boss/yokehorn-encounter.md 1.5)
-- rerun with the built numbers (mods/ENTITIES/grug_mobs/yokehorn_rules.lua, loaded as
-- is), for four and for eight players at level 60. A model, not a measurement: the
-- Expeditions' terms (a player's benchmark of a level-60 pool / 8 a second, the healer's
-- share, x0.8 against an elite's armour, x0.5 against a level-70 boss, uptime 0.75), plus
-- what the build adds: his 15.5 s under the lake at each dive, the Bailiffs (killed first,
-- at x0.75 against level 65, no elite armour), the windows (+50 % for 5 s, at most one in
-- 20 s, opened when the tank's debt reaches 8 from his swings).
--   luajit tools/r91_boss/balance.lua [REPO]
local repo = arg and arg[1] or "."
local Y = dofile(repo .. "/mods/ENTITIES/grug_mobs/yokehorn_rules.lua")

local POOL = 2696                -- grug_core.base_pool(60)
local BENCH = POOL / 8           -- a player's damage a second (the Expeditions' benchmark)
local HP = math.floor((20 + 5 * Y.LEVEL + 0.66 * Y.LEVEL ^ 2) * 3 + 0.5) * Y.HP_SCALE
local BAILIFF_HP = math.floor(20 + 5 * Y.BAILIFF_LEVEL + 0.66 * Y.BAILIFF_LEVEL ^ 2 + 0.5)
local UPTIME = 0.75
local SWINGS = 0.5               -- his swings a second on the tank between the uses (assumed)
local DIVE = Y.WADE + Y.DIVE_TIME + Y.BREACH_CLIP

-- One fight: n players, `healers` of them at a third of a damage dealer's output (the
-- design's 0.83 a head for four: one healer of four), `windows` whether the group pays.
local function fight(n, healers, windows)
	local heads = n - healers * (2 / 3)
	local on_boss = BENCH * heads * 0.8 * 0.5 * UPTIME
	local on_adds = BENCH * heads * 0.75 * UPTIME
	local hp, t, dt = HP, 0, 0.1
	local dives, hidden, adds, made = 0, 0, 0, 0
	local next_wave, stacks, last_window, window_left, opened = nil, 0, nil, 0, 0
	local phase = 1
	-- the free opening: the surprise's 3 s (the rise is not hittable from the plateau)
	hp = hp - on_boss * Y.SURPRISE / UPTIME
	while hp > 0 and t < 1200 do
		t = t + dt
		if hidden > 0 then
			hidden = hidden - dt
		else
			local share = hp / HP
			if dives < #Y.DIVES and share <= Y.DIVES[dives + 1] then
				dives = dives + 1
				phase = Y.phase(dives)
				hidden = DIVE
				local wave = Y.bailiff_wave(n, math.ceil(adds / BAILIFF_HP))
				adds, made = adds + wave * BAILIFF_HP, made + wave
				next_wave = t + Y.BAILIFF_EVERY
			end
			stacks = stacks + SWINGS * dt
		end
		if next_wave and t >= next_wave then
			next_wave = t + Y.BAILIFF_EVERY
			local wave = Y.bailiff_wave(n, math.ceil(adds / BAILIFF_HP))
			adds, made = adds + wave * BAILIFF_HP, made + wave
		end
		if windows and hidden <= 0 and window_left <= 0 and stacks >= Y.WINDOW_DEBT and
				(not last_window or t - last_window >= Y.WINDOW_APART) then
			-- the tank pays (PAY_TIME beside the altar), the window opens
			last_window, window_left, stacks, opened = t + Y.PAY_TIME, Y.WINDOW_TIME + Y.PAY_TIME, 0, opened + 1
		end
		local factor = 1
		if window_left > 0 then
			window_left = window_left - dt
			if window_left <= Y.WINDOW_TIME then factor = Y.WINDOW_FACTOR end
		end
		if adds > 0 then
			adds = math.max(0, adds - on_adds * dt)
		elseif hidden <= 0 then
			hp = hp - on_boss * factor * dt
		end
	end
	return t, made, opened, on_boss
end

print(("Yokehorn %d health (not scaled), a Bailiff %d; a player's benchmark %.0f a second"):format(
	HP, BAILIFF_HP, BENCH))
print("players  healers  windows  on him/s  kill (fight time)  Bailiffs  windows  before 9:00")
for _, row in ipairs({{4, 1, true}, {4, 1, false}, {8, 2, true}, {8, 2, false}, {2, 1, true}}) do
	local t, made, opened, dps = fight(row[1], row[2], row[3])
	print(("%7d  %7d  %7s  %8.0f  %6.0f s %2d:%02d     %8d  %7d  %s"):format(row[1], row[2],
		tostring(row[3]), dps, t, math.floor(t / 60), math.floor(t % 60), made, opened,
		t < Y.FORECLOSE_AT and "yes" or "no: the foreclosure"))
end
-- the damage check (design 1.6) and what debt costs
local function pts(share) return math.floor(share * POOL + 0.5) end
print(("hits: sweep %d, pour %d (alone) / %d (an ignored mark), yoke %d, breach %d; Priest %d, Warrior %d"):format(
	pts(Y.SWEEP_SHARE), pts(Y.POUR_SHARE), pts(Y.POUR_CROWD_SHARE), pts(Y.YOKE_SHARE), pts(Y.BREACH_SHARE),
	math.floor(0.8 * POOL + 0.5), math.floor(1.2 * POOL + 0.5)))
for _, stacks in ipairs({8, 16, 24, 34}) do
	print(("collection of %d stacks: %d in phases 1-2, %d in phase 3"):format(stacks,
		Y.collection(stacks, 1, POOL), Y.collection(stacks, 3, POOL)))
end
