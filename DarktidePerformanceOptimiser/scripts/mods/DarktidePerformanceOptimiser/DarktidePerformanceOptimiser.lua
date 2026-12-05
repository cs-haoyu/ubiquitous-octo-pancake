local mod=get_mod("DarktidePerformanceOptimiser")
local path="DarktidePerformanceOptimiser/scripts/mods/DarktidePerformanceOptimiser/"
local native=mod:io_dofile(path.."native")
local rows=mod:io_dofile(path.."profiles")
local pending=false
local busy=false
local function say(s) mod:echo("%s","DPO: "..tostring(s)) end
local function allowed()
    local mode=Managers and Managers.state and Managers.state.game_mode
    if not mode then return false end
    local ok,n=pcall(mode.game_mode_name,mode)
    return ok and (n=="hub" or n=="shooting_range")
end
local function persist(b)
    mod:set("profile_backup_v1",b)
    local dmf=get_mod("DMF")
    assert(dmf and dmf.save_unsaved_settings_to_file,"DMF persistent save unavailable; no settings changed")
    dmf.save_unsaved_settings_to_file()
end
local function custom_value(row)
    local v=mod:get("custom_"..row.id) or "keep"
    if v=="keep" then return v end
    if row.kind=="bool" then return v=="on" end
    if row.kind=="aa" then return ({off=0,fxaa=1,taa=2})[v] end
    return tonumber(v) or v
end
local function plan()
    local profile=mod:get("profile") or "balanced"
    assert(({maximum=true,quality=true,balanced=true,performance=true,minimum=true,custom=true})[profile],"unknown profile")
    local custom={}; for _,row in ipairs(rows) do custom[row.id]=custom_value(row) end
    local advanced
    if mod:get("advanced_shadows") then
        local d,s=mod:get("dynamic_distance"),mod:get("static_distance")
        assert(type(d)=="number" and d>=25 and d<=50 and type(s)=="number" and s>=50 and s<=100,"invalid shadow distances")
        advanced={ ["render_settings/local_lights_max_dynamic_shadow_distance"]=d,["render_settings/local_lights_max_static_shadow_distance"]=s }
    end
    local p,cold,notes,chosen,rt_requested,rt_available=native.plan(rows,profile,custom,advanced)
    -- Named profiles stop applying optional shadow overrides when switched off.
    if profile~="custom" and (not advanced or profile=="maximum") then
        local b=mod:get("profile_backup_v1") or {}
        for _,k in ipairs({"render_settings/local_lights_max_dynamic_shadow_distance","render_settings/local_lights_max_static_shadow_distance"}) do
            if b.values and b.values[k] and not p[k] then
                p[k]=native.clone(b.values[k]); cold[k]=true
            end
        end
    end
    return profile,p,cold,notes,chosen,rt_requested,rt_available
end
local function print_plan(profile,p,cold,notes,chosen,rt_requested,rt_available)
    local n,restart=native.changed(p,cold)
    say(profile..": "..n.." saved values differ. "..((restart or pending) and "Restart required." or "No restart-dependent changes detected."))
    if rt_requested>0 then say("Ray tracing: "..rt_available.."/"..rt_requested.." requested native options available.") end
    for _,line in ipairs(notes) do say("Skipped: "..line) end
    for _,line in ipairs(chosen) do mod:info("%s",line) end
    return n,restart
end
local function transact(p,cold,restoring)
    local n,needs=native.changed(p,cold)
    if n==0 then
        if restoring then persist({}) end
        say(pending and "Settings saved; restart still required." or "Settings already match. No restart requested.")
        return
    end
    local before=native.snapshot(p)
    local backup=native.clone(mod:get("profile_backup_v1") or {})
    backup.values=backup.values or {}; backup.cold=backup.cold or {}
    -- Write original values to DMF storage before any mutation. Preserve the first snapshot across profile switches.
    for k,r in pairs(before) do
        if not backup.values[k] then backup.values[k]=r end
        if cold[k] then backup.cold[k]=true end
    end
    persist(backup)
    local stage=needs or pending
    local ok,err=pcall(native.apply,p,not stage)
    if not ok then
        local rolled,why=pcall(native.apply,before,not stage)
        say("Apply failed: "..tostring(err))
        say(rolled and "Previous saved values restored; original backup retained." or "Rollback failed: "..tostring(why)..". Original backup retained; restore before continuing.")
        if stage or not rolled then pending=true end
        return
    end
    if stage then pending=true end
    if restoring then persist({}) end
    say((restoring and "Original settings restored" or "Profile saved and verified")..": "..n.." values changed.")
    if stage then say("Fully restart Darktide before judging the result. Changes were saved without live renderer reinitialisation.") end
end
local function run(f,mutating)
    if busy then return end
    if mutating and not mod:is_enabled() then say("Enable the mod first."); return end
    if mutating and not allowed() then say("Apply or restore in the Mourningstar or Psykhanium, outside a mission."); return end
    busy=true
    local ok,err=pcall(f); busy=false
    if not ok then say("Error: "..tostring(err)..". If settings changed, use Restore Original Settings or your external backup.") end
end
mod.preview=function() run(function() print_plan(plan()) end,false) end
mod.apply=function() run(function()
    local profile,p,cold,notes,chosen,rt_requested,rt_available=plan()
    print_plan(profile,p,cold,notes,chosen,rt_requested,rt_available)
    if not next(p) then say("No supported changes selected."); return end
    transact(p,cold,false)
end,true) end
mod.restore=function() run(function()
    local b=mod:get("profile_backup_v1") or {}
    if not b.values or not next(b.values) then say("No saved original settings."); return end
    transact(b.values,b.cold or {},true)
end,true) end
mod.status=function() run(function()
    local b=mod:get("profile_backup_v1") or {}; local n=0
    for _ in pairs(b.values or {}) do n=n+1 end
    say("Original backup: "..n.." native values. "..(pending and "Restart pending in this session." or "No restart pending in this session."))
    local definitions=require("scripts/settings/options/render_settings")
    for _,row in ipairs(rows) do
        local t=definitions.settings_by_id[row.id]
        if t then
            local v=t.save_location and Application.user_setting(t.save_location,row.id) or Application.user_setting(row.id)
            -- false must not be mistaken for absent
            if t.save_location then v=Application.user_setting(t.save_location,row.id) end
            say(row.id..": "..native.show(v))
        end
    end
end,false) end
mod:command("dpo_apply","Apply selected profile in the hub",mod.apply)
mod:command("dpo_restore","Restore original settings",mod.restore)
mod:command("dpo_status","Show saved native settings",mod.status)
mod:command("dpo_preview","Preview selected profile",mod.preview)

mod:io_dofile(path .. "loading")
mod:io_dofile(path .. "combat")
