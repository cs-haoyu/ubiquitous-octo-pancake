-- Discover the installed game's video options; never touch output/upscaling controls.
local M = {}
local definitions = require("scripts/settings/options/render_settings")
local util = definitions.settings_utilities
-- The public runtime entry drops scalar restart flags. These reviewed IDs are live.
local scalar_live = {vsync=true,sharpen_enabled=true,sharpness=true,lod_object_multiplier=true,bloom_enabled=true,skin_material_enabled=true,motion_blur_enabled=true,lens_quality_enabled=true,lens_quality_color_fringe_enabled=true,lens_quality_distortion_enabled=true,lod_scatter_density=true,max_ragdolls=true,max_impact_decals=true,max_blood_decals=true,max_footstep_decals=true,decal_lifetime=true,blood_decals_enabled=true,gibbing_enabled=true,minion_wounds_enabled=true,attack_ragdolls_enabled=true}
local sections={master_render_settings=true,render_settings=true,performance_settings=true,gore_settings=true,texture_settings=true}
local function protected(k)
    k=k:lower()
    return k=="vertical_fov" or k=="gameplay_fov" or k=="screen_mode" or k=="fullscreen" or k=="borderless_fullscreen" or k=="vsync" or k:find("framerate_cap",1,true) or k:find("dlss",1,true) or k:find("fsr",1,true) or k:find("xess",1,true) or k:find("upscal",1,true) or k:find("frame_gen",1,true) or k:find("framegen",1,true) or k:find("render_scale",1,true) or k:find("dynamic_resolution",1,true) or (k=="resolution" or k=="screen_resolution" or k=="render_resolution_scale") or k:find("reflex",1,true) and k~="nv_reflex_framerate_cap"
end
local function clone(v) if type(v)~="table" then return v end; local t={}; for k,x in pairs(v) do t[k]=clone(x) end; return t end
local function equal(a,b)
    if type(a)~=type(b) then return false end
    if type(a)=="number" then return math.abs(a-b)<0.00001 end
    if type(a)~="table" then return a==b end
    for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
local function key(sec,id) return (sec or "_").."/"..id end
local function get(k) local sec,id=k:match("^([^/]+)/(.+)$"); if sec=="_" then return Application.user_setting(id) end; return Application.user_setting(sec,id) end
local function put(k,v,live)
    local sec,id=k:match("^([^/]+)/(.+)$")
    assert(not protected(id),"Protected setting: "..id)
    if sec=="_" then Application.set_user_setting(id,v) else Application.set_user_setting(sec,id,v) end
    if live and sec=="render_settings" and v~=nil and type(v)~="table" then Application.set_render_setting(id,tostring(v)) end
end
local function record(v) return {present=v~=nil,value=clone(v)} end
local function val(r) if r and r.present then return r.value end end
local function add(p,sec,id,v)
    assert((sections[sec] or not sec and (id=="vsync" or id=="fullscreen" or id=="screen_mode" or id=="borderless_fullscreen")) and not protected(id),"Unreviewed setting path: "..tostring(sec).."/"..id)
    p[key(sec,id)]=record(v)
end
local function valid(t) if not t.validation_function then return true end; local ok,v=pcall(t.validation_function,t); return ok and not not v end
local function values(t)
    local list={}
    if t.options then
        for _,o in ipairs(t.options) do if valid(o) then list[#list+1]={v=o.id,o=o,restart=t.require_restart==true or o.require_restart~=false} end end
    elseif t.type=="slider" or t.widget_type=="value_slider" then
        local lo,hi=t.explode_function(0,t),t.explode_function(1,t)
        for i=0,4 do local v=t.explode_function(i/4,t); if #list==0 or v~=list[#list].v then list[#list+1]={v=v,restart=t.require_restart==true or not scalar_live[t.id]} end end
    else
        local current=t.get_function and t.get_function(t)
        if type(current)=="boolean" or type(t.default_value)=="boolean" then list={{v=false,restart=t.require_restart==true or not scalar_live[t.id]},{v=true,restart=t.require_restart==true or not scalar_live[t.id]}} end
    end
    return list
end
local function patch(t,item)
    local p={}; add(p,t.save_location,t.id,item.v)
    if item.o then
        for sec,entries in pairs(item.o.values or {}) do
            assert(type(entries)=="table","Unsupported option mapping")
            for id,v in pairs(entries) do add(p,sec,id,v) end
        end
    end
    return p
end
local function active_upscale()
    for _,k in ipairs({"dlss_enabled","fsr_enabled","fsr2_enabled","xess_enabled"}) do if get("render_settings/"..k)==true then return true end end
    return false
end

local cold_ids={texture_quality=true,rt_reflections_quality=true,rtxgi_quality=true,reflection_denoiser=true}
local function show(v)
    if type(v)~="table" then return tostring(v) end
    local out={}; for k,x in pairs(v) do out[#out+1]=tostring(k)..":"..show(x) end
    table.sort(out); return "{"..table.concat(out,",").."}"
end
local function select_item(t,wanted)
    local items=values(t)
    if #items==0 then return nil end
    if wanted=="min" then return items[1] end
    if wanted=="max" then return items[#items] end
    for _,it in ipairs(items) do if equal(it.v,wanted) then return it end end
    -- Native sliders can expose a different step size; calculate from the native mapping.
    if type(wanted)=="number" and not t.options and t.explode_function then
        local lo,hi=t.explode_function(0,t),t.explode_function(1,t)
        if type(lo)=="number" and type(hi)=="number" and hi>lo and wanted>=lo and wanted<=hi then
            return {v=t.explode_function((wanted-lo)/(hi-lo),t),restart=t.require_restart==true or not scalar_live[t.id]}
        end
    end
end
function M.plan(rows,profile,custom,advanced)
    local p,cold,notes,chosen={}, {}, {}, {}
    local rt_requested,rt_available=0,0
    for _,row in ipairs(rows) do
        local wanted
        -- Lua's and/or idiom loses false; read boolean targets explicitly.
        if profile=="custom" then wanted=custom[row.id] else wanted=row[profile] end
        if wanted~=nil and wanted~="keep" then
            local is_rt=row.id=="rt_reflections_quality" or row.id=="rtxgi_quality"
            if is_rt and wanted~="off" and wanted~="min" then rt_requested=rt_requested+1 end
            local t=definitions.settings_by_id[row.id]
            local ok,result,it=pcall(function()
                assert(t and valid(t),"unavailable in installed native menu")
                assert(not (row.id=="anti_aliasing_solution" and active_upscale()),"controlled by active upscaler")
                local item=assert(select_item(t,wanted),"requested level unavailable: "..tostring(wanted))
                local out=patch(t,item)
                return out,item
            end)
            if ok then
                chosen[#chosen+1]=row.id.." = "..show(it.v)
                if is_rt and it.v~="off" and it.v~=false and it.v~=0 then rt_available=rt_available+1 end
                for k,r in pairs(result) do
                    -- Both RTX menu choices can write the shared DXR switch. Keep it on if either enables it.
                    if k=="render_settings/dxr" and p[k] and (val(p[k])==true or val(r)==true) then p[k]=record(true)
                    else p[k]=r end
                    if it.restart or cold_ids[row.id] then cold[k]=true end
                end
            else notes[#notes+1]=row.id..": "..tostring(result) end
        end
    end
    -- If one ray tracing option is kept or unavailable, preserve DXR for the other enabled option.
    if p["render_settings/dxr"] then
        local function final_value(k)
            if p[k] then return val(p[k]) end
            return get(k)
        end
        if final_value("render_settings/rtxgi_enabled")==true or final_value("render_settings/rt_reflections_enabled")==true then
            p["render_settings/dxr"]=record(true)
        end
    end
    if next(p) then p["master_render_settings/graphics_quality"]=record("custom") end
    -- Optional reductions only on keys known to exist in the installed build.
    if advanced and profile~="maximum" then
        for k,limit in pairs(advanced) do
            local current=get(k)
            if type(current)=="number" then p[k]=record(math.min(p[k] and val(p[k]) or current,limit)); cold[k]=true
            else notes[#notes+1]=k..": unavailable; not changed" end
        end
    end
    return p,cold,notes,chosen,rt_requested,rt_available
end
function M.snapshot(p) local out={}; for k in pairs(p) do out[k]=record(get(k)) end; return out end
function M.differences(p)
    local out={}; for k,r in pairs(p) do if not equal(get(k),val(r)) then out[#out+1]=k.." expected "..show(val(r)).." got "..show(get(k)) end end
    table.sort(out); return out
end
function M.changed(p,cold)
    local count,needs=0,false
    for k,r in pairs(p) do if not equal(get(k),val(r)) then count=count+1; if cold[k] then needs=true end end end
    return count,needs
end
function M.apply(p,live)
    local keys={}; for k in pairs(p) do keys[#keys+1]=k end; table.sort(keys)
    -- Set custom metadata before native values; no preset callbacks.
    local preset="master_render_settings/graphics_quality"
    if p[preset] and not equal(get(preset),val(p[preset])) then put(preset,val(p[preset]),false) end
    for _,k in ipairs(keys) do if k~=preset and not equal(get(k),val(p[k])) then put(k,val(p[k]),live) end end
    if live then util.apply_user_settings() end
    util.save_user_settings()
    local diff=M.differences(p); assert(#diff==0,table.concat(diff,"; "))
end
M.show=show; M.val=val; M.clone=clone; M.equal=equal
return M
