-- Some executors expose bridge functions in the chunk environment without
-- publishing the same value through _G or getgenv. Capture the direct values
-- first so the scan does not turn an environment lookup difference into a
-- false FAIL.
local directApi={
    getgenv=getgenv,
    loadstring=loadstring,
    setfenv=setfenv,
    getfenv=getfenv,
    identifyexecutor=identifyexecutor,
    newcclosure=newcclosure,
    request=request,
    http_request=http_request,
    queue_on_teleport=queue_on_teleport,
    gethui=gethui,
    readfile=readfile,
    writefile=writefile,
    isfile=isfile,
    fireproximityprompt=fireproximityprompt,
    firetouchinterest=firetouchinterest,
    fireclickdetector=fireclickdetector,
    getconnections=getconnections,
    getrenv=getrenv,
    makefolder=makefolder,
    isfolder=isfolder,
    setclipboard=setclipboard,
    toclipboard=toclipboard,
}

local function valueOf(name)
    local direct=directApi[name]
    if direct~=nil then return direct end
    local ok,v=pcall(function() return _G[name] end)
    if ok and v~=nil then return v end
    local g=_G
    local okEnv,env=pcall(function()
        local f=_G["getgenv"]
        return type(f)=="function" and f() or _G
    end)
    if okEnv and type(env)=="table" then g=env end
    ok,v=pcall(function() return g[name] end)
    return ok and v or nil
end

local ScanConfig={
    FolderName="AZ_SCAN_DATA",
    FilePath="andepzai/az_scan.txt",
    RuntimeSeconds=60,
    MaxLines=4096,
    MaxLineLength=8000,
    MaxWorkspaceText=200000,
    MaxFileText=1000000,
}
local scanLines={}
local scanCounts={INFO=0,OK=0,FAIL=0,RUNTIME=0}
local scanFolder
local scanLogValue
local scanFileWriter=valueOf("writefile")
local scanFileStatus="writefile unavailable"
local scanClipboardStatus="not attempted"
local scanUi={}
local scanUiConnections={}
local scanFinished=false
local scanUiOk=false
local scanUiMessage="not initialized"
local finalizeScan
local startRuntimeWindow
local runtimeWindowStarted=false
local runtimeDeadline
local flushFile

local function clipText(value,limit)
    local text=tostring(value or "")
    if #text<=limit then return text end
    return string.sub(text,1,math.max(0,limit-32)).."\n...[truncated]"
end

local updateScanUi

local function resolveUiParent()
    local parent
    local gethuiFn=valueOf("gethui")
    if type(gethuiFn)=="function" then pcall(function() parent=gethuiFn() end) end
    if parent and typeof(parent)~="Instance" then parent=nil end
    if not parent then
        pcall(function()
            local players=game:GetService("Players")
            local player=players and players.LocalPlayer
            parent=player and (player:FindFirstChildOfClass("PlayerGui") or player:FindFirstChild("PlayerGui"))
        end)
    end
    if parent and typeof(parent)~="Instance" then parent=nil end
    if not parent then pcall(function() parent=game:GetService("CoreGui") end) end
    if parent and typeof(parent)~="Instance" then parent=nil end
    return parent
end

local function createScanLabel(parent,name,position,size,text,color,textSize)
    local label=Instance.new("TextLabel")
    label.Name=name
    label.Position=position
    label.Size=size
    label.BackgroundTransparency=1
    label.Text=tostring(text or "")
    label.TextColor3=color
    label.TextSize=textSize
    label.Font=Enum.Font.Gotham
    label.TextXAlignment=Enum.TextXAlignment.Left
    label.TextYAlignment=Enum.TextYAlignment.Top
    label.TextWrapped=true
    label.Parent=parent
    return label
end

local function initializeScanUi()
    for _,connection in ipairs(scanUiConnections) do
        pcall(function() connection:Disconnect() end)
    end
    scanUiConnections={}
    local ok,parent=pcall(resolveUiParent)
    if not ok or not parent then return false,"no UI parent" end
    local okCreate,gui=pcall(function()
        local old=parent:FindFirstChild("AZ_SCAN_UI")
        if old then old:Destroy() end
        local screen=Instance.new("ScreenGui")
        screen.Name="AZ_SCAN_UI"
        screen.ResetOnSpawn=false
        screen.IgnoreGuiInset=true
        screen.DisplayOrder=9999
        screen.Parent=parent

        local frame=Instance.new("Frame")
        frame.Name="Panel"
        frame.Position=UDim2.new(0,20,0,120)
        frame.Size=UDim2.fromOffset(410,205)
        frame.BackgroundColor3=Color3.fromRGB(18,22,30)
        frame.BackgroundTransparency=0.06
        frame.BorderSizePixel=0
        frame.Active=true
        frame.Parent=screen

        local userInputService=game:GetService("UserInputService")
        local dragging=false
        local dragStart
        local startPosition
        local dragInput
        local function connect(signal,callback)
            local okConnection,connection=pcall(function() return signal:Connect(callback) end)
            if okConnection and connection then
                scanUiConnections[#scanUiConnections+1]=connection
            end
        end
        local function updateDrag(input)
            if not dragging or not dragStart or not startPosition then return end
            local delta=input.Position-dragStart
            frame.Position=UDim2.new(startPosition.X.Scale,startPosition.X.Offset+delta.X,
                startPosition.Y.Scale,startPosition.Y.Offset+delta.Y)
        end
        connect(frame.InputBegan,function(input)
            if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
                dragging=true
                dragStart=input.Position
                startPosition=frame.Position
                dragInput=input
            end
        end)
        connect(frame.InputChanged,function(input)
            if input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch then
                dragInput=input
            end
        end)
        connect(userInputService.InputChanged,function(input)
            if dragging and (input.UserInputType==Enum.UserInputType.MouseMovement or input==dragInput) then
                updateDrag(input)
            end
        end)
        connect(userInputService.InputEnded,function(input)
            if input==dragInput or input.UserInputType==Enum.UserInputType.MouseButton1 then
                dragging=false
                dragInput=nil
            end
        end)
        connect(screen.Destroying,function()
            for _,connection in ipairs(scanUiConnections) do
                pcall(function() connection:Disconnect() end)
            end
            scanUiConnections={}
        end)

        local corner=Instance.new("UICorner")
        corner.CornerRadius=UDim.new(0,8)
        corner.Parent=frame

        local title=createScanLabel(frame,"Title",UDim2.fromOffset(14,10),UDim2.new(1,-28,0,24),"Andepzai Full Scan",Color3.fromRGB(235,240,255),17)
        title.Font=Enum.Font.GothamBold
        local status=createScanLabel(frame,"Status",UDim2.fromOffset(14,40),UDim2.new(1,-28,0,24),"STARTING",Color3.fromRGB(115,210,255),14)
        status.Font=Enum.Font.GothamBold
        local summary=createScanLabel(frame,"Summary",UDim2.fromOffset(14,70),UDim2.new(1,-28,0,22),"OK: 0 | FAIL: 0 | RUNTIME: 0",Color3.fromRGB(200,210,225),13)
        local latest=createScanLabel(frame,"Latest",UDim2.fromOffset(14,99),UDim.new(1,-28,0,48),"Waiting for checks...",Color3.fromRGB(220,225,235),12)
        local hint=createScanLabel(frame,"Hint",UDim2.fromOffset(14,154),UDim2.new(1,-28,0,38),"Run the main script while this panel is visible; previous errors are imported when available.",Color3.fromRGB(155,165,185),11)
        scanUi={Gui=screen,Panel=frame,Status=status,Summary=summary,Latest=latest,Hint=hint}
        return screen
    end)
    if not okCreate or not gui then return false,"UI creation failed" end
    return true,"UI.parent -> "..tostring(parent:GetFullName())
end

updateScanUi=function(kind,text)
    if not scanUi.Status then return end
    local remaining=""
    if not scanFinished and runtimeWindowStarted and runtimeDeadline then
        remaining=" | "..tostring(math.max(0,math.ceil(runtimeDeadline-os.clock()))).."s"
    end
    scanUi.Status.Text=(scanFinished and "DONE" or "SCANNING")..remaining
    scanUi.Status.TextColor3=(kind=="FAIL" or kind=="RUNTIME") and Color3.fromRGB(255,125,125) or Color3.fromRGB(115,210,255)
    scanUi.Summary.Text="OK: "..tostring(scanCounts.OK or 0).." | FAIL: "..tostring(scanCounts.FAIL or 0).." | RUNTIME: "..tostring(scanCounts.RUNTIME or 0)
    scanUi.Latest.Text=clipText(tostring(text or ""),520)
    if scanFinished then
        scanUi.Hint.Text="Scan complete. Gửi andepzai/az_scan.txt hoặc copy Workspace.AZ_SCAN_DATA.Log."
    elseif scanUiMessage~="" then
        scanUi.Hint.Text=scanUiMessage
    end
end

local function setOwnedAttribute(instance,key,value)
    pcall(function() instance:SetAttribute(key,value) end)
end

local function makeScanValue(parent,name,value)
    local ok,instance=pcall(function()
        local current=parent:FindFirstChild(name)
        if current and current:IsA("StringValue") then return current end
        if current then current:Destroy() end
        local created=Instance.new("StringValue")
        created.Name=name
        created.Parent=parent
        return created
    end)
    if not ok or not instance then return nil end
    instance.Value=clipText(value,ScanConfig.MaxWorkspaceText)
    setOwnedAttribute(instance,"AZ_SCAN_OWNER",true)
    return instance
end

local function initializeWorkspaceData()
    local ok,workspaceService=pcall(function() return game:GetService("Workspace") end)
    if not ok or not workspaceService then return false,"Workspace unavailable" end
    local okFolder,folder=pcall(function()
        local current=workspaceService:FindFirstChild(ScanConfig.FolderName)
        if current and not current:IsA("Folder") then
            current:Destroy()
            current=nil
        end
        if not current then
            current=Instance.new("Folder")
            current.Name=ScanConfig.FolderName
            current.Parent=workspaceService
        end
        return current
    end)
    if not okFolder or not folder then return false,"cannot create Workspace."..ScanConfig.FolderName end
    scanFolder=folder
    for _,child in ipairs(folder:GetChildren()) do
        local owned=false
        pcall(function() owned=child:GetAttribute("AZ_SCAN_OWNER")==true end)
        if owned then pcall(function() child:Destroy() end) end
    end
    makeScanValue(folder,"Metadata","Andepzai full scan; entries are StringValue children")
    scanLogValue=makeScanValue(folder,"Log","")
    return true,"Workspace."..ScanConfig.FolderName
end

local workspaceOk,workspaceMessage=initializeWorkspaceData()
if workspaceOk then
    scanFileStatus="pending"
end

local function prepareFileWriter()
    if type(scanFileWriter)~="function" then return false,"writefile unavailable" end
    local makefolderFn=valueOf("makefolder")
    local isfolderFn=valueOf("isfolder")
    if type(isfolderFn)=="function" then
        local ok,exists=pcall(isfolderFn,"andepzai")
        if ok and not exists and type(makefolderFn)=="function" then pcall(makefolderFn,"andepzai") end
    elseif type(makefolderFn)=="function" then
        pcall(makefolderFn,"andepzai")
    end
    return true,"ready"
end

local fileReady,fileMessage=prepareFileWriter()
if fileReady then scanFileStatus="ready" else scanFileStatus=fileMessage end

flushFile=function()
    if not fileReady or type(scanFileWriter)~="function" then return false end
    local content=table.concat(scanLines,"\n")
    content=clipText(content,ScanConfig.MaxFileText)
    local ok,err=pcall(scanFileWriter,ScanConfig.FilePath,content)
    if ok then
        scanFileStatus="written"
        return true
    end
    scanFileStatus="write failed: "..tostring(err)
    return false
end

local function copyToClipboard()
    local copy=valueOf("setclipboard") or valueOf("toclipboard")
    if type(copy)~="function" then
        scanClipboardStatus="clipboard API unavailable"
        return false
    end
    local ok,err=pcall(copy,clipText(table.concat(scanLines,"\n"),ScanConfig.MaxFileText))
    if ok then
        scanClipboardStatus="copied"
        return true
    end
    scanClipboardStatus="copy failed: "..tostring(err)
    return false
end

local function line(kind,name,value)
    local text="[AZ SCAN]["..kind.."] "..tostring(name)
    if value~=nil and tostring(value)~="" then text=text.." -> "..tostring(value) end
    text=clipText(text,ScanConfig.MaxLineLength)
    if #scanLines<ScanConfig.MaxLines then
        scanLines[#scanLines+1]=text
        scanCounts[kind]=(scanCounts[kind] or 0)+1
        if scanFolder then
            local entry=makeScanValue(scanFolder,string.format("Entry_%04d_%s",#scanLines,kind),text)
            if entry then setOwnedAttribute(entry,"Kind",kind) end
            if scanLogValue then scanLogValue.Value=clipText(table.concat(scanLines,"\n"),ScanConfig.MaxWorkspaceText) end
        end
        flushFile()
    elseif #scanLines==ScanConfig.MaxLines then
        scanLines[#scanLines+1]="[AZ SCAN][INFO] LOG_LIMIT -> further entries dropped"
    end
    updateScanUi(kind,text)
    if kind=="FAIL" or kind=="RUNTIME" then warn(text) else print(text) end
end

local function check(name,fn)
    local ok,result=xpcall(fn,function(err)
        local trace=""
        pcall(function()
            if type(debug)=="table" and type(debug.traceback)=="function" then trace=debug.traceback("",2) end
        end)
        return tostring(err)..(trace~="" and "\n"..trace or "")
    end)
    if ok then line("OK",name,result) else line("FAIL",name,result) end
    return ok,result
end

local runtimeConnections={}

local function disconnectRuntimeConnections()
    for _,connection in ipairs(runtimeConnections) do
        pcall(function() connection:Disconnect() end)
    end
    runtimeConnections={}
end

finalizeScan=function(reason)
    if scanFinished then return end
    scanFinished=true
    disconnectRuntimeConnections()
    line("INFO","SUMMARY","INFO="..tostring(scanCounts.INFO or 0).." OK="..tostring(scanCounts.OK or 0).." FAIL="..tostring(scanCounts.FAIL or 0).." RUNTIME="..tostring(scanCounts.RUNTIME or 0))
    line("INFO","WORKSPACE",workspaceOk and workspaceMessage or ("unavailable: "..tostring(workspaceMessage)))
    line("INFO","FILE",ScanConfig.FilePath.." -> "..tostring(scanFileStatus))
    if scanFileStatus~="written" then copyToClipboard() end
    line("INFO","CLIPBOARD",scanClipboardStatus)
    line("INFO","END","Full scan complete ("..tostring(reason or "finished").."); gửi nguyên file "..ScanConfig.FilePath.." hoặc toàn bộ [AZ SCAN][FAIL] và [AZ SCAN][RUNTIME]")
    if scanFileStatus~="written" then copyToClipboard() end
    flushFile()
end

startRuntimeWindow=function()
    if runtimeWindowStarted then return end
    runtimeWindowStarted=true
    runtimeDeadline=os.clock()+ScanConfig.RuntimeSeconds
    task.spawn(function()
        while not scanFinished and os.clock()<runtimeDeadline do
            updateScanUi("INFO","Monitoring runtime errors; run the main script while this panel is visible.")
            task.wait(1)
        end
        if not scanFinished then finalizeScan("runtime window ended") end
    end)
end

scanUiOk,scanUiMessage=initializeScanUi()
if scanUiOk then
    scanUiMessage="Panel ready. Run the main script now; this monitor also imports previous LogService errors when available."
else
    scanUiMessage="UI unavailable: "..tostring(scanUiMessage)
end

line("INFO","START",os.date("!%Y-%m-%dT%H:%M:%SZ"))
check("Executor",function()
    local f=valueOf("identifyexecutor")
    return type(f)=="function" and f() or "Unknown"
end)

local names={"getgenv","loadstring","setfenv","getfenv","identifyexecutor","newcclosure","request","http_request","queue_on_teleport","gethui","readfile","writefile","isfile","fireproximityprompt","firetouchinterest","fireclickdetector","getconnections","getrenv"}
for _,name in ipairs(names) do
    check("API."..name,function()
        local f=valueOf(name)
        if type(f)~="function" then error("missing") end
        return "function"
    end)
end

local loader=valueOf("loadstring")
check("loadstring.compile",function()
    if type(loader)~="function" then error("loadstring missing") end
    local ok,fn=pcall(loader,"return 1","=az_scan_compile")
    if not ok or type(fn)~="function" or fn()~=1 then error("compile or execute failed") end
    return "pass"
end)

check("setfenv.runtime",function()
    local setter=valueOf("setfenv")
    if type(loader)~="function" or type(setter)~="function" then error("loadstring/setfenv missing") end
    local fn=loader("return __AZ_SCAN_VALUE","=az_scan_env")
    if type(fn)~="function" then error("chunk missing") end
    local env={__AZ_SCAN_VALUE=12345}
    local ok,err=pcall(setter,fn,env)
    if not ok then error(err) end
    if fn()~=12345 then error("environment not applied") end
    return "pass"
end)

check("task.table",function()
    if type(task)~="table" then error("task missing") end
    for _,name in ipairs({"spawn","defer","delay","wait"}) do
        if type(task[name])~="function" then error(name.." missing") end
    end
    return "pass"
end)

local taskState={spawn=false,defer=false,delay=false}
check("task.callbacks",function()
    task.spawn(function() taskState.spawn=true end)
    task.defer(function() taskState.defer=true end)
    task.delay(.15,function() taskState.delay=true end)
    task.wait(.5)
    if not taskState.spawn or not taskState.defer or not taskState.delay then error("callback did not run") end
    return "spawn/defer/delay pass"
end)

local Players,RS,WS,LP
check("Roblox.services",function()
    Players=game:GetService("Players")
    RS=game:GetService("ReplicatedStorage")
    WS=game:GetService("Workspace")
    if not Players or not RS or not WS then error("service missing") end
    return "pass"
end)

check("Players.LocalPlayer",function()
    LP=Players and Players.LocalPlayer
    if not LP then error("LocalPlayer missing") end
    return LP.Name
end)

check("Character",function()
    if not LP or not LP.Character then error("Character missing") end
    return LP.Character.Name
end)

local paths={
    {"ReplicatedStorage.Modules",function() return RS and RS:FindFirstChild("Modules") end},
    {"ReplicatedStorage.Modules.Net",function() local x=RS and RS:FindFirstChild("Modules"); return x and x:FindFirstChild("Net") end},
    {"ReplicatedStorage.Remotes",function() return RS and RS:FindFirstChild("Remotes") end},
    {"Remotes.CommF_",function() local x=RS and RS:FindFirstChild("Remotes"); return x and x:FindFirstChild("CommF_") end},
    {"Net.RE/RegisterAttack",function() local x=RS and RS:FindFirstChild("Modules"); x=x and x:FindFirstChild("Net"); return x and x:FindFirstChild("RE/RegisterAttack") end},
    {"Net.RE/RegisterHit",function() local x=RS and RS:FindFirstChild("Modules"); x=x and x:FindFirstChild("Net"); return x and x:FindFirstChild("RE/RegisterHit") end},
    {"Workspace.Enemies",function() return WS and WS:FindFirstChild("Enemies") end},
    {"Workspace._WorldOrigin",function() return WS and WS:FindFirstChild("_WorldOrigin") end},
}
for _,item in ipairs(paths) do
    check(item[1],function()
        local x=item[2]()
        if not x then error("not found") end
        return x.ClassName
    end)
end

check("UI.parent",function()
    local parent
    local gethuiFn=valueOf("gethui")
    if type(gethuiFn)=="function" then pcall(function() parent=gethuiFn() end) end
    if not parent and LP then parent=LP:FindFirstChildOfClass("PlayerGui") end
    if not parent then parent=game:GetService("CoreGui") end
    if not parent then error("no UI parent") end
    local gui=Instance.new("ScreenGui")
    gui.Name="AZ_SCAN_PARENT_PROBE"
    gui.ResetOnSpawn=false
    gui.Parent=parent
    task.delay(1,function() pcall(function() gui:Destroy() end) end)
    return parent:GetFullName()
end)

local function isErrorMessageType(messageType)
    local name=tostring(messageType or "")
    return string.find(name,"Error",1,true)~=nil or string.find(name,"error",1,true)~=nil
end

check("LogService.history",function()
    local logService=game:GetService("LogService")
    if not logService or type(logService.GetLogHistory)~="function" then error("GetLogHistory unavailable") end
    local ok,history=pcall(function() return logService:GetLogHistory() end)
    if not ok or type(history)~="table" then error(history or "history unavailable") end
    local imported=0
    for _,entry in ipairs(history) do
        local entryOk,message,messageType=pcall(function()
            return entry.Message,entry.MessageType
        end)
        if entryOk and isErrorMessageType(messageType) then
            imported+=1
            line("RUNTIME","LogHistory",tostring(message or "").." | "..tostring(messageType))
        end
    end
    return "imported "..tostring(imported).." error messages"
end)

check("LogService.MessageOut",function()
    local logService=game:GetService("LogService")
    if not logService or not logService.MessageOut or type(logService.MessageOut.Connect)~="function" then error("unavailable") end
    local connection=logService.MessageOut:Connect(function(message,messageType)
        if isErrorMessageType(messageType) then
            line("RUNTIME","LogService",tostring(message).." | "..tostring(messageType))
        end
    end)
    runtimeConnections[#runtimeConnections+1]=connection
    startRuntimeWindow()
    return "listening "..tostring(ScanConfig.RuntimeSeconds).."s"
end)

check("ScriptContext.Error",function()
    local sc=game:GetService("ScriptContext")
    if not sc or not sc.Error or type(sc.Error.Connect)~="function" then error("unavailable") end
    local connection=sc.Error:Connect(function(message,trace,scriptObject)
        line("RUNTIME",tostring(message),tostring(scriptObject or "").." | "..tostring(trace or ""))
    end)
    runtimeConnections[#runtimeConnections+1]=connection
    startRuntimeWindow()
    return "listening "..tostring(ScanConfig.RuntimeSeconds).."s"
end)

line("INFO","CHECKS","Initial checks complete; runtime monitor is active for "..tostring(ScanConfig.RuntimeSeconds).."s")
if not runtimeWindowStarted then
    startRuntimeWindow()
end
