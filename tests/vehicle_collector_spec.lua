-- Run from the repository root: lua tests/vehicle_collector_spec.lua
-- All Cherax calls and file writes are simulated; GTA is never contacted.
local scriptPath = "VehicleCollector/VehicleCollector_v1.lua"
local root = "C:\\MockCherax"
local primary = root .. "\\VehicleCollector_state.txt"
local backup = root .. "\\VehicleCollector_state.backup.txt"
local legacy = root .. "\\VehicleCollector_Test_state.txt"
local resetBackup = root .. "\\VehicleCollector_before_reset.txt"
local report = root .. "\\VehicleCollector_report.txt"
local initialQueue = "adder,autarch,banshee,bullet,cheetah"
local tests = 0

local function contains(text, part)
    assert(text and text:find(part, 1, true), "Expected: " .. part .. "\nActual: " .. tostring(text))
end

local function boot(files, config)
    local app = {files = files or {}, config = config or {}, jobs = {}, text = {}, buttons = {},
        spawns = 0, conversions = 0, writes = 0, loads = 0, unloads = 0, images = 0}
    local cfg = app.config
    local env = setmetatable({}, {__index = _G})
    env.FileMgr = {
        GetMenuRootPath = function() return root end,
        DoesFileExist = function(path)
            if cfg.existError then error("exist failed") end
            return app.files[path] ~= nil
        end,
        ReadFileContent = function(path)
            if cfg.readError == path then error("read failed") end
            return app.files[path]
        end,
        WriteFileContent = function(path, data, append)
            app.writes = app.writes + 1
            if cfg.beforeWrite then cfg.beforeWrite(path, data, app) end
            if cfg.failWrite == path then return false end
            app.files[path] = (append and app.files[path] or "") .. data
            if cfg.corruptWrite == path then app.files[path] = "truncated" end
            return true
        end,
    }
    env.Logger = {LogInfo = function() if cfg.logError then error("logger failed") end end}
    env.Cherax = {GetVersion = function() return "mock" end}
    env.eFeatureType = {Button = 1}
    local feature = {
        GetName = function(_, translated)
            return translated and cfg.localized and "Localized conversion" or "Convert Current Vehicle To PV"
        end,
        GetType = function() return cfg.featureType or 1 end,
        GetHash = function() return 42 end,
        TriggerCallback = function()
            if cfg.conversionError then error("conversion failed") end
            app.conversions = app.conversions + 1
        end,
    }
    env.FeatureMgr = {GetAllFeatures = function()
        if cfg.noFeature then return {} end
        if cfg.duplicateFeature then return {feature, feature} end
        return {feature}
    end}
    env.Script = {
        QueueJob = function(fn)
            if cfg.queueError then error("scheduler failed") end
            app.jobs[#app.jobs + 1] = fn
            return #app.jobs
        end,
        Yield = function() if cfg.onYield then cfg.onYield(app) end end,
    }
    env.GTA = {
        GetLocalPlayerId = function() return 0 end,
        SpawnVehicleForPlayer = function(model)
            -- Spawning must only happen after BOTH verified pending snapshots.
            contains(app.files[primary], "pending=" .. model .. "\n")
            assert(app.files[primary] == app.files[backup], "Snapshots differ before spawn")
            app.spawns = app.spawns + 1
            app.model = model
            if cfg.spawnError then error("spawn threw") end
            if cfg.spawnFail then return 0 end
            return 123
        end,
        GetLocalVehicle = function()
            if cfg.noVehicle then return nil end
            return {ModelInfo = {Model = cfg.wrongModel and "bullet" or app.model}}
        end,
        GetModelNameFromHash = function(model) return model end,
    }
    env.Natives = {
        InvokeInt = function(hash, handle, seat)
            if hash == 0xD80958FC74E988A6 then return cfg.noPed and 0 or 99 end
            assert(hash == 0xBB40DD2270B65366 and handle == 123 and seat == -1)
            return cfg.wrongVehicle and 0 or 99
        end,
        InvokeVoid = function(hash, ped, handle, seat)
            assert(hash == 0xF75B0D629E1C063D and ped == 99 and handle == 123 and seat == -1)
        end,
    }
    local function record(text) app.text[#app.text + 1] = text end
    env.ImGui = {
        Text = record, TextWrapped = record, Separator = function() end,
        Button = function(label)
            app.buttons[label] = true
            if app.target == label then app.target = nil; return true end
            return false
        end,
        GetContentRegionAvail = function()
            if cfg.vectorCoordinates then return {x = 300, y = 500} end
            return 300, 500
        end,
        GetCursorScreenPos = function()
            if cfg.vectorCoordinates then return {x = 0, y = 0} end
            return 0, 0
        end,
        Dummy = function(a)
            if cfg.vectorCoordinates then assert(type(a) == "table") end
        end,
        AddImage = function()
            if cfg.previewError then error("render failed") end
            app.images = app.images + 1
        end,
    }
    env.V2 = {New = function(x, y) return {x = x, y = y} end}
    env.Texture = {
        LoadTexture = function() app.loads = app.loads + 1; return app.loads end,
        IsTextureValid = function() return not cfg.invalidTexture end,
        GetTexture = function()
            return {GetWidth = function() return 640 end, GetHeight = function() return 480 end,
                GetCurrent = function() return 1 end}
        end,
        UnloadTexture = function() app.unloads = app.unloads + 1 end,
    }
    env.ClickGUI = {
        AddTab = function(title, callback) assert(title == "Vehicle Collector"); app.render = callback end,
        RemoveTab = function() app.removed = true end,
    }
    env.eLuaEvent = {ON_UNLOAD = 1}
    env.EventMgr = {RegisterHandler = function(_, fn) app.unload = fn end}
    assert(loadfile(scriptPath, "t", env))()
    function app:frame()
        self.text, self.buttons = {}, {}
        self.render()
        return table.concat(self.text, "\n")
    end
    function app:flush()
        while #self.jobs > 0 do table.remove(self.jobs, 1)() end
    end
    function app:click(label, defer)
        self.target = label
        self:frame()
        assert(self.target == nil, "Button not available: " .. label .. "\n" .. table.concat(self.text, "\n"))
        if not defer then self:flush() end
    end
    return app
end

local function test(name, fn)
    local ok, err = pcall(fn)
    if not ok then error("FAIL: " .. name .. "\n" .. tostring(err), 0) end
    tests = tests + 1
    print("PASS: " .. name)
end

test("fresh collection persists across restart", function()
    local a = boot()
    contains(a.files[primary], "queue=" .. initialQueue)
    assert(a.files[primary] == a.files[backup])
    local before = a.files[primary]
    local b = boot(a.files)
    contains(b:frame(), "Saved progress restored")
    assert(before == b.files[primary])
end)

test("skip order and owned progress survive restart", function()
    local a = boot()
    a:click("Skip to End")
    a:click("Collect Next Vehicle")
    assert(a.spawns == 1 and a.conversions == 1)
    a:click("Confirm Saved (verified in garage)")
    local b = boot(a.files)
    contains(b.files[primary], "queue=banshee,bullet,cheetah,adder\nowned=autarch\npending=\n")
    contains(b:frame(), "Next: Bravado Banshee")
end)

test("unresolved attempt blocks further collection across restart", function()
    local a = boot()
    a:click("Collect Next Vehicle")
    local b = boot(a.files)
    contains(b:frame(), "Unresolved: Truffade Adder")
    assert(not b.buttons["Collect Next Vehicle"] and not b.buttons["Reset local progress"])
    b:click("Confirm Not Saved (verified absent)")
    b:click("Collect Next Vehicle")
    assert(b.spawns == 1)
end)

test("already owned and requeue require confirmation without spawning", function()
    local a = boot()
    local before = a.files[primary]
    a:click("Already Owned")
    assert(a.files[primary] == before)
    a:click("Cancel")
    assert(a.files[primary] == before)
    a:click("Already Owned")
    a:click("Confirm action")
    contains(a.files[primary], "owned=adder\n")
    a:click("Requeue Truffade Adder")
    a:click("Confirm action")
    contains(a.files[primary], "queue=autarch,banshee,bullet,cheetah,adder\nowned=\n")
    assert(a.spawns == 0)
end)

test("reset keeps a restorable copy and cancellation does nothing", function()
    local a = boot()
    a:click("Skip to End")
    local before = a.files[primary]
    a:click("Reset local progress")
    a:click("Cancel")
    assert(a.files[primary] == before and not a.files[resetBackup])
    a:click("Reset local progress")
    a:click("Confirm action")
    assert(a.files[resetBackup] == before)
    contains(a.files[primary], "queue=" .. initialQueue)
    assert(a.spawns == 0)
end)

test("reset refuses to proceed if its backup cannot be written", function()
    local a = boot(nil, {failWrite = resetBackup})
    local before = a.files[primary]
    a:click("Reset local progress")
    a:click("Confirm action")
    assert(a.files[primary] == before)
    contains(a:frame(), "Could not back up progress")
end)

test("legacy import preserves progress, pending and original file", function()
    local data = "VC1\r\nqueue=autarch,banshee,bullet,cheetah\r\nowned=adder\r\npending=autarch\r\n"
    local a = boot({[legacy] = data})
    contains(a.files[primary], "owned=adder\npending=autarch\n")
    assert(a.files[legacy] == data)
    contains(a:frame(), "Unresolved: Overflod Autarch")
end)

for _, bad in ipairs({",adder,autarch,banshee,bullet,cheetah", "adder,,autarch,banshee,bullet,cheetah",
    "adder,autarch,banshee,bullet,cheetah,", "adder,adder,banshee,bullet,cheetah", "adder,autarch,banshee,bullet", "adder,autarch,banshee,bullet,unknown"}) do
    test("reject malformed legacy queue: " .. bad, function()
        local data = "VC1\nqueue=" .. bad .. "\nowned=\npending=\n"
        local a = boot({[legacy] = data})
        contains(a:frame(), "COLLECTION PAUSED")
        assert(not a.files[primary] and a.files[legacy] == data)
    end)
end

test("corrupt snapshots are never silently reset or reimported", function()
    local files = {[primary] = "broken", [backup] = "broken", [legacy] = "VC1\nqueue=" .. initialQueue .. "\nowned=\npending=\n"}
    local a = boot(files)
    contains(a:frame(), "No valid snapshot")
    assert(files[primary] == "broken" and files[backup] == "broken")
    a:click("Scan features / export report")
    contains(a:frame(), "COLLECTION PAUSED")
    assert(not a.buttons["Collect Next Vehicle"])
end)

test("single surviving snapshot requires explicit recovery review", function()
    local a = boot()
    a:click("Collect Next Vehicle")
    a.files[primary] = "broken"
    local b = boot(a.files)
    contains(b:frame(), "Only one valid snapshot")
    assert(not b.buttons["Collect Next Vehicle"])
    b:click("Review recovery")
    b:click("Confirm action")
    assert(b.files[primary] == b.files[backup])
    contains(b:frame(), "Unresolved: Truffade Adder")
    assert(b.spawns == 0)
end)

test("missing snapshot also requires review", function()
    local a = boot()
    a.files[backup] = nil
    local b = boot(a.files)
    contains(b:frame(), "Only one valid snapshot")
end)

test("failure between snapshot writes prevents spawn and restores newer pending revision", function()
    local a = boot()
    a.config.failWrite = primary
    a:click("Collect Next Vehicle")
    assert(a.spawns == 0 and a.conversions == 0)
    contains(a:frame(), "State save failed")
    local b = boot(a.files)
    contains(b:frame(), "Unresolved: Truffade Adder")
    b:click("Confirm Not Saved (verified absent)")
    assert(b.files[primary] == b.files[backup])
end)

test("failed read-back prevents spawn", function()
    local a = boot()
    a.config.corruptWrite = backup
    a:click("Collect Next Vehicle")
    assert(a.spawns == 0)
    contains(a:frame(), "State save failed")
end)

test("initial save and file existence errors fail closed", function()
    local a = boot(nil, {failWrite = backup})
    contains(a:frame(), "COLLECTION PAUSED")
    assert(not a.buttons["Collect Next Vehicle"])
    local b = boot(nil, {existError = true})
    contains(b:frame(), "COLLECTION PAUSED")
end)

for _, flag in ipairs({"noFeature", "duplicateFeature"}) do
    test(flag .. " prevents spawning", function()
        local a = boot(nil, {[flag] = true})
        local before = a.files[primary]
        a:click("Collect Next Vehicle")
        assert(a.spawns == 0 and before == a.files[primary])
    end)
end

test("non-button feature is rejected; untranslated name supports localization", function()
    local a = boot(nil, {featureType = 2})
    a:click("Collect Next Vehicle")
    assert(a.spawns == 0)
    local b = boot(nil, {localized = true})
    b:click("Collect Next Vehicle")
    assert(b.conversions == 1)
end)

test("missing player does not create a pending attempt", function()
    local a = boot(nil, {noPed = true})
    local before = a.files[primary]
    a:click("Collect Next Vehicle")
    assert(a.spawns == 0 and before == a.files[primary])
end)

for _, flag in ipairs({"spawnFail", "spawnError", "wrongVehicle", "wrongModel", "noVehicle", "conversionError"}) do
    test(flag .. " preserves pending and does not confirm ownership", function()
        local a = boot(nil, {[flag] = true})
        a:click("Collect Next Vehicle")
        assert(a.conversions == 0)
        contains(a.files[primary], "owned=\npending=adder\n")
        contains(a:frame(), "Unresolved: Truffade Adder")
    end)
end

test("conversion disappearing after spawn remains unresolved", function()
    local a = boot(nil, {onYield = function(app) app.config.noFeature = true end})
    a:click("Collect Next Vehicle")
    assert(a.spawns == 1 and a.conversions == 0)
    contains(a.files[primary], "pending=adder")
end)

test("job lock prevents duplicate clicks and recovers from scheduler errors", function()
    local a = boot()
    a:click("Collect Next Vehicle", true)
    contains(a:frame(), "Working...")
    assert(not a.buttons["Collect Next Vehicle"] and #a.jobs == 1)
    a:flush()
    assert(a.spawns == 1)
    local b = boot(nil, {queueError = true})
    b:click("Collect Next Vehicle")
    contains(b:frame(), "Could not queue action")
    b.config.queueError = false
    b:click("Collect Next Vehicle")
    assert(b.conversions == 1)
end)

test("logger errors do not strand jobs", function()
    local a = boot(nil, {logError = true, spawnFail = true})
    a:click("Collect Next Vehicle")
    a:click("Confirm Not Saved (verified absent)")
    a:frame()
    assert(a.buttons["Collect Next Vehicle"])
end)

test("unload during seat wait prevents conversion", function()
    local a = boot(nil, {onYield = function(app) app.unload() end})
    a:click("Collect Next Vehicle")
    assert(a.removed and a.conversions == 0)
    contains(a.files[primary], "pending=adder")
end)

test("unload cancels queued game work", function()
    local a = boot()
    a:click("Collect Next Vehicle", true)
    a.unload()
    a:flush()
    assert(a.spawns == 0)
end)

test("preview can be installed and reloaded without restarting", function()
    local a = boot()
    a:frame()
    assert(a.loads == 0)
    a.files[root .. "\\Lua\\VehicleCollectorImages\\adder.png"] = "image"
    a:click("Reload previews")
    a:frame()
    assert(a.loads == 1 and a.images == 1)
    a.unload()
    assert(a.unloads == 1)
end)

test("nested preview layout and vector coordinates render", function()
    local a = boot({[root .. "\\Lua\\VehicleCollector\\VehicleCollectorImages\\adder.png"] = "image"}, {vectorCoordinates = true})
    a:frame()
    assert(a.images == 1)
end)

test("broken previews keep controls available and do not retry every frame", function()
    local a = boot({[root .. "\\VehicleCollectorImages\\adder.png"] = "image"}, {previewError = true})
    a:frame()
    assert(a.buttons["Collect Next Vehicle"])
    a:frame()
    assert(a.loads == 1 and a.unloads == 1)
    a.config.previewError = false
    a:click("Reload previews")
    a:frame()
    assert(a.loads == 2 and a.images == 1)
end)

test("feature reports are separate from the event log", function()
    local a = boot()
    a:click("Scan features / export report")
    local before = a.files[report]
    contains(before, "Unique button found")
    a:click("Skip to End")
    assert(a.files[report] == before)
end)

test("completed collection stays complete after restart", function()
    local a = boot()
    for _ = 1, 5 do
        a:click("Already Owned")
        a:click("Confirm action")
    end
    local b = boot(a.files)
    contains(b:frame(), "Collection complete")
    assert(not b.buttons["Collect Next Vehicle"] and not b.buttons["Skip to End"])
end)

test("checksum rejects structurally valid tampering", function()
    local a = boot()
    local tampered = a.files[primary]:gsub("pending=\n", "pending=adder\n")
    a.files[primary], a.files[backup] = tampered, tampered
    local b = boot(a.files)
    contains(b:frame(), "State checksum mismatch")
    assert(not b.buttons["Collect Next Vehicle"])
end)

test("conflicting valid snapshots at the same revision pause collection", function()
    local a, b = boot(), boot()
    a:click("Skip to End")
    b:click("Collect Next Vehicle")
    local main, second = a.files[primary], b.files[backup]
    local c = boot({[primary] = main, [backup] = second})
    contains(c:frame(), "Conflicting state snapshots")
    assert(c.files[primary] == main and c.files[backup] == second)
end)

test("newer primary wins over an older valid backup", function()
    local a = boot()
    local old = a.files[backup]
    a:click("Skip to End")
    a.files[backup] = old
    local b = boot(a.files)
    contains(b:frame(), "Next: Overflod Autarch")
end)

test("VC2 snapshots accept Windows line endings", function()
    local a = boot()
    a.files[primary] = a.files[primary]:gsub("\n", "\r\n")
    a.files[backup] = a.files[backup]:gsub("\n", "\r\n")
    local b = boot(a.files)
    contains(b:frame(), "Saved progress restored")
end)

test("unreadable snapshot requires recovery rather than a new collection", function()
    local a = boot()
    a:click("Skip to End")
    local b = boot(a.files, {readError = primary})
    contains(b:frame(), "Only one valid snapshot")
    contains(b:frame(), "Next: Overflod Autarch")
end)

test("failed ownership save stays blocked until newer snapshot is reloaded", function()
    local a = boot()
    a:click("Collect Next Vehicle")
    a.config.failWrite = primary
    a:click("Confirm Saved (verified in garage)")
    contains(a:frame(), "COLLECTION PAUSED")
    assert(not a.buttons["Collect Next Vehicle"])
    local b = boot(a.files)
    contains(b:frame(), "Next: Overflod Autarch")
    contains(b:frame(), "Owned: adder")
end)

print(string.format("\n%d tests passed (mock Cherax, %s).", tests, _VERSION))
