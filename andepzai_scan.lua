local function valueOf(name)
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

local function line(kind,name,value)
    local text="[AZ SCAN]["..kind.."] "..tostring(name)
    if value~=nil and tostring(value)~="" then text=text.." -> "..tostring(value) end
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
    gui.Name="AZ_SCAN_UI"
    gui.ResetOnSpawn=false
    gui.Parent=parent
    task.delay(1,function() pcall(function() gui:Destroy() end) end)
    return parent:GetFullName()
end)

check("ScriptContext.Error",function()
    local sc=game:GetService("ScriptContext")
    if not sc or not sc.Error or type(sc.Error.Connect)~="function" then error("unavailable") end
    local connection=sc.Error:Connect(function(message,trace,scriptObject)
        line("RUNTIME",tostring(message),tostring(scriptObject or "").." | "..tostring(trace or ""))
    end)
    task.delay(10,function() pcall(function() connection:Disconnect() end) end)
    return "listening 10s"
end)

line("INFO","END","Nếu FAIL xuất hiện, gửi nguyên các dòng [AZ SCAN][FAIL] và [AZ SCAN][RUNTIME]")
