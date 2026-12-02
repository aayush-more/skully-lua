-- Vehicle Collector v0.3.0. Five-model trial for Cherax / GTA V Enhanced.
-- Local progress is a manual record, not a live garage inventory.
local VERSION, TITLE = "0.3.0", "Vehicle Collector"
local models = {"adder", "autarch", "banshee", "bullet", "cheetah"}
local names = {
    adder = "Truffade Adder", autarch = "Overflod Autarch", banshee = "Bravado Banshee",
    bullet = "Vapid Bullet", cheetah = "Grotti Cheetah",
}
local root = FileMgr.GetMenuRootPath()
local statePath = root .. "\\VehicleCollector_state.txt"
local backupPath = root .. "\\VehicleCollector_state.backup.txt"
local legacyPath = root .. "\\VehicleCollector_Test_state.txt"
local resetPath = root .. "\\VehicleCollector_before_reset.txt"
local reportPath = root .. "\\VehicleCollector_report.txt"
local logPath = root .. "\\VehicleCollector_log.txt"
local conversionName = "Convert Current Vehicle To PV"
local queue, owned, pending, revision = {}, {}, nil, 0
local busy, stopped, blockedReason, recovery, confirmation = false, false, nil, nil, nil
local status = "Ready. Scan features before collecting."

local function copyList(list)
    local result = {}
    for i, value in ipairs(list) do result[i] = value end
    return result
end

local function ownedList(collection)
    local result = {}
    for _, model in ipairs(models) do
        if collection[model] then result[#result + 1] = model end
    end
    return result
end

local function say(message)
    status = tostring(message)
    -- Logging is best effort; a logger failure must never strand the job lock.
    pcall(Logger.LogInfo, "[VehicleCollector] " .. status)
    pcall(FileMgr.WriteFileContent, logPath, status .. "\n", true)
end

local function checksum(data)
    local a, b = 1, 0
    for i = 1, #data do
        a = (a + data:byte(i)) % 65521
        b = (b + a) % 65521
    end
    return string.format("%08x", b * 65536 + a)
end

local function encode(q, o, p, rev)
    local body = "VC2\nrevision=" .. rev .. "\nqueue=" .. table.concat(q, ",")
        .. "\nowned=" .. table.concat(ownedList(o), ",") .. "\npending=" .. (p or "") .. "\n"
    return body .. "checksum=" .. checksum(body) .. "\n"
end

local function decode(data, legacy)
    assert(type(data) == "string", "State is unreadable")
    data = data:gsub("\r\n", "\n")
    local qText, oText, p, rev
    if legacy then
        qText, oText, p = data:match("^VC1\nqueue=([^\n]*)\nowned=([^\n]*)\npending=([^\n]*)\n$")
        rev = 0
    else
        local body, digest = data:match("^(VC2\n.*\n)checksum=([0-9a-f]+)\n$")
        assert(body and #digest == 8 and checksum(body) == digest, "State checksum mismatch")
        local r
        r, qText, oText, p = body:match("^VC2\nrevision=(%d+)\nqueue=([^\n]*)\nowned=([^\n]*)\npending=([^\n]*)\n$")
        rev = tonumber(r)
        assert(rev and rev >= 1 and rev <= 2147483647, "Invalid revision")
    end
    assert(qText ~= nil, "Invalid state format")
    local q, o, seen = {}, {}, {}
    local function parse(text, isOwned)
        if text == "" then return end
        assert(not text:find("^,") and not text:find(",$") and not text:find(",,", 1, true), "Empty model in state")
        for model in text:gmatch("[^,]+") do
            assert(names[model] and not seen[model], "Unknown or duplicate model: " .. model)
            seen[model] = true
            if isOwned then o[model] = true else q[#q + 1] = model end
        end
    end
    parse(qText, false)
    parse(oText, true)
    for _, model in ipairs(models) do assert(seen[model], "Missing model: " .. model) end
    assert(p == "" or p == q[1], "Pending model must be first in queue")
    return {queue = q, owned = o, pending = p ~= "" and p or nil, revision = rev}
end

local function writeVerified(path, data)
    local ok, err = pcall(function()
        assert(FileMgr.WriteFileContent(path, data, false), "Write rejected")
        local actual = FileMgr.ReadFileContent(path)
        assert(type(actual) == "string" and actual:gsub("\r\n", "\n") == data, "Read-back mismatch")
    end)
    return ok, err
end

local function applyState(state)
    queue, owned, pending, revision = state.queue, state.owned, state.pending, state.revision
end

local function save(q, o, p)
    local data = encode(q, o, p, revision + 1)
    -- Both snapshots contain the new state before any game action is allowed.
    -- A crash between writes leaves two valid revisions; load selects the newer.
    for _, path in ipairs({backupPath, statePath}) do
        local ok, err = writeVerified(path, data)
        if not ok then
            blockedReason = "State save failed. Stop and reload the script before continuing. Keep both state files."
            recovery = nil
            say(blockedReason .. " " .. tostring(err))
            return false
        end
    end
    applyState({queue = q, owned = o, pending = p, revision = revision + 1})
    return true
end

local function readSnapshot(path, legacy)
    local ok, result = pcall(function()
        if not FileMgr.DoesFileExist(path) then return nil end
        return decode(FileMgr.ReadFileContent(path), legacy)
    end)
    if not ok then return nil, tostring(result) end
    return result
end

local function loadState()
    local main, mainError = readSnapshot(statePath)
    local backup, backupError = readSnapshot(backupPath)
    if main and backup then
        if main.revision == backup.revision then
            assert(encode(main.queue, main.owned, main.pending, main.revision)
                == encode(backup.queue, backup.owned, backup.pending, backup.revision), "Conflicting state snapshots")
        end
        applyState(main.revision >= backup.revision and main or backup)
        status = pending and "Unresolved attempt restored. Check your garage before confirming."
            or "Saved progress restored. Ready to continue."
    elseif main or backup then
        recovery = main or backup
        applyState(recovery)
        blockedReason = "Only one valid snapshot remains. Review all five models in your garage before accepting recovery."
    elseif mainError or backupError then
        error("No valid snapshot. Preserve the files and restore a known-good backup. " .. (mainError or backupError))
    else
        local old, oldError = readSnapshot(legacyPath, true)
        assert(not oldError, "Legacy state is invalid: " .. tostring(oldError))
        if old then
            applyState(old)
            if save(queue, owned, pending) then say("Trial progress imported; legacy file kept unchanged.") end
        elseif save(copyList(models), {}, nil) then
            say("New collection ready. Scan features, then collect one vehicle at a time.")
        end
    end
end

local loaded, loadError = pcall(loadState)
if not loaded then
    blockedReason = "State read failed. " .. tostring(loadError)
    say(blockedReason)
end

local function findConversion()
    local found, matches = nil, 0
    -- Always enumerate: GetFeatureByName can hide ambiguous duplicates.
    for _, feature in pairs(FeatureMgr.GetAllFeatures()) do
        local ok, match = pcall(function()
            return feature:GetType() == eFeatureType.Button
                and (feature:GetName(false) == conversionName or feature:GetName(true) == conversionName)
        end)
        if ok and match then found, matches = feature, matches + 1 end
    end
    if matches == 1 then return found end
    return nil, matches == 0 and "Conversion button was not found" or "Multiple conversion buttons matched"
end

local function scan()
    local lines = {"Vehicle Collector v" .. VERSION, "Cherax: " .. tostring(Cherax.GetVersion()),
        "Revision: " .. revision, "Pending: " .. (pending or "none"),
        "Queue: " .. table.concat(queue, ","), "Owned: " .. table.concat(ownedList(owned), ","),
        "State: " .. statePath, "Backup: " .. backupPath, "Blocked: " .. (blockedReason or "no")}
    local features = {}
    for _, feature in pairs(FeatureMgr.GetAllFeatures()) do
        pcall(function()
            local name = feature:GetName(false)
            local lower = name:lower()
            if lower:find("garage", 1, true) or lower:find("personal vehicle", 1, true)
                or lower:find("convert current", 1, true) then
                features[#features + 1] = name .. " | translated=" .. feature:GetName(true)
                    .. " | hash=" .. tostring(feature:GetHash()) .. " | type=" .. tostring(feature:GetType())
            end
        end)
    end
    table.sort(features)
    for _, line in ipairs(features) do lines[#lines + 1] = line end
    local feature, reason = findConversion()
    lines[#lines + 1] = "Conversion: " .. (feature and "Unique button found" or reason)
    local ok, err = writeVerified(reportPath, table.concat(lines, "\n") .. "\n")
    assert(ok, "Report write failed: " .. tostring(err))
    say("Scan complete. " .. (feature and "Conversion button available." or reason .. ". No vehicle spawned."))
end

local function currentModel()
    local vehicle = GTA.GetLocalVehicle()
    if not vehicle or not vehicle.ModelInfo then return nil end
    local model = GTA.GetModelNameFromHash(vehicle.ModelInfo.Model)
    return type(model) == "string" and model:lower() or nil
end

local function canChange()
    return not blockedReason and not stopped and not pending
end

local function collect()
    if not canChange() or not queue[1] then return end
    local feature, reason = findConversion()
    if not feature then say(reason .. ". Run Scan features. No vehicle spawned."); return end
    local ped = Natives.InvokeInt(0xD80958FC74E988A6) -- PLAYER_PED_ID
    assert(ped and ped ~= 0, "Local player is unavailable; no vehicle spawned")
    local model = queue[1]
    if not save(queue, owned, model) then return end
    say("Attempt started: " .. names[model])
    local handle = GTA.SpawnVehicleForPlayer(model, GTA.GetLocalPlayerId(), 6.0)
    assert(handle and handle ~= 0, "Spawn failed; attempt remains unresolved")
    Natives.InvokeVoid(0xF75B0D629E1C063D, ped, handle, -1) -- SET_PED_INTO_VEHICLE
    local function seated()
        return not stopped and Natives.InvokeInt(0xD80958FC74E988A6) == ped
            and Natives.InvokeInt(0xBB40DD2270B65366, handle, -1, false) == ped -- GET_PED_IN_VEHICLE_SEAT
            and currentModel() == model
    end
    local correct = false
    for _ = 1, 20 do
        Script.Yield(100)
        if stopped then return end
        if seated() then correct = true; break end
    end
    assert(correct, "Could not verify driver seat in the spawned vehicle; no conversion requested")
    feature, reason = findConversion()
    assert(feature, reason)
    assert(seated(), "Vehicle changed before conversion; attempt remains unresolved")
    say("Requesting conversion for " .. names[model] .. ". Select an EMPTY garage slot manually.")
    feature:TriggerCallback()
    say("Conversion requested. Verify garage ownership, then Confirm Saved or Confirm Not Saved.")
end

local function markOwned(model)
    if blockedReason or stopped or model ~= queue[1] then return end
    if pending and pending ~= model then return end
    local q, o = {}, {}
    for i = 2, #queue do q[#q + 1] = queue[i] end
    for m in pairs(owned) do o[m] = true end
    o[model] = true
    if save(q, o, nil) then say("Manually confirmed owned: " .. names[model]) end
end

local function notSaved()
    if blockedReason or stopped or not pending then return end
    if save(queue, owned, nil) then say("Confirmed absent. Vehicle remains next; retry when ready.") end
end

local function skip()
    if not canChange() or #queue < 2 then return end
    local q = copyList(queue)
    local model = table.remove(q, 1)
    q[#q + 1] = model
    if save(q, owned, nil) then say("Moved " .. names[model] .. " to the end of the queue.") end
end

local function requeue(model)
    if not canChange() or not owned[model] then return end
    local q, o = copyList(queue), {}
    for m in pairs(owned) do if m ~= model then o[m] = true end end
    q[#q + 1] = model
    if save(q, o, nil) then say("Returned " .. names[model] .. " to the queue.") end
end

local function reset()
    if not canChange() then return end
    local ok, err = writeVerified(resetPath, encode(queue, owned, pending, revision))
    assert(ok, "Could not back up progress before reset: " .. tostring(err))
    if save(copyList(models), {}, nil) then say("Local progress reset. Your in-game vehicles were not changed.") end
end

local function recover()
    if not recovery or stopped then return end
    if save(queue, owned, pending) then
        recovery, blockedReason = nil, nil
        say("Snapshot recovered. Reconcile the owned list with your garage before collecting.")
    end
end

local function job(fn)
    if busy or stopped then return end
    busy = true
    local ok, err = pcall(Script.QueueJob, function()
        local success, why = pcall(function() if not stopped then fn() end end)
        busy = false
        if not success then say("ERROR: " .. tostring(why)) end
    end)
    if not ok then busy = false; say("Could not queue action: " .. tostring(err)) end
end

-- Images are optional and local. Missing/broken previews never hide the controls.
local previewCache = {}
local function unloadPreviews()
    for _, entry in pairs(previewCache) do
        if type(entry) == "table" then pcall(Texture.UnloadTexture, entry.id) end
    end
    previewCache = {}
end

local function previewXY(a, b)
    if type(a) == "number" and type(b) == "number" then return a, b end
    if a ~= nil then
        local ok, x, y = pcall(function() return a.x, a.y end)
        if ok and type(x) == "number" and type(y) == "number" then return x, y end
    end
    error("Unexpected ImGui coordinate return")
end

local function getPreview(model)
    if previewCache[model] ~= nil then return previewCache[model] end
    local paths = {
        root .. "\\Lua\\VehicleCollector\\VehicleCollectorImages\\" .. model .. ".png",
        root .. "\\Lua\\VehicleCollectorImages\\" .. model .. ".png",
        root .. "\\VehicleCollectorImages\\" .. model .. ".png",
    }
    for _, path in ipairs(paths) do
        if FileMgr.DoesFileExist(path) then
            local id = Texture.LoadTexture(path)
            if id then
                -- Track before inspection so errors still allow cleanup.
                previewCache[model] = {id = id}
                if Texture.IsTextureValid(id) then return previewCache[model] end
                pcall(Texture.UnloadTexture, id)
                previewCache[model] = nil
            end
        end
    end
    previewCache[model] = false
    return false
end

local function drawPreview(model)
    if not model then return end
    local ok, why = pcall(function()
        local entry = getPreview(model)
        if not entry then
            ImGui.TextWrapped("Optional preview missing. Run DownloadPreviewImages.cmd, then click Reload previews.")
            return
        end
        local texture = Texture.GetTexture(entry.id)
        if not texture then ImGui.Text("Preview unavailable."); return end
        local tw, th = texture:GetWidth(), texture:GetHeight()
        if not tw or not th or tw <= 0 or th <= 0 then ImGui.Text("Preview loading..."); return end
        local available = previewXY(ImGui.GetContentRegionAvail())
        local width = math.min(380, available, 220 * tw / th)
        if width < 32 then return end
        local height = width * th / tw
        local x, y = previewXY(ImGui.GetCursorScreenPos())
        if not pcall(ImGui.Dummy, width, height) then ImGui.Dummy(V2.New(width, height)) end
        ImGui.AddImage(texture:GetCurrent(), x, y, x + width, y + height)
    end)
    if not ok then
        local entry = previewCache[model]
        if type(entry) == "table" then pcall(Texture.UnloadTexture, entry.id) end
        previewCache[model] = false
        ImGui.TextWrapped("Preview unavailable; collection controls still work. Try Reload previews.")
        pcall(Logger.LogInfo, "[VehicleCollector] Preview error: " .. tostring(why))
    end
end

local function button(label, fn)
    if ImGui.Button(label) and not busy and not stopped then job(fn) end
end

local function ask(message, fn)
    confirmation = {message = message, action = fn}
end

local function render()
    ImGui.Text("Vehicle Collector | v" .. VERSION .. " | Five-model trial")
    ImGui.Text("Confirmed owned: " .. #ownedList(owned) .. " / " .. #models .. " | Remaining: " .. #queue)
    ImGui.Text("Next: " .. (queue[1] and names[queue[1]] or "Collection complete"))
    if queue[1] then ImGui.Text("Model: " .. queue[1]) end
    drawPreview(queue[1])
    ImGui.TextWrapped(status)
    if blockedReason then ImGui.TextWrapped("COLLECTION PAUSED: " .. blockedReason) end
    if busy then ImGui.Text("Working... Please wait.") end
    ImGui.Separator()

    if not busy then
        if confirmation then
            ImGui.TextWrapped(confirmation.message)
            button("Confirm action", function()
                local action = confirmation.action
                confirmation = nil
                action()
            end)
            if ImGui.Button("Cancel") and not busy then confirmation = nil end
        elseif recovery then
            ImGui.TextWrapped("A surviving snapshot can be older than the last action. Check every model, including any unresolved attempt.")
            button("Review recovery", function()
                ask("I reviewed all five models in my garage and will reconcile the recovered list before collecting.", recover)
            end)
        elseif not blockedReason then
            if pending then
                ImGui.TextWrapped("Unresolved: " .. names[pending] .. ". Check actual garage ownership before choosing.")
                button("Confirm Saved (verified in garage)", function() markOwned(pending) end)
                button("Confirm Not Saved (verified absent)", notSaved)
            else
                if queue[1] then
                    button("Collect Next Vehicle", collect)
                    if #queue > 1 then button("Skip to End", skip) end
                    button("Already Owned", function()
                        local model = queue[1]
                        ask("Record " .. names[model] .. " as owned? Confirm only after checking your garage.", function() markOwned(model) end)
                    end)
                else
                    ImGui.TextWrapped("All five models are recorded as owned. Your progress will resume here next time.")
                end
                for _, model in ipairs(ownedList(owned)) do
                    button("Requeue " .. names[model], function()
                        ask("Return " .. names[model] .. " to the end of the queue? Use this after removing it from your garage.", function() requeue(model) end)
                    end)
                end
                button("Reset local progress", function()
                    ask("Reset all five local ownership records? This does not delete in-game vehicles. Current progress will be backed up before reset.", reset)
                end)
            end
        end
        if not confirmation then
            button("Scan features / export report", scan)
            button("Reload previews", unloadPreviews)
        end
    end
    ImGui.Separator()
    ImGui.TextWrapped("Queue: " .. (#queue > 0 and table.concat(queue, ", ") or "empty"))
    ImGui.TextWrapped("Owned: " .. (#ownedList(owned) > 0 and table.concat(ownedList(owned), ", ") or "none"))
    ImGui.TextWrapped("Collect -> choose an empty garage slot -> verify ownership -> confirm. One vehicle per click.")
    ImGui.TextWrapped("State: " .. statePath)
    ImGui.TextWrapped("Report: " .. reportPath)
end

ClickGUI.AddTab(TITLE, render)
EventMgr.RegisterHandler(eLuaEvent.ON_UNLOAD, function()
    stopped = true
    pcall(ClickGUI.RemoveTab, TITLE)
    unloadPreviews()
end)
pcall(Logger.LogInfo, "[VehicleCollector] Loaded v" .. VERSION .. ". State: " .. statePath)
