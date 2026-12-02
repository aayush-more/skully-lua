-- Vehicle Collector, v0.1. Cherax 5.53.1 / Enhanced trial.
-- Never selects a garage or overwrites a slot. Confirm actual ownership manually.
local TITLE = "Vehicle Collector Test"
local models = {"adder", "autarch", "banshee", "bullet", "cheetah"}
local valid = {}; for _, m in ipairs(models) do valid[m] = true end
local root = FileMgr.GetMenuRootPath()
local statePath = root .. "\\VehicleCollector_Test_state.txt"
local reportPath = root .. "\\VehicleCollector_Test_report.txt"
local queue, owned, pending = {}, {}, nil
local busy, blocked = false, false
local status = "Ready. Scan features first."
local capacity = 60
local conversionName = "Convert Current Vehicle To PV"
local function say(s)
    status = tostring(s)
    Logger.LogInfo("[VehicleCollector] " .. status)
    pcall(FileMgr.WriteFileContent, reportPath, status .. "\n", true)
end
local function countOwned()
    local n = 0; for _ in pairs(owned) do n = n + 1 end; return n
end
local function encode(q, o, p)
    local collected = {}; for m in pairs(o) do collected[#collected+1] = m end
    table.sort(collected)
    return "VC1\nqueue="..table.concat(q, ",").."\nowned="..table.concat(collected, ",").."\npending="..(p or "").."\n"
end
local function save(q, o, p)
    local data = encode(q,o,p)
    local ok, wrote = pcall(FileMgr.WriteFileContent,statePath,data,false)
    local readOK, actual = pcall(FileMgr.ReadFileContent,statePath)
    if not ok or not wrote or not readOK or actual ~= data then
        blocked=true; say("State write failed; stopped. Do not delete the state file."); return false
    end
    queue, owned, pending = q,o,p
    return true
end
local function loadState()
    if not FileMgr.DoesFileExist(statePath) then
        local q={}; for _,m in ipairs(models) do q[#q+1]=m end
        save(q,{},nil); return
    end
    local data=FileMgr.ReadFileContent(statePath)
    local a,b,c= data:match("^VC1\r?\nqueue=([^\r\n]*)\r?\nowned=([^\r\n]*)\r?\npending=([^\r\n]*)\r?\n$")
    if a==nil then error("Invalid state format") end
    local q,o,seen={},{},{}
    for m in a:gmatch("[^,]+") do
        if not valid[m] or seen[m] then error("Invalid queue") end
        seen[m]=true; q[#q+1]=m
    end
    for m in b:gmatch("[^,]+") do
        if not valid[m] or seen[m] then error("Invalid owned list") end
        seen[m]=true; o[m]=true
    end
    for _,m in ipairs(models) do if not seen[m] then error("Missing model") end end
    if c~="" and c~=q[1] then error("Invalid pending model") end
    queue,owned,pending=q,o,(c~="" and c or nil)
    if pending then status="Unresolved attempt: verify garage before retrying." end
end
local ok,err=pcall(loadState)
if not ok then blocked=true; say("State read failed: "..tostring(err)) end
local function findConversion()
    local f=FeatureMgr.GetFeatureByName(conversionName)
    if f and f:GetName(true)==conversionName and f:GetType()==eFeatureType.Button then return f end
    -- Search translated names, but only accept an exact, unique button match.
    local found, n=nil,0
    for _,item in pairs(FeatureMgr.GetAllFeatures()) do
        local yes,match=pcall(function() return item:GetName(true)==conversionName and item:GetType()==eFeatureType.Button end)
        if yes and match then found=item; n=n+1 end
    end
    if n==1 then return found end
    return nil
end
local function scan()
    local lines={"Cherax vehicle collector feature scan", "Version: "..tostring(Cherax.GetVersion())}
    for _,f in pairs(FeatureMgr.GetAllFeatures()) do
        pcall(function()
            local name=f:GetName(true); local lower=name:lower()
            if lower:find("garage",1,true) or lower:find("personal vehicle",1,true) or lower:find("convert current",1,true) or lower=="vehicles" or lower=="spawn vehicle" or lower=="in vehicle" then
                lines[#lines+1]=name.." | hash="..tostring(f:GetHash()).." | type="..tostring(f:GetType())
                if f:GetType()==eFeatureType.Combo or f:GetType()==eFeatureType.List then
                    local items=f:GetList(); local t={}; for k,v in pairs(items or {}) do t[#t+1]=tostring(k)..":"..tostring(v) end
                    table.sort(t); lines[#lines+1]="  entries: "..table.concat(t," | ")
                end
            end
        end)
    end
    lines[#lines+1]="Exact conversion button found: "..tostring(findConversion()~=nil)
    if not FileMgr.WriteFileContent(reportPath,table.concat(lines,"\n").."\n",false) then error("Could not write report") end
    say("Scan complete. Report: "..reportPath)
end
local function currentModel()
    local v=GTA.GetLocalVehicle()
    if not v or not v.ModelInfo then return nil end
    local m=GTA.GetModelNameFromHash(v.ModelInfo.Model)
    if type(m)=="string" then return m:lower() end
    return nil
end
local function collect()
    if blocked or pending or not queue[1] or countOwned()>=capacity then return end
    local f=findConversion()
    if not f then say("Conversion button not accessible. Run Scan and upload report. No vehicle spawned."); return end
    local m=queue[1]
    if not save(queue,owned,m) then return end
    say("Attempt started: "..m)
    local h=GTA.SpawnVehicleForPlayer(m,GTA.GetLocalPlayerId(),6.0)
    if not h or h==0 then error("Spawn failed; attempt remains unresolved") end
    local ped=Natives.InvokeInt(0xD80958FC74E988A6)
    if not ped or ped==0 then error("No local ped") end
    Natives.InvokeVoid(0xF75B0D629E1C063D,ped,h,-1)
    local correct=false
    for i=1,15 do
        Script.Yield(100)
        if currentModel()==m then correct=true; break end
    end
    if not correct then error("Could not verify seated model; no conversion requested") end
    f=findConversion()
    if not f then error("Conversion button disappeared") end
    say("Seated in "..m.."; requesting PV conversion. Select an EMPTY garage slot manually.")
    f:TriggerCallback()
    say("Conversion requested, NOT verified. Check garage, then Confirm Saved or Confirm Not Saved.")
end
local function skip()
    if blocked or pending or #queue<2 then return end
    local q={}; for i=2,#queue do q[#q+1]=queue[i] end; q[#q+1]=queue[1]
    local m=queue[1]; if save(q,owned,nil) then say("Skipped "..m.." to end of queue") end
end
local function confirm()
    if blocked or not pending or pending~=queue[1] then return end
    local q,o={},{}; for i=2,#queue do q[#q+1]=queue[i] end
    for m in pairs(owned) do o[m]=true end; o[pending]=true
    local m=pending; if save(q,o,nil) then say("Manually confirmed saved: "..m) end
end
local function notSaved()
    if blocked or not pending then return end
    if save(queue,owned,nil) then say("Manually confirmed not saved. Model remains at front of queue.") end
end
local function job(fn)
    if busy then return end
    busy=true
    local ok,e=pcall(Script.QueueJob,function()
        local success,why=pcall(fn)
        if not success then say("ERROR: "..tostring(why)) end
        busy=false
    end)
    if not ok then busy=false; say("Could not queue job: "..tostring(e)) end
end
local function render()
    ImGui.Text("Vehicle Collector v0.1 - 5 model trial")
    ImGui.Text("Collected: "..countOwned().." / "..#models.." | Capacity: "..capacity)
    ImGui.Text("Next: "..(queue[1] or "Trial complete"))
    ImGui.TextWrapped(status)
    if ImGui.Button("Scan features / export report") and not busy then job(scan) end
    if not blocked and not busy then
        if pending then
            ImGui.TextWrapped("Unresolved: "..pending..". Verify actual garage ownership before selecting either option.")
            if ImGui.Button("Confirm Saved (verified in garage)") then job(confirm) end
            if ImGui.Button("Confirm Not Saved (verified absent)") then job(notSaved) end
        elseif queue[1] then
            if ImGui.Button("Collect Next Vehicle") then job(collect) end
            if #queue>1 and ImGui.Button("Skip Vehicle") then job(skip) end
        end
    end
    ImGui.Separator(); ImGui.Text("Queue: "..table.concat(queue,", "))
    ImGui.TextWrapped("Report: "..reportPath)
end
ClickGUI.AddTab(TITLE,render)
EventMgr.RegisterHandler(eLuaEvent.ON_UNLOAD,function() pcall(ClickGUI.RemoveTab,TITLE) end)
Logger.LogInfo("[VehicleCollector] Loaded v0.1. Report: "..reportPath)
