local mod = get_mod("DarktidePerformanceOptimiser")
local prefix = "scripts/ui/views/"
local reference = "DPO_title_prefetch"
local held = {}
local samples = {}
local function record(label, started)
    if not started or not mod:get("load_times") then return end
    local line = string.format("%s: %.2fs", label, Application.time_since_launch() - started)
    samples[#samples + 1] = line
    if #samples > 12 then table.remove(samples, 1) end
    mod:info("%s", line)
end

local function release()
    for name, ui in pairs(held) do
        if Managers.ui == ui then
            ui:unload_view(name, reference)
        end
        held[name] = nil
    end
end

local function enabled(id)
    return mod:is_enabled() and mod:get(id) == true
end

local hooked = setmetatable({}, {__mode = "k"})
local function after(class, method, callback)
    local methods = hooked[class] or {}
    if methods[method] then return end
    if type(class[method]) == "function" then
        mod:hook_safe(class, method, callback)
        methods[method] = true
        hooked[class] = methods
    else
        mod:warning("Loading option unavailable: missing %s", method)
    end
end

local logos = {
    ["content/videos/fatshark_splash"] = true,
    ["content/ui/materials/backgrounds/splash_screen_partner_logos"] = true,
    ["content/ui/materials/symbols/logos/games_workshop_warhammer_logo_white"] = true,
}

mod:hook_require(prefix .. "splash_view/splash_view", function(class)
    after(class, "on_enter", function(view)
        for _, page in ipairs(view._page_definitions or {}) do
            local item = page[1] or {}
            local id = item.video_name or item.value
            if (logos[id] and enabled("skip_logos")) or
               (id == "content/videos/darktide_world_intro" and enabled("skip_intro")) then
                -- the splash view checks visibility before starting the movie or its audio
                page.visibility_function = function() return false end
            end
        end
    end)
end)

mod:hook_require(prefix .. "title_view/title_view", function(class)
    after(class, "update", function(view, dt, t, input)
        if not enabled("auto_title") or view.closing_view or view._continue_triggered or view._dpo_attempted then return end
        if not IS_XBS and not IS_PLAYSTATION and input and not input:is_null_service() and
           type(view._continue) == "function" then
            -- after an unsuccessful sign-in, leave retries to the player
            view._dpo_attempted = true
            view:_continue()
        end
    end)
end)

mod:hook_require("scripts/game_states/game/state_title", function(class)
    if type(class.on_exit) ~= "function" then return end
    after(class, "on_enter", function(state)
        state._dpo_start = enabled("load_times") and Application.time_since_launch() or nil
        release()
        if not enabled("preload_menu") or not Managers.ui then return end
        local views = require("scripts/ui/views/views")
        for _, name in ipairs({"main_menu_view", "options_view", "news_view", "system_view",
                                "class_selection_view", "character_appearance_view"}) do
            local definition = views[name]
            -- level dependencies can require account item data that is still loading
            if definition and definition.package and not definition.levels then
                if Managers.ui:load_view(name, reference) then held[name] = Managers.ui end
            end
        end
    end)
    after(class, "on_exit", function(state)
        release()
        record("Title including sign-in and menu packages", state._dpo_start)
        state._dpo_start = nil
    end)
end)

mod.on_disabled = release
mod.on_unload = release

local function remembered(id)
    local history = mod:get("skipped_story_videos")
    return history and history[id] == true
end

local function remember(id)
    local history = mod:get("skipped_story_videos") or {}
    if history[id] then return end
    history[id] = true
    mod:set("skipped_story_videos", history)
    mod:info("Remembered skipped cinematic: %s", id)
    mod:notify("%s", mod:localize("skip_saved"))
end

local function skip_failed(id)
    mod:info("Automatic skip failed: %s", id)
    mod:notify("%s", mod:localize("skip_failed"))
end

-- a closing view can remain visible briefly during its transition
local function check_attempt(view, id)
    if view._dpo_skip_deadline and view._dpo_attempt_id == id and
       Application.time_since_launch() >= view._dpo_skip_deadline then
        view._dpo_skip_deadline = nil
        skip_failed(id)
    end
end

local function attempt(view, id, action, ...)
    view._dpo_attempt_id = id
    view._dpo_skip_deadline = Application.time_since_launch() + 2
    local ok, err = pcall(action, ...)
    if not ok then
        view._dpo_skip_deadline = nil
        mod:info("Skip action error: %s", tostring(err))
        skip_failed(id)
    end
end

mod:hook_require(prefix .. "video_view/video_view", function(class)
    after(class, "update", function(view)
        if not enabled("skip_videos") or view._dummy_video_timer or not view._playback_started or
           not view._sound_ready or not (view._context and view._context.allow_skip_input) then return end
        local id = view._video_name
        if type(id) ~= "string" or id == "" then return end
        if view._dpo_replay then
            local widget = view._widgets_by_name and view._widgets_by_name.video
            if not view.closing_view and not (widget and widget.content and widget.content.video_completed) then
                check_attempt(view, id)
            end
            return
        end
        if view._player_skipped then
            if not (GameParameters and GameParameters.skip_cinematics) then remember(id) end
        elseif view._dpo_checked ~= id then
            view._dpo_checked = id
            local widget = view._widgets_by_name and view._widgets_by_name.video
            if remembered(id) and not (widget and widget.content and widget.content.video_completed) then
                view._dpo_replay = true
                attempt(view, id, view._on_skip_pressed, view)
            end
        end
    end)
end)

mod:hook_require(prefix .. "cutscene_view/cutscene_view", function(class)
    after(class, "update", function(view)
        if not enabled("skip_videos") then return end
        local manager = Managers.state and Managers.state.cinematic
        local story = manager and manager._active_story
        if not story or not story.is_skippable or type(story.name) ~= "string" or
           type(story.cinematic_scene_name) ~= "string" then return end
        -- the native skip consumes this whole queue, so match the complete sequence
        local parts = {"scene", story.cinematic_scene_name, story.name}
        for _, queued in ipairs(manager._queued_stories or {}) do
            if type(queued.cinematic_scene_name) ~= "string" or type(queued.name) ~= "string" then return end
            parts[#parts+1] = queued.cinematic_scene_name
            parts[#parts+1] = queued.name
        end
        local id = table.concat(parts, "|")
        if not view.closing_view then check_attempt(view, id) end
        local shown, confirmed = Managers.ui:cinematic_skip_state()
        if shown and confirmed then
            if view._dpo_handled ~= id then remember(id) end
            view._dpo_handled = id
        elseif view._dpo_handled ~= id and remembered(id) then
            view._dpo_handled = id
            attempt(view, id, Managers.event.trigger, Managers.event, "event_cinematic_skip_state", true, true)
        end
    end)
end)

mod:hook_require(prefix .. "end_view/end_view", function(class)
    after(class, "on_enter", function(view)
        if enabled("fast_summary") and type(view._show_player_view_time) == "number" then
            -- only shorten the local presentation delay; the game still waits for the report
            local now = Managers.backend:get_server_time(Managers.time:time("main"))
            view._show_player_view_time = math.min(view._show_player_view_time, now)
        end
    end)
end)

local function measure(path, label)
    mod:hook_require(path, function(class)
        after(class, "on_enter", function(state)
            state._dpo_start = enabled("load_times") and Application.time_since_launch() or nil
        end)
        after(class, "on_exit", function(state)
            record(label, state._dpo_start)
            state._dpo_start = nil
        end)
    end)
end
measure("scripts/game_states/game/state_splash", "Startup splash sequence")
measure("scripts/game_states/game/state_loading", "Level transition including network waits")
mod:command("dpo_loadtimes", "Show recent completed loading stages", function()
    mod:echo("Time since process launch: %.1fs", Application.time_since_launch())
    for _, line in ipairs(samples) do mod:echo("%s", line) end
    if #samples == 0 then mod:echo("No timed stages yet. Enable loading timings before a transition.") end
end)

-- the normal quit flow can wait for the session transition after sending the disconnect
mod:hook_require("scripts/managers/multiplayer/multiplayer_session_manager", function(class)
    after(class, "_leave", function(manager, reason)
        if reason == "quit_game" and IS_WINDOWS and enabled("quick_quit") then
            mod:info("Quick Quit: requesting engine shutdown after disconnect")
            Application.quit()
        end
    end)
end)
