local mod = get_mod("DarktidePerformanceOptimiser")

-- Preserve the engine's gap between entering and leaving the detailed animation range.
local animation_scale = {shorter = 0.75, shortest = 0.5}
local function initialise_bone_lod(original, near, far, mode, ...)
    local scale = animation_scale[mod:get("crowd_animation_distance")]
    if scale and not DEDICATED_SERVER and mode == BoneLod.USE_ALL_BONE_LOD and
       type(near) == "number" and type(far) == "number" and near > 0 and far > near then
        near, far = near * scale, far * scale
    end
    return original(near, far, mode, ...)
end

-- Keep native world initialisation, registration, viewport updates and teardown in charge.
if type(BoneLod) == "table" and type(BoneLod.init) == "function" then
    local ok, err = pcall(mod.hook, mod, BoneLod, "init", initialise_bone_lod)
    if not ok then mod:warning("Crowd Animation Distance unavailable: %s", tostring(err)) end
else
    mod:warning("Crowd Animation Distance unavailable in this build.")
end

local corpse_ranges = {nearby = 8, medium_range = 15, long_range = 25}
local function outside_range(unit, impact_position, range)
    local state = Managers.state
    local session = state and state.game_session
    if not session or session:is_server() then return false end

    local player = Managers.player and Managers.player:local_player(1)
    local camera = player and player.viewport_name and state.camera and state.camera:has_camera(player.viewport_name)
    if not camera then return false end

    -- Explosion hits omit their contact position. Use the simulated hips for these bodies.
    if not impact_position then
        if not Unit.alive(unit) or not Unit.has_node(unit, "j_hips") then return false end
        impact_position = Unit.world_position(unit, Unit.node(unit, "j_hips"))
    end
    return Vector3.distance_squared(Camera.world_position(camera), impact_position) > range * range
end

local hooked = setmetatable({}, {__mode = "k"})
mod:hook_require("scripts/utilities/minion_death", function(death)
    if hooked[death] then return end
    if type(death.attack_ragdoll) ~= "function" then
        mod:warning("Corpse Interaction Distance unavailable in this build.")
        return
    end
    mod:hook(death, "attack_ragdoll", function(original, unit, direction, profile, damage_type, zone, position, ...)
        local range = corpse_ranges[mod:get("corpse_interaction_distance")]
        if range and not DEDICATED_SERVER and outside_range(unit, position, range) then return end
        return original(unit, direction, profile, damage_type, zone, position, ...)
    end)
    hooked[death] = true
end)
