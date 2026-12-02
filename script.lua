--========================================================
-- BUBBA SCRIPTS | BUBBA UI
-- CINEMATIC LOADING SCREEN + 24 THEMES
-- CRYSTAL PURPLE LIGHT-LINE LOADING LOOK
-- SWEEPING LIGHT STREAKS + ROTATING RAYS + PARTICLES
-- FIXED 100% COMPLETION + CLEAN FADE TRANSITION
-- THEME-SYNCED UNLOAD + RESIZE BUTTONS
-- SCROLLABLE THEME SELECTOR
-- INFO TAB + LIVE FPS + PLAYER INFORMATION
-- CONFIGS TAB + CHARACTER MODIFIERS
-- MOBILE B / MINUS CONTROLS + PC RIGHT SHIFT CONTROL
-- PC DEVICE-DETECTION NOTIFICATION (bottom corner)
-- TELEPORT TAB + VIEW PLAYER SYSTEM + CLICK TELEPORT + LIVE PLAYER LIST
-- OWNER IDENTITY: OWNER TAG + RAINBOW OWNER TAB (adenrobers only)
-- THE BUBBA ASCENSION: cinematic unload sequence
-- AUTO-BOOT ON JOIN + GAME AUTO-DETECTION (drop into auto-execute)
-- LocalScript | StarterPlayerScripts
--========================================================

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

--[[ ================================================================
    AUTO-BOOT ENGINE
    Put this file in your executor's AUTO-EXECUTE folder and forget
    about it. It now survives being fired at ANY point of the join
    process on ANY game:

      1. If the script runs while Roblox is still on its loading
         screen, it parks here until the DataModel finishes loading
         (event path + poll path, double redundant).
      2. LocalPlayer is polled briefly in case auto-exec beat the
         Player object into existence.
      3. PlayerGui is awaited the same way before a single UI
         element is built.
      4. A BOOT SUPERVISOR timer is armed before construction even
         starts: if any build step throws on a live executor and
         the intro never runs, the supervisor force-reveals the
         hub window anyway, so the UI can never silently fail.
    After the gate the cinematic boot and the hub window run
    themselves. Nothing to press, on any game, on any server,
    including after teleports (auto-exec re-fires on arrival).
================================================================ ]]
local BOOT_GATE_TIMEOUT=45

local function GameFullyLoaded()
    local loaded=true
    pcall(function() loaded=game:IsLoaded() end)
    return loaded==true
end

if not GameFullyLoaded() then
    print("[BUBBA AUTO-BOOT]: game still loading, holding the boot until you are in...")

    local signalled=false
    local loadedConnection=nil
    pcall(function()
        loadedConnection=game.Loaded:Connect(function()
            signalled=true
        end)
    end)

    local gateStart=os.clock()
    while not signalled and not GameFullyLoaded() do
        if os.clock()-gateStart>BOOT_GATE_TIMEOUT then
            warn("[BUBBA AUTO-BOOT]: game load wait timed out, booting anyway")
            break
        end
        task.wait(0.25)
    end

    if loadedConnection then
        pcall(function() loadedConnection:Disconnect() end)
    end

    print("[BUBBA AUTO-BOOT]: join complete, booting the hub")
end

local Player=Players.LocalPlayer
if not Player then
    -- extremely early auto-exec can land here for a frame or two
    local playerStart=os.clock()
    while not Player and os.clock()-playerStart<45 do
        task.wait(0.1)
        Player=Players.LocalPlayer
    end
end

if not Player then
    warn("[BUBBA AUTO-BOOT]: LocalPlayer never appeared on this client; cannot build the hub UI")
    return
end

local PlayerGui=Player:FindFirstChild("PlayerGui") or Player:FindFirstChildOfClass("PlayerGui")
if not PlayerGui then
    local guiStart=os.clock()
    while not PlayerGui and os.clock()-guiStart<45 do
        task.wait(0.2)
        PlayerGui=Player:FindFirstChild("PlayerGui") or Player:FindFirstChildOfClass("PlayerGui")
    end
end
if not PlayerGui then
    -- bounded final wait: a bare WaitForChild could hang the boot forever
    PlayerGui=Player:WaitForChild("PlayerGui",30)
end

if not PlayerGui then
    warn("[BUBBA AUTO-BOOT]: PlayerGui was never created for this session; cannot build the hub UI")
    return
end

--[[ ================================================================
    GAME AUTO-DETECTION
    Resolves exactly which experience you are playing, with three
    layers so every game on the platform is covered:
      layer 1: offline database of verified popular games (instant)
      layer 2: MarketplaceService product lookup (any public game)
      layer 3: DataModel name (studio / private fallback)
    The resolved name is pushed to every surface that registers an
    updater: the boot terminal line, the loading status, the Home
    hero game chip and the Info tab game card. This is detection,
    not a notification — the hub just knows where it is.
================================================================ ]]
local MarketplaceService=nil
pcall(function()
    MarketplaceService=game:GetService("MarketplaceService")
end)

local KnownGames={
    [2788229376]="Da Hood",
    [2753915549]="Blox Fruits",
    [4924922222]="Brookhaven RP",
    [920587237]="Adopt Me!",
    [142823291]="Murder Mystery 2",
    [6516141723]="DOORS",
    [8737899170]="Pet Simulator 99",
    [286090429]="Arsenal",
    [606849621]="Jailbreak",
    [1962086868]="Tower of Hell",
    [13772394625]="Blade Ball",
    [126884695634066]="Grow a Garden",
    [116495829188952]="Dead Rails",
    [185655149]="Welcome to Bloxburg",
    [189707]="Natural Disaster Survival"
}

local DetectedGame={
    PlaceId=game.PlaceId,
    JobId=game.JobId,
    Name=KnownGames[game.PlaceId],
    Source=KnownGames[game.PlaceId] and "database" or nil
}

local GameUpdaters={}
local gameResolved=DetectedGame.Name~=nil

local function PushGameName(name,source)
    if not name or name=="" then return end

    local improved=false
    if not DetectedGame.Name then
        improved=true
    elseif source=="marketplace" and DetectedGame.Source~="marketplace" and DetectedGame.Source~="database" then
        improved=true
    end
    if not improved then return end

    DetectedGame.Name=name
    DetectedGame.Source=source
    gameResolved=true

    for _,update in ipairs(GameUpdaters) do
        pcall(update,name,source)
    end
end

local function OnGameResolved(update)
    table.insert(GameUpdaters,update)
    if gameResolved then
        pcall(update,DetectedGame.Name,DetectedGame.Source)
    end
end

-- async marketplace resolution: never blocks the UI boot for a second.
-- the lookup is attempted twice (executors frequently rate-limit the
-- first request while the join is still settling), then falls back.
if not gameResolved then
    task.spawn(function()
        if MarketplaceService then
            for attempt=1,2 do
                local ok,info=pcall(function()
                    return MarketplaceService:GetProductInfo(game.PlaceId)
                end)
                if ok and type(info)=="table" then
                    local name=tostring(info.Name or "")
                    if name~="" then
                        PushGameName(name,"marketplace")
                        return
                    end
                end
                if attempt==1 then task.wait(2) end
            end
        end

        -- last resort: the DataModel name
        local dataModelName=""
        pcall(function() dataModelName=tostring(game.Name or "") end)
        if dataModelName~="" and dataModelName~="Workspace" then
            PushGameName(dataModelName,"datamodel")
        else
            PushGameName("Unknown Game","unresolved")
        end
    end)
end

local MIN_WIDTH, MIN_HEIGHT = 520, 350
local MAX_WIDTH, MAX_HEIGHT = 900, 600

local unloading = false
local dragging = false
local resizing = false

local Themes = {
    {Name="Midnight",Description="Classic purple",Accent=Color3.fromRGB(155,115,255),Background=Color3.fromRGB(12,12,15),Panel=Color3.fromRGB(17,17,21),PanelLight=Color3.fromRGB(25,24,31),Text=Color3.fromRGB(240,240,245),Muted=Color3.fromRGB(130,130,140)},
    {Name="Ocean",Description="Cool blue",Accent=Color3.fromRGB(75,165,255),Background=Color3.fromRGB(10,14,20),Panel=Color3.fromRGB(15,22,31),PanelLight=Color3.fromRGB(23,33,45),Text=Color3.fromRGB(235,243,250),Muted=Color3.fromRGB(130,150,170)},
    {Name="Emerald",Description="Clean green",Accent=Color3.fromRGB(75,205,145),Background=Color3.fromRGB(10,16,14),Panel=Color3.fromRGB(15,23,20),PanelLight=Color3.fromRGB(23,34,29),Text=Color3.fromRGB(235,245,239),Muted=Color3.fromRGB(130,155,140)},
    {Name="Crimson",Description="Deep red",Accent=Color3.fromRGB(235,95,115),Background=Color3.fromRGB(17,11,14),Panel=Color3.fromRGB(25,15,19),PanelLight=Color3.fromRGB(36,22,28),Text=Color3.fromRGB(248,238,241),Muted=Color3.fromRGB(165,130,140)},
    {Name="Rose",Description="Soft pink",Accent=Color3.fromRGB(255,105,170),Background=Color3.fromRGB(20,11,17),Panel=Color3.fromRGB(30,16,25),PanelLight=Color3.fromRGB(43,22,35),Text=Color3.fromRGB(255,238,247),Muted=Color3.fromRGB(170,130,153)},
    {Name="Gold",Description="Luxury gold",Accent=Color3.fromRGB(245,190,75),Background=Color3.fromRGB(18,16,10),Panel=Color3.fromRGB(27,23,14),PanelLight=Color3.fromRGB(40,34,20),Text=Color3.fromRGB(250,245,230),Muted=Color3.fromRGB(165,150,115)},
    {Name="Arctic",Description="Ice white",Accent=Color3.fromRGB(105,225,255),Background=Color3.fromRGB(10,17,22),Panel=Color3.fromRGB(16,27,34),PanelLight=Color3.fromRGB(24,40,49),Text=Color3.fromRGB(235,250,255),Muted=Color3.fromRGB(135,165,180)},
    {Name="Neon",Description="Electric cyan",Accent=Color3.fromRGB(0,255,210),Background=Color3.fromRGB(7,14,15),Panel=Color3.fromRGB(11,22,23),PanelLight=Color3.fromRGB(17,34,35),Text=Color3.fromRGB(225,255,250),Muted=Color3.fromRGB(110,165,155)},
    {Name="Sunset",Description="Orange glow",Accent=Color3.fromRGB(255,135,65),Background=Color3.fromRGB(20,12,10),Panel=Color3.fromRGB(31,18,14),PanelLight=Color3.fromRGB(45,26,19),Text=Color3.fromRGB(255,240,230),Muted=Color3.fromRGB(175,135,115)},
    {Name="Lavender",Description="Soft violet",Accent=Color3.fromRGB(190,155,255),Background=Color3.fromRGB(16,13,23),Panel=Color3.fromRGB(24,19,34),PanelLight=Color3.fromRGB(35,28,48),Text=Color3.fromRGB(245,239,255),Muted=Color3.fromRGB(155,140,180)},
    {Name="Ruby",Description="Bright ruby",Accent=Color3.fromRGB(255,45,75),Background=Color3.fromRGB(18,9,12),Panel=Color3.fromRGB(29,13,18),PanelLight=Color3.fromRGB(43,18,26),Text=Color3.fromRGB(255,235,239),Muted=Color3.fromRGB(175,120,135)},
    {Name="Monochrome",Description="Black and white",Accent=Color3.fromRGB(220,220,230),Background=Color3.fromRGB(10,10,12),Panel=Color3.fromRGB(19,19,22),PanelLight=Color3.fromRGB(31,31,35),Text=Color3.fromRGB(250,250,250),Muted=Color3.fromRGB(145,145,155)},
    {Name="Slate",Description="Steel gray",Accent=Color3.fromRGB(135,155,180),Background=Color3.fromRGB(12,15,20),Panel=Color3.fromRGB(20,25,32),PanelLight=Color3.fromRGB(30,37,47),Text=Color3.fromRGB(235,240,248),Muted=Color3.fromRGB(135,150,170)},
    {Name="Teal",Description="Deep teal",Accent=Color3.fromRGB(35,210,190),Background=Color3.fromRGB(8,17,18),Panel=Color3.fromRGB(13,27,28),PanelLight=Color3.fromRGB(20,39,40),Text=Color3.fromRGB(230,250,247),Muted=Color3.fromRGB(120,165,160)},
    {Name="Lime",Description="Bright lime",Accent=Color3.fromRGB(170,235,65),Background=Color3.fromRGB(14,18,9),Panel=Color3.fromRGB(23,29,14),PanelLight=Color3.fromRGB(34,43,20),Text=Color3.fromRGB(245,250,230),Muted=Color3.fromRGB(155,170,120)},
    {Name="Coral",Description="Warm coral",Accent=Color3.fromRGB(255,125,110),Background=Color3.fromRGB(20,12,13),Panel=Color3.fromRGB(31,19,20),PanelLight=Color3.fromRGB(45,27,28),Text=Color3.fromRGB(255,240,238),Muted=Color3.fromRGB(180,135,130)},
    {Name="Indigo",Description="Royal indigo",Accent=Color3.fromRGB(105,110,255),Background=Color3.fromRGB(11,11,22),Panel=Color3.fromRGB(19,19,36),PanelLight=Color3.fromRGB(29,29,52),Text=Color3.fromRGB(239,239,255),Muted=Color3.fromRGB(140,140,185)},
    {Name="Ice",Description="Frozen blue",Accent=Color3.fromRGB(160,220,255),Background=Color3.fromRGB(11,17,24),Panel=Color3.fromRGB(18,29,40),PanelLight=Color3.fromRGB(28,43,57),Text=Color3.fromRGB(240,250,255),Muted=Color3.fromRGB(145,175,195)},
    {Name="Forest",Description="Dark forest",Accent=Color3.fromRGB(90,175,105),Background=Color3.fromRGB(9,16,11),Panel=Color3.fromRGB(15,25,17),PanelLight=Color3.fromRGB(23,37,25),Text=Color3.fromRGB(235,247,237),Muted=Color3.fromRGB(125,155,130)},
    {Name="Cherry",Description="Cherry red",Accent=Color3.fromRGB(220,55,95),Background=Color3.fromRGB(18,8,13),Panel=Color3.fromRGB(29,13,20),PanelLight=Color3.fromRGB(43,19,29),Text=Color3.fromRGB(255,235,242),Muted=Color3.fromRGB(170,120,140)},
    {Name="Copper",Description="Burnished copper",Accent=Color3.fromRGB(205,125,75),Background=Color3.fromRGB(19,13,10),Panel=Color3.fromRGB(30,21,16),PanelLight=Color3.fromRGB(44,30,22),Text=Color3.fromRGB(250,239,230),Muted=Color3.fromRGB(170,140,120)},
    {Name="Sky",Description="Bright sky blue",Accent=Color3.fromRGB(80,180,255),Background=Color3.fromRGB(9,15,23),Panel=Color3.fromRGB(15,25,37),PanelLight=Color3.fromRGB(23,37,53),Text=Color3.fromRGB(235,247,255),Muted=Color3.fromRGB(130,165,195)},
    {Name="Plum",Description="Rich plum",Accent=Color3.fromRGB(190,100,210),Background=Color3.fromRGB(17,10,20),Panel=Color3.fromRGB(27,16,32),PanelLight=Color3.fromRGB(40,24,47),Text=Color3.fromRGB(248,235,252),Muted=Color3.fromRGB(165,130,180)},
    {Name="Graphite",Description="Dark graphite",Accent=Color3.fromRGB(175,185,200),Background=Color3.fromRGB(9,10,12),Panel=Color3.fromRGB(17,19,22),PanelLight=Color3.fromRGB(27,30,35),Text=Color3.fromRGB(245,246,250),Muted=Color3.fromRGB(135,140,150)}
}

local CurrentTheme = Themes[1]
local UIAccent = CurrentTheme.Accent

--[[ ================================================================
    OWNER IDENTITY | adenrobers
    The script owner is detected by username OR display name
    (case-insensitive). Only the owner ever sees: the OWNER tag
    beside the Home welcome line, the OWNER CONTROLS toggle in
    Home, and the rainbow OWNER tab. Everyone else gets the
    exact same hub with zero owner footprint.
================================================================ ]]
local OwnerKeys={["adenrobers"]=true}
local IsOwner=false
do
    local ownerName=string.lower(tostring(Player.Name or ""))
    local ownerDisplay=string.lower(tostring(Player.DisplayName or ""))
    IsOwner=OwnerKeys[ownerName]==true or OwnerKeys[ownerDisplay]==true
end

-- one shared clock drives every owner rainbow gradient in the hub
local OwnerRainbowGradients={}
local OwnerGold=Color3.fromRGB(255,200,80)
local function OwnerRainbow()
    return ColorSequence.new({
        ColorSequenceKeypoint.new(0.00,Color3.fromRGB(255,90,90)),
        ColorSequenceKeypoint.new(0.17,Color3.fromRGB(255,165,70)),
        ColorSequenceKeypoint.new(0.33,Color3.fromRGB(255,235,90)),
        ColorSequenceKeypoint.new(0.50,Color3.fromRGB(90,255,130)),
        ColorSequenceKeypoint.new(0.67,Color3.fromRGB(90,170,255)),
        ColorSequenceKeypoint.new(0.83,Color3.fromRGB(175,110,255)),
        ColorSequenceKeypoint.new(1.00,Color3.fromRGB(255,90,180))
    })
end

local function ButtonColor()
    return UIAccent:Lerp(Color3.new(0,0,0),0.42)
end

local function ButtonHoverColor()
    return UIAccent:Lerp(Color3.new(1,1,1),0.12)
end

local OldGui = PlayerGui:FindFirstChild("BubbaScripts")
if OldGui then
    OldGui:Destroy()
end

local function Create(className,properties,parent)
    local object = Instance.new(className)
    for property,value in pairs(properties) do
        object[property] = value
    end
    object.Parent = parent
    return object
end

local function Round(parent,radius)
    Create("UICorner",{CornerRadius=UDim.new(0,radius)},parent)
end

local function Stroke(parent,color,transparency,thickness)
    return Create("UIStroke",{
        Color=color,
        Transparency=transparency or 0,
        Thickness=thickness or 1
    },parent)
end

local function Tween(object,properties,duration,style,direction)
    if not object or not object.Parent then
        return nil
    end
    local tween = TweenService:Create(
        object,
        TweenInfo.new(
            duration or 0.2,
            style or Enum.EasingStyle.Quart,
            direction or Enum.EasingDirection.Out
        ),
        properties
    )
    tween:Play()
    return tween
end

local function PlayTween(object,properties,duration,style,direction)
    local tween = Tween(object,properties,duration,style,direction)
    if tween then
        tween.Completed:Wait()
    end
end

local ScreenGui = Create("ScreenGui",{
    Name="BubbaScripts",
    ResetOnSpawn=false,
    IgnoreGuiInset=true,
    ZIndexBehavior=Enum.ZIndexBehavior.Sibling
},PlayerGui)

LoadingScreen = Create("Frame",{
    Name="CinematicLoadingScreen",
    Size=UDim2.fromScale(1,1),
    Position=UDim2.fromScale(0,0),
    BackgroundColor3=CurrentTheme.Background,
    BorderSizePixel=0,
    ZIndex=200,
    ClipsDescendants=true
},ScreenGui)

--[[ ================================================================
    BOOT SUPERVISOR -- construction crash insurance
    The cinematic intro normally starts itself at the bottom of this
    file. But if any single line of UI construction below throws a
    runtime error in a live executor, execution dies before that
    auto-boot spawn is ever reached and the hub would stay invisible
    forever. This timer is scheduled BEFORE any of that can happen,
    so it survives every crash after this line: if the intro has not
    started 20 seconds in, it takes over, force-reveals the hub
    window and clears the stale loading screen. Boot is guaranteed
    on every game, every executor, with nothing to press.
================================================================ ]]
task.delay(20,function()
    if LoadingStarted then return end               -- normal intro owns the boot
    if KeyGatePending then return end
    if ScreenGui:FindFirstChild("KeySystemGate") then return end
    if unloading or not ScreenGui.Parent then return end -- re-executed or unloaded

    warn("[BUBBA BOOT SUPERVISOR]: the intro never started (a build step errored on this executor) -- force-booting the hub window")

    LoadingCancelled=true
    LoadingFinished=true

    pcall(function()
        if LoadingScreen and LoadingScreen.Parent then LoadingScreen:Destroy() end
    end)

    pcall(function()
        local supervisorMain=ScreenGui:FindFirstChild("Main")
        if supervisorMain then
            supervisorMain.Visible=true
            supervisorMain.BackgroundTransparency=0
            supervisorMain.Position=UDim2.new(0.5,-380,0.5,-230)
            supervisorMain.Rotation=0
        else
            warn("[BUBBA BOOT SUPERVISOR]: hub window was never built -- UI construction died before the window existed, re-execute the script")
        end
    end)
end)

LoadingGradient = Create("UIGradient",{
    Color=ColorSequence.new({
        ColorSequenceKeypoint.new(0,Color3.fromRGB(5,5,9)),
        ColorSequenceKeypoint.new(0.5,CurrentTheme.Background),
        ColorSequenceKeypoint.new(1,Color3.fromRGB(15,12,24))
    }),
    Rotation=35
},LoadingScreen)

BackgroundGlow1 = Create("Frame",{
    AnchorPoint=Vector2.new(0.5,0.5),
    Position=UDim2.fromScale(0.25,0.45),
    Size=UDim2.fromScale(0.55,0.7),
    BackgroundColor3=CurrentTheme.Accent,
    BackgroundTransparency=0.91,
    BorderSizePixel=0,
    ZIndex=201
},LoadingScreen)
Round(BackgroundGlow1,500)

Create("UIGradient",{
    Transparency=NumberSequence.new({
        NumberSequenceKeypoint.new(0,1),
        NumberSequenceKeypoint.new(0.5,0.2),
        NumberSequenceKeypoint.new(1,1)
    }),
    Rotation=45
},BackgroundGlow1)

BackgroundGlow2 = Create("Frame",{
    AnchorPoint=Vector2.new(0.5,0.5),
    Position=UDim2.fromScale(0.8,0.65),
    Size=UDim2.fromScale(0.5,0.6),
    BackgroundColor3=CurrentTheme.Accent,
    BackgroundTransparency=0.94,
    BorderSizePixel=0,
    ZIndex=201
},LoadingScreen)
Round(BackgroundGlow2,500)

Create("UIGradient",{
    Transparency=NumberSequence.new({
        NumberSequenceKeypoint.new(0,1),
        NumberSequenceKeypoint.new(0.5,0.15),
        NumberSequenceKeypoint.new(1,1)
    }),
    Rotation=130
},BackgroundGlow2)

LightStreaks = {}

for i=1,5 do
    local streak = Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(-0.3,0,0.15+(i*0.16),0),
        Size=UDim2.new(0.35,0,0,1),
        BackgroundColor3=CurrentTheme.Accent,
        BackgroundTransparency=0.72,
        BorderSizePixel=0,
        Rotation=-18,
        ZIndex=202
    },LoadingScreen)

    Create("UIGradient",{
        Transparency=NumberSequence.new({
            NumberSequenceKeypoint.new(0,1),
            NumberSequenceKeypoint.new(0.5,0),
            NumberSequenceKeypoint.new(1,1)
        })
    },streak)

    table.insert(LightStreaks,streak)
end

ParticleHolder = Create("Frame",{
    Name="Particles",
    Size=UDim2.fromScale(1,1),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ZIndex=203
},LoadingScreen)

ParticleObjects = {}

for i=1,42 do
    local size=math.random(2,5)
    local particle=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.fromScale(math.random(),math.random()),
        Size=UDim2.fromOffset(size,size),
        BackgroundColor3=CurrentTheme.Accent,
        BackgroundTransparency=math.random(25,65)/100,
        BorderSizePixel=0,
        ZIndex=203
    },ParticleHolder)
    Round(particle,20)
    table.insert(ParticleObjects,{
        Object=particle,
        Duration=math.random(35,75)/10
    })
end

-- rotating crystal light rays above the title
GodRays=Create("Frame",{
    Name="GodRays",
    AnchorPoint=Vector2.new(0.5,0.5),
    Position=UDim2.new(0.5,0,0.34,0),
    Size=UDim2.fromOffset(0,0),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ZIndex=203
},LoadingScreen)

for i=1,6 do
    local ray=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.fromOffset(0,0),
        Size=UDim2.fromOffset(math.random(240,380),2),
        BackgroundColor3=CurrentTheme.Accent,
        BackgroundTransparency=0.6,
        BorderSizePixel=0,
        Rotation=(i*60)+math.random(-10,10),
        ZIndex=203
    },GodRays)
    Create("UIGradient",{
        Transparency=NumberSequence.new({
            NumberSequenceKeypoint.new(0,1),
            NumberSequenceKeypoint.new(0.5,0.3),
            NumberSequenceKeypoint.new(1,1)
        })
    },ray)
end

-- the title slams in one letter at a time
BubbaTitleLetters={}

local TitleWord="BUBBA"

for i=1,#TitleWord do
    local letter=Create("TextLabel",{
        Name="TitleLetter"..i,
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(0.5,(i-3)*27,0.52,0),
        Size=UDim2.fromOffset(26,40),
        BackgroundTransparency=1,
        Text=TitleWord:sub(i,i),
        TextColor3=CurrentTheme.Text,
        TextSize=44,
        Font=Enum.Font.GothamBlack,
        TextTransparency=1,
        ZIndex=207
    },LoadingScreen)
    table.insert(BubbaTitleLetters,letter)
end

TitleUnderline=Create("Frame",{
    Name="TitleUnderline",
    AnchorPoint=Vector2.new(0.5,0.5),
    Position=UDim2.new(0.5,0,0.52,26),
    Size=UDim2.new(0,0,0,2),
    BackgroundColor3=CurrentTheme.Accent,
    BackgroundTransparency=0.25,
    BorderSizePixel=0,
    ZIndex=207
},LoadingScreen)
Round(TitleUnderline,100)

BubbaSubtitle=Create("TextLabel",{
    AnchorPoint=Vector2.new(0.5,0.5),
    Position=UDim2.fromScale(0.5,0.585),
    Size=UDim2.new(0.8,0,0,22),
    BackgroundTransparency=1,
    Text="B U B B A   S C R I P T S",
    TextColor3=CurrentTheme.Muted,
    TextSize=9,
    Font=Enum.Font.GothamMedium,
    TextTransparency=1,
    ZIndex=207
},LoadingScreen)

-- boot terminal that decrypts the startup log in the corner
BootTerminal=Create("Frame",{
    Name="BootTerminal",
    Position=UDim2.new(0.025,0,0.05,0),
    Size=UDim2.new(0.42,0,0,116),
    BackgroundColor3=Color3.fromRGB(6,6,12),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ZIndex=210
},LoadingScreen)
Round(BootTerminal,8)
BootTerminalStroke=Stroke(BootTerminal,CurrentTheme.Accent,1,1)

Create("UIPadding",{
    PaddingLeft=UDim.new(0,10),
    PaddingRight=UDim.new(0,10),
    PaddingTop=UDim.new(0,8)
},BootTerminal)

Create("UIListLayout",{
    Padding=UDim.new(0,3),
    SortOrder=Enum.SortOrder.LayoutOrder
},BootTerminal)

BootLines={}

function LoadingAccentHex(theme)
    return string.format("#%02X%02X%02X",
        math.floor(theme.Accent.R*255+0.5),
        math.floor(theme.Accent.G*255+0.5),
        math.floor(theme.Accent.B*255+0.5)
    )
end

-- decrypt effect: garbage characters cycle then settle on the real text
function LoadingScramble(label,finalText,richSuffix)
    task.spawn(function()
        if not label or not label.Parent then return end
        local garbage="ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789#%*+-="
        local length=#finalText
        for step=1,4 do
            if not label.Parent or LoadingCancelled then return end
            local scrambled=""
            for i=1,length do
                local character=finalText:sub(i,i)
                if character==" " then
                    scrambled=scrambled.." "
                else
                    local index=math.random(1,#garbage)
                    scrambled=scrambled..garbage:sub(index,index)
                end
            end
            label.Text=scrambled
            label.TextTransparency=0.35
            task.wait(0.035)
        end
        if not label.Parent or LoadingCancelled then return end
        label.Text=finalText..(richSuffix or "")
        label.TextTransparency=0
    end)
end

function AddBootLine(plainText,okSuffix)
    if not BootTerminal or not BootTerminal.Parent then return end
    local label=Create("TextLabel",{
        Size=UDim2.new(1,-20,0,13),
        BackgroundTransparency=1,
        Text="",
        TextColor3=CurrentTheme.Muted,
        TextSize=10,
        Font=Enum.Font.Code,
        TextXAlignment=Enum.TextXAlignment.Left,
        RichText=true,
        TextTransparency=1,
        ZIndex=211,
        LayoutOrder=#BootLines+1
    },BootTerminal)
    local entry={Label=label,Plain=plainText,Ok=okSuffix}
    table.insert(BootLines,entry)
    local richSuffix=nil
    if okSuffix then
        richSuffix=" <font color=\""..LoadingAccentHex(CurrentTheme).."\">"..okSuffix.."</font>"
    end
    LoadingScramble(label,plainText,richSuffix)
    return label
end

LoadingStatus=Create("TextLabel",{
    AnchorPoint=Vector2.new(0.5,0.5),
    Position=UDim2.fromScale(0.5,0.72),
    Size=UDim2.new(0.8,0,0,20),
    BackgroundTransparency=1,
    Text="INITIALIZING BUBBA",
    TextColor3=CurrentTheme.Muted,
    TextSize=9,
    Font=Enum.Font.GothamSemibold,
    TextTransparency=1,
    ZIndex=207
},LoadingScreen)

LoadingPercent=Create("TextLabel",{
    AnchorPoint=Vector2.new(1,0.5),
    Position=UDim2.new(0.78,0,0.77,0),
    Size=UDim2.fromOffset(55,18),
    BackgroundTransparency=1,
    Text="0%",
    TextColor3=CurrentTheme.Text,
    TextSize=10,
    Font=Enum.Font.GothamBold,
    TextTransparency=1,
    TextXAlignment=Enum.TextXAlignment.Right,
    ZIndex=207
},LoadingScreen)

ProgressBackground=Create("Frame",{
    AnchorPoint=Vector2.new(0.5,0.5),
    Position=UDim2.fromScale(0.5,0.81),
    Size=UDim2.new(0.34,0,0,4),
    BackgroundColor3=CurrentTheme.PanelLight,
    BackgroundTransparency=0.15,
    BorderSizePixel=0,
    ZIndex=207
},LoadingScreen)
Round(ProgressBackground,10)

ProgressFill=Create("Frame",{
    Size=UDim2.new(0,0,1,0),
    BackgroundColor3=CurrentTheme.Accent,
    BorderSizePixel=0,
    ClipsDescendants=true,
    ZIndex=208
},ProgressBackground)
Round(ProgressFill,10)

ProgressShimmer=Create("Frame",{
    Name="Shimmer",
    Size=UDim2.new(0.32,0,1,0),
    Position=UDim2.new(-0.32,0,0,0),
    BackgroundColor3=Color3.fromRGB(255,255,255),
    BackgroundTransparency=0.55,
    BorderSizePixel=0,
    ZIndex=209
},ProgressFill)

Create("UIGradient",{
    Transparency=NumberSequence.new({
        NumberSequenceKeypoint.new(0,1),
        NumberSequenceKeypoint.new(0.5,0.3),
        NumberSequenceKeypoint.new(1,1)
    })
},ProgressShimmer)

ProgressGradient=Create("UIGradient",{
    Color=ColorSequence.new({
        ColorSequenceKeypoint.new(0,CurrentTheme.Accent:Lerp(Color3.new(1,1,1),0.35)),
        ColorSequenceKeypoint.new(1,CurrentTheme.Accent)
    })
},ProgressFill)

LoadingFooter=Create("TextLabel",{
    AnchorPoint=Vector2.new(0.5,1),
    Position=UDim2.new(0.5,0,1,-22),
    Size=UDim2.new(0.8,0,0,18),
    BackgroundTransparency=1,
    Text="B U B B A   S C R I P T S",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.GothamMedium,
    TextTransparency=1,
    ZIndex=207
},LoadingScreen)

LoadingFinished=false
LoadingCancelled=false
LoadingStarted=false
KeyGatePending=false

function UpdateLoadingTheme(theme)
    if not LoadingScreen or not LoadingScreen.Parent then return end

    LoadingScreen.BackgroundColor3=theme.Background
    LoadingGradient.Color=ColorSequence.new({
        ColorSequenceKeypoint.new(0,Color3.fromRGB(5,5,9)),
        ColorSequenceKeypoint.new(0.5,theme.Background),
        ColorSequenceKeypoint.new(1,theme.Panel)
    })

    BackgroundGlow1.BackgroundColor3=theme.Accent
    BackgroundGlow2.BackgroundColor3=theme.Accent

    for _,streak in ipairs(LightStreaks) do
        streak.BackgroundColor3=theme.Accent
    end
    for _,particleData in ipairs(ParticleObjects) do
        particleData.Object.BackgroundColor3=theme.Accent
    end

    for _,ray in ipairs(GodRays:GetDescendants()) do
        if ray:IsA("Frame") then
            ray.BackgroundColor3=theme.Accent
        end
    end

    for _,letter in ipairs(BubbaTitleLetters) do
        letter.TextColor3=theme.Text
    end
    TitleUnderline.BackgroundColor3=theme.Accent
    BubbaSubtitle.TextColor3=theme.Muted

    BootTerminalStroke.Color=theme.Accent
    local accentHex=LoadingAccentHex(theme)
    for _,entry in ipairs(BootLines) do
        entry.Label.TextColor3=theme.Muted
        if entry.Ok then
            entry.Label.Text=entry.Plain.." <font color=\""..accentHex.."\">"..entry.Ok.."</font>"
        end
    end

    LoadingStatus.TextColor3=theme.Muted
    LoadingPercent.TextColor3=theme.Text
    LoadingFooter.TextColor3=theme.Muted
    ProgressBackground.BackgroundColor3=theme.PanelLight
    ProgressFill.BackgroundColor3=theme.Accent

    ProgressGradient.Color=ColorSequence.new({
        ColorSequenceKeypoint.new(0,theme.Accent:Lerp(Color3.new(1,1,1),0.35)),
        ColorSequenceKeypoint.new(1,theme.Accent)
    })
end

function StartLoadingAnimations()
    task.spawn(function()
        while LoadingScreen.Parent and not LoadingCancelled do
            Tween(BackgroundGlow1,{
                Position=UDim2.fromScale(0.72,0.32),
                Size=UDim2.fromScale(0.7,0.85)
            },5,Enum.EasingStyle.Sine)
            Tween(BackgroundGlow2,{
                Position=UDim2.fromScale(0.22,0.72),
                Size=UDim2.fromScale(0.65,0.7)
            },5,Enum.EasingStyle.Sine)
            task.wait(5)
            if not LoadingScreen.Parent or LoadingCancelled then break end
            Tween(BackgroundGlow1,{
                Position=UDim2.fromScale(0.25,0.45),
                Size=UDim2.fromScale(0.55,0.7)
            },5,Enum.EasingStyle.Sine)
            Tween(BackgroundGlow2,{
                Position=UDim2.fromScale(0.8,0.65),
                Size=UDim2.fromScale(0.5,0.6)
            },5,Enum.EasingStyle.Sine)
            task.wait(5)
        end
    end)

    task.spawn(function()
        while LoadingScreen.Parent and not LoadingCancelled do
            Tween(LoadingGradient,{Rotation=LoadingGradient.Rotation+90},8,Enum.EasingStyle.Linear)
            task.wait(8)
        end
    end)

    for index,streak in ipairs(LightStreaks) do
        task.spawn(function()
            while LoadingScreen.Parent and not LoadingCancelled do
                streak.Position=UDim2.new(-0.35,0,0.15+(index*0.16),0)
                local tween=Tween(streak,{
                    Position=UDim2.new(1.35,0,0.15+(index*0.16),0)
                },math.random(45,70)/10,Enum.EasingStyle.Linear)
                if tween then tween.Completed:Wait() end
                if LoadingCancelled or not LoadingScreen.Parent then break end
                task.wait(math.random(1,3))
            end
        end)
    end

    for _,particleData in ipairs(ParticleObjects) do
        task.spawn(function()
            local particle=particleData.Object
            while LoadingScreen.Parent and not LoadingCancelled do
                Tween(particle,{
                    Position=UDim2.fromScale(math.random(5,95)/100,math.random(5,95)/100),
                    BackgroundTransparency=math.random(25,75)/100
                },particleData.Duration,Enum.EasingStyle.Sine)
                task.wait(particleData.Duration)
            end
        end)
    end

    -- god rays slowly rotate above the title
    task.spawn(function()
        while LoadingScreen.Parent and not LoadingCancelled do
            local tween=Tween(GodRays,{Rotation=GodRays.Rotation+360},7,Enum.EasingStyle.Linear)
            if tween then tween.Completed:Wait() end
        end
    end)

    -- shimmer light sweeps across the progress bar
    task.spawn(function()
        while LoadingScreen.Parent and not LoadingCancelled do
            ProgressShimmer.Position=UDim2.new(-0.32,0,0,0)
            local sweep=Tween(ProgressShimmer,{Position=UDim2.new(1,0,0,0)},0.85,Enum.EasingStyle.Linear)
            if sweep then sweep.Completed:Wait() end
            task.wait(0.35)
        end
    end)
end

function FadeLoadingScreen()
    if not LoadingScreen or not LoadingScreen.Parent then return end
    LoadingCancelled=true
    local fadeTweens={}

    -- the interface gathers back into the core one last time
    local ExitRing=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(0.5,0,0.34,0),
        Size=UDim2.fromOffset(90,90),
        BackgroundTransparency=1,
        BorderSizePixel=0,
        ZIndex=250
    },LoadingScreen)
    Round(ExitRing,100)
    local ExitRingStroke=Stroke(ExitRing,CurrentTheme.Accent,0.1,3)
    Tween(ExitRing,{Size=UDim2.fromOffset(430,430)},0.5,Enum.EasingStyle.Quart)
    Tween(ExitRingStroke,{Transparency=1},0.5)

    local function AddFade(object,properties,duration)
        if object and object.Parent then
            local tween=Tween(object,properties,duration)
            if tween then table.insert(fadeTweens,tween) end
        end
    end

    AddFade(LoadingScreen,{BackgroundTransparency=1},0.55)

    for _,object in ipairs(LoadingScreen:GetDescendants()) do
        if object:IsA("Frame") then
            AddFade(object,{BackgroundTransparency=1},0.45)
        elseif object:IsA("TextLabel") or object:IsA("TextButton") then
            AddFade(object,{TextTransparency=1,BackgroundTransparency=1},0.45)
        elseif object:IsA("UIStroke") then
            AddFade(object,{Transparency=1},0.45)
        elseif object:IsA("ImageLabel") or object:IsA("ImageButton") then
            AddFade(object,{ImageTransparency=1,BackgroundTransparency=1},0.45)
        end
    end

    if #fadeTweens>0 then
        local remaining=#fadeTweens
        local finishedEvent=Instance.new("BindableEvent")
        local released=false
        local function ReleaseFade()
            if released then return end
            released=true
            pcall(function()
                finishedEvent:Fire()
            end)
        end
        for _,tween in ipairs(fadeTweens) do
            local counted=false
            tween.Completed:Connect(function()
                if counted then return end
                counted=true
                remaining-=1
                if remaining<=0 then ReleaseFade() end
            end)
        end
        -- hard release: even if an executor never delivers a Completed event,
        -- the fade still ends and the boot sequence continues
        task.delay(0.9,ReleaseFade)
        if remaining>0 then finishedEvent.Event:Wait() end
        pcall(function()
            finishedEvent:Destroy()
        end)
    end

    task.wait(0.08)
    if LoadingScreen and LoadingScreen.Parent then
        LoadingScreen:Destroy()
    end
end

local Main=Create("Frame",{
    Name="Main",
    Size=UDim2.fromOffset(760,460),
    Position=UDim2.new(0.5,-380,0.5,-230),
    BackgroundColor3=CurrentTheme.Background,
    BackgroundTransparency=0,
    BorderSizePixel=0,
    ClipsDescendants=true,
    Visible=false
},ScreenGui)
Round(Main,12)

local IsMobile = UIS.TouchEnabled

MobileToggle=nil
MobileMinus=nil
MobileNotification=nil
MobileNotificationStroke=nil
MobileNotificationAccent=nil
MobileNotificationTitle=nil
MobileNotificationDescription=nil
MobileToggleDragging = false
MobileToggleDragStart=nil
MobileToggleStartPosition=nil
MobileToggleMoved = false
MobileUIHidden = false
MobileFadeTweens = {}
MobileOriginalTransparency = {}

local function CacheMobileTransparency()
    MobileOriginalTransparency={}

    local function CacheObject(object)
        local values={}

        if object:IsA("GuiObject") then
            values.BackgroundTransparency=object.BackgroundTransparency
        end

        if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
            values.TextTransparency=object.TextTransparency
            values.TextStrokeTransparency=object.TextStrokeTransparency
        end

        if object:IsA("ImageLabel") or object:IsA("ImageButton") then
            values.ImageTransparency=object.ImageTransparency
        end

        if object:IsA("UIStroke") then
            values.Transparency=object.Transparency
        end

        if next(values) then
            MobileOriginalTransparency[object]=values
        end
    end

    CacheObject(Main)

    for _,object in ipairs(Main:GetDescendants()) do
        CacheObject(object)
    end
end

local function CancelMobileFadeTweens()
    for _,tween in ipairs(MobileFadeTweens) do
        pcall(function()
            tween:Cancel()
        end)
    end
    table.clear(MobileFadeTweens)
end

local function FadeMobileObject(object,properties,duration)
    if not object or not object.Parent then return end

    local tween=Tween(object,properties,duration,Enum.EasingStyle.Quart)
    if tween then
        table.insert(MobileFadeTweens,tween)
    end
end

local function HideMobileMain()
    if unloading or MobileUIHidden or KeyGatePending then return end

    -- if a boot fallback path never cached transparencies (e.g. the
    -- supervisor force-revealed the window), cache them now so the
    -- Right Shift / B fade still works on every platform
    if not next(MobileOriginalTransparency) then
        CacheMobileTransparency()
    end

    MobileUIHidden=true
    CancelMobileFadeTweens()

    for object,values in pairs(MobileOriginalTransparency) do
        if object and object.Parent then
            local properties={}

            for property in pairs(values) do
                properties[property]=1
            end

            FadeMobileObject(object,properties,0.22)
        end
    end

    task.delay(0.24,function()
        if unloading or not ScreenGui.Parent or not MobileUIHidden then return end

        Main.Visible=false

        if MobileToggle and MobileToggle.Parent then
            MobileToggle.Visible=true
            MobileToggle.Size=UDim2.fromOffset(0,0)
            MobileToggle.BackgroundTransparency=1
            MobileToggle.TextTransparency=1
            Tween(MobileToggle,{
                Size=UDim2.fromOffset(48,48),
                BackgroundTransparency=0.15,
                TextTransparency=0
            },0.45,Enum.EasingStyle.Back)
        end
    end)
end

local function ShowMobileMain()
    if unloading or not MobileUIHidden or KeyGatePending then return end

    MobileUIHidden=false
    CancelMobileFadeTweens()

    if MobileToggle and MobileToggle.Parent then
        Tween(MobileToggle,{
            BackgroundTransparency=1,
            TextTransparency=1
        },0.12)
    end

    Main.Visible=true

    for object,values in pairs(MobileOriginalTransparency) do
        if object and object.Parent then
            FadeMobileObject(object,values,0.25)
        end
    end

    task.delay(0.27,function()
        if unloading or not ScreenGui.Parent or MobileUIHidden then return end

        for object,values in pairs(MobileOriginalTransparency) do
            if object and object.Parent then
                for property,value in pairs(values) do
                    pcall(function()
                        object[property]=value
                    end)
                end
            end
        end

        if MobileToggle and MobileToggle.Parent then
            MobileToggle.Visible=false
            MobileToggle.BackgroundTransparency=0.15
            MobileToggle.TextTransparency=0
            MobileToggle.Size=UDim2.fromOffset(48,48)
        end
    end)
end

-- the reopen bubble is built on every device now: Right Shift hides the
-- hub on PC, the minus button hides it on mobile, and B reopens it anywhere
do
    MobileToggle = Create("TextButton",{
        Name="MobileBButton",
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(1,-28,0.5,0),
        Size=UDim2.fromOffset(48,48),
        BackgroundColor3=Color3.fromRGB(0,0,0),
        BackgroundTransparency=0.15,
        BorderSizePixel=0,
        Text="B",
        TextColor3=Color3.new(1,1,1),
        TextSize=21,
        Font=Enum.Font.GothamBlack,
        AutoButtonColor=false,
        Visible=false,
        Active=true,
        ZIndex=310
    },ScreenGui)

    Round(MobileToggle,24)
    local MobileToggleStroke=Stroke(MobileToggle,UIAccent,0.2,1.5)

    -- gentle glow pulse while the bubble is visible
    task.spawn(function()
        while ScreenGui.Parent do
            if MobileToggle.Visible and MobileToggle.BackgroundTransparency<0.9 then
                if MobileToggleStroke and MobileToggleStroke.Parent then
                    MobileToggleStroke.Transparency=0.1
                    Tween(MobileToggleStroke,{Transparency=0.75},1.1)
                end
                task.wait(1.1)
                if MobileToggle.Visible and MobileToggleStroke and MobileToggleStroke.Parent then
                    MobileToggleStroke.Transparency=0.75
                    Tween(MobileToggleStroke,{Transparency=0.1},1.1)
                end
                task.wait(1.1)
            else
                task.wait(0.3)
            end
        end
    end)

    MobileToggle.InputBegan:Connect(function(input)
        if unloading then return end

        if input.UserInputType==Enum.UserInputType.Touch
            or input.UserInputType==Enum.UserInputType.MouseButton1 then

            MobileToggleDragging=true
            MobileToggleMoved=false
            MobileToggleDragStart=input.Position
            MobileToggleStartPosition=MobileToggle.Position
            Tween(MobileToggle,{Size=UDim2.fromOffset(42,42)},0.1)

            input.Changed:Connect(function()
                if input.UserInputState==Enum.UserInputState.End then
                    MobileToggleDragging=false
                    Tween(MobileToggle,{Size=UDim2.fromOffset(48,48)},0.15,Enum.EasingStyle.Back)

                    -- keep the bubble fully on screen after dragging
                    if MobileToggleMoved then
                        local camera=workspace.CurrentCamera

                        if camera then
                            local viewport=camera.ViewportSize
                            local half=24
                            local cx=MobileToggle.AbsolutePosition.X+MobileToggle.AbsoluteSize.X/2
                            local cy=MobileToggle.AbsolutePosition.Y+MobileToggle.AbsoluteSize.Y/2

                            cx=math.clamp(cx,half+2,viewport.X-half-2)
                            cy=math.clamp(cy,half+2,viewport.Y-half-2)

                            Tween(MobileToggle,{Position=UDim2.new(0,cx,0,cy)},0.2)
                        end
                    end
                end
            end)
        end
    end)

    UIS.InputChanged:Connect(function(input)
        if MobileToggleDragging and not unloading then
            if input.UserInputType==Enum.UserInputType.Touch
                or input.UserInputType==Enum.UserInputType.MouseMovement then

                local delta=input.Position-MobileToggleDragStart

                if delta.Magnitude>12 then
                    MobileToggleMoved=true
                end

                MobileToggle.Position=UDim2.new(
                    MobileToggleStartPosition.X.Scale,
                    MobileToggleStartPosition.X.Offset+delta.X,
                    MobileToggleStartPosition.Y.Scale,
                    MobileToggleStartPosition.Y.Offset+delta.Y
                )
            end
        end
    end)

    MobileToggle.Activated:Connect(function()
        if unloading or MobileToggleMoved then return end
        ShowMobileMain()
    end)

    -- the device-detection corner toast is PC ONLY: on mobile the B/minus
    -- flow is already self-explanatory, so no popup
    if not IsMobile then
        MobileNotification = Create("Frame",{
            Name="DeviceDetectionNotification",
            AnchorPoint=Vector2.new(1,1),
            Position=UDim2.new(1,340,1,-76),
            Size=UDim2.fromOffset(310,105),
            BackgroundColor3=CurrentTheme.PanelLight,
            BorderSizePixel=0,
            Visible=false,
            ZIndex=320
        },ScreenGui)

    Round(MobileNotification,10)
    MobileNotificationStroke = Stroke(MobileNotification,UIAccent,0.35,1.2)

    MobileNotificationAccent = Create("Frame",{
        Name="AccentLine",
        Position=UDim2.fromOffset(0,12),
        Size=UDim2.new(0,3,1,-24),
        BackgroundColor3=UIAccent,
        BorderSizePixel=0,
        ZIndex=321
    },MobileNotification)

    Round(MobileNotificationAccent,5)

    Create("TextLabel",{
        Position=UDim2.fromOffset(17,13),
        Size=UDim2.new(1,-32,0,22),
        BackgroundTransparency=1,
        Text="●  DEVICE DETECTION",
        TextColor3=UIAccent,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left,
        ZIndex=322
    },MobileNotification)

    MobileNotificationTitle = Create("TextLabel",{
        Position=UDim2.fromOffset(17,35),
        Size=UDim2.new(1,-32,0,23),
        BackgroundTransparency=1,
        Text="PC DETECTED",
        TextColor3=CurrentTheme.Text,
        TextSize=14,
        Font=Enum.Font.GothamBlack,
        TextXAlignment=Enum.TextXAlignment.Left,
        ZIndex=322
    },MobileNotification)

    MobileNotificationDescription = Create("TextLabel",{
        Position=UDim2.fromOffset(17,62),
        Size=UDim2.new(1,-32,0,34),
        BackgroundTransparency=1,
        Text="Right Shift closes and reopens the menu.\nDrag the B bubble anywhere on your screen.",
        TextColor3=CurrentTheme.Muted,
        TextSize=8,
        Font=Enum.Font.Gotham,
        TextWrapped=true,
        TextXAlignment=Enum.TextXAlignment.Left,
        TextYAlignment=Enum.TextYAlignment.Center,
        ZIndex=322
    },MobileNotification)
    end -- PC-only notification gate
end -- reopen bubble / device chrome block

local function ShowMobileNotification()
    -- the device-detection corner toast is PC only; mobile keeps its clean
    -- B/minus flow without the popup
    if IsMobile or unloading then return end
    if not MobileNotification or not MobileNotification.Parent then return end

    MobileNotification.Visible=true
    MobileNotification.Position=UDim2.new(1,340,1,-76)

    Tween(MobileNotification,{
        Position=UDim2.new(1,-22,1,-76)
    },0.45,Enum.EasingStyle.Back)

    task.delay(5.5,function()
        if unloading or not MobileNotification or not MobileNotification.Parent then return end

        local tween=Tween(MobileNotification,{
            Position=UDim2.new(1,340,1,-76)
        },0.35,Enum.EasingStyle.Quart)

        if tween then
            tween.Completed:Wait()
        end

        if MobileNotification and MobileNotification.Parent then
            MobileNotification.Visible=false
        end
    end)
end

local MainStroke=Stroke(Main,Color3.fromRGB(43,42,50),0.15)

-- PC keybind: Right Shift closes and reopens the hub, mirroring the mobile
-- B bubble (gameProcessed keeps it inert while typing in settings boxes)
UIS.InputBegan:Connect(function(input,gameProcessed)
    if IsMobile or unloading or not ScreenGui.Parent then return end
    if gameProcessed then return end
    if input.KeyCode~=Enum.KeyCode.RightShift then return end

    if MobileUIHidden then
        ShowMobileMain()
    else
        HideMobileMain()
    end
end)

Create("UISizeConstraint",{
    MinSize=Vector2.new(MIN_WIDTH,MIN_HEIGHT),
    MaxSize=Vector2.new(MAX_WIDTH,MAX_HEIGHT)
},Main)

local Header=Create("Frame",{
    Name="Header",
    Size=UDim2.new(1,0,0,88),
    BackgroundColor3=CurrentTheme.Panel,
    BorderSizePixel=0
},Main)

if IsMobile then
    MobileMinus = Create("TextButton",{
        Name="MobileMinusButton",
        AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-12,0,16),
        Size=UDim2.fromOffset(32,32),
        BackgroundColor3=ButtonColor(),
        BorderSizePixel=0,
        Text="−",
        TextColor3=CurrentTheme.Text,
        TextSize=23,
        Font=Enum.Font.GothamBold,
        AutoButtonColor=false,
        Visible=true,
        ZIndex=15
    },Header)

    Round(MobileMinus,8)
    Stroke(MobileMinus,UIAccent,0.25,1.2)

    MobileMinus.Activated:Connect(HideMobileMain)
end

Create("TextLabel",{
    Size=UDim2.fromOffset(35,35),
    Position=UDim2.fromOffset(20,15),
    BackgroundTransparency=1,
    Text="💫",
    TextSize=25,
    Font=Enum.Font.Gotham,
    TextColor3=CurrentTheme.Text
},Header)

Create("TextLabel",{
    Position=UDim2.fromOffset(65,15),
    Size=UDim2.new(0,300,0,24),
    BackgroundTransparency=1,
    Text="Good morning, "..Player.DisplayName,
    TextColor3=CurrentTheme.Text,
    TextSize=15,
    Font=Enum.Font.GothamSemibold,
    TextXAlignment=Enum.TextXAlignment.Left
},Header)

Create("TextLabel",{
    Position=UDim2.fromOffset(66,41),
    Size=UDim2.new(0,260,0,18),
    BackgroundTransparency=1,
    Text="B U B B A   S C R I P T S",
    TextColor3=CurrentTheme.Muted,
    TextSize=9,
    Font=Enum.Font.GothamMedium,
    TextXAlignment=Enum.TextXAlignment.Left
},Header)

local Clock=Create("TextLabel",{
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-64,0,18),
    Size=UDim2.fromOffset(150,22),
    BackgroundTransparency=1,
    Text="--:--",
    TextColor3=CurrentTheme.Text,
    TextSize=14,
    Font=Enum.Font.GothamSemibold,
    TextXAlignment=Enum.TextXAlignment.Right
},Header)

local DateLabel=Create("TextLabel",{
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-64,0,42),
    Size=UDim2.fromOffset(150,18),
    BackgroundTransparency=1,
    Text="---",
    TextColor3=CurrentTheme.Muted,
    TextSize=10,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Right
},Header)

task.spawn(function()
    while ScreenGui.Parent do
        local now=DateTime.now()
        local success,timeText,dateText=pcall(function()
            return now:FormatLocalTime("h:mm a","en-us"),
                now:FormatLocalTime("ddd, MMM D","en-us")
        end)
        if success then
            Clock.Text=timeText
            DateLabel.Text=dateText
        end
        task.wait(1)
    end
end)

local TabBar=Create("Frame",{
    Name="TabBar",
    Position=UDim2.fromOffset(0,88),
    Size=UDim2.new(1,0,0,48),
    BackgroundColor3=CurrentTheme.Background,
    BorderSizePixel=0
},Main)

Create("UIListLayout",{
    FillDirection=Enum.FillDirection.Horizontal,
    HorizontalAlignment=Enum.HorizontalAlignment.Left,
    VerticalAlignment=Enum.VerticalAlignment.Center,
    SortOrder=Enum.SortOrder.LayoutOrder,
    Padding=UDim.new(0,7)
},TabBar)

Create("UIPadding",{
    PaddingLeft=UDim.new(0,18),
    PaddingRight=UDim.new(0,18)
},TabBar)

local Content=Create("Frame",{
    Name="Content",
    Position=UDim2.fromOffset(14,148),
    Size=UDim2.new(1,-28,1,-162),
    BackgroundColor3=CurrentTheme.Panel,
    BorderSizePixel=0
},Main)
Round(Content,9)

local ContentStroke=Stroke(Content,Color3.fromRGB(38,37,45),0.35)

local Pages={}
local Tabs={}
local Indicators={}

local TabNames={"HOME","VISUALS","CONFIGS","TELEPORT","SETTINGS","INFO","MM2","FRUITS","DOORS","TOWER"}
-- tab order: HOME, VISUALS, CONFIGS, TELEPORT, SETTINGS, INFO, MM2, TOWER, OWNER last
-- the tab buttons shrink automatically so the MM2 tab always fits the bar
TabButtonWidth=(#TabNames>=7) and math.floor((724-7*(#TabNames-1))/#TabNames) or 105
-- the owner tab rides at the end of the bar; the toggle in Home
-- decides whether the button is visible this session
if IsOwner then
    table.insert(TabNames,"OWNER")
end
local SelectedTab
local IndicatorTween

local function SelectTab(tabName)
    if SelectedTab==tabName or unloading then return end
    SelectedTab=tabName

    for name,button in pairs(Tabs) do
        local selected=name==tabName
        Tween(button,{
            BackgroundColor3=selected and CurrentTheme.PanelLight or CurrentTheme.Background,
            TextColor3=selected and CurrentTheme.Text or CurrentTheme.Muted
        },0.16)

        local indicator=Indicators[name]
        if selected then
            indicator.Visible=true
            indicator.BackgroundColor3=UIAccent
            indicator.Size=UDim2.new(0,0,0,2)
            if IndicatorTween then IndicatorTween:Cancel() end
            IndicatorTween=Tween(indicator,{Size=UDim2.new(0.45,0,0,2)},0.22)
        else
            Tween(indicator,{Size=UDim2.new(0,0,0,2)},0.12)
            task.delay(0.13,function()
                if SelectedTab~=name and indicator.Parent then
                    indicator.Visible=false
                end
            end)
        end
        Pages[name].Visible=selected
    end
end

for index,tabName in ipairs(TabNames) do
    local Page=Create("Frame",{
        Name=tabName.."Page",
        Size=UDim2.fromScale(1,1),
        BackgroundTransparency=1,
        Visible=false
    },Content)
    Pages[tabName]=Page

    local Button=Create("TextButton",{
        Name=tabName.."Tab",
        Size=UDim2.fromOffset(TabButtonWidth,34),
        BackgroundColor3=CurrentTheme.Background,
        BorderSizePixel=0,
        Text=tabName,
        TextColor3=CurrentTheme.Muted,
        TextSize=10,
        Font=Enum.Font.GothamSemibold,
        AutoButtonColor=false,
        LayoutOrder=index
    },TabBar)
    Round(Button,6)

    local Indicator=Create("Frame",{
        Name="ThemeIndicator",
        AnchorPoint=Vector2.new(0.5,1),
        Position=UDim2.new(0.5,0,1,-1),
        Size=UDim2.new(0,0,0,2),
        BackgroundColor3=UIAccent,
        BorderSizePixel=0,
        Visible=false
    },Button)
    Round(Indicator,5)

    Tabs[tabName]=Button
    Indicators[tabName]=Indicator

    Button.MouseButton1Click:Connect(function()
        SelectTab(tabName)
    end)
end

------------------------------------------------------------
-- OWNER TAB BUTTON | compact rainbow pill for adenrobers
-- deliberately narrower than the other tabs so the bar still
-- fits the 760px window: a small crown chip that stands apart
------------------------------------------------------------
if IsOwner then
    local OwnerTabButton=Tabs.OWNER
    OwnerTabButton.Size=UDim2.fromOffset(52,34)
    OwnerTabButton.Text=""

    Stroke(OwnerTabButton,OwnerGold,0.25,1)

    local OwnerTabWash=Create("UIGradient",{
        Color=OwnerRainbow(),
        Rotation=25,
        Transparency=NumberSequence.new(0.55)
    },OwnerTabButton)

    local OwnerTabLabel=Create("TextLabel",{
        Name="OwnerTabLabel",
        Size=UDim2.fromScale(1,1),
        BackgroundTransparency=1,
        Text="OWNER",
        TextColor3=Color3.fromRGB(255,255,255),
        TextSize=9,
        Font=Enum.Font.GothamBold
    },OwnerTabButton)

    local OwnerTabTextWash=Create("UIGradient",{
        Color=OwnerRainbow(),
        Rotation=20
    },OwnerTabLabel)

    table.insert(OwnerRainbowGradients,OwnerTabWash)
    table.insert(OwnerRainbowGradients,OwnerTabTextWash)

    -- one shared clock: every owner gradient in the hub slides
    -- along the same seamless rainbow cycle
    task.spawn(function()
        local ownerClock=0
        while ScreenGui.Parent do
            if not unloading then
                ownerClock=(ownerClock+0.005)%1
                local ownerOffset=Vector2.new(ownerClock,0)
                for _,gradient in ipairs(OwnerRainbowGradients) do
                    if gradient and gradient.Parent then
                        gradient.Offset=ownerOffset
                    end
                end
            end
            task.wait(1/30)
        end
    end)
end

Create("TextLabel",{
    Position=UDim2.fromOffset(20,12),
    Size=UDim2.new(1,-40,0,25),
    BackgroundTransparency=1,
    Text="System Information",
    TextColor3=CurrentTheme.Text,
    TextSize=18,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},Pages.INFO)

Create("TextLabel",{
    Position=UDim2.fromOffset(21,37),
    Size=UDim2.new(1,-42,0,18),
    BackgroundTransparency=1,
    Text="Live details about your player, device, and session.",
    TextColor3=CurrentTheme.Muted,
    TextSize=10,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},Pages.INFO)

local InfoScroll=Create("ScrollingFrame",{
    Name="InformationScroll",
    Position=UDim2.fromOffset(20,65),
    Size=UDim2.new(1,-40,1,-78),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ScrollBarThickness=3,
    ScrollBarImageColor3=UIAccent,
    ScrollingDirection=Enum.ScrollingDirection.Y,
    CanvasSize=UDim2.new(0,0,0,0),
    AutomaticCanvasSize=Enum.AutomaticSize.Y
},Pages.INFO)
InfoScroll.ScrollBarImageTransparency=0.15

Create("UIGridLayout",{
    CellSize=UDim2.new(0.5,-7,0,62),
    CellPadding=UDim2.fromOffset(10,9),
    SortOrder=Enum.SortOrder.LayoutOrder
},InfoScroll)

local InfoValues={}

local function CreateInfoCard(key,title,initialValue,order)
    local Card=Create("Frame",{
        Name=key.."InfoCard",
        BackgroundColor3=CurrentTheme.PanelLight,
        BorderSizePixel=0,
        LayoutOrder=order
    },InfoScroll)
    Round(Card,7)
    local CardStroke=Stroke(Card,CurrentTheme.Accent,0.78,1)

    Create("Frame",{
        Name="AccentBar",
        Position=UDim2.fromOffset(0,10),
        Size=UDim2.new(0,3,1,-20),
        BackgroundColor3=CurrentTheme.Accent,
        BorderSizePixel=0
    },Card)

    Create("TextLabel",{
        Position=UDim2.fromOffset(12,8),
        Size=UDim2.new(1,-22,0,15),
        BackgroundTransparency=1,
        Text=title,
        TextColor3=CurrentTheme.Muted,
        TextSize=9,
        Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Left
    },Card)

    local ValueLabel=Create("TextLabel",{
        Name="Value",
        Position=UDim2.fromOffset(12,27),
        Size=UDim2.new(1,-22,0,23),
        BackgroundTransparency=1,
        Text=tostring(initialValue),
        TextColor3=CurrentTheme.Text,
        TextSize=12,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd
    },Card)

    InfoValues[key]={Value=ValueLabel,Card=Card,Stroke=CardStroke}
    return ValueLabel
end

CreateInfoCard("DisplayName","DISPLAY NAME",Player.DisplayName,1)
CreateInfoCard("Username","USERNAME","@"..Player.Name,2)
CreateInfoCard("UserId","USER ID",Player.UserId,3)
CreateInfoCard("AccountAge","ACCOUNT AGE",tostring(Player.AccountAge).." days",4)
CreateInfoCard("FPS","CURRENT FPS","Calculating...",5)

local function DetectExecutor()
    local executorName="Not detected"
    local success,result=pcall(function()
        local identifyFunction=identifyexecutor or getexecutorname
        if type(identifyFunction)=="function" then
            local detectedName=identifyFunction()
            if detectedName and tostring(detectedName)~="" then
                return tostring(detectedName)
            end
        end
        if type(syn)=="table" then return "Synapse X" end
        if type(getgenv)=="function" then return "Executor environment" end
        if KRNL_LOADED then return "KRNL" end
        if fluxus then return "Fluxus" end
        return "Not detected"
    end)
    if success and result then executorName=tostring(result) end
    return executorName
end

CreateInfoCard("Executor","EXECUTOR",DetectExecutor(),6)

local function GetDeviceType()
    if UIS.GamepadEnabled and not UIS.KeyboardEnabled and not UIS.TouchEnabled then
        return "Console"
    elseif UIS.TouchEnabled and not UIS.KeyboardEnabled then
        return "Mobile"
    elseif UIS.KeyboardEnabled then
        return "PC / Desktop"
    elseif UIS.TouchEnabled then
        return "Touch Device"
    end
    return "Unknown"
end

CreateInfoCard("Device","DEVICE TYPE",GetDeviceType(),7)
CreateInfoCard("GameName","GAME NAME",DetectedGame.Name or "Detecting...",8)
CreateInfoCard("PlaceId","PLACE ID",game.PlaceId,9)
CreateInfoCard("Players","PLAYERS IN SERVER",#Players:GetPlayers(),10)
CreateInfoCard("ServerId","SERVER JOB ID",game.JobId~="" and game.JobId or "Not available",11)
CreateInfoCard("Membership","ACCOUNT MEMBERSHIP",tostring(Player.MembershipType):gsub("Enum.MembershipType.",""),12)

local function UpdateInfoValue(key,value)
    local info=InfoValues[key]
    if info and info.Value and info.Value.Parent then
        info.Value.Text=tostring(value)
    end
end

-- game auto-detection: this card fills in the moment the marketplace
-- lookup lands, or instantly for games in the offline database
OnGameResolved(function(name)
    UpdateInfoValue("GameName",name)
end)

local fpsFrames=0
local fpsElapsed=0

RunService.RenderStepped:Connect(function(deltaTime)
    fpsFrames+=1
    fpsElapsed+=deltaTime
    if fpsElapsed>=1 then
        local currentFPS=math.floor(fpsFrames/fpsElapsed+0.5)
        UpdateInfoValue("FPS",tostring(currentFPS).." FPS")
        fpsFrames=0
        fpsElapsed=0
    end
end)

Players.PlayerAdded:Connect(function()
    UpdateInfoValue("Players",#Players:GetPlayers())
end)

Players.PlayerRemoving:Connect(function()
    task.defer(function()
        UpdateInfoValue("Players",#Players:GetPlayers())
    end)
end)

Player:GetPropertyChangedSignal("DisplayName"):Connect(function()
    UpdateInfoValue("DisplayName",Player.DisplayName)
end)

UIS.LastInputTypeChanged:Connect(function()
    UpdateInfoValue("Device",GetDeviceType())
end)

task.spawn(function()
    while ScreenGui.Parent do
        UpdateInfoValue("Executor",DetectExecutor())
        UpdateInfoValue("Players",#Players:GetPlayers())
        UpdateInfoValue("Device",GetDeviceType())
        task.wait(5)
    end
end)

Create("TextLabel",{
    Position=UDim2.fromOffset(20,12),
    Size=UDim2.new(1,-40,0,25),
    BackgroundTransparency=1,
    Text="Appearance",
    TextColor3=CurrentTheme.Text,
    TextSize=18,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},Pages.SETTINGS)

Create("TextLabel",{
    Position=UDim2.fromOffset(21,37),
    Size=UDim2.new(1,-42,0,18),
    BackgroundTransparency=1,
    Text="Choose a look for your interface.",
    TextColor3=CurrentTheme.Muted,
    TextSize=10,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},Pages.SETTINGS)

local SettingsScroll=Create("ScrollingFrame",{
    Name="SettingsScroll",
    Position=UDim2.fromOffset(20,65),
    Size=UDim2.new(1,-40,1,-153),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ScrollBarThickness=3,
    ScrollBarImageColor3=UIAccent,
    ScrollingDirection=Enum.ScrollingDirection.Y,
    CanvasSize=UDim2.new(0,0,0,345),
    AutomaticCanvasSize=Enum.AutomaticSize.None
},Pages.SETTINGS)
SettingsScroll.ScrollBarImageTransparency=0.15

local ThemePanel=Create("Frame",{
    Name="ThemeSelector",
    Size=UDim2.new(1,0,0,345),
    BackgroundColor3=CurrentTheme.PanelLight,
    BorderSizePixel=0
},SettingsScroll)
Round(ThemePanel,9)

local ThemePanelStroke=Stroke(ThemePanel,Color3.fromRGB(55,55,65),0.45)

Create("TextLabel",{
    Position=UDim2.fromOffset(13,10),
    Size=UDim2.new(1,-26,0,18),
    BackgroundTransparency=1,
    Text="INTERFACE THEMES  •  24 AVAILABLE",
    TextColor3=CurrentTheme.Muted,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},ThemePanel)

local ThemeChoices=Create("ScrollingFrame",{
    Name="ThemeChoices",
    Position=UDim2.fromOffset(12,35),
    Size=UDim2.new(0.46,-12,1,-45),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ScrollBarThickness=3,
    ScrollBarImageColor3=UIAccent,
    ScrollingDirection=Enum.ScrollingDirection.Y,
    CanvasSize=UDim2.new(0,0,0,0),
    AutomaticCanvasSize=Enum.AutomaticSize.Y,
    ClipsDescendants=true
},ThemePanel)
ThemeChoices.ScrollBarImageTransparency=0.15

Create("UIGridLayout",{
    CellSize=UDim2.new(0.5,-5,0,43),
    CellPadding=UDim2.fromOffset(7,7),
    SortOrder=Enum.SortOrder.LayoutOrder
},ThemeChoices)

local ThemeButtons={}

local PreviewPanel=Create("Frame",{
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-12,0,35),
    Size=UDim2.new(0.49,0,0,125),
    BackgroundColor3=CurrentTheme.Background,
    BorderSizePixel=0
},ThemePanel)
Round(PreviewPanel,7)

local PreviewStroke=Stroke(PreviewPanel,UIAccent,0.35)

Create("TextLabel",{
    Position=UDim2.fromOffset(10,7),
    Size=UDim2.new(1,-20,0,14),
    BackgroundTransparency=1,
    Text="LIVE PREVIEW",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},PreviewPanel)

local PreviewHeader=Create("Frame",{
    Position=UDim2.fromOffset(9,27),
    Size=UDim2.new(1,-18,0,25),
    BackgroundColor3=CurrentTheme.Panel,
    BorderSizePixel=0
},PreviewPanel)
Round(PreviewHeader,5)

local PreviewDot=Create("Frame",{
    Position=UDim2.fromOffset(7,8),
    Size=UDim2.fromOffset(8,8),
    BackgroundColor3=UIAccent,
    BorderSizePixel=0
},PreviewHeader)
Round(PreviewDot,10)

Create("TextLabel",{
    Position=UDim2.fromOffset(21,0),
    Size=UDim2.new(1,-27,1,0),
    BackgroundTransparency=1,
    Text="BUBBA SCRIPTS",
    TextColor3=CurrentTheme.Text,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},PreviewHeader)

local PreviewCard=Create("Frame",{
    Position=UDim2.fromOffset(9,59),
    Size=UDim2.new(1,-18,0,35),
    BackgroundColor3=CurrentTheme.PanelLight,
    BorderSizePixel=0
},PreviewPanel)
Round(PreviewCard,5)

Create("TextLabel",{
    Position=UDim2.fromOffset(8,3),
    Size=UDim2.new(1,-16,0,13),
    BackgroundTransparency=1,
    Text="Welcome back",
    TextColor3=CurrentTheme.Text,
    TextSize=8,
    Font=Enum.Font.GothamSemibold,
    TextXAlignment=Enum.TextXAlignment.Left
},PreviewCard)

Create("TextLabel",{
    Position=UDim2.fromOffset(8,17),
    Size=UDim2.new(1,-16,0,12),
    BackgroundTransparency=1,
    Text="Your interface preview",
    TextColor3=CurrentTheme.Muted,
    TextSize=7,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},PreviewCard)

local PreviewAccent=Create("Frame",{
    Position=UDim2.fromOffset(9,101),
    Size=UDim2.new(0.48,0,0,4),
    BackgroundColor3=UIAccent,
    BorderSizePixel=0
},PreviewPanel)
Round(PreviewAccent,5)

local PreviewAccent2=Create("Frame",{
    Position=UDim2.new(0.53,0,0,101),
    Size=UDim2.new(0.39,0,0,4),
    BackgroundColor3=UIAccent,
    BackgroundTransparency=0.65,
    BorderSizePixel=0
},PreviewPanel)
Round(PreviewAccent2,5)

local PreviewThemeName=Create("TextLabel",{
    Position=UDim2.fromOffset(9,110),
    Size=UDim2.new(1,-18,0,13),
    BackgroundTransparency=1,
    Text=CurrentTheme.Name,
    TextColor3=CurrentTheme.Text,
    TextSize=8,
    Font=Enum.Font.GothamSemibold,
    TextXAlignment=Enum.TextXAlignment.Left
},PreviewPanel)

--[[ ANTI-AFK layered protection (blocks the 20 minute idle kick):
        1. The instant you toggle it ON the idle timer is reset immediately
        2. The moment Roblox marks you idle (Player.Idled) the timer resets again
        3. A heartbeat pings fake input every 60 seconds, so the idle timer never
           gets anywhere near the 20 minute kick even if the Idled event is missed
        4. Each reset double-taps (2 seconds apart) to fully reset the timer
        5. Toggling OFF or unloading stops everything cleanly
        6. A bottom right corner notification reports "Anti AFK On" / "Anti AFK Off"
]]
local AntiAfkEnabled=false
local AntiAfkConnection=nil
local AntiAfkLoopId=0
local AntiAfkToastGeneration=0

-- boot guard: some executors restrict the VirtualUser service. Fetching it
-- must never kill the hub, so wrap the lookup and fall back to nil.
local VirtualUserService=nil
do
    local serviceOk,service=pcall(function()
        return game:GetService("VirtualUser")
    end)
    if serviceOk and service then
        VirtualUserService=service
    else
        warn("[BUBBA ANTI-AFK]: VirtualUser unavailable on this executor, idle protection is limited")
    end
end

local function ResetIdleTimer()
    if not VirtualUserService then return end
    pcall(function()
        VirtualUserService:CaptureController()
        VirtualUserService:ClickButton2(Vector2.new())
    end)
    -- double tap a couple seconds later so the idle timer fully resets
    task.delay(2,function()
        if AntiAfkEnabled and not unloading and VirtualUserService then
            pcall(function()
                VirtualUserService:CaptureController()
                VirtualUserService:ClickButton2(Vector2.new())
            end)
        end
    end)
end

-- NOTE: the anti-afk toggle lives in the HOME tab quick actions grid.
-- The old settings-menu switch was removed to avoid a duplicate control.

-- ANTI-AFK bottom right corner notification (standalone system, fully
-- separate from every other notification in this script)
local AntiAfkToast=Create("Frame",{
    Name="AntiAfkToast",
    AnchorPoint=Vector2.new(1,1),
    Position=UDim2.new(1,230,1,-16),
    Size=UDim2.fromOffset(196,44),
    BackgroundColor3=CurrentTheme.PanelLight,
    BorderSizePixel=0,
    Visible=false,
    ZIndex=320
},ScreenGui)
Round(AntiAfkToast,9)
local AntiAfkToastStroke=Stroke(AntiAfkToast,UIAccent,0.3,1.2)

local AntiAfkToastBar=Create("Frame",{
    Name="AccentLine",
    Position=UDim2.fromOffset(0,10),
    Size=UDim2.new(0,3,1,-20),
    BackgroundColor3=UIAccent,
    BorderSizePixel=0,
    ZIndex=321
},AntiAfkToast)
Round(AntiAfkToastBar,5)

local AntiAfkToastDot=Create("Frame",{
    Name="StatusDot",
    Position=UDim2.fromOffset(16,18),
    Size=UDim2.fromOffset(8,8),
    BackgroundColor3=CurrentTheme.Muted,
    BorderSizePixel=0,
    ZIndex=321
},AntiAfkToast)
Round(AntiAfkToastDot,8)

local AntiAfkToastLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(32,0),
    Size=UDim2.new(1,-44,1,0),
    BackgroundTransparency=1,
    Text="Anti AFK Off",
    TextColor3=CurrentTheme.Text,
    TextSize=12,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left,
    ZIndex=321
},AntiAfkToast)

local function ShowAntiAfkToast(enabled)
    if unloading or not ScreenGui.Parent then return end
    if not AntiAfkToast or not AntiAfkToast.Parent then return end

    AntiAfkToastGeneration+=1
    local generation=AntiAfkToastGeneration

    AntiAfkToastDot.BackgroundColor3=enabled and UIAccent or CurrentTheme.Muted
    AntiAfkToastLabel.Text=enabled and "Anti AFK On" or "Anti AFK Off"
    AntiAfkToastLabel.TextColor3=CurrentTheme.Text
    AntiAfkToast.BackgroundColor3=CurrentTheme.PanelLight
    AntiAfkToastStroke.Color=UIAccent
    AntiAfkToastBar.BackgroundColor3=UIAccent

    AntiAfkToast.Visible=true
    AntiAfkToast.Position=UDim2.new(1,230,1,-16)
    Tween(AntiAfkToast,{
        Position=UDim2.new(1,-22,1,-16)
    },0.45,Enum.EasingStyle.Back)

    task.delay(3,function()
        if unloading then return end
        if AntiAfkToastGeneration~=generation then return end
        if not AntiAfkToast or not AntiAfkToast.Parent then return end

        local tween=Tween(AntiAfkToast,{
            Position=UDim2.new(1,230,1,-16)
        },0.35,Enum.EasingStyle.Quart)

        if tween then
            tween.Completed:Wait()
        end

        if AntiAfkToastGeneration==generation and AntiAfkToast and AntiAfkToast.Parent then
            AntiAfkToast.Visible=false
        end
    end)
end

local function SetAntiAfk(enabled)
    AntiAfkEnabled=enabled

    -- reroute: always tear down the previous protection layers first so
    -- nothing double-fires when the toggle is flipped rapidly
    if AntiAfkConnection then
        AntiAfkConnection:Disconnect()
        AntiAfkConnection=nil
    end
    AntiAfkLoopId+=1

    if enabled then
        -- instant reset: if you were already sitting idle before flipping the
        -- switch on, the 20 minute kick timer is cleared the moment it turns on
        ResetIdleTimer()

        -- layer 1: the exact moment Roblox marks you idle, reset the timer
        -- (Roblox kicks idle players after 20 minutes; faking controller input resets that idle timer)
        AntiAfkConnection=Player.Idled:Connect(function()
            if not AntiAfkEnabled or unloading then return end
            ResetIdleTimer()
        end)

        -- layer 2: heartbeat every 60 seconds so the idle timer never builds
        -- up to the 20 minute kick, even if the Idled event is missed
        AntiAfkLoopId+=1
        local loopId=AntiAfkLoopId
        task.spawn(function()
            while AntiAfkEnabled and loopId==AntiAfkLoopId and ScreenGui.Parent and not unloading do
                task.wait(60)
                if AntiAfkEnabled and loopId==AntiAfkLoopId and ScreenGui.Parent and not unloading then
                    ResetIdleTimer()
                end
            end
        end)

        ShowAntiAfkToast(true)
    else
        ShowAntiAfkToast(false)
    end
end

-- full cleanup when the UI is unloaded or destroyed: kill the idle heartbeat
-- and disconnect the Idled watcher so anti-afk never leaks after unloading
ScreenGui.Destroying:Connect(function()
    AntiAfkEnabled=false
    AntiAfkLoopId+=1
    if AntiAfkConnection then
        AntiAfkConnection:Disconnect()
        AntiAfkConnection=nil
    end
end)

local UnloadPanel
local UnloadPanelStroke
local UnloadTitle
local UnloadDescription
local UnloadButton
local UnloadButtonStroke
local ResizeHandle
local ResizeHandleStroke
local ConfigThemeObjects={}

local function ApplyTheme(theme)
    CurrentTheme=theme
    UIAccent=theme.Accent

    Tween(Main,{BackgroundColor3=theme.Background},0.2)
    Tween(Header,{BackgroundColor3=theme.Panel},0.2)
    Tween(TabBar,{BackgroundColor3=theme.Background},0.2)
    Tween(Content,{BackgroundColor3=theme.Panel},0.2)

    MainStroke.Color=theme.Accent
    ContentStroke.Color=theme.Accent

    for _,object in ipairs(Header:GetChildren()) do
        if object:IsA("TextLabel") then
            if object==Clock then
                object.TextColor3=theme.Text
            elseif object==DateLabel then
                object.TextColor3=theme.Muted
            elseif object.Text=="💫" then
                object.TextColor3=theme.Text
            elseif object.Text:find("Good morning") then
                object.TextColor3=theme.Text
            else
                object.TextColor3=theme.Muted
            end
        end
    end

    for name,button in pairs(Tabs) do
        local selected=name==SelectedTab
        Tween(button,{
            BackgroundColor3=selected and theme.PanelLight or theme.Background,
            TextColor3=selected and theme.Text or theme.Muted
        },0.2)
        Indicators[name].BackgroundColor3=theme.Accent
    end

    SettingsScroll.ScrollBarImageColor3=theme.Accent
    ThemeChoices.ScrollBarImageColor3=theme.Accent
    InfoScroll.ScrollBarImageColor3=theme.Accent

    for _,info in pairs(InfoValues) do
        info.Card.BackgroundColor3=theme.PanelLight
        info.Stroke.Color=theme.Accent
        local accentBar=info.Card:FindFirstChild("AccentBar")
        if accentBar then accentBar.BackgroundColor3=theme.Accent end
        for _,child in ipairs(info.Card:GetChildren()) do
            if child:IsA("TextLabel") then
                child.TextColor3=child.Name=="Value" and theme.Text or theme.Muted
            end
        end
    end

    ThemePanel.BackgroundColor3=theme.PanelLight
    ThemePanelStroke.Color=theme.Accent
    ThemePanelStroke.Transparency=0.65

    if AntiAfkToast and AntiAfkToast.Parent then
        Tween(AntiAfkToast,{BackgroundColor3=theme.PanelLight},0.2)
        AntiAfkToastStroke.Color=theme.Accent
        AntiAfkToastStroke.Transparency=0.3
        AntiAfkToastBar.BackgroundColor3=theme.Accent
        AntiAfkToastDot.BackgroundColor3=AntiAfkEnabled and theme.Accent or theme.Muted
        AntiAfkToastLabel.TextColor3=theme.Text
    end
    PreviewPanel.BackgroundColor3=theme.Background
    PreviewStroke.Color=theme.Accent
    PreviewHeader.BackgroundColor3=theme.Panel
    PreviewDot.BackgroundColor3=theme.Accent
    PreviewCard.BackgroundColor3=theme.PanelLight
    PreviewAccent.BackgroundColor3=theme.Accent
    PreviewAccent2.BackgroundColor3=theme.Accent
    PreviewThemeName.Text=theme.Name

    for _,object in ipairs(PreviewPanel:GetDescendants()) do
        if object:IsA("TextLabel") then
            if object.Text=="LIVE PREVIEW" or object.Text=="Your interface preview" then
                object.TextColor3=theme.Muted
            else
                object.TextColor3=theme.Text
            end
        end
    end

    for themeName,button in pairs(ThemeButtons) do
        local selected=themeName==theme.Name
        local outline=button:FindFirstChild("SelectionStroke")
        button.BackgroundColor3=selected and theme.Panel or theme.Background
        if outline then
            outline.Color=selected and theme.Accent or Color3.fromRGB(65,65,75)
            outline.Transparency=selected and 0 or 0.65
        end
        local title=button:FindFirstChild("ThemeName")
        local description=button:FindFirstChild("ThemeDescription")
        if title then title.TextColor3=theme.Text end
        if description then description.TextColor3=theme.Muted end
    end

    for _,object in ipairs(ConfigThemeObjects) do
        if object and object.Parent then
            if object:IsA("Frame") then
                if object.Name=="ConfigCard" or object.Name=="ConfigSection" then
                    object.BackgroundColor3=theme.PanelLight
                elseif object.Name=="ConfigInput" then
                    object.BackgroundColor3=theme.Background
                elseif object.Name=="ConfigAccent" then
                    object.BackgroundColor3=theme.Accent
                end
            elseif object:IsA("TextLabel") then
                object.TextColor3=object:GetAttribute("MutedText") and theme.Muted or theme.Text
            elseif object:IsA("TextButton") then
                if object:GetAttribute("ConfigToggle") then
                    object.BackgroundColor3=object:GetAttribute("ToggleOn") and theme.Accent or theme.Background
                    object.TextColor3=theme.Text
                else
                    object.BackgroundColor3=theme.Background
                    object.TextColor3=theme.Text
                end
            elseif object:IsA("TextBox") then
                object.BackgroundColor3=theme.Background
                object.TextColor3=theme.Text
                object.PlaceholderColor3=theme.Muted
            elseif object:IsA("UIStroke") then
                object.Color=theme.Accent
            end
        end
    end

    if UnloadPanel then Tween(UnloadPanel,{BackgroundColor3=theme.PanelLight},0.2) end
    if UnloadPanelStroke then Tween(UnloadPanelStroke,{Color=theme.Accent,Transparency=0.55},0.2) end
    if UnloadTitle then UnloadTitle.TextColor3=theme.Text end
    if UnloadDescription then UnloadDescription.TextColor3=theme.Muted end
    if UnloadButton then
        Tween(UnloadButton,{BackgroundColor3=ButtonColor(),TextColor3=theme.Text},0.2)
    end
    if UnloadButtonStroke then Tween(UnloadButtonStroke,{Color=theme.Accent},0.2) end
    if ResizeHandle then
        Tween(ResizeHandle,{BackgroundColor3=theme.PanelLight,TextColor3=theme.Accent},0.2)
    end
    if ResizeHandleStroke then
        Tween(ResizeHandleStroke,{Color=theme.Accent,Transparency=0.35},0.2)
    end

    -- device chrome restyles on every platform now (MobileMinus is nil on
    -- PC and self-guards below)
    do
        if MobileToggle then
            Tween(MobileToggle,{
                BackgroundColor3=Color3.fromRGB(0,0,0),
                TextColor3=Color3.new(1,1,1)
            },0.2)

            local toggleStroke=MobileToggle:FindFirstChildOfClass("UIStroke")
            if toggleStroke then
                Tween(toggleStroke,{Color=theme.Accent},0.2)
            end
        end

        if MobileMinus then
            Tween(MobileMinus,{
                BackgroundColor3=ButtonColor(),
                TextColor3=theme.Text
            },0.2)

            local minusStroke=MobileMinus:FindFirstChildOfClass("UIStroke")
            if minusStroke then
                Tween(minusStroke,{Color=theme.Accent},0.2)
            end
        end

        if MobileNotification then
            Tween(MobileNotification,{
                BackgroundColor3=theme.PanelLight
            },0.2)

            if MobileNotificationStroke then
                Tween(MobileNotificationStroke,{
                    Color=theme.Accent
                },0.2)
            end

            if MobileNotificationAccent then
                Tween(MobileNotificationAccent,{
                    BackgroundColor3=theme.Accent
                },0.2)
            end

            if MobileNotificationTitle then
                MobileNotificationTitle.TextColor3=theme.Text
            end

            if MobileNotificationDescription then
                MobileNotificationDescription.TextColor3=theme.Muted
            end
        end
    end

    if LoadingScreen and LoadingScreen.Parent then
        UpdateLoadingTheme(theme)
    end
end

for index,theme in ipairs(Themes) do
    local ThemeButton=Create("TextButton",{
        Name=theme.Name.."Theme",
        BackgroundColor3=CurrentTheme.Background,
        BorderSizePixel=0,
        Text="",
        AutoButtonColor=false,
        LayoutOrder=index
    },ThemeChoices)
    Round(ThemeButton,6)

    local outline=Stroke(
        ThemeButton,
        theme==CurrentTheme and UIAccent or Color3.fromRGB(65,65,75),
        theme==CurrentTheme and 0 or 0.65,
        1
    )
    outline.Name="SelectionStroke"

    local dot=Create("Frame",{
        Name="ThemeDot",
        Position=UDim2.fromOffset(8,9),
        Size=UDim2.fromOffset(8,8),
        BackgroundColor3=theme.Accent,
        BorderSizePixel=0
    },ThemeButton)
    Round(dot,10)

    Create("TextLabel",{
        Name="ThemeName",
        Position=UDim2.fromOffset(22,5),
        Size=UDim2.new(1,-27,0,16),
        BackgroundTransparency=1,
        Text=theme.Name,
        TextColor3=CurrentTheme.Text,
        TextSize=8,
        Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Left
    },ThemeButton)

    Create("TextLabel",{
        Name="ThemeDescription",
        Position=UDim2.fromOffset(22,20),
        Size=UDim2.new(1,-27,0,13),
        BackgroundTransparency=1,
        Text=theme.Description,
        TextColor3=CurrentTheme.Muted,
        TextSize=7,
        Font=Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left
    },ThemeButton)

    ThemeButtons[theme.Name]=ThemeButton

    ThemeButton.MouseEnter:Connect(function()
        if CurrentTheme.Name~=theme.Name then
            Tween(ThemeButton,{BackgroundColor3=CurrentTheme.Panel},0.12)
        end
    end)

    ThemeButton.MouseLeave:Connect(function()
        if CurrentTheme.Name~=theme.Name then
            Tween(ThemeButton,{BackgroundColor3=CurrentTheme.Background},0.12)
        end
    end)

    ThemeButton.MouseButton1Click:Connect(function()
        if not unloading then ApplyTheme(theme) end
    end)
end

local CharacterSettings={
    WalkSpeed=16,
    JumpPower=50,
    HipHeight=2,
    MaxHealth=100,
    FieldOfView=70,
    Gravity=196.2,
    Noclip=false,
    InfiniteJump=false,
    AutoRotate=true
}

local SavedConfigs={}
local ConfigRows={}
local SettingInputs={}
local SettingToggleButtons={}
local OriginalCollisions=setmetatable({},{__mode="k"})
local NoclipConnection
local InfiniteJumpConnection

local function GetCharacter()
    return Player.Character
end

local function GetHumanoid()
    local character=GetCharacter()
    return character and character:FindFirstChildOfClass("Humanoid")
end

local function SafeSet(object,property,value)
    if not object then return false end

    local success=pcall(function()
        object[property]=value
    end)

    return success
end

local function FormatSettingValue(value)
    if value==math.huge then
        return "Inf"
    elseif value==-math.huge then
        return "-Inf"
    end

    return tostring(value)
end

local function ParseSettingValue(value)
    local text=tostring(value):gsub("^%s+",""):gsub("%s+$","")
    local lowered=string.lower(text)

    if lowered=="inf" or lowered=="+inf" or lowered=="infinity" or lowered=="+infinity" then
        return math.huge
    end

    if lowered=="-inf" or lowered=="-infinity" then
        return -math.huge
    end

    local numberValue=tonumber(text)

    if numberValue==nil or numberValue~=numberValue then
        return nil
    end

    return numberValue
end

local function ApplyCharacterSettings()
    local humanoid=GetHumanoid()

    if humanoid then
        SafeSet(humanoid,"UseJumpPower",true)
        SafeSet(humanoid,"WalkSpeed",CharacterSettings.WalkSpeed)
        SafeSet(humanoid,"JumpPower",CharacterSettings.JumpPower)
        SafeSet(humanoid,"HipHeight",CharacterSettings.HipHeight)
        SafeSet(humanoid,"MaxHealth",CharacterSettings.MaxHealth)
        SafeSet(humanoid,"AutoRotate",CharacterSettings.AutoRotate)

        pcall(function()
            humanoid.Health=math.min(humanoid.Health,humanoid.MaxHealth)
        end)
    end

    local camera=workspace.CurrentCamera

    if camera then
        SafeSet(camera,"FieldOfView",CharacterSettings.FieldOfView)
    end

    SafeSet(workspace,"Gravity",CharacterSettings.Gravity)
end

local function SetNoclip(enabled)
    CharacterSettings.Noclip=enabled

    if NoclipConnection then
        NoclipConnection:Disconnect()
        NoclipConnection=nil
    end

    if enabled then
        NoclipConnection=RunService.Stepped:Connect(function()
            if not ScreenGui.Parent or not CharacterSettings.Noclip then return end
            local character=GetCharacter()
            if not character then return end

            for _,part in ipairs(character:GetDescendants()) do
                if part:IsA("BasePart") then
                    if OriginalCollisions[part]==nil then
                        OriginalCollisions[part]=part.CanCollide
                    end
                    part.CanCollide=false
                end
            end
        end)
    else
        for part,wasCollidable in pairs(OriginalCollisions) do
            if part and part.Parent then
                part.CanCollide=wasCollidable
            end
            OriginalCollisions[part]=nil
        end
    end
end

local function SetInfiniteJump(enabled)
    CharacterSettings.InfiniteJump=enabled

    if InfiniteJumpConnection then
        InfiniteJumpConnection:Disconnect()
        InfiniteJumpConnection=nil
    end

    if enabled then
        InfiniteJumpConnection=UIS.JumpRequest:Connect(function()
            if not CharacterSettings.InfiniteJump or unloading then return end
            local humanoid=GetHumanoid()
            if humanoid and humanoid.Health>0 then
                humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
            end
        end)
    end
end

local function ApplySetting(key,value)
    local allowedSettings={
        WalkSpeed=true,
        JumpPower=true,
        HipHeight=true,
        MaxHealth=true,
        FieldOfView=true,
        Gravity=true
    }

    if not allowedSettings[key] then
        return false
    end

    local numberValue=ParseSettingValue(value)

    if numberValue==nil then
        return false
    end

    CharacterSettings[key]=numberValue
    ApplyCharacterSettings()

    local input=SettingInputs[key]

    if input then
        input.Text=FormatSettingValue(numberValue)
    end

    return true
end

local ConfigPage=Pages.CONFIGS

Create("TextLabel",{
    Name="ConfigsTitle",
    Position=UDim2.fromOffset(20,10),
    Size=UDim2.new(1,-40,0,25),
    BackgroundTransparency=1,
    Text="Player Configuration",
    TextColor3=CurrentTheme.Text,
    TextSize=18,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},ConfigPage)

local ConfigSubtitle=Create("TextLabel",{
    Name="ConfigsSubtitle",
    Position=UDim2.fromOffset(21,35),
    Size=UDim2.new(1,-42,0,18),
    BackgroundTransparency=1,
    Text="Customize your character and manage your saved setups.",
    TextColor3=CurrentTheme.Muted,
    TextSize=10,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},ConfigPage)
ConfigSubtitle:SetAttribute("MutedText",true)

local ConfigScroll=Create("ScrollingFrame",{
    Name="ConfigScroll",
    Position=UDim2.fromOffset(18,62),
    Size=UDim2.new(1,-36,1,-74),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ScrollBarThickness=3,
    ScrollBarImageColor3=UIAccent,
    ScrollingDirection=Enum.ScrollingDirection.Y,
    CanvasSize=UDim2.new(0,0,0,0),
    AutomaticCanvasSize=Enum.AutomaticSize.Y
},ConfigPage)

Create("UIListLayout",{
    SortOrder=Enum.SortOrder.LayoutOrder,
    Padding=UDim.new(0,10)
},ConfigScroll)

local function RegisterConfigObject(object)
    table.insert(ConfigThemeObjects,object)
    return object
end

local function CreateConfigSection(title,description,height,order)
    local section=RegisterConfigObject(Create("Frame",{
        Name="ConfigSection",
        Size=UDim2.new(1,0,0,height),
        BackgroundColor3=CurrentTheme.PanelLight,
        BorderSizePixel=0,
        LayoutOrder=order
    },ConfigScroll))
    Round(section,8)
    RegisterConfigObject(Stroke(section,CurrentTheme.Accent,0.72,1))

    RegisterConfigObject(Create("TextLabel",{
        Position=UDim2.fromOffset(13,9),
        Size=UDim2.new(1,-26,0,19),
        BackgroundTransparency=1,
        Text=title,
        TextColor3=CurrentTheme.Text,
        TextSize=11,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left
    },section))

    local sub=RegisterConfigObject(Create("TextLabel",{
        Position=UDim2.fromOffset(13,28),
        Size=UDim2.new(1,-26,0,16),
        BackgroundTransparency=1,
        Text=description,
        TextColor3=CurrentTheme.Muted,
        TextSize=8,
        Font=Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left
    },section))
    sub:SetAttribute("MutedText",true)
    return section
end

local function CreateSettingControl(parent,key,label,defaultValue,positionY)
    local row=Create("Frame",{
        Name=key.."Setting",
        Position=UDim2.fromOffset(12,positionY),
        Size=UDim2.new(1,-24,0,39),
        BackgroundColor3=CurrentTheme.Background,
        BorderSizePixel=0
    },parent)
    Round(row,6)
    RegisterConfigObject(row)

    RegisterConfigObject(Create("TextLabel",{
        Position=UDim2.fromOffset(10,0),
        Size=UDim2.new(0.48,-10,1,0),
        BackgroundTransparency=1,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Left
    },row))

    local input=RegisterConfigObject(Create("TextBox",{
        Name="ConfigInput",
        AnchorPoint=Vector2.new(1,0.5),
        Position=UDim2.new(1,-57,0.5,0),
        Size=UDim2.fromOffset(72,27),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0,
        Text=FormatSettingValue(defaultValue),
        PlaceholderText="Value / Inf",
        PlaceholderColor3=CurrentTheme.Muted,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamSemibold,
        ClearTextOnFocus=false
    },row))
    Round(input,5)
    SettingInputs[key]=input

    local apply=RegisterConfigObject(Create("TextButton",{
        Name="ApplyValue",
        AnchorPoint=Vector2.new(1,0.5),
        Position=UDim2.new(1,-5,0.5,0),
        Size=UDim2.fromOffset(43,27),
        BackgroundColor3=ButtonColor(),
        BorderSizePixel=0,
        Text="SET",
        TextColor3=CurrentTheme.Text,
        TextSize=8,
        Font=Enum.Font.GothamBold,
        AutoButtonColor=false
    },row))
    Round(apply,5)

    apply.MouseButton1Click:Connect(function()
        if ApplySetting(key,input.Text) then
            Tween(apply,{BackgroundColor3=CurrentTheme.Accent},0.12)
            task.delay(0.35,function()
                if apply.Parent then
                    Tween(apply,{BackgroundColor3=ButtonColor()},0.15)
                end
            end)
        else
            input.Text=FormatSettingValue(CharacterSettings[key])
            Tween(input,{BackgroundColor3=Color3.fromRGB(95,35,45)},0.12)
            task.delay(0.4,function()
                if input.Parent then
                    Tween(input,{BackgroundColor3=CurrentTheme.Background},0.15)
                end
            end)
        end
    end)

    input.FocusLost:Connect(function(enterPressed)
        if enterPressed then
            if not ApplySetting(key,input.Text) then
                input.Text=FormatSettingValue(CharacterSettings[key])
            end
        end
    end)

    return row
end

local function CreateConfigToggle(parent,key,label,initialValue,positionY,callback)
    local row=Create("Frame",{
        Name=key.."ToggleRow",
        Position=UDim2.fromOffset(12,positionY),
        Size=UDim2.new(1,-24,0,39),
        BackgroundColor3=CurrentTheme.Background,
        BorderSizePixel=0
    },parent)
    Round(row,6)
    RegisterConfigObject(row)

    RegisterConfigObject(Create("TextLabel",{
        Position=UDim2.fromOffset(10,0),
        Size=UDim2.new(1,-100,1,0),
        BackgroundTransparency=1,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Left
    },row))

    local toggle=RegisterConfigObject(Create("TextButton",{
        Name="Toggle",
        AnchorPoint=Vector2.new(1,0.5),
        Position=UDim2.new(1,-7,0.5,0),
        Size=UDim2.fromOffset(75,27),
        BackgroundColor3=initialValue and UIAccent or CurrentTheme.Panel,
        BorderSizePixel=0,
        Text=initialValue and "ENABLED" or "DISABLED",
        TextColor3=CurrentTheme.Text,
        TextSize=8,
        Font=Enum.Font.GothamBold,
        AutoButtonColor=false
    },row))
    Round(toggle,5)
    toggle:SetAttribute("ConfigToggle",true)
    toggle:SetAttribute("ToggleOn",initialValue)

    SettingToggleButtons[key]=toggle

    local currentValue=initialValue
    local function updateVisual()
        toggle:SetAttribute("ToggleOn",currentValue)
        toggle.Text=currentValue and "ENABLED" or "DISABLED"
        Tween(toggle,{
            BackgroundColor3=currentValue and CurrentTheme.Accent or CurrentTheme.Background
        },0.15)
    end

    toggle.MouseButton1Click:Connect(function()
        if unloading then return end
        currentValue=not currentValue
        callback(currentValue)
        CharacterSettings[key]=currentValue
        updateVisual()
    end)

    return {
        Set=function(value)
            currentValue=value
            callback(value)
            CharacterSettings[key]=value
            updateVisual()
        end,
        Get=function()
            return currentValue
        end
    }
end

local CharacterSection=CreateConfigSection(
    "CHARACTER MODIFIERS",
    "Adjust movement, jumping, health, and camera settings.",
    300,
    1
)

CreateSettingControl(CharacterSection,"WalkSpeed","PLAYER SPEED",16,52)
CreateSettingControl(CharacterSection,"JumpPower","JUMP POWER",50,96)
CreateSettingControl(CharacterSection,"HipHeight","HIP HEIGHT",2,140)
CreateSettingControl(CharacterSection,"MaxHealth","MAX HEALTH",100,184)
CreateSettingControl(CharacterSection,"FieldOfView","FIELD OF VIEW",70,228)
CreateSettingControl(CharacterSection,"Gravity","WORLD GRAVITY",196.2,272)

local MovementSection=CreateConfigSection(
    "MOVEMENT OPTIONS",
    "Toggle extra movement and character behavior features.",
    166,
    2
)

local NoclipToggle=CreateConfigToggle(
    MovementSection,
    "Noclip",
    "Noclip — walk through parts",
    false,
    52,
    SetNoclip
)

local InfiniteJumpToggle=CreateConfigToggle(
    MovementSection,
    "InfiniteJump",
    "Infinite jump — jump repeatedly",
    false,
    96,
    SetInfiniteJump
)

local AutoRotateToggle=CreateConfigToggle(
    MovementSection,
    "AutoRotate",
    "Auto rotate — face movement direction",
    true,
    140,
    function(value)
        CharacterSettings.AutoRotate=value
        local humanoid=GetHumanoid()
        if humanoid then
            SafeSet(humanoid,"AutoRotate",value)
        end
    end
)

local SaveSection=CreateConfigSection(
    "CONFIGURATION MANAGER",
    "Save your current character settings and selected theme.",
    245,
    3
)

local ConfigNameBox=RegisterConfigObject(Create("TextBox",{
    Name="ConfigInput",
    Position=UDim2.fromOffset(13,52),
    Size=UDim2.new(1,-26,0,34),
    BackgroundColor3=CurrentTheme.Background,
    BorderSizePixel=0,
    Text="",
    PlaceholderText="Enter a configuration name...",
    PlaceholderColor3=CurrentTheme.Muted,
    TextColor3=CurrentTheme.Text,
    TextSize=10,
    Font=Enum.Font.Gotham,
    ClearTextOnFocus=false
},SaveSection))
Round(ConfigNameBox,6)

local SaveConfigButton=RegisterConfigObject(Create("TextButton",{
    Position=UDim2.fromOffset(13,95),
    Size=UDim2.new(0.5,-18,0,34),
    BackgroundColor3=ButtonColor(),
    BorderSizePixel=0,
    Text="SAVE CONFIG",
    TextColor3=CurrentTheme.Text,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    AutoButtonColor=false
},SaveSection))
Round(SaveConfigButton,6)

local ConfigStatus=RegisterConfigObject(Create("TextLabel",{
    Position=UDim2.fromOffset(13,134),
    Size=UDim2.new(1,-26,0,20),
    BackgroundTransparency=1,
    Text="Configurations are stored for this session.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},SaveSection))
ConfigStatus:SetAttribute("MutedText",true)

local ConfigListTitle=RegisterConfigObject(Create("TextLabel",{
    Position=UDim2.fromOffset(13,160),
    Size=UDim2.new(1,-26,0,17),
    BackgroundTransparency=1,
    Text="SAVED CONFIGURATIONS",
    TextColor3=CurrentTheme.Text,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},SaveSection))

local ConfigList=Create("Frame",{
    Name="SavedConfigList",
    Position=UDim2.fromOffset(13,181),
    Size=UDim2.new(1,-26,0,54),
    BackgroundTransparency=1
},SaveSection)

local ConfigListLayout=Create("UIListLayout",{
    SortOrder=Enum.SortOrder.LayoutOrder,
    Padding=UDim.new(0,5)
},ConfigList)

local function SetConfigStatus(message,isError)
    ConfigStatus.Text=message
    ConfigStatus.TextColor3=isError and Color3.fromRGB(255,115,125) or CurrentTheme.Muted
end

local function RefreshConfigList()
    for _,child in ipairs(ConfigList:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end
    ConfigRows={}

    local count=0
    for configName in pairs(SavedConfigs) do
        count+=1
        local row=Create("Frame",{
            Name="Saved_"..configName,
            Size=UDim2.new(1,0,0,34),
            BackgroundColor3=CurrentTheme.Background,
            BorderSizePixel=0,
            LayoutOrder=count
        },ConfigList)
        Round(row,5)
        RegisterConfigObject(row)

        RegisterConfigObject(Create("TextLabel",{
            Position=UDim2.fromOffset(9,0),
            Size=UDim2.new(1,-150,1,0),
            BackgroundTransparency=1,
            Text=configName,
            TextColor3=CurrentTheme.Text,
            TextSize=9,
            Font=Enum.Font.GothamSemibold,
            TextXAlignment=Enum.TextXAlignment.Left,
            TextTruncate=Enum.TextTruncate.AtEnd
        },row))

        local load=RegisterConfigObject(Create("TextButton",{
            AnchorPoint=Vector2.new(1,0.5),
            Position=UDim2.new(1,-72,0.5,0),
            Size=UDim2.fromOffset(58,24),
            BackgroundColor3=ButtonColor(),
            BorderSizePixel=0,
            Text="LOAD",
            TextColor3=CurrentTheme.Text,
            TextSize=8,
            Font=Enum.Font.GothamBold,
            AutoButtonColor=false
        },row))
        Round(load,4)

        local delete=RegisterConfigObject(Create("TextButton",{
            AnchorPoint=Vector2.new(1,0.5),
            Position=UDim2.new(1,-5,0.5,0),
            Size=UDim2.fromOffset(58,24),
            BackgroundColor3=Color3.fromRGB(105,42,52),
            BorderSizePixel=0,
            Text="DELETE",
            TextColor3=Color3.fromRGB(255,240,240),
            TextSize=7,
            Font=Enum.Font.GothamBold,
            AutoButtonColor=false
        },row))
        Round(delete,4)

        ConfigRows[configName]=row

        load.MouseButton1Click:Connect(function()
            local data=SavedConfigs[configName]
            if not data then return end

            for key,value in pairs(data.Settings) do
                if key=="Noclip" then
                    NoclipToggle.Set(value)
                elseif key=="InfiniteJump" then
                    InfiniteJumpToggle.Set(value)
                elseif key=="AutoRotate" then
                    AutoRotateToggle.Set(value)
                else
                    ApplySetting(key,value)
                end
            end

            local savedTheme
            for _,theme in ipairs(Themes) do
                if theme.Name==data.Theme then
                    savedTheme=theme
                    break
                end
            end

            if savedTheme then
                ApplyTheme(savedTheme)
            end

            ApplyCharacterSettings()
            SetConfigStatus("Loaded: "..configName,false)
        end)

        delete.MouseButton1Click:Connect(function()
            SavedConfigs[configName]=nil
            RefreshConfigList()
            SetConfigStatus("Deleted: "..configName,false)
        end)
    end

    if count==0 then
        local empty=RegisterConfigObject(Create("TextLabel",{
            Name="EmptyConfigList",
            Size=UDim2.new(1,0,0,30),
            BackgroundTransparency=1,
            Text="No saved configurations yet.",
            TextColor3=CurrentTheme.Muted,
            TextSize=8,
            Font=Enum.Font.Gotham,
            TextXAlignment=Enum.TextXAlignment.Left
        },ConfigList))
        empty:SetAttribute("MutedText",true)
    end

    ConfigList.Size=UDim2.new(1,0,0,math.max(30,count*39))
    SaveSection.Size=UDim2.new(1,0,0,math.max(245,181+ConfigList.Size.Y.Offset+10))
end

SaveConfigButton.MouseButton1Click:Connect(function()
    if unloading then return end

    local configName=ConfigNameBox.Text:gsub("^%s+",""):gsub("%s+$","")
    if configName=="" then
        SetConfigStatus("Enter a name before saving.",true)
        return
    end

    if #configName>24 then
        SetConfigStatus("Configuration names must be 24 characters or less.",true)
        return
    end

    local settingsCopy={}
    for key,value in pairs(CharacterSettings) do
        settingsCopy[key]=value
    end

    SavedConfigs[configName]={
        Settings=settingsCopy,
        Theme=CurrentTheme.Name
    }

    RefreshConfigList()
    ConfigNameBox.Text=""
    SetConfigStatus("Saved configuration: "..configName,false)
end)

RefreshConfigList()

--========================================================
-- VISUALS TAB | ESP + HIGHLIGHTS + WORLD VISUALS
-- chams, box esp, nametags, health bars, distance,
-- tracers, team check, team colors, accent sync,
-- rainbow mode, max distance, fullbright, crosshair
--========================================================

local Lighting=game:GetService("Lighting")

local ESPSettings={
    Master=false,
    Chams=true,
    Boxes=true,
    Names=true,
    Health=true,
    Distance=true,
    Tracers=false,
    TeamCheck=false,
    TeamColors=true,
    AccentSync=true,
    Rainbow=false,
    ThroughWalls=true,
    MaxDistance=2000,
    Fullbright=false,
    Crosshair=false
}

local OldESPGui=PlayerGui:FindFirstChild("BubbaESP")
if OldESPGui then
    OldESPGui:Destroy()
end

for _,plr in ipairs(Players:GetPlayers()) do
    local character=plr.Character
    if character then
        for _,child in ipairs(character:GetChildren()) do
            if child.Name=="BubbaESP_Highlight" then
                child:Destroy()
            end
        end
        local hrp=character:FindFirstChild("HumanoidRootPart")
        if hrp then
            for _,child in ipairs(hrp:GetChildren()) do
                if child.Name=="BubbaESP_Tag" then
                    child:Destroy()
                end
            end
        end
    end
end

local ESPGui=Create("ScreenGui",{
    Name="BubbaESP",
    ResetOnSpawn=false,
    IgnoreGuiInset=true,
    DisplayOrder=1,
    ZIndexBehavior=Enum.ZIndexBehavior.Sibling
},PlayerGui)

-- Crosshair overlay
local CrosshairParts={}
local CrosshairHolder=Create("Frame",{
    Name="BubbaCrosshair",
    AnchorPoint=Vector2.new(0.5,0.5),
    Position=UDim2.fromScale(0.5,0.5),
    Size=UDim2.fromOffset(0,0),
    BackgroundTransparency=1,
    Visible=false,
    ZIndex=1
},ESPGui)

local armDefinitions={
    {AnchorPoint=Vector2.new(0.5,1),Position=UDim2.new(0.5,0,0.5,-5),Size=UDim2.fromOffset(2,7)},
    {AnchorPoint=Vector2.new(0.5,0),Position=UDim2.new(0.5,0,0.5,5),Size=UDim2.fromOffset(2,7)},
    {AnchorPoint=Vector2.new(1,0.5),Position=UDim2.new(0.5,-5,0.5,0),Size=UDim2.fromOffset(7,2)},
    {AnchorPoint=Vector2.new(0,0.5),Position=UDim2.new(0.5,5,0.5,0),Size=UDim2.fromOffset(7,2)}
}

for _,definition in ipairs(armDefinitions) do
    local arm=Create("Frame",{
        BackgroundColor3=UIAccent,
        BackgroundTransparency=0.15,
        BorderSizePixel=0,
        ZIndex=1
    },CrosshairHolder)
    arm.AnchorPoint=definition.AnchorPoint
    arm.Position=definition.Position
    arm.Size=definition.Size
    table.insert(CrosshairParts,arm)
end

local crosshairDot=Create("Frame",{
    AnchorPoint=Vector2.new(0.5,0.5),
    Position=UDim2.fromScale(0.5,0.5),
    Size=UDim2.fromOffset(2,2),
    BackgroundColor3=UIAccent,
    BackgroundTransparency=0.15,
    BorderSizePixel=0,
    ZIndex=1
},CrosshairHolder)
table.insert(CrosshairParts,crosshairDot)

-- Fullbright
local FullbrightSaved=nil

local function SetFullbright(enabled)
    ESPSettings.Fullbright=enabled

    if enabled then
        if not FullbrightSaved then
            FullbrightSaved={
                Ambient=Lighting.Ambient,
                OutdoorAmbient=Lighting.OutdoorAmbient,
                Brightness=Lighting.Brightness,
                ClockTime=Lighting.ClockTime,
                FogEnd=Lighting.FogEnd,
                GlobalShadows=Lighting.GlobalShadows
            }
        end
        SafeSet(Lighting,"Ambient",Color3.fromRGB(255,255,255))
        SafeSet(Lighting,"OutdoorAmbient",Color3.fromRGB(255,255,255))
        SafeSet(Lighting,"Brightness",3)
        SafeSet(Lighting,"ClockTime",14)
        SafeSet(Lighting,"FogEnd",100000)
        SafeSet(Lighting,"GlobalShadows",false)
    else
        if FullbrightSaved then
            for property,value in pairs(FullbrightSaved) do
                SafeSet(Lighting,property,value)
            end
        end
    end
end

--========================================================
-- VISUALS PAGE UI
--========================================================

local VisualPage=Pages.VISUALS

local VisualTitle=Create("TextLabel",{
    Name="VisualsTitle",
    Position=UDim2.fromOffset(20,12),
    Size=UDim2.new(1,-40,0,25),
    BackgroundTransparency=1,
    Text="Visual Enhancements",
    TextColor3=CurrentTheme.Text,
    TextSize=18,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},VisualPage)

local VisualSubtitle=Create("TextLabel",{
    Name="VisualsSubtitle",
    Position=UDim2.fromOffset(21,37),
    Size=UDim2.new(1,-42,0,18),
    BackgroundTransparency=1,
    Text="ESP, highlights, tracers, and world visuals.",
    TextColor3=CurrentTheme.Muted,
    TextSize=10,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},VisualPage)
VisualSubtitle:SetAttribute("MutedText",true)

local ESPStatusLabel=Create("TextLabel",{
    Name="ESPStatus",
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-20,0,16),
    Size=UDim2.fromOffset(240,16),
    BackgroundTransparency=1,
    Text="●  ESP OFFLINE",
    TextColor3=CurrentTheme.Muted,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Right
},VisualPage)

local VisualScroll=Create("ScrollingFrame",{
    Name="VisualsScroll",
    Position=UDim2.fromOffset(20,65),
    Size=UDim2.new(1,-40,1,-78),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ScrollBarThickness=3,
    ScrollBarImageColor3=UIAccent,
    ScrollingDirection=Enum.ScrollingDirection.Y,
    CanvasSize=UDim2.new(0,0,0,0),
    AutomaticCanvasSize=Enum.AutomaticSize.Y
},VisualPage)
VisualScroll.ScrollBarImageTransparency=0.15

Create("UIListLayout",{
    SortOrder=Enum.SortOrder.LayoutOrder,
    Padding=UDim.new(0,10)
},VisualScroll)

local VisualThemeObjects={}

local function RegisterVisualObject(object)
    table.insert(VisualThemeObjects,object)
    return object
end

local function UpdateESPStatus(tracked)
    if not ESPStatusLabel or not ESPStatusLabel.Parent then return end
    if ESPSettings.Master then
        ESPStatusLabel.Text="●  ESP ACTIVE  •  "..tostring(tracked or 0).." TRACKED"
        ESPStatusLabel.TextColor3=UIAccent
    else
        ESPStatusLabel.Text="●  ESP OFFLINE"
        ESPStatusLabel.TextColor3=CurrentTheme.Muted
    end
end

local function CreateVisualSection(title,description,height,order)
    local section=RegisterVisualObject(Create("Frame",{
        Name="VisualSection",
        Size=UDim2.new(1,0,0,height),
        BackgroundColor3=CurrentTheme.PanelLight,
        BorderSizePixel=0,
        LayoutOrder=order
    },VisualScroll))
    Round(section,8)
    RegisterVisualObject(Stroke(section,CurrentTheme.Accent,0.72,1))

    RegisterVisualObject(Create("TextLabel",{
        Position=UDim2.fromOffset(13,9),
        Size=UDim2.new(1,-26,0,19),
        BackgroundTransparency=1,
        Text=title,
        TextColor3=CurrentTheme.Text,
        TextSize=11,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left
    },section))

    local sub=RegisterVisualObject(Create("TextLabel",{
        Position=UDim2.fromOffset(13,28),
        Size=UDim2.new(1,-26,0,16),
        BackgroundTransparency=1,
        Text=description,
        TextColor3=CurrentTheme.Muted,
        TextSize=8,
        Font=Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left
    },section))
    sub:SetAttribute("MutedText",true)

    return section
end

local function CreateVisualToggle(parent,label,initialValue,keyName,positionY,callback)
    local row=RegisterVisualObject(Create("Frame",{
        Name="VisualRow",
        Position=UDim2.fromOffset(12,positionY),
        Size=UDim2.new(1,-24,0,39),
        BackgroundColor3=CurrentTheme.Background,
        BorderSizePixel=0
    },parent))
    Round(row,6)

    RegisterVisualObject(Create("TextLabel",{
        Position=UDim2.fromOffset(10,0),
        Size=UDim2.new(1,-100,1,0),
        BackgroundTransparency=1,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Left
    },row))

    local toggle=RegisterVisualObject(Create("TextButton",{
        Name="Toggle",
        AnchorPoint=Vector2.new(1,0.5),
        Position=UDim2.new(1,-7,0.5,0),
        Size=UDim2.fromOffset(75,27),
        BackgroundColor3=initialValue and UIAccent or CurrentTheme.Panel,
        BorderSizePixel=0,
        Text=initialValue and "ENABLED" or "DISABLED",
        TextColor3=CurrentTheme.Text,
        TextSize=8,
        Font=Enum.Font.GothamBold,
        AutoButtonColor=false
    },row))
    Round(toggle,5)
    toggle:SetAttribute("VisualToggle",true)
    toggle:SetAttribute("ToggleOn",initialValue)

    local currentValue=initialValue

    local function refresh()
        toggle:SetAttribute("ToggleOn",currentValue)
        toggle.Text=currentValue and "ENABLED" or "DISABLED"
        Tween(toggle,{
            BackgroundColor3=currentValue and CurrentTheme.Accent or CurrentTheme.Background
        },0.15)
    end

    toggle.MouseButton1Click:Connect(function()
        if unloading then return end
        currentValue=not currentValue
        ESPSettings[keyName]=currentValue
        if callback then callback(currentValue) end
        refresh()
    end)

    return {
        Button=toggle,
        Set=function(value)
            currentValue=value
            ESPSettings[keyName]=value
            if callback then callback(value) end
            refresh()
        end,
        Get=function()
            return currentValue
        end
    }
end

local function CreateVisualInput(parent,label,keyName,positionY,onApply)
    local row=RegisterVisualObject(Create("Frame",{
        Name="VisualRow",
        Position=UDim2.fromOffset(12,positionY),
        Size=UDim2.new(1,-24,0,39),
        BackgroundColor3=CurrentTheme.Background,
        BorderSizePixel=0
    },parent))
    Round(row,6)

    RegisterVisualObject(Create("TextLabel",{
        Position=UDim2.fromOffset(10,0),
        Size=UDim2.new(1,-140,1,0),
        BackgroundTransparency=1,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Left
    },row))

    local input=RegisterVisualObject(Create("TextBox",{
        Name="VisualInput",
        AnchorPoint=Vector2.new(1,0.5),
        Position=UDim2.new(1,-57,0.5,0),
        Size=UDim2.fromOffset(72,27),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0,
        Text=FormatSettingValue(ESPSettings[keyName]),
        PlaceholderText="Value / Inf",
        PlaceholderColor3=CurrentTheme.Muted,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamSemibold,
        ClearTextOnFocus=false
    },row))
    Round(input,5)

    local apply=RegisterVisualObject(Create("TextButton",{
        Name="ApplyValue",
        AnchorPoint=Vector2.new(1,0.5),
        Position=UDim2.new(1,-5,0.5,0),
        Size=UDim2.fromOffset(43,27),
        BackgroundColor3=ButtonColor(),
        BorderSizePixel=0,
        Text="SET",
        TextColor3=CurrentTheme.Text,
        TextSize=8,
        Font=Enum.Font.GothamBold,
        AutoButtonColor=false
    },row))
    Round(apply,5)

    local function tryApply()
        local parsed=ParseSettingValue(input.Text)

        if parsed==nil then
            input.Text=FormatSettingValue(ESPSettings[keyName])
            Tween(input,{BackgroundColor3=Color3.fromRGB(95,35,45)},0.12)
            task.delay(0.4,function()
                if input.Parent then
                    Tween(input,{BackgroundColor3=CurrentTheme.Background},0.15)
                end
            end)
            return
        end

        local value=parsed
        if value~=math.huge and value~=-math.huge then
            value=math.clamp(value,50,100000)
        end

        ESPSettings[keyName]=value
        input.Text=FormatSettingValue(value)
        if onApply then onApply(value) end

        Tween(apply,{BackgroundColor3=CurrentTheme.Accent},0.12)
        task.delay(0.35,function()
            if apply.Parent then
                Tween(apply,{BackgroundColor3=ButtonColor()},0.15)
            end
        end)
    end

    apply.MouseButton1Click:Connect(tryApply)
    input.FocusLost:Connect(function(enterPressed)
        if enterPressed then tryApply() end
    end)

    return row
end

local ESPSection=CreateVisualSection(
    "PLAYER ESP",
    "See every player with chams, boxes, names, health, and tracers.",
    412,
    1
)

local ESPMasterToggle=CreateVisualToggle(ESPSection,"Master switch — enable all ESP",ESPSettings.Master,"Master",52,function(value)
    UpdateESPStatus(0)
end)
CreateVisualToggle(ESPSection,"Chams — highlight player bodies",ESPSettings.Chams,"Chams",96)
CreateVisualToggle(ESPSection,"Box ESP — corner brackets",ESPSettings.Boxes,"Boxes",140)
CreateVisualToggle(ESPSection,"Nametags — names above heads",ESPSettings.Names,"Names",184)
CreateVisualToggle(ESPSection,"Health bars — live health status",ESPSettings.Health,"Health",228)
CreateVisualToggle(ESPSection,"Distance — meters below names",ESPSettings.Distance,"Distance",272)
CreateVisualToggle(ESPSection,"Tracers — screen lines to players",ESPSettings.Tracers,"Tracers",316)
CreateVisualToggle(ESPSection,"Team check — hide teammates",ESPSettings.TeamCheck,"TeamCheck",360)

local StyleSection=CreateVisualSection(
    "ESP STYLE",
    "Fine-tune how your visuals look and render.",
    280,
    2
)

CreateVisualToggle(StyleSection,"Accent sync — match UI theme color",ESPSettings.AccentSync,"AccentSync",52)
CreateVisualToggle(StyleSection,"Rainbow mode — animated colors",ESPSettings.Rainbow,"Rainbow",96)
CreateVisualToggle(StyleSection,"Team colors — use player team colors",ESPSettings.TeamColors,"TeamColors",140)
CreateVisualToggle(StyleSection,"Through walls — always visible on top",ESPSettings.ThroughWalls,"ThroughWalls",184)
CreateVisualInput(StyleSection,"Max distance — studs, Inf allowed","MaxDistance",228)

local WorldSection=CreateVisualSection(
    "WORLD VISUALS",
    "Change lighting and add screen overlays.",
    148,
    3
)

local ESPFullbrightToggle=CreateVisualToggle(WorldSection,"Fullbright — brighten the world",ESPSettings.Fullbright,"Fullbright",52,SetFullbright)
local ESPCrosshairToggle=CreateVisualToggle(WorldSection,"Crosshair — center screen overlay",ESPSettings.Crosshair,"Crosshair",96,function(value)
    CrosshairHolder.Visible=value
end)

--========================================================
-- VISUALS THEME SYNC
--========================================================

local function UpdateVisualsTheme(theme)
    if VisualScroll and VisualScroll.Parent then
        VisualScroll.ScrollBarImageColor3=theme.Accent
    end

    for _,object in ipairs(VisualThemeObjects) do
        if object and object.Parent then
            if object:IsA("Frame") then
                if object.Name=="VisualSection" then
                    object.BackgroundColor3=theme.PanelLight
                elseif object.Name=="VisualRow" then
                    object.BackgroundColor3=theme.Background
                end
            elseif object:IsA("TextLabel") then
                object.TextColor3=object:GetAttribute("MutedText") and theme.Muted or theme.Text
            elseif object:IsA("TextButton") then
                if object:GetAttribute("VisualToggle") then
                    object.BackgroundColor3=object:GetAttribute("ToggleOn") and theme.Accent or theme.Background
                    object.TextColor3=theme.Text
                else
                    object.BackgroundColor3=ButtonColor()
                    object.TextColor3=theme.Text
                end
            elseif object:IsA("TextBox") then
                object.BackgroundColor3=theme.Background
                object.TextColor3=theme.Text
                object.PlaceholderColor3=theme.Muted
            elseif object:IsA("UIStroke") then
                object.Color=theme.Accent
            end
        end
    end

    if VisualTitle and VisualTitle.Parent then
        VisualTitle.TextColor3=theme.Text
    end
    if VisualSubtitle and VisualSubtitle.Parent then
        VisualSubtitle.TextColor3=theme.Muted
    end
    if ESPStatusLabel and ESPStatusLabel.Parent then
        ESPStatusLabel.TextColor3=ESPSettings.Master and theme.Accent or theme.Muted
    end
    for _,part in ipairs(CrosshairParts) do
        part.BackgroundColor3=theme.Accent
    end
end

local BaseApplyTheme=ApplyTheme
ApplyTheme=function(theme)
    BaseApplyTheme(theme)
    UpdateVisualsTheme(theme)
end

--========================================================
-- ESP RUNTIME
--========================================================

local ESPEntries={}

local function RemoveESPVisuals(entry)
    if entry.Billboard and entry.Billboard.Parent then
        entry.Billboard:Destroy()
    end
    if entry.Highlight and entry.Highlight.Parent then
        entry.Highlight:Destroy()
    end
    entry.Billboard=nil
    entry.BoxFrame=nil
    entry.BoxStroke=nil
    entry.Brackets=nil
    entry.NameLabel=nil
    entry.InfoLabel=nil
    entry.HealthBack=nil
    entry.HealthFill=nil
    entry.Highlight=nil
end

local function RemoveESPEntry(plr)
    local entry=ESPEntries[plr]
    if not entry then return end
    RemoveESPVisuals(entry)
    if entry.Tracer and entry.Tracer.Parent then
        entry.Tracer:Destroy()
    end
    ESPEntries[plr]=nil
end

local function CreateTracer()
    return Create("Frame",{
        Name="BubbaESP_Tracer",
        BackgroundColor3=UIAccent,
        BackgroundTransparency=0.2,
        BorderSizePixel=0,
        Size=UDim2.fromOffset(0,1),
        Visible=false,
        ZIndex=1
    },ESPGui)
end

local function BuildESPVisuals(entry)
    local character=entry.Character
    if not character then return end

    local hrp=character:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    RemoveESPVisuals(entry)

    local highlight=Create("Highlight",{
        Name="BubbaESP_Highlight",
        Adornee=character,
        FillColor=UIAccent,
        FillTransparency=0.55,
        OutlineColor=Color3.fromRGB(255,255,255),
        OutlineTransparency=0,
        DepthMode=ESPSettings.ThroughWalls and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded,
        Enabled=false
    },character)
    entry.Highlight=highlight

    local billboard=Create("BillboardGui",{
        Name="BubbaESP_Tag",
        Adornee=hrp,
        Size=UDim2.new(4.4,0,7.6,0),
        AlwaysOnTop=ESPSettings.ThroughWalls,
        MaxDistance=ESPSettings.MaxDistance,
        Enabled=false
    },hrp)
    entry.Billboard=billboard

    local boxFrame=Create("Frame",{
        Name="Box",
        AnchorPoint=Vector2.new(0.5,0),
        Position=UDim2.new(0.5,0,0.263,0),
        Size=UDim2.new(0.42,0,0.618,0),
        BackgroundTransparency=1,
        BorderSizePixel=0
    },billboard)
    entry.BoxFrame=boxFrame
    entry.BoxStroke=Stroke(boxFrame,UIAccent,0.25,1.4)

    entry.Brackets={}
    for _,corner in ipairs({{1,1},{1,-1},{-1,1},{-1,-1}}) do
        local sx,sy=corner[1],corner[2]
        local anchor=Vector2.new(sx==-1 and 0 or 1, sy==-1 and 0 or 1)
        local position=UDim2.new(sx==-1 and 0 or 1, 0, sy==-1 and 0 or 1, 0)

        local horizontal=Create("Frame",{
            AnchorPoint=anchor,
            Position=position,
            Size=UDim2.new(0.32,0,0,2),
            BackgroundColor3=UIAccent,
            BackgroundTransparency=0.1,
            BorderSizePixel=0
        },boxFrame)

        local vertical=Create("Frame",{
            AnchorPoint=anchor,
            Position=position,
            Size=UDim2.new(0,2,0.24,0),
            BackgroundColor3=UIAccent,
            BackgroundTransparency=0.1,
            BorderSizePixel=0
        },boxFrame)

        table.insert(entry.Brackets,horizontal)
        table.insert(entry.Brackets,vertical)
    end

    local healthBack=Create("Frame",{
        Name="HealthBack",
        AnchorPoint=Vector2.new(1,0.5),
        Position=UDim2.new(0.29,-7,0.5,0),
        Size=UDim2.new(0,4,0.5,0),
        BackgroundColor3=Color3.fromRGB(12,12,16),
        BackgroundTransparency=0.25,
        BorderSizePixel=0
    },billboard)

    local healthFill=Create("Frame",{
        Name="HealthFill",
        AnchorPoint=Vector2.new(1,1),
        Position=UDim2.new(1,0,1,0),
        Size=UDim2.new(1,0,1,0),
        BackgroundColor3=Color3.fromRGB(75,215,130),
        BorderSizePixel=0
    },healthBack)

    entry.HealthBack=healthBack
    entry.HealthFill=healthFill

    local nameLabel=Create("TextLabel",{
        Name="NameLabel",
        AnchorPoint=Vector2.new(0.5,1),
        Position=UDim2.new(0.5,0,0.263,-18),
        Size=UDim2.fromOffset(260,15),
        BackgroundTransparency=1,
        Text=entry.Player.DisplayName,
        TextColor3=Color3.fromRGB(255,255,255),
        TextStrokeColor3=Color3.new(0,0,0),
        TextStrokeTransparency=0.4,
        TextSize=12,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Center
    },billboard)

    local infoLabel=Create("TextLabel",{
        Name="InfoLabel",
        AnchorPoint=Vector2.new(0.5,1),
        Position=UDim2.new(0.5,0,0.263,-2),
        Size=UDim2.fromOffset(260,14),
        BackgroundTransparency=1,
        Text="",
        TextColor3=Color3.fromRGB(235,235,245),
        TextStrokeColor3=Color3.new(0,0,0),
        TextStrokeTransparency=0.5,
        TextSize=10,
        Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Center
    },billboard)

    entry.NameLabel=nameLabel
    entry.InfoLabel=infoLabel
end

local ESPStatusClock=0

RunService.RenderStepped:Connect(function(deltaTime)
    if unloading then return end

    local camera=workspace.CurrentCamera
    if not camera then return end

    local active=ESPSettings.Master
    local rainbowColor=ESPSettings.Rainbow and Color3.fromHSV((tick()*0.35)%1,0.7,1) or nil

    if ESPSettings.Crosshair then
        local crosshairColor=rainbowColor or UIAccent
        for _,part in ipairs(CrosshairParts) do
            part.BackgroundColor3=crosshairColor
        end
    end

    for _,plr in ipairs(Players:GetPlayers()) do
        if plr~=Player then
            local entry=ESPEntries[plr]
            if not entry then
                entry={Player=plr,Tracer=CreateTracer()}
                ESPEntries[plr]=entry
            end
            if plr.Character~=entry.Character then
                RemoveESPVisuals(entry)
                entry.Character=plr.Character
            end
            if entry.Character and not entry.Billboard then
                BuildESPVisuals(entry)
            end
        end
    end

    for plr,entry in pairs(ESPEntries) do
        if not plr.Parent then
            RemoveESPEntry(plr)
        end
    end

    local viewport=camera.ViewportSize
    local cameraPosition=camera.CFrame.Position
    local tracked=0

    for plr,entry in pairs(ESPEntries) do
        local character=entry.Character
        local billboard=entry.Billboard

        if character and billboard and billboard.Parent then
            local humanoid=character:FindFirstChildOfClass("Humanoid")
            local hrp=character:FindFirstChild("HumanoidRootPart")
            local alive=humanoid~=nil and humanoid.Health>0

            local sameTeam=ESPSettings.TeamCheck and plr.Team~=nil and plr.Team==Player.Team
            local rootPos=hrp and hrp.Position
            local inRange=true
            if rootPos then
                inRange=(cameraPosition-rootPos).Magnitude<=ESPSettings.MaxDistance
            end

            local visible=active and alive and not sameTeam and rootPos~=nil and inRange
            if visible then
                tracked+=1
            end

            local color
            if ESPSettings.TeamColors and not plr.Neutral and plr.Team and plr.Team.TeamColor then
                color=plr.Team.TeamColor.Color
            elseif rainbowColor then
                color=rainbowColor
            elseif ESPSettings.AccentSync then
                color=UIAccent
            else
                color=Color3.fromRGB(255,255,255)
            end

            if entry.Highlight and entry.Highlight.Parent then
                entry.Highlight.Enabled=visible and ESPSettings.Chams
                entry.Highlight.FillColor=color
                entry.Highlight.OutlineColor=Color3.fromRGB(255,255,255)
                entry.Highlight.DepthMode=ESPSettings.ThroughWalls and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
            end

            billboard.Enabled=visible and (ESPSettings.Boxes or ESPSettings.Names or ESPSettings.Distance or ESPSettings.Health)
            billboard.AlwaysOnTop=ESPSettings.ThroughWalls
            billboard.MaxDistance=ESPSettings.MaxDistance

            if entry.BoxFrame then
                entry.BoxFrame.Visible=ESPSettings.Boxes
            end
            if entry.BoxStroke then
                entry.BoxStroke.Color=color
            end
            if entry.Brackets then
                for _,bracket in ipairs(entry.Brackets) do
                    bracket.BackgroundColor3=color
                end
            end
            if entry.NameLabel then
                entry.NameLabel.Visible=ESPSettings.Names
                if ESPSettings.Names and entry.NameLabel.Text~=plr.DisplayName then
                    entry.NameLabel.Text=plr.DisplayName
                end
            end
            if entry.InfoLabel then
                entry.InfoLabel.Visible=ESPSettings.Distance
                if ESPSettings.Distance and rootPos then
                    entry.InfoLabel.Text="@"..plr.Name.."  •  "..math.floor((cameraPosition-rootPos).Magnitude).."m"
                end
            end
            if entry.HealthBack then
                entry.HealthBack.Visible=ESPSettings.Health
                if ESPSettings.Health and humanoid then
                    local fraction=math.clamp(humanoid.Health/math.max(humanoid.MaxHealth,1),0,1)
                    entry.HealthFill.Size=UDim2.new(1,0,fraction,0)
                    entry.HealthFill.BackgroundColor3=Color3.fromRGB(235,60,70):Lerp(Color3.fromRGB(75,215,130),fraction)
                end
            end

            local tracer=entry.Tracer
            if tracer then
                local show=visible and ESPSettings.Tracers
                if show then
                    local head=character:FindFirstChild("Head")
                    local targetPosition=head and head.Position or (rootPos and rootPos+Vector3.new(0,1.5,0))
                    if targetPosition then
                        local screenPosition,onScreen=camera:WorldToViewportPoint(targetPosition)
                        if onScreen then
                            local origin=Vector2.new(viewport.X/2,viewport.Y)
                            local target=Vector2.new(screenPosition.X,screenPosition.Y)
                            local delta=target-origin
                            tracer.Visible=true
                            tracer.BackgroundColor3=color
                            tracer.Size=UDim2.fromOffset(delta.Magnitude,1)
                            tracer.Position=UDim2.fromOffset((origin.X+target.X)/2,(origin.Y+target.Y)/2)
                            tracer.Rotation=math.deg(math.atan2(delta.Y,delta.X))
                        else
                            tracer.Visible=false
                        end
                    else
                        tracer.Visible=false
                    end
                else
                    tracer.Visible=false
                end
            end
        else
            if entry.Tracer then
                entry.Tracer.Visible=false
            end
        end
    end

    ESPStatusClock+=deltaTime or 0
    if ESPStatusClock>=0.25 then
        ESPStatusClock=0
        UpdateESPStatus(tracked)
    end
end)

UpdateESPStatus(0)

--========================================================
-- VISUALS CLEANUP (runs when Bubba unloads)
--========================================================

local function CleanupVisuals()
    for plr,entry in pairs(ESPEntries) do
        RemoveESPVisuals(entry)
        if entry.Tracer and entry.Tracer.Parent then
            entry.Tracer:Destroy()
        end
        ESPEntries[plr]=nil
    end

    if FullbrightSaved then
        for property,value in pairs(FullbrightSaved) do
            SafeSet(Lighting,property,value)
        end
        FullbrightSaved=nil
    end

    if ESPGui and ESPGui.Parent then
        ESPGui:Destroy()
    end
end

ScreenGui.Destroying:Connect(function()
    CleanupVisuals()
end)

Player.CharacterAdded:Connect(function(character)
    task.wait(0.35)
    if unloading or not ScreenGui.Parent then return end
    ApplyCharacterSettings()
    if CharacterSettings.Noclip then
        SetNoclip(true)
    end
end)

------------------------------------------------------------
-- CHAOS ENGINE HANDLE (filled in by the owner FUN deck)
-- Declared before UnloadBubba so the outro can shut every
-- fling / troll loop down before the curtain call begins.
------------------------------------------------------------
local ChaosEngine=nil
MM2Engine=nil

local function UnloadBubba()
    if unloading then return end
    unloading=true
    -- stop every chaos loop before the curtain call begins
    if ChaosEngine then
        pcall(function()
            ChaosEngine.StopAll()
        end)
    end

    if MM2Engine then
        pcall(function()
            MM2Engine.StopAll()
        end)
    end

    if NoclipConnection then
        NoclipConnection:Disconnect()
        NoclipConnection=nil
    end

    if InfiniteJumpConnection then
        InfiniteJumpConnection:Disconnect()
        InfiniteJumpConnection=nil
    end

    for part,wasCollidable in pairs(OriginalCollisions) do
        if part and part.Parent then
            part.CanCollide=wasCollidable
        end
        OriginalCollisions[part]=nil
    end

    local theme=CurrentTheme

    -- hide every floating layer so the outro owns the whole screen
    if MobileToggle and MobileToggle.Parent then MobileToggle.Visible=false end
    if MobileNotification and MobileNotification.Parent then MobileNotification.Visible=false end
    if AntiAfkToast and AntiAfkToast.Parent then AntiAfkToast.Visible=false end

    ------------------------------------------------------------
    -- THE BUBBA ASCENSION | cinematic outro v7 — THE LAST LIGHT
    -- The hub does not simply close. It becomes light, and leaves.
    --   1. THE FOLD     — the hub window itself spins down into a
    --                     single point of theme-colored light while
    --                     shards of it spiral home and the room
    --                     goes dark
    --   2. THE CHARGE   — a crystal core spins up over the void:
    --                     rotating god-rays (an echo of the boot
    --                     screen), inbound energy streams and a
    --                     heartbeat that accelerates like an
    --                     engine redlining
    --   3. THE IGNITION — supernova: a double flash, four shockwave
    --                     rings, a radial burst of light rays and
    --                     a beat of camera shake
    --   4. THE VOYAGE   — hyperspace: the starfield stretches into
    --                     warp streaks and rides the accent light
    --                     of the theme you are wearing toward one
    --                     distant destination star
    --   5. THE FAREWELL — the stars calm, shooting stars cross,
    --                     and the gold farewell hangs in the dark:
    --                     THANK YOU FOR USING BUBBA
    --   6. THE RELEASE  — one last caption, then the whole memory
    --                     dissolves back into the game
    ------------------------------------------------------------

    local Ok,Err=pcall(function()
        -- the light of the show is the theme you are wearing
        local accent=theme.Accent
        local AccentSoft=accent:Lerp(Color3.new(1,1,1),0.35)
        local StarIvory=Color3.fromRGB(250,246,238)
        local StarTint=accent:Lerp(Color3.new(1,1,1),0.45)
        local CoreWhite=Color3.fromRGB(255,248,232)
        local Gold=Color3.fromRGB(233,190,99)
        local GoldDeep=Color3.fromRGB(217,164,55)
        local Ivory=Color3.fromRGB(244,233,214)
        local SpaceDeep=Color3.fromRGB(4,5,10)

        ------------------------------------------------------------
        -- VEIL: the stage. oversized so the ignition shake never
        -- exposes a screen edge
        ------------------------------------------------------------
        local Veil=Create("Frame",{
            Name="AscensionVeil",
            Size=UDim2.fromScale(1.12,1.12),
            Position=UDim2.new(-0.06,0,-0.06,0),
            BackgroundColor3=SpaceDeep,
            BackgroundTransparency=1,
            BorderSizePixel=0,
            ZIndex=400
        },ScreenGui)

        -- everything cosmic lives inside one canvas group so the
        -- entire memory can dissolve as a single fade at the end
        local World=Create("CanvasGroup",{
            Name="AscensionWorld",
            Size=UDim2.fromScale(1,1),
            BackgroundTransparency=1,
            GroupTransparency=1,
            BorderSizePixel=0,
            ZIndex=401
        },Veil)

        ------------------------------------------------------------
        -- NEBULAE: two soft breathing color fields for depth
        ------------------------------------------------------------
        local NebA=Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.30,0,0.34,0),
            Size=UDim2.new(0.78,0,0.58,0),
            BackgroundColor3=accent,
            BackgroundTransparency=0.90,
            BorderSizePixel=0,
            ZIndex=1
        },World)
        Round(NebA,400)
        Create("UIGradient",{
            Rotation=45,
            Transparency=NumberSequence.new({
                NumberSequenceKeypoint.new(0,1),
                NumberSequenceKeypoint.new(0.5,0.25),
                NumberSequenceKeypoint.new(1,1)
            })
        },NebA)

        local NebB=Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.72,0,0.66,0),
            Size=UDim2.new(0.62,0,0.46,0),
            BackgroundColor3=Gold:Lerp(SpaceDeep,0.55),
            BackgroundTransparency=0.92,
            BorderSizePixel=0,
            ZIndex=1
        },World)
        Round(NebB,400)
        Create("UIGradient",{
            Rotation=130,
            Transparency=NumberSequence.new({
                NumberSequenceKeypoint.new(0,1),
                NumberSequenceKeypoint.new(0.5,0.30),
                NumberSequenceKeypoint.new(1,1)
            })
        },NebB)

        ------------------------------------------------------------
        -- STARFIELD: 110 stars that twinkle at rest and stretch
        -- into radial warp streaks during the voyage
        ------------------------------------------------------------
        local Stars={}
        for i=1,110 do
            local tint=StarIvory
            if math.random(1,100)<=26 then
                tint=StarTint
            end
            local star=Create("Frame",{
                AnchorPoint=Vector2.new(0.5,0.5),
                Size=UDim2.fromOffset(3,3),
                BackgroundColor3=tint,
                BackgroundTransparency=1,
                BorderSizePixel=0,
                ZIndex=3
            },World)
            Round(star,4)
            Stars[i]={
                Obj=star,
                Ang=math.rad(math.random(0,359)),
                Dist=0.05+math.random(0,125)/100,
                Tw=math.random(0,100)/100
            }
        end

        -- one distant destination star the warp rides toward
        local DestStar=Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0.5,0),
            Size=UDim2.fromOffset(5,5),
            BackgroundColor3=CoreWhite,
            BackgroundTransparency=1,
            BorderSizePixel=0,
            ZIndex=10
        },World)
        Round(DestStar,6)

        ------------------------------------------------------------
        -- INBOUND STREAMS: energy dots pulled into the core
        ------------------------------------------------------------
        local Streams={}
        for i=1,16 do
            local dot=Create("Frame",{
                AnchorPoint=Vector2.new(0.5,0.5),
                Size=UDim2.fromOffset(3,3),
                BackgroundColor3=AccentSoft,
                BackgroundTransparency=1,
                BorderSizePixel=0,
                ZIndex=5
            },World)
            Round(dot,4)
            Streams[i]={
                Obj=dot,
                Ang=math.rad(math.random(0,359)),
                Dist=math.random(25,100)/100,
                Spd=0.30+math.random(0,25)/100
            }
        end

        ------------------------------------------------------------
        -- GOD RAYS: the charge corona, a direct echo of the boot
        -- screen's rotating crystal rays
        ------------------------------------------------------------
        local RaysHolder=Create("Frame",{
            Name="ChargeRays",
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0.5,0),
            Size=UDim2.fromOffset(0,0),
            BackgroundTransparency=1,
            ZIndex=6
        },World)
        local RaysScale=Create("UIScale",{Scale=0.45},RaysHolder)
        local RayFrames={}
        for i=1,7 do
            local ray=Create("Frame",{
                AnchorPoint=Vector2.new(0.5,0.5),
                Position=UDim2.fromOffset(0,0),
                Size=UDim2.fromOffset(math.random(270,430),2),
                BackgroundColor3=AccentSoft,
                BackgroundTransparency=1,
                BorderSizePixel=0,
                Rotation=(i*(360/7))+math.random(-9,9)
            },RaysHolder)
            Create("UIGradient",{
                Transparency=NumberSequence.new({
                    NumberSequenceKeypoint.new(0,1),
                    NumberSequenceKeypoint.new(0.5,0.3),
                    NumberSequenceKeypoint.new(1,1)
                })
            },ray)
            table.insert(RayFrames,ray)
        end

        ------------------------------------------------------------
        -- SHOCKWAVE RINGS: expand once, then clean themselves up
        ------------------------------------------------------------
        local function ShockRing(toPx,dur,thick,col,startTr)
            task.spawn(function()
                if not World.Parent then return end
                local ring=Create("Frame",{
                    AnchorPoint=Vector2.new(0.5,0.5),
                    Position=UDim2.new(0.5,0,0.5,0),
                    Size=UDim2.fromOffset(26,26),
                    BackgroundTransparency=1,
                    BorderSizePixel=0,
                    ZIndex=8
                },World)
                local st=Stroke(ring,col,startTr or 0.08,thick)
                Tween(ring,{Size=UDim2.fromOffset(toPx,toPx)},dur,Enum.EasingStyle.Quart)
                PlayTween(st,{Transparency=1},dur,Enum.EasingStyle.Sine)
                if ring.Parent then
                    ring:Destroy()
                end
            end)
        end

        ------------------------------------------------------------
        -- BURST RAYS: the supernova's radial light lances
        ------------------------------------------------------------
        local function BurstRay(theta,len,dur)
            task.spawn(function()
                if not World.Parent then return end
                local ray=Create("Frame",{
                    AnchorPoint=Vector2.new(0,0.5),
                    Position=UDim2.new(0.5,0,0.5,0),
                    Size=UDim2.fromOffset(0,3),
                    BackgroundColor3=CoreWhite,
                    BackgroundTransparency=0.15,
                    Rotation=theta,
                    BorderSizePixel=0,
                    ZIndex=9
                },World)
                Round(ray,2)
                Create("UIGradient",{
                    Transparency=NumberSequence.new({
                        NumberSequenceKeypoint.new(0,0.1),
                        NumberSequenceKeypoint.new(1,1)
                    })
                },ray)
                Tween(ray,{Size=UDim2.fromOffset(len,3),BackgroundTransparency=0.9},dur,Enum.EasingStyle.Quart)
                task.delay(dur+0.05,function()
                    if ray.Parent then
                        ray:Destroy()
                    end
                end)
            end)
        end

        ------------------------------------------------------------
        -- SHOOTING STARS: one quiet farewell crosser
        ------------------------------------------------------------
        local function ShootingStar(x0,y0,x1,y1,delayS,dur)
            task.delay(delayS,function()
                if not World.Parent then return end
                local head=Create("Frame",{
                    AnchorPoint=Vector2.new(0,0.5),
                    Position=UDim2.new(x0,0,y0,0),
                    Size=UDim2.fromOffset(110,2),
                    BackgroundTransparency=1,
                    Rotation=math.deg(math.atan2(y1-y0,x1-x0)),
                    BorderSizePixel=0,
                    ZIndex=4
                },World)
                local streak=Create("Frame",{
                    Size=UDim2.new(1,0,1,0),
                    BackgroundColor3=CoreWhite,
                    BackgroundTransparency=1,
                    BorderSizePixel=0
                },head)
                Create("UIGradient",{
                    Transparency=NumberSequence.new({
                        NumberSequenceKeypoint.new(0,1),
                        NumberSequenceKeypoint.new(0.7,0.35),
                        NumberSequenceKeypoint.new(1,0.1)
                    })
                },streak)
                local glow=Create("Frame",{
                    AnchorPoint=Vector2.new(1,0.5),
                    Position=UDim2.new(1,0,0.5,0),
                    Size=UDim2.fromOffset(5,5),
                    BackgroundColor3=CoreWhite,
                    BackgroundTransparency=1,
                    BorderSizePixel=0
                },head)
                Round(glow,5)
                task.spawn(function()
                    Tween(head,{Position=UDim2.new(x1,0,y1,0)},dur,Enum.EasingStyle.Sine)
                    PlayTween(streak,{BackgroundTransparency=0.3},0.18)
                    PlayTween(glow,{BackgroundTransparency=0.15},0.18)
                    PlayTween(streak,{BackgroundTransparency=1},math.max(0.3,dur-0.18))
                    if head.Parent then
                        head:Destroy()
                    end
                end)
            end)
        end

        ------------------------------------------------------------
        -- THE CORE: the point everything folds into
        ------------------------------------------------------------
        local CoreRoot=Create("Frame",{
            Name="AscensionCore",
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0.5,0),
            Size=UDim2.fromOffset(160,160),
            BackgroundTransparency=1,
            BorderSizePixel=0,
            ZIndex=403
        },Veil)
        local CoreScale=Create("UIScale",{Scale=0.40},CoreRoot)
        local Halo=Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0.5,0),
            Size=UDim2.fromOffset(160,160),
            BackgroundColor3=accent,
            BackgroundTransparency=1,
            BorderSizePixel=0
        },CoreRoot)
        Round(Halo,100)
        local Glow=Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0.5,0),
            Size=UDim2.fromOffset(90,90),
            BackgroundColor3=accent,
            BackgroundTransparency=1,
            BorderSizePixel=0
        },CoreRoot)
        Round(Glow,100)
        local Mid=Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0.5,0),
            Size=UDim2.fromOffset(40,40),
            BackgroundColor3=AccentSoft,
            BackgroundTransparency=1,
            BorderSizePixel=0
        },CoreRoot)
        Round(Mid,100)
        local Inner=Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0.5,0),
            Size=UDim2.fromOffset(13,13),
            BackgroundColor3=CoreWhite,
            BackgroundTransparency=1,
            BorderSizePixel=0
        },CoreRoot)
        Round(Inner,100)

        ------------------------------------------------------------
        -- IGNITION FLASH: sits above the whole world
        ------------------------------------------------------------
        local Flash=Create("Frame",{
            Name="IgnitionFlash",
            Size=UDim2.fromScale(1,1),
            BackgroundColor3=CoreWhite,
            BackgroundTransparency=1,
            BorderSizePixel=0,
            ZIndex=405
        },Veil)

        ------------------------------------------------------------
        -- THE FAREWELL: gold typography hanging in the starfield
        ------------------------------------------------------------
        local TopLine=Create("TextLabel",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0.088,0),
            Size=UDim2.new(0.9,0,0,14),
            BackgroundTransparency=1,
            Text="T H E   L I G H T   G O E S   W I T H   Y O U",
            TextColor3=Gold,
            TextSize=10,
            Font=Enum.Font.Gotham,
            TextTransparency=1,
            ZIndex=13
        },World)
        local DiamondL=Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,-176,0.088,0),
            Size=UDim2.fromOffset(7,7),
            Rotation=45,
            BackgroundColor3=Gold,
            BackgroundTransparency=1,
            BorderSizePixel=0,
            ZIndex=13
        },World)
        local DiamondR=Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,176,0.088,0),
            Size=UDim2.fromOffset(7,7),
            Rotation=45,
            BackgroundColor3=Gold,
            BackgroundTransparency=1,
            BorderSizePixel=0,
            ZIndex=13
        },World)
        local ThanksLine=Create("TextLabel",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0.138,0),
            Size=UDim2.new(0.9,0,0,30),
            BackgroundTransparency=1,
            Text="Thank You for Using",
            TextColor3=Ivory,
            TextSize=26,
            Font=Enum.Font.Bodoni,
            TextTransparency=1,
            ZIndex=13
        },World)
        local BubbaLine=Create("TextLabel",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0.203,0),
            Size=UDim2.new(0.9,0,0,64),
            BackgroundTransparency=1,
            Text="BUBBA",
            TextColor3=Color3.fromRGB(255,255,255),
            TextSize=62,
            Font=Enum.Font.Bodoni,
            TextTransparency=1,
            ZIndex=14
        },World)
        local BubbaGrad=Create("UIGradient",{
            Rotation=90,
            Color=ColorSequence.new({
                ColorSequenceKeypoint.new(0,Color3.fromRGB(255,233,174)),
                ColorSequenceKeypoint.new(1,GoldDeep)
            })
        },BubbaLine)
        local Underline=Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0.249,0),
            Size=UDim2.fromOffset(0,3),
            BackgroundColor3=Gold,
            BorderSizePixel=0,
            ZIndex=14
        },World)
        Round(Underline,3)
        local Footer=Create("TextLabel",{
            AnchorPoint=Vector2.new(0.5,1),
            Position=UDim2.new(0.5,0,1,-20),
            Size=UDim2.new(0.8,0,0,16),
            BackgroundTransparency=1,
            Text="B U B B A   S C R I P T S",
            TextColor3=Color3.fromRGB(176,164,136),
            TextSize=8,
            Font=Enum.Font.Gotham,
            TextTransparency=1,
            ZIndex=15
        },World)
        local Caption=Create("TextLabel",{
            AnchorPoint=Vector2.new(0.5,1),
            Position=UDim2.new(0.5,0,1,-44),
            Size=UDim2.new(0.8,0,0,16),
            BackgroundTransparency=1,
            Text="",
            TextColor3=Gold,
            TextSize=10,
            Font=Enum.Font.Gotham,
            TextXAlignment=Enum.TextXAlignment.Center,
            TextTransparency=1,
            ZIndex=16
        },World)
        local function SayCaption(text)
            if Caption and Caption.Parent then
                Caption.Text=text
                Tween(Caption,{TextTransparency=0.12},0.3)
            end
        end
        local function ClearCaption()
            if Caption and Caption.Parent then
                Tween(Caption,{TextTransparency=1},0.3)
            end
        end

        ------------------------------------------------------------
        -- RENDER ENGINE: one heartbeat drives the whole ascension
        ------------------------------------------------------------
        local Phase=1 -- 1 fold | 2 charge | 3 voyage | 4 farewell
        local Clock=0
        local Elapsed=0
        local Last=os.clock()
        local HBPhase=0
        local ChargeT=0
        local Warp=0
        local WarpTarget=0

        task.spawn(function()
            while Veil.Parent do
                local now=os.clock()
                local dt=now-Last
                Last=now
                Clock=Clock+dt
                Elapsed=Elapsed+dt

                -- warp intensity eases toward its target
                if Warp<WarpTarget then
                    Warp=math.min(WarpTarget,Warp+dt/0.9)
                else
                    Warp=math.max(WarpTarget,Warp-dt/0.45)
                end

                local halfW=Veil.AbsoluteSize.X/2
                local halfH=Veil.AbsoluteSize.Y/2
                local SkyGlow=math.min(1,Elapsed/1.3)

                -- THE CHARGE: the core redlines and the corona spins up
                if Phase==2 then
                    ChargeT=ChargeT+dt
                    local e=math.min(1,ChargeT/1.98)
                    HBPhase=HBPhase+dt*(3.2+15*e*e)
                    local pulse=0.5+0.5*math.sin(HBPhase)
                    CoreScale.Scale=0.68+0.34*e+0.08*pulse
                    Mid.BackgroundTransparency=0.45-0.20*e
                    RaysScale.Scale=0.45+0.60*e
                    RaysHolder.Rotation=RaysHolder.Rotation+dt*(30+210*e)
                end

                -- inbound streams feed the core, then burn off
                for _,st in ipairs(Streams) do
                    if Phase==2 then
                        st.Dist=st.Dist-dt*(st.Spd+0.85*(1-st.Dist))
                        if st.Dist<0.05 then
                            st.Dist=0.72+math.random(0,30)/100
                            st.Ang=math.rad(math.random(0,359))
                        end
                        local bright=0.35+0.60*(1-st.Dist)
                        st.Obj.BackgroundTransparency=1-bright
                    else
                        st.Obj.BackgroundTransparency=math.min(1,st.Obj.BackgroundTransparency+dt*3)
                    end
                    st.Obj.Position=UDim2.new(
                        0.5,math.cos(st.Ang)*st.Dist*halfW,
                        0.5,math.sin(st.Ang)*st.Dist*halfH
                    )
                    local sz=2+4*st.Dist
                    st.Obj.Size=UDim2.fromOffset(sz,sz)
                end

                -- STARFIELD: twinkle at rest, streak in warp
                for _,s in ipairs(Stars) do
                    s.Dist=s.Dist+dt*(0.02+Warp*(0.55+s.Dist*2.0))
                    if s.Dist>1.38 then
                        s.Dist=0.03+math.random(0,7)/100
                        s.Ang=math.rad(math.random(0,359))
                    end
                    local calmTr=0.32+0.45*math.abs(math.sin(Clock*1.25+s.Tw*6.283))
                    local warpTr=math.max(0.05,0.55-s.Dist*0.36)
                    local tr=calmTr+(warpTr-calmTr)*Warp
                    s.Obj.BackgroundTransparency=1-(1-tr)*SkyGlow
                    local len=2+Warp*(8+s.Dist*52)
                    local th=2
                    if Warp>0.35 and s.Dist>0.75 then
                        th=3
                    end
                    s.Obj.Size=UDim2.fromOffset(len,th)
                    s.Obj.Position=UDim2.new(
                        0.5,math.cos(s.Ang)*s.Dist*halfW,
                        0.5,math.sin(s.Ang)*s.Dist*halfH
                    )
                    s.Obj.Rotation=math.deg(s.Ang)
                end

                -- nebulae breathe
                NebA.Position=UDim2.new(
                    0.30+0.035*math.sin(Clock*0.10),
                    0,
                    0.34+0.03*math.sin(Clock*0.13+1.3),
                    0
                )
                NebB.Position=UDim2.new(
                    0.72+0.03*math.sin(Clock*0.12+2.1),
                    0,
                    0.66+0.035*math.sin(Clock*0.09+0.4),
                    0
                )

                -- the gold shimmer never stops sweeping through BUBBA
                BubbaGrad.Rotation=(Clock*35+90)%360

                task.wait(1/30)
            end
        end)

        ------------------------------------------------------------
        -- SHOWTIME
        -- PHASE 1: THE FOLD (0.00s) — the room goes dark and the
        -- hub spins itself down into a point of light
        ------------------------------------------------------------
        Tween(Veil,{BackgroundTransparency=0},0.5)
        Tween(World,{GroupTransparency=0},1.2)

        -- the hub window itself folds into the light
        task.spawn(function()
            pcall(function()
                Main.Visible=true
                Main.Rotation=0
                local vw=ScreenGui.AbsoluteSize.X
                local vh=ScreenGui.AbsoluteSize.Y
                local w=Main.AbsoluteSize.X
                local h=Main.AbsoluteSize.Y
                Main.AnchorPoint=Vector2.new(0.5,0.5)
                if vw>10 and vh>10 and w>=50 and h>=50 then
                    -- pin the window exactly where it currently sits,
                    -- then drag it home to the center of the screen
                    local cx=Main.Position.X.Scale*vw+Main.Position.X.Offset+w/2
                    local cy=Main.Position.Y.Scale*vh+Main.Position.Y.Offset+h/2
                    Main.Position=UDim2.new(0,cx,0,cy)
                else
                    Main.Position=UDim2.new(0.5,0,0.5,0)
                end
                local FoldScale=Create("UIScale",{Scale=1},Main)
                Tween(Main,{Position=UDim2.new(0.5,0,0.5,0)},0.62,Enum.EasingStyle.Quint,Enum.EasingDirection.In)
                Tween(Main,{Rotation=420},0.62,Enum.EasingStyle.Quint,Enum.EasingDirection.In)
                PlayTween(FoldScale,{Scale=0.02},0.62,Enum.EasingStyle.Quint,Enum.EasingDirection.In)
                Main.Visible=false
            end)
        end)
        task.delay(0.70,function()
            if Main and Main.Parent then
                Main.Visible=false
            end
        end)

        -- shards of the old window spiral home to the light
        task.spawn(function()
            for i=1,26 do
                task.delay(math.random(0,14)/40,function()
                    if not Veil.Parent then return end
                    local ang=math.rad(math.random(0,359))
                    local rad=0.20+math.random(10,40)/100
                    local shard=Create("Frame",{
                        AnchorPoint=Vector2.new(0.5,0.5),
                        Position=UDim2.new(0.5+math.cos(ang)*rad,0,0.5+math.sin(ang)*rad*0.72,0),
                        Size=UDim2.fromOffset(math.random(3,6),math.random(3,6)),
                        BackgroundColor3=accent,
                        BackgroundTransparency=0.15,
                        BorderSizePixel=0,
                        Rotation=math.random(0,90),
                        ZIndex=404
                    },Veil)
                    Round(shard,4)
                    Tween(shard,{
                        Position=UDim2.new(0.5,0,0.5,0),
                        Size=UDim2.fromOffset(1,1),
                        BackgroundTransparency=0.75,
                        Rotation=shard.Rotation+240
                    },0.5,Enum.EasingStyle.Quint,Enum.EasingDirection.In)
                end)
            end
        end)

        -- the core wakes where the window vanished
        Tween(CoreScale,{Scale=0.55},0.5,Enum.EasingStyle.Back)
        Tween(Halo,{BackgroundTransparency=0.90},0.55)
        Tween(Glow,{BackgroundTransparency=0.80},0.55)
        Tween(Mid,{BackgroundTransparency=0.45},0.6)
        Tween(Inner,{BackgroundTransparency=0.05},0.6)

        task.wait(0.62)

        ------------------------------------------------------------
        -- PHASE 2: THE CHARGE (0.62s) — the core redlines
        ------------------------------------------------------------
        Phase=2
        task.delay(0.18,function()
            SayCaption("gathering the light…")
        end)
        for _,ray in ipairs(RayFrames) do
            Tween(ray,{BackgroundTransparency=0.5},0.45)
        end
        -- slow pre-shocks while the core builds
        task.delay(0.40,function()
            ShockRing(230,0.9,1.2,accent,0.55)
        end)
        task.delay(1.00,function()
            ShockRing(320,1.0,1.2,accent,0.55)
        end)

        task.wait(1.98)

        ------------------------------------------------------------
        -- PHASE 3: THE IGNITION (2.60s) — supernova
        ------------------------------------------------------------
        Phase=3
        ClearCaption()

        -- double-pump flash
        task.spawn(function()
            PlayTween(Flash,{BackgroundTransparency=0.62},0.05)
            PlayTween(Flash,{BackgroundTransparency=0.05},0.06)
            PlayTween(Flash,{BackgroundTransparency=1},0.45)
        end)

        -- the whole veil bucks once
        task.spawn(function()
            for k=1,3 do
                local dx=5
                if k%2==0 then
                    dx=-5
                end
                PlayTween(Veil,{Position=UDim2.new(-0.06,dx,-0.06,dx)},0.03)
            end
            PlayTween(Veil,{Position=UDim2.new(-0.06,0,-0.06,0)},0.05)
        end)

        -- four staggered shockwave rings
        local diag=math.sqrt(Veil.AbsoluteSize.X^2+Veil.AbsoluteSize.Y^2)
        ShockRing(diag*0.70,0.50,3,CoreWhite,0.06)
        ShockRing(diag*0.92,0.65,2.5,AccentSoft,0.08)
        ShockRing(diag*1.10,0.80,2,Gold,0.10)
        ShockRing(diag*1.28,0.95,1.5,AccentSoft,0.12)

        -- a radial burst of light lances
        task.delay(0.05,function()
            for i=1,16 do
                BurstRay(i*(360/16)+math.random(-6,6),math.random(150,320),math.random(42,60)/100)
            end
        end)

        -- the core detonates and burns off
        Tween(CoreScale,{Scale=1.65},0.14,Enum.EasingStyle.Quart)
        task.delay(0.16,function()
            Tween(Halo,{BackgroundTransparency=1},0.35)
            Tween(Glow,{BackgroundTransparency=1},0.32)
            Tween(Mid,{BackgroundTransparency=1},0.28)
            Tween(Inner,{BackgroundTransparency=1},0.24)
        end)
        task.delay(0.55,function()
            if CoreRoot.Parent then
                CoreRoot.Visible=false
            end
        end)

        -- the charge rays burn off with it
        for _,ray in ipairs(RayFrames) do
            Tween(ray,{BackgroundTransparency=1},0.3)
        end
        task.delay(0.35,function()
            if RaysHolder.Parent then
                RaysHolder.Visible=false
            end
        end)

        task.wait(0.15)

        ------------------------------------------------------------
        -- PHASE 4: THE VOYAGE (2.75s) — hyperspace
        ------------------------------------------------------------
        WarpTarget=1
        Tween(DestStar,{BackgroundTransparency=0.2},0.8)
        task.delay(0.65,function()
            SayCaption("one last jump past the stars.")
        end)

        task.wait(1.85)

        -- ease out of the jump
        WarpTarget=0
        Tween(DestStar,{BackgroundTransparency=1},0.6)
        task.wait(0.30)

        ------------------------------------------------------------
        -- PHASE 5: THE FAREWELL (4.90s) — the gold bow in a calm
        -- of stars
        ------------------------------------------------------------
        Phase=4
        ShootingStar(0.86,0.32,0.50,0.44,0.20,0.85)
        task.delay(0.10,function()
            Tween(TopLine,{TextTransparency=0.12},0.5)
        end)
        task.delay(0.35,function()
            Tween(ThanksLine,{TextTransparency=0.05},0.55)
        end)
        task.delay(0.55,function()
            Tween(BubbaLine,{TextTransparency=0},0.6)
            Tween(Underline,{Size=UDim2.fromOffset(230,3)},0.5,Enum.EasingStyle.Quint)
            Tween(DiamondL,{BackgroundTransparency=0.2},0.4)
            Tween(DiamondR,{BackgroundTransparency=0.2},0.4)
        end)
        task.delay(1.00,function()
            Tween(Footer,{TextTransparency=0.45},0.5)
        end)
        ShootingStar(0.16,0.60,0.38,0.69,1.10,0.70)

        task.wait(2.60)

        -- one last word before the dark
        SayCaption("bubba out.")
        task.wait(0.80)

        ------------------------------------------------------------
        -- PHASE 6: THE RELEASE — dissolve the memory
        ------------------------------------------------------------
        Tween(World,{GroupTransparency=1},0.95)
        Tween(Veil,{BackgroundTransparency=1},0.98)
        task.wait(1.02)
    end)
    if not Ok then
        warn("[BUBBA OUTRO ERROR]:",Err)
        if Main and Main.Parent then Main.Visible=false end
    end

    ScreenGui:Destroy()
end

UnloadPanel=Create("Frame",{
    Name="UnloadPanel",
    AnchorPoint=Vector2.new(0,1),
    Position=UDim2.new(0,20,1,-8),
    Size=UDim2.new(1,-40,0,70),
    BackgroundColor3=CurrentTheme.PanelLight,
    BorderSizePixel=0,
    ZIndex=3
},Pages.SETTINGS)
Round(UnloadPanel,8)

UnloadPanelStroke=Stroke(UnloadPanel,CurrentTheme.Accent,0.55)

UnloadTitle=Create("TextLabel",{
    Position=UDim2.fromOffset(14,10),
    Size=UDim2.new(1,-170,0,20),
    BackgroundTransparency=1,
    Text="Unload Bubba",
    TextColor3=CurrentTheme.Text,
    TextSize=12,
    Font=Enum.Font.GothamSemibold,
    TextXAlignment=Enum.TextXAlignment.Left,
    ZIndex=4
},UnloadPanel)

UnloadDescription=Create("TextLabel",{
    Position=UDim2.fromOffset(14,32),
    Size=UDim2.new(1,-170,0,20),
    BackgroundTransparency=1,
    Text="Close the ui",
    TextColor3=CurrentTheme.Muted,
    TextSize=9,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left,
    ZIndex=4
},UnloadPanel)

UnloadButton=Create("TextButton",{
    AnchorPoint=Vector2.new(1,0.5),
    Position=UDim2.new(1,-12,0.5,0),
    Size=UDim2.fromOffset(125,36),
    BackgroundColor3=ButtonColor(),
    BorderSizePixel=0,
    Text="UNLOAD",
    TextColor3=CurrentTheme.Text,
    TextSize=10,
    Font=Enum.Font.GothamBold,
    AutoButtonColor=false,
    ZIndex=4
},UnloadPanel)
Round(UnloadButton,6)

UnloadButtonStroke=Stroke(UnloadButton,CurrentTheme.Accent,0.65)

UnloadButton.MouseEnter:Connect(function()
    if not unloading then
        Tween(UnloadButton,{BackgroundColor3=ButtonHoverColor()},0.15)
    end
end)

UnloadButton.MouseLeave:Connect(function()
    if not unloading then
        Tween(UnloadButton,{BackgroundColor3=ButtonColor()},0.15)
    end
end)

UnloadButton.MouseButton1Click:Connect(UnloadBubba)

-- BOOT GUARD: the home tab is the newest system in the hub. If anything
-- inside it fails on an exotic executor, the rest of the UI still boots.
local HomeBuildOk,HomeBuildError=pcall(function()

--========================================================
-- HOME TAB | THE COMMAND CENTER
-- welcome hero with live avatar + session identity
-- quick actions pulled from every tab (real sync both ways)
-- live session intel + news feed + quick navigation
--========================================================

local HomePage=Pages.HOME

local HomeThemeObjects={}
local HomeSwitches={}

local HomeSessionSeconds=0
local HomeFpsFrames=0
local HomeFpsElapsed=0
local HomeFpsCurrent=0

local function RegisterHomeObject(object)
    table.insert(HomeThemeObjects,object)
    return object
end

------------------------------------------------------------
-- PAGE HEADER
------------------------------------------------------------

local HomeTitle=RegisterHomeObject(Create("TextLabel",{
    Name="HomeTitle",
    Position=UDim2.fromOffset(20,12),
    Size=UDim2.new(1,-40,0,25),
    BackgroundTransparency=1,
    Text="Dashboard",
    TextColor3=CurrentTheme.Text,
    TextSize=18,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},HomePage))

local HomeSubtitle=RegisterHomeObject(Create("TextLabel",{
    Name="HomeSubtitle",
    Position=UDim2.fromOffset(21,37),
    Size=UDim2.new(1,-42,0,18),
    BackgroundTransparency=1,
    Text="Your command center — live status, quick actions, and the latest from Bubba Scripts.",
    TextColor3=CurrentTheme.Muted,
    TextSize=10,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},HomePage))
HomeSubtitle:SetAttribute("MutedText",true)

local HomeStatusPill=Create("TextLabel",{
    Name="HomeStatusPill",
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-20,0,16),
    Size=UDim2.fromOffset(160,16),
    BackgroundTransparency=1,
    Text="●  SYSTEMS ONLINE",
    TextColor3=UIAccent,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Right
},HomePage)

local HomeScroll=Create("ScrollingFrame",{
    Name="HomeScroll",
    Position=UDim2.fromOffset(20,65),
    Size=UDim2.new(1,-40,1,-78),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ScrollBarThickness=3,
    ScrollBarImageColor3=UIAccent,
    ScrollingDirection=Enum.ScrollingDirection.Y,
    CanvasSize=UDim2.new(0,0,0,0),
    AutomaticCanvasSize=Enum.AutomaticSize.Y
},HomePage)
HomeScroll.ScrollBarImageTransparency=0.15

Create("UIListLayout",{
    SortOrder=Enum.SortOrder.LayoutOrder,
    Padding=UDim.new(0,10)
},HomeScroll)

local function CreateHomeSection(height,order)
    local section=RegisterHomeObject(Create("Frame",{
        Name="HomeSection",
        Size=UDim2.new(1,0,0,height),
        BackgroundColor3=CurrentTheme.PanelLight,
        BorderSizePixel=0,
        LayoutOrder=order
    },HomeScroll))
    Round(section,8)
    RegisterHomeObject(Stroke(section,CurrentTheme.Accent,0.72,1))
    return section
end

------------------------------------------------------------
-- SECTION 1 | WELCOME HERO
------------------------------------------------------------

local HeroSection=CreateHomeSection(128,1)

local HomeAvatar=RegisterHomeObject(Create("ImageLabel",{
    Name="HomeAvatar",
    Position=UDim2.fromOffset(14,15),
    Size=UDim2.fromOffset(68,68),
    BackgroundColor3=CurrentTheme.Panel,
    BorderSizePixel=0,
    Image="",
    ScaleType=Enum.ScaleType.Crop
},HeroSection))
Round(HomeAvatar,100)
local HomeAvatarRing=Stroke(HomeAvatar,UIAccent,0.35,2)

local HomeMonogram=RegisterHomeObject(Create("TextLabel",{
    Name="HomeMonogram",
    Size=UDim2.fromScale(1,1),
    BackgroundTransparency=1,
    Text=string.upper(string.sub(Player.DisplayName,1,1)),
    TextColor3=CurrentTheme.Accent,
    TextSize=26,
    Font=Enum.Font.GothamBold
},HomeAvatar))

local HomeWelcome=RegisterHomeObject(Create("TextLabel",{
    Name="HomeWelcome",
    Position=UDim2.fromOffset(96,16),
    Size=UDim2.new(1,-320,0,22),
    BackgroundTransparency=1,
    Text="Welcome back, "..Player.DisplayName,
    TextColor3=CurrentTheme.Text,
    TextSize=15,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd
},HeroSection))

------------------------------------------------------------
-- OWNER TAG | rainbow badge riding beside the welcome line
-- (owner-only; positioned after the measured name width so it
-- sits tight against the text on every display name)
------------------------------------------------------------
if IsOwner then
    local ownerWelcomeWidth=#HomeWelcome.Text*7.6
    if ownerWelcomeWidth>264 then ownerWelcomeWidth=264 end

    local OwnerTag=Create("Frame",{
        Name="OwnerTag",
        Position=UDim2.fromOffset(96+math.floor(ownerWelcomeWidth)+12,15),
        Size=UDim2.fromOffset(68,22),
        BackgroundColor3=Color3.fromRGB(24,22,30),
        BorderSizePixel=0,
        ZIndex=3
    },HeroSection)
    Round(OwnerTag,11)
    Stroke(OwnerTag,OwnerGold,0.18,1)

    local OwnerTagWash=Create("UIGradient",{
        Color=OwnerRainbow(),
        Rotation=20,
        Transparency=NumberSequence.new(0.38)
    },OwnerTag)

    Create("TextLabel",{
        Name="OwnerTagText",
        Size=UDim2.fromScale(1,1),
        BackgroundTransparency=1,
        Text="OWNER",
        TextColor3=Color3.fromRGB(255,255,255),
        TextSize=9,
        Font=Enum.Font.GothamBold,
        ZIndex=4
    },OwnerTag)

    table.insert(OwnerRainbowGradients,OwnerTagWash)
end

local HomeGreeting=RegisterHomeObject(Create("TextLabel",{
    Name="HomeGreeting",
    Position=UDim2.fromOffset(96,38),
    Size=UDim2.new(1,-320,0,16),
    BackgroundTransparency=1,
    Text="Warming up the session...",
    TextColor3=CurrentTheme.Muted,
    TextSize=9,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},HeroSection))
HomeGreeting:SetAttribute("MutedText",true)

local function CreateHomeChip(text,width,x,y)
    local chip=RegisterHomeObject(Create("TextLabel",{
        Name="HomeChip",
        Position=UDim2.fromOffset(x,y or 60),
        Size=UDim2.fromOffset(width,18),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0,
        Text=text,
        TextColor3=CurrentTheme.Muted,
        TextSize=8,
        Font=Enum.Font.GothamSemibold
    },HeroSection))
    Round(chip,9)
    RegisterHomeObject(Stroke(chip,CurrentTheme.Accent,0.75,1))
    chip:SetAttribute("MutedText",true)
    return chip
end

CreateHomeChip("ACCOUNT "..tostring(Player.AccountAge).." DAYS",118,96)
CreateHomeChip("@"..Player.Name,132,222)

local membershipName="FREE ACCOUNT"
pcall(function()
    if Player.MembershipType~=Enum.MembershipType.None then
        membershipName=tostring(Player.MembershipType):gsub("Enum.MembershipType.","")
    end
end)
CreateHomeChip(membershipName,104,362)

-- game auto-detection chip: shows which experience was detected under
-- your avatar. Known games fill instantly; everything else fills the
-- moment the marketplace lookup lands
local HomeGameChip=CreateHomeChip("GAME: "..string.upper(DetectedGame.Name or "DETECTING..."),190,96,84)
HomeGameChip.TextXAlignment=Enum.TextXAlignment.Left
HomeGameChip.TextTruncate=Enum.TextTruncate.AtEnd
OnGameResolved(function(name)
    if HomeGameChip and HomeGameChip.Parent then
        HomeGameChip.Text="GAME: "..string.upper(name)
    end
end)

local HomeEngineTag=RegisterHomeObject(Create("TextLabel",{
    Name="HomeEngineTag",
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-16,0,12),
    Size=UDim2.fromOffset(120,14),
    BackgroundTransparency=1,
    Text="BUBBA ENGINE",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Right
},HeroSection))
HomeEngineTag:SetAttribute("MutedText",true)

local HomeEngineVersion=RegisterHomeObject(Create("TextLabel",{
    Name="HomeEngineVersion",
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-16,0,26),
    Size=UDim2.fromOffset(120,24),
    BackgroundTransparency=1,
    Text="v2.4",
    TextColor3=CurrentTheme.Accent,
    TextSize=20,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Right
},HeroSection))

local HomeStatusGroup=RegisterHomeObject(Create("Frame",{
    Name="HomeStatusGroup",
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-16,0,62),
    Size=UDim2.fromOffset(160,16),
    BackgroundTransparency=1
},HeroSection))

local HomePulseDot=Create("Frame",{
    Name="HomePulseDot",
    Position=UDim2.fromOffset(0,5),
    Size=UDim2.fromOffset(6,6),
    BackgroundColor3=UIAccent,
    BorderSizePixel=0
},HomeStatusGroup)
Round(HomePulseDot,100)

local HomeSystemsLabel=RegisterHomeObject(Create("TextLabel",{
    Name="HomeSystemsLabel",
    Position=UDim2.fromOffset(14,0),
    Size=UDim2.new(1,-14,1,0),
    BackgroundTransparency=1,
    Text="SYSTEMS OPERATIONAL",
    TextColor3=CurrentTheme.Accent,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},HomeStatusGroup))

local HomeSessionLabel=RegisterHomeObject(Create("TextLabel",{
    Name="HomeSessionLabel",
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-16,0,84),
    Size=UDim2.fromOffset(160,14),
    BackgroundTransparency=1,
    Text="SESSION 00:00",
    TextColor3=CurrentTheme.Muted,
    TextSize=9,
    Font=Enum.Font.GothamSemibold,
    TextXAlignment=Enum.TextXAlignment.Right
},HeroSection))
HomeSessionLabel:SetAttribute("MutedText",true)

------------------------------------------------------------
-- SECTION 2 | QUICK ACTIONS (pulled from the other tabs)
------------------------------------------------------------

local QuickSection=CreateHomeSection(250,2)

RegisterHomeObject(Create("TextLabel",{
    Name="QuickTitle",
    Position=UDim2.fromOffset(13,9),
    Size=UDim2.new(1,-26,0,19),
    BackgroundTransparency=1,
    Text="QUICK ACTIONS",
    TextColor3=CurrentTheme.Text,
    TextSize=11,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},QuickSection))

local QuickSub=RegisterHomeObject(Create("TextLabel",{
    Name="QuickSub",
    Position=UDim2.fromOffset(13,28),
    Size=UDim2.new(1,-26,0,16),
    BackgroundTransparency=1,
    Text="Flip your favorite modules without leaving home.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},QuickSection))
QuickSub:SetAttribute("MutedText",true)

local QuickGrid=RegisterHomeObject(Create("Frame",{
    Name="QuickGrid",
    Position=UDim2.fromOffset(12,50),
    Size=UDim2.new(1,-24,0,192),
    BackgroundTransparency=1
},QuickSection))

Create("UIGridLayout",{
    CellSize=UDim2.new(1/3,-8,0,42),
    CellPadding=UDim2.fromOffset(8,8),
    SortOrder=Enum.SortOrder.LayoutOrder
},QuickGrid)

local QuickActions={
    {
        Icon="🛡️",Name="ANTI-AFK",Desc="Beats the 20 min idle kick",
        Get=function() return AntiAfkEnabled end,
        Set=function(v) SetAntiAfk(v) end
    },
    {
        Icon="👁️",Name="PLAYER ESP",Desc="Chams, boxes, names, tracers",
        Get=function() return ESPSettings.Master end,
        Set=function(v) ESPMasterToggle.Set(v) end
    },
    {
        Icon="🚪",Name="NOCLIP",Desc="Walk straight through walls",
        Get=function() return CharacterSettings.Noclip end,
        Set=function(v) NoclipToggle.Set(v) end
    },
    {
        Icon="⬆️",Name="INFINITE JUMP",Desc="Jump as many times as you want",
        Get=function() return CharacterSettings.InfiniteJump end,
        Set=function(v) InfiniteJumpToggle.Set(v) end
    },
    {
        Icon="☀️",Name="FULLBRIGHT",Desc="Light up the entire map",
        Get=function() return ESPSettings.Fullbright end,
        Set=function(v) ESPFullbrightToggle.Set(v) end
    },
    {
        Icon="🎯",Name="CROSSHAIR",Desc="Precision center screen overlay",
        Get=function() return ESPSettings.Crosshair end,
        Set=function(v) ESPCrosshairToggle.Set(v) end
    },
    {
        Icon="⚡",Name="FPS BOOST",Desc="Strip effects for more FPS",
        Get=function() return FreeOn~=nil and FreeOn.FpsBoost or false end,
        Set=function(v) if FreeTglFps then FreeTglFps.Set(v) end end
    },
    {
        Icon="🌀",Name="SPIN BOT",Desc="Spin your character",
        Get=function() return FreeOn~=nil and FreeOn.SpinBot or false end,
        Set=function(v) if FreeTglSpin then FreeTglSpin.Set(v) end end
    },
    {
        Icon="🌈",Name="RAINBOW NAME",Desc="Rainbow username everywhere",
        Get=function() return FreeOn~=nil and FreeOn.RainbowName or false end,
        Set=function(v) if FreeTglRainbow then FreeTglRainbow.Set(v) end end
    },
    {
        Icon="📊",Name="MINI HUD",Desc="FPS + ping overlay",
        Get=function() return FreeOn~=nil and FreeOn.MiniHud or false end,
        Set=function(v) if FreeTglHud then FreeTglHud.Set(v) end end
    }
}

for index,action in ipairs(QuickActions) do
    local card=RegisterHomeObject(Create("Frame",{
        Name="HomeQuickCard",
        BackgroundColor3=CurrentTheme.Background,
        BorderSizePixel=0,
        LayoutOrder=index
    },QuickGrid))
    Round(card,7)
    RegisterHomeObject(Stroke(card,CurrentTheme.Accent,0.78,1))

    RegisterHomeObject(Create("TextLabel",{
        Name="QuickIcon",
        Position=UDim2.fromOffset(8,0),
        Size=UDim2.fromOffset(22,42),
        BackgroundTransparency=1,
        Text=action.Icon,
        TextColor3=CurrentTheme.Text,
        TextSize=14,
        Font=Enum.Font.Gotham
    },card))

    RegisterHomeObject(Create("TextLabel",{
        Name="QuickName",
        Position=UDim2.fromOffset(34,7),
        Size=UDim2.new(1,-80,0,13),
        BackgroundTransparency=1,
        Text=action.Name,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd
    },card))

    local quickDesc=RegisterHomeObject(Create("TextLabel",{
        Name="QuickDesc",
        Position=UDim2.fromOffset(34,23),
        Size=UDim2.new(1,-80,0,12),
        BackgroundTransparency=1,
        Text=action.Desc,
        TextColor3=CurrentTheme.Muted,
        TextSize=8,
        Font=Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd
    },card))
    quickDesc:SetAttribute("MutedText",true)

    local pill=RegisterHomeObject(Create("TextButton",{
        Name="HomeSwitch",
        AnchorPoint=Vector2.new(1,0.5),
        Position=UDim2.new(1,-7,0.5,0),
        Size=UDim2.fromOffset(36,18),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0,
        Text="",
        AutoButtonColor=false,
        ZIndex=6
    },card))
    Round(pill,9)
    pill:SetAttribute("HomeToggle",true)
    pill:SetAttribute("HomeToggleOn",false)

    local knob=RegisterHomeObject(Create("Frame",{
        Name="HomeKnob",
        Position=UDim2.fromOffset(3,3),
        Size=UDim2.fromOffset(12,12),
        BackgroundColor3=CurrentTheme.Muted,
        BorderSizePixel=0,
        ZIndex=7
    },pill))
    Round(knob,6)

    local function SetSwitchVisual(state)
        pill:SetAttribute("HomeToggleOn",state)
        Tween(pill,{
            BackgroundColor3=state and UIAccent:Lerp(Color3.new(0,0,0),0.45) or CurrentTheme.Panel
        },0.15)
        Tween(knob,{
            Position=state and UDim2.fromOffset(21,3) or UDim2.fromOffset(3,3),
            BackgroundColor3=state and UIAccent or CurrentTheme.Muted
        },0.18,Enum.EasingStyle.Back)
    end

    local function Flip()
        if unloading then return end
        local newState=not action.Get()
        action.Set(newState)
        SetSwitchVisual(newState)
    end

    pill.MouseButton1Click:Connect(Flip)

    local hit=Create("TextButton",{
        Name="CardHit",
        Size=UDim2.fromScale(1,1),
        BackgroundTransparency=1,
        Text="",
        AutoButtonColor=false,
        ZIndex=5
    },card)

    hit.MouseButton1Click:Connect(Flip)

    hit.MouseEnter:Connect(function()
        if not unloading then
            Tween(card,{BackgroundColor3=CurrentTheme.PanelLight},0.12)
        end
    end)

    hit.MouseLeave:Connect(function()
        if not unloading then
            Tween(card,{BackgroundColor3=CurrentTheme.Background},0.16)
        end
    end)

    table.insert(HomeSwitches,{
        Pill=pill,
        SetVisual=SetSwitchVisual,
        Get=action.Get
    })
end

local function RefreshHomeSwitches()
    for _,switch in ipairs(HomeSwitches) do
        if switch.Pill and switch.Pill.Parent then
            switch.SetVisual(switch.Get())
        end
    end
end

------------------------------------------------------------
-- SECTION 3 | SESSION INTEL + WHAT'S NEW
------------------------------------------------------------

local SplitSection=CreateHomeSection(210,3)

local IntelPanel=RegisterHomeObject(Create("Frame",{
    Name="HomeSubPanel",
    Position=UDim2.fromOffset(12,10),
    Size=UDim2.new(0.56,-18,1,-20),
    BackgroundColor3=CurrentTheme.Background,
    BorderSizePixel=0
},SplitSection))
Round(IntelPanel,7)
RegisterHomeObject(Stroke(IntelPanel,CurrentTheme.Accent,0.8,1))

RegisterHomeObject(Create("TextLabel",{
    Name="IntelTitle",
    Position=UDim2.fromOffset(12,8),
    Size=UDim2.new(1,-24,0,13),
    BackgroundTransparency=1,
    Text="SESSION INTEL",
    TextColor3=CurrentTheme.Text,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},IntelPanel))

local IntelGrid=Create("Frame",{
    Name="IntelGrid",
    Position=UDim2.fromOffset(9,26),
    Size=UDim2.new(1,-18,0,164),
    BackgroundTransparency=1
},IntelPanel)

Create("UIGridLayout",{
    CellSize=UDim2.new(0.5,-5,0,48),
    CellPadding=UDim2.fromOffset(10,10),
    SortOrder=Enum.SortOrder.LayoutOrder
},IntelGrid)

local HomeStatValues={}

local function CreateHomeStat(key,labelText,order)
    local cell=RegisterHomeObject(Create("Frame",{
        Name="HomeStatCell",
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0,
        LayoutOrder=order
    },IntelGrid))
    Round(cell,6)
    RegisterHomeObject(Stroke(cell,CurrentTheme.Accent,0.82,1))

    local statLabel=RegisterHomeObject(Create("TextLabel",{
        Name="HomeStatLabel",
        Position=UDim2.fromOffset(9,8),
        Size=UDim2.new(1,-18,0,11),
        BackgroundTransparency=1,
        Text=labelText,
        TextColor3=CurrentTheme.Muted,
        TextSize=8,
        Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Left
    },cell))
    statLabel:SetAttribute("MutedText",true)

    local value=Create("TextLabel",{
        Name="HomeStatValue",
        Position=UDim2.fromOffset(9,24),
        Size=UDim2.new(1,-18,0,17),
        BackgroundTransparency=1,
        Text="--",
        TextColor3=CurrentTheme.Text,
        TextSize=12,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd
    },cell)

    HomeStatValues[key]=value
    return value
end

CreateHomeStat("FPS","FPS",1)
CreateHomeStat("Ping","PING",2)
CreateHomeStat("Players","PLAYERS",3)
CreateHomeStat("Uptime","UPTIME",4)
CreateHomeStat("Executor","EXECUTOR",5)
CreateHomeStat("Device","DEVICE",6)

local NewsPanel=RegisterHomeObject(Create("Frame",{
    Name="HomeSubPanel",
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-12,0,10),
    Size=UDim2.new(0.44,-24,1,-20),
    BackgroundColor3=CurrentTheme.Background,
    BorderSizePixel=0
},SplitSection))
Round(NewsPanel,7)
RegisterHomeObject(Stroke(NewsPanel,CurrentTheme.Accent,0.8,1))

RegisterHomeObject(Create("TextLabel",{
    Name="NewsTitle",
    Position=UDim2.fromOffset(12,8),
    Size=UDim2.new(1,-24,0,13),
    BackgroundTransparency=1,
    Text="WHAT'S NEW",
    TextColor3=CurrentTheme.Text,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},NewsPanel))

local HomeNewsEntries={
    {Tag="NEW",AccentTag=true,Text="Cinematic boot intro with CRT power-on"},
    {Tag="UI",AccentTag=false,Text="The Bubba Curtain Call unload sequence"},
    {Tag="CORE",AccentTag=false,Text="Bubba Engine v2.4 session handshake"},
    {Tag="VISUAL",AccentTag=false,Text="24 interface themes with live preview"},
    {Tag="UTILITY",AccentTag=false,Text="Anti-AFK guard for idle kick protection"}
}

for index,entry in ipairs(HomeNewsEntries) do
    local row=RegisterHomeObject(Create("Frame",{
        Name="HomeNewsRow",
        Position=UDim2.fromOffset(10,28+(index-1)*29),
        Size=UDim2.new(1,-20,0,25),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0
    },NewsPanel))
    Round(row,5)

    local tag=RegisterHomeObject(Create("TextLabel",{
        Name="HomeNewsTag",
        Position=UDim2.fromOffset(5,5),
        Size=UDim2.fromOffset(46,15),
        BackgroundColor3=entry.AccentTag and UIAccent:Lerp(Color3.new(0,0,0),0.55) or CurrentTheme.Background,
        BorderSizePixel=0,
        Text=entry.Tag,
        TextColor3=entry.AccentTag and CurrentTheme.Text or CurrentTheme.Muted,
        TextSize=7,
        Font=Enum.Font.GothamBold
    },row))
    Round(tag,7)
    tag:SetAttribute("TagAccent",entry.AccentTag)

    local newsLabel=RegisterHomeObject(Create("TextLabel",{
        Name="HomeNewsText",
        Position=UDim2.fromOffset(58,0),
        Size=UDim2.new(1,-64,1,0),
        BackgroundTransparency=1,
        Text=entry.Text,
        TextColor3=CurrentTheme.Text,
        TextSize=8,
        Font=Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd
    },row))
end

local HomeNewsFooter=RegisterHomeObject(Create("TextLabel",{
    Name="HomeNewsFooter",
    Position=UDim2.fromOffset(12,176),
    Size=UDim2.new(1,-24,0,12),
    BackgroundTransparency=1,
    Text="BUBBA SCRIPTS  •  MORE DROPPING SOON",
    TextColor3=CurrentTheme.Muted,
    TextSize=7,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},NewsPanel))
HomeNewsFooter:SetAttribute("MutedText",true)

------------------------------------------------------------
-- SECTION 4 | THEME STRIP + QUICK NAVIGATION
------------------------------------------------------------

local NavSection=CreateHomeSection(56,4)

local HomeThemeTag=RegisterHomeObject(Create("TextLabel",{
    Name="HomeThemeTag",
    Position=UDim2.fromOffset(13,9),
    Size=UDim2.fromOffset(120,12),
    BackgroundTransparency=1,
    Text="ACTIVE THEME",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},NavSection))
HomeThemeTag:SetAttribute("MutedText",true)

local HomeThemeName=RegisterHomeObject(Create("TextLabel",{
    Name="HomeThemeName",
    Position=UDim2.fromOffset(13,22),
    Size=UDim2.fromOffset(150,20),
    BackgroundTransparency=1,
    Text=CurrentTheme.Name,
    TextColor3=CurrentTheme.Text,
    TextSize=12,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},NavSection))

local HomeSwatchBackground=RegisterHomeObject(Create("Frame",{
    Name="HomeSwatchBackground",
    Position=UDim2.fromOffset(172,24),
    Size=UDim2.fromOffset(14,14),
    BackgroundColor3=CurrentTheme.Background,
    BorderSizePixel=0
},NavSection))
Round(HomeSwatchBackground,4)
RegisterHomeObject(Stroke(HomeSwatchBackground,CurrentTheme.Muted,0.6,1))

local HomeSwatchPanel=RegisterHomeObject(Create("Frame",{
    Name="HomeSwatchPanel",
    Position=UDim2.fromOffset(191,24),
    Size=UDim2.fromOffset(14,14),
    BackgroundColor3=CurrentTheme.PanelLight,
    BorderSizePixel=0
},NavSection))
Round(HomeSwatchPanel,4)
RegisterHomeObject(Stroke(HomeSwatchPanel,CurrentTheme.Muted,0.6,1))

local HomeSwatchAccent=RegisterHomeObject(Create("Frame",{
    Name="HomeSwatchAccent",
    Position=UDim2.fromOffset(210,24),
    Size=UDim2.fromOffset(14,14),
    BackgroundColor3=CurrentTheme.Accent,
    BorderSizePixel=0
},NavSection))
Round(HomeSwatchAccent,4)
RegisterHomeObject(Stroke(HomeSwatchAccent,CurrentTheme.Muted,0.6,1))

local HomeSwatchText=RegisterHomeObject(Create("Frame",{
    Name="HomeSwatchText",
    Position=UDim2.fromOffset(229,24),
    Size=UDim2.fromOffset(14,14),
    BackgroundColor3=CurrentTheme.Text,
    BorderSizePixel=0
},NavSection))
Round(HomeSwatchText,4)
RegisterHomeObject(Stroke(HomeSwatchText,CurrentTheme.Muted,0.6,1))

local HomeNavTargets={"VISUALS","CONFIGS","SETTINGS","INFO"}

for index,label in ipairs(HomeNavTargets) do
    local button=RegisterHomeObject(Create("TextButton",{
        Name="HomeNavButton",
        AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-12-(#HomeNavTargets-index)*84,0,12),
        Size=UDim2.fromOffset(78,32),
        BackgroundColor3=ButtonColor(),
        BorderSizePixel=0,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        AutoButtonColor=false
    },NavSection))
    Round(button,6)
    RegisterHomeObject(Stroke(button,CurrentTheme.Accent,0.7,1))

    button.MouseEnter:Connect(function()
        if not unloading then
            Tween(button,{BackgroundColor3=ButtonHoverColor()},0.12)
        end
    end)

    button.MouseLeave:Connect(function()
        if not unloading then
            Tween(button,{BackgroundColor3=ButtonColor()},0.16)
        end
    end)

    button.MouseButton1Click:Connect(function()
        if not unloading then
            SelectTab(label)
        end
    end)
end

------------------------------------------------------------
-- SECTION 5 | OWNER CONTROLS (adenrobers only)
-- ON  = the rainbow OWNER tab sits in the tab bar
-- OFF = the tab vanishes; this switch stays right here so it
--       can always be flipped back on
------------------------------------------------------------
local OwnerTabEnabled=true
local OwnerSwitchPill,OwnerSwitchKnob

local function SetOwnerSwitchVisual(state)
    if OwnerSwitchPill and OwnerSwitchPill.Parent then
        OwnerSwitchPill:SetAttribute("HomeToggleOn",state)
        Tween(OwnerSwitchPill,{
            BackgroundColor3=state and UIAccent:Lerp(Color3.new(0,0,0),0.45) or CurrentTheme.Panel
        },0.15)
    end
    if OwnerSwitchKnob and OwnerSwitchKnob.Parent then
        Tween(OwnerSwitchKnob,{
            Position=state and UDim2.fromOffset(21,3) or UDim2.fromOffset(3,3),
            BackgroundColor3=state and Color3.fromRGB(255,255,255) or Color3.fromRGB(120,120,130)
        },0.18,Enum.EasingStyle.Back)
    end
end

if IsOwner then
    local OwnerSection=CreateHomeSection(88,5)

    RegisterHomeObject(Create("TextLabel",{
        Name="OwnerSectionTitle",
        Position=UDim2.fromOffset(13,9),
        Size=UDim2.new(1,-26,0,19),
        BackgroundTransparency=1,
        Text="OWNER CONTROLS",
        TextColor3=CurrentTheme.Text,
        TextSize=11,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left
    },OwnerSection))

    local ownerSectionSub=RegisterHomeObject(Create("TextLabel",{
        Name="OwnerSectionSub",
        Position=UDim2.fromOffset(13,28),
        Size=UDim2.new(1,-26,0,16),
        BackgroundTransparency=1,
        Text="Your tab, your rules — flip it whenever you want.",
        TextColor3=CurrentTheme.Muted,
        TextSize=8,
        Font=Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left
    },OwnerSection))
    ownerSectionSub:SetAttribute("MutedText",true)

    local OwnerTabRow=RegisterHomeObject(Create("Frame",{
        Name="HomeQuickCard",
        Position=UDim2.fromOffset(12,50),
        Size=UDim2.new(1,-24,0,30),
        BackgroundColor3=CurrentTheme.Background,
        BorderSizePixel=0
    },OwnerSection))
    Round(OwnerTabRow,7)
    RegisterHomeObject(Stroke(OwnerTabRow,CurrentTheme.Accent,0.78,1))

    RegisterHomeObject(Create("TextLabel",{
        Name="OwnerTabRowCrown",
        Position=UDim2.fromOffset(8,0),
        Size=UDim2.fromOffset(18,30),
        BackgroundTransparency=1,
        Text="👑",
        TextColor3=CurrentTheme.Text,
        TextSize=11,
        Font=Enum.Font.Gotham
    },OwnerTabRow))

    RegisterHomeObject(Create("TextLabel",{
        Name="OwnerTabRowName",
        Position=UDim2.fromOffset(30,5),
        Size=UDim2.new(1,-110,0,12),
        BackgroundTransparency=1,
        Text="OWNER TAB",
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left
    },OwnerTabRow))

    local ownerTabRowDesc=RegisterHomeObject(Create("TextLabel",{
        Name="OwnerTabRowDesc",
        Position=UDim2.fromOffset(30,18),
        Size=UDim2.new(1,-110,0,10),
        BackgroundTransparency=1,
        Text="Show the rainbow OWNER tab in the tab bar.",
        TextColor3=CurrentTheme.Muted,
        TextSize=8,
        Font=Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd
    },OwnerTabRow))
    ownerTabRowDesc:SetAttribute("MutedText",true)

    OwnerSwitchPill=RegisterHomeObject(Create("TextButton",{
        Name="OwnerTabSwitch",
        AnchorPoint=Vector2.new(1,0.5),
        Position=UDim2.new(1,-7,0.5,0),
        Size=UDim2.fromOffset(36,18),
        BackgroundColor3=UIAccent:Lerp(Color3.new(0,0,0),0.45),
        BorderSizePixel=0,
        Text="",
        AutoButtonColor=false,
        ZIndex=6
    },OwnerTabRow))
    Round(OwnerSwitchPill,9)
    OwnerSwitchPill:SetAttribute("HomeToggle",true)
    OwnerSwitchPill:SetAttribute("HomeToggleOn",true)

    OwnerSwitchKnob=Create("Frame",{
        Name="OwnerKnob",
        Position=UDim2.fromOffset(21,3),
        Size=UDim2.fromOffset(12,12),
        BackgroundColor3=Color3.fromRGB(255,255,255),
        BorderSizePixel=0,
        ZIndex=7
    },OwnerSwitchPill)
    Round(OwnerSwitchKnob,6)

    Create("UIGradient",{
        Color=OwnerRainbow(),
        Rotation=45
    },OwnerSwitchKnob)

    OwnerSwitchPill.MouseButton1Click:Connect(function()
        if unloading then return end
        OwnerTabEnabled=not OwnerTabEnabled
        SetOwnerSwitchVisual(OwnerTabEnabled)

        local ownerButton=Tabs.OWNER
        if ownerButton then
            ownerButton.Visible=OwnerTabEnabled
            if not OwnerTabEnabled and SelectedTab=="OWNER" then
                SelectTab("HOME")
            end
        end
    end)
end

------------------------------------------------------------
-- LIVE DATA
------------------------------------------------------------

local function GetHomeGreeting()
    local hour
    local success,result=pcall(function()
        return tonumber(DateTime.now():FormatLocalTime("H","en-us"))
    end)
    if success and result then hour=result else hour=12 end

    if hour>=5 and hour<12 then
        return "Good morning"
    elseif hour>=12 and hour<17 then
        return "Good afternoon"
    elseif hour>=17 and hour<22 then
        return "Good evening"
    end
    return "Late night session"
end

local function GetHomePing()
    local success,value=pcall(function()
        local stats=game:GetService("Stats")
        local pingValue=stats.Network.ServerStatsItem["Ping Data"]:GetValue()
        return math.floor(pingValue+0.5)
    end)
    if success and value and value>0 then
        return value
    end
    return nil
end

local function FpsColor(fps)
    if fps>=50 then
        return Color3.fromRGB(95,205,125)
    elseif fps>=30 then
        return Color3.fromRGB(235,190,75)
    end
    return Color3.fromRGB(235,95,115)
end

local function PingColor(ping)
    if ping<=60 then
        return Color3.fromRGB(95,205,125)
    elseif ping<=120 then
        return Color3.fromRGB(235,190,75)
    end
    return Color3.fromRGB(235,95,115)
end

local function FormatHomeUptime(seconds)
    local hours=math.floor(seconds/3600)
    local minutes=math.floor((seconds%3600)/60)
    local remaining=seconds%60
    if hours>0 then
        return string.format("%d:%02d:%02d",hours,minutes,remaining)
    end
    return string.format("%02d:%02d",minutes,remaining)
end

local HomeFpsConnection
HomeFpsConnection=RunService.RenderStepped:Connect(function(deltaTime)
    if not ScreenGui.Parent then
        HomeFpsConnection:Disconnect()
        return
    end
    HomeFpsFrames+=1
    HomeFpsElapsed+=deltaTime
    if HomeFpsElapsed>=1 then
        HomeFpsCurrent=math.floor(HomeFpsFrames/HomeFpsElapsed+0.5)
        HomeFpsFrames=0
        HomeFpsElapsed=0
    end
end)

task.spawn(function()
    while ScreenGui.Parent do
        if not unloading and HomePage.Parent then
            HomeSessionSeconds+=1

            HomeGreeting.Text=GetHomeGreeting().." — all modules armed and standing by."

            local fpsValue=HomeStatValues.FPS
            if fpsValue and fpsValue.Parent then
                if HomeFpsCurrent>0 then
                    fpsValue.Text=tostring(HomeFpsCurrent).." FPS"
                    fpsValue.TextColor3=FpsColor(HomeFpsCurrent)
                else
                    fpsValue.Text="..."
                    fpsValue.TextColor3=CurrentTheme.Text
                end
            end

            local pingValue=HomeStatValues.Ping
            if pingValue and pingValue.Parent then
                local ping=GetHomePing()
                if ping then
                    pingValue.Text=tostring(ping).." ms"
                    pingValue.TextColor3=PingColor(ping)
                else
                    pingValue.Text="—"
                    pingValue.TextColor3=CurrentTheme.Muted
                end
            end

            local playersValue=HomeStatValues.Players
            if playersValue and playersValue.Parent then
                playersValue.Text=tostring(#Players:GetPlayers()).." IN GAME"
                playersValue.TextColor3=CurrentTheme.Text
            end

            local uptimeValue=HomeStatValues.Uptime
            if uptimeValue and uptimeValue.Parent then
                uptimeValue.Text=FormatHomeUptime(HomeSessionSeconds)
                uptimeValue.TextColor3=CurrentTheme.Text
            end

            local executorValue=HomeStatValues.Executor
            if executorValue and executorValue.Parent then
                executorValue.Text=DetectExecutor()
                executorValue.TextColor3=CurrentTheme.Text
            end

            local deviceValue=HomeStatValues.Device
            if deviceValue and deviceValue.Parent then
                deviceValue.Text=GetDeviceType()
                deviceValue.TextColor3=CurrentTheme.Text
            end

            HomeSessionLabel.Text="SESSION "..FormatHomeUptime(HomeSessionSeconds)
            HomeStatusPill.TextColor3=UIAccent
        end
        task.wait(1)
    end
end)

task.spawn(function()
    while ScreenGui.Parent do
        if not unloading then
            if HomePulseDot and HomePulseDot.Parent then
                HomePulseDot.BackgroundColor3=UIAccent
                Tween(HomePulseDot,{BackgroundTransparency=0.55},0.8)
                Tween(HomeAvatarRing,{Transparency=0.15},0.8)
                task.wait(0.8)
                if not ScreenGui.Parent then break end
                Tween(HomePulseDot,{BackgroundTransparency=0},0.8)
                Tween(HomeAvatarRing,{Transparency=0.35},0.8)
            end
        end
        task.wait(0.8)
    end
end)

task.spawn(function()
    local success,content=pcall(function()
        return Players:GetUserThumbnailAsync(Player.UserId,Enum.ThumbnailType.HeadShot,Enum.ThumbnailSize.Size48x48)
    end)
    if success and content and content~="" and HomeAvatar and HomeAvatar.Parent then
        HomeAvatar.Image=content
        if HomeMonogram and HomeMonogram.Parent then
            HomeMonogram.Visible=false
        end
    end
end)

HomePage:GetPropertyChangedSignal("Visible"):Connect(function()
    if HomePage.Visible and not unloading then
        RefreshHomeSwitches()
    end
end)

------------------------------------------------------------
-- HOME THEME SYNC (chained onto the master theme pipeline)
------------------------------------------------------------

local function UpdateHomeTheme(theme)
    if HomeScroll and HomeScroll.Parent then
        HomeScroll.ScrollBarImageColor3=theme.Accent
    end

    if HomeTitle then HomeTitle.TextColor3=theme.Text end
    if HomeSubtitle then HomeSubtitle.TextColor3=theme.Muted end
    if HomeGreeting then HomeGreeting.TextColor3=theme.Muted end
    if HomeStatusPill then HomeStatusPill.TextColor3=theme.Accent end

    if HomeAvatar then HomeAvatar.BackgroundColor3=theme.Panel end
    if HomeAvatarRing then HomeAvatarRing.Color=theme.Accent end
    if HomeMonogram then HomeMonogram.TextColor3=theme.Accent end

    if HomeEngineVersion then HomeEngineVersion.TextColor3=theme.Accent end
    if HomeSystemsLabel then HomeSystemsLabel.TextColor3=theme.Accent end
    if HomePulseDot then HomePulseDot.BackgroundColor3=theme.Accent end
    if HomeSessionLabel then HomeSessionLabel.TextColor3=theme.Muted end

    if HomeThemeName then
        HomeThemeName.Text=theme.Name
        HomeThemeName.TextColor3=theme.Text
    end

    if HomeSwatchBackground then HomeSwatchBackground.BackgroundColor3=theme.Background end
    if HomeSwatchPanel then HomeSwatchPanel.BackgroundColor3=theme.PanelLight end
    if HomeSwatchAccent then HomeSwatchAccent.BackgroundColor3=theme.Accent end
    if HomeSwatchText then HomeSwatchText.BackgroundColor3=theme.Text end

    for _,object in ipairs(HomeThemeObjects) do
        if object and object.Parent then
            if object:IsA("Frame") then
                if object.Name=="HomeSection" then
                    object.BackgroundColor3=theme.PanelLight
                elseif object.Name=="HomeSubPanel" then
                    object.BackgroundColor3=theme.Background
                elseif object.Name=="HomeQuickCard" then
                    object.BackgroundColor3=theme.Background
                elseif object.Name=="HomeStatCell" or object.Name=="HomeNewsRow" then
                    object.BackgroundColor3=theme.Panel
                elseif object.Name=="HomeChip" then
                    object.BackgroundColor3=theme.Panel
                elseif object.Name=="HomeKnob" then
                    local on=object.Parent and object.Parent:GetAttribute("HomeToggleOn")
                    object.BackgroundColor3=on and theme.Accent or theme.Muted
                end
            elseif object:IsA("ImageLabel") then
                if object.Name=="HomeAvatar" then
                    object.BackgroundColor3=theme.Panel
                end
            elseif object:IsA("TextLabel") then
                if object.Name=="HomeNewsTag" then
                    object.BackgroundColor3=object:GetAttribute("TagAccent") and theme.Accent:Lerp(Color3.new(0,0,0),0.55) or theme.Background
                    object.TextColor3=object:GetAttribute("TagAccent") and theme.Text or theme.Muted
                else
                    object.TextColor3=object:GetAttribute("MutedText") and theme.Muted or theme.Text
                end
            elseif object:IsA("TextButton") then
                if object:GetAttribute("HomeToggle") then
                    local on=object:GetAttribute("HomeToggleOn")
                    object.BackgroundColor3=on and theme.Accent:Lerp(Color3.new(0,0,0),0.45) or theme.Panel
                elseif object.Name=="HomeNavButton" then
                    object.BackgroundColor3=ButtonColor()
                    object.TextColor3=theme.Text
                end
            elseif object:IsA("UIStroke") then
                object.Color=theme.Accent
            end
        end
    end
end

local BaseApplyThemeHome=ApplyTheme
ApplyTheme=function(theme)
    BaseApplyThemeHome(theme)
    UpdateHomeTheme(theme)
end

-- paint the quick switches with their real starting states
RefreshHomeSwitches()

SelectTab("HOME")

end)

if not HomeBuildOk then
    warn("[BUBBA HOME TAB ERROR]:",HomeBuildError)
end

--========================================================
-- OWNER TAB | THE OWNER CONSOLE (adenrobers only)
-- A rainbow command deck reserved for the script owner:
-- identity banner, live server roster, session intel and
-- power actions. Nothing here is built for anyone else.
--========================================================
local OwnerPageBuildOk,OwnerPageBuildError=pcall(function()
if not IsOwner then return end

local OwnerPage=Pages.OWNER

local OwnerThemeObjects={}
local function RegisterOwnerObject(object)
    table.insert(OwnerThemeObjects,object)
    return object
end

local OwnerIdentity=tostring(Player.DisplayName or Player.Name or "adenrobers")

------------------------------------------------------------
-- PAGE HEADER
------------------------------------------------------------

local OwnerTitle=RegisterOwnerObject(Create("TextLabel",{
    Name="OwnerTitle",
    Position=UDim2.fromOffset(20,12),
    Size=UDim2.new(1,-220,0,25),
    BackgroundTransparency=1,
    Text="Owner Console",
    TextColor3=CurrentTheme.Text,
    TextSize=18,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},OwnerPage))

local OwnerSubtitle=RegisterOwnerObject(Create("TextLabel",{
    Name="OwnerSubtitle",
    Position=UDim2.fromOffset(21,37),
    Size=UDim2.new(1,-230,0,18),
    BackgroundTransparency=1,
    Text="Command deck reserved for adenrobers — script owner.",
    TextColor3=CurrentTheme.Muted,
    TextSize=10,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},OwnerPage))
OwnerSubtitle:SetAttribute("MutedText",true)

local OwnerStatusPill=RegisterOwnerObject(Create("TextLabel",{
    Name="OwnerStatusPill",
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-20,0,16),
    Size=UDim2.fromOffset(180,16),
    BackgroundTransparency=1,
    Text="●  OWNER VERIFIED",
    TextColor3=OwnerGold,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Right
},OwnerPage))

local OwnerScroll=Create("ScrollingFrame",{
    Name="OwnerScroll",
    Position=UDim2.fromOffset(20,65),
    Size=UDim2.new(1,-40,1,-78),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ScrollBarThickness=3,
    ScrollBarImageColor3=UIAccent,
    ScrollingDirection=Enum.ScrollingDirection.Y,
    CanvasSize=UDim2.new(0,0,0,0),
    AutomaticCanvasSize=Enum.AutomaticSize.Y
},OwnerPage)
OwnerScroll.ScrollBarImageTransparency=0.15

Create("UIListLayout",{
    SortOrder=Enum.SortOrder.LayoutOrder,
    Padding=UDim.new(0,10)
},OwnerScroll)

local function CreateOwnerSection(height,order)
    local section=RegisterOwnerObject(Create("Frame",{
        Name="OwnerCard",
        Size=UDim2.new(1,0,0,height),
        BackgroundColor3=CurrentTheme.PanelLight,
        BorderSizePixel=0,
        LayoutOrder=order
    },OwnerScroll))
    Round(section,8)
    RegisterOwnerObject(Stroke(section,CurrentTheme.Accent,0.72,1))
    return section
end

------------------------------------------------------------
-- SECTION 1 | IDENTITY BANNER (rainbow)
------------------------------------------------------------

local OwnerBanner=CreateOwnerSection(96,1)
Stroke(OwnerBanner,OwnerGold,0.35,1)

local OwnerBannerWash=Create("UIGradient",{
    Color=OwnerRainbow(),
    Rotation=15,
    Transparency=NumberSequence.new(0.62)
},OwnerBanner)
table.insert(OwnerRainbowGradients,OwnerBannerWash)

local OwnerMonogram=Create("Frame",{
    Name="OwnerMonogram",
    Position=UDim2.fromOffset(18,18),
    Size=UDim2.fromOffset(60,60),
    BackgroundColor3=Color3.fromRGB(24,22,30),
    BorderSizePixel=0
},OwnerBanner)
Round(OwnerMonogram,100)
Stroke(OwnerMonogram,OwnerGold,0.2,1)

Create("UIGradient",{
    Color=OwnerRainbow(),
    Rotation=45,
    Transparency=NumberSequence.new(0.35)
},OwnerMonogram)

Create("TextLabel",{
    Name="OwnerMonogramLetter",
    Size=UDim2.fromScale(1,1),
    BackgroundTransparency=1,
    Text=string.upper(string.sub(OwnerIdentity,1,1)),
    TextColor3=Color3.fromRGB(255,255,255),
    TextSize=26,
    Font=Enum.Font.GothamBold
},OwnerMonogram)

RegisterOwnerObject(Create("TextLabel",{
    Name="OwnerBannerName",
    Position=UDim2.fromOffset(94,16),
    Size=UDim2.new(1,-130,0,24),
    BackgroundTransparency=1,
    Text=string.upper(OwnerIdentity),
    TextColor3=CurrentTheme.Text,
    TextSize=16,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd
},OwnerBanner))

local OwnerBannerRole=RegisterOwnerObject(Create("TextLabel",{
    Name="OwnerBannerRole",
    Position=UDim2.fromOffset(94,44),
    Size=UDim2.new(1,-130,0,14),
    BackgroundTransparency=1,
    Text="SCRIPT OWNER  ·  FULL COMMAND AUTHORITY",
    TextColor3=CurrentTheme.Muted,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},OwnerBanner))
OwnerBannerRole:SetAttribute("MutedText",true)

local OwnerBannerChip=RegisterOwnerObject(Create("TextLabel",{
    Name="OwnerBannerChip",
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-14,0,62),
    Size=UDim2.fromOffset(96,18),
    BackgroundColor3=CurrentTheme.Background,
    BorderSizePixel=0,
    Text="VERIFIED OWNER",
    TextColor3=OwnerGold,
    TextSize=8,
    Font=Enum.Font.GothamBold
},OwnerBanner))
Round(OwnerBannerChip,9)
RegisterOwnerObject(Stroke(OwnerBannerChip,OwnerGold,0.45,1))

------------------------------------------------------------
-- SECTION 2 | LIVE SERVER ROSTER
------------------------------------------------------------

local OwnerServerSection=CreateOwnerSection(206,2)

RegisterOwnerObject(Create("TextLabel",{
    Name="OwnerServerTitle",
    Position=UDim2.fromOffset(13,9),
    Size=UDim2.new(1,-160,0,19),
    BackgroundTransparency=1,
    Text="LIVE SERVER",
    TextColor3=CurrentTheme.Text,
    TextSize=11,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},OwnerServerSection))

local OwnerCountLabel=RegisterOwnerObject(Create("TextLabel",{
    Name="OwnerCountLabel",
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-13,0,9),
    Size=UDim2.fromOffset(140,19),
    BackgroundTransparency=1,
    Text="... ONLINE",
    TextColor3=CurrentTheme.Text,
    TextSize=11,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Right
},OwnerServerSection))

local ownerServerSub=RegisterOwnerObject(Create("TextLabel",{
    Name="OwnerServerSub",
    Position=UDim2.fromOffset(13,28),
    Size=UDim2.new(1,-26,0,16),
    BackgroundTransparency=1,
    Text="Everyone sharing this server with you right now.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},OwnerServerSection))
ownerServerSub:SetAttribute("MutedText",true)

local OwnerRosterList=RegisterOwnerObject(Create("Frame",{
    Name="OwnerRosterList",
    Position=UDim2.fromOffset(12,48),
    Size=UDim2.new(1,-24,0,124),
    BackgroundTransparency=1
},OwnerServerSection))

local OwnerSessionStrip=RegisterOwnerObject(Create("TextLabel",{
    Name="OwnerSessionStrip",
    Position=UDim2.fromOffset(13,182),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="SESSION 00:00   ·   JOINS 0   ·   LEAVES 0",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},OwnerServerSection))
OwnerSessionStrip:SetAttribute("MutedText",true)

local OwnerRosterRows={}
local OwnerJoins=0
local OwnerLeaves=0

local function RebuildOwnerRoster()
    if not OwnerRosterList or not OwnerRosterList.Parent then return end

    for _,row in ipairs(OwnerRosterRows) do
        if row and row.Parent then row:Destroy() end
    end
    OwnerRosterRows={}

    local players=Players:GetPlayers()
    local maxRows=6

    for index,p in ipairs(players) do
        if index>maxRows then break end
        local isLocal=(p==Player)

        local row=RegisterOwnerObject(Create("Frame",{
            Name="OwnerRosterRow",
            Position=UDim2.fromOffset(0,(index-1)*20),
            Size=UDim2.new(1,0,0,18),
            BackgroundColor3=isLocal and CurrentTheme.Background or CurrentTheme.Panel,
            BackgroundTransparency=isLocal and 0 or 0.35,
            BorderSizePixel=0
        },OwnerRosterList))
        Round(row,5)
        table.insert(OwnerRosterRows,row)

        local dot=Create("Frame",{
            Name="OwnerRosterDot",
            Position=UDim2.fromOffset(6,6),
            Size=UDim2.fromOffset(6,6),
            BackgroundColor3=isLocal and OwnerGold or UIAccent,
            BorderSizePixel=0
        },row)
        Round(dot,100)

        RegisterOwnerObject(Create("TextLabel",{
            Name="OwnerRosterName",
            Position=UDim2.fromOffset(20,0),
            Size=UDim2.new(0.55,-20,1,0),
            BackgroundTransparency=1,
            Text="@"..tostring(p.Name or "?"),
            TextColor3=isLocal and CurrentTheme.Text or CurrentTheme.Text,
            TextSize=9,
            Font=Enum.Font.GothamBold,
            TextXAlignment=Enum.TextXAlignment.Left,
            TextTruncate=Enum.TextTruncate.AtEnd
        },row))

        RegisterOwnerObject(Create("TextLabel",{
            Name="OwnerRosterDisplay",
            AnchorPoint=Vector2.new(1,0),
            Position=UDim2.new(1,-8,0,0),
            Size=UDim2.new(0.42,-12,1,0),
            BackgroundTransparency=1,
            Text=tostring(p.DisplayName or p.Name or "?"),
            TextColor3=CurrentTheme.Muted,
            TextSize=8,
            Font=Enum.Font.Gotham,
            TextXAlignment=Enum.TextXAlignment.Right,
            TextTruncate=Enum.TextTruncate.AtEnd
        },row))
    end

    local overflow=#players-maxRows
    if overflow>0 then
        local more=RegisterOwnerObject(Create("TextLabel",{
            Name="OwnerRosterMore",
            Position=UDim2.fromOffset(0,maxRows*20),
            Size=UDim2.new(1,0,0,14),
            BackgroundTransparency=1,
            Text="…and "..overflow.." more in this server",
            TextColor3=CurrentTheme.Muted,
            TextSize=8,
            Font=Enum.Font.Gotham,
            TextXAlignment=Enum.TextXAlignment.Left
        },OwnerRosterList))
        more:SetAttribute("MutedText",true)
        table.insert(OwnerRosterRows,more)
    end

    if OwnerCountLabel and OwnerCountLabel.Parent then
        OwnerCountLabel.Text=tostring(#players).." ONLINE"
    end
end

RebuildOwnerRoster()

Players.PlayerAdded:Connect(function()
    if unloading or not ScreenGui.Parent then return end
    OwnerJoins+=1
    RebuildOwnerRoster()
end)

Players.PlayerRemoving:Connect(function()
    if unloading or not ScreenGui.Parent then return end
    OwnerLeaves+=1
    RebuildOwnerRoster()
    -- fire a second pass for executors that drop the player object
    -- a beat after the event, so the roster never shows a ghost
    task.delay(0.25,function()
        if not unloading and ScreenGui.Parent then
            RebuildOwnerRoster()
        end
    end)
end)

------------------------------------------------------------
-- SECTION 3 | FUN DECK — FLING SYSTEM + TROLL ZONE
-- (adenrobers only)
-- Owner-only chaos console. Every effect runs through real
-- physics and real movement on your OWN character, so all of
-- it replicates: the entire server sees the flings, the
-- tornado spin, the orbit, the head-sit, the follow and the
-- chat spam. Nothing here is a local-only illusion.
------------------------------------------------------------

local FunOk,FunErr=pcall(function()

-- chaos state ------------------------------------------------
local ChaosTarget=nil
local ChaosPower=2
local ChaosPowerValues={9000,32000,75000,150000}
local ChaosYeetValues={120,200,300,460}
local ChaosAuraRadius=22
local FlingBusy=false
local FlingAuraOn=false
local TornadoOn=false
local ChatSpamOn=false
local TornadoSpin=nil
local ChaosMotionConnected=false
local ChaosOrbitAngle=0
local WreckSpin=nil
local MeteorOn=false
local MeteorBusy=false
local GlitchOn=false
local ZoomiesOn=false
local MoonOn=false
local RaveOn=false
local SavedWalkSpeed=nil
local SavedJump=nil
local SavedGravity=nil

local FunSwitches={}
local FunToggleRows={}
local FunButtons={}
local FunPickerPills={}
local FunPowerButtons={}
local FunStatusLabels={}
local FunStatusText="pick a target and cause some chaos."
local FunStatusKind="muted"

local OrbitToggle,SitToggle,FollowToggle,WreckToggle,MeteorToggle,GlitchToggle,ZoomiesToggle,MoonToggle,RaveToggle,SpamToggle
local FunChatBox
local FunTargetCard
local FunTargetKicker
local FunTargetClear
local FunPicker

-- chaos helpers ----------------------------------------------
local function GetChaosRoot(plr)
    if not plr then return nil end
    local character=plr.Character
    if not character then return nil end
    local root=character:FindFirstChild("HumanoidRootPart")
    if root then return root end
    return character.PrimaryPart
end

local function ApplyFunStatus()
    for _,label in ipairs(FunStatusLabels) do
        if label and label.Parent then
            label.Text=FunStatusText
            if FunStatusKind=="good" then
                label.TextColor3=Color3.fromRGB(95,205,125)
            elseif FunStatusKind=="bad" then
                label.TextColor3=Color3.fromRGB(235,95,115)
            elseif FunStatusKind=="hot" then
                label.TextColor3=OwnerGold
            else
                label.TextColor3=CurrentTheme.Muted
            end
        end
    end
end

local function SetFunStatus(text,kind)
    FunStatusText=tostring(text or "")
    FunStatusKind=kind or "muted"
    ApplyFunStatus()
end

------------------------------------------------------------
-- THE FLING ENGINE (v2 — rerouted)
-- The battle-tested route: your character becomes a client-
-- owned spinning top pinned INSIDE the target for a LONG
-- sustained window. Three fixes over the old broken engine:
-- 1. the humanoid is dropped into the Physics state +
--    PlatformStand first, so it stops fighting the spin
--    (the old engine's humanoid dampened the whole fling)
-- 2. the pin holds ~1.5s instead of 0.3s — every physics
--    step resolves the overlap and shoves them skyward
-- 3. the pin sits right inside their root (0.3 studs up)
--    instead of hovering above their head
-- Your client owns your assembly, so the contact impulse
-- replicates and they launch on every screen in the server.
-- Then you snap back home and stand up instantly.
------------------------------------------------------------
local function FlingPlayer(target)
    if FlingBusy or unloading or not ScreenGui.Parent then return false end
    if not target or target==Player or not target.Parent then return false end

    local myCharacter=Player.Character
    local myRoot=GetChaosRoot(Player)
    local myHumanoid=myCharacter and myCharacter:FindFirstChildOfClass("Humanoid")
    if not myRoot or not myHumanoid or myHumanoid.Health<=0 then return false end

    local theirCharacter=target.Character
    local theirRoot=GetChaosRoot(target)
    if not theirRoot or theirRoot.Anchored then return false end
    local theirHumanoid=theirCharacter and theirCharacter:FindFirstChildOfClass("Humanoid")
    if theirHumanoid and theirHumanoid.Health<=0 then return false end

    FlingBusy=true
    task.spawn(function()
        local ok=pcall(function()
            local homeCFrame=myRoot.CFrame

            -- let go of your body so nothing resists the spin
            myHumanoid.PlatformStand=true
            myHumanoid:ChangeState(Enum.HumanoidStateType.Physics)
            myRoot.AssemblyLinearVelocity=Vector3.new(0,0,0)
            myRoot.AssemblyAngularVelocity=Vector3.new(0,0,0)

            local spin=Instance.new("BodyAngularVelocity")
            spin.AngularVelocity=Vector3.new(0,ChaosPowerValues[ChaosPower] or 32000,0)
            spin.MaxTorque=Vector3.new(9e9,9e9,9e9)
            spin.Parent=myRoot

            -- LONG sustained pin: stay inside the target so every
            -- physics frame resolves the collision and launches them
            local holdUntil=os.clock()+1.5
            while os.clock()<holdUntil do
                if unloading or not ScreenGui.Parent or not myRoot.Parent then break end
                local liveRoot=GetChaosRoot(target)
                if not liveRoot then break end
                local liveHum=target.Character and target.Character:FindFirstChildOfClass("Humanoid")
                if liveHum and liveHum.Health<=0 then break end
                myRoot.CFrame=liveRoot.CFrame*CFrame.new(0,0.3,0)
                task.wait()
            end

            if spin and spin.Parent then spin:Destroy() end
            if myRoot and myRoot.Parent then
                myRoot.AssemblyLinearVelocity=Vector3.new(0,0,0)
                myRoot.AssemblyAngularVelocity=Vector3.new(0,0,0)
                myRoot.CFrame=homeCFrame
            end
            if myHumanoid and myHumanoid.Parent then
                myHumanoid.PlatformStand=false
                myHumanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
            end
        end)
        if not ok then
            warn("[BUBBA FLING]: fling hiccup — recovered safely")
        end
        FlingBusy=false
    end)
    return true
end

local function YeetSelf()
    if unloading or not ScreenGui.Parent then return end
    local myRoot=GetChaosRoot(Player)
    if not myRoot then return end
    pcall(function()
        local spin=Instance.new("BodyAngularVelocity")
        spin.AngularVelocity=Vector3.new(0,ChaosPowerValues[ChaosPower] or 32000,0)
        spin.MaxTorque=Vector3.new(9e9,9e9,9e9)
        spin.Parent=myRoot

        local boost=Instance.new("BodyVelocity")
        boost.Velocity=Vector3.new(0,ChaosYeetValues[ChaosPower] or 200,0)
        boost.MaxForce=Vector3.new(0,9e9,0)
        boost.P=1250
        boost.Parent=myRoot

        task.delay(0.55,function()
            if spin and spin.Parent then spin:Destroy() end
            if boost and boost.Parent then boost:Destroy() end
        end)
    end)
end

local function FlingEveryone()
    task.spawn(function()
        local count=0
        for _,p in ipairs(Players:GetPlayers()) do
            if p~=Player and p.Parent then
                count=count+1
            end
        end
        if count==0 then
            SetFunStatus("nobody else is in this server.","bad")
            return
        end
        for _,p in ipairs(Players:GetPlayers()) do
            if unloading or not ScreenGui.Parent then break end
            if p~=Player and p.Parent then
                FlingPlayer(p)
                local waitStart=os.clock()
                while FlingBusy and os.clock()-waitStart<3 do
                    task.wait()
                end
                task.wait(0.15)
            end
        end
    end)
end

------------------------------------------------------------
-- TORNADO MODE
-- A persistent mega-spin on your own character. Anyone who
-- touches you eats the angular velocity and gets flung.
------------------------------------------------------------
local function ApplyTornadoSpin()
    if TornadoSpin and TornadoSpin.Parent then
        TornadoSpin:Destroy()
    end
    TornadoSpin=nil
    if not TornadoOn then return end
    local myRoot=GetChaosRoot(Player)
    if not myRoot then return end
    local spin=Instance.new("BodyAngularVelocity")
    spin.AngularVelocity=Vector3.new(0,(ChaosPowerValues[ChaosPower] or 32000)*0.35,0)
    spin.MaxTorque=Vector3.new(9e9,9e9,9e9)
    spin.Parent=myRoot
    TornadoSpin=spin
end

------------------------------------------------------------
-- MOTION PRANKS (orbit / sit on head / follow)
-- One shared Heartbeat loop drives all three modes. Your own
-- character is CFramed every frame, which replicates, so the
-- victim and the whole server see you doing it.
------------------------------------------------------------
local function EnsureChaosMotion()
    if ChaosMotionConnected then return end
    ChaosMotionConnected=true
    local connection
    connection=RunService.Heartbeat:Connect(function(deltaTime)
        if unloading or not ScreenGui.Parent then
            connection:Disconnect()
            ChaosMotionConnected=false
            return
        end
        if FlingBusy then return end

        if GlitchOn or MeteorBusy then return end

        local orbitOn=OrbitToggle and OrbitToggle.Get()
        local sitOn=SitToggle and SitToggle.Get()
        local followOn=FollowToggle and FollowToggle.Get()
        local wreckOn=WreckToggle and WreckToggle.Get()
        if not (orbitOn or sitOn or followOn or wreckOn) then
            connection:Disconnect()
            ChaosMotionConnected=false
            return
        end

        local target=ChaosTarget
        if not target or not target.Parent then return end
        local theirCharacter=target.Character
        local theirRoot=GetChaosRoot(target)
        if not theirRoot then return end

        local myCharacter=Player.Character
        local myRoot=GetChaosRoot(Player)
        if not myRoot then return end
        local myHumanoid=myCharacter and myCharacter:FindFirstChildOfClass("Humanoid")

        if orbitOn then
            ChaosOrbitAngle=(ChaosOrbitAngle+deltaTime*4.5)%(math.pi*2)
            myRoot.CFrame=CFrame.new(theirRoot.Position+Vector3.new(math.cos(ChaosOrbitAngle)*5.5,1.6,math.sin(ChaosOrbitAngle)*5.5))
        elseif wreckOn then
            -- wrecking ball: tight + fast orbit while mega-spinning
            ChaosOrbitAngle=(ChaosOrbitAngle+deltaTime*22)%(math.pi*2)
            myRoot.CFrame=CFrame.new(theirRoot.Position+Vector3.new(math.cos(ChaosOrbitAngle)*2.4,1.2,math.sin(ChaosOrbitAngle)*2.4))
        elseif sitOn then
            local head=theirCharacter and theirCharacter:FindFirstChild("Head")
            local base=head and head.Position or (theirRoot.Position+Vector3.new(0,2.6,0))
            myRoot.CFrame=CFrame.new(base+Vector3.new(0,2.35,0))
            if myHumanoid then
                myHumanoid.Sit=true
            end
        else
            myRoot.CFrame=theirRoot.CFrame+Vector3.new(0,0.6,3)
        end

        myRoot.AssemblyLinearVelocity=Vector3.new(0,0,0)
    end)
end

------------------------------------------------------------
-- CHAT TROLLING
-- Real chat messages as YOU — new TextChatService pipeline
-- first, legacy chat remote as fallback. Everyone reads along.
------------------------------------------------------------
local ChaosChatLines={
    "the tornado has entered the chat",
    "free flights today, courtesy of bubba airlines",
    "warning: gravity is now optional",
    "you cant catch me, im the gingerbread man",
    "this is your captain speaking: we are going UP",
    "certified fling zone. proceed with caution",
    "get flung, stay humble",
    "bubba was here. check the sky.",
    "physics called. it quit.",
    "if you can read this, you havent been flung yet"
}

local function SendChaosChat(message)
    if not message or message=="" then return false end
    message=string.sub(message,1,180)

    local sent=false
    pcall(function()
        local chatService=game:GetService("TextChatService")
        if chatService.ChatVersion==Enum.ChatVersion.TextChatService then
            local channels=chatService:FindFirstChild("TextChannels")
            local general=channels and channels:FindFirstChild("RBXGeneral")
            if general then
                general:SendAsync(message)
                sent=true
            end
        end
    end)

    if not sent then
        pcall(function()
            local legacyEvents=game:GetService("ReplicatedStorage"):FindFirstChild("DefaultChatSystemChatEvents")
            if legacyEvents and legacyEvents:FindFirstChild("SayMessageRequest") then
                legacyEvents.SayMessageRequest:FireServer(message,"All")
                sent=true
            end
        end)
    end

    return sent==true
end

local function StartFlingAuraLoop()
    task.spawn(function()
        while FlingAuraOn and ScreenGui.Parent and not unloading do
            local myRoot=GetChaosRoot(Player)
            if myRoot then
                local nearestTarget=nil
                local nearestDistance=math.huge
                for _,p in ipairs(Players:GetPlayers()) do
                    if p~=Player and p.Parent then
                        local theirRoot=GetChaosRoot(p)
                        if theirRoot then
                            local distance=(theirRoot.Position-myRoot.Position).Magnitude
                            if distance<=ChaosAuraRadius and distance<nearestDistance then
                                nearestTarget=p
                                nearestDistance=distance
                            end
                        end
                    end
                end
                if nearestTarget then
                    FlingPlayer(nearestTarget)
                end
            end
            task.wait(0.3)
        end
    end)
end

local function StartChatSpamLoop()
    task.spawn(function()
        local lineIndex=1
        while ChatSpamOn and ScreenGui.Parent and not unloading do
            local message=""
            if FunChatBox and FunChatBox.Parent then
                message=tostring(FunChatBox.Text or "")
            end
            if message=="" then
                message=ChaosChatLines[lineIndex]
                lineIndex=lineIndex+1
                if lineIndex>#ChaosChatLines then
                    lineIndex=1
                end
            end

            local sent=SendChaosChat(message)
            if not sent then
                ChatSpamOn=false
                if SpamToggle then SpamToggle.Set(false) end
                SetFunStatus("chat is locked down in this game.","bad")
                return
            end

            local waited=0
            while ChatSpamOn and waited<3.5 and ScreenGui.Parent and not unloading do
                task.wait(0.25)
                waited=waited+0.25
            end
        end
    end)
end

------------------------------------------------------------
-- ZOOMIES: super speed + super jump on your own humanoid.
-- Movement is simulated on your client, so the whole server
-- watches you sprint and bounce like a rocket.
------------------------------------------------------------
local function ApplyZoomies()
    local myCharacter=Player.Character
    local myHumanoid=myCharacter and myCharacter:FindFirstChildOfClass("Humanoid")
    if not myHumanoid then return end
    if ZoomiesOn then
        if not SavedWalkSpeed then
            SavedWalkSpeed=myHumanoid.WalkSpeed
            if myHumanoid.UseJumpPower then
                SavedJump=myHumanoid.JumpPower
            else
                SavedJump=myHumanoid.JumpHeight
            end
        end
        myHumanoid.WalkSpeed=120
        if myHumanoid.UseJumpPower then
            myHumanoid.JumpPower=180
        else
            myHumanoid.JumpHeight=40
        end
    else
        if SavedWalkSpeed then
            myHumanoid.WalkSpeed=SavedWalkSpeed
        end
        if SavedJump then
            if myHumanoid.UseJumpPower then
                myHumanoid.JumpPower=SavedJump
            else
                myHumanoid.JumpHeight=SavedJump
            end
        end
        SavedWalkSpeed=nil
        SavedJump=nil
    end
end

------------------------------------------------------------
-- MOON GRAVITY: floaty falls for your own character. Your
-- client owns your assembly, so everyone sees you drift.
------------------------------------------------------------
local function ApplyMoonGravity()
    if MoonOn then
        if not SavedGravity then
            SavedGravity=workspace.Gravity
        end
        workspace.Gravity=42
    else
        if SavedGravity then
            workspace.Gravity=SavedGravity
        end
        SavedGravity=nil
    end
end

------------------------------------------------------------
-- GLITCH OUT: your character violently teleports in place
-- like a corrupted asset. Pure CFrame, fully replicated.
------------------------------------------------------------
local function StartGlitchLoop()
    task.spawn(function()
        while GlitchOn and ScreenGui.Parent and not unloading do
            local myRoot=GetChaosRoot(Player)
            if myRoot then
                local jx=math.random(-150,150)/100
                local jy=math.random(-60,120)/100
                local jz=math.random(-150,150)/100
                myRoot.CFrame=myRoot.CFrame+Vector3.new(jx,jy,jz)
                if math.random(1,4)==1 then
                    myRoot.CFrame=myRoot.CFrame*CFrame.Angles(0,math.rad(math.random(-160,160)),0)
                end
            end
            task.wait(0.07)
        end
    end)
end

------------------------------------------------------------
-- METEOR MODE: leap above your target and body-slam into
-- them over and over. Every impact is a real contact fling.
------------------------------------------------------------
local function StartMeteorLoop()
    task.spawn(function()
        while MeteorOn and ScreenGui.Parent and not unloading do
            local myRoot=GetChaosRoot(Player)
            local theirRoot=ChaosTarget and GetChaosRoot(ChaosTarget)
            if myRoot and theirRoot and not FlingBusy then
                MeteorBusy=true
                pcall(function()
                    -- climb above them, then slam down
                    myRoot.AssemblyLinearVelocity=Vector3.new(0,0,0)
                    myRoot.CFrame=theirRoot.CFrame+Vector3.new(0,28,0)
                    local slam=Instance.new("BodyVelocity")
                    slam.MaxForce=Vector3.new(9e9,9e9,9e9)
                    slam.P=1250
                    slam.Parent=myRoot
                    local diveStart=os.clock()
                    while os.clock()-diveStart<0.7 do
                        if unloading or not ScreenGui.Parent or not myRoot.Parent then break end
                        local liveRoot=ChaosTarget and GetChaosRoot(ChaosTarget)
                        if not liveRoot then break end
                        local direction=(liveRoot.Position-myRoot.Position)
                        if direction.Magnitude>0.5 then
                            slam.Velocity=direction.Unit*170
                        else
                            break
                        end
                        task.wait()
                    end
                    if slam and slam.Parent then slam:Destroy() end
                    if myRoot and myRoot.Parent then
                        myRoot.AssemblyLinearVelocity=Vector3.new(0,0,0)
                    end
                end)
                MeteorBusy=false
            end
            local pause=0
            while MeteorOn and pause<0.45 and ScreenGui.Parent and not unloading do
                task.wait(0.15)
                pause=pause+0.15
            end
        end
        MeteorBusy=false
    end)
end

------------------------------------------------------------
-- EMOTE RAVE: spam real /e emote commands through chat so
-- your character dances non-stop for the whole server.
------------------------------------------------------------
local ChaosEmoteCommands={"/e dance","/e dance2","/e dance3","/e breakdance"}
local function StartRaveLoop()
    task.spawn(function()
        local cmdIndex=1
        while RaveOn and ScreenGui.Parent and not unloading do
            local sent=SendChaosChat(ChaosEmoteCommands[cmdIndex])
            if not sent then
                RaveOn=false
                if RaveToggle then RaveToggle.Set(false) end
                SetFunStatus("chat is locked down — emote rave cancelled.","bad")
                return
            end
            cmdIndex=cmdIndex+1
            if cmdIndex>#ChaosEmoteCommands then
                cmdIndex=1
            end
            local waited=0
            while RaveOn and waited<2.4 and ScreenGui.Parent and not unloading do
                task.wait(0.2)
                waited=waited+0.2
            end
        end
    end)
end

------------------------------------------------------------
-- MASTER STOP
------------------------------------------------------------
local function StopAllChaos()
    FlingAuraOn=false
    TornadoOn=false
    ChatSpamOn=false
    MeteorOn=false
    GlitchOn=false
    RaveOn=false
    if OrbitToggle then OrbitToggle.Set(false) end
    if SitToggle then SitToggle.Set(false) end
    if FollowToggle then FollowToggle.Set(false) end
    if WreckToggle then WreckToggle.Set(false) end
    if MeteorToggle then MeteorToggle.Set(false) end
    if GlitchToggle then GlitchToggle.Set(false) end
    if ZoomiesToggle then ZoomiesToggle.Set(false) end
    if MoonToggle then MoonToggle.Set(false) end
    if RaveToggle then RaveToggle.Set(false) end
    if SpamToggle then SpamToggle.Set(false) end
    if WreckSpin and WreckSpin.Parent then
        WreckSpin:Destroy()
    end
    WreckSpin=nil
    ZoomiesOn=false
    MoonOn=false
    pcall(ApplyZoomies)
    pcall(ApplyMoonGravity)
    ApplyTornadoSpin()
end

------------------------------------------------------------
-- SECTION 3 CARD | FLING SYSTEM
------------------------------------------------------------
local FlingSection=CreateOwnerSection(378,3)

RegisterOwnerObject(Create("TextLabel",{
    Name="FunFlingTitle",
    Position=UDim2.fromOffset(13,9),
    Size=UDim2.new(1,-26,0,19),
    BackgroundTransparency=1,
    Text="FLING SYSTEM",
    TextColor3=CurrentTheme.Text,
    TextSize=11,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},FlingSection))

local funFlingSub=RegisterOwnerObject(Create("TextLabel",{
    Name="FunFlingSub",
    Position=UDim2.fromOffset(13,28),
    Size=UDim2.new(1,-26,0,16),
    BackgroundTransparency=1,
    Text="pick a target, choose a power, send them to the sky — the whole server sees it.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd
},FlingSection))
funFlingSub:SetAttribute("MutedText",true)

-- live target card
FunTargetCard=Create("Frame",{
    Name="FunTargetCard",
    Position=UDim2.fromOffset(12,50),
    Size=UDim2.new(1,-24,0,26),
    BackgroundColor3=CurrentTheme.Background,
    BorderSizePixel=0
},FlingSection)
Round(FunTargetCard,7)
RegisterOwnerObject(Stroke(FunTargetCard,CurrentTheme.Accent,0.78,1))

FunTargetKicker=Create("TextLabel",{
    Name="FunTargetKicker",
    Position=UDim2.fromOffset(8,0),
    Size=UDim2.fromOffset(46,26),
    BackgroundTransparency=1,
    Text="TARGET",
    TextColor3=OwnerGold,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},FunTargetCard)

local FunTargetLabel=RegisterOwnerObject(Create("TextLabel",{
    Name="FunTargetLabel",
    Position=UDim2.fromOffset(56,0),
    Size=UDim2.new(1,-160,0,26),
    BackgroundTransparency=1,
    Text="none — pick someone below",
    TextColor3=CurrentTheme.Text,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd
},FunTargetCard))

FunTargetClear=Create("TextButton",{
    Name="FunTargetClear",
    AnchorPoint=Vector2.new(1,0.5),
    Position=UDim2.new(1,-7,0.5,0),
    Size=UDim2.fromOffset(52,18),
    BackgroundColor3=ButtonColor(),
    BorderSizePixel=0,
    Text="CLEAR",
    TextColor3=CurrentTheme.Text,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    AutoButtonColor=false
},FunTargetCard)
Round(FunTargetClear,6)
RegisterOwnerObject(Stroke(FunTargetClear,CurrentTheme.Accent,0.65,1))

-- forward declaration: the picker visuals refresher is built
-- further down, but the clear button needs it right now
local RefreshFunPickerVisuals

FunTargetClear.MouseButton1Click:Connect(function()
    if unloading then return end
    ChaosTarget=nil
    if FunTargetLabel and FunTargetLabel.Parent then
        FunTargetLabel.Text="none — pick someone below"
    end
    RefreshFunPickerVisuals()
    SetFunStatus("target cleared.","muted")
end)

-- live target readout (name + distance)
local function UpdateFunTargetLabel()
    if not FunTargetLabel or not FunTargetLabel.Parent then return end
    if ChaosTarget and ChaosTarget.Parent then
        local targetRoot=GetChaosRoot(ChaosTarget)
        local myRoot=GetChaosRoot(Player)
        if targetRoot and myRoot then
            local distance=math.floor((targetRoot.Position-myRoot.Position).Magnitude+0.5)
            FunTargetLabel.Text="@"..tostring(ChaosTarget.Name).."  ·  "..tostring(distance).."m away"
        else
            FunTargetLabel.Text="@"..tostring(ChaosTarget.Name)
        end
    else
        FunTargetLabel.Text="none — pick someone below"
    end
end

-- scrolling target picker (4 per row, live)
FunPicker=Create("ScrollingFrame",{
    Name="FunPicker",
    Position=UDim2.fromOffset(12,82),
    Size=UDim2.new(1,-24,0,92),
    BackgroundColor3=CurrentTheme.Background,
    BackgroundTransparency=0.35,
    BorderSizePixel=0,
    ScrollBarThickness=3,
    ScrollBarImageColor3=UIAccent,
    ScrollBarImageTransparency=0.15,
    ScrollingDirection=Enum.ScrollingDirection.Y,
    CanvasSize=UDim2.new(0,0,0,0),
    AutomaticCanvasSize=Enum.AutomaticSize.Y
},FlingSection)

Create("UIGridLayout",{
    CellSize=UDim2.new(0.25,-8,0,24),
    CellPadding=UDim2.new(0,4,0,4),
    SortOrder=Enum.SortOrder.LayoutOrder
},FunPicker)

Create("UIPadding",{
    PaddingLeft=UDim.new(0,5),
    PaddingRight=UDim.new(0,5),
    PaddingTop=UDim.new(0,5),
    PaddingBottom=UDim.new(0,5)
},FunPicker)

RefreshFunPickerVisuals=function()
    for _,entry in ipairs(FunPickerPills) do
        if entry.Button and entry.Button.Parent then
            local selected=ChaosTarget~=nil and entry.Player==ChaosTarget
            if selected then
                entry.Button.BackgroundColor3=OwnerGold
                entry.Button.TextColor3=Color3.fromRGB(32,22,6)
            else
                entry.Button.BackgroundColor3=CurrentTheme.Panel
                entry.Button.TextColor3=CurrentTheme.Text
            end
        end
    end
end

local function RebuildFunPicker()
    if not FunPicker or not FunPicker.Parent then return end

    for _,entry in ipairs(FunPickerPills) do
        if entry.Button and entry.Button.Parent then
            entry.Button:Destroy()
        end
    end
    FunPickerPills={}

    if ChaosTarget and (not ChaosTarget.Parent or ChaosTarget==Player) then
        ChaosTarget=nil
    end

    local order=0
    for _,p in ipairs(Players:GetPlayers()) do
        if p~=Player and p.Parent then
            order=order+1
            local pill=Create("TextButton",{
                Name="FunPickerPill",
                LayoutOrder=order,
                Size=UDim2.fromOffset(80,24),
                BackgroundColor3=CurrentTheme.Panel,
                BorderSizePixel=0,
                Text=tostring(p.DisplayName or p.Name),
                TextColor3=CurrentTheme.Text,
                TextSize=8,
                Font=Enum.Font.GothamBold,
                TextTruncate=Enum.TextTruncate.AtEnd,
                AutoButtonColor=false
            },FunPicker)
            Round(pill,6)
            RegisterOwnerObject(Stroke(pill,CurrentTheme.Accent,0.78,1))

            pill.MouseButton1Click:Connect(function()
                if unloading then return end
                if not p.Parent then return end
                ChaosTarget=p
                RefreshFunPickerVisuals()
                UpdateFunTargetLabel()
                SetFunStatus("target locked: @"..tostring(p.Name),"hot")
            end)

            table.insert(FunPickerPills,{Button=pill,Player=p})
        end
    end

    RefreshFunPickerVisuals()
end

RebuildFunPicker()

Players.PlayerAdded:Connect(function()
    if unloading or not ScreenGui.Parent then return end
    RebuildFunPicker()
end)

Players.PlayerRemoving:Connect(function(leaving)
    if unloading or not ScreenGui.Parent then return end
    if ChaosTarget==leaving then
        ChaosTarget=nil
        SetFunStatus("target left the server.","muted")
    end
    task.delay(0.25,function()
        if not unloading and ScreenGui.Parent then
            RebuildFunPicker()
        end
    end)
end)

task.spawn(function()
    while ScreenGui.Parent do
        if not unloading then
            UpdateFunTargetLabel()
        end
        task.wait(0.3)
    end
end)

-- fling power segmented control
RegisterOwnerObject(Create("TextLabel",{
    Name="FunPowerLabel",
    Position=UDim2.fromOffset(13,180),
    Size=UDim2.new(1,-26,0,12),
    BackgroundTransparency=1,
    Text="FLING POWER",
    TextColor3=CurrentTheme.Text,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},FlingSection))

local function RefreshPowerVisuals()
    for _,entry in ipairs(FunPowerButtons) do
        if entry.Button and entry.Button.Parent then
            local selected=entry.Index==ChaosPower
            if selected then
                entry.Button.BackgroundColor3=UIAccent:Lerp(Color3.new(0,0,0),0.45)
                entry.Button.TextColor3=Color3.fromRGB(255,255,255)
            else
                entry.Button.BackgroundColor3=CurrentTheme.Panel
                entry.Button.TextColor3=CurrentTheme.Muted
            end
        end
    end
end

local PowerNames={"LOW","MED","HIGH","MAX"}
for index=1,4 do
    local powerButton=Create("TextButton",{
        Name="FunPowerButton",
        Position=UDim2.fromOffset(12+(index-1)*50,196),
        Size=UDim2.fromOffset(46,24),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0,
        Text=PowerNames[index],
        TextColor3=CurrentTheme.Muted,
        TextSize=8,
        Font=Enum.Font.GothamBold,
        AutoButtonColor=false
    },FlingSection)
    Round(powerButton,6)
    RegisterOwnerObject(Stroke(powerButton,CurrentTheme.Accent,0.7,1))

    powerButton.MouseButton1Click:Connect(function()
        if unloading then return end
        ChaosPower=index
        RefreshPowerVisuals()
        SetFunStatus("fling power: "..PowerNames[index],"muted")
    end)

    table.insert(FunPowerButtons,{Button=powerButton,Index=index})
end

RefreshPowerVisuals()

-- fun button factory
local function CreateFunButton(parent,name,text,x,y,width,height,onClick,style,anchorRight)
    local isDanger=style=="danger"
    local isGold=style=="gold"
    local button=RegisterOwnerObject(Create("TextButton",{
        Name=name,
        AnchorPoint=anchorRight and Vector2.new(1,0) or Vector2.new(0,0),
        Position=anchorRight and UDim2.new(1,-x,0,y) or UDim2.fromOffset(x,y),
        Size=UDim2.new(0,width,0,height),
        BackgroundColor3=isDanger and Color3.fromRGB(96,26,38) or ButtonColor(),
        BorderSizePixel=0,
        Text=text,
        TextColor3=isDanger and Color3.fromRGB(255,120,140) or CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        AutoButtonColor=false
    },parent))
    Round(button,7)

    if isDanger then
        Stroke(button,Color3.fromRGB(235,95,115),0.45,1)
    elseif isGold then
        Stroke(button,OwnerGold,0.45,1)
    else
        RegisterOwnerObject(Stroke(button,CurrentTheme.Accent,0.45,1))
    end

    button.MouseEnter:Connect(function()
        if not unloading then
            Tween(button,{BackgroundColor3=isDanger and Color3.fromRGB(128,36,52) or ButtonHoverColor()},0.12)
        end
    end)
    button.MouseLeave:Connect(function()
        if not unloading then
            Tween(button,{BackgroundColor3=isDanger and Color3.fromRGB(96,26,38) or ButtonColor()},0.16)
        end
    end)
    button.MouseButton1Click:Connect(function()
        if unloading then return end
        onClick()
    end)

    table.insert(FunButtons,{Button=button,Danger=isDanger})
    return button
end

-- fling action buttons
CreateFunButton(FlingSection,"FunFlingButton","FLING TARGET",12,228,170,30,function()
    if not ChaosTarget or not ChaosTarget.Parent then
        SetFunStatus("no target — pick someone below first.","bad")
        return
    end
    local launched=FlingPlayer(ChaosTarget)
    if launched then
        SetFunStatus("LAUNCHED @"..tostring(ChaosTarget.Name).." — check the sky.","good")
    else
        SetFunStatus("could not fling right now (busy, dead or protected).","bad")
    end
end,"gold")

CreateFunButton(FlingSection,"FunFlingAllButton","FLING ALL",190,228,170,30,function()
    SetFunStatus("flinging the whole server — hold tight...","hot")
    FlingEveryone()
end)

CreateFunButton(FlingSection,"FunYeetButton","YEET SELF",12,264,170,30,function()
    local myRoot=GetChaosRoot(Player)
    if not myRoot then
        SetFunStatus("no character to yeet right now.","bad")
        return
    end
    YeetSelf()
    SetFunStatus("you have been yeeted. godspeed.","hot")
end)

CreateFunButton(FlingSection,"FunPanicButton","STOP ALL CHAOS",190,264,170,30,function()
    StopAllChaos()
    SetFunStatus("all chaos stopped. behave yourself.","muted")
end,"danger")

-- fun toggle factory (pill + knob, same feel as the home switches)
local function CreateFunToggle(parent,y,label,description,onFlip)
    local row=Create("Frame",{
        Name="FunToggleRow",
        Position=UDim2.fromOffset(12,y),
        Size=UDim2.new(1,-24,0,26),
        BackgroundColor3=CurrentTheme.Background,
        BorderSizePixel=0
    },parent)
    Round(row,7)
    RegisterOwnerObject(Stroke(row,CurrentTheme.Accent,0.78,1))

    RegisterOwnerObject(Create("TextLabel",{
        Name="FunToggleName",
        Position=UDim2.fromOffset(10,3),
        Size=UDim2.new(1,-64,0,11),
        BackgroundTransparency=1,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left
    },row))

    local toggleDesc=RegisterOwnerObject(Create("TextLabel",{
        Name="FunToggleDesc",
        Position=UDim2.fromOffset(10,16),
        Size=UDim2.new(1,-64,0,9),
        BackgroundTransparency=1,
        Text=description,
        TextColor3=CurrentTheme.Muted,
        TextSize=8,
        Font=Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd
    },row))
    toggleDesc:SetAttribute("MutedText",true)

    local pill=Create("TextButton",{
        Name="FunSwitchPill",
        AnchorPoint=Vector2.new(1,0.5),
        Position=UDim2.new(1,-7,0.5,0),
        Size=UDim2.fromOffset(36,18),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0,
        Text="",
        AutoButtonColor=false,
        ZIndex=6
    },row)
    Round(pill,9)

    local knob=Create("Frame",{
        Name="FunSwitchKnob",
        Position=UDim2.fromOffset(3,3),
        Size=UDim2.fromOffset(12,12),
        BackgroundColor3=CurrentTheme.Muted,
        BorderSizePixel=0,
        ZIndex=7
    },pill)
    Round(knob,6)

    local state=false

    local entry={
        Pill=pill,
        Knob=knob,
        Get=function()
            return state
        end
    }

    function entry.Set(on)
        state=on and true or false
        Tween(pill,{
            BackgroundColor3=state and UIAccent:Lerp(Color3.new(0,0,0),0.45) or CurrentTheme.Panel
        },0.15)
        Tween(knob,{
            Position=state and UDim2.fromOffset(21,3) or UDim2.fromOffset(3,3),
            BackgroundColor3=state and UIAccent or CurrentTheme.Muted
        },0.18,Enum.EasingStyle.Back)
        onFlip(state)
    end

    pill.MouseButton1Click:Connect(function()
        if unloading then return end
        entry.Set(not state)
    end)

    table.insert(FunSwitches,entry)
    table.insert(FunToggleRows,row)
    return entry
end

-- fling toggles
CreateFunToggle(FlingSection,298,"FLING AURA","auto-fling anyone within 22 studs",function(on)
    FlingAuraOn=on
    if on then
        StartFlingAuraLoop()
        SetFunStatus("fling aura live — anyone within 22 studs gets launched.","hot")
    else
        SetFunStatus("fling aura off.","muted")
    end
end)

CreateFunToggle(FlingSection,330,"TORNADO MODE","spin forever — walk into people to fling them",function(on)
    TornadoOn=on
    ApplyTornadoSpin()
    if on then
        SetFunStatus("tornado mode — walk into people to fling them.","hot")
    else
        SetFunStatus("tornado off.","muted")
    end
end)

local FunStatusLabel=Create("TextLabel",{
    Name="FunStatusLabel",
    Position=UDim2.fromOffset(13,364),
    Size=UDim2.new(1,-26,0,12),
    BackgroundTransparency=1,
    Text=FunStatusText,
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd
},FlingSection)
table.insert(FunStatusLabels,FunStatusLabel)

------------------------------------------------------------
-- SECTION 4 CARD | TROLL ZONE
------------------------------------------------------------
local TrollSection=CreateOwnerSection(424,4)

RegisterOwnerObject(Create("TextLabel",{
    Name="FunTrollTitle",
    Position=UDim2.fromOffset(13,9),
    Size=UDim2.new(1,-26,0,19),
    BackgroundTransparency=1,
    Text="TROLL ZONE",
    TextColor3=CurrentTheme.Text,
    TextSize=11,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},TrollSection))

local funTrollSub=RegisterOwnerObject(Create("TextLabel",{
    Name="FunTrollSub",
    Position=UDim2.fromOffset(13,28),
    Size=UDim2.new(1,-26,0,16),
    BackgroundTransparency=1,
    Text="pranks the whole server can see — pick your poison.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd
},TrollSection))
funTrollSub:SetAttribute("MutedText",true)

OrbitToggle=CreateFunToggle(TrollSection,50,"ORBIT TARGET","circle your target like a shark",function(on)
    if not on then return end
    if not ChaosTarget or not ChaosTarget.Parent then
        SetFunStatus("pick a target in the fling deck first.","bad")
        if OrbitToggle then OrbitToggle.Set(false) end
        return
    end
    if SitToggle then SitToggle.Set(false) end
    if FollowToggle then FollowToggle.Set(false) end
    if WreckToggle then WreckToggle.Set(false) end
    if MeteorToggle then MeteorToggle.Set(false) end
    if GlitchToggle then GlitchToggle.Set(false) end
    EnsureChaosMotion()
    SetFunStatus("orbiting @"..tostring(ChaosTarget.Name).." — dizzy yet?","hot")
end)

SitToggle=CreateFunToggle(TrollSection,82,"SIT ON HEAD","permanently sit on their head",function(on)
    if not on then return end
    if not ChaosTarget or not ChaosTarget.Parent then
        SetFunStatus("pick a target in the fling deck first.","bad")
        if SitToggle then SitToggle.Set(false) end
        return
    end
    if OrbitToggle then OrbitToggle.Set(false) end
    if FollowToggle then FollowToggle.Set(false) end
    if WreckToggle then WreckToggle.Set(false) end
    if MeteorToggle then MeteorToggle.Set(false) end
    if GlitchToggle then GlitchToggle.Set(false) end
    EnsureChaosMotion()
    SetFunStatus("sitting on @"..tostring(ChaosTarget.Name).."'s head. cozy.","hot")
end)

FollowToggle=CreateFunToggle(TrollSection,114,"FOLLOW TARGET","stay glued behind them, no escape",function(on)
    if not on then return end
    if not ChaosTarget or not ChaosTarget.Parent then
        SetFunStatus("pick a target in the fling deck first.","bad")
        if FollowToggle then FollowToggle.Set(false) end
        return
    end
    if OrbitToggle then OrbitToggle.Set(false) end
    if SitToggle then SitToggle.Set(false) end
    if WreckToggle then WreckToggle.Set(false) end
    if MeteorToggle then MeteorToggle.Set(false) end
    if GlitchToggle then GlitchToggle.Set(false) end
    EnsureChaosMotion()
    SetFunStatus("hunting @"..tostring(ChaosTarget.Name).." — they cant escape.","hot")
end)

WreckToggle=CreateFunToggle(TrollSection,146,"WRECKING BALL","tight fast orbit + mega spin around them",function(on)
    if WreckSpin and WreckSpin.Parent then
        WreckSpin:Destroy()
    end
    WreckSpin=nil
    if not on then return end
    if not ChaosTarget or not ChaosTarget.Parent then
        SetFunStatus("pick a target in the fling deck first.","bad")
        if WreckToggle then WreckToggle.Set(false) end
        return
    end
    if OrbitToggle then OrbitToggle.Set(false) end
    if SitToggle then SitToggle.Set(false) end
    if FollowToggle then FollowToggle.Set(false) end
    if MeteorToggle then MeteorToggle.Set(false) end
    if GlitchToggle then GlitchToggle.Set(false) end
    local myRoot=GetChaosRoot(Player)
    if myRoot then
        local spin=Instance.new("BodyAngularVelocity")
        spin.AngularVelocity=Vector3.new(0,(ChaosPowerValues[ChaosPower] or 32000)*0.45,0)
        spin.MaxTorque=Vector3.new(9e9,9e9,9e9)
        spin.Parent=myRoot
        WreckSpin=spin
    end
    EnsureChaosMotion()
    SetFunStatus("wrecking ball armed around @"..tostring(ChaosTarget.Name)..".","hot")
end)

MeteorToggle=CreateFunToggle(TrollSection,178,"METEOR MODE","body-slam your target from the sky on repeat",function(on)
    MeteorOn=on
    if not on then return end
    if not ChaosTarget or not ChaosTarget.Parent then
        SetFunStatus("pick a target in the fling deck first.","bad")
        if MeteorToggle then MeteorToggle.Set(false) end
        return
    end
    if OrbitToggle then OrbitToggle.Set(false) end
    if SitToggle then SitToggle.Set(false) end
    if FollowToggle then FollowToggle.Set(false) end
    if WreckToggle then WreckToggle.Set(false) end
    if GlitchToggle then GlitchToggle.Set(false) end
    StartMeteorLoop()
    SetFunStatus("meteor mode — the sky is falling on @"..tostring(ChaosTarget.Name)..".","hot")
end)

GlitchToggle=CreateFunToggle(TrollSection,210,"GLITCH OUT","vibrate and teleport like a corrupted file",function(on)
    GlitchOn=on
    if not on then return end
    if OrbitToggle then OrbitToggle.Set(false) end
    if SitToggle then SitToggle.Set(false) end
    if FollowToggle then FollowToggle.Set(false) end
    if WreckToggle then WreckToggle.Set(false) end
    if MeteorToggle then MeteorToggle.Set(false) end
    StartGlitchLoop()
    SetFunStatus("glitching out — you look corrupted to everyone.","hot")
end)

ZoomiesToggle=CreateFunToggle(TrollSection,242,"ZOOMIES","sprint at 120 speed and bounce like a rocket",function(on)
    ZoomiesOn=on
    ApplyZoomies()
    if on then
        SetFunStatus("zoomies on — try not to hit a wall.","hot")
    else
        SetFunStatus("zoomies off.","muted")
    end
end)

MoonToggle=CreateFunToggle(TrollSection,274,"MOON GRAVITY","floaty moon falls for your character",function(on)
    MoonOn=on
    ApplyMoonGravity()
    if on then
        SetFunStatus("moon gravity on — one small step for bubba.","hot")
    else
        SetFunStatus("moon gravity off.","muted")
    end
end)

RaveToggle=CreateFunToggle(TrollSection,306,"EMOTE RAVE","non-stop /e dances everyone can see",function(on)
    RaveOn=on
    if on then
        StartRaveLoop()
        SetFunStatus("emote rave — dance like everyone is watching.","hot")
    else
        SetFunStatus("emote rave off.","muted")
    end
end)

SpamToggle=CreateFunToggle(TrollSection,338,"CHAT SPAM","funny lines in chat until you stop it",function(on)
    ChatSpamOn=on
    if on then
        StartChatSpamLoop()
        SetFunStatus("chat spam live — the whole server reads along.","hot")
    else
        SetFunStatus("chat spam off.","muted")
    end
end)

FunChatBox=Create("TextBox",{
    Name="FunChatBox",
    Position=UDim2.fromOffset(12,370),
    Size=UDim2.new(1,-112,0,26),
    BackgroundColor3=CurrentTheme.Background,
    BorderSizePixel=0,
    Text="",
    PlaceholderText="custom spam message (optional)",
    PlaceholderColor3=CurrentTheme.Muted,
    TextColor3=CurrentTheme.Text,
    TextSize=9,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left,
    ClearTextOnFocus=false,
    TextTruncate=Enum.TextTruncate.AtEnd
},TrollSection)
Round(FunChatBox,7)
RegisterOwnerObject(Stroke(FunChatBox,CurrentTheme.Accent,0.6,1))

CreateFunButton(TrollSection,"FunChatTestButton","TEST CHAT",12,370,88,26,function()
    local message=""
    if FunChatBox and FunChatBox.Parent then
        message=tostring(FunChatBox.Text or "")
    end
    if message=="" then
        message=ChaosChatLines[math.random(1,#ChaosChatLines)]
    end
    local sent=SendChaosChat(message)
    if sent then
        SetFunStatus("sent: \""..message.."\"","good")
    else
        SetFunStatus("chat is locked down in this game.","bad")
    end
end,"gold",true)

local TrollStatusLabel=Create("TextLabel",{
    Name="TrollStatusLabel",
    Position=UDim2.fromOffset(13,402),
    Size=UDim2.new(1,-26,0,12),
    BackgroundTransparency=1,
    Text=FunStatusText,
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd
},TrollSection)
table.insert(FunStatusLabels,TrollStatusLabel)

ApplyFunStatus()

------------------------------------------------------------
-- FUN DECK THEME SYNC
------------------------------------------------------------
local function UpdateFunTheme(theme)
    if FunTargetCard and FunTargetCard.Parent then
        FunTargetCard.BackgroundColor3=theme.Background
    end
    if FunTargetKicker and FunTargetKicker.Parent then
        FunTargetKicker.TextColor3=OwnerGold
    end
    if FunTargetClear and FunTargetClear.Parent then
        FunTargetClear.BackgroundColor3=ButtonColor()
        FunTargetClear.TextColor3=theme.Text
    end
    if FunPicker and FunPicker.Parent then
        FunPicker.BackgroundColor3=theme.Background
        FunPicker.ScrollBarImageColor3=theme.Accent
    end
    if FunChatBox and FunChatBox.Parent then
        FunChatBox.BackgroundColor3=theme.Background
        FunChatBox.TextColor3=theme.Text
        FunChatBox.PlaceholderColor3=theme.Muted
    end

    for _,row in ipairs(FunToggleRows) do
        if row and row.Parent then
            row.BackgroundColor3=theme.Background
        end
    end

    RefreshFunPickerVisuals()
    RefreshPowerVisuals()

    for _,entry in ipairs(FunButtons) do
        if entry.Button and entry.Button.Parent then
            if entry.Danger then
                entry.Button.BackgroundColor3=Color3.fromRGB(96,26,38)
                entry.Button.TextColor3=Color3.fromRGB(255,120,140)
            else
                entry.Button.BackgroundColor3=ButtonColor()
                entry.Button.TextColor3=theme.Text
            end
        end
    end

    for _,switch in ipairs(FunSwitches) do
        if switch and switch.Pill and switch.Pill.Parent then
            switch.Pill.BackgroundColor3=switch.Get() and UIAccent:Lerp(Color3.new(0,0,0),0.45) or theme.Panel
            switch.Knob.BackgroundColor3=switch.Get() and UIAccent or theme.Muted
        end
    end

    ApplyFunStatus()
end

local BaseApplyThemeFun=ApplyTheme
ApplyTheme=function(theme)
    BaseApplyThemeFun(theme)
    UpdateFunTheme(theme)
end

------------------------------------------------------------
-- CHAOS ENGINE WIRING + CLEANUP GUARDS
------------------------------------------------------------
-- keep tornado spinning after respawns
Player.CharacterAdded:Connect(function(character)
    task.wait(0.4)
    if unloading or not ScreenGui.Parent then return end
    if TornadoOn then
        ApplyTornadoSpin()
    end
    if WreckToggle and WreckToggle.Get() then
        local myRoot=GetChaosRoot(Player)
        if myRoot then
            if WreckSpin and WreckSpin.Parent then
                WreckSpin:Destroy()
            end
            local spin=Instance.new("BodyAngularVelocity")
            spin.AngularVelocity=Vector3.new(0,(ChaosPowerValues[ChaosPower] or 32000)*0.45,0)
            spin.MaxTorque=Vector3.new(9e9,9e9,9e9)
            spin.Parent=myRoot
            WreckSpin=spin
        end
    end
    if ZoomiesOn then
        SavedWalkSpeed=nil
        SavedJump=nil
        ApplyZoomies()
    end
end)

-- hand the master stop to UnloadBubba so every chaos loop dies
-- the moment the curtain call begins
ChaosEngine={
    StopAll=StopAllChaos
}

-- backup: if the gui is destroyed by any other path, chaos dies with it
ScreenGui.Destroying:Connect(function()
    pcall(function()
        StopAllChaos()
    end)
end)

-- watchdog: even if an executor never fires Destroying, the
-- unloading flag alone ends every loop
task.spawn(function()
    while ScreenGui.Parent and not unloading do
        task.wait(0.5)
    end
    pcall(function()
        StopAllChaos()
    end)
end)

end)

if not FunOk then
    warn("[BUBBA FUN DECK ERROR]:",FunErr)
end

------------------------------------------------------------
-- SECTION 5 | POWER ACTIONS
------------------------------------------------------------

local OwnerPowerSection=CreateOwnerSection(118,5)

RegisterOwnerObject(Create("TextLabel",{
    Name="OwnerPowerTitle",
    Position=UDim2.fromOffset(13,9),
    Size=UDim2.new(1,-26,0,19),
    BackgroundTransparency=1,
    Text="POWER ACTIONS",
    TextColor3=CurrentTheme.Text,
    TextSize=11,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},OwnerPowerSection))

local ownerPowerSub=RegisterOwnerObject(Create("TextLabel",{
    Name="OwnerPowerSub",
    Position=UDim2.fromOffset(13,28),
    Size=UDim2.new(1,-26,0,16),
    BackgroundTransparency=1,
    Text="Owner-only moves. Handle with pride.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},OwnerPowerSection))
ownerPowerSub:SetAttribute("MutedText",true)

local function CreateOwnerPowerButton(name,text,x,width)
    local button=RegisterOwnerObject(Create("TextButton",{
        Name=name,
        Position=UDim2.fromOffset(x,50),
        Size=UDim2.new(0,width,0,30),
        BackgroundColor3=ButtonColor(),
        BorderSizePixel=0,
        Text=text,
        TextColor3=CurrentTheme.Text,
        TextSize=10,
        Font=Enum.Font.GothamBold,
        AutoButtonColor=false
    },OwnerPowerSection))
    Round(button,7)
    RegisterOwnerObject(Stroke(button,OwnerGold,0.45,1))

    button.MouseEnter:Connect(function()
        if not unloading then
            Tween(button,{BackgroundColor3=ButtonHoverColor()},0.12)
        end
    end)
    button.MouseLeave:Connect(function()
        if not unloading then
            Tween(button,{BackgroundColor3=ButtonColor()},0.16)
        end
    end)
    return button
end

local OwnerRejoinButton=CreateOwnerPowerButton("OwnerRejoinButton","REJOIN SERVER",12,348)

local OwnerPowerStatus=RegisterOwnerObject(Create("TextLabel",{
    Name="OwnerPowerStatus",
    Position=UDim2.fromOffset(13,88),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="Standing by.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd
},OwnerPowerSection))
OwnerPowerStatus:SetAttribute("MutedText",true)

OwnerRejoinButton.MouseButton1Click:Connect(function()
    if unloading then return end
    local ok=pcall(function()
        local teleportService=game:GetService("TeleportService")
        teleportService:Teleport(game.PlaceId,Player)
    end)
    if ok then
        OwnerPowerStatus.Text="Rejoin armed — warping back in..."
        OwnerPowerStatus.TextColor3=Color3.fromRGB(95,205,125)
        OwnerPowerStatus:SetAttribute("MutedText",false)
    else
        OwnerPowerStatus.Text="Rejoin is not available in this environment."
        OwnerPowerStatus.TextColor3=CurrentTheme.Muted
    end
end)

------------------------------------------------------------
-- OWNER THEME SYNC + LIVE STRIP
------------------------------------------------------------

local function FormatOwnerUptime(seconds)
    local hours=math.floor(seconds/3600)
    local minutes=math.floor((seconds%3600)/60)
    local remaining=seconds%60
    if hours>0 then
        return string.format("%d:%02d:%02d",hours,minutes,remaining)
    end
    return string.format("%02d:%02d",minutes,remaining)
end

local OwnerUptimeSeconds=0
task.spawn(function()
    while ScreenGui.Parent do
        if not unloading and OwnerSessionStrip and OwnerSessionStrip.Parent then
            OwnerSessionStrip.Text="SESSION "..FormatOwnerUptime(OwnerUptimeSeconds)
                .."   ·   JOINS "..tostring(OwnerJoins)
                .."   ·   LEAVES "..tostring(OwnerLeaves)
        end
        OwnerUptimeSeconds+=1
        task.wait(1)
    end
end)

local function UpdateOwnerTheme(theme)
    if OwnerScroll and OwnerScroll.Parent then
        OwnerScroll.ScrollBarImageColor3=theme.Accent
    end
    if OwnerTitle then OwnerTitle.TextColor3=theme.Text end
    if OwnerSubtitle then OwnerSubtitle.TextColor3=theme.Muted end

    for _,object in ipairs(OwnerThemeObjects) do
        if object and object.Parent then
            if object:IsA("Frame") then
                if object.Name=="OwnerCard" then
                    object.BackgroundColor3=theme.PanelLight
                elseif object.Name=="OwnerBannerChip" then
                    object.BackgroundColor3=theme.Background
                elseif object.Name=="OwnerRosterRow" then
                    -- local player row keeps its highlight, guests go panel
                    object.BackgroundColor3=theme.Panel
                end
            elseif object:IsA("TextLabel") then
                if object.Name=="OwnerCountLabel" or object.Name=="OwnerBannerName"
                    or object.Name=="OwnerRosterName" or object.Name=="OwnerServerTitle"
                    or object.Name=="OwnerPowerTitle" then
                    object.TextColor3=theme.Text
                elseif object.Name=="OwnerStatusPill" then
                    object.TextColor3=OwnerGold
                else
                    object.TextColor3=object:GetAttribute("MutedText") and theme.Muted or theme.Text
                end
            elseif object:IsA("TextButton") then
                if object.Name=="OwnerRejoinButton" then
                    object.BackgroundColor3=ButtonColor()
                    object.TextColor3=theme.Text
                end
            elseif object:IsA("UIStroke") then
                object.Color=theme.Accent
            end
        end
    end
end

local BaseApplyThemeOwner=ApplyTheme
ApplyTheme=function(theme)
    BaseApplyThemeOwner(theme)
    UpdateOwnerTheme(theme)
end

end)

if not OwnerPageBuildOk then
    warn("[BUBBA OWNER TAB ERROR]:",OwnerPageBuildError)
end

-- BOOT GUARD: the teleport tab is a self-contained system. If anything
-- inside it fails on an exotic executor, the rest of the hub still boots.
local TeleportBuildOk,TeleportBuildError=pcall(function()

--========================================================
-- TELEPORT TAB | MOVEMENT + PLAYER INSPECTION + CLICK TELEPORT
-- live player list: rebuilt the moment anyone joins or leaves (no typing)
-- per player: TP, WALK, VIEW + full inspection panel
-- click teleport: toggle on, click anywhere in the world to warp there
-- quick jumps: spawn, saved spot, random player
--========================================================

local TeleportPage=Pages.TELEPORT

local TeleportThemeObjects={}
local function RegisterTeleportObject(object)
    table.insert(TeleportThemeObjects,object)
    return object
end

local TELEPORT_ARRIVE_DISTANCE=5

local TeleportRows={}
local TeleportSelected=nil
local TeleportSavedWaypoint=nil
local TeleportWalking=false
local TeleportWalkTarget=nil
local TeleportViewing=nil
local TeleportOriginalCameraType=nil
local ClickTeleportOn=false
local TeleportPendingLeaves={}

------------------------------------------------------------
-- ENGINE HELPERS (nil-safe on every executor / game state)
------------------------------------------------------------

local function GetTeleportRoot(plr)
    if not plr then return nil end
    local character=plr.Character
    if not character then return nil end
    local hrp=character:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end
    return hrp
end

local function GetTeleportTargetHumanoid(plr)
    if not plr then return nil end
    local character=plr.Character
    if not character then return nil end
    return character:FindFirstChildOfClass("Humanoid")
end

local function GetTeleportDistance(plr)
    local myRoot=GetTeleportRoot(Player)
    local targetRoot=GetTeleportRoot(plr)
    if not myRoot or not targetRoot then return nil end
    local myPosition=myRoot.Position
    local targetPosition=targetRoot.Position
    if not myPosition or not targetPosition then return nil end
    local delta=myPosition-targetPosition
    if not delta then return nil end
    return math.floor(delta.Magnitude+0.5)
end

local function IsTeleportTargetValid(plr)
    return plr~=nil and plr.Parent~=nil and plr~=Player
end

local function FormatTeleportPosition(cf)
    if not cf then return "unknown" end
    return "("..math.floor((cf.X or 0)+0.5)..", "..math.floor((cf.Y or 0)+0.5)..", "..math.floor((cf.Z or 0)+0.5)..")"
end

------------------------------------------------------------
-- TELEPORT TOAST (bottom-right corner feedback)
------------------------------------------------------------
local TeleportToast=Create("Frame",{
    Name="TeleportToast",
    AnchorPoint=Vector2.new(1,1),
    Position=UDim2.new(1,300,1,-16),
    Size=UDim2.fromOffset(252,44),
    BackgroundColor3=CurrentTheme.PanelLight,
    BorderSizePixel=0,
    Visible=false,
    ZIndex=320
},ScreenGui)
Round(TeleportToast,9)
local TeleportToastStroke=Stroke(TeleportToast,UIAccent,0.3,1.2)

local TeleportToastBar=Create("Frame",{
    Name="AccentLine",
    Position=UDim2.fromOffset(0,10),
    Size=UDim2.new(0,3,1,-20),
    BackgroundColor3=UIAccent,
    BorderSizePixel=0,
    ZIndex=321
},TeleportToast)
Round(TeleportToastBar,5)

local TeleportToastLabel=Create("TextLabel",{
    Name="TeleportToastLabel",
    Position=UDim2.fromOffset(14,0),
    Size=UDim2.new(1,-26,1,0),
    BackgroundTransparency=1,
    Text="",
    TextColor3=CurrentTheme.Text,
    TextSize=10,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd,
    ZIndex=321
},TeleportToast)

local TeleportToastGeneration=0

local function ShowTeleportToast(message)
    if unloading or not ScreenGui.Parent then return end
    if not TeleportToast or not TeleportToast.Parent then return end

    TeleportToastGeneration+=1
    local generation=TeleportToastGeneration

    TeleportToastLabel.Text=tostring(message)
    TeleportToastLabel.TextColor3=CurrentTheme.Text
    TeleportToast.BackgroundColor3=CurrentTheme.PanelLight
    TeleportToastStroke.Color=UIAccent
    TeleportToastBar.BackgroundColor3=UIAccent

    TeleportToast.Visible=true
    TeleportToast.Position=UDim2.new(1,300,1,-16)
    Tween(TeleportToast,{Position=UDim2.new(1,-22,1,-16)},0.4,Enum.EasingStyle.Back)

    task.delay(2.6,function()
        if unloading then return end
        if TeleportToastGeneration~=generation then return end
        if not TeleportToast or not TeleportToast.Parent then return end

        local tween=Tween(TeleportToast,{Position=UDim2.new(1,300,1,-16)},0.3,Enum.EasingStyle.Quart)
        if tween then
            tween.Completed:Wait()
        end

        if TeleportToastGeneration==generation and TeleportToast and TeleportToast.Parent then
            TeleportToast.Visible=false
        end
    end)
end

------------------------------------------------------------
-- PAGE CHROME
------------------------------------------------------------
local TeleportTitle=RegisterTeleportObject(Create("TextLabel",{
    Name="TeleportTitle",
    Position=UDim2.fromOffset(20,12),
    Size=UDim2.new(1,-40,0,25),
    BackgroundTransparency=1,
    Text="Teleport",
    TextColor3=CurrentTheme.Text,
    TextSize=18,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},TeleportPage))

local TeleportSubtitle=RegisterTeleportObject(Create("TextLabel",{
    Name="TeleportSubtitle",
    Position=UDim2.fromOffset(21,37),
    Size=UDim2.new(1,-280,0,18),
    BackgroundTransparency=1,
    Text="Teleport to players, view anyone, walk the map, or click-warp anywhere.",
    TextColor3=CurrentTheme.Muted,
    TextSize=10,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},TeleportPage))
TeleportSubtitle:SetAttribute("MutedText",true)

local TeleportPlayerPill=RegisterTeleportObject(Create("TextLabel",{
    Name="TeleportPlayerPill",
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-20,0,16),
    Size=UDim2.fromOffset(160,16),
    BackgroundTransparency=1,
    Text="●  0 PLAYERS",
    TextColor3=UIAccent,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Right
},TeleportPage))

local TeleportScroll=Create("ScrollingFrame",{
    Name="TeleportScroll",
    Position=UDim2.fromOffset(20,65),
    Size=UDim2.new(1,-40,1,-78),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ScrollBarThickness=3,
    ScrollBarImageColor3=UIAccent,
    ScrollingDirection=Enum.ScrollingDirection.Y,
    CanvasSize=UDim2.new(0,0,0,0),
    AutomaticCanvasSize=Enum.AutomaticSize.Y
},TeleportPage)
TeleportScroll.ScrollBarImageTransparency=0.15

Create("UIListLayout",{
    SortOrder=Enum.SortOrder.LayoutOrder,
    Padding=UDim.new(0,10)
},TeleportScroll)

local function CreateTeleportSection(height,order,sectionName)
    local section=RegisterTeleportObject(Create("Frame",{
        Name=sectionName,
        Size=UDim2.new(1,0,0,height),
        BackgroundColor3=CurrentTheme.PanelLight,
        BorderSizePixel=0,
        LayoutOrder=order
    },TeleportScroll))
    Round(section,8)
    RegisterTeleportObject(Stroke(section,CurrentTheme.Accent,0.72,1))
    return section
end

local function CreateTeleportSectionTitle(section,text,description)
    RegisterTeleportObject(Create("TextLabel",{
        Name="TeleportSectionTitle",
        Position=UDim2.fromOffset(13,9),
        Size=UDim2.new(1,-26,0,19),
        BackgroundTransparency=1,
        Text=text,
        TextColor3=CurrentTheme.Text,
        TextSize=11,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left
    },section))

    local sub=RegisterTeleportObject(Create("TextLabel",{
        Name="TeleportSectionSub",
        Position=UDim2.fromOffset(13,28),
        Size=UDim2.new(1,-26,0,16),
        BackgroundTransparency=1,
        Text=description,
        TextColor3=CurrentTheme.Muted,
        TextSize=8,
        Font=Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left
    },section))
    sub:SetAttribute("MutedText",true)
end

local function CreateTeleportButton(parent,position,width,height,label,isAccent,buttonName)
    -- width may be a pixel number or a full UDim2 (responsive scale size)
    -- so panels can stretch on small and large windows alike
    local size
    if typeof(width)=="UDim2" then
        size=width
    else
        size=UDim2.fromOffset(width,height)
    end
    local button=RegisterTeleportObject(Create("TextButton",{
        Name=buttonName or "TeleportActionButton",
        Position=position,
        Size=size,
        BackgroundColor3=isAccent and UIAccent:Lerp(Color3.new(0,0,0),0.45) or ButtonColor(),
        BorderSizePixel=0,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        AutoButtonColor=false
    },parent))
    Round(button,6)
    RegisterTeleportObject(Stroke(button,CurrentTheme.Accent,0.7,1))
    if isAccent then
        button:SetAttribute("TeleportAccentButton",true)
    end
    button.MouseEnter:Connect(function()
        if not unloading then
            Tween(button,{BackgroundColor3=ButtonHoverColor()},0.15)
        end
    end)
    button.MouseLeave:Connect(function()
        if not unloading then
            Tween(button,{BackgroundColor3=button:GetAttribute("TeleportAccentButton") and UIAccent:Lerp(Color3.new(0,0,0),0.45) or ButtonColor()},0.15)
        end
    end)
    return button
end

local function SetTeleportButtonAccent(button,on)
    if not button then return end
    if on then
        button:SetAttribute("TeleportAccentButton",true)
        button.BackgroundColor3=UIAccent:Lerp(Color3.new(0,0,0),0.45)
    else
        button:SetAttribute("TeleportAccentButton",false)
        button.BackgroundColor3=ButtonColor()
    end
end

------------------------------------------------------------
-- SECTION 1 | PLAYER TELEPORT (live list — no typing, ever)
------------------------------------------------------------
local TeleportPlayersSection=CreateTeleportSection(252,1,"TeleportPlayersSection")
CreateTeleportSectionTitle(TeleportPlayersSection,"PLAYER TELEPORT","Everyone in the server — live. Updated the moment players join or leave.")

local TeleportLivePill=RegisterTeleportObject(Create("TextLabel",{
    Name="TeleportLivePill",
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-12,0,51),
    Size=UDim2.fromOffset(170,14),
    BackgroundTransparency=1,
    Text="● LIVE — 0 OTHERS",
    TextColor3=UIAccent,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Right
},TeleportPlayersSection))

local TeleportPlayerList=Create("ScrollingFrame",{
    Name="TeleportPlayerList",
    Position=UDim2.fromOffset(12,72),
    Size=UDim2.new(1,-24,1,-80),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ScrollBarThickness=3,
    ScrollBarImageColor3=UIAccent,
    ScrollingDirection=Enum.ScrollingDirection.Y,
    CanvasSize=UDim2.new(0,0,0,0),
    AutomaticCanvasSize=Enum.AutomaticSize.Y
},TeleportPlayersSection)
TeleportPlayerList.ScrollBarImageTransparency=0.15

Create("UIListLayout",{
    SortOrder=Enum.SortOrder.LayoutOrder,
    Padding=UDim.new(0,5)
},TeleportPlayerList)

local TeleportEmptyLabel=RegisterTeleportObject(Create("TextLabel",{
    Name="TeleportEmptyLabel",
    Size=UDim2.new(1,0,0,60),
    BackgroundTransparency=1,
    Text="You are the only player in this server.",
    TextColor3=CurrentTheme.Muted,
    TextSize=9,
    Font=Enum.Font.Gotham,
    TextWrapped=true
},TeleportPlayerList))
TeleportEmptyLabel:SetAttribute("MutedText",true)
TeleportEmptyLabel.Visible=false

------------------------------------------------------------
-- SECTION 2 | VIEW PLAYER (inspect + camera panel)
------------------------------------------------------------
local TeleportViewSection=CreateTeleportSection(178,2,"TeleportViewSection")
CreateTeleportSectionTitle(TeleportViewSection,"VIEW PLAYER","Inspect a player, point your camera at them, or jump straight to them.")

local TeleportViewEmpty=RegisterTeleportObject(Create("TextLabel",{
    Name="TeleportViewEmpty",
    Position=UDim2.fromOffset(13,52),
    Size=UDim2.new(1,-26,0,110),
    BackgroundTransparency=1,
    Text="No player selected.\n\nPress VIEW on a player row to inspect them — their name, distance, and camera controls appear here.",
    TextColor3=CurrentTheme.Muted,
    TextSize=9,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextYAlignment=Enum.TextYAlignment.Top,
    TextWrapped=true
},TeleportViewSection))
TeleportViewEmpty:SetAttribute("MutedText",true)

local TeleportViewSelected=RegisterTeleportObject(Create("Frame",{
    Name="TeleportViewSelected",
    Position=UDim2.fromOffset(12,46),
    Size=UDim2.new(1,-24,1,-56),
    BackgroundTransparency=1,
    Visible=false
},TeleportViewSection))

local TeleportViewMonogram=RegisterTeleportObject(Create("TextLabel",{
    Name="TeleportViewMonogram",
    Position=UDim2.fromOffset(2,2),
    Size=UDim2.fromOffset(44,44),
    BackgroundColor3=CurrentTheme.Background,
    BorderSizePixel=0,
    Text="?",
    TextColor3=CurrentTheme.Accent,
    TextSize=20,
    Font=Enum.Font.GothamBold
},TeleportViewSelected))
Round(TeleportViewMonogram,100)
RegisterTeleportObject(Stroke(TeleportViewMonogram,CurrentTheme.Accent,0.4,1))

local TeleportViewName=RegisterTeleportObject(Create("TextLabel",{
    Name="TeleportViewName",
    Position=UDim2.fromOffset(56,4),
    Size=UDim2.new(1,-300,0,16),
    BackgroundTransparency=1,
    Text="—",
    TextColor3=CurrentTheme.Text,
    TextSize=13,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd
},TeleportViewSelected))

local TeleportViewSub=RegisterTeleportObject(Create("TextLabel",{
    Name="TeleportViewSub",
    Position=UDim2.fromOffset(56,24),
    Size=UDim2.new(1,-300,0,13),
    BackgroundTransparency=1,
    Text="@—",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd
},TeleportViewSelected))
TeleportViewSub:SetAttribute("MutedText",true)

local TeleportViewStatus=RegisterTeleportObject(Create("TextLabel",{
    Name="TeleportViewStatus",
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-4,0,6),
    Size=UDim2.fromOffset(240,16),
    BackgroundTransparency=1,
    Text="",
    TextColor3=UIAccent,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Right
},TeleportViewSelected))

local TeleportViewViewButton=CreateTeleportButton(TeleportViewSelected,UDim2.new(0,2,0,50),UDim2.new(0.6575,0,0,26),26,"VIEW",false,"TeleportViewViewButton")
local TeleportViewResetButton=CreateTeleportButton(TeleportViewSelected,UDim2.new(0.685,2,0,50),UDim2.new(0.313,-6,0,26),26,"RESET CAMERA",false,"TeleportViewResetButton")
local TeleportViewTeleportButton=CreateTeleportButton(TeleportViewSelected,UDim2.new(0,2,0,82),UDim2.new(0.315,0,0,26),26,"TELEPORT",true,"TeleportViewTeleportButton")
local TeleportViewWalkButton=CreateTeleportButton(TeleportViewSelected,UDim2.new(0.3425,2,0,82),UDim2.new(0.315,0,0,26),26,"WALK",false,"TeleportViewWalkButton")

local TeleportViewHint=RegisterTeleportObject(Create("TextLabel",{
    Name="TeleportViewHint",
    Position=UDim2.new(0.685,6,0,78),
    Size=UDim2.new(0.313,-10,0,44),
    BackgroundTransparency=1,
    Text="VIEW points your camera at them. RESET CAMERA puts it straight back on you.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextYAlignment=Enum.TextYAlignment.Top,
    TextWrapped=true
},TeleportViewSelected))
TeleportViewHint:SetAttribute("MutedText",true)

------------------------------------------------------------
-- SECTION 3 | QUICK TELEPORT (spawn / waypoint / random)
------------------------------------------------------------
local TeleportQuickSection=CreateTeleportSection(138,4,"TeleportQuickSection")
CreateTeleportSectionTitle(TeleportQuickSection,"QUICK TELEPORT","Spawn, saved spots, and surprise jumps.")

local TeleportSpawnButton=CreateTeleportButton(TeleportQuickSection,UDim2.fromOffset(12,50),330,26,"TELEPORT TO SPAWN",false,"TeleportSpawnButton")
local TeleportSaveButton=CreateTeleportButton(TeleportQuickSection,UDim2.fromOffset(350,50),330,26,"SAVE THIS SPOT",false,"TeleportSaveButton")
local TeleportReturnButton=CreateTeleportButton(TeleportQuickSection,UDim2.fromOffset(12,82),330,26,"RETURN TO SAVED SPOT",false,"TeleportReturnButton")
local TeleportRandomButton=CreateTeleportButton(TeleportQuickSection,UDim2.fromOffset(350,82),330,26,"RANDOM PLAYER",false,"TeleportRandomButton")

local TeleportStatusLine=RegisterTeleportObject(Create("TextLabel",{
    Name="TeleportStatusLine",
    Position=UDim2.fromOffset(13,114),
    Size=UDim2.new(1,-26,0,17),
    BackgroundTransparency=1,
    Text="No saved spot yet — press SAVE THIS SPOT anywhere worth returning to.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd
},TeleportQuickSection))
TeleportStatusLine:SetAttribute("MutedText",true)

------------------------------------------------------------
-- SECTION 3 | CLICK TELEPORT (click anywhere in the world)
------------------------------------------------------------
local TeleportClickSection=CreateTeleportSection(106,3,"TeleportClickSection")
CreateTeleportSectionTitle(TeleportClickSection,"CLICK TELEPORT","Toggle it on — then click any spot in the world to warp straight there.")

local TeleportClickRow=RegisterTeleportObject(Create("Frame",{
    Name="TeleportClickRow",
    Position=UDim2.fromOffset(12,48),
    Size=UDim2.new(1,-24,0,39),
    BackgroundColor3=CurrentTheme.Background,
    BorderSizePixel=0
},TeleportClickSection))
Round(TeleportClickRow,6)

RegisterTeleportObject(Create("TextLabel",{
    Name="TeleportClickRowLabel",
    Position=UDim2.fromOffset(10,0),
    Size=UDim2.new(1,-100,1,0),
    BackgroundTransparency=1,
    Text="CLICK ANYWHERE TO WARP",
    TextColor3=CurrentTheme.Text,
    TextSize=9,
    Font=Enum.Font.GothamSemibold,
    TextXAlignment=Enum.TextXAlignment.Left
},TeleportClickRow))

local TeleportClickToggle=RegisterTeleportObject(Create("TextButton",{
    Name="TeleportClickToggle",
    AnchorPoint=Vector2.new(1,0.5),
    Position=UDim2.new(1,-7,0.5,0),
    Size=UDim2.fromOffset(75,27),
    BackgroundColor3=ButtonColor(),
    BorderSizePixel=0,
    Text="DISABLED",
    TextColor3=CurrentTheme.Text,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    AutoButtonColor=false
},TeleportClickRow))
Round(TeleportClickToggle,5)
RegisterTeleportObject(Stroke(TeleportClickToggle,CurrentTheme.Accent,0.7,1))

local TeleportClickStatus=RegisterTeleportObject(Create("TextLabel",{
    Name="TeleportClickStatus",
    Position=UDim2.fromOffset(13,90),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="OFF — click warping is disabled. Toggle it on to use it.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd
},TeleportClickSection))
TeleportClickStatus:SetAttribute("MutedText",true)

------------------------------------------------------------
-- UI STATE UPDATES
------------------------------------------------------------

local function UpdateTeleportStatusLine()
    if not TeleportStatusLine or not TeleportStatusLine.Parent then return end
    if TeleportWalking and TeleportWalkTarget then
        local targetName=TeleportWalkTarget.DisplayName or TeleportWalkTarget.Name or "player"
        local distance=GetTeleportDistance(TeleportWalkTarget)
        TeleportStatusLine.Text="● WALKING TO "..string.upper(tostring(targetName)).."  "..(distance~=nil and (tostring(distance).."m away — ") or "").."press WALK again to stop"
        TeleportStatusLine.TextColor3=UIAccent
    elseif TeleportSavedWaypoint then
        TeleportStatusLine.Text="SAVED SPOT: "..FormatTeleportPosition(TeleportSavedWaypoint)
        TeleportStatusLine.TextColor3=CurrentTheme.Muted
    else
        TeleportStatusLine.Text="No saved spot yet — press SAVE THIS SPOT anywhere worth returning to."
        TeleportStatusLine.TextColor3=CurrentTheme.Muted
    end
end

local function UpdateTeleportViewPanel()
    local plr=TeleportSelected
    if not (plr and plr.Parent and plr~=Player) then
        TeleportSelected=nil
        if TeleportViewEmpty and TeleportViewEmpty.Parent then TeleportViewEmpty.Visible=true end
        if TeleportViewSelected and TeleportViewSelected.Parent then TeleportViewSelected.Visible=false end
        return
    end

    if TeleportViewEmpty.Parent then TeleportViewEmpty.Visible=false end
    if TeleportViewSelected.Parent then TeleportViewSelected.Visible=true end

    local displayName=plr.DisplayName or plr.Name or "?"
    local userName=plr.Name or "?"
    local distance=GetTeleportDistance(plr)
    local humanoid=GetTeleportTargetHumanoid(plr)
    local health=humanoid and humanoid.Health or 0

    TeleportViewMonogram.Text=string.upper(string.sub(tostring(displayName),1,1))
    TeleportViewName.Text=tostring(displayName)
    TeleportViewSub.Text="@"..tostring(userName).."  •  "..(distance~=nil and (tostring(distance).."m away") or "distance unknown").."  •  "..((humanoid and health>0) and "ALIVE" or "NO CHARACTER")

    TeleportViewStatus.Text=(TeleportViewing==plr) and "● VIEWING" or ""
end

------------------------------------------------------------
-- VIEW ENGINE (camera subject swap)
------------------------------------------------------------

local function CaptureTeleportCameraState()
    local camera=workspace.CurrentCamera
    if not camera then return end
    if TeleportOriginalCameraType==nil then
        local ok,currentType=pcall(function()
            return camera.CameraType
        end)
        if ok then
            TeleportOriginalCameraType=currentType
        end
    end
end

local function RestoreTeleportCamera()
    local camera=workspace.CurrentCamera
    if not camera then return end
    local humanoid=GetHumanoid()
    pcall(function()
        if TeleportOriginalCameraType then
            camera.CameraType=TeleportOriginalCameraType
        else
            camera.CameraType=Enum.CameraType.Custom
        end
        if humanoid then
            camera.CameraSubject=humanoid
        end
    end)
    TeleportOriginalCameraType=nil
end

local function StopViewingPlayer(announce)
    local wasWatching=TeleportViewing~=nil
    TeleportViewing=nil
    if wasWatching then
        RestoreTeleportCamera()
    end
    UpdateTeleportViewPanel()
    if announce then
        ShowTeleportToast("Stopped viewing — camera is back on you")
    end
end

local function ViewPlayerNow(plr)
    if unloading then return end
    if not IsTeleportTargetValid(plr) then
        ShowTeleportToast("That player just left")
        return
    end
    local camera=workspace.CurrentCamera
    local humanoid=GetTeleportTargetHumanoid(plr)
    if not camera then
        ShowTeleportToast("Camera is unavailable right now")
        return
    end
    if not humanoid then
        ShowTeleportToast((plr.DisplayName or plr.Name).." has no character to view yet")
        return
    end

    CaptureTeleportCameraState()
    TeleportViewing=plr
    pcall(function()
        camera.CameraSubject=humanoid
    end)
    ShowTeleportToast("Viewing "..(plr.DisplayName or plr.Name))
    UpdateTeleportViewPanel()
end

local function ResetTeleportCamera()
    if TeleportViewing then
        StopViewingPlayer(true)
    else
        ShowTeleportToast("Camera is already back on you")
    end
end

------------------------------------------------------------
-- MOVEMENT ENGINE (teleport + walking)
------------------------------------------------------------

local function TeleportToPlayer(plr)
    if unloading then return false end
    if not IsTeleportTargetValid(plr) then
        ShowTeleportToast("That player just left")
        return false
    end
    local myRoot=GetTeleportRoot(Player)
    local targetRoot=GetTeleportRoot(plr)
    if not myRoot then
        ShowTeleportToast("Your character is not spawned yet")
        return false
    end
    if not targetRoot then
        ShowTeleportToast((plr.DisplayName or plr.Name).." has no character yet")
        return false
    end

    -- land a few studs behind the target so you never spawn inside them
    local ok=pcall(function()
        myRoot.CFrame=targetRoot.CFrame*CFrame.new(0,0,3)
    end)

    if ok then
        ShowTeleportToast("Teleported to "..(plr.DisplayName or plr.Name))
    else
        ShowTeleportToast("Teleport was blocked by the game")
    end
    return ok
end

local function StopTeleportWalk()
    TeleportWalking=false
    TeleportWalkTarget=nil
    UpdateTeleportStatusLine()
end

local function WalkToPlayer(plr)
    if unloading then return end

    -- same target: WALK acts as a stop button
    if TeleportWalking and TeleportWalkTarget==plr then
        StopTeleportWalk()
        ShowTeleportToast("Stopped walking")
        return
    end

    if not IsTeleportTargetValid(plr) then
        ShowTeleportToast("That player just left")
        return
    end
    if not GetTeleportRoot(Player) then
        ShowTeleportToast("Your character is not spawned yet")
        return
    end
    if not GetTeleportRoot(plr) then
        ShowTeleportToast((plr.DisplayName or plr.Name).." has no character yet")
        return
    end

    -- switching targets: silently retire the old walk first
    StopTeleportWalk()
    TeleportWalking=true
    TeleportWalkTarget=plr
    ShowTeleportToast("Walking to "..(plr.DisplayName or plr.Name).."...")
    UpdateTeleportStatusLine()

    task.spawn(function()
        local missingStreak=0
        while TeleportWalking and not unloading and ScreenGui.Parent do
            local target=TeleportWalkTarget

            if not target or not target.Parent then
                TeleportWalking=false
                TeleportWalkTarget=nil
                if not unloading then
                    ShowTeleportToast("Walk cancelled — the player left")
                    UpdateTeleportStatusLine()
                end
                break
            end

            local myRoot=GetTeleportRoot(Player)
            local targetRoot=GetTeleportRoot(target)

            if not myRoot or not targetRoot then
                -- waiting on a (re)spawn: give it ~10 seconds before giving up
                missingStreak+=1
                if missingStreak>=40 then
                    TeleportWalking=false
                    TeleportWalkTarget=nil
                    ShowTeleportToast("Walk cancelled — no path to the player")
                    UpdateTeleportStatusLine()
                    break
                end
                task.wait(0.25)
            else
                missingStreak=0
                local myPosition=myRoot.Position
                local targetPosition=targetRoot.Position
                local delta=targetPosition-myPosition
                local distance=delta and delta.Magnitude or 0

                if distance<=TELEPORT_ARRIVE_DISTANCE then
                    TeleportWalking=false
                    TeleportWalkTarget=nil
                    ShowTeleportToast("Arrived at "..(target.DisplayName or target.Name))
                    UpdateTeleportStatusLine()
                    break
                end

                local humanoid=GetHumanoid()
                if humanoid then
                    pcall(function()
                        humanoid:MoveTo(targetPosition)
                    end)
                end
                task.wait(0.1)
            end
        end
    end)
end

------------------------------------------------------------
-- QUICK TELEPORT ACTIONS
------------------------------------------------------------

local function TeleportToSpawn()
    if unloading then return end
    local myRoot=GetTeleportRoot(Player)
    if not myRoot then
        ShowTeleportToast("Your character is not spawned yet")
        return
    end

    local spawnLocation=nil
    pcall(function()
        spawnLocation=workspace:FindFirstChildOfClass("SpawnLocation")
    end)

    if not spawnLocation or not spawnLocation.Position then
        ShowTeleportToast("This map has no spawn location")
        return
    end

    local ok=pcall(function()
        myRoot.CFrame=spawnLocation.CFrame*CFrame.new(0,4,0)
    end)

    if ok then
        ShowTeleportToast("Teleported to spawn")
    else
        ShowTeleportToast("Spawn teleport was blocked by the game")
    end
end

local function SaveTeleportWaypoint()
    if unloading then return end
    local myRoot=GetTeleportRoot(Player)
    if not myRoot then
        ShowTeleportToast("Your character is not spawned yet")
        return
    end
    TeleportSavedWaypoint=myRoot.CFrame
    ShowTeleportToast("Spot saved: "..FormatTeleportPosition(TeleportSavedWaypoint))
    UpdateTeleportStatusLine()
end

local function ReturnToTeleportWaypoint()
    if unloading then return end
    if not TeleportSavedWaypoint then
        ShowTeleportToast("No saved spot yet")
        return
    end
    local myRoot=GetTeleportRoot(Player)
    if not myRoot then
        ShowTeleportToast("Your character is not spawned yet")
        return
    end
    local ok=pcall(function()
        myRoot.CFrame=TeleportSavedWaypoint
    end)
    if ok then
        ShowTeleportToast("Returned to your saved spot")
    else
        ShowTeleportToast("Return was blocked by the game")
    end
end

local function TeleportToRandomPlayer()
    if unloading then return end
    local candidates={}
    for _,plr in ipairs(Players:GetPlayers()) do
        if plr~=Player and plr.Parent and GetTeleportRoot(plr) then
            table.insert(candidates,plr)
        end
    end
    if #candidates==0 then
        ShowTeleportToast("No players with characters to jump to")
        return
    end
    local pick=candidates[math.random(1,#candidates)]
    TeleportToPlayer(pick)
end

-- keeps the selected player's row lit across every list rebuild
local function RefreshTeleportRowSelection()
    for _,entry in ipairs(TeleportRows) do
        if entry.SetSelected then
            entry.SetSelected(entry.Player==TeleportSelected and true or false)
        end
    end
end

local function TeleportSelectPlayer(plr)
    if not IsTeleportTargetValid(plr) then return end
    TeleportSelected=plr
    UpdateTeleportViewPanel()
    RefreshTeleportRowSelection()
end

------------------------------------------------------------
-- PLAYER LIST (rows rebuilt on every refresh)
------------------------------------------------------------

local function CreateTeleportRow(plr,index)
    local row=RegisterTeleportObject(Create("Frame",{
        Name="TeleportPlayerRow",
        Size=UDim2.new(1,-6,0,36),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0,
        LayoutOrder=index
    },TeleportPlayerList))
    Round(row,7)
    local rowStroke=RegisterTeleportObject(Stroke(row,CurrentTheme.Accent,0.8,1))

    local monogram=RegisterTeleportObject(Create("TextLabel",{
        Name="TeleportRowMonogram",
        Position=UDim2.fromOffset(6,5),
        Size=UDim2.fromOffset(26,26),
        BackgroundColor3=CurrentTheme.Background,
        BorderSizePixel=0,
        Text=string.upper(string.sub(tostring(plr.DisplayName or plr.Name or "?"),1,1)),
        TextColor3=CurrentTheme.Accent,
        TextSize=12,
        Font=Enum.Font.GothamBold
    },row))
    Round(monogram,100)

    local nameLabel=RegisterTeleportObject(Create("TextLabel",{
        Name="TeleportRowName",
        Position=UDim2.fromOffset(40,4),
        Size=UDim2.new(1,-280,0,14),
        BackgroundTransparency=1,
        Text=tostring(plr.DisplayName or plr.Name or "?"),
        TextColor3=CurrentTheme.Text,
        TextSize=10,
        Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd
    },row))

    local subLabel=RegisterTeleportObject(Create("TextLabel",{
        Name="TeleportRowSub",
        Position=UDim2.fromOffset(40,20),
        Size=UDim2.new(1,-280,0,12),
        BackgroundTransparency=1,
        Text="@...",
        TextColor3=CurrentTheme.Muted,
        TextSize=8,
        Font=Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd
    },row))
    subLabel:SetAttribute("MutedText",true)

    -- clicking a player's row selects them (VIEW PLAYER panel opens)
    local selectButton=RegisterTeleportObject(Create("TextButton",{
        Name="TeleportRowSelect",
        Position=UDim2.fromOffset(40,2),
        Size=UDim2.new(1,-280,0,32),
        BackgroundTransparency=1,
        Text="",
        AutoButtonColor=false
    },row))
    selectButton.Activated:Connect(function()
        TeleportSelectPlayer(plr)
    end)

    -- action buttons are anchored to the right edge so they can never be
    -- pushed off the row (the old VIEW button sat past the edge and got
    -- clipped — that is fixed here)
    local tpButton=CreateTeleportButton(row,UDim2.new(1,-108,0,5),44,26,"TP",true,"TeleportRowTP")
    local walkButton=CreateTeleportButton(row,UDim2.new(1,-58,0,5),44,26,"WALK",false,"TeleportRowWalk")
    local viewButton=CreateTeleportButton(row,UDim2.new(1,-8,0,5),44,26,"VIEW",false,"TeleportRowView")
    tpButton.AnchorPoint=Vector2.new(1,0)
    walkButton.AnchorPoint=Vector2.new(1,0)
    viewButton.AnchorPoint=Vector2.new(1,0)

    tpButton.Activated:Connect(function()
        TeleportSelectPlayer(plr)
        TeleportToPlayer(plr)
    end)
    walkButton.Activated:Connect(function()
        WalkToPlayer(plr)
    end)
    viewButton.Activated:Connect(function()
        TeleportSelectPlayer(plr)
        ViewPlayerNow(plr)
    end)

    row.MouseEnter:Connect(function()
        if not unloading then
            Tween(row,{BackgroundColor3=CurrentTheme.PanelLight},0.15)
        end
    end)
    row.MouseLeave:Connect(function()
        if not unloading then
            if TeleportSelected==plr then
                Tween(row,{BackgroundColor3=CurrentTheme.PanelLight},0.15)
            else
                Tween(row,{BackgroundColor3=CurrentTheme.Panel},0.15)
            end
        end
    end)

    local distance=GetTeleportDistance(plr)
    subLabel.Text="@"..tostring(plr.Name or "?").."  •  "..(distance~=nil and (tostring(distance).."m") or "no character")

    local entry={Frame=row,Sub=subLabel,Monogram=monogram,NameLabel=nameLabel,Stroke=rowStroke,Player=plr}

    -- selection highlight: the selected row lights up across rebuilds
    function entry.SetSelected(selected)
        if not (row and row.Parent) then return end
        if selected then
            row.BackgroundColor3=CurrentTheme.PanelLight
            rowStroke.Transparency=0.25
            monogram.BackgroundColor3=UIAccent:Lerp(Color3.new(0,0,0),0.25)
            monogram.TextColor3=CurrentTheme.Text
            nameLabel.TextColor3=UIAccent
        else
            row.BackgroundColor3=CurrentTheme.Panel
            rowStroke.Transparency=0.8
            monogram.BackgroundColor3=CurrentTheme.Background
            monogram.TextColor3=CurrentTheme.Accent
            nameLabel.TextColor3=CurrentTheme.Text
        end
    end

    table.insert(TeleportRows,entry)
    return entry
end

local function UpdateTeleportDistances()
    for _,entry in ipairs(TeleportRows) do
        local plr=entry.Player
        if entry.Sub and entry.Sub.Parent and plr and plr.Parent then
            local distance=GetTeleportDistance(plr)
            if distance~=nil then
                entry.Sub.Text="@"..tostring(plr.Name or "?").."  •  "..tostring(distance).."m"
            else
                entry.Sub.Text="@"..tostring(plr.Name or "?").."  •  no character"
            end
        end
    end
    if TeleportSelected and IsTeleportTargetValid(TeleportSelected) then
        UpdateTeleportViewPanel()
    end
end

local function RefreshTeleportPlayers()
    if unloading or not TeleportPage.Parent then return end

    -- retire the old rows (the layout itself survives)
    for _,entry in ipairs(TeleportRows) do
        if entry.Frame and entry.Frame.Parent then
            entry.Frame:Destroy()
        end
    end
    for i=#TeleportRows,1,-1 do
        TeleportRows[i]=nil
    end

    -- purge destroyed objects out of the theme registry so it never
    -- grows stale between refreshes
    local aliveObjects={}
    for _,object in ipairs(TeleportThemeObjects) do
        if object and object.Parent then
            table.insert(aliveObjects,object)
        end
    end
    TeleportThemeObjects=aliveObjects

    -- live feed: everyone in the server right now, no typing required.
    -- players mid-removal are dropped immediately so leaving players
    -- never linger in the list (that is what bugged the old system)
    local candidates={}
    for _,plr in ipairs(Players:GetPlayers()) do
        if plr~=Player and plr.Parent and not TeleportPendingLeaves[plr] then
            table.insert(candidates,plr)
        end
    end

    table.sort(candidates,function(a,b)
        local distanceA=GetTeleportDistance(a) or math.huge
        local distanceB=GetTeleportDistance(b) or math.huge
        if distanceA~=distanceB then
            return distanceA<distanceB
        end
        return string.lower(tostring(a.DisplayName or a.Name or ""))<string.lower(tostring(b.DisplayName or b.Name or ""))
    end)

    for index,plr in ipairs(candidates) do
        CreateTeleportRow(plr,index)
    end

    if TeleportEmptyLabel and TeleportEmptyLabel.Parent then
        if #candidates==0 then
            TeleportEmptyLabel.Text="You are the only player in this server."
            TeleportEmptyLabel.Visible=true
        else
            TeleportEmptyLabel.Visible=false
        end
    end

    local total=#Players:GetPlayers()
    if TeleportPlayerPill and TeleportPlayerPill.Parent then
        TeleportPlayerPill.Text="●  "..total..(total==1 and " PLAYER" or " PLAYERS")
    end
    if TeleportLivePill and TeleportLivePill.Parent then
        TeleportLivePill.Text="● LIVE — "..#candidates..(#candidates==1 and " OTHER" or " OTHERS")
    end

    -- release pending-leave markers once the player object is truly gone
    for pending in pairs(TeleportPendingLeaves) do
        if not pending or not pending.Parent then
            TeleportPendingLeaves[pending]=nil
        end
    end

    if TeleportSelected and not IsTeleportTargetValid(TeleportSelected) then
        TeleportSelected=nil
    end
    UpdateTeleportViewPanel()
    UpdateTeleportDistances()
    RefreshTeleportRowSelection()
end

------------------------------------------------------------
-- WIRING (buttons, events, live loops)
------------------------------------------------------------

-- live feed: one queued rebuild per frame, so join/leave bursts never
-- double-build the list and it always matches the server exactly
local TeleportRefreshQueued=false
local function QueueTeleportRefresh(feedKind,feedName)
    if unloading then return end

    -- join / leave announcements only while the teleport tab is on screen
    if TeleportPage.Visible then
        local who=tostring(feedName or "A player")
        if feedKind=="join" then
            ShowTeleportToast(who.." joined — player list updated")
        elseif feedKind=="leave" then
            ShowTeleportToast(who.." left — player list updated")
        end
    end

    if TeleportRefreshQueued then return end
    TeleportRefreshQueued=true
    task.defer(function()
        TeleportRefreshQueued=false
        RefreshTeleportPlayers()
    end)
end

TeleportViewViewButton.Activated:Connect(function()
    if IsTeleportTargetValid(TeleportSelected) then
        ViewPlayerNow(TeleportSelected)
    end
end)

TeleportViewResetButton.Activated:Connect(function()
    ResetTeleportCamera()
end)

TeleportViewTeleportButton.Activated:Connect(function()
    if IsTeleportTargetValid(TeleportSelected) then
        TeleportToPlayer(TeleportSelected)
    end
end)

TeleportViewWalkButton.Activated:Connect(function()
    if IsTeleportTargetValid(TeleportSelected) then
        WalkToPlayer(TeleportSelected)
    end
end)

TeleportSpawnButton.Activated:Connect(function()
    TeleportToSpawn()
end)

TeleportSaveButton.Activated:Connect(function()
    SaveTeleportWaypoint()
end)

TeleportReturnButton.Activated:Connect(function()
    ReturnToTeleportWaypoint()
end)

TeleportRandomButton.Activated:Connect(function()
    TeleportToRandomPlayer()
end)

------------------------------------------------------------
-- CLICK TELEPORT ENGINE (toggle + raycast warp)
------------------------------------------------------------

local function SpawnClickTeleportMarker(position)
    -- a quick accent ring that fades where you clicked (local only)
    pcall(function()
        local marker=Instance.new("Part")
        marker.Name="BubbaClickTPMarker"
        marker.Anchored=true
        marker.CanCollide=false
        marker.CanQuery=false
        marker.CanTouch=false
        marker.CastShadow=false
        marker.Material=Enum.Material.Neon
        marker.Shape=Enum.PartType.Cylinder
        marker.Size=Vector3.new(0.3,10,10)
        marker.CFrame=CFrame.new(position+Vector3.new(0,0.2,0))*CFrame.Angles(0,0,math.rad(90))
        marker.Color=CurrentTheme.Accent
        marker.Transparency=0.2
        marker.Parent=workspace

        Tween(marker,{Transparency=1,Size=Vector3.new(0.3,2.5,2.5)},0.45)
        task.delay(0.5,function()
            if marker and marker.Parent then
                marker:Destroy()
            end
        end)
    end)
end

local function UpdateClickTeleportStatus()
    if TeleportClickStatus and TeleportClickStatus.Parent then
        if ClickTeleportOn then
            TeleportClickStatus.Text="ON — click the map to teleport there. Clicks on this menu are ignored."
            TeleportClickStatus.TextColor3=UIAccent
        else
            TeleportClickStatus.Text="OFF — click warping is disabled. Toggle it on to use it."
            TeleportClickStatus.TextColor3=CurrentTheme.Muted
        end
    end
end

local function SetClickTeleport(enabled,announce)
    ClickTeleportOn=enabled and true or false
    SetTeleportButtonAccent(TeleportClickToggle,ClickTeleportOn)
    TeleportClickToggle.Text=ClickTeleportOn and "ENABLED" or "DISABLED"
    UpdateClickTeleportStatus()
    if announce then
        if ClickTeleportOn then
            ShowTeleportToast("Click teleport ON — click anywhere to warp")
        else
            ShowTeleportToast("Click teleport OFF")
        end
    end
end

TeleportClickToggle.MouseButton1Click:Connect(function()
    if unloading then return end
    SetClickTeleport(not ClickTeleportOn,true)
end)

UIS.InputBegan:Connect(function(input,gameProcessed)
    if unloading or not ClickTeleportOn then return end
    -- clicks that land on this menu (or any Roblox UI) never teleport
    if gameProcessed then return end

    local inputType=input.UserInputType
    if inputType~=Enum.UserInputType.MouseButton1 and inputType~=Enum.UserInputType.Touch then
        return
    end

    task.defer(function()
        if unloading or not ClickTeleportOn then return end

        local camera=workspace.CurrentCamera
        local myRoot=GetTeleportRoot(Player)
        if not camera then
            ShowTeleportToast("Camera is unavailable right now")
            return
        end
        if not myRoot then
            ShowTeleportToast("Your character is not spawned yet")
            return
        end

        local rayOrigin=nil
        local rayDirection=nil
        local rayOk=pcall(function()
            local unitRay=camera:ViewportPointToRay(input.Position.X,input.Position.Y)
            rayOrigin=unitRay.Origin
            rayDirection=unitRay.Direction*1200
        end)
        if not rayOk or not rayOrigin or not rayDirection then
            return
        end

        -- ray through every character (yours included) so clicks always
        -- land on the world itself, never on a player's body
        local filter={myRoot}
        pcall(function()
            local character=Player.Character
            if character then
                table.insert(filter,character)
            end
            for _,otherPlayer in ipairs(Players:GetPlayers()) do
                if otherPlayer~=Player and otherPlayer.Character then
                    table.insert(filter,otherPlayer.Character)
                end
            end
        end)

        local result=nil
        local raycastOk=pcall(function()
            local raycastParams=RaycastParams.new()
            raycastParams.FilterType=Enum.RaycastFilterType.Exclude
            raycastParams.FilterDescendantsInstances=filter
            raycastParams.IgnoreWater=false
            result=workspace:Raycast(rayOrigin,rayDirection,raycastParams)
        end)

        if not raycastOk then
            ShowTeleportToast("Click teleport was blocked by the game")
            return
        end
        if not result or not result.Position then
            ShowTeleportToast("Nothing to teleport to there — aim at the map")
            return
        end

        local hitPosition=result.Position
        local okSet=pcall(function()
            local keepFacing=myRoot.CFrame.Rotation
            myRoot.CFrame=CFrame.new(hitPosition+Vector3.new(0,3,0))*keepFacing
        end)

        if okSet then
            SpawnClickTeleportMarker(hitPosition)
            ShowTeleportToast("Click teleported to "..FormatTeleportPosition(CFrame.new(hitPosition)))
        else
            ShowTeleportToast("Click teleport was blocked by the game")
        end
    end)
end)

Players.PlayerAdded:Connect(function(plr)
    if unloading then return end
    QueueTeleportRefresh("join",plr and (plr.DisplayName or plr.Name))
end)

Players.PlayerRemoving:Connect(function(plr)
    if unloading then return end

    -- mark them as leaving so the very next rebuild drops them instantly
    -- (GetPlayers still lists them for a moment after this event fires)
    if plr then
        TeleportPendingLeaves[plr]=true
    end

    -- queue the generic "left the server" toast first so any more
    -- specific toast below (e.g. view ended) shows on top of it
    QueueTeleportRefresh("leave",plr and (plr.DisplayName or plr.Name))

    -- release every system holding the leaving player so nothing ever
    -- acts on a dead reference (selection, viewing, walking)
    if TeleportSelected==plr then
        TeleportSelected=nil
        UpdateTeleportViewPanel()
    end
    if TeleportViewing==plr then
        TeleportViewing=nil
        RestoreTeleportCamera()
        UpdateTeleportViewPanel()
        ShowTeleportToast("View ended — the player left")
    end
    if TeleportWalkTarget==plr then
        TeleportWalking=false
        TeleportWalkTarget=nil
        UpdateTeleportStatusLine()
    end
end)

TeleportPage:GetPropertyChangedSignal("Visible"):Connect(function()
    if TeleportPage.Visible and not unloading then
        RefreshTeleportPlayers()
    end
end)

-- keep distances + status live while the tab is open
task.spawn(function()
    while ScreenGui.Parent and not unloading do
        if TeleportPage.Visible then
            UpdateTeleportDistances()
            UpdateTeleportStatusLine()
        end
        task.wait(1)
    end
end)

-- camera safety: if Bubba unloads while you are viewing someone, hand
-- the camera back to your own character before the ui dies
RunService.RenderStepped:Connect(function()
    if unloading and TeleportViewing then
        TeleportViewing=nil
        RestoreTeleportCamera()
    end
end)

-- final safety net: if the hub is destroyed mid-view, hand the
-- camera back before the ui dies
ScreenGui.Destroying:Connect(function()
    TeleportWalking=false
    TeleportWalkTarget=nil
    ClickTeleportOn=false
    if TeleportViewing then
        TeleportViewing=nil
        RestoreTeleportCamera()
    end
end)

------------------------------------------------------------
-- TELEPORT THEME SYNC (chained onto the master theme pipeline)
------------------------------------------------------------

local function UpdateTeleportTheme(theme)
    if TeleportScroll and TeleportScroll.Parent then
        TeleportScroll.ScrollBarImageColor3=theme.Accent
    end
    if TeleportPlayerList and TeleportPlayerList.Parent then
        TeleportPlayerList.ScrollBarImageColor3=theme.Accent
    end

    if TeleportTitle then TeleportTitle.TextColor3=theme.Text end
    if TeleportSubtitle then TeleportSubtitle.TextColor3=theme.Muted end

    if TeleportToast and TeleportToast.Parent then
        TeleportToast.BackgroundColor3=theme.PanelLight
        TeleportToastStroke.Color=theme.Accent
        TeleportToastBar.BackgroundColor3=theme.Accent
        TeleportToastLabel.TextColor3=theme.Text
    end

    -- restyle everything registered, and purge dead rows while we walk
    local alive={}
    for _,object in ipairs(TeleportThemeObjects) do
        if object and object.Parent then
            table.insert(alive,object)
            if object:IsA("Frame") then
                if object.Name=="TeleportPlayersSection" or object.Name=="TeleportViewSection" or object.Name=="TeleportQuickSection" or object.Name=="TeleportClickSection" then
                    object.BackgroundColor3=theme.PanelLight
                elseif object.Name=="TeleportPlayerRow" then
                    object.BackgroundColor3=theme.Panel
                elseif object.Name=="TeleportClickRow" then
                    object.BackgroundColor3=theme.Background
                end
            elseif object:IsA("TextLabel") then
                if object.Name=="TeleportRowMonogram" or object.Name=="TeleportViewMonogram" then
                    object.BackgroundColor3=theme.Background
                    object.TextColor3=theme.Accent
                else
                    object.TextColor3=object:GetAttribute("MutedText") and theme.Muted or theme.Text
                end
            elseif object:IsA("TextButton") then
                if object:GetAttribute("TeleportAccentButton") then
                    object.BackgroundColor3=theme.Accent:Lerp(Color3.new(0,0,0),0.45)
                else
                    object.BackgroundColor3=ButtonColor()
                end
                object.TextColor3=theme.Text
            elseif object:IsA("TextBox") then
                object.BackgroundColor3=theme.Background
                object.TextColor3=theme.Text
                object.PlaceholderColor3=theme.Muted
            elseif object:IsA("UIStroke") then
                object.Color=theme.Accent
            end
        end
    end
    TeleportThemeObjects=alive

    -- accent overrides that the generic pass above would stomp: pills,
    -- the viewing badge, and the quick-teleport status line
    if TeleportPlayerPill then TeleportPlayerPill.TextColor3=theme.Accent end
    if TeleportLivePill then TeleportLivePill.TextColor3=theme.Accent end
    if TeleportViewStatus then TeleportViewStatus.TextColor3=theme.Accent end
    if TeleportStatusLine and TeleportStatusLine.Parent then
        TeleportStatusLine.TextColor3=TeleportWalking and theme.Accent or theme.Muted
    end

    -- re-apply the row selection highlight + click status on top of the
    -- fresh colors
    RefreshTeleportRowSelection()
    UpdateClickTeleportStatus()
end

local BaseApplyThemeTeleport=ApplyTheme
ApplyTheme=function(theme)
    BaseApplyThemeTeleport(theme)
    UpdateTeleportTheme(theme)
end

-- build the first live list immediately so the tab is ready the moment
-- it is clicked
RefreshTeleportPlayers()
UpdateTeleportStatusLine()

end)

if not TeleportBuildOk then
    warn("[BUBBA TELEPORT TAB ERROR]:",TeleportBuildError)
end

local dragStart
local startPosition

Header.InputBegan:Connect(function(input)
    if unloading then return end
    if input.UserInputType==Enum.UserInputType.MouseButton1
        or input.UserInputType==Enum.UserInputType.Touch then

        dragging=true
        dragStart=input.Position
        startPosition=Main.Position

        input.Changed:Connect(function()
            if input.UserInputState==Enum.UserInputState.End then
                dragging=false
            end
        end)
    end
end)

UIS.InputChanged:Connect(function(input)
    if dragging and not unloading then
        if input.UserInputType==Enum.UserInputType.MouseMovement
            or input.UserInputType==Enum.UserInputType.Touch then

            local delta=input.Position-dragStart
            Main.Position=UDim2.new(
                startPosition.X.Scale,
                startPosition.X.Offset+delta.X,
                startPosition.Y.Scale,
                startPosition.Y.Offset+delta.Y
            )
        end
    end
end)

ResizeHandle=Create("TextButton",{
    Name="ResizeHandle",
    AnchorPoint=Vector2.new(1,1),
    Position=UDim2.new(1,-5,1,-5),
    Size=UDim2.fromOffset(23,23),
    BackgroundColor3=CurrentTheme.PanelLight,
    BorderSizePixel=0,
    Text="◢",
    TextColor3=CurrentTheme.Accent,
    TextSize=16,
    Font=Enum.Font.GothamBold,
    AutoButtonColor=false,
    ZIndex=5
},Main)
Round(ResizeHandle,6)

ResizeHandleStroke=Stroke(ResizeHandle,CurrentTheme.Accent,0.35)

local resizeStart
local originalSize

ResizeHandle.InputBegan:Connect(function(input)
    if unloading then return end
    if input.UserInputType==Enum.UserInputType.MouseButton1
        or input.UserInputType==Enum.UserInputType.Touch then

        resizing=true
        resizeStart=input.Position
        originalSize=Main.AbsoluteSize

        input.Changed:Connect(function()
            if input.UserInputState==Enum.UserInputState.End then
                resizing=false
            end
        end)
    end
end)

UIS.InputChanged:Connect(function(input)
    if resizing and not unloading then
        if input.UserInputType==Enum.UserInputType.MouseMovement
            or input.UserInputType==Enum.UserInputType.Touch then

            local delta=input.Position-resizeStart
            local width=math.clamp(originalSize.X+delta.X,MIN_WIDTH,MAX_WIDTH)
            local height=math.clamp(originalSize.Y+delta.Y,MIN_HEIGHT,MAX_HEIGHT)
            Main.Size=UDim2.fromOffset(width,height)
        end
    end
end)

UIS.InputEnded:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1
        or input.UserInputType==Enum.UserInputType.Touch then
        resizing=false
        dragging=false
    end
end)

--========================================================
-- MM2 TAB | MURDER MYSTERY 2 CONTROL DECK (SYSTEM REROUTE)
-- Every button now routes through one working engine:
--   * weapons   -> tool:Activate() at point blank + the game's own
--                  discovered damage/shoot remotes, fired with the victim
--   * fling     -> spin-ram on our own physics (the impulse replicates)
--                  + a direct velocity shove for Studio/non-FE tests
--   * coins     -> deep map scan, teleport-touch pickup, sweeps the whole
--                  map until the bag is full (stat stall detection)
--   * survival  -> health-lock god + stepped noclip + velocity fly
-- Legit LocalScript APIs only, tuned for testing your own MM2 build.
-- bottom-right "MM2 DETECTED" toast (own code; the game
-- detection system itself is untouched -- we only read it)
--========================================================
do
        -- ============ STATE ============
        MM2On={
                AutoFarm=false, AutoGrabGun=false, DodgeKnives=false,
                AutoEndRound=false, TrollTarget=false, LoopTarget=false,
                KillAura=false, SilentAim=false, AutoShoot=false,
                Fly=false, Noclip=false, God=false, RainbowBody=false,
                SpinSelf=false, Disco=false, FakeLag=false, Earthquake=false,
        }
        MM2Vals={FarmMode="NEAREST", AuraRange=14, WalkSpeed=16, JumpPower=50, FOV=70}
        MM2Target=nil
        MM2ToastShown=false
        MM2SilentConn=nil
        MM2StepConn=nil
        MM2HeartConn=nil
        MM2ThemeRefresh={}
        MM2Page=Pages.MM2

        -- engine bookkeeping
        MM2FarmState={Cache={},CacheAt=0,Coins=nil,LastProgress=0,BagFull=false,MapCleared=false}
        MM2Visited={}
        MM2GunScanAt=0
        MM2KnifeScanAt=0
        MM2HadGun=false
        MM2AuraCD={}
        MM2AuraPrune=0
        MM2RemoteCache={}
        MM2RemoteCacheAt=0
        MM2FlingBusy=false
        MM2LastGunHolder=nil
        MM2Knives={}
        MM2TouchedSpeed=false
        MM2TouchedJump=false
        MM2TouchedFOV=false
        MM2DiscoSaved=nil

        -- ============ HELPERS ============
        function MM2Pcall(fn) pcall(fn) end

        function MM2Char(plr) return plr and plr.Character end
        function MM2Root(char) return char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char.PrimaryPart) end
        function MM2Hum(char) return char and char:FindFirstChildOfClass("Humanoid") end
        function MM2MyRoot() return MM2Root(Player.Character) end

        function MM2IsKnife(n)
                n=string.lower(tostring(n or ""))
                return n:find("knife",1,true)~=nil or n:find("dagger",1,true)~=nil or n:find("cleaver",1,true)~=nil or n:find("machete",1,true)~=nil or n:find("blade",1,true)~=nil
        end
        function MM2IsGun(n)
                n=string.lower(tostring(n or ""))
                return (n:find("gun",1,true) or n:find("revolver",1,true) or n:find("pistol",1,true) or n:find("colt",1,true) or n:find("deagle",1,true) or n:find("glock",1,true) or n:find("handgun",1,true) or n:find("shotgun",1,true) or n:find("rifle",1,true) or n:find("firearm",1,true) or n:find("blaster",1,true))~=nil
        end

        function MM2HeldTool(char)
                if not char then return nil end
                for _,c in ipairs(char:GetChildren()) do
                        if c:IsA("Tool") then return c end
                end
                return nil
        end

        function MM2HasKnife(char) local t=MM2HeldTool(char) return t and MM2IsKnife(t.Name) end
        function MM2HasGun(char) local t=MM2HeldTool(char) return t and MM2IsGun(t.Name) end

        -- gun anywhere on a player (equipped or holstered in the backpack)
        function MM2HasGunDeep(plr)
                if MM2HasGun(MM2Char(plr)) then return true end
                local found=false
                MM2Pcall(function()
                        local bp=plr:FindFirstChild("Backpack")
                        if bp then
                                for _,t in ipairs(bp:GetChildren()) do
                                        if t:IsA("Tool") and MM2IsGun(t.Name) then found=true break end
                                end
                        end
                end)
                return found
        end

        -- role heuristics: attributes, leaderstats, team name, held weapon
        function MM2GetRole(plr)
                local answer=nil
                MM2Pcall(function()
                        for _,attr in ipairs({"Role","role","Team","team"}) do
                                local v=plr:GetAttribute(attr)
                                if v then answer=string.lower(tostring(v)) break end
                        end
                        if not answer then
                                local ls=plr:FindFirstChild("leaderstats")
                                if ls then
                                        for _,name in ipairs({"Role","role","Team","team"}) do
                                                local v=ls:FindFirstChild(name)
                                                if v then answer=string.lower(tostring(v.Value)) break end
                                        end
                                end
                        end
                        if not answer and plr.Team then answer=string.lower(tostring(plr.Team.Name)) end
                        if not answer then
                                local char=plr.Character
                                if MM2HasKnife(char) then answer="murderer" elseif MM2HasGun(char) then answer="sheriff" end
                        end
                end)
                if answer then
                        if answer:find("murder",1,true) or answer:find("killer",1,true) then return "Murderer" end
                        if answer:find("sheriff",1,true) or answer:find("hero",1,true) or answer:find("police",1,true) then return "Sheriff" end
                end
                return "Unknown"
        end

        -- remembers the last player seen holding a gun, so the fling works
        -- even after the sheriff drops it
        function MM2GetSheriff()
                for _,plr in ipairs(Players:GetPlayers()) do
                        if plr~=Player and MM2HasGun(MM2Char(plr)) then MM2LastGunHolder=plr end
                end
                for _,plr in ipairs(Players:GetPlayers()) do
                        if plr~=Player and MM2GetRole(plr)=="Sheriff" then return plr end
                end
                for _,plr in ipairs(Players:GetPlayers()) do
                        if plr~=Player and MM2HasGunDeep(plr) then return plr end
                end
                if MM2LastGunHolder and MM2LastGunHolder.Parent==Players then return MM2LastGunHolder end
                return nil
        end

        function MM2GetMurderer()
                for _,plr in ipairs(Players:GetPlayers()) do
                        if plr~=Player and MM2GetRole(plr)=="Murderer" then return plr end
                end
                for _,plr in ipairs(Players:GetPlayers()) do
                        if plr~=Player and MM2HasKnife(MM2Char(plr)) then return plr end
                end
                for _,plr in ipairs(Players:GetPlayers()) do
                        if plr~=Player then
                                local has=false
                                MM2Pcall(function()
                                        local bp=plr:FindFirstChild("Backpack")
                                        if bp then
                                                for _,t in ipairs(bp:GetChildren()) do
                                                        if t:IsA("Tool") and MM2IsKnife(t.Name) then has=true break end
                                                end
                                        end
                                end)
                                if has then return plr end
                        end
                end
                return nil
        end

        function MM2Alive(plr)
                local hum=MM2Hum(MM2Char(plr))
                return hum and hum.Health>0
        end

        function MM2NearestPlayer()
                local root=MM2MyRoot()
                local best,bd=nil,math.huge
                for _,plr in ipairs(Players:GetPlayers()) do
                        if plr~=Player and MM2Alive(plr) then
                                local r=MM2Root(MM2Char(plr))
                                if r and root then
                                        local d=math.huge
                                        MM2Pcall(function() d=(r.Position-root.Position).Magnitude end)
                                        if d<bd then bd=d best=plr end
                                elseif not best then
                                        best=plr
                                end
                        end
                end
                return best
        end

        -- auto-picks the closest player when a target mode flips on with
        -- nobody selected yet
        function MM2EnsureTarget()
                if MM2Target and MM2Target.Parent==Players and MM2Alive(MM2Target) then return MM2Target end
                local p=MM2NearestPlayer()
                if p then
                        MM2Target=p
                        if MM2TargetLabel then MM2TargetLabel.Text="Target: "..p.DisplayName end
                end
                return p
        end

        -- silent aim prefers the murderer, falls back to the picked target
        function MM2AimTarget()
                local m=MM2GetMurderer()
                if m and MM2Alive(m) then return m end
                if MM2Target and MM2Target.Parent==Players and MM2Alive(MM2Target) then return MM2Target end
                return nil
        end

        function MM2Dist(a,b)
                local d=math.huge
                MM2Pcall(function()
                        d=(b.Position-a.Position).Magnitude
                end)
                return d
        end

        -- ============ DAMAGE REMOTE DISCOVERY ============
        -- scans the game's own remote events for weapon-like names and
        -- caches them for 5s (reroute: kills go through the game itself)
        function MM2DamageRemotes()
                local out={}
                MM2Pcall(function()
                        local now=os.clock()
                        if not MM2RemoteCacheAt or now-MM2RemoteCacheAt>5 then
                                MM2RemoteCacheAt=now
                                MM2RemoteCache={}
                                local stores={game:GetService("ReplicatedStorage"),workspace}
                                for _,store in ipairs(stores) do
                                        for _,r in ipairs(store:GetDescendants()) do
                                                if r:IsA("RemoteEvent") then
                                                        local n=string.lower(r.Name)
                                                        if n:find("stab",1,true) or n:find("slash",1,true) or n:find("knife",1,true) or n:find("kill",1,true) or n:find("damage",1,true) or n:find("hit",1,true) or n:find("shoot",1,true) or n:find("fire",1,true) or n:find("bullet",1,true) or n:find("gun",1,true) then
                                                                table.insert(MM2RemoteCache,r)
                                                        end
                                                end
                                        end
                                end
                        end
                        for _,r in ipairs(MM2RemoteCache) do
                                if r.Parent then table.insert(out,r) end
                        end
                end)
                return out
        end

        -- ============ COMBAT ROUTES ============
        -- knife / generic weapon: teleport into blade range facing the
        -- victim, fire the game's damage remotes with the victim, then
        -- activate the held tool twice (point blank touch + activation)
        function MM2FireAt(victim)
                if not victim or unloading then return end
                local char=Player.Character
                local vRoot=MM2Root(MM2Char(victim))
                local root=MM2MyRoot()
                if not vRoot then return end
                if root then
                        MM2Pcall(function()
                                local back=root.Position-vRoot.Position
                                if back.Magnitude<0.05 then back=Vector3.new(1,0,0) end
                                root.CFrame=CFrame.lookAt(vRoot.Position+back.Unit*3.2,vRoot.Position)
                        end)
                end
                for _,r in ipairs(MM2DamageRemotes()) do
                        MM2Pcall(function() r:FireServer(victim) end)
                        MM2Pcall(function() r:FireServer(victim.Character) end)
                end
                local tool=char and MM2HeldTool(char)
                if tool then
                        MM2Pcall(function() tool:Activate() end)
                        task.delay(0.1,function()
                                if unloading then return end
                                MM2Pcall(function() if tool.Parent then tool:Activate() end end)
                        end)
                elseif root then
                        -- no weapon: last-resort direct damage (Studio / non-FE)
                        MM2Pcall(function()
                                local h=MM2Hum(MM2Char(victim))
                                if h then h:TakeDamage(1000) end
                        end)
                end
        end

        function MM2Kill(victim)
                if not victim or not MM2Alive(victim) then return end
                MM2FireAt(victim)
                task.delay(0.12,function()
                        if unloading then return end
                        if victim and MM2Alive(victim) then MM2FireAt(victim) end
                end)
        end

        -- sheriff gun: pull the gun out of the backpack, snap character and
        -- camera onto the victim, activate, and fire the shoot remotes
        function MM2Shoot(victim)
                if not victim or unloading then return end
                local char=Player.Character
                local vRoot=MM2Root(MM2Char(victim))
                if not vRoot then return end
                MM2Pcall(function()
                        if char and not MM2HasGun(char) then
                                local bp=Player:FindFirstChild("Backpack")
                                if bp then
                                        for _,t in ipairs(bp:GetChildren()) do
                                                if t:IsA("Tool") and MM2IsGun(t.Name) then
                                                        local h=MM2Hum(char)
                                                        if h then h:EquipTool(t) end
                                                        break
                                                end
                                        end
                                end
                        end
                end)
                local root=MM2MyRoot()
                if root then
                        MM2Pcall(function() root.CFrame=CFrame.lookAt(root.Position,vRoot.Position) end)
                end
                local tool=char and MM2HeldTool(char)
                if tool and MM2IsGun(tool.Name) then
                        MM2Pcall(function()
                                local cam=workspace.CurrentCamera
                                if cam then
                                        local old=cam.CFrame
                                        cam.CFrame=CFrame.lookAt(cam.CFrame.Position,vRoot.Position+Vector3.new(0,1.4,0))
                                        tool:Activate()
                                        cam.CFrame=old
                                else
                                        tool:Activate()
                                end
                        end)
                end
                for _,r in ipairs(MM2DamageRemotes()) do
                        MM2Pcall(function() r:FireServer(victim) end)
                        MM2Pcall(function() r:FireServer(vRoot.Position) end)
                end
        end

        -- fling, rerouted: the classic spin-ram. we spin OUR OWN root and
        -- ram the victim at high speed -- the collision impulse replicates
        -- through physics, so it lands even in fully-FE games. the direct
        -- velocity shove is kept as a second route for Studio / non-FE
        -- tests where we own their parts.
        function MM2FlingPlayer(victim)
                if MM2FlingBusy or unloading or not ScreenGui.Parent then return end
                local root=MM2MyRoot()
                local vRoot=MM2Root(MM2Char(victim))
                if not (root and vRoot) then MM2Notify("Target has no character to fling") return end
                MM2FlingBusy=true
                task.spawn(function()
                        for _=1,2 do
                                if unloading or not ScreenGui.Parent then break end
                                local r=MM2MyRoot()
                                local vr=MM2Root(MM2Char(victim))
                                if not (r and vr) then break end
                                MM2Pcall(function()
                                        local behind=vr.Position-vr.CFrame.LookVector*3.5+Vector3.new(0,1,0)
                                        r.CFrame=CFrame.lookAt(behind,vr.Position)
                                end)
                                MM2Pcall(function()
                                        local dir=vr.Position-r.Position
                                        if dir.Magnitude<0.05 then dir=Vector3.new(0,0,1) end
                                        r.AssemblyLinearVelocity=dir.Unit*110+Vector3.new(0,55,0)
                                        r.AssemblyAngularVelocity=Vector3.new(250000,250000,250000)
                                end)
                                MM2Pcall(function()
                                        vr.AssemblyLinearVelocity=Vector3.new(0,340,0)
                                        vr.AssemblyAngularVelocity=Vector3.new(90000,90000,90000)
                                end)
                                MM2Pcall(function()
                                        vr.Velocity=Vector3.new(0,340,0)
                                        vr.RotVelocity=Vector3.new(90000,90000,90000)
                                end)
                                task.wait(0.4)
                        end
                        MM2Pcall(function()
                                local r=MM2MyRoot()
                                if r then r.AssemblyAngularVelocity=Vector3.new() end
                        end)
                        MM2FlingBusy=false
                end)
        end

        -- ============ WORLD FINDERS ============
        -- deep coin scan: any small part named like a coin, anywhere in the
        -- map (not just workspace children / a Coins folder)
        function MM2FindCoins()
                local found={}
                MM2Pcall(function()
                        local holder=workspace:FindFirstChild("Coins") or workspace:FindFirstChild("coins")
                        local list={}
                        if holder then
                                for _,c in ipairs(holder:GetChildren()) do table.insert(list,c) end
                                for _,c in ipairs(holder:GetDescendants()) do table.insert(list,c) end
                        else
                                for _,c in ipairs(workspace:GetDescendants()) do table.insert(list,c) end
                        end
                        for _,c in ipairs(list) do
                                if c:IsA("BasePart") then
                                        local n=string.lower(c.Name)
                                        local pn=c.Parent and string.lower(c.Parent.Name) or ""
                                        local named=n:find("coin",1,true) or n:find("cash",1,true) or n:find("money",1,true) or n:find("gold",1,true)
                                        local parented=(c.Parent and c.Parent~=workspace) and (pn:find("coin",1,true) or pn:find("cash",1,true) or pn:find("money",1,true))
                                        if named or parented then
                                                local sz=c.Size
                                                if sz.X<10 and sz.Y<10 and sz.Z<10 then
                                                        table.insert(found,c)
                                                end
                                        end
                                end
                        end
                end)
                return found
        end

        -- coin balance (leaderstats / attribute) for bag-full detection
        function MM2CoinCount()
                local n=nil
                MM2Pcall(function()
                        local ls=Player:FindFirstChild("leaderstats")
                        if ls then
                                for _,nm in ipairs({"Coins","Coin","CoinsCollected","Cash","Money"}) do
                                        local v=ls:FindFirstChild(nm)
                                        if v and type(v.Value)=="number" then n=v.Value break end
                                end
                        end
                        if not n then
                                for _,nm in ipairs({"Coins","Coin","CoinsCollected","Cash"}) do
                                        local a=Player:GetAttribute(nm)
                                        if type(a)=="number" then n=a break end
                                end
                        end
                end)
                return n
        end

        -- dropped gun search: a gun Tool anywhere in workspace (or a part
        -- named like a gun)
        function MM2FindGun()
                local best,tool
                MM2Pcall(function()
                        for _,d in ipairs(workspace:GetDescendants()) do
                                if not best then
                                        if d:IsA("Tool") and MM2IsGun(d.Name) then
                                                tool=d
                                                best=d:FindFirstChild("Handle") or d:FindFirstChildWhichIsA("BasePart")
                                        elseif d:IsA("BasePart") and MM2IsGun(d.Name) then
                                                best=d
                                        end
                                end
                        end
                end)
                return best,tool
        end

        function MM2LobbySpawn()
                local found
                MM2Pcall(function()
                        local lobby=workspace:FindFirstChild("Lobby") or workspace:FindFirstChild("lobby")
                        if lobby then
                                if lobby:IsA("BasePart") then found=lobby return end
                                for _,d in ipairs(lobby:GetDescendants()) do
                                        if d:IsA("SpawnLocation") then found=d return end
                                end
                                for _,d in ipairs(lobby:GetDescendants()) do
                                        if d:IsA("BasePart") and string.lower(d.Name):find("spawn",1,true) then found=d return end
                                end
                                for _,d in ipairs(lobby:GetDescendants()) do
                                        if d:IsA("BasePart") then found=d return end
                                end
                                if lobby:IsA("Model") then found=lobby end
                        end
                        if not found then
                                for _,d in ipairs(workspace:GetChildren()) do
                                        if d:IsA("SpawnLocation") then found=d break end
                                end
                        end
                end)
                return found
        end

        function MM2MapSpawn()
                local found
                MM2Pcall(function()
                        local map=workspace:FindFirstChild("Map") or workspace:FindFirstChild("map")
                        if map then
                                if map:IsA("BasePart") then found=map return end
                                for _,d in ipairs(map:GetDescendants()) do
                                        if d:IsA("SpawnLocation") then found=d return end
                                end
                                for _,d in ipairs(map:GetDescendants()) do
                                        if d:IsA("BasePart") and string.lower(d.Name):find("spawn",1,true) then found=d return end
                                end
                                for _,d in ipairs(map:GetDescendants()) do
                                        if d:IsA("BasePart") then found=d return end
                                end
                                if map:IsA("Model") then found=map end
                        else
                                -- no Map folder: warp to the biggest model
                                local best,bv=nil,0
                                for _,m in ipairs(workspace:GetChildren()) do
                                        if m:IsA("Model") and not m:FindFirstChildOfClass("Humanoid") then
                                                local sz=0
                                                MM2Pcall(function() sz=m:GetExtentsSize().Magnitude end)
                                                if sz>bv then bv=sz best=m end
                                        end
                                end
                                if best then
                                        for _,d in ipairs(best:GetDescendants()) do
                                                if d:IsA("SpawnLocation") then found=d break end
                                        end
                                        found=found or best.PrimaryPart or best
                                end
                        end
                end)
                return found
        end

        function MM2WarpTo(target)
                local root=MM2MyRoot()
                if not (target and root) then return false end
                local ok=false
                MM2Pcall(function()
                        if target:IsA("BasePart") then
                                root.CFrame=target.CFrame+Vector3.new(0,4,0)
                                ok=true
                        elseif target:IsA("Model") then
                                local pv=target:GetPivot()
                                root.CFrame=pv+Vector3.new(0,4,0)
                                ok=true
                        end
                end)
                return ok
        end

        function MM2EndRound()
                MM2Pcall(function()
                        local stores={game:GetService("ReplicatedStorage"),workspace}
                        for _,store in ipairs(stores) do
                                for _,r in ipairs(store:GetDescendants()) do
                                        local n=string.lower(r.Name)
                                        if r:IsA("RemoteEvent") and (n:find("endround",1,true) or n:find("roundend",1,true) or n:find("endgame",1,true) or n:find("gameend",1,true) or n:find("forceend",1,true) or n:find("roundover",1,true) or n:find("skipround",1,true) or n:find("newround",1,true)) then
                                                MM2Pcall(function() r:FireServer() end)
                                                MM2Pcall(function() r:FireServer(true) end)
                                        end
                                        if r:IsA("IntValue") and (n:find("roundtime",1,true) or n:find("timeleft",1,true) or n:find("timer",1,true)) then
                                                r.Value=0
                                        end
                                        if r:IsA("BoolValue") and (n:find("roundactive",1,true) or n:find("inround",1,true) or n:find("gameactive",1,true) or n:find("running",1,true)) then
                                                r.Value=false
                                        end
                                        if r:IsA("StringValue") and n:find("status",1,true) then
                                                r.Value="Ended"
                                        end
                                end
                        end
                end)
        end

        -- thrown knife tracker for the dodge system (workspace-level parts
        -- named like a knife; refreshed periodically as well)
        MM2Pcall(function()
                workspace.ChildAdded:Connect(function(c)
                        if c:IsA("BasePart") and MM2IsKnife(c.Name) then
                                table.insert(MM2Knives,c)
                        end
                end)
        end)

        -- ============ MM2 DETECTION (read-only; detection system untouched) ============
        function MM2IsMM2()
                if game.PlaceId==142823291 then return true end
                local name=""
                MM2Pcall(function() name=string.lower(tostring(DetectedGame.Name or "")) end)
                if name:find("murder mystery",1,true) or name=="mm2" then return true end
                local sig=false
                MM2Pcall(function()
                        local lobby=workspace:FindFirstChild("Lobby") or workspace:FindFirstChild("lobby")
                        local knife=workspace:FindFirstChild("Knife") or workspace:FindFirstChild("knife")
                        local gun=workspace:FindFirstChild("Gun") or workspace:FindFirstChild("gun")
                        sig=(lobby~=nil) and (knife~=nil or gun~=nil)
                end)
                return sig
        end

        -- ============ UI BUILD ============
        Create("TextLabel",{
                Position=UDim2.fromOffset(20,12),
                Size=UDim2.new(1,-40,0,25),
                BackgroundTransparency=1,
                Text="Murder Mystery 2",
                TextColor3=CurrentTheme.Text,
                TextSize=18,
                Font=Enum.Font.GothamBold,
                TextXAlignment=Enum.TextXAlignment.Left
        },MM2Page)

        Create("TextLabel",{
                Position=UDim2.fromOffset(21,37),
                Size=UDim2.new(1,-42,0,18),
                BackgroundTransparency=1,
                Text="Farm, targets, roles and chaos for the knife round.",
                TextColor3=CurrentTheme.Muted,
                TextSize=10,
                Font=Enum.Font.Gotham,
                TextXAlignment=Enum.TextXAlignment.Left
        },MM2Page)

        MM2Pill=Create("TextLabel",{
                Name="MM2Pill",
                AnchorPoint=Vector2.new(1,0),
                Position=UDim2.new(1,-20,0,16),
                Size=UDim2.fromOffset(190,16),
                BackgroundTransparency=1,
                Text="●  WAITING FOR MM2...",
                TextColor3=CurrentTheme.Muted,
                TextSize=9,
                Font=Enum.Font.GothamBold,
                TextXAlignment=Enum.TextXAlignment.Right
        },MM2Page)
        MM2Pill:SetAttribute("MutedText",true)
        MM2PillDetected=false
        task.spawn(function()
                while ScreenGui.Parent and not unloading do
                        task.wait(1)
                        if MM2Pill and MM2Pill.Parent and not MM2PillDetected and MM2IsMM2() then
                                MM2PillDetected=true
                                MM2Pill.Text="●  MM2 DETECTED"
                                MM2Pill.TextColor3=UIAccent
                                MM2Pill:SetAttribute("MutedText",false)
                        end
                end
        end)
        MM2Scroll=Create("ScrollingFrame",{
                Name="MM2Scroll",
                Position=UDim2.fromOffset(20,65),
                Size=UDim2.new(1,-40,1,-78),
                BackgroundTransparency=1,
                BorderSizePixel=0,
                ScrollBarThickness=3,
                ScrollBarImageColor3=UIAccent,
                ScrollingDirection=Enum.ScrollingDirection.Y,
                CanvasSize=UDim2.new(0,0,0,1382),
                AutomaticCanvasSize=Enum.AutomaticSize.None
        },MM2Page)
        MM2Scroll.ScrollBarImageTransparency=0.15

        MM2Panels={} MM2Strokes={} MM2MutedLabels={} MM2ThemeRefresh={}

        function MM2Section(title,desc,height,order)
                local sec=Create("Frame",{
                        Name="MM2"..title,
                        Position=UDim2.fromOffset(0,order),
                        Size=UDim2.new(1,0,0,height),
                        BackgroundColor3=CurrentTheme.PanelLight,
                        BorderSizePixel=0
                },MM2Scroll)
                Round(sec,9)
                local st=Stroke(sec,Color3.fromRGB(55,55,65),0.45)
                table.insert(MM2Panels,sec)
                table.insert(MM2Strokes,st)
                Create("TextLabel",{
                        Position=UDim2.fromOffset(13,10),
                        Size=UDim2.new(1,-26,0,17),
                        BackgroundTransparency=1,
                        Text=title,
                        TextColor3=CurrentTheme.Text,
                        TextSize=11,
                        Font=Enum.Font.GothamBold,
                        TextXAlignment=Enum.TextXAlignment.Left
                },sec)
                local sub=Create("TextLabel",{
                        Position=UDim2.fromOffset(13,28),
                        Size=UDim2.new(1,-26,0,14),
                        BackgroundTransparency=1,
                        Text=desc,
                        TextColor3=CurrentTheme.Muted,
                        TextSize=8,
                        Font=Enum.Font.Gotham,
                        TextXAlignment=Enum.TextXAlignment.Left
                },sec)
                table.insert(MM2MutedLabels,sub)
                return sec
        end

        function MM2Toggle(parent,label,y,key,onFlip)
                Create("TextLabel",{
                        Position=UDim2.fromOffset(13,y),
                        Size=UDim2.new(1,-84,0,16),
                        BackgroundTransparency=1,
                        Text=label,
                        TextColor3=CurrentTheme.Text,
                        TextSize=9,
                        Font=Enum.Font.GothamSemibold,
                        TextXAlignment=Enum.TextXAlignment.Left
                },parent)
                local pill=Create("TextButton",{
                        Name=label.."Switch",
                        AnchorPoint=Vector2.new(1,0),
                        Position=UDim2.new(1,-13,0,y-3),
                        Size=UDim2.fromOffset(46,22),
                        BackgroundColor3=CurrentTheme.Panel,
                        BorderSizePixel=0,
                        Text="",
                        AutoButtonColor=false
                },parent)
                Round(pill,11)
                local knob=Create("Frame",{
                        AnchorPoint=Vector2.new(0,0.5),
                        Position=UDim2.fromOffset(3,11),
                        Size=UDim2.fromOffset(16,16),
                        BackgroundColor3=CurrentTheme.Muted,
                        BorderSizePixel=0
                },pill)
                Round(knob,8)
                local function paint()
                        if MM2On[key] then
                                Tween(pill,{BackgroundColor3=UIAccent:Lerp(Color3.new(0,0,0),0.55)},0.18)
                                Tween(knob,{Position=UDim2.fromOffset(27,11),BackgroundColor3=UIAccent},0.18,Enum.EasingStyle.Back)
                        else
                                Tween(pill,{BackgroundColor3=CurrentTheme.Panel},0.18)
                                Tween(knob,{Position=UDim2.fromOffset(3,11),BackgroundColor3=CurrentTheme.Muted},0.18)
                        end
                end
                paint()
                table.insert(MM2ThemeRefresh,paint)
                pill.Activated:Connect(function()
                        if unloading then return end
                        MM2On[key]=not MM2On[key]
                        paint()
                        if onFlip then onFlip(MM2On[key]) end
                end)
                return {
                        Set=function(v)
                                MM2On[key]=v and true or false
                                paint()
                                if onFlip then onFlip(MM2On[key]) end
                        end
                }
        end

        -- x: number = left offset, "RIGHT" = anchored to the right edge
        function MM2Button(parent,label,y,onClick,w,x)
                local anchor=Vector2.new(0,0)
                local pos=UDim2.fromOffset(x or 13,y)
                if x=="RIGHT" then
                        anchor=Vector2.new(1,0)
                        pos=UDim2.new(1,-13,0,y)
                end
                local btn=Create("TextButton",{
                        Name=label.."Btn",
                        AnchorPoint=anchor,
                        Position=pos,
                        Size=UDim2.fromOffset(w or 145,30),
                        BackgroundColor3=ButtonColor(),
                        BorderSizePixel=0,
                        Text=label,
                        TextColor3=CurrentTheme.Text,
                        TextSize=9,
                        Font=Enum.Font.GothamBold,
                        AutoButtonColor=false
                },parent)
                Round(btn,7)
                Stroke(btn,UIAccent,0.35,1)
                btn.MouseButton1Click:Connect(function()
                        if unloading then return end
                        Tween(btn,{BackgroundColor3=UIAccent},0.08)
                        task.delay(0.1,function() Tween(btn,{BackgroundColor3=ButtonColor()},0.25) end)
                        onClick()
                end)
                return btn
        end

        function MM2Slider(parent,label,y,min,max,key,onMove)
                local initial=MM2Vals[key]
                Create("TextLabel",{
                        Position=UDim2.fromOffset(13,y),
                        Size=UDim2.new(1,-120,0,15),
                        BackgroundTransparency=1,
                        Text=label,
                        TextColor3=CurrentTheme.Text,
                        TextSize=9,
                        Font=Enum.Font.GothamSemibold,
                        TextXAlignment=Enum.TextXAlignment.Left
                },parent)
                local readout=Create("TextLabel",{
                        AnchorPoint=Vector2.new(1,0),
                        Position=UDim2.new(1,-13,0,y),
                        Size=UDim2.fromOffset(70,15),
                        BackgroundTransparency=1,
                        Text=tostring(initial),
                        TextColor3=UIAccent,
                        TextSize=9,
                        Font=Enum.Font.GothamBold,
                        TextXAlignment=Enum.TextXAlignment.Right
                },parent)
                local track=Create("Frame",{
                        Position=UDim2.fromOffset(13,y+19),
                        Size=UDim2.new(1,-96,0,6),
                        BackgroundColor3=CurrentTheme.Panel,
                        BorderSizePixel=0
                },parent)
                Round(track,3)
                local alpha=(initial-min)/(max-min)
                local fill=Create("Frame",{
                        Size=UDim2.new(alpha,0,1,0),
                        BackgroundColor3=UIAccent,
                        BorderSizePixel=0
                },track)
                Round(fill,3)
                local knob=Create("Frame",{
                        AnchorPoint=Vector2.new(0.5,0.5),
                        Position=UDim2.new(alpha,0,0.5,0),
                        Size=UDim2.fromOffset(14,14),
                        BackgroundColor3=CurrentTheme.Text,
                        BorderSizePixel=0
                },track)
                Round(knob,7)
                local draggingSlider=false
                track.InputBegan:Connect(function(input)
                        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
                                draggingSlider=true
                        end
                end)
                UIS.InputEnded:Connect(function(input)
                        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
                                draggingSlider=false
                        end
                end)
                UIS.InputChanged:Connect(function(input)
                        if draggingSlider and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
                                local a=math.clamp((input.Position.X-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)
                                local val=math.floor(min+(max-min)*a+0.5)
                                fill.Size=UDim2.new(a,0,1,0)
                                knob.Position=UDim2.new(a,0,0.5,0)
                                readout.Text=tostring(val)
                                MM2Vals[key]=val
                                if onMove then onMove(val) end
                        end
                end)
        end

        -- ============ MINI NOTIFICATION (bottom-right status line) ============
        MM2Note=Create("Frame",{
                Name="MM2Note",
                AnchorPoint=Vector2.new(1,1),
                Position=UDim2.new(1,340,1,-70),
                Size=UDim2.fromOffset(300,34),
                BackgroundColor3=CurrentTheme.PanelLight,
                BorderSizePixel=0,
                Visible=false,
                ZIndex=330
        },ScreenGui)
        Round(MM2Note,8)
        MM2NoteStroke=Stroke(MM2Note,UIAccent,0.4,1)
        MM2NoteLabel=Create("TextLabel",{
                Position=UDim2.fromOffset(12,0),
                Size=UDim2.new(1,-24,1,0),
                BackgroundTransparency=1,
                Text="",
                TextColor3=CurrentTheme.Text,
                TextSize=9,
                Font=Enum.Font.GothamBold,
                TextXAlignment=Enum.TextXAlignment.Left,
                TextTruncate=Enum.TextTruncate.AtEnd,
                ZIndex=331
        },MM2Note)
        MM2NoteToken=0
        function MM2Notify(msg)
                if unloading or not MM2Note or not MM2Note.Parent then return end
                MM2NoteToken=MM2NoteToken+1
                local tok=MM2NoteToken
                MM2NoteLabel.Text=tostring(msg)
                MM2Note.Visible=true
                MM2Note.Position=UDim2.new(1,340,1,-70)
                Tween(MM2Note,{Position=UDim2.new(1,-16,1,-70)},0.3,Enum.EasingStyle.Quart)
                task.delay(2.6,function()
                        if unloading or tok~=MM2NoteToken then return end
                        local tw=Tween(MM2Note,{Position=UDim2.new(1,340,1,-70)},0.3,Enum.EasingStyle.Quart)
                        if tw then tw.Completed:Wait() end
                        if tok==MM2NoteToken and MM2Note.Parent then MM2Note.Visible=false end
                end)
        end

        -- ============ SECTIONS ============
        -- MAIN (y 0, height 234)
        MM2SecMain=MM2Section("MAIN","Automation for the knife round.",234,0)
        MM2Toggle(MM2SecMain,"AUTO FARM",48,"AutoFarm",function(on)
                if on then
                        MM2FarmState.BagFull=false
                        MM2FarmState.MapCleared=false
                        MM2FarmState.Coins=MM2CoinCount()
                        MM2FarmState.LastProgress=os.clock()
                        MM2FarmState.CacheAt=0
                        MM2Notify("Coin farm armed — sweeping the map until the bag is full")
                end
        end)
        MM2ModeBtn=nil
        MM2ModeBtn=MM2Button(MM2SecMain,"FARM MODE: NEAREST",74,function()
                if MM2Vals.FarmMode=="NEAREST" then MM2Vals.FarmMode="SWEEP" else MM2Vals.FarmMode="NEAREST" end
                MM2ModeBtn.Text="FARM MODE: "..MM2Vals.FarmMode
                MM2Notify(MM2Vals.FarmMode=="NEAREST" and "Farm: nearest coin first" or "Farm: sweep the whole map in order")
        end,130)
        MM2Toggle(MM2SecMain,"AUTO GRAB GUN",110,"AutoGrabGun",function(on)
                if on then MM2Notify("Gun radar on — grabs any dropped gun") end
        end)
        MM2Toggle(MM2SecMain,"DODGE THROWN KNIVES",140,"DodgeKnives",function(on)
                if on then MM2Notify("Knife dodge on — sidesteps incoming throws") end
        end)
        MM2Toggle(MM2SecMain,"AUTO END ROUND",170,"AutoEndRound",function(on)
                if on then MM2Notify("Auto end round on — fires every 5s") end
        end)
        MM2Button(MM2SecMain,"TELEPORT LOBBY",200,function()
                local s=MM2LobbySpawn()
                if s and MM2WarpTo(s) then MM2Notify("Warped to the lobby") else MM2Notify("No lobby found in this place") end
        end,110)
        MM2Button(MM2SecMain,"TELEPORT MAP",200,function()
                local s=MM2MapSpawn()
                if s and MM2WarpTo(s) then MM2Notify("Warped into the map") else MM2Notify("No map found in this place") end
        end,110,"RIGHT")

        -- TARGET (y 244, height 300)
        MM2SecTarget=MM2Section("TARGET","Pick anyone in the server and ruin their day.",300,244)
        MM2TargetLabel=Create("TextLabel",{
                Position=UDim2.fromOffset(13,48),
                Size=UDim2.new(1,-170,0,24),
                BackgroundTransparency=1,
                Text="Target: nobody",
                TextColor3=UIAccent,
                TextSize=10,
                Font=Enum.Font.GothamBold,
                TextXAlignment=Enum.TextXAlignment.Left
        },MM2SecTarget)
        MM2TargetList=Create("ScrollingFrame",{
                Name="TargetDropdown",
                Position=UDim2.fromOffset(13,76),
                Size=UDim2.new(1,-26,0,96),
                BackgroundColor3=CurrentTheme.Background,
                BorderSizePixel=0,
                Visible=false,
                ClipsDescendants=true,
                ScrollBarThickness=2,
                ScrollBarImageColor3=UIAccent,
                CanvasSize=UDim2.new(0,0,0,0)
        },MM2SecTarget)
        Round(MM2TargetList,7)
        Create("UIListLayout",{
                SortOrder=Enum.SortOrder.LayoutOrder,
                Padding=UDim.new(0,2)
        },MM2TargetList)
        MM2RefreshTargets=nil
        MM2Button(MM2SecTarget,"PICK TARGET",44,function()
                if not MM2TargetList.Visible and MM2RefreshTargets then
                        MM2RefreshTargets()
                end
                MM2TargetList.Visible=not MM2TargetList.Visible
        end,100,"RIGHT")
        MM2RefreshTargets=function()
                for _,c in ipairs(MM2TargetList:GetChildren()) do
                        if c:IsA("TextButton") then c:Destroy() end
                end
                local count=0
                for _,plr in ipairs(Players:GetPlayers()) do
                        if plr~=Player then
                                count=count+1
                                local r=Create("TextButton",{
                                        Size=UDim2.new(1,-8,0,22),
                                        BackgroundColor3=CurrentTheme.PanelLight,
                                        BorderSizePixel=0,
                                        Text=plr.DisplayName.."  ("..plr.Name..")",
                                        TextColor3=CurrentTheme.Text,
                                        TextSize=9,
                                        Font=Enum.Font.Gotham,
                                        TextXAlignment=Enum.TextXAlignment.Left,
                                        AutoButtonColor=false,
                                        LayoutOrder=count
                                },MM2TargetList)
                                Round(r,5)
                                r.MouseButton1Click:Connect(function()
                                        MM2Target=plr
                                        MM2TargetLabel.Text="Target: "..plr.DisplayName
                                        MM2TargetList.Visible=false
                                        MM2Notify("Target locked: "..plr.DisplayName)
                                end)
                        end
                end
                MM2TargetList.CanvasSize=UDim2.new(0,0,0,count*24+4)
        end
        MM2RefreshTargets()
        Players.PlayerAdded:Connect(function() task.defer(MM2RefreshTargets) end)
        Players.PlayerRemoving:Connect(function() task.defer(MM2RefreshTargets) end)
        MM2Toggle(MM2SecTarget,"TROLL TARGET",180,"TrollTarget",function(on)
                if on then
                        local t=MM2EnsureTarget()
                        if t then MM2Notify("Trolling "..t.DisplayName) else MM2Notify("No other players in the server yet") end
                end
        end)
        MM2Toggle(MM2SecTarget,"LOOP GO TO TARGET",210,"LoopTarget",function(on)
                if on then
                        local t=MM2EnsureTarget()
                        if t then MM2Notify("Following "..t.DisplayName) else MM2Notify("No other players in the server yet") end
                end
        end)
        MM2Button(MM2SecTarget,"FLING SHERIFF",244,function()
                local sheriff=MM2GetSheriff()
                if not sheriff then MM2Notify("No sheriff detected — nobody has the gun") return end
                MM2Notify("Flinging the sheriff: "..sheriff.DisplayName)
                MM2FlingPlayer(sheriff)
        end,145)
        MM2Button(MM2SecTarget,"FLING MURDERER",244,function()
                local murderer=MM2GetMurderer()
                if not murderer then MM2Notify("No murderer detected — nobody has the knife") return end
                MM2Notify("Flinging the murderer: "..murderer.DisplayName)
                MM2FlingPlayer(murderer)
        end,145,"RIGHT")
        Create("TextLabel",{
                Position=UDim2.fromOffset(13,278),
                Size=UDim2.new(1,-26,0,14),
                BackgroundTransparency=1,
                Text="Sheriff fling tracks the gun even after it is dropped.",
                TextColor3=CurrentTheme.Muted,
                TextSize=8,
                Font=Enum.Font.Gotham,
                TextXAlignment=Enum.TextXAlignment.Left
        },MM2SecTarget)

        -- ROLES (y 554, height 272)
        MM2SecRoles=MM2Section("ROLES","Kill aura and sheriff aiming.",272,554)
        MM2Toggle(MM2SecRoles,"KILL AURA",48,"KillAura",function(on)
                if on then MM2Notify("Kill aura on — range "..tostring(MM2Vals.AuraRange).." studs") end
        end)
        MM2Slider(MM2SecRoles,"AURA DISTANCE",78,5,50,"AuraRange")
        MM2Button(MM2SecRoles,"AUTO KILL ALL",130,function()
                MM2Notify("Kill spree: everyone alive on the server")
                task.spawn(function()
                        for _,plr in ipairs(Players:GetPlayers()) do
                                if plr~=Player and MM2Alive(plr) and not unloading then
                                        MM2Kill(plr)
                                        task.wait(0.25)
                                end
                        end
                end)
        end,145)
        Create("TextLabel",{
                Position=UDim2.fromOffset(13,168),
                Size=UDim2.new(1,-26,0,14),
                BackgroundTransparency=1,
                Text="SHERIFF TOOLS",
                TextColor3=CurrentTheme.Text,
                TextSize=10,
                Font=Enum.Font.GothamBold,
                TextXAlignment=Enum.TextXAlignment.Left
        },MM2SecRoles)
        MM2Toggle(MM2SecRoles,"SILENT AIM",190,"SilentAim",function(on)
                if on then MM2Notify("Silent aim locked on the murderer") end
        end)
        MM2Toggle(MM2SecRoles,"AUTO SHOOT MURDERER",220,"AutoShoot",function(on)
                if on then MM2Notify("Auto shoot on — fires whenever you hold the gun") end
        end)
        MM2Button(MM2SecRoles,"KILL MURDERER (BLATANT)",250,function()
                local murderer=MM2GetMurderer()
                if not murderer then MM2Notify("No murderer detected — nobody has the knife") return end
                MM2Notify("Hunting the murderer: "..murderer.DisplayName)
                task.spawn(function()
                        for _=1,3 do
                                if unloading or not MM2Alive(murderer) then break end
                                MM2Kill(murderer)
                                task.wait(0.2)
                        end
                end)
        end,180)
        MM2Button(MM2SecRoles,"SHOOT MURDERER",250,function()
                local murderer=MM2GetMurderer()
                if not murderer then MM2Notify("No murderer detected — nobody has the knife") return end
                MM2Shoot(murderer)
        end,100,"RIGHT")

        -- MISC (y 836, height 158)
        MM2SecMisc=MM2Section("MISC","Random chaos toys. Annoy responsibly.",158,836)
        MM2Toggle(MM2SecMisc,"DISCO PARTY (RAVE LIGHTING)",44,"Disco",function(on)
                if on then
                        MM2Pcall(function()
                                local l=game:GetService("Lighting")
                                if not MM2DiscoSaved then MM2DiscoSaved={Ambient=l.Ambient,OutdoorAmbient=l.OutdoorAmbient} end
                        end)
                        MM2Notify("Disco party on")
                else
                        MM2Pcall(function()
                                if MM2DiscoSaved then
                                        local l=game:GetService("Lighting")
                                        l.Ambient=MM2DiscoSaved.Ambient
                                        l.OutdoorAmbient=MM2DiscoSaved.OutdoorAmbient
                                end
                        end)
                end
        end)
        MM2Toggle(MM2SecMisc,"FAKE LAG (TELEPORT JITTER)",72,"FakeLag",function(on)
                if on then MM2Notify("Fake lag on") end
        end)
        MM2Toggle(MM2SecMisc,"EARTHQUAKE (SHAKY CAM)",100,"Earthquake",function(on)
                if on then MM2Notify("Earthquake on") end
        end)
        MM2Toggle(MM2SecMisc,"ULTRA SPIN (SPIN SELF)",128,"SpinSelf",function(on)
                if on then MM2Notify("Ultra spin on — walk into people to fling them") end
        end)

        -- PLAYER (y 1004, height 368)
        MM2SecPlayer=MM2Section("PLAYER","Mess with your own character.",368,1004)
        MM2Slider(MM2SecPlayer,"WALKSPEED",48,16,200,"WalkSpeed",function(v)
                MM2TouchedSpeed=true
                MM2Pcall(function() local h=MM2Hum(Player.Character) if h then h.WalkSpeed=v end end)
        end)
        MM2Slider(MM2SecPlayer,"JUMP POWER",104,50,300,"JumpPower",function(v)
                MM2TouchedJump=true
                MM2Pcall(function() local h=MM2Hum(Player.Character) if h then h.JumpPower=v end end)
        end)
        MM2Slider(MM2SecPlayer,"FIELD OF VIEW",160,30,120,"FOV",function(v)
                MM2TouchedFOV=true
                MM2Pcall(function()
                        local cam=workspace.CurrentCamera
                        if cam then cam.FieldOfView=v end
                end)
        end)
        MM2Toggle(MM2SecPlayer,"FLY (WASD + SPACE / SHIFT)",210,"Fly",function(on)
                if on then MM2Notify("Fly on — WASD + Space up / Shift down") end
        end)
        MM2Toggle(MM2SecPlayer,"NOCLIP",238,"Noclip",function(on)
                if on then
                        MM2Notify("Noclip on — collisions off every physics step")
                else
                        MM2RestoreCollisions()
                end
        end)
        MM2Toggle(MM2SecPlayer,"GOD MODE",266,"God",function(on)
                if on then
                        MM2Notify("God mode on — health locked every heartbeat")
                else
                        MM2Pcall(function()
                                local h=MM2Hum(Player.Character)
                                if h then
                                        if h.MaxHealth==math.huge or h.MaxHealth>1e6 then h.MaxHealth=100 end
                                        if h.Health>100 then h.Health=100 end
                                end
                        end)
                end
        end)
        MM2Toggle(MM2SecPlayer,"RAINBOW BODY",294,"RainbowBody")
        MM2Button(MM2SecPlayer,"GIANT",330,function()
                local ch=Player.Character
                if not ch then MM2Notify("No character yet") return end
                MM2Pcall(function()
                        for _,d in ipairs(ch:GetDescendants()) do
                                if d:IsA("BasePart") then d.Size=d.Size*1.6 end
                        end
                end)
                MM2Notify("Giant mode")
        end,100)
        MM2Button(MM2SecPlayer,"TINY",330,function()
                local ch=Player.Character
                if not ch then MM2Notify("No character yet") return end
                MM2Pcall(function()
                        for _,d in ipairs(ch:GetDescendants()) do
                                if d:IsA("BasePart") then d.Size=d.Size/1.6 end
                        end
                end)
                MM2Notify("Tiny mode")
        end,100,"RIGHT")

        -- ============ COLLISION RESTORE (used by noclip off + StopAll) ============
        function MM2RestoreCollisions()
                MM2Pcall(function()
                        local char=Player.Character
                        if char then
                                for _,d in ipairs(char:GetDescendants()) do
                                        if d:IsA("BasePart") and d.Name~="HumanoidRootPart" then d.CanCollide=true end
                                end
                        end
                end)
        end

        -- ============ ENGINE LOOPS ============
        -- main loop: farm + grab gun + dodge knives + troll + loop target
        task.spawn(function()
                while ScreenGui.Parent and not unloading do
                        task.wait(0.15)
                        local root=MM2MyRoot()
                        local now=os.clock()

                        -- keep the last gun holder fresh for the fling fallback
                        MM2Pcall(function()
                                for _,plr in ipairs(Players:GetPlayers()) do
                                        if plr~=Player and MM2HasGun(MM2Char(plr)) then MM2LastGunHolder=plr end
                                end
                        end)

                        if root then
                                if MM2On.AutoFarm then
                                        -- rescan the coin cache twice a second
                                        if now-MM2FarmState.CacheAt>0.5 then
                                                MM2FarmState.CacheAt=now
                                                MM2FarmState.Cache=MM2FindCoins()
                                        end
                                        local live={}
                                        for _,c in ipairs(MM2FarmState.Cache) do
                                                if c.Parent then table.insert(live,c) end
                                        end
                                        -- bag-full detection: track the coin stat
                                        local cnt=MM2CoinCount()
                                        if cnt~=MM2FarmState.Coins then
                                                MM2FarmState.Coins=cnt
                                                MM2FarmState.LastProgress=now
                                        end
                                        if #live==0 then
                                                if not MM2FarmState.MapCleared and now-MM2FarmState.CacheAt>1 then
                                                        MM2FarmState.MapCleared=true
                                                        MM2Notify("Map cleared — waiting for the next round of coins")
                                                end
                                                MM2FarmState.BagFull=false
                                        else
                                                MM2FarmState.MapCleared=false
                                                local stalled=false
                                                if cnt and MM2FarmState.LastProgress>0 and now-MM2FarmState.LastProgress>10 then
                                                        stalled=true
                                                end
                                                if stalled and not MM2FarmState.BagFull then
                                                        MM2FarmState.BagFull=true
                                                        MM2Notify("Bag looks full — farm pauses until the count moves again")
                                                end
                                                if not MM2FarmState.BagFull then
                                                        -- pick the next coin: NEAREST = closest first,
                                                        -- SWEEP = straight through the map in order
                                                        local pick=nil
                                                        if MM2Vals.FarmMode=="NEAREST" then
                                                                local bd=math.huge
                                                                for _,c in ipairs(live) do
                                                                        local t=MM2Visited[c]
                                                                        if not t or now-t>6 then
                                                                                local d=MM2Dist(root,c)
                                                                                if d<bd then bd=d pick=c end
                                                                        end
                                                                end
                                                                if not pick then
                                                                        for _,c in ipairs(live) do
                                                                                local d=MM2Dist(root,c)
                                                                                if d<bd then bd=d pick=c end
                                                                        end
                                                                end
                                                        else
                                                                for _,c in ipairs(live) do
                                                                        local t=MM2Visited[c]
                                                                        if not t or now-t>6 then pick=c break end
                                                                end
                                                                pick=pick or live[1]
                                                        end
                                                        if pick then
                                                                MM2Visited[pick]=now
                                                                local pc=pick
                                                                MM2Pcall(function()
                                                                        -- teleport-touch: standing on the coin
                                                                        -- fires its Touched pickup
                                                                        root.CFrame=CFrame.new(pc.Position+Vector3.new(0,1.2,0))
                                                                end)
                                                        end
                                                end
                                        end
                                end

                                if MM2On.AutoGrabGun and not MM2HasGun(Player.Character) then
                                        if now-MM2GunScanAt>0.6 then
                                                MM2GunScanAt=now
                                                local part,tool=MM2FindGun()
                                                if part then
                                                        MM2Pcall(function() root.CFrame=CFrame.new(part.Position+Vector3.new(0,1.2,0)) end)
                                                        if tool then
                                                                MM2Pcall(function()
                                                                        local h=MM2Hum(Player.Character)
                                                                        if h then h:EquipTool(tool) end
                                                                end)
                                                        end
                                                end
                                        end
                                end

                                if MM2On.DodgeKnives then
                                        if now-MM2KnifeScanAt>0.3 then
                                                MM2KnifeScanAt=now
                                                MM2Pcall(function()
                                                        for _,c in ipairs(workspace:GetChildren()) do
                                                                if c:IsA("BasePart") and MM2IsKnife(c.Name) and not c.Anchored then
                                                                        local dup=false
                                                                        for _,k in ipairs(MM2Knives) do
                                                                                if k==c then dup=true break end
                                                                        end
                                                                        if not dup then table.insert(MM2Knives,c) end
                                                                end
                                                        end
                                                end)
                                        end
                                        for i=#MM2Knives,1,-1 do
                                                local k=MM2Knives[i]
                                                if not k.Parent then
                                                        table.remove(MM2Knives,i)
                                                else
                                                        local speed=0
                                                        local held=false
                                                        MM2Pcall(function() speed=k.AssemblyLinearVelocity.Magnitude end)
                                                        MM2Pcall(function()
                                                                if k:FindFirstAncestorOfClass("Tool") or k:FindFirstAncestorOfClass("Accessory") then held=true end
                                                        end)
                                                        if not held and speed>16 then
                                                                local d=MM2Dist(root,k)
                                                                if d<18 then
                                                                        MM2Pcall(function()
                                                                                local away=root.Position-k.Position
                                                                                if away.Magnitude<0.05 then away=Vector3.new(1,0,1) end
                                                                                local side=Vector3.new(-away.Z,0,away.X)
                                                                                if side.Magnitude<0.05 then side=Vector3.new(1,0,0) end
                                                                                root.CFrame=root.CFrame+(side.Unit*16)+Vector3.new(0,6,0)
                                                                        end)
                                                                end
                                                        end
                                                end
                                        end
                                end

                                if MM2On.TrollTarget then
                                        local t=MM2EnsureTarget()
                                        if t and MM2Alive(t) then
                                                local tr=MM2Root(MM2Char(t))
                                                if tr then
                                                        MM2Pcall(function()
                                                                local a=now*3
                                                                local pos=tr.Position+Vector3.new(math.sin(a)*5,1.5,math.cos(a)*5)
                                                                root.CFrame=CFrame.new(pos,tr.Position)
                                                        end)
                                                end
                                        end
                                end

                                if MM2On.LoopTarget then
                                        local t=MM2EnsureTarget()
                                        if t and MM2Alive(t) then
                                                local tr=MM2Root(MM2Char(t))
                                                if tr then
                                                        MM2Pcall(function() root.CFrame=tr.CFrame*CFrame.new(0,0,4) end)
                                                end
                                        end
                                end
                        end
                end
        end)

        -- kill aura (per-victim cooldown so the fire rate stays sane)
        task.spawn(function()
                while ScreenGui.Parent and not unloading do
                        task.wait(0.18)
                        if MM2On.KillAura then
                                local root=MM2MyRoot()
                                if root then
                                        local now=os.clock()
                                        if now-MM2AuraPrune>10 then
                                                MM2AuraPrune=now
                                                MM2AuraCD={}
                                        end
                                        local best,bd=nil,MM2Vals.AuraRange+0.001
                                        for _,plr in ipairs(Players:GetPlayers()) do
                                                if plr~=Player and MM2Alive(plr) then
                                                        local cd=MM2AuraCD[plr]
                                                        if not cd or now>cd then
                                                                local r=MM2Root(MM2Char(plr))
                                                                if r then
                                                                        local d=MM2Dist(root,r)
                                                                        if d<bd then bd=d best=plr end
                                                                end
                                                        end
                                                end
                                        end
                                        if best then
                                                MM2AuraCD[best]=now+0.55
                                                MM2Kill(best)
                                        end
                                end
                        end
                end
        end)

        -- auto end round
        task.spawn(function()
                while ScreenGui.Parent and not unloading do
                        task.wait(5)
                        if MM2On.AutoEndRound then MM2EndRound() end
                end
        end)

        -- sheriff auto fire
        task.spawn(function()
                while ScreenGui.Parent and not unloading do
                        task.wait(0.45)
                        if MM2On.AutoShoot then
                                local char=Player.Character
                                if char and (MM2HasGun(char) or MM2HasGunDeep(Player)) then
                                        local murderer=MM2GetMurderer()
                                        if murderer and MM2Alive(murderer) then MM2Shoot(murderer) end
                                end
                        end
                end
        end)

        -- slow loop: gun-acquired ping + visited-coin garbage collection
        task.spawn(function()
                while ScreenGui.Parent and not unloading do
                        task.wait(0.5)
                        local has=MM2HasGun(Player.Character)
                        if has and not MM2HadGun and MM2On.AutoGrabGun then
                                MM2Notify("Gun acquired")
                        end
                        MM2HadGun=has
                        local now=os.clock()
                        for k,t in pairs(MM2Visited) do
                                if type(t)=="number" and now-t>30 then MM2Visited[k]=nil end
                        end
                end
        end)

        -- silent aim camera + character lock (every frame while armed)
        MM2SilentConn=RunService.RenderStepped:Connect(function()
                if unloading or not MM2On.SilentAim then return end
                local char=Player.Character
                if not (char and MM2HasGun(char)) then return end
                local target=MM2AimTarget()
                if not target then return end
                local tchar=MM2Char(target)
                MM2Pcall(function()
                        local head=tchar and (tchar:FindFirstChild("Head") or MM2Root(tchar))
                        if head then
                                local cam=workspace.CurrentCamera
                                if cam then cam.CFrame=CFrame.lookAt(cam.CFrame.Position,head.Position) end
                                local root=MM2MyRoot()
                                if root then root.CFrame=CFrame.lookAt(root.Position,head.Position) end
                        end
                end)
        end)

        -- noclip on the physics step (the timing that actually sticks)
        MM2StepConn=RunService.Stepped:Connect(function()
                if unloading or not ScreenGui.Parent or not MM2On.Noclip then return end
                local char=Player.Character
                if char then
                        MM2Pcall(function()
                                for _,d in ipairs(char:GetDescendants()) do
                                        if d:IsA("BasePart") and d.CanCollide then d.CanCollide=false end
                                end
                        end)
                end
        end)

        -- god mode on the heartbeat (locks health the instant it dips)
        MM2HeartConn=RunService.Heartbeat:Connect(function()
                if unloading or not ScreenGui.Parent or not MM2On.God then return end
                local char=Player.Character
                if char then
                        MM2Pcall(function()
                                local h=MM2Hum(char)
                                if h then
                                        if h.MaxHealth~=math.huge then h.MaxHealth=math.huge end
                                        h.BreakJointsOnDeath=false
                                        if h.Health~=math.huge then h.Health=math.huge end
                                end
                        end)
                end
        end)

        -- player mods + misc chaos (visual layer)
        task.spawn(function()
                local hue=0
                while ScreenGui.Parent and not unloading do
                        RunService.RenderStepped:Wait()
                        local char=Player.Character
                        local root=MM2MyRoot()
                        hue=(hue+0.002)%1

                        if MM2On.Fly and root then
                                MM2Pcall(function()
                                        local cam=workspace.CurrentCamera
                                        if not cam then return end
                                        local vel=Vector3.new()
                                        if UIS:IsKeyDown(Enum.KeyCode.W) then vel=vel+cam.CFrame.LookVector end
                                        if UIS:IsKeyDown(Enum.KeyCode.S) then vel=vel-cam.CFrame.LookVector end
                                        if UIS:IsKeyDown(Enum.KeyCode.A) then vel=vel-cam.CFrame.RightVector end
                                        if UIS:IsKeyDown(Enum.KeyCode.D) then vel=vel+cam.CFrame.RightVector end
                                        if UIS:IsKeyDown(Enum.KeyCode.Space) then vel=vel+Vector3.new(0,1,0) end
                                        if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then vel=vel-Vector3.new(0,1,0) end
                                        if vel.Magnitude>0 then vel=vel.Unit*70 end
                                        root.AssemblyLinearVelocity=vel
                                end)
                        end

                        if MM2On.RainbowBody and char then
                                MM2Pcall(function()
                                        local c=Color3.fromHSV(hue,0.7,1)
                                        for _,d in ipairs(char:GetDescendants()) do
                                                if d:IsA("BasePart") and d.Name~="HumanoidRootPart" then d.Color=c end
                                        end
                                end)
                        end

                        if MM2On.SpinSelf and root then
                                MM2Pcall(function()
                                        root.CFrame=root.CFrame*CFrame.Angles(0,math.rad(14),0)
                                end)
                        end

                        if MM2On.Disco then
                                MM2Pcall(function()
                                        local c=Color3.fromHSV(hue,1,1)
                                        local l=game:GetService("Lighting")
                                        l.Ambient=c
                                        l.OutdoorAmbient=c
                                end)
                        end

                        if MM2On.FakeLag and root then
                                MM2Pcall(function()
                                        if math.random()<0.3 then
                                                root.CFrame=root.CFrame-root.CFrame.LookVector*math.random(2,5)
                                        end
                                end)
                        end

                        if MM2On.Earthquake then
                                MM2Pcall(function()
                                        local cam=workspace.CurrentCamera
                                        if cam then
                                                cam.CFrame=cam.CFrame*CFrame.Angles(math.rad(math.random(-3,3)),math.rad(math.random(-3,3)),0)
                                        end
                                end)
                        end
                end
        end)

        -- re-apply custom speed / jump / fov after a respawn
        MM2Pcall(function()
                Player.CharacterAdded:Connect(function(ch)
                        task.wait(0.3)
                        if unloading then return end
                        if MM2TouchedSpeed then MM2Pcall(function() local h=MM2Hum(ch) if h then h.WalkSpeed=MM2Vals.WalkSpeed end end) end
                        if MM2TouchedJump then MM2Pcall(function() local h=MM2Hum(ch) if h then h.JumpPower=MM2Vals.JumpPower end end) end
                        if MM2TouchedFOV then MM2Pcall(function() local cam=workspace.CurrentCamera if cam then cam.FieldOfView=MM2Vals.FOV end end) end
                end)
        end)

        -- ============ MM2 DETECTED TOAST (bottom-right, own popup) ============
        MM2Toast=Create("Frame",{
                Name="MM2DetectionToast",
                AnchorPoint=Vector2.new(1,1),
                Position=UDim2.new(1,340,1,-196),
                Size=UDim2.fromOffset(310,105),
                BackgroundColor3=CurrentTheme.PanelLight,
                BorderSizePixel=0,
                Visible=false,
                ZIndex=320
        },ScreenGui)
        Round(MM2Toast,10)
        MM2ToastStroke=Stroke(MM2Toast,UIAccent,0.35,1.2)
        MM2ToastAccent=Create("Frame",{
                Name="AccentLine",
                Position=UDim2.fromOffset(0,12),
                Size=UDim2.new(0,3,1,-24),
                BackgroundColor3=UIAccent,
                BorderSizePixel=0,
                ZIndex=321
        },MM2Toast)
        Round(MM2ToastAccent,5)
        Create("TextLabel",{
                Position=UDim2.fromOffset(17,13),
                Size=UDim2.new(1,-32,0,22),
                BackgroundTransparency=1,
                Text="●  GAME DETECTION",
                TextColor3=UIAccent,
                TextSize=9,
                Font=Enum.Font.GothamBold,
                TextXAlignment=Enum.TextXAlignment.Left,
                ZIndex=322
        },MM2Toast)
        Create("TextLabel",{
                Position=UDim2.fromOffset(17,35),
                Size=UDim2.new(1,-32,0,23),
                BackgroundTransparency=1,
                Text="MM2 DETECTED",
                TextColor3=CurrentTheme.Text,
                TextSize=14,
                Font=Enum.Font.GothamBlack,
                TextXAlignment=Enum.TextXAlignment.Left,
                ZIndex=322
        },MM2Toast)
        Create("TextLabel",{
                Position=UDim2.fromOffset(17,62),
                Size=UDim2.new(1,-32,0,34),
                BackgroundTransparency=1,
                Text="Murder Mystery 2 loaded.\nThe MM2 tab is ready.",
                TextColor3=CurrentTheme.Muted,
                TextSize=8,
                Font=Enum.Font.Gotham,
                TextWrapped=true,
                TextXAlignment=Enum.TextXAlignment.Left,
                TextYAlignment=Enum.TextYAlignment.Center,
                ZIndex=322
        },MM2Toast)

        function MM2ShowToast()
                if MM2ToastShown or unloading then return end
                MM2ToastShown=true
                MM2Toast.Visible=true
                MM2Toast.Position=UDim2.new(1,340,1,-196)
                Tween(MM2Toast,{Position=UDim2.new(1,-22,1,-196)},0.45,Enum.EasingStyle.Back)
                task.delay(6,function()
                        if unloading or not MM2Toast.Parent then return end
                        local tween=Tween(MM2Toast,{Position=UDim2.new(1,340,1,-196)},0.35,Enum.EasingStyle.Quart)
                        if tween then tween.Completed:Wait() end
                        if MM2Toast.Parent then MM2Toast.Visible=false end
                end)
        end

        -- wait until the hub is on screen, then sniff for MM2 and pop the toast
        task.spawn(function()
                while ScreenGui.Parent and not unloading and not MM2ToastShown do
                        if Main.Visible and MM2IsMM2() then
                                MM2ShowToast()
                                break
                        end
                        task.wait(1)
                end
        end)

        -- ============ THEME CHAIN ============
        MM2BaseTheme=ApplyTheme
        ApplyTheme=function(theme)
                MM2BaseTheme(theme)
                for _,sec in ipairs(MM2Panels) do
                        Tween(sec,{BackgroundColor3=theme.PanelLight},0.2)
                end
                for _,st in ipairs(MM2Strokes) do
                        st.Color=theme.Accent
                        st.Transparency=0.65
                end
                for _,l in ipairs(MM2MutedLabels) do
                        l.TextColor3=theme.Muted
                end
                for _,paint in ipairs(MM2ThemeRefresh) do
                        paint()
                end
                if MM2Toast and MM2Toast.Parent then
                        MM2Toast.BackgroundColor3=theme.PanelLight
                        MM2ToastStroke.Color=theme.Accent
                        MM2ToastAccent.BackgroundColor3=theme.Accent
                end
                if MM2Note and MM2Note.Parent then
                        MM2Note.BackgroundColor3=theme.PanelLight
                        MM2NoteStroke.Color=theme.Accent
                        MM2NoteLabel.TextColor3=theme.Text
                end
                if MM2Pill and MM2Pill.Parent and not MM2PillDetected then
                        MM2Pill.TextColor3=theme.Muted
                end
                MM2Scroll.ScrollBarImageColor3=theme.Accent
        end

        -- ============ MASTER STOP ============
        -- connections stay armed (they are flag-gated), this only resets
        -- state and restores everything the tab touched
        function MM2StopAll()
                for key in pairs(MM2On) do
                        MM2On[key]=false
                end
                MM2AuraCD={}
                MM2FlingBusy=false
                MM2RestoreCollisions()
                MM2Pcall(function()
                        local h=MM2Hum(Player.Character)
                        if h then
                                h.WalkSpeed=16 h.JumpPower=50
                                if h.MaxHealth==math.huge or h.MaxHealth>1e6 then h.MaxHealth=100 end
                                if h.Health>100 then h.Health=100 end
                        end
                        local cam=workspace.CurrentCamera
                        if cam then cam.FieldOfView=70 end
                        local root=MM2MyRoot()
                        if root then root.AssemblyAngularVelocity=Vector3.new() end
                        if MM2DiscoSaved then
                                local l=game:GetService("Lighting")
                                l.Ambient=MM2DiscoSaved.Ambient
                                l.OutdoorAmbient=MM2DiscoSaved.OutdoorAmbient
                        end
                end)
                MM2TouchedSpeed=false MM2TouchedJump=false MM2TouchedFOV=false
        end

        MM2Engine={StopAll=MM2StopAll}

        ScreenGui.Destroying:Connect(function()
                pcall(function() MM2StopAll() end)
        end)

        task.spawn(function()
                while ScreenGui.Parent and not unloading do
                        task.wait(0.5)
                end
                pcall(function() MM2StopAll() end)
        end)
end
--========================================================
-- TOWER OF HELL TAB | SUMMIT DECK (NO GAME GATE)
-- The switches fire in ANY server: nothing asks "am I
-- really in Tower of Hell?" before acting. Tower of Hell
-- has no checkpoints at all -- so this deck gives you
-- the movement, the physics and the instant summit, all
-- of it client-authoritative (your own humanoid, your
-- own CFrame, zero remotes to guess).
--   * stats        -> walk speed + jump power sliders
--                     applied the instant you move them,
--                     re-applied every frame while they
--                     differ from default + STAT LOCK so
--                     a round reset can never eat them
--   * infinite     -> JumpRequest -> ChangeState chain,
--      jump           the classic input-level infjump
--   * noclip       -> collision strip on the physics
--                     step (RenderStepped + Heartbeat +
--                     Stepped + a 10 Hz watchdog), fully
--                     restored on switch off
--   * fly          -> velocity fly on your own root:
--                     WASD + Space/Shift on PC, hold
--                     JUMP to surge at the camera on
--                     mobile, hover-in-place when idle
--   * click TP     -> click / tap the world = teleport
--                     there (raycast + hub UI guard so
--                     clicking the hub itself never
--                     teleports you)
--   * checkpoints  -> SET + TP buttons: your own
--                     checkpoint system in a game that
--                     famously has none
--   * tower finder -> layered: child named "Tower" ->
--                     "tower"-ish child models -> the
--                     child model with the most parts
--                     (the tower dwarfs the lobby) ->
--                     deepest highest part fallback
--   * auto top     -> signature-watch: every new round
--                     (new tower model) you are
--                     teleported straight onto the top
--   * top beacon   -> neon beam + live height tag
--                     planted at the summit so you can
--                     see exactly where to go
--   * drive        -> RenderStepped + Heartbeat +
--                     Stepped events AND a 10 Hz
--                     watchdog loop, so the deck keeps
--                     pulsing even if the event
--                     connections die in an executor
--   * sentinels    -> every throttle stamp is seeded
--                     to -10 so a fresh os.clock() can
--                     never collide with a sentinel
-- legit LocalScript APIs only, every step pcall shielded.
--========================================================
do
local tohOk,tohErr=pcall(function()
ToHOn={StatLock=false,InfJump=false,Noclip=false,Fly=false,ClickTP=false,AutoTop=false,TopBeacon=false}
ToHVals={WalkSpeed=16,JumpPower=50,FlySpeed=60}
ToHTgl={}
ToHPage=Pages.TOWER

ToHPanels={}
ToHStrokes={}
ToHMutedLabels={}
ToHThemeRefresh={}

-- throttle sentinels (seeded -10: a fresh os.clock() can never collide)
ToHTowerCache=nil
ToHTowerCacheAt=-10
ToHTowerTopCache=nil
ToHTowerTopClimb=nil
ToHTowerTopCacheAt=-10
ToHAutoTopLastAt=-10
ToHAutoTopSig="none"
ToHAutoTopTPs=0
ToHTopTPs=0
ToHClickTPs=0
ToHCheckpoint=nil
ToHCheckpointY=nil
ToHBeaconPart=nil
ToHBeaconTag=nil
ToHBeaconText=nil
ToHMobileFlyUntil=-10
ToHLastPulseAt=-10
ToHPillState="scan"

function ToHPcall(fn) pcall(fn) end
function ToHChar() return Player and Player.Character end
function ToHRoot()
    local ch=ToHChar()
    return ch and (ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("Torso") or ch.PrimaryPart)
end
function ToHHumanoid()
    local ch=ToHChar()
    return ch and ch:FindFirstChildOfClass("Humanoid")
end

-- in a Tower of Hell server? this only picks the pill wording
-- and unlocks the deep fallback scan -- it NEVER blocks a switch
function ToHIsToH()
    if game.PlaceId==1962086868 then return true end
    if DetectedGame and DetectedGame.Name then
        local n=string.lower(tostring(DetectedGame.Name))
        if n:find("tower of hell",1,true) or n:find("tower",1,true) then return true end
    end
    if ToHTowerCache then return true end
    return false
end

-- any deck switch on?
function ToHArmed()
    return (ToHOn.StatLock or ToHOn.InfJump or ToHOn.Noclip or ToHOn.Fly
        or ToHOn.ClickTP or ToHOn.AutoTop or ToHOn.TopBeacon)==true
end

-- stats need enforcing while they differ from the game defaults
-- (or STAT LOCK pins them even at defaults)
function ToHShouldEnforce()
    return ToHOn.StatLock==true
        or (ToHVals.WalkSpeed or 16)~=16
        or (ToHVals.JumpPower or 50)~=50
end

------------------------------------------------------------
-- MOVEMENT (walk + jump, applied instantly, re-applied forever)
------------------------------------------------------------
function ToHApplyStats()
    local hum=ToHHumanoid()
    if not hum then return false end
    local ok=ToHPcall(function()
        hum.WalkSpeed=ToHVals.WalkSpeed or 16
        hum.JumpPower=ToHVals.JumpPower or 50
    end)
    return ok==nil or ok==true
end

function ToHResetStats()
    ToHVals.WalkSpeed=16
    ToHVals.JumpPower=50
    if ToHTgl.Walk then ToHTgl.Walk.Set(16) end
    if ToHTgl.Jump then ToHTgl.Jump.Set(50) end
    ToHApplyStats()
    ToHNotify("STATS RESET — walk 16 • jump 50 (game defaults)")
end

------------------------------------------------------------
-- INFINITE JUMP (input-level, works in any game)
------------------------------------------------------------
function ToHDoJump()
    local hum=ToHHumanoid()
    if not hum then return false end
    local ok=ToHPcall(function()
        if (hum.Health or 100)>0 then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end)
    return ok==nil or ok==true
end

-- one connection, alive for the whole session: JumpRequest also
-- feeds the mobile hold-jump flight below
ToHPcall(function()
    UIS.JumpRequest:Connect(function()
        if unloading then return end
        if ToHOn.Fly and UIS.TouchEnabled and not UIS.KeyboardEnabled then
            ToHMobileFlyUntil=os.clock()
        end
        if ToHOn.InfJump then
            ToHDoJump()
        end
    end)
end)

------------------------------------------------------------
-- NOCLIP (collision strip + full restore)
------------------------------------------------------------
function ToHNoclipTick()
    if not ToHOn.Noclip then return end
    local char=ToHChar()
    if not char then return end
    ToHPcall(function()
        for _,d in ipairs(char:GetDescendants()) do
            if d:IsA("BasePart") and d.CanCollide then d.CanCollide=false end
        end
    end)
end

function ToHNoclipRestore()
    local char=ToHChar()
    if not char then return end
    ToHPcall(function()
        for _,d in ipairs(char:GetDescendants()) do
            if d:IsA("BasePart") and d.Name~="HumanoidRootPart" then d.CanCollide=true end
        end
    end)
end

------------------------------------------------------------
-- FLY (own root velocity: WASD + Space/Shift, mobile = hold jump)
------------------------------------------------------------
function ToHFlyTick()
    if not ToHOn.Fly then return end
    local root=ToHRoot()
    if not root then return end
    ToHPcall(function()
        local cam=workspace.CurrentCamera
        if not cam or not cam.CFrame then return end
        local cf=cam.CFrame
        local look=cf.LookVector or Vector3.new(0,0,-1)
        local right=cf.RightVector or Vector3.new(1,0,0)
        local vel=Vector3.new(0,0,0)
        local moving=false
        if UIS.KeyboardEnabled then
            if UIS:IsKeyDown(Enum.KeyCode.W) then vel=vel+look moving=true end
            if UIS:IsKeyDown(Enum.KeyCode.S) then vel=vel-look moving=true end
            if UIS:IsKeyDown(Enum.KeyCode.A) then vel=vel-right moving=true end
            if UIS:IsKeyDown(Enum.KeyCode.D) then vel=vel+right moving=true end
            if UIS:IsKeyDown(Enum.KeyCode.Space) then vel=vel+Vector3.new(0,1,0) moving=true end
            if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then vel=vel-Vector3.new(0,1,0) moving=true end
        else
            -- mobile: hold JUMP to surge toward where the camera looks
            if os.clock()-ToHMobileFlyUntil<0.5 then
                vel=vel+look
                moving=true
            end
        end
        if moving then
            root.AssemblyLinearVelocity=vel.Unit*(ToHVals.FlySpeed or 60)
        else
            -- hover dead still while no input is held
            root.AssemblyLinearVelocity=Vector3.new(0,0,0)
        end
    end)
end

------------------------------------------------------------
-- CLICK TP (click / tap the world = teleport there)
------------------------------------------------------------
function ToHDoClickTP(px,py)
    local root=ToHRoot()
    if not root then
        ToHNotify("CLICK TP: your character is not spawned yet")
        return false
    end
    local hit=nil
    ToHPcall(function()
        local cam=workspace.CurrentCamera
        if not cam then return end
        local unitRay=cam:ViewportPointToRay(px,py)
        local origin=unitRay.Origin
        local dir=unitRay.Direction*1000
        local filter={root}
        local char=ToHChar()
        if char then filter[#filter+1]=char end
        local params=RaycastParams.new()
        params.FilterType=Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances=filter
        params.IgnoreWater=false
        local res=workspace:Raycast(origin,dir,params)
        if res and res.Position then hit=res.Position end
    end)
    if not hit then
        ToHNotify("CLICK TP: nothing to land on there — aim at the map")
        return false
    end
    ToHPcall(function()
        root.CFrame=CFrame.new(hit+Vector3.new(0,3,0))
    end)
    ToHClickTPs=ToHClickTPs+1
    ToHNotify("CLICK TP: landed")
    return true
end

-- one global input hook; the hub UI itself is guarded out
ToHPcall(function()
    UIS.InputBegan:Connect(function(input)
        if unloading or not ToHOn.ClickTP then return end
        local t=input.UserInputType
        if t~=Enum.UserInputType.MouseButton1 and t~=Enum.UserInputType.Touch then return end
        -- never teleport when the click lands on the hub UI itself
        local onGui=false
        ToHPcall(function()
            if PlayerGui and PlayerGui.GetGuiObjectsAtPosition then
                local objs=PlayerGui:GetGuiObjectsAtPosition(input.Position.X,input.Position.Y)
                if objs and #objs>0 then onGui=true end
            end
        end)
        if onGui then return end
        ToHDoClickTP(input.Position.X,input.Position.Y)
    end)
end)

------------------------------------------------------------
-- TOWER FINDER (layered, zero game gating)
------------------------------------------------------------
function ToHTowerNameish(n)
    local s=string.lower(tostring(n or ""))
    return #s>0 and s:find("tower",1,true)~=nil
end

function ToHTowerPartCount(model)
    local n=0
    ToHPcall(function()
        if model:IsA("BasePart") then n=1 return end
        for _,d in ipairs(model:GetDescendants()) do
            if d:IsA("BasePart") then n=n+1 end
        end
    end)
    return n
end

-- our own planted parts never count as the tower
function ToHIsBubbaPart(name)
    local s=tostring(name or "")
    return s:sub(1,5)=="Bubba" or s=="BubbaBallGlow"
end

function ToHFindTower(force)
    local now=os.clock()
    if ToHTowerCache then
        if not ToHTowerCache.Parent then
            ToHTowerCache=nil
        elseif not force and now-ToHTowerCacheAt<1.0 then
            return ToHTowerCache
        end
    end
    local found=nil
    -- 1) a workspace child literally named "Tower" (a real model with
    --    real parts in it -- never a stray decoy part)
    ToHPcall(function()
        local c=workspace:FindFirstChild("Tower")
        if c and (c:IsA("Model") or c:IsA("Folder")) and ToHTowerPartCount(c)>=8 then found=c end
    end)
    -- 2) a "tower"-ish child model with actual parts in it
    if not found then
        ToHPcall(function()
            local best=nil
            local bestCount=0
            for _,c in ipairs(workspace:GetChildren()) do
                if ToHTowerNameish(c.Name) and (c:IsA("Model") or c:IsA("Folder")) then
                    local n=ToHTowerPartCount(c)
                    if n>bestCount then
                        bestCount=n
                        best=c
                    end
                end
            end
            if best and bestCount>0 then found=best end
        end)
    end
    -- 3) the child model with the most parts (the tower dwarfs the
    --    lobby; player characters are skipped by their Humanoid)
    if not found then
        ToHPcall(function()
            local best=nil
            local bestCount=7
            for _,c in ipairs(workspace:GetChildren()) do
                if c:IsA("Model") and not c:FindFirstChildOfClass("Humanoid") then
                    local n=ToHTowerPartCount(c)
                    if n>bestCount then
                        bestCount=n
                        best=c
                    end
                end
            end
            if best then found=best end
        end)
    end
    -- 4) fallback (only while we know we're in Tower of Hell): the
    --    highest real part on the map, minus our own Bubba parts
    if not found and ToHIsToH() then
        ToHPcall(function()
            local best=nil
            local bestY=-math.huge
            for _,d in ipairs(workspace:GetDescendants()) do
                if d:IsA("BasePart") and not ToHIsBubbaPart(d.Name) then
                    local y=d.Position.Y
                    if y>bestY then
                        bestY=y
                        best=d
                    end
                end
            end
            if best then
                found=best:IsA("Model") and best or best.Parent
            end
        end)
    end
    if found then
        ToHTowerCache=found
        ToHTowerCacheAt=now
    end
    return found
end

------------------------------------------------------------
-- SUMMIT MATH (top position + climb height, straight from parts)
------------------------------------------------------------
function ToHTowerTop(force)
    local now=os.clock()
    if not force and ToHTowerTopCache and now-ToHTowerTopCacheAt<1.0 then
        return ToHTowerTopCache,ToHTowerTopClimb
    end
    local tower=ToHFindTower(force)
    if not tower then return nil,nil end
    local count=0
    local maxY=-math.huge
    local minY=math.huge
    local topX=0
    local topZ=0
    local topN=0
    ToHPcall(function()
        local list
        if tower:IsA("BasePart") then
            list={tower}
        else
            list=tower:GetDescendants()
        end
        for _,d in ipairs(list) do
            if d:IsA("BasePart") and not ToHIsBubbaPart(d.Name) then
                count=count+1
                local p=d.Position
                if p.Y>maxY then maxY=p.Y end
                if p.Y<minY then minY=p.Y end
            end
        end
        if count>0 then
            for _,d in ipairs(list) do
                if d:IsA("BasePart") and not ToHIsBubbaPart(d.Name) and d.Position.Y>=maxY-12 then
                    topX=topX+d.Position.X
                    topZ=topZ+d.Position.Z
                    topN=topN+1
                end
            end
        end
    end)
    if count==0 or topN==0 then return nil,nil end
    ToHTowerTopCache=Vector3.new(topX/topN,maxY,topZ/topN)
    ToHTowerTopClimb=maxY-minY
    ToHTowerTopCacheAt=now
    return ToHTowerTopCache,ToHTowerTopClimb
end

------------------------------------------------------------
-- TELEPORT TO TOP (instant summit, no game gate)
------------------------------------------------------------
function ToHTeleportTop()
    local root=ToHRoot()
    if not root then
        ToHNotify("TP TO TOP: your character is not spawned yet")
        return false
    end
    local top=ToHTowerTop(true)
    if not top then
        ToHNotify("TP TO TOP: no tower found yet — hit SCAN TOWER")
        return false
    end
    ToHPcall(function()
        root.CFrame=CFrame.new(top+Vector3.new(0,4,0))
    end)
    ToHTopTPs=ToHTopTPs+1
    ToHNotify("TP TO TOP: landed at "..tostring(math.floor(top.Y+0.5)).." studs — the summit is yours")
    return true
end

------------------------------------------------------------
-- AUTO TOP (every new round = a new tower model = a new signature)
------------------------------------------------------------
function ToHAutoTopTick()
    if not ToHOn.AutoTop then return end
    local now=os.clock()
    if now-ToHAutoTopLastAt<1.0 then return end
    ToHAutoTopLastAt=now
    local tower=ToHFindTower()
    local sig=tower and (tostring(tower.Name)..":"..tostring(ToHTowerPartCount(tower))) or "none"
    if sig~=ToHAutoTopSig then
        ToHAutoTopSig=sig
        if tower then
            if ToHTeleportTop() then
                ToHAutoTopTPs=ToHAutoTopTPs+1
                ToHNotify("AUTO TOP: new tower locked → teleported onto the top")
            end
        end
    end
end

------------------------------------------------------------
-- CHECKPOINTS (Tower of Hell has none — this tab is yours)
------------------------------------------------------------
function ToHPaintCheckpoint()
    if ToHCheckpointLabel and ToHCheckpointLabel.Parent then
        if ToHCheckpoint then
            ToHCheckpointLabel.Text="CHECKPOINT: "..tostring(math.floor((ToHCheckpointY or 0)+0.5)).." STUDS UP  •  TP ANYTIME"
        else
            ToHCheckpointLabel.Text="CHECKPOINT: NONE SET YET"
        end
    end
end

function ToHSetCheckpoint()
    local root=ToHRoot()
    if not root then
        ToHNotify("CHECKPOINT: your character is not spawned yet")
        return
    end
    ToHCheckpoint=root.CFrame
    ToHPcall(function() ToHCheckpointY=root.Position.Y end)
    ToHPaintCheckpoint()
    ToHNotify("CHECKPOINT SAVED at "..tostring(math.floor((ToHCheckpointY or root.Position.Y)+0.5)).." studs")
end

function ToHTeleportCheckpoint()
    if not ToHCheckpoint then
        ToHNotify("CHECKPOINT: none set yet — hit SET CHECKPOINT first")
        return
    end
    local root=ToHRoot()
    if not root then return end
    local back=ToHCheckpoint
    ToHPcall(function() root.CFrame=back end)
    ToHPaintCheckpoint()
    ToHNotify("BACK TO CHECKPOINT — climb on from here")
end

------------------------------------------------------------
-- TOP BEACON (neon beam + live height tag at the summit)
------------------------------------------------------------
function ToHUpdateBeacon()
    ToHPcall(function()
        if ToHOn.TopBeacon then
            local top,climb=ToHTowerTop()
            if top then
                if not (ToHBeaconPart and ToHBeaconPart.Parent) then
                    ToHBeaconPart=Create("Part",{
                        Name="BubbaTopBeacon",
                        Anchored=true,
                        CanCollide=false,
                        CanTouch=false,
                        CanQuery=false,
                        Transparency=0.55,
                        Color=UIAccent,
                        Material=Enum.Material.Neon
                    },workspace)
                    ToHBeaconTag=Create("BillboardGui",{
                        Name="BubbaTopBeaconTag",
                        Size=UDim2.fromOffset(170,20),
                        StudsOffset=Vector3.new(0,4,0),
                        AlwaysOnTop=true,
                        Adornee=ToHBeaconPart
                    },ToHBeaconPart)
                    ToHBeaconText=Create("TextLabel",{
                        Name="TagText",
                        Size=UDim2.fromScale(1,1),
                        BackgroundTransparency=1,
                        Text="TOP",
                        TextColor3=UIAccent,
                        TextSize=11,
                        Font=Enum.Font.GothamBlack,
                        TextStrokeTransparency=0.4
                    },ToHBeaconTag)
                end
                local height=math.max(climb or 60,24)
                ToHBeaconPart.Size=Vector3.new(0.6,height,0.6)
                ToHBeaconPart.CFrame=CFrame.new(top.X,top.Y-height/2,top.Z)
                if ToHBeaconText then
                    ToHBeaconText.Text="TOP  •  "..tostring(math.floor(top.Y+0.5)).." STUDS"
                end
            end
        else
            if ToHBeaconPart and ToHBeaconPart.Parent then
                ToHBeaconPart:Destroy()
            end
            ToHBeaconPart=nil
            ToHBeaconTag=nil
            ToHBeaconText=nil
        end
    end)
end

------------------------------------------------------------
-- ENGINE DRIVE (stats + noclip + fly, every frame + watchdog)
------------------------------------------------------------
function ToHPulse()
    if unloading then return end
    ToHLastPulseAt=os.clock()
    if ToHShouldEnforce() then ToHApplyStats() end
    if ToHArmed() then
        ToHNoclipTick()
        ToHFlyTick()
    end
end

ToHPcall(function()
    local RunService=game:GetService("RunService")
    RunService.RenderStepped:Connect(function()
        pcall(ToHPulse)
    end)
    RunService.Heartbeat:Connect(function()
        pcall(ToHPulse)
    end)
    RunService.Stepped:Connect(function()
        pcall(ToHPulse)
    end)
end)

-- watchdog: if all three event connections ever die (executor
-- quirk, handler error), a plain loop keeps the deck alive --
-- this is the bypass that makes the switches impossible to kill
task.spawn(function()
    while ScreenGui.Parent and not unloading do
        task.wait(0.1)
        if os.clock()-ToHLastPulseAt>0.3 then
            pcall(ToHPulse)
        end
    end
end)

-- round reset watch: a fresh character after a new round gets its
-- stats re-applied, and AUTO TOP gets one more shot at the summit
ToHPcall(function()
    Player.CharacterAdded:Connect(function()
        if ToHShouldEnforce() then
            task.delay(0.5,function()
                if not unloading then ToHApplyStats() end
            end)
        end
        if ToHOn.AutoTop then
            task.delay(0.6,function()
                if ToHOn.AutoTop and not unloading then
                    ToHTeleportTop()
                end
            end)
        end
    end)
end)

------------------------------------------------------------
-- SHARED NOTIFICATION
------------------------------------------------------------
ToHNote=Create("Frame",{
    Name="ToHNote",
    AnchorPoint=Vector2.new(1,1),
    Position=UDim2.new(1,340,1,-124),
    Size=UDim2.fromOffset(300,34),
    BackgroundColor3=CurrentTheme.PanelLight,
    BorderSizePixel=0,
    Visible=false,
    ZIndex=330
},ScreenGui)
Round(ToHNote,8)
ToHNoteStroke=Stroke(ToHNote,UIAccent,0.4,1)
ToHNoteLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(12,0),
    Size=UDim2.new(1,-24,1,0),
    BackgroundTransparency=1,
    Text="",
    TextColor3=CurrentTheme.Text,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd,
    ZIndex=331
},ToHNote)
ToHNoteToken=0
function ToHNotify(msg)
    if unloading or not ToHNote or not ToHNote.Parent then return end
    ToHNoteToken=ToHNoteToken+1
    local tok=ToHNoteToken
    ToHNoteLabel.Text=tostring(msg)
    ToHNote.Visible=true
    ToHNote.Position=UDim2.new(1,340,1,-124)
    Tween(ToHNote,{Position=UDim2.new(1,-16,1,-124)},0.3,Enum.EasingStyle.Quart)
    task.delay(2.6,function()
        if unloading or tok~=ToHNoteToken then return end
        local tw=Tween(ToHNote,{Position=UDim2.new(1,340,1,-124)},0.3,Enum.EasingStyle.Quart)
        if tw then tw.Completed:Wait() end
        if tok==ToHNoteToken and ToHNote.Parent then ToHNote.Visible=false end
    end)
end

------------------------------------------------------------
-- PAGE CHROME
------------------------------------------------------------
Create("TextLabel",{
    Position=UDim2.fromOffset(20,12),
    Size=UDim2.new(1,-40,0,25),
    BackgroundTransparency=1,
    Text="Tower of Hell",
    TextColor3=CurrentTheme.Text,
    TextSize=18,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},ToHPage)

Create("TextLabel",{
    Position=UDim2.fromOffset(21,37),
    Size=UDim2.new(1,-42,0,18),
    BackgroundTransparency=1,
    Text="Speed, noclip, fly, click TP and the instant summit — no game gate.",
    TextColor3=CurrentTheme.Muted,
    TextSize=10,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},ToHPage)

ToHPill=Create("TextLabel",{
    Name="ToHPill",
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-20,0,16),
    Size=UDim2.fromOffset(250,16),
    BackgroundTransparency=1,
    Text="●  MOVEMENT DECK ARMED — ANY SERVER",
    TextColor3=CurrentTheme.Muted,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Right
},ToHPage)
ToHPill:SetAttribute("MutedText",true)

ToHScroll=Create("ScrollingFrame",{
    Name="ToHScroll",
    Position=UDim2.fromOffset(20,65),
    Size=UDim2.new(1,-40,1,-78),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ScrollBarThickness=3,
    ScrollBarImageColor3=UIAccent,
    ScrollingDirection=Enum.ScrollingDirection.Y,
    CanvasSize=UDim2.new(0,0,0,1094),
    AutomaticCanvasSize=Enum.AutomaticSize.None
},ToHPage)
ToHScroll.ScrollBarImageTransparency=0.15

function ToHSection(title,desc,height,order)
    local sec=Create("Frame",{
        Name="TOH"..title,
        Position=UDim2.fromOffset(0,order),
        Size=UDim2.new(1,0,0,height),
        BackgroundColor3=CurrentTheme.PanelLight,
        BorderSizePixel=0
    },ToHScroll)
    Round(sec,9)
    local st=Stroke(sec,Color3.fromRGB(55,55,65),0.45)
    table.insert(ToHPanels,sec)
    table.insert(ToHStrokes,st)
    Create("TextLabel",{
        Position=UDim2.fromOffset(13,10),
        Size=UDim2.new(1,-26,0,17),
        BackgroundTransparency=1,
        Text=title,
        TextColor3=CurrentTheme.Text,
        TextSize=11,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left
    },sec)
    local sub=Create("TextLabel",{
        Position=UDim2.fromOffset(13,28),
        Size=UDim2.new(1,-26,0,14),
        BackgroundTransparency=1,
        Text=desc,
        TextColor3=CurrentTheme.Muted,
        TextSize=8,
        Font=Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left
    },sec)
    table.insert(ToHMutedLabels,sub)
    return sec
end

function ToHToggle(parent,label,y,key,onFlip)
    Create("TextLabel",{
        Position=UDim2.fromOffset(13,y),
        Size=UDim2.new(1,-84,0,16),
        BackgroundTransparency=1,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Left
    },parent)
    local pill=Create("TextButton",{
        Name=label.."Switch",
        AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-13,0,y-3),
        Size=UDim2.fromOffset(46,22),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0,
        Text="",
        AutoButtonColor=false
    },parent)
    Round(pill,11)
    local knob=Create("Frame",{
        AnchorPoint=Vector2.new(0,0.5),
        Position=UDim2.fromOffset(3,11),
        Size=UDim2.fromOffset(16,16),
        BackgroundColor3=CurrentTheme.Muted,
        BorderSizePixel=0
    },pill)
    Round(knob,8)
    local function paint()
        if ToHOn[key] then
            Tween(pill,{BackgroundColor3=UIAccent:Lerp(Color3.new(0,0,0),0.55)},0.18)
            Tween(knob,{Position=UDim2.fromOffset(27,11),BackgroundColor3=UIAccent},0.18,Enum.EasingStyle.Back)
        else
            Tween(pill,{BackgroundColor3=CurrentTheme.Panel},0.18)
            Tween(knob,{Position=UDim2.fromOffset(3,11),BackgroundColor3=CurrentTheme.Muted},0.18)
        end
    end
    paint()
    table.insert(ToHThemeRefresh,paint)
    pill.Activated:Connect(function()
        if unloading then return end
        ToHOn[key]=not ToHOn[key]
        paint()
        if onFlip then onFlip(ToHOn[key]) end
    end)
    local handle={}
    function handle.Set(v)
        ToHOn[key]=v and true or false
        paint()
        if onFlip then onFlip(ToHOn[key]) end
    end
    return handle
end

function ToHSlider(parent,label,y,min,max,key,onMove)
    local initial=ToHVals[key]
    Create("TextLabel",{
        Position=UDim2.fromOffset(13,y),
        Size=UDim2.new(1,-120,0,15),
        BackgroundTransparency=1,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Left
    },parent)
    local readout=Create("TextLabel",{
        AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-13,0,y),
        Size=UDim2.fromOffset(70,15),
        BackgroundTransparency=1,
        Text=tostring(initial),
        TextColor3=UIAccent,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Right
    },parent)
    local track=Create("Frame",{
        Position=UDim2.fromOffset(13,y+19),
        Size=UDim2.new(1,-96,0,6),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0
    },parent)
    Round(track,3)
    local alpha=math.clamp((initial-min)/(max-min),0,1)
    local fill=Create("Frame",{
        Size=UDim2.new(alpha,0,1,0),
        BackgroundColor3=UIAccent,
        BorderSizePixel=0
    },track)
    Round(fill,3)
    local knob=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(alpha,0,0.5,0),
        Size=UDim2.fromOffset(14,14),
        BackgroundColor3=CurrentTheme.Text,
        BorderSizePixel=0
    },track)
    Round(knob,7)
    local function paintVal(v)
        local a=math.clamp((v-min)/(max-min),0,1)
        fill.Size=UDim2.new(a,0,1,0)
        knob.Position=UDim2.new(a,0,0.5,0)
        readout.Text=tostring(v)
    end
    local draggingSlider=false
    track.InputBegan:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            draggingSlider=true
        end
    end)
    UIS.InputEnded:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            draggingSlider=false
        end
    end)
    UIS.InputChanged:Connect(function(input)
        if draggingSlider and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
            local a=math.clamp((input.Position.X-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)
            local val=math.floor(min+(max-min)*a+0.5)
            paintVal(val)
            ToHVals[key]=val
            if onMove then onMove(val) end
        end
    end)
    local handle={}
    function handle.Set(v)
        local val=math.clamp(math.floor((tonumber(v) or min)+0.5),min,max)
        paintVal(val)
        ToHVals[key]=val
        if onMove then onMove(val) end
    end
    return handle
end

function ToHButton(parent,label,x,anchorRight,y,w,h,onclick)
    local btn=Create("TextButton",{
        Name="ToHBtn"..label,
        AnchorPoint=anchorRight and Vector2.new(1,0) or Vector2.new(0,0),
        Position=anchorRight and UDim2.new(1,-13,0,y) or UDim2.fromOffset(x,y),
        Size=UDim2.fromOffset(w,h),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        AutoButtonColor=false
    },parent)
    Round(btn,6)
    local st=Stroke(btn,UIAccent,0.5)
    table.insert(ToHStrokes,st)
    local function paint(on)
        Tween(btn,{BackgroundColor3=on and UIAccent:Lerp(Color3.new(0,0,0),0.65) or CurrentTheme.Panel},0.12)
    end
    btn.MouseEnter:Connect(function() if not unloading then paint(true) end end)
    btn.MouseLeave:Connect(function() if not unloading then paint(false) end end)
    btn.Activated:Connect(function()
        if unloading then return end
        paint(true)
        task.delay(0.12,function() paint(false) end)
        local ok,err=pcall(onclick)
        if not ok then warn("[BUBBA TOH]: button error:",err) end
    end)
    table.insert(ToHThemeRefresh,function() paint(false) end)
    return btn
end

------------------------------------------------------------
-- STATUS LOOP (pill + live labels + auto top + beacon, any game)
------------------------------------------------------------
task.spawn(function()
    while ScreenGui.Parent and not unloading do
        pcall(function()
            local root=ToHRoot()
            -- enforcement re-apply (also covers new characters after a round reset)
            if ToHShouldEnforce() then ToHApplyStats() end
            ToHAutoTopTick()
            ToHUpdateBeacon()
            if ToHPill and ToHPill.Parent then
                local top=ToHTowerTop()
                if top then
                    if ToHPillState~="locked" then
                        ToHPillState="locked"
                        ToHPill.TextColor3=UIAccent
                        ToHPill:SetAttribute("MutedText",false)
                    end
                    ToHPill.Text="●  TOWER LOCKED  •  TOP AT "..tostring(math.floor(top.Y+0.5)).." STUDS"
                elseif ToHIsToH() then
                    if ToHPillState~="waiting" then
                        ToHPillState="waiting"
                        ToHPill.TextColor3=UIAccent
                        ToHPill:SetAttribute("MutedText",false)
                    end
                    ToHPill.Text="●  IN TOWER OF HELL  •  FINDING THE TOWER..."
                elseif ToHArmed() then
                    if ToHPillState~="live" then
                        ToHPillState="live"
                        ToHPill.TextColor3=UIAccent
                        ToHPill:SetAttribute("MutedText",false)
                    end
                    ToHPill.Text="●  MOVEMENT DECK LIVE — ANY SERVER"
                else
                    if ToHPillState~="scan" then
                        ToHPillState="scan"
                        ToHPill.TextColor3=CurrentTheme.Muted
                        ToHPill:SetAttribute("MutedText",true)
                    end
                    ToHPill.Text="●  MOVEMENT DECK ARMED — ANY SERVER"
                end
            end
            if ToHStatsLabel and ToHStatsLabel.Parent then
                ToHStatsLabel.Text="STATS: WALK "..tostring(ToHVals.WalkSpeed).."  •  JUMP "..tostring(ToHVals.JumpPower)
                    ..(ToHOn.StatLock and "  •  LOCKED" or "  •  APPLIED")
            end
            if ToHFlyLabel and ToHFlyLabel.Parent then
                if ToHOn.Fly then
                    ToHFlyLabel.Text="FLY: LIVE  •  "..tostring(ToHClickTPs).." CLICK TPs"
                    ToHFlyLabel.TextColor3=UIAccent
                else
                    ToHFlyLabel.Text="FLY: OFF  •  "..tostring(ToHClickTPs).." CLICK TPs"
                    ToHFlyLabel.TextColor3=CurrentTheme.Muted
                end
            end
            if ToHTowerLabel and ToHTowerLabel.Parent then
                local top=ToHTowerTopCache
                if top and ToHTowerCache then
                    ToHTowerLabel.Text="TOWER: "..string.upper(tostring(ToHTowerCache.Name)).."  •  TOP AT "..tostring(math.floor(top.Y+0.5)).." STUDS"
                else
                    ToHTowerLabel.Text="TOWER: NOT FOUND YET  •  HIT SCAN TOWER"
                end
            end
            if ToHProgressLabel and ToHProgressLabel.Parent then
                local top=ToHTowerTopCache
                if root and top and ToHTowerTopClimb and ToHTowerTopClimb>0 then
                    local base=top.Y-ToHTowerTopClimb
                    local frac=math.clamp((root.Position.Y-base)/ToHTowerTopClimb,0,1)
                    ToHProgressLabel.Text="CLIMB: "..tostring(math.floor(root.Position.Y+0.5)).." STUDS UP  •  "..tostring(math.floor(frac*100+0.5)).."% TO THE TOP"
                else
                    ToHProgressLabel.Text="CLIMB: WAITING FOR YOU + THE TOWER"
                end
            end
            if ToHCheckpointLabel and ToHCheckpointLabel.Parent then
                ToHPaintCheckpoint()
            end
            if ToHEngineLabel and ToHEngineLabel.Parent then
                if ToHArmed() or ToHShouldEnforce() then
                    ToHEngineLabel.Text="ENGINE: LIVE — WATCHDOG PULSING  •  "..tostring(ToHTopTPs).." TOP TPs"
                    ToHEngineLabel.TextColor3=UIAccent
                else
                    ToHEngineLabel.Text="ENGINE: OFF — FLIP ANY SWITCH, IT FIRES IN ANY GAME"
                    ToHEngineLabel.TextColor3=CurrentTheme.Muted
                end
            end
        end)
        task.wait(0.25)
    end
end)

------------------------------------------------------------
-- SECTIONS + CONTROLS
------------------------------------------------------------
-- MOVEMENT (y 0, height 302)
ToHSecMove=ToHSection("MOVEMENT","Walk speed + jump power, applied instantly, kept forever.",302,0)
ToHTgl.Walk=ToHSlider(ToHSecMove,"WALK SPEED",46,16,100,"WalkSpeed",function(v)
    ToHApplyStats()
end)
ToHTgl.Jump=ToHSlider(ToHSecMove,"JUMP POWER",92,50,200,"JumpPower",function(v)
    ToHApplyStats()
end)
ToHTgl.Lock=ToHToggle(ToHSecMove,"STAT LOCK (SURVIVE ROUND RESETS)",138,"StatLock",function(on)
    if on then
        ToHApplyStats()
        ToHNotify("Stat lock on — walk + jump are pinned, resets can't eat them")
    else
        ToHNotify("Stat lock off")
    end
end)
ToHTgl.Inf=ToHToggle(ToHSecMove,"INFINITE JUMP",172,"InfJump",function(on)
    if on then
        ToHDoJump()
        ToHNotify("Infinite jump on — hold space and fly up the tower")
    else
        ToHNotify("Infinite jump off")
    end
end)
ToHButton(ToHSecMove,"RESET STATS",13,false,206,150,26,function()
    ToHResetStats()
end)
ToHStatsLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(13,240),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="STATS: WALK 16  •  JUMP 50  •  APPLIED",
    TextColor3=UIAccent,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},ToHSecMove)
ToHEngineLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(13,258),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="ENGINE: OFF — FLIP ANY SWITCH, IT FIRES IN ANY GAME",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},ToHSecMove)
table.insert(ToHMutedLabels,ToHEngineLabel)
local tohMoveNote=Create("TextLabel",{
    Position=UDim2.fromOffset(13,280),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="SLIDERS APPLY INSTANTLY AND RE-APPLY THEMSELVES EVERY FRAME — NO GAME GATE.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},ToHSecMove)
table.insert(ToHMutedLabels,tohMoveNote)

-- PHYSICS (y 314, height 240)
ToHSecPhys=ToHSection("PHYSICS","Noclip and free flight on your own character.",240,314)
ToHTgl.Noclip=ToHToggle(ToHSecPhys,"NOCLIP (WALK THROUGH WALLS)",46,"Noclip",function(on)
    if on then
        ToHNoclipTick()
        ToHNotify("Noclip on — straight through every obstacle")
    else
        ToHNoclipRestore()
        ToHNotify("Noclip off — collisions restored")
    end
end)
ToHTgl.Fly=ToHToggle(ToHSecPhys,"FLY (WASD + SPACE / SHIFT)",84,"Fly",function(on)
    if on then
        ToHFlyTick()
        ToHNotify("Fly on — WASD to move, Space up, Shift down; mobile holds JUMP")
    else
        local root=ToHRoot()
        if root then ToHPcall(function() root.AssemblyLinearVelocity=Vector3.new(0,0,0) end) end
        ToHNotify("Fly off — gravity has you back")
    end
end)
ToHTgl.FlySpeed=ToHSlider(ToHSecPhys,"FLY SPEED",126,20,150,"FlySpeed")
local tohFlyNote=Create("TextLabel",{
    Position=UDim2.fromOffset(13,172),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="PC: W A S D MOVE • SPACE UP • SHIFT DOWN. HOVERS DEAD STILL WHEN IDLE.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},ToHSecPhys)
table.insert(ToHMutedLabels,tohFlyNote)
local tohFlyNote2=Create("TextLabel",{
    Position=UDim2.fromOffset(13,186),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="MOBILE: HOLD JUMP TO SURGE TOWARD WHERE THE CAMERA LOOKS.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},ToHSecPhys)
table.insert(ToHMutedLabels,tohFlyNote2)
ToHFlyLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(13,212),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="FLY: OFF  •  0 CLICK TPs",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},ToHSecPhys)

-- TELEPORT (y 566, height 200)
ToHSecTP=ToHSection("TELEPORT","Click TP plus your own checkpoint system.",200,566)
ToHTgl.Click=ToHToggle(ToHSecTP,"CLICK TP (CLICK / TAP THE WORLD)",46,"ClickTP",function(on)
    if on then
        ToHNotify("Click TP on — click anywhere on the map to teleport there")
    else
        ToHNotify("Click TP off")
    end
end)
local tohClickNote=Create("TextLabel",{
    Position=UDim2.fromOffset(13,80),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="CLICKS ON THE HUB ITSELF ARE IGNORED — ONLY WORLD CLICKS TELEPORT YOU.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},ToHSecTP)
table.insert(ToHMutedLabels,tohClickNote)
ToHButton(ToHSecTP,"SET CHECKPOINT",13,false,112,150,26,function()
    ToHSetCheckpoint()
end)
ToHButton(ToHSecTP,"TP TO CHECKPOINT",13,true,112,150,26,function()
    ToHTeleportCheckpoint()
end)
ToHCheckpointLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(13,146),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="CHECKPOINT: NONE SET YET",
    TextColor3=UIAccent,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},ToHSecTP)
local tohCpNote=Create("TextLabel",{
    Position=UDim2.fromOffset(13,172),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="THE TOWER HAS NO CHECKPOINTS AT ALL — SET YOUR OWN MID-CLIMB.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},ToHSecTP)
table.insert(ToHMutedLabels,tohCpNote)

-- TOWER (y 778, height 300)
ToHSecTower=ToHSection("TOWER","Find the tower, own the summit, win every round.",300,778)
ToHButton(ToHSecTower,"TP TO TOP",13,false,46,170,26,function()
    ToHTeleportTop()
end)
ToHTgl.AutoTop=ToHToggle(ToHSecTower,"AUTO TOP (EVERY NEW ROUND)",92,"AutoTop",function(on)
    if on then
        ToHAutoTopSig="none"
        ToHAutoTopLastAt=-10
        ToHAutoTopTick()
        ToHNotify("Auto top on — every fresh tower teleports you onto its top")
    else
        ToHNotify("Auto top off")
    end
end)
ToHTgl.Beacon=ToHToggle(ToHSecTower,"TOP BEACON (NEON BEAM + HEIGHT)",130,"TopBeacon",function(on)
    if on then
        ToHUpdateBeacon()
        ToHNotify("Top beacon on — neon beam planted on the summit")
    else
        ToHUpdateBeacon()
        ToHNotify("Top beacon off")
    end
end)
ToHButton(ToHSecTower,"SCAN TOWER",13,false,168,150,26,function()
    local tower=ToHFindTower(true)
    local top=ToHTowerTop(true)
    if tower and top then
        ToHNotify("TOWER SCAN: "..string.upper(tostring(tower.Name)).." • top at "..tostring(math.floor(top.Y+0.5)).." studs")
    else
        ToHNotify("TOWER SCAN: no tower on the map yet — the finder stays armed")
    end
end)
ToHTowerLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(13,204),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="TOWER: NOT FOUND YET  •  HIT SCAN TOWER",
    TextColor3=UIAccent,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},ToHSecTower)
ToHProgressLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(13,224),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="CLIMB: WAITING FOR YOU + THE TOWER",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},ToHSecTower)
local tohTowerNote=Create("TextLabel",{
    Position=UDim2.fromOffset(13,252),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="LAYERED FINDER: TOWER BY NAME, THEN BY PART COUNT (THE TOWER DWARFS THE LOBBY).",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},ToHSecTower)
table.insert(ToHMutedLabels,tohTowerNote)

------------------------------------------------------------
-- CLEANUP + THEME CHAIN
------------------------------------------------------------
function ToHStopAll()
    ToHPcall(function()
        ToHOn.StatLock=false ToHOn.InfJump=false ToHOn.Noclip=false
        ToHOn.Fly=false ToHOn.ClickTP=false ToHOn.AutoTop=false ToHOn.TopBeacon=false
        ToHVals.WalkSpeed=16
        ToHVals.JumpPower=50
        ToHApplyStats()
        ToHNoclipRestore()
        local root=ToHRoot()
        if root then root.AssemblyLinearVelocity=Vector3.new(0,0,0) end
        if ToHBeaconPart and ToHBeaconPart.Parent then
            ToHBeaconPart:Destroy()
        end
        ToHBeaconPart=nil
        ToHBeaconTag=nil
        ToHBeaconText=nil
    end)
end

ScreenGui.Destroying:Connect(function()
    pcall(function() ToHStopAll() end)
end)

task.spawn(function()
    while ScreenGui.Parent and not unloading do
        task.wait(0.5)
    end
    pcall(function() ToHStopAll() end)
end)

ToHBaseTheme=ApplyTheme
ApplyTheme=function(theme)
    ToHBaseTheme(theme)
    for _,sec in ipairs(ToHPanels) do
        Tween(sec,{BackgroundColor3=theme.PanelLight},0.2)
    end
    for _,st in ipairs(ToHStrokes) do
        st.Color=theme.Accent
        st.Transparency=0.65
    end
    for _,l in ipairs(ToHMutedLabels) do
        l.TextColor3=theme.Muted
    end
    if ToHStatsLabel and ToHStatsLabel.Parent then
        ToHStatsLabel.TextColor3=theme.Accent
    end
    if ToHTowerLabel and ToHTowerLabel.Parent then
        ToHTowerLabel.TextColor3=theme.Accent
    end
    if ToHCheckpointLabel and ToHCheckpointLabel.Parent then
        ToHCheckpointLabel.TextColor3=theme.Accent
    end
    if ToHFlyLabel and ToHFlyLabel.Parent and not ToHOn.Fly then
        ToHFlyLabel.TextColor3=theme.Muted
    end
    for _,paint in ipairs(ToHThemeRefresh) do
        paint()
    end
    if ToHPill and ToHPill.Parent then
        if ToHPillState=="scan" then
            ToHPill.TextColor3=theme.Muted
        else
            ToHPill.TextColor3=theme.Accent
        end
    end
    if ToHNote and ToHNote.Parent then
        ToHNote.BackgroundColor3=theme.PanelLight
        ToHNoteStroke.Color=theme.Accent
        ToHNoteLabel.TextColor3=theme.Text
    end
end
end)
if not tohOk then warn("[BUBBA TOH]:",tohErr) end
end





--========================================================
-- FREE ENGINES + SETTINGS CAMERA / WORLD SECTIONS
-- The FREEBIES tab is gone: the two keepers (camera FOV +
-- time of day) now live at the bottom of the SETTINGS tab,
-- right under the theme picker. The FPS booster, mini HUD,
-- rainbow name and spin bot engines keep running behind the
-- HOME quick action cards (their handles are kept below).
-- legit LocalScript APIs only; every step is pcall shielded
-- so a missing service can never kill the hub.
--========================================================
do
local freeOk,freeErr=pcall(function()
FreeOn={FpsBoost=false,MiniHud=false,RainbowName=false,SpinBot=false}
FreeVals={Fov=70,ClockTime=14,SpinSpeed=8}

FreePanels={}
FreeStrokes={}
FreeMutedLabels={}
FreeThemeRefresh={}
FreeFpsFrames=0
FreeFpsShown="--"
FreeSpinAngle=0
FreeSavedLighting=nil
FreeDisabledFx={}
FreeDisabledPost={}

-- the host the two sections build into (the real settings
-- scroll), plus the live tab list -- both also read by the
-- status checks
FreeSettingsHost=SettingsScroll or Pages.SETTINGS
FreeTabNames=TabNames

function FreePcall(fn) pcall(fn) end

function FreeChar() return Player and Player.Character end
function FreeRoot()
    local ch=FreeChar()
    return ch and (ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("Torso") or ch.PrimaryPart)
end
function FreeHum()
    local ch=FreeChar()
    return ch and ch:FindFirstChildOfClass("Humanoid")
end

------------------------------------------------------------
-- SHARED NOTIFICATION (bottom-right status line)
------------------------------------------------------------
FreeNote=Create("Frame",{
    Name="FreeNote",
    AnchorPoint=Vector2.new(1,1),
    Position=UDim2.new(1,340,1,-124),
    Size=UDim2.fromOffset(300,34),
    BackgroundColor3=CurrentTheme.PanelLight,
    BorderSizePixel=0,
    Visible=false,
    ZIndex=330
},ScreenGui)
Round(FreeNote,8)
FreeNoteStroke=Stroke(FreeNote,UIAccent,0.4,1)
FreeNoteLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(12,0),
    Size=UDim2.new(1,-24,1,0),
    BackgroundTransparency=1,
    Text="",
    TextColor3=CurrentTheme.Text,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd,
    ZIndex=331
},FreeNote)
FreeNoteToken=0
function FreeNotify(msg)
    if unloading or not FreeNote or not FreeNote.Parent then return end
    FreeNoteToken=FreeNoteToken+1
    local tok=FreeNoteToken
    FreeNoteLabel.Text=tostring(msg)
    FreeNote.Visible=true
    FreeNote.Position=UDim2.new(1,340,1,-124)
    Tween(FreeNote,{Position=UDim2.new(1,-16,1,-124)},0.3,Enum.EasingStyle.Quart)
    task.delay(2.6,function()
        if unloading or tok~=FreeNoteToken then return end
        local tw=Tween(FreeNote,{Position=UDim2.new(1,340,1,-124)},0.3,Enum.EasingStyle.Quart)
        if tw then tw.Completed:Wait() end
        if tok==FreeNoteToken and FreeNote.Parent then FreeNote.Visible=false end
    end)
end

------------------------------------------------------------
-- SECTION + BUTTON + SLIDER BUILDERS
-- (sections parent straight into the settings scroll, right
--  under the theme picker; no FREEBIES page exists anymore)
------------------------------------------------------------
function FreeSection(title,desc,height,order)
    local sec=Create("Frame",{
        Name="FREE"..title,
        Position=UDim2.fromOffset(0,order),
        Size=UDim2.new(1,0,0,height),
        BackgroundColor3=CurrentTheme.PanelLight,
        BorderSizePixel=0
    },FreeSettingsHost)
    Round(sec,9)
    local st=Stroke(sec,Color3.fromRGB(55,55,65),0.45)
    table.insert(FreePanels,sec)
    table.insert(FreeStrokes,st)
    Create("TextLabel",{
        Position=UDim2.fromOffset(13,10),
        Size=UDim2.new(1,-26,0,17),
        BackgroundTransparency=1,
        Text=title,
        TextColor3=CurrentTheme.Text,
        TextSize=11,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left
    },sec)
    local sub=Create("TextLabel",{
        Position=UDim2.fromOffset(13,28),
        Size=UDim2.new(1,-26,0,14),
        BackgroundTransparency=1,
        Text=desc,
        TextColor3=CurrentTheme.Muted,
        TextSize=8,
        Font=Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left
    },sec)
    table.insert(FreeMutedLabels,sub)
    return sec
end

function FreeButton(parent,label,y,onClick,w,x)
    local anchor=Vector2.new(0,0)
    local pos=UDim2.fromOffset(x or 13,y)
    if x=="RIGHT" then
        anchor=Vector2.new(1,0)
        pos=UDim2.new(1,-13,0,y)
    end
    local btn=Create("TextButton",{
        Name=label.."Btn",
        AnchorPoint=anchor,
        Position=pos,
        Size=UDim2.fromOffset(w or 145,30),
        BackgroundColor3=ButtonColor(),
        BorderSizePixel=0,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        AutoButtonColor=false
    },parent)
    Round(btn,7)
    Stroke(btn,UIAccent,0.35,1)
    btn.MouseButton1Click:Connect(function()
        if unloading then return end
        Tween(btn,{BackgroundColor3=UIAccent},0.08)
        task.delay(0.1,function() Tween(btn,{BackgroundColor3=ButtonColor()},0.25) end)
        onClick()
    end)
    return btn
end

function FreeSlider(parent,label,y,min,max,key,onMove)
    local initial=FreeVals[key]
    Create("TextLabel",{
        Position=UDim2.fromOffset(13,y),
        Size=UDim2.new(1,-120,0,15),
        BackgroundTransparency=1,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Left
    },parent)
    local readout=Create("TextLabel",{
        AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-13,0,y),
        Size=UDim2.fromOffset(70,15),
        BackgroundTransparency=1,
        Text=tostring(initial),
        TextColor3=UIAccent,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Right
    },parent)
    local track=Create("Frame",{
        Position=UDim2.fromOffset(13,y+19),
        Size=UDim2.new(1,-96,0,6),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0
    },parent)
    Round(track,3)
    local alpha=(initial-min)/(max-min)
    local fill=Create("Frame",{
        Size=UDim2.new(alpha,0,1,0),
        BackgroundColor3=UIAccent,
        BorderSizePixel=0
    },track)
    Round(fill,3)
    local knob=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(alpha,0,0.5,0),
        Size=UDim2.fromOffset(14,14),
        BackgroundColor3=CurrentTheme.Text,
        BorderSizePixel=0
    },track)
    Round(knob,7)
    local draggingSlider=false
    track.InputBegan:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            draggingSlider=true
        end
    end)
    UIS.InputEnded:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            draggingSlider=false
        end
    end)
    UIS.InputChanged:Connect(function(input)
        if draggingSlider and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
            local a=math.clamp((input.Position.X-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)
            local val=math.floor(min+(max-min)*a+0.5)
            fill.Size=UDim2.new(a,0,1,0)
            knob.Position=UDim2.new(a,0,0.5,0)
            readout.Text=tostring(val)
            FreeVals[key]=val
            if onMove then onMove(val) end
        end
    end)
end

------------------------------------------------------------
-- FPS BOOSTER ENGINE
------------------------------------------------------------
FreeFxCutLabel=nil

function FreeSetLightingBoost(on)
    FreePcall(function()
        local Lighting=game:GetService("Lighting")
        if on then
            if not FreeSavedLighting then
                FreeSavedLighting={
                    GlobalShadows=Lighting.GlobalShadows,
                    FogEnd=Lighting.FogEnd,
                    FogStart=Lighting.FogStart
                }
            end
            Lighting.GlobalShadows=false
            Lighting.FogEnd=100000
            Lighting.FogStart=100000
            for _,d in ipairs(Lighting:GetChildren()) do
                if d:IsA("PostEffect") then
                    table.insert(FreeDisabledPost,d)
                    d.Enabled=false
                end
            end
        else
            if FreeSavedLighting then
                Lighting.GlobalShadows=FreeSavedLighting.GlobalShadows
                Lighting.FogEnd=FreeSavedLighting.FogEnd
                Lighting.FogStart=FreeSavedLighting.FogStart
                FreeSavedLighting=nil
            end
            for _,d in ipairs(FreeDisabledPost) do
                if d and d.Parent then d.Enabled=true end
            end
            FreeDisabledPost={}
        end
    end)
end

function FreeStripFX()
    local cut=0
    local myChar=FreeChar()
    FreePcall(function()
        for _,d in ipairs(workspace:GetDescendants()) do
            local skip=false
            if myChar then
                pcall(function() if d:IsDescendantOf(myChar) then skip=true end end)
            end
            if not skip then
                if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Smoke")
                    or d:IsA("Fire") or d:IsA("Sparkles") then
                    if d.Enabled then
                        d.Enabled=false
                        table.insert(FreeDisabledFx,d)
                        cut=cut+1
                    end
                elseif d:IsA("BasePart") then
                    pcall(function() d.CastShadow=false end)
                end
            end
        end
        -- terrain water waves are a big fps sink
        FreePcall(function()
            local t=workspace:FindFirstChild("Terrain")
            if t then
                t.WaterWaveSize=0
                t.WaterWaveSpeed=0
                t.WaterReflectance=0
            end
        end)
    end)
    return cut
end

function FreeApplyFpsBoost(on)
    FreeSetLightingBoost(on)
    if on then
        local cut=FreeStripFX()
        if FreeFxCutLabel and FreeFxCutLabel.Parent then
            FreeFxCutLabel.Text="STRIPPED "..tostring(cut).." EFFECTS  •  SHADOWS / FOG OFF"
        end
        FreeNotify("FPS boost on — "..tostring(cut).." effects stripped")
        task.spawn(function()
            local pass=0
            while ScreenGui.Parent and not unloading and FreeOn.FpsBoost do
                task.wait(5)
                if not FreeOn.FpsBoost then break end
                pass=pass+1
                local more=FreeStripFX()
                if more>0 and FreeFxCutLabel and FreeFxCutLabel.Parent then
                    FreeFxCutLabel.Text="STRIPPED "..tostring(more).." NEW EFFECTS  •  PASS "..tostring(pass+1)
                end
            end
        end)
    else
        for _,d in ipairs(FreeDisabledFx) do
            if d and d.Parent then d.Enabled=true end
        end
        FreeDisabledFx={}
        if FreeFxCutLabel and FreeFxCutLabel.Parent then
            FreeFxCutLabel.Text="EFFECTS RESTORED"
        end
        FreeNotify("FPS boost off — visuals restored")
    end
end

------------------------------------------------------------
-- MINI HUD (FPS + PING + GAME)
------------------------------------------------------------
FreeHud=Create("Frame",{
    Name="BubbaMiniHud",
    Position=UDim2.new(0,10,0,10),
    Size=UDim2.fromOffset(170,58),
    BackgroundColor3=CurrentTheme.Background,
    BorderSizePixel=0,
    Visible=false,
    ZIndex=380
},ScreenGui)
Round(FreeHud,9)
FreeHudStroke=Stroke(FreeHud,UIAccent,0.4,1.2)

FreeHudTitle=Create("TextLabel",{
    Position=UDim2.fromOffset(11,7),
    Size=UDim2.new(1,-22,0,12),
    BackgroundTransparency=1,
    Text="BUBBA MINI HUD",
    TextColor3=UIAccent,
    TextSize=8,
    Font=Enum.Font.GothamBlack,
    TextXAlignment=Enum.TextXAlignment.Left,
    ZIndex=381
},FreeHud)

FreeHudFps=Create("TextLabel",{
    Position=UDim2.fromOffset(11,22),
    Size=UDim2.new(1,-22,0,14),
    BackgroundTransparency=1,
    Text="FPS --",
    TextColor3=CurrentTheme.Text,
    TextSize=10,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left,
    ZIndex=381
},FreeHud)

FreeHudPing=Create("TextLabel",{
    Position=UDim2.fromOffset(11,38),
    Size=UDim2.new(1,-22,0,14),
    BackgroundTransparency=1,
    Text="PING -- ms",
    TextColor3=CurrentTheme.Muted,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left,
    ZIndex=381
},FreeHud)
FreeHudPing:SetAttribute("MutedText",true)

function FreePingMs()
    local ms=nil
    FreePcall(function()
        local stats=game:GetService("Stats")
        ms=stats.Network.ServerStatsItem["Data Ping"].Value
    end)
    if type(ms)=="number" then ms=math.floor(ms+0.5) end
    return ms
end

-- shared render-step counter: feeds the HUD fps readout
FreePcall(function()
    local RunService=game:GetService("RunService")
    RunService.RenderStepped:Connect(function()
        FreeFpsFrames=FreeFpsFrames+1
    end)
end)

-- HUD body loop + PC drag
do
    local draggingHud=false
    local dragStart=nil
    local hudStart=nil
    FreeHud.InputBegan:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            draggingHud=true
            dragStart=input.Position
            hudStart=FreeHud.Position
        end
    end)
    UIS.InputEnded:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            draggingHud=false
        end
    end)
    UIS.InputChanged:Connect(function(input)
        if draggingHud and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
            local delta=input.Position-dragStart
            FreeHud.Position=UDim2.new(
                hudStart.X.Scale,hudStart.X.Offset+delta.X,
                hudStart.Y.Scale,hudStart.Y.Offset+delta.Y
            )
        end
    end)
end

function FreeApplyMiniHud(on)
    FreeHud.Visible=on and true or false
    if on then
        FreeNotify("Mini HUD on — drag it anywhere")
    end
end

task.spawn(function()
    while ScreenGui.Parent and not unloading do
        task.wait(0.5)
        if FreeOn.MiniHud and FreeHud.Parent then
            local fps=FreeFpsFrames*2
            FreeFpsFrames=0
            if fps>0 then FreeFpsShown=tostring(fps) else FreeFpsShown="--" end
            local ms=FreePingMs()
            FreeHudFps.Text="FPS "..FreeFpsShown.."  •  "..tostring(DetectedGame.Name or "UNKNOWN GAME")
            if ms then
                FreeHudPing.Text="PING "..tostring(ms).." ms"
            else
                FreeHudPing.Text="PING —  ms"
            end
        else
            FreeFpsFrames=0
        end
    end
end)

------------------------------------------------------------
-- RAINBOW USERNAME ENGINE
------------------------------------------------------------
FreeRainbowTinted={}
FreeNameTag=nil

function FreeEnsureNameTag()
    local root=FreeRoot()
    if not root then return end
    if FreeNameTag and FreeNameTag.Parent==root then return end
    FreeNameTag=Create("BillboardGui",{
        Name="BubbaNameTag",
        Size=UDim2.fromOffset(160,36),
        StudsOffset=Vector3.new(0,2.8,0),
        AlwaysOnTop=true,
        Adornee=root
    },root)
    Create("TextLabel",{
        Name="NameText",
        Size=UDim2.fromScale(1,1),
        BackgroundTransparency=1,
        Text=Player.DisplayName,
        TextColor3=Color3.fromRGB(255,255,255),
        TextSize=14,
        Font=Enum.Font.GothamBlack,
        TextStrokeTransparency=0.35,
        TextScaled=false
    },FreeNameTag)
end

function FreeApplyRainbowName(on)
    if not on then
        for _,entry in ipairs(FreeRainbowTinted) do
            if entry.Label and entry.Label.Parent then
                entry.Label.TextColor3=entry.Orig
            end
        end
        FreeRainbowTinted={}
        if FreeNameTag and FreeNameTag.Parent then
            FreeNameTag:Destroy()
            FreeNameTag=nil
        end
        FreeNotify("Rainbow name off — back to normal")
    else
        FreeNotify("Rainbow name on — list, chat and tag")
    end
end

task.spawn(function()
    local hue=0
    while ScreenGui.Parent and not unloading do
        task.wait(0.12)
        if FreeOn.RainbowName then
            hue=(hue+0.015)%1
            local col=Color3.fromHSV(hue,0.85,1)
            local myName=tostring(Player.DisplayName or "")
            local myReal=tostring(Player.Name or "")
            FreePcall(function()
                for _,d in ipairs(PlayerGui:GetDescendants()) do
                    if d:IsA("TextLabel") and (d.Text==myName or d.Text==myReal) then
                        local already=false
                        for _,entry in ipairs(FreeRainbowTinted) do
                            if entry.Label==d then already=true break end
                        end
                        if not already then
                            table.insert(FreeRainbowTinted,{Label=d,Orig=d.TextColor3})
                        end
                        d.TextColor3=col
                    end
                end
            end)
            FreeEnsureNameTag()
            if FreeNameTag and FreeNameTag.Parent then
                local text=FreeNameTag:FindFirstChild("NameText")
                if text then text.TextColor3=col end
            end
        end
    end
end)

------------------------------------------------------------
-- SPIN BOT ENGINE
------------------------------------------------------------
FreePcall(function()
    local RunService=game:GetService("RunService")
    RunService.RenderStepped:Connect(function(dt)
        if not FreeOn.SpinBot then return end
        dt=tonumber(dt) or 0.016
        FreePcall(function()
            local root=FreeRoot()
            if root and root.Parent then
                root.CFrame=root.CFrame*CFrame.Angles(0,dt*FreeVals.SpinSpeed*2,0)
            end
        end)
    end)
end)

------------------------------------------------------------
-- CAMERA + WORLD HELPERS
------------------------------------------------------------
function FreeSetFov(v)
    FreeVals.Fov=v
    FreePcall(function()
        local cam=workspace.CurrentCamera
        if cam then cam.FieldOfView=v end
    end)
end

function FreeSetClockTime(v)
    FreeVals.ClockTime=v
    FreePcall(function()
        local Lighting=game:GetService("Lighting")
        Lighting.ClockTime=v
    end)
end

------------------------------------------------------------
-- SETTINGS SECTIONS (bottom of the settings scroll, right
-- under the 345-tall theme picker)
------------------------------------------------------------
-- ghost handles driven by the HOME quick cards
FreeTglFps={Set=function(v) FreeOn.FpsBoost=v and true or false FreeApplyFpsBoost(FreeOn.FpsBoost) end}
FreeTglHud={Set=function(v) FreeOn.MiniHud=v and true or false FreeApplyMiniHud(FreeOn.MiniHud) end}
FreeTglRainbow={Set=function(v) FreeOn.RainbowName=v and true or false FreeApplyRainbowName(FreeOn.RainbowName) end}
FreeTglSpin={Set=function(v) FreeOn.SpinBot=v and true or false if FreeOn.SpinBot then FreeNotify("Spin bot on — hold on") else FreeNotify("Spin bot off") end end}

-- CAMERA (y 359, height 170)
FreeSecCam=FreeSection("CAMERA","Widen your view in any game.",170,359)
FreeSlider(FreeSecCam,"CAMERA FOV",48,30,120,"Fov",function(v)
    FreeSetFov(v)
end)
FreeButton(FreeSecCam,"RESET FOV",110,function()
    FreeSetFov(70)
    FreeNotify("FOV reset to 70")
end,120)

-- WORLD (y 539, height 170)
FreeSecWorld=FreeSection("WORLD","Force the time of day in any game.",170,539)
FreeButton(FreeSecWorld,"DAY",48,function()
    FreeSetClockTime(14)
    FreeNotify("Time set to day")
end,100)
FreeButton(FreeSecWorld,"NIGHT",48,function()
    FreeSetClockTime(0)
    FreeNotify("Time set to night")
end,100,120)
FreeButton(FreeSecWorld,"SUNSET",48,function()
    FreeSetClockTime(17.5)
    FreeNotify("Time set to sunset")
end,100,"RIGHT")
FreeSlider(FreeSecWorld,"TIME OF DAY (24H)",92,0,24,"ClockTime",function(v)
    FreeSetClockTime(v)
end)

-- grow the settings canvas so both sections scroll into view
FreePcall(function()
    if SettingsScroll then
        SettingsScroll.CanvasSize=UDim2.new(0,0,0,723)
    end
end)

------------------------------------------------------------
-- CLEANUP + THEME CHAIN
------------------------------------------------------------
function FreeStopAll()
    FreePcall(function()
        if FreeOn.FpsBoost then
            FreeSetLightingBoost(false)
            for _,d in ipairs(FreeDisabledFx) do
                if d and d.Parent then d.Enabled=true end
            end
        end
        FreeDisabledFx={}
        FreeApplyRainbowName(false)
        if FreeNameTag and FreeNameTag.Parent then
            FreeNameTag:Destroy()
        end
        FreeNameTag=nil
    end)
end

ScreenGui.Destroying:Connect(function()
    pcall(function() FreeStopAll() end)
end)

task.spawn(function()
    while ScreenGui.Parent and not unloading do
        task.wait(0.5)
    end
    pcall(function() FreeStopAll() end)
end)

FreeBaseTheme=ApplyTheme
ApplyTheme=function(theme)
    FreeBaseTheme(theme)
    for _,sec in ipairs(FreePanels) do
        Tween(sec,{BackgroundColor3=theme.PanelLight},0.2)
    end
    for _,st in ipairs(FreeStrokes) do
        st.Color=theme.Accent
        st.Transparency=0.65
    end
    for _,l in ipairs(FreeMutedLabels) do
        l.TextColor3=theme.Muted
    end
    for _,paint in ipairs(FreeThemeRefresh) do
        paint()
    end
    if FreeHud and FreeHud.Parent then
        FreeHud.BackgroundColor3=theme.Background
        FreeHudStroke.Color=theme.Accent
        FreeHudTitle.TextColor3=theme.Accent
        FreeHudFps.TextColor3=theme.Text
        FreeHudPing.TextColor3=theme.Muted
    end
    if FreeNote and FreeNote.Parent then
        FreeNote.BackgroundColor3=theme.PanelLight
        FreeNoteStroke.Color=theme.Accent
        FreeNoteLabel.TextColor3=theme.Text
    end
    FreePcall(function()
        if FreeNameTag and FreeNameTag.Parent then
            local text=FreeNameTag:FindFirstChild("NameText")
            if text then text.TextColor3=Color3.fromRGB(255,255,255) end
        end
    end)
end

-- setters used by the HOME quick action cards
function FreeSetFpsBoost(v) if FreeTglFps then FreeTglFps.Set(v) end end
function FreeSetMiniHud(v) if FreeTglHud then FreeTglHud.Set(v) end end
function FreeSetRainbowName(v) if FreeTglRainbow then FreeTglRainbow.Set(v) end end
function FreeSetSpinBot(v) if FreeTglSpin then FreeTglSpin.Set(v) end end
end)
if not freeOk then warn("[BUBBA FREE]:",freeErr) end
end


--========================================================
-- BLOX FRUITS TAB | FRUIT HUNTER DECK (NO GAME GATE)
-- The switches fire in ANY server: nothing asks "am I
-- really in Blox Fruits?" before acting. If a devil
-- fruit is anywhere on the map, this deck sees it.
--   * fruit notifier -> layered finder (workspace
--                     children -> grandchildren ->
--                     throttled deep scan) plus a
--                     ChildAdded fast catch: the second
--                     a fruit spawns you get a toast, a
--                     beep and the live distance
--   * fruit ESP      -> glow + live distance tag on
--                     every fruit on the map
--   * player ESP     -> highlights every player in the
--                     server (name + distance). works in
--                     ANY game, not just Blox Fruits
--   * sea beast      -> fuzzy name scan + red alert the
--                     moment one surfaces near you
--   * low HP alert   -> red screen flash + beep under a
--                     health slider you tune yourself
--   * FPS boost     -> kills post effects + particles,
--                     fully restored on switch off
--   * sentinels     -> every throttle stamp is seeded
--                     to -10 so a fresh os.clock() can
--                     never collide with a sentinel, and
--                     the watchdog heartbeat shows on
--                     the pill so you can SEE the deck
--                     is alive in any game
-- legit LocalScript APIs only, every step pcall shielded.
--========================================================
do
local bloxOk,bloxErr=pcall(function()
BloxOn={FruitNotifier=false,FruitESP=false,PlayerESP=false,SeaBeastAlert=false,LowHPAlert=false,FpsBoost=false}
BloxVals={LowHPPercent=35}
BloxTgl={}
BloxPage=Pages.FRUITS

BloxPanels={}
BloxStrokes={}
BloxMutedLabels={}
BloxThemeRefresh={}

-- throttle sentinels (seeded -10: a fresh os.clock() can never collide)
BloxScanAt=-10
BloxFruitDeepAt=-10
BloxBeastAt=-10
BloxBeastDeepAt=-10
BloxLowHPAt=-10
BloxBoostAt=-10
BloxLastPulseAt=-10
BloxLastBeep=0
BloxAlertCount=0

BloxFound={}      -- fruit inst -> {Inst,Part,Name}
BloxGlow={}       -- fruit inst -> {Hi,Tag,Text}
BloxBeastTags={}  -- beast inst -> {Hi}
BloxBeastSeen={}  -- beast inst -> true (dedupe sentinel)
BloxPlayerTags={} -- player -> {Hi,Tag,Text}
BloxBoostSnap=nil
BloxFruitListCache=nil
BloxFruitListAt=-10
BloxPillState="scan"
BloxLockNotified=false

function BloxPcall(fn) pcall(fn) end
function BloxChar() return Player and Player.Character end
function BloxRoot()
    local ch=BloxChar()
    return ch and (ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("Torso") or ch.PrimaryPart)
end
function BloxHumanoid()
    local ch=BloxChar()
    return ch and ch:FindFirstChildOfClass("Humanoid")
end

-- in a Blox Fruits server? this only picks the pill wording and
-- unlocks the heavier scan layers -- it NEVER blocks a switch
function BloxIsBlox()
    if game.PlaceId==2753915549 then return true end
    if DetectedGame and DetectedGame.Name then
        local n=string.lower(tostring(DetectedGame.Name))
        if n:find("blox fruits",1,true) then return true end
    end
    return false
end

function BloxArmed()
    return (BloxOn.FruitNotifier or BloxOn.FruitESP or BloxOn.PlayerESP
        or BloxOn.SeaBeastAlert or BloxOn.LowHPAlert or BloxOn.FpsBoost)==true
end

------------------------------------------------------------
-- DEVIL FRUIT DATABASE + LAYERED FINDER (zero game gating)
------------------------------------------------------------
BloxFruitNames={
    ["rocket"]=true,["spin"]=true,["chop"]=true,["spring"]=true,["bomb"]=true,
    ["smoke"]=true,["spike"]=true,["flame"]=true,["ice"]=true,["sand"]=true,
    ["dark"]=true,["light"]=true,["rubber"]=true,["barrier"]=true,["ghost"]=true,
    ["magma"]=true,["quake"]=true,["buddha"]=true,["love"]=true,["spider"]=true,
    ["sound"]=true,["phoenix"]=true,["portal"]=true,["rumble"]=true,["paw"]=true,
    ["gravity"]=true,["dough"]=true,["shadow"]=true,["venom"]=true,["control"]=true,
    ["spirit"]=true,["dragon"]=true,["leopard"]=true,["kitsune"]=true,["mammoth"]=true,
    ["t-rex"]=true,["yeti"]=true,["cerberus"]=true
}

function BloxIsFruitName(name)
    local n=string.lower(tostring(name or ""))
    return BloxFruitNames[n]==true
end

-- Model -> its main part, BasePart -> itself, else nil
function BloxResolvePart(inst)
    if not inst then return nil end
    local ok,r=pcall(function()
        if inst:IsA("BasePart") then return inst end
        if inst:IsA("Model") then
            return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart")
        end
        return nil
    end)
    if ok then return r end
    return nil
end

function BloxIsFruit(inst)
    if not inst then return false end
    local ok,is=pcall(function()
        return inst:IsA("Model") and BloxIsFruitName(inst.Name)
            and inst:FindFirstChildWhichIsA("BasePart")~=nil
    end)
    return ok and is==true
end

function BloxFruitScan(force)
    local now=os.clock()
    if not force and BloxFruitListCache and now-BloxFruitListAt<0.4 then
        return BloxFruitListCache
    end
    BloxFruitListAt=now
    local out={}
    -- 1) direct workspace children (the classic spawn spot)
    BloxPcall(function()
        for _,c in ipairs(workspace:GetChildren()) do
            if BloxIsFruit(c) then
                out[#out+1]={Inst=c,Part=BloxResolvePart(c),Name=tostring(c.Name)}
            end
        end
    end)
    -- 2) grandchildren (fruits can ride inside spawn folders)
    if #out==0 then
        BloxPcall(function()
            for _,c in ipairs(workspace:GetChildren()) do
                for _,k in ipairs(c:GetChildren()) do
                    if BloxIsFruit(k) then
                        out[#out+1]={Inst=k,Part=BloxResolvePart(k),Name=tostring(k.Name)}
                    end
                end
            end
        end)
    end
    -- 3) throttled deep scan, only while a switch is on (or we're
    --    sure we're in Blox Fruits) so idle games stay smooth
    if #out==0 and (BloxArmed() or BloxIsBlox()) and now-BloxFruitDeepAt>1.5 then
        BloxFruitDeepAt=now
        BloxPcall(function()
            for _,d in ipairs(workspace:GetDescendants()) do
                if #out>0 then break end
                if BloxIsFruit(d) then
                    out[#out+1]={Inst=d,Part=BloxResolvePart(d),Name=tostring(d.Name)}
                end
            end
        end)
    end
    BloxFruitListCache=out
    return out
end

-- a fruit just spawned: kill the cache so the next pass (max 0.15s
-- later) sees it and fires the spawn alert
BloxPcall(function()
    workspace.ChildAdded:Connect(function(child)
        if BloxIsFruit(child) then
            BloxFruitListCache=nil
            BloxFruitListAt=-10
        end
    end)
end)

-- track fruits + fire spawn alerts for the new ones
function BloxProcessFruits(force)
    local list=BloxFruitScan(force)
    local root=BloxRoot()
    for inst in pairs(BloxFound) do
        if not inst.Parent then BloxFound[inst]=nil end
    end
    for _,rec in ipairs(list) do
        if not BloxFound[rec.Inst] then
            BloxFound[rec.Inst]=rec
            if BloxOn.FruitNotifier then
                local dist=""
                if root and rec.Part then
                    dist=" — "..tostring(math.floor((rec.Part.Position-root.Position).Magnitude+0.5)).." STUDS AWAY"
                end
                BloxAlertCount=BloxAlertCount+1
                BloxBeep()
                BloxNotify("FRUIT SPAWNED: "..string.upper(tostring(rec.Name))..dist)
                if BloxSpawnLabel and BloxSpawnLabel.Parent then
                    BloxSpawnLabel.Text="LAST SPAWN: "..string.upper(tostring(rec.Name))..dist
                end
            end
        end
    end
    local n=0
    for _ in pairs(BloxFound) do n=n+1 end
    return n
end

-- instant live feedback for the SCAN NOW button, any game
function BloxForceScan()
    local n=BloxProcessFruits(true)
    if n>0 then
        local names={}
        for _,rec in pairs(BloxFound) do
            names[#names+1]=string.upper(tostring(rec.Name))
        end
        BloxNotify("FRUIT SCAN: "..table.concat(names," + ").." ON THE MAP")
    else
        BloxNotify("FRUIT SCAN: no fruits on the map — notifier armed, alerts are live")
    end
    return n
end

------------------------------------------------------------
-- FRUIT ESP (glow + live distance tag)
------------------------------------------------------------
function BloxUpdateFruitGlow()
    BloxPcall(function()
        local root=BloxRoot()
        for inst,rec in pairs(BloxFound) do
            if inst.Parent then
                local g=BloxGlow[inst]
                if not g then
                    local host=rec.Part or inst
                    local hi=Create("Highlight",{
                        Name="BubbaFruitGlow",
                        FillColor=UIAccent,
                        OutlineColor=Color3.fromRGB(255,255,255),
                        FillTransparency=0.35,
                        OutlineTransparency=0,
                        DepthMode=Enum.HighlightDepthMode.AlwaysOnTop,
                        Adornee=inst
                    },inst)
                    local tag=Create("BillboardGui",{
                        Name="BubbaFruitTag",
                        Size=UDim2.fromOffset(160,18),
                        StudsOffset=Vector3.new(0,3,0),
                        AlwaysOnTop=true,
                        Adornee=host
                    },host)
                    local txt=Create("TextLabel",{
                        Name="TagText",
                        Size=UDim2.fromScale(1,1),
                        BackgroundTransparency=1,
                        Text="",
                        TextColor3=UIAccent,
                        TextSize=11,
                        Font=Enum.Font.GothamBlack,
                        TextStrokeTransparency=0.4
                    },tag)
                    g={Hi=hi,Tag=tag,Text=txt}
                    BloxGlow[inst]=g
                end
                local label=string.upper(tostring(rec.Name))
                if root and rec.Part then
                    label=label.."  •  "..tostring(math.floor((rec.Part.Position-root.Position).Magnitude+0.5)).." STUDS"
                end
                g.Text.Text=label
            end
        end
        for inst,g in pairs(BloxGlow) do
            if not BloxFound[inst] or not inst.Parent or not BloxOn.FruitESP then
                pcall(function() g.Hi:Destroy() end)
                pcall(function() g.Tag:Destroy() end)
                BloxGlow[inst]=nil
            end
        end
    end)
end

------------------------------------------------------------
-- PLAYER ESP (universal: works in every game)
------------------------------------------------------------
function BloxUpdatePlayerESP()
    BloxPcall(function()
        local list={}
        pcall(function() list=game:GetService("Players"):GetPlayers() end)
        local my=BloxRoot()
        local seen={}
        for _,plr in ipairs(list) do
            if plr~=Player then
                local ch=nil
                pcall(function() ch=plr.Character end)
                local root=nil
                if ch then
                    pcall(function()
                        root=ch:FindFirstChild("HumanoidRootPart") or ch.PrimaryPart
                            or ch:FindFirstChildWhichIsA("BasePart")
                    end)
                end
                if ch and root then
                    seen[plr]=true
                    local rec=BloxPlayerTags[plr]
                    if not rec then
                        local hi=Create("Highlight",{
                            Name="BubbaBloxESP",
                            FillColor=UIAccent,
                            OutlineColor=Color3.fromRGB(255,255,255),
                            FillTransparency=0.5,
                            OutlineTransparency=0,
                            DepthMode=Enum.HighlightDepthMode.AlwaysOnTop,
                            Adornee=ch
                        },ch)
                        local tag=Create("BillboardGui",{
                            Name="BubbaBloxPlayerTag",
                            Size=UDim2.fromOffset(150,16),
                            StudsOffset=Vector3.new(0,3.5,0),
                            AlwaysOnTop=true,
                            Adornee=root
                        },root)
                        local txt=Create("TextLabel",{
                            Name="TagText",
                            Size=UDim2.fromScale(1,1),
                            BackgroundTransparency=1,
                            Text="",
                            TextColor3=UIAccent,
                            TextSize=10,
                            Font=Enum.Font.GothamBold,
                            TextStrokeTransparency=0.5
                        },tag)
                        rec={Hi=hi,Tag=tag,Text=txt}
                        BloxPlayerTags[plr]=rec
                    end
                    local label=string.upper(tostring(plr.Name))
                    if my then
                        label=label.."  •  "..tostring(math.floor((root.Position-my.Position).Magnitude+0.5)).." STUDS"
                    end
                    rec.Text.Text=label
                end
            end
        end
        for plr,rec in pairs(BloxPlayerTags) do
            if not seen[plr] or not BloxOn.PlayerESP then
                pcall(function() rec.Hi:Destroy() end)
                pcall(function() rec.Tag:Destroy() end)
                BloxPlayerTags[plr]=nil
            end
        end
    end)
end

------------------------------------------------------------
-- SEA BEAST WATCH (fuzzy name scan + red alert)
------------------------------------------------------------
function BloxBeastish(name)
    local n=string.lower(tostring(name or ""))
    if #n==0 then return false end
    if n:find("seabeast",1,true) or n:find("sea beast",1,true) then return true end
    return false
end

function BloxScanBeasts(force)
    local now=os.clock()
    if not force and now-BloxBeastAt<0.5 then return end
    BloxBeastAt=now
    BloxPcall(function()
        local root=BloxRoot()
        local found={}
        for _,c in ipairs(workspace:GetChildren()) do
            if BloxBeastish(c.Name) then found[#found+1]=c end
            for _,k in ipairs(c:GetChildren()) do
                if BloxBeastish(k.Name) then found[#found+1]=k end
            end
        end
        if #found==0 and BloxOn.SeaBeastAlert and now-BloxBeastDeepAt>1.5 then
            BloxBeastDeepAt=now
            for _,d in ipairs(workspace:GetDescendants()) do
                if #found>0 then break end
                if BloxBeastish(d.Name) then found[#found+1]=d end
            end
        end
        for _,inst in ipairs(found) do
            if not BloxBeastSeen[inst] then
                BloxBeastSeen[inst]=true
                if BloxOn.SeaBeastAlert then
                    local part=BloxResolvePart(inst)
                    local dist=""
                    if root and part then
                        dist=" — "..tostring(math.floor((part.Position-root.Position).Magnitude+0.5)).." STUDS AWAY"
                    end
                    BloxBeep()
                    BloxFlashHit()
                    BloxNotify("SEA BEAST SURFACED"..dist)
                end
            end
            if BloxOn.SeaBeastAlert and not BloxBeastTags[inst] then
                local hi=Create("Highlight",{
                    Name="BubbaBeastGlow",
                    FillColor=Color3.fromRGB(255,60,60),
                    OutlineColor=Color3.fromRGB(255,255,255),
                    FillTransparency=0.4,
                    OutlineTransparency=0,
                    DepthMode=Enum.HighlightDepthMode.AlwaysOnTop,
                    Adornee=inst
                },inst)
                BloxBeastTags[inst]={Hi=hi}
            end
        end
        for inst,rec in pairs(BloxBeastTags) do
            if not inst.Parent or not BloxOn.SeaBeastAlert then
                pcall(function() rec.Hi:Destroy() end)
                BloxBeastTags[inst]=nil
                if not inst.Parent then BloxBeastSeen[inst]=nil end
            end
        end
    end)
end

function BloxBeastCount()
    local n=0
    for _ in pairs(BloxBeastTags) do n=n+1 end
    return n
end

------------------------------------------------------------
-- LOW HP ALERT (red flash + beep, throttled by sentinel)
------------------------------------------------------------
function BloxCheckLowHP()
    if not BloxOn.LowHPAlert then return end
    local hum=BloxHumanoid()
    if not hum then return end
    local hp,mx=nil,nil
    BloxPcall(function() hp=tonumber(hum.Health) mx=tonumber(hum.MaxHealth) end)
    if not hp or not mx or mx<=0 then return end
    local now=os.clock()
    if hp/mx*100<=(BloxVals.LowHPPercent or 35) and now-BloxLowHPAt>5 then
        BloxLowHPAt=now
        BloxBeep()
        BloxFlashHit()
        BloxNotify("LOW HEALTH: "..tostring(math.floor(hp+0.5)).."/"..tostring(math.floor(mx+0.5)).." — HEAL NOW")
    end
end

------------------------------------------------------------
-- FPS BOOST (kill post effects + particles, full restore)
------------------------------------------------------------
function BloxBoostApply()
    local L=game:GetService("Lighting")
    if not BloxBoostSnap then
        local snap={}
        BloxPcall(function() snap.Brightness=L.Brightness end)
        BloxPcall(function() snap.GlobalShadows=L.GlobalShadows end)
        BloxPcall(function() snap.FogEnd=L.FogEnd end)
        BloxPcall(function() snap.FogStart=L.FogStart end)
        BloxBoostSnap={Lighting=snap,Effects={},Fx={}}
    end
    BloxPcall(function()
        L.Brightness=2
        L.GlobalShadows=false
        L.FogEnd=100000
        L.FogStart=0
    end)
    BloxPcall(function()
        for _,e in ipairs(L:GetChildren()) do
            local isFx=false
            pcall(function()
                isFx=e:IsA("BloomEffect") or e:IsA("BlurEffect") or e:IsA("SunRaysEffect")
                    or e:IsA("ColorCorrectionEffect") or e:IsA("DepthOfFieldEffect")
            end)
            if isFx then
                local was=true
                BloxPcall(function() was=e.Enabled end)
                if was==nil then was=true end
                if was then
                    BloxPcall(function() e.Enabled=false end)
                    table.insert(BloxBoostSnap.Effects,{e,true})
                end
            end
        end
    end)
    BloxPcall(function()
        for _,d in ipairs(workspace:GetDescendants()) do
            local isFx=false
            pcall(function()
                isFx=d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam")
            end)
            if isFx then
                local was=true
                BloxPcall(function() was=d.Enabled end)
                if was==nil then was=true end
                if was then
                    BloxPcall(function() d.Enabled=false end)
                    table.insert(BloxBoostSnap.Fx,{d,true})
                end
            end
        end
    end)
    if BloxBoostLabel and BloxBoostLabel.Parent then
        local n=#BloxBoostSnap.Effects+#BloxBoostSnap.Fx
        BloxBoostLabel.Text="BOOST: ON — "..tostring(n).." EFFECTS KILLED"
        BloxBoostLabel.TextColor3=UIAccent
    end
end

function BloxBoostRestore()
    if not BloxBoostSnap then return end
    BloxPcall(function()
        local L=game:GetService("Lighting")
        local snap=BloxBoostSnap.Lighting
        if snap.Brightness~=nil then L.Brightness=snap.Brightness end
        if snap.GlobalShadows~=nil then L.GlobalShadows=snap.GlobalShadows end
        if snap.FogEnd~=nil then L.FogEnd=snap.FogEnd end
        if snap.FogStart~=nil then L.FogStart=snap.FogStart end
    end)
    BloxPcall(function()
        for _,rec in ipairs(BloxBoostSnap.Effects) do rec[1].Enabled=true end
    end)
    BloxPcall(function()
        for _,rec in ipairs(BloxBoostSnap.Fx) do rec[1].Enabled=true end
    end)
    BloxBoostSnap=nil
    if BloxBoostLabel and BloxBoostLabel.Parent then
        BloxBoostLabel.Text="BOOST: OFF — WORLD FULLY RESTORED"
        BloxBoostLabel.TextColor3=CurrentTheme.Muted
    end
end

function BloxBoostTick()
    -- incremental catch-up for effects that spawn later (max every 3s)
    local now=os.clock()
    if now-BloxBoostAt<3 then return end
    BloxBoostAt=now
    BloxBoostApply()
end

------------------------------------------------------------
-- BEEP + RED FLASH
------------------------------------------------------------
BloxFlash=Create("Frame",{
    Name="BubbaBloxFlash",
    Size=UDim2.fromScale(1,1),
    BackgroundColor3=Color3.fromRGB(255,60,60),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ZIndex=400,
    Visible=false
},ScreenGui)

BloxFlashBar=Create("Frame",{
    Name="FlashBar",
    AnchorPoint=Vector2.new(0.5,0.5),
    Position=UDim2.fromScale(0.5,0.5),
    Size=UDim2.new(1,-120,0,3),
    BackgroundColor3=Color3.fromRGB(255,60,60),
    BackgroundTransparency=0.25,
    BorderSizePixel=0,
    ZIndex=401
},BloxFlash)
Round(BloxFlashBar,2)

function BloxBeep()
    local now=os.clock()
    if now-BloxLastBeep<0.45 then return end
    BloxLastBeep=now
    BloxPcall(function()
        if not BloxBeepSound then
            BloxBeepSound=Create("Sound",{
                Name="BubbaBloop",
                SoundId="rbxasset://sounds/electronicpingshort.wav",
                Volume=0.55
            },game:GetService("SoundService"))
        end
        game:GetService("SoundService"):PlayLocalSound(BloxBeepSound)
    end)
end

function BloxFlashHit()
    if not (BloxFlash and BloxFlash.Parent) then return end
    BloxFlash.Visible=true
    Tween(BloxFlash,{BackgroundTransparency=0.82},0.06)
    Tween(BloxFlashBar,{BackgroundTransparency=0},0.06)
    task.delay(0.18,function()
        if not unloading then
            Tween(BloxFlash,{BackgroundTransparency=1},0.4)
            Tween(BloxFlashBar,{BackgroundTransparency=0.25},0.4)
        end
        task.delay(0.45,function()
            if not unloading and BloxFlash and BloxFlash.Parent then
                BloxFlash.Visible=false
            end
        end)
    end)
end

------------------------------------------------------------
-- SHARED NOTIFICATION
------------------------------------------------------------
BloxNote=Create("Frame",{
    Name="BloxNote",
    AnchorPoint=Vector2.new(1,1),
    Position=UDim2.new(1,340,1,-124),
    Size=UDim2.fromOffset(300,34),
    BackgroundColor3=CurrentTheme.PanelLight,
    BorderSizePixel=0,
    Visible=false,
    ZIndex=330
},ScreenGui)
Round(BloxNote,8)
BloxNoteStroke=Stroke(BloxNote,UIAccent,0.4,1)
BloxNoteLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(12,0),
    Size=UDim2.new(1,-24,1,0),
    BackgroundTransparency=1,
    Text="",
    TextColor3=CurrentTheme.Text,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd,
    ZIndex=331
},BloxNote)
BloxNoteToken=0
function BloxNotify(msg)
    if unloading or not BloxNote or not BloxNote.Parent then return end
    BloxNoteToken=BloxNoteToken+1
    local tok=BloxNoteToken
    BloxNoteLabel.Text=tostring(msg)
    BloxNote.Visible=true
    BloxNote.Position=UDim2.new(1,340,1,-124)
    Tween(BloxNote,{Position=UDim2.new(1,-16,1,-124)},0.3,Enum.EasingStyle.Quart)
    task.delay(2.6,function()
        if unloading or tok~=BloxNoteToken then return end
        local tw=Tween(BloxNote,{Position=UDim2.new(1,340,1,-124)},0.3,Enum.EasingStyle.Quart)
        if tw then tw.Completed:Wait() end
        if tok==BloxNoteToken and BloxNote.Parent then BloxNote.Visible=false end
    end)
end

------------------------------------------------------------
-- PAGE CHROME
------------------------------------------------------------
Create("TextLabel",{
    Position=UDim2.fromOffset(20,12),
    Size=UDim2.new(1,-40,0,25),
    BackgroundTransparency=1,
    Text="Blox Fruits",
    TextColor3=CurrentTheme.Text,
    TextSize=18,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},BloxPage)

Create("TextLabel",{
    Position=UDim2.fromOffset(21,37),
    Size=UDim2.new(1,-42,0,18),
    BackgroundTransparency=1,
    Text="Fruit spawn alerts, ESP and grinding survival tools.",
    TextColor3=CurrentTheme.Muted,
    TextSize=10,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},BloxPage)

BloxPill=Create("TextLabel",{
    Name="BloxPill",
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-20,0,16),
    Size=UDim2.fromOffset(230,16),
    BackgroundTransparency=1,
    Text="●  SCANNING FOR FRUITS...",
    TextColor3=CurrentTheme.Muted,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Right
},BloxPage)
BloxPill:SetAttribute("MutedText",true)

BloxScroll=Create("ScrollingFrame",{
    Name="BloxScroll",
    Position=UDim2.fromOffset(20,65),
    Size=UDim2.new(1,-40,1,-78),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ScrollBarThickness=3,
    ScrollBarImageColor3=UIAccent,
    ScrollingDirection=Enum.ScrollingDirection.Y,
    CanvasSize=UDim2.new(0,0,0,928),
    AutomaticCanvasSize=Enum.AutomaticSize.None
},BloxPage)
BloxScroll.ScrollBarImageTransparency=0.15

function BloxSection(title,desc,height,order)
    local sec=Create("Frame",{
        Name="BLOX"..title,
        Position=UDim2.fromOffset(0,order),
        Size=UDim2.new(1,0,0,height),
        BackgroundColor3=CurrentTheme.PanelLight,
        BorderSizePixel=0
    },BloxScroll)
    Round(sec,9)
    local st=Stroke(sec,Color3.fromRGB(55,55,65),0.45)
    table.insert(BloxPanels,sec)
    table.insert(BloxStrokes,st)
    Create("TextLabel",{
        Position=UDim2.fromOffset(13,10),
        Size=UDim2.new(1,-26,0,17),
        BackgroundTransparency=1,
        Text=title,
        TextColor3=CurrentTheme.Text,
        TextSize=11,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left
    },sec)
    local sub=Create("TextLabel",{
        Position=UDim2.fromOffset(13,28),
        Size=UDim2.new(1,-26,0,14),
        BackgroundTransparency=1,
        Text=desc,
        TextColor3=CurrentTheme.Muted,
        TextSize=8,
        Font=Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left
    },sec)
    table.insert(BloxMutedLabels,sub)
    return sec
end

function BloxToggle(parent,label,y,key,onFlip)
    Create("TextLabel",{
        Position=UDim2.fromOffset(13,y),
        Size=UDim2.new(1,-84,0,16),
        BackgroundTransparency=1,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Left
    },parent)
    local pill=Create("TextButton",{
        Name=label.."Switch",
        AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-13,0,y-3),
        Size=UDim2.fromOffset(46,22),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0,
        Text="",
        AutoButtonColor=false
    },parent)
    Round(pill,11)
    local knob=Create("Frame",{
        AnchorPoint=Vector2.new(0,0.5),
        Position=UDim2.fromOffset(3,11),
        Size=UDim2.fromOffset(16,16),
        BackgroundColor3=CurrentTheme.Muted,
        BorderSizePixel=0
    },pill)
    Round(knob,8)
    local function paint()
        if BloxOn[key] then
            Tween(pill,{BackgroundColor3=UIAccent:Lerp(Color3.new(0,0,0),0.55)},0.18)
            Tween(knob,{Position=UDim2.fromOffset(27,11),BackgroundColor3=UIAccent},0.18,Enum.EasingStyle.Back)
        else
            Tween(pill,{BackgroundColor3=CurrentTheme.Panel},0.18)
            Tween(knob,{Position=UDim2.fromOffset(3,11),BackgroundColor3=CurrentTheme.Muted},0.18)
        end
    end
    paint()
    table.insert(BloxThemeRefresh,paint)
    pill.Activated:Connect(function()
        if unloading then return end
        BloxOn[key]=not BloxOn[key]
        paint()
        if onFlip then onFlip(BloxOn[key]) end
    end)
    local handle={}
    function handle.Set(v)
        BloxOn[key]=v and true or false
        paint()
        if onFlip then onFlip(BloxOn[key]) end
    end
    return handle
end

function BloxSlider(parent,label,y,min,max,key,onMove)
    local initial=BloxVals[key]
    Create("TextLabel",{
        Position=UDim2.fromOffset(13,y),
        Size=UDim2.new(1,-120,0,15),
        BackgroundTransparency=1,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Left
    },parent)
    local readout=Create("TextLabel",{
        AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-13,0,y),
        Size=UDim2.fromOffset(70,15),
        BackgroundTransparency=1,
        Text=tostring(initial),
        TextColor3=UIAccent,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Right
    },parent)
    local track=Create("Frame",{
        Position=UDim2.fromOffset(13,y+19),
        Size=UDim2.new(1,-96,0,6),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0
    },parent)
    Round(track,3)
    local alpha=math.clamp((initial-min)/(max-min),0,1)
    local fill=Create("Frame",{
        Size=UDim2.new(alpha,0,1,0),
        BackgroundColor3=UIAccent,
        BorderSizePixel=0
    },track)
    Round(fill,3)
    local knob=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(alpha,0,0.5,0),
        Size=UDim2.fromOffset(14,14),
        BackgroundColor3=CurrentTheme.Text,
        BorderSizePixel=0
    },track)
    Round(knob,7)
    local draggingSlider=false
    track.InputBegan:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            draggingSlider=true
        end
    end)
    UIS.InputEnded:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            draggingSlider=false
        end
    end)
    UIS.InputChanged:Connect(function(input)
        if draggingSlider and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
            local a=math.clamp((input.Position.X-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)
            local val=math.floor(min+(max-min)*a+0.5)
            fill.Size=UDim2.new(a,0,1,0)
            knob.Position=UDim2.new(a,0,0.5,0)
            readout.Text=tostring(val)
            BloxVals[key]=val
            if onMove then onMove(val) end
        end
    end)
end

function BloxButton(parent,label,x,anchorRight,y,w,h,onclick)
    local btn=Create("TextButton",{
        Name="BloxBtn"..label,
        AnchorPoint=anchorRight and Vector2.new(1,0) or Vector2.new(0,0),
        Position=anchorRight and UDim2.new(1,-13,0,y) or UDim2.fromOffset(x,y),
        Size=UDim2.fromOffset(w,h),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        AutoButtonColor=false
    },parent)
    Round(btn,6)
    local st=Stroke(btn,UIAccent,0.5)
    table.insert(BloxStrokes,st)
    local function paint(on)
        Tween(btn,{BackgroundColor3=on and UIAccent:Lerp(Color3.new(0,0,0),0.65) or CurrentTheme.Panel},0.12)
    end
    btn.MouseEnter:Connect(function() if not unloading then paint(true) end end)
    btn.MouseLeave:Connect(function() if not unloading then paint(false) end end)
    btn.Activated:Connect(function()
        if unloading then return end
        paint(true)
        task.delay(0.12,function() paint(false) end)
        local ok,err=pcall(onclick)
        if not ok then warn("[BUBBA BLOX]: button error:",err) end
    end)
    table.insert(BloxThemeRefresh,function() paint(false) end)
    return btn
end

------------------------------------------------------------
-- BACKGROUND LOOPS (all pcall shielded, watchdog heartbeat)
------------------------------------------------------------
task.spawn(function()
    while ScreenGui.Parent and not unloading do
        local ok=pcall(function()
            if BloxOn.FruitNotifier or BloxOn.FruitESP then
                BloxProcessFruits()
                BloxUpdateFruitGlow()
            end
        end)
        task.wait((BloxOn.FruitNotifier or BloxOn.FruitESP) and 0.15 or (ok and 0.3 or 0.6))
    end
end)

task.spawn(function()
    while ScreenGui.Parent and not unloading do
        local ok=pcall(function()
            if BloxOn.PlayerESP then BloxUpdatePlayerESP() end
        end)
        task.wait((BloxOn.PlayerESP and 0.15) or (ok and 0.3 or 0.6))
    end
end)

-- status loop: pill + live labels + heartbeat, runs in ANY game
task.spawn(function()
    while ScreenGui.Parent and not unloading do
        pcall(function()
            local n=BloxProcessFruits()
            if BloxOn.SeaBeastAlert then BloxScanBeasts() end
            BloxCheckLowHP()
            if BloxOn.FpsBoost then BloxBoostTick() end
            BloxLastPulseAt=os.clock()
            if BloxPill and BloxPill.Parent then
                if n>0 then
                    if BloxPillState~="locked" then
                        BloxPillState="locked"
                        BloxPill.TextColor3=UIAccent
                        BloxPill:SetAttribute("MutedText",false)
                        if not BloxLockNotified then
                            BloxLockNotified=true
                            BloxNotify("Fruit locked — fruit hunter deck is live")
                        end
                    end
                    BloxPill.Text="●  BLOX FRUITS  •  "..tostring(n).." FRUIT"..(n==1 and "" or "S").." TRACKED"
                elseif BloxIsBlox() then
                    if BloxPillState~="waiting" then
                        BloxPillState="waiting"
                        BloxPill.TextColor3=UIAccent
                        BloxPill:SetAttribute("MutedText",false)
                    end
                    BloxPill.Text="●  IN BLOX FRUITS  •  SCANNING FOR FRUITS"
                else
                    if BloxPillState~="scan" then
                        BloxPillState="scan"
                        BloxPill.TextColor3=CurrentTheme.Muted
                        BloxPill:SetAttribute("MutedText",true)
                    end
                    BloxPill.Text="●  SCANNING FOR FRUITS..."
                end
            end
            if BloxFruitLabel and BloxFruitLabel.Parent then
                BloxFruitLabel.Text="FRUITS: "..tostring(n).." TRACKED  •  "..tostring(BloxAlertCount).." SPAWN ALERTS THIS SESSION"
            end
            if BloxTrackLabel and BloxTrackLabel.Parent then
                local p=0
                for _ in pairs(BloxPlayerTags) do p=p+1 end
                BloxTrackLabel.Text="TRACKING: "..tostring(p).." PLAYER"..(p==1 and "" or "S").."  •  "..tostring(BloxBeastCount()).." SEA BEAST"..(BloxBeastCount()==1 and "" or "S")
            end
            if BloxEngineLabel and BloxEngineLabel.Parent then
                if not BloxArmed() then
                    BloxEngineLabel.Text="ENGINE: OFF — FLIP ANY SWITCH, IT FIRES IN ANY GAME"
                    BloxEngineLabel.TextColor3=CurrentTheme.Muted
                else
                    BloxEngineLabel.Text="ENGINE: LIVE — WATCHDOG RUNNING (PULSE OK)"
                    BloxEngineLabel.TextColor3=UIAccent
                end
            end
        end)
        task.wait(0.25)
    end
end)

------------------------------------------------------------
-- SECTIONS + CONTROLS
------------------------------------------------------------
-- FRUIT FINDER (y 0, height 290)
BloxSecFruit=BloxSection("FRUIT FINDER","Know the second a devil fruit spawns.",290,0)
BloxTgl.Notify=BloxToggle(BloxSecFruit,"FRUIT NOTIFIER (SPAWN ALERT)",46,"FruitNotifier",function(on)
    if on then
        local n=BloxForceScan()
        if n==0 then
            BloxNotify("Fruit notifier armed — spawn alerts are live")
        end
    else
        BloxNotify("Fruit notifier off")
    end
end)
BloxTgl.Esp=BloxToggle(BloxSecFruit,"FRUIT ESP (GLOW + DISTANCE)",84,"FruitESP",function(on)
    if on then
        BloxProcessFruits(true)
        BloxUpdateFruitGlow()
        BloxNotify("Fruit ESP on — glow + live distance tags")
    else
        BloxUpdateFruitGlow()
        BloxNotify("Fruit ESP off")
    end
end)
BloxButton(BloxSecFruit,"SCAN NOW",13,false,122,140,26,function()
    BloxForceScan()
end)
BloxButton(BloxSecFruit,"TEST ALERT",13,true,122,140,26,function()
    BloxAlertCount=BloxAlertCount+1
    BloxBeep()
    BloxFlashHit()
    BloxNotify("FRUIT SPAWNED: TEST FRUIT — ALERT SYSTEM OK (ANY GAME)")
    if BloxSpawnLabel and BloxSpawnLabel.Parent then
        BloxSpawnLabel.Text="LAST SPAWN: TEST FRUIT (ALERT CHECK)"
    end
end)
BloxFruitLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(13,160),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="FRUITS: 0 TRACKED  •  0 SPAWN ALERTS THIS SESSION",
    TextColor3=UIAccent,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},BloxSecFruit)
BloxSpawnLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(13,176),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="LAST SPAWN: NONE YET",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},BloxSecFruit)
table.insert(BloxMutedLabels,BloxSpawnLabel)
BloxEngineLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(13,200),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="ENGINE: OFF — FLIP ANY SWITCH, IT FIRES IN ANY GAME",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},BloxSecFruit)
local bloxFruitNote=Create("TextLabel",{
    Position=UDim2.fromOffset(13,240),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="NOTIFIER = SPAWN TOAST + BEEP + DISTANCE. ESP = GLOW + LIVE TAG. NO GAME GATE ANYWHERE.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},BloxSecFruit)
table.insert(BloxMutedLabels,bloxFruitNote)

-- PLAYER ESP (y 302, height 130)
BloxSecPlayers=BloxSection("PLAYER ESP","Every player on the server, glowing through walls.",130,302)
BloxTgl.Players=BloxToggle(BloxSecPlayers,"PLAYER ESP (NAME + DISTANCE)",46,"PlayerESP",function(on)
    if on then
        BloxUpdatePlayerESP()
        BloxNotify("Player ESP on — works in every game, not just Blox Fruits")
    else
        BloxUpdatePlayerESP()
        BloxNotify("Player ESP off")
    end
end)
BloxTrackLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(13,84),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="TRACKING: 0 PLAYERS  •  0 SEA BEASTS",
    TextColor3=UIAccent,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},BloxSecPlayers)
local bloxPlayerNote=Create("TextLabel",{
    Position=UDim2.fromOffset(13,106),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="HIGHLIGHTS EVERY PLAYER IN THE SERVER — ANY GAME, ANY SERVER.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},BloxSecPlayers)
table.insert(BloxMutedLabels,bloxPlayerNote)

-- OCEAN WATCH (y 444, height 140)
BloxSecOcean=BloxSection("OCEAN WATCH","Red alert the second a sea beast surfaces.",140,444)
BloxTgl.Beast=BloxToggle(BloxSecOcean,"SEA BEAST ALERT (FLASH + BEEP)",46,"SeaBeastAlert",function(on)
    if on then
        BloxScanBeasts(true)
        BloxNotify("Sea beast watch on — surface alerts are live")
    else
        BloxScanBeasts(true)
        BloxNotify("Sea beast watch off")
    end
end)
local bloxOceanNote=Create("TextLabel",{
    Position=UDim2.fromOffset(13,84),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="FLASH + BEEP + RED GLOW THE MOMENT ONE SURFACES NEAR YOU.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},BloxSecOcean)
table.insert(BloxMutedLabels,bloxOceanNote)

-- SURVIVAL (y 596, height 170)
BloxSecSurvive=BloxSection("SURVIVAL","Health guard for long grind sessions.",170,596)
BloxTgl.LowHP=BloxToggle(BloxSecSurvive,"LOW HP ALERT (FLASH + BEEP)",46,"LowHPAlert",function(on)
    BloxNotify(on and "Low HP alert armed — flash + beep under the line" or "Low HP alert off")
end)
BloxSlider(BloxSecSurvive,"LOW HP PERCENT",92,10,80,"LowHPPercent")
local bloxSurviveNote=Create("TextLabel",{
    Position=UDim2.fromOffset(13,136),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="RED SCREEN FLASH + BEEP WHEN YOUR HEALTH DROPS BELOW THE LINE.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},BloxSecSurvive)
table.insert(BloxMutedLabels,bloxSurviveNote)

-- PERFORMANCE (y 778, height 150)
BloxSecBoost=BloxSection("PERFORMANCE","Frames over fireworks.",150,778)
BloxTgl.Boost=BloxToggle(BloxSecBoost,"FPS BOOST (FULL RESTORE)",46,"FpsBoost",function(on)
    if on then
        BloxBoostApply()
        BloxNotify("FPS boost on — post effects + particles killed, switch off to restore")
    else
        BloxBoostRestore()
        BloxNotify("FPS boost off — world fully restored")
    end
end)
BloxBoostLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(13,84),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="BOOST: OFF — WORLD FULLY RESTORED",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},BloxSecBoost)
table.insert(BloxMutedLabels,BloxBoostLabel)
local bloxBoostNote=Create("TextLabel",{
    Position=UDim2.fromOffset(13,106),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="KILLS POST EFFECTS + PARTICLES FOR FRAMES. EVERYTHING RESTORES ON OFF.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},BloxSecBoost)
table.insert(BloxMutedLabels,bloxBoostNote)

------------------------------------------------------------
-- CLEANUP + THEME CHAIN
------------------------------------------------------------
function BloxStopAll()
    BloxPcall(function()
        for _,g in pairs(BloxGlow) do
            pcall(function() g.Hi:Destroy() end)
            pcall(function() g.Tag:Destroy() end)
        end
        for k in pairs(BloxGlow) do BloxGlow[k]=nil end
        for _,rec in pairs(BloxBeastTags) do
            pcall(function() rec.Hi:Destroy() end)
        end
        for k in pairs(BloxBeastTags) do BloxBeastTags[k]=nil end
        for _,rec in pairs(BloxPlayerTags) do
            pcall(function() rec.Hi:Destroy() end)
            pcall(function() rec.Tag:Destroy() end)
        end
        for k in pairs(BloxPlayerTags) do BloxPlayerTags[k]=nil end
        BloxBoostRestore()
        if BloxFlash and BloxFlash.Parent then
            BloxFlash.BackgroundTransparency=1
            BloxFlash.Visible=false
        end
    end)
end

ScreenGui.Destroying:Connect(function()
    pcall(function() BloxStopAll() end)
end)

task.spawn(function()
    while ScreenGui.Parent and not unloading do
        task.wait(0.5)
    end
    pcall(function() BloxStopAll() end)
end)

BloxBaseTheme=ApplyTheme
ApplyTheme=function(theme)
    BloxBaseTheme(theme)
    for _,sec in ipairs(BloxPanels) do
        Tween(sec,{BackgroundColor3=theme.PanelLight},0.2)
    end
    for _,st in ipairs(BloxStrokes) do
        st.Color=theme.Accent
        st.Transparency=0.65
    end
    for _,l in ipairs(BloxMutedLabels) do
        l.TextColor3=theme.Muted
    end
    if BloxFruitLabel and BloxFruitLabel.Parent then
        BloxFruitLabel.TextColor3=theme.Accent
    end
    if BloxTrackLabel and BloxTrackLabel.Parent then
        BloxTrackLabel.TextColor3=theme.Accent
    end
    for _,paint in ipairs(BloxThemeRefresh) do
        paint()
    end
    if BloxPill and BloxPill.Parent then
        if BloxPillState=="scan" then
            BloxPill.TextColor3=theme.Muted
        else
            BloxPill.TextColor3=theme.Accent
        end
    end
    if BloxNote and BloxNote.Parent then
        BloxNote.BackgroundColor3=theme.PanelLight
        BloxNoteStroke.Color=theme.Accent
        BloxNoteLabel.TextColor3=theme.Text
    end
end
end)
if not bloxOk then warn("[BUBBA BLOX]:",bloxErr) end
end


--========================================================
-- DOORS TAB | ENTITY SURVIVAL DECK (NO GAME GATE)
-- The switches fire in ANY server: nothing asks "am I
-- really in Doors?" before acting. If an entity is
-- anywhere in the map, this deck sees it.
--   * entity radar  -> fuzzy name sweep over the
--                      workspace + CurrentRooms: the
--                      second Rush/Ambush/Halt/Void/
--                      Dread spawns you get a red flash,
--                      a beep and a HIDE NOW toast
--   * entity ESP    -> red glow + live distance tag on
--                      every tracked entity
--   * auto hide     -> danger spawns = you are teleported
--                      into the nearest closet / wardrobe
--                      / locker / freezer in range, then
--                      walked back out when it is clear
--   * anti-screech  -> snaps the camera onto Screech the
--                      frame it spawns (look at it = live)
--   * eyes avoid    -> pins the camera at the floor while
--                      Eyes is in the room (don't look)
--   * loot ESP      -> doors (cyan), items + keys
--                      (yellow), gold piles (gold) with
--                      live distance tags
--   * drive         -> per-frame RenderStepped + Heartbeat
--                      events AND a 10 Hz watchdog loop,
--                      so the deck keeps pulsing even if
--                      the event connections die in an
--                      executor
--   * sentinels     -> every throttle stamp is seeded
--                      to -10 so a fresh os.clock() can
--                      never collide with a sentinel
-- legit LocalScript APIs only, every step pcall shielded.
--========================================================
do
local doorsOk,doorsErr=pcall(function()
DoorsOn={EntityRadar=false,EntityESP=false,AutoHide=false,AntiScreech=false,EyesAvoid=false,DoorESP=false,ItemESP=false,GoldESP=false}
DoorsVals={HideRange=80,DangerClear=1.5}
DoorsTgl={}
DoorsPage=Pages.DOORS

DoorsPanels={}
DoorsStrokes={}
DoorsMutedLabels={}
DoorsThemeRefresh={}

-- throttle sentinels (seeded -10: a fresh os.clock() can never collide)
DoorsLastSweep=-10
DoorsLastLoot=-10
DoorsLastHideScan=-10
DoorsLastPulseAt=-10
DoorsLastBeep=0
DoorsDangerAlerts=0
DoorsLastDanger=""

DoorsActive={}   -- entity inst -> {Inst,Part,Name,Kind}
DoorsGlow={}     -- entity inst -> {Hi,Tag,Text}
DoorsLootMap={}  -- loot part  -> {Hi,Tag,Text,Kind}
DoorsLootCounts={door=0,item=0,gold=0}
DoorsHidden=false
DoorsHideReturn=nil
DoorsLastDangerAt=-10
DoorsPillState="scan"
DoorsHideCache=nil
DoorsHideCacheAt=-10

function DoorsPcall(fn) pcall(fn) end
function DoorsChar() return Player and Player.Character end
function DoorsRoot()
    local ch=DoorsChar()
    return ch and (ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("Torso") or ch.PrimaryPart)
end

-- in a Doors server? this only picks the pill wording -- it
-- NEVER blocks a switch: every switch works in any game
function DoorsIsDoors()
    if game.PlaceId==6516141723 then return true end
    if DetectedGame and DetectedGame.Name then
        local n=string.lower(tostring(DetectedGame.Name))
        if n:find("doors",1,true) then return true end
    end
    return false
end

function DoorsArmed()
    return (DoorsOn.EntityRadar or DoorsOn.EntityESP or DoorsOn.AutoHide
        or DoorsOn.AntiScreech or DoorsOn.EyesAvoid or DoorsOn.DoorESP
        or DoorsOn.ItemESP or DoorsOn.GoldESP)==true
end

------------------------------------------------------------
-- ENTITY DATABASE + RADAR SWEEP (zero game gating)
------------------------------------------------------------
DoorsDangerFrags={"rush","ambush","halt","glitch","void","dread"}
DoorsWatchFrags={"screech","eyes","figure","seek","dupe","timothy","goblino","bob"}

function DoorsKindOf(name)
    local n=string.lower(tostring(name or ""))
    if #n==0 then return nil end
    for _,frag in ipairs(DoorsDangerFrags) do
        if n:find(frag,1,true) then return "danger" end
    end
    for _,frag in ipairs(DoorsWatchFrags) do
        if n:find(frag,1,true) then return "watch" end
    end
    return nil
end

-- Model -> its main part, BasePart -> itself, else nil
function DoorsResolvePart(inst)
    if not inst then return nil end
    local ok,r=pcall(function()
        if inst:IsA("BasePart") then return inst end
        if inst:IsA("Model") then
            return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart")
        end
        return nil
    end)
    if ok then return r end
    return nil
end

function DoorsSweep(force)
    local now=os.clock()
    if not force and now-DoorsLastSweep<0.15 then return end
    DoorsLastSweep=now
    DoorsPcall(function()
        local found={}
        local scope={}
        -- layer 1: workspace children (entities roam the root)
        for _,c in ipairs(workspace:GetChildren()) do
            scope[#scope+1]=c
        end
        -- layer 2: CurrentRooms rooms + their direct children
        local cr=nil
        pcall(function() cr=workspace:FindFirstChild("CurrentRooms") end)
        if cr then
            for _,room in ipairs(cr:GetChildren()) do
                scope[#scope+1]=room
                for _,thing in ipairs(room:GetChildren()) do
                    scope[#scope+1]=thing
                end
            end
        end
        for _,inst in ipairs(scope) do
            local kind=DoorsKindOf(inst.Name)
            if kind then
                found[inst]={Inst=inst,Part=DoorsResolvePart(inst),Name=tostring(inst.Name),Kind=kind}
            end
        end
        -- alert the new ones
        for inst,rec in pairs(found) do
            if not DoorsActive[inst] then
                DoorsActive[inst]=rec
                DoorsEntityAlert(rec)
            end
        end
        -- clear the gone ones
        for inst,rec in pairs(DoorsActive) do
            if not found[inst] then
                DoorsActive[inst]=nil
                local g=DoorsGlow[inst]
                if g then
                    pcall(function() g.Hi:Destroy() end)
                    pcall(function() g.Tag:Destroy() end)
                    DoorsGlow[inst]=nil
                end
            end
        end
    end)
end

function DoorsEntityAlert(rec)
    local n=string.lower(tostring(rec.Name))
    if rec.Kind=="danger" then
        DoorsDangerAlerts=DoorsDangerAlerts+1
        DoorsLastDanger=string.upper(tostring(rec.Name))
        DoorsBeep()
        DoorsFlashHit()
        local label="HIDE NOW"
        if n:find("rush",1,true) then
            label="RUSH INCOMING — HIDE NOW"
        elseif n:find("ambush",1,true) then
            label="AMBUSH INCOMING — IT COMES BACK"
        elseif n:find("halt",1,true) then
            label="HALT IS BEHIND YOU — TURN AROUND"
        elseif n:find("dread",1,true) then
            label="DREAD — KEEP MOVING"
        elseif n:find("void",1,true) or n:find("glitch",1,true) then
            label="VOID BREACH — WATCH YOUR BACK"
        end
        DoorsNotify(label)
    else
        local hint=""
        if n:find("screech",1,true) then
            hint=" — LOOK AT IT"
        elseif n:find("eyes",1,true) then
            hint=" — LOOK AWAY"
        elseif n:find("figure",1,true) then
            hint=" — STAY QUIET"
        elseif n:find("seek",1,true) then
            hint=" — RUN"
        end
        DoorsNotify("ENTITY: "..string.upper(tostring(rec.Name))..hint)
    end
    if DoorsAlertLabel and DoorsAlertLabel.Parent then
        DoorsAlertLabel.Text="LAST ALERT: "..string.upper(tostring(rec.Name))
    end
end

function DoorsEntityCount()
    local n=0
    for _ in pairs(DoorsActive) do n=n+1 end
    return n
end

function DoorsDangerEntity()
    for _,rec in pairs(DoorsActive) do
        if rec.Kind=="danger" then return rec end
    end
    return nil
end

function DoorsFindEntity(frag)
    for _,rec in pairs(DoorsActive) do
        if string.find(string.lower(tostring(rec.Name)),frag,1,true) then return rec end
    end
    return nil
end

------------------------------------------------------------
-- ENTITY ESP (red glow for danger, accent for watchers)
------------------------------------------------------------
function DoorsUpdateEntityGlow()
    DoorsPcall(function()
        local root=DoorsRoot()
        for inst,rec in pairs(DoorsActive) do
            local g=DoorsGlow[inst]
            if not g then
                local host=rec.Part or inst
                local hi=Create("Highlight",{
                    Name="BubbaEntityGlow",
                    FillColor=rec.Kind=="danger" and Color3.fromRGB(255,60,60) or UIAccent,
                    OutlineColor=Color3.fromRGB(255,255,255),
                    FillTransparency=0.35,
                    OutlineTransparency=0,
                    DepthMode=Enum.HighlightDepthMode.AlwaysOnTop,
                    Adornee=inst
                },inst)
                local tag=Create("BillboardGui",{
                    Name="BubbaEntityTag",
                    Size=UDim2.fromOffset(170,18),
                    StudsOffset=Vector3.new(0,3,0),
                    AlwaysOnTop=true,
                    Adornee=host
                },host)
                local txt=Create("TextLabel",{
                    Name="TagText",
                    Size=UDim2.fromScale(1,1),
                    BackgroundTransparency=1,
                    Text="",
                    TextColor3=Color3.fromRGB(255,255,255),
                    TextSize=11,
                    Font=Enum.Font.GothamBlack,
                    TextStrokeTransparency=0.4
                },tag)
                g={Hi=hi,Tag=tag,Text=txt}
                DoorsGlow[inst]=g
            end
            local label=string.upper(tostring(rec.Name))
            if root and rec.Part then
                label=label.."  •  "..tostring(math.floor((rec.Part.Position-root.Position).Magnitude+0.5)).." STUDS"
            end
            g.Text.Text=label
        end
        for inst,g in pairs(DoorsGlow) do
            if not DoorsActive[inst] or not inst.Parent or not DoorsOn.EntityESP then
                pcall(function() g.Hi:Destroy() end)
                pcall(function() g.Tag:Destroy() end)
                DoorsGlow[inst]=nil
            end
        end
    end)
end

------------------------------------------------------------
-- AUTO HIDE (nearest closet + auto exit when clear)
------------------------------------------------------------
DoorsHideFrags={"closet","wardrobe","locker","freezer"}

function DoorsHideSpotName(name)
    local n=string.lower(tostring(name or ""))
    for _,frag in ipairs(DoorsHideFrags) do
        if n:find(frag,1,true) then return true end
    end
    return false
end

function DoorsFindHideSpot()
    local root=DoorsRoot()
    if not root then return nil end
    local best=nil
    local bestDist=DoorsVals.HideRange or 80
    DoorsPcall(function()
        for _,d in ipairs(workspace:GetDescendants()) do
            if DoorsHideSpotName(d.Name) then
                local part=nil
                pcall(function()
                    if d:IsA("BasePart") then
                        part=d
                    elseif d:IsA("Model") then
                        part=d.PrimaryPart or d:FindFirstChildWhichIsA("BasePart")
                    end
                end)
                if part then
                    local dist=(part.Position-root.Position).Magnitude
                    if dist<=bestDist then
                        bestDist=dist
                        best=part
                    end
                end
            end
        end
    end)
    return best
end

function DoorsAutoHideTick()
    DoorsSweep()
    local danger=DoorsDangerEntity()
    if danger and not DoorsHidden then
        local root=DoorsRoot()
        if root then
            local spot=DoorsFindHideSpot()
            if spot then
                DoorsHideReturn=root.CFrame
                DoorsPcall(function() root.CFrame=spot.CFrame end)
                DoorsHidden=true
                DoorsNotify("AUTO-HIDE: inside "..string.upper(tostring(spot.Name)).." — waiting for clear")
            else
                local now=os.clock()
                if now-DoorsLastHideScan>4 then
                    DoorsLastHideScan=now
                    DoorsNotify("AUTO-HIDE: no closet in range — run to a wardrobe")
                end
            end
        end
    elseif not danger and DoorsHidden then
        if os.clock()-DoorsLastDangerAt>(DoorsVals.DangerClear or 1.5) then
            local root=DoorsRoot()
            if root and DoorsHideReturn then
                local back=DoorsHideReturn
                DoorsPcall(function() root.CFrame=back end)
            end
            DoorsHidden=false
            DoorsHideReturn=nil
            DoorsNotify("CLEAR — back on your feet")
        end
    end
    if danger then
        DoorsLastDangerAt=os.clock()
    end
end

function DoorsExitHide()
    if not DoorsHidden then return end
    local root=DoorsRoot()
    if root and DoorsHideReturn then
        local back=DoorsHideReturn
        DoorsPcall(function() root.CFrame=back end)
    end
    DoorsHidden=false
    DoorsHideReturn=nil
end

------------------------------------------------------------
-- CAMERA SURVIVAL (anti-screech look + eyes avoid)
------------------------------------------------------------
function DoorsAntiScreechTick()
    local rec=DoorsFindEntity("screech")
    if not rec or not rec.Part then return end
    DoorsPcall(function()
        local cam=workspace.CurrentCamera
        if not cam then return end
        local pos=cam.CFrame.Position
        cam.CFrame=CFrame.lookAt(pos,rec.Part.Position)
    end)
end

function DoorsEyesAvoidTick()
    local rec=DoorsFindEntity("eyes")
    if not rec then return end
    DoorsPcall(function()
        local cam=workspace.CurrentCamera
        if not cam then return end
        local pos=cam.CFrame.Position
        -- hard look at the floor: Eyes only hurts what looks at it
        cam.CFrame=CFrame.new(pos)*CFrame.Angles(math.rad(80),0,0)
    end)
end

------------------------------------------------------------
-- LOOT ESP (doors / items / gold, with live distance tags)
------------------------------------------------------------
DoorsItemFrags={"key","lighter","flashlight","lockpick","vitamin","bandage","candle","crucifix","battery","smoothie","fuse","skeleton"}

function DoorsLootKind(name)
    local n=string.lower(tostring(name or ""))
    if #n==0 then return nil end
    if n:find("gold",1,true) or n:find("coin",1,true) or n:find("money",1,true) then return "gold" end
    for _,frag in ipairs(DoorsItemFrags) do
        if n:find(frag,1,true) then return "item" end
    end
    if n:find("door",1,true) and not n:find("knob",1,true) and not n:find("frame",1,true) then return "door" end
    return nil
end

function DoorsClearLoot()
    for part,rec in pairs(DoorsLootMap) do
        pcall(function() rec.Hi:Destroy() end)
        pcall(function() rec.Tag:Destroy() end)
    end
    for k in pairs(DoorsLootMap) do DoorsLootMap[k]=nil end
    DoorsLootCounts={door=0,item=0,gold=0}
end

function DoorsUpdateLoot(force)
    if not (DoorsOn.DoorESP or DoorsOn.ItemESP or DoorsOn.GoldESP) then
        if next(DoorsLootMap) then DoorsClearLoot() end
        return
    end
    local now=os.clock()
    if not force and now-DoorsLastLoot<1.25 then return end
    DoorsLastLoot=now
    DoorsPcall(function()
        local root=DoorsRoot()
        local wanted={door=DoorsOn.DoorESP,item=DoorsOn.ItemESP,gold=DoorsOn.GoldESP}
        local found={}
        local claimed={}
        -- scope: CurrentRooms descendants (the real loot lives there),
        -- else workspace children + grandchildren
        local list={}
        local cr=nil
        pcall(function() cr=workspace:FindFirstChild("CurrentRooms") end)
        if cr then
            for _,d in ipairs(cr:GetDescendants()) do list[#list+1]=d end
        else
            for _,c in ipairs(workspace:GetChildren()) do
                list[#list+1]=c
                for _,k in ipairs(c:GetChildren()) do list[#list+1]=k end
            end
        end
        for _,d in ipairs(list) do
            local kind=DoorsLootKind(d.Name)
            if kind and wanted[kind] then
                local part=nil
                pcall(function()
                    if d:IsA("BasePart") then
                        part=d
                    elseif d:IsA("Model") or d:IsA("Tool") then
                        part=d.PrimaryPart or d:FindFirstChildWhichIsA("BasePart")
                    end
                end)
                -- the container claims its own part once (no double glow)
                if part and not claimed[part] then
                    claimed[part]=true
                    found[part]=kind
                end
            end
        end
        for part,kind in pairs(found) do
            if not DoorsLootMap[part] then
                local color=kind=="gold" and Color3.fromRGB(255,170,0)
                    or (kind=="item" and Color3.fromRGB(255,200,60) or Color3.fromRGB(0,170,255))
                local hi=Create("Highlight",{
                    Name="BubbaDoorsESP",
                    FillColor=color,
                    OutlineColor=Color3.fromRGB(255,255,255),
                    FillTransparency=0.5,
                    OutlineTransparency=0,
                    DepthMode=Enum.HighlightDepthMode.AlwaysOnTop,
                    Adornee=part
                },part)
                local tag=Create("BillboardGui",{
                    Name="BubbaLootTag",
                    Size=UDim2.fromOffset(150,16),
                    StudsOffset=Vector3.new(0,2.5,0),
                    AlwaysOnTop=true,
                    Adornee=part
                },part)
                local txt=Create("TextLabel",{
                    Name="TagText",
                    Size=UDim2.fromScale(1,1),
                    BackgroundTransparency=1,
                    Text="",
                    TextColor3=color,
                    TextSize=10,
                    Font=Enum.Font.GothamBold,
                    TextStrokeTransparency=0.5
                },tag)
                DoorsLootMap[part]={Hi=hi,Tag=tag,Text=txt,Kind=kind}
            end
        end
        for part,rec in pairs(DoorsLootMap) do
            if not found[part] or not wanted[rec.Kind] or not part.Parent then
                pcall(function() rec.Hi:Destroy() end)
                pcall(function() rec.Tag:Destroy() end)
                DoorsLootMap[part]=nil
            else
                local label=string.upper(tostring(part.Parent and part.Parent.Name or part.Name))
                if root then
                    label=label.."  •  "..tostring(math.floor((part.Position-root.Position).Magnitude+0.5)).." STUDS"
                end
                rec.Text.Text=label
            end
        end
        DoorsLootCounts={door=0,item=0,gold=0}
        for _,rec in pairs(DoorsLootMap) do
            DoorsLootCounts[rec.Kind]=DoorsLootCounts[rec.Kind]+1
        end
    end)
end

------------------------------------------------------------
-- BEEP + RED FLASH
------------------------------------------------------------
DoorsFlash=Create("Frame",{
    Name="BubbaDoorsFlash",
    Size=UDim2.fromScale(1,1),
    BackgroundColor3=Color3.fromRGB(255,60,60),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ZIndex=400,
    Visible=false
},ScreenGui)

DoorsFlashBar=Create("Frame",{
    Name="FlashBar",
    AnchorPoint=Vector2.new(0.5,0.5),
    Position=UDim2.fromScale(0.5,0.5),
    Size=UDim2.new(1,-120,0,3),
    BackgroundColor3=Color3.fromRGB(255,60,60),
    BackgroundTransparency=0.25,
    BorderSizePixel=0,
    ZIndex=401
},DoorsFlash)
Round(DoorsFlashBar,2)

function DoorsBeep()
    local now=os.clock()
    if now-DoorsLastBeep<0.45 then return end
    DoorsLastBeep=now
    DoorsPcall(function()
        if not DoorsBeepSound then
            DoorsBeepSound=Create("Sound",{
                Name="BubbaDing",
                SoundId="rbxasset://sounds/electronicpingshort.wav",
                Volume=0.55
            },game:GetService("SoundService"))
        end
        game:GetService("SoundService"):PlayLocalSound(DoorsBeepSound)
    end)
end

function DoorsFlashHit()
    if not (DoorsFlash and DoorsFlash.Parent) then return end
    DoorsFlash.Visible=true
    Tween(DoorsFlash,{BackgroundTransparency=0.82},0.06)
    Tween(DoorsFlashBar,{BackgroundTransparency=0},0.06)
    task.delay(0.18,function()
        if not unloading then
            Tween(DoorsFlash,{BackgroundTransparency=1},0.4)
            Tween(DoorsFlashBar,{BackgroundTransparency=0.25},0.4)
        end
        task.delay(0.45,function()
            if not unloading and DoorsFlash and DoorsFlash.Parent then
                DoorsFlash.Visible=false
            end
        end)
    end)
end

------------------------------------------------------------
-- SHARED NOTIFICATION
------------------------------------------------------------
DoorsNote=Create("Frame",{
    Name="DoorsNote",
    AnchorPoint=Vector2.new(1,1),
    Position=UDim2.new(1,340,1,-124),
    Size=UDim2.fromOffset(300,34),
    BackgroundColor3=CurrentTheme.PanelLight,
    BorderSizePixel=0,
    Visible=false,
    ZIndex=330
},ScreenGui)
Round(DoorsNote,8)
DoorsNoteStroke=Stroke(DoorsNote,UIAccent,0.4,1)
DoorsNoteLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(12,0),
    Size=UDim2.new(1,-24,1,0),
    BackgroundTransparency=1,
    Text="",
    TextColor3=CurrentTheme.Text,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left,
    TextTruncate=Enum.TextTruncate.AtEnd,
    ZIndex=331
},DoorsNote)
DoorsNoteToken=0
function DoorsNotify(msg)
    if unloading or not DoorsNote or not DoorsNote.Parent then return end
    DoorsNoteToken=DoorsNoteToken+1
    local tok=DoorsNoteToken
    DoorsNoteLabel.Text=tostring(msg)
    DoorsNote.Visible=true
    DoorsNote.Position=UDim2.new(1,340,1,-124)
    Tween(DoorsNote,{Position=UDim2.new(1,-16,1,-124)},0.3,Enum.EasingStyle.Quart)
    task.delay(2.6,function()
        if unloading or tok~=DoorsNoteToken then return end
        local tw=Tween(DoorsNote,{Position=UDim2.new(1,340,1,-124)},0.3,Enum.EasingStyle.Quart)
        if tw then tw.Completed:Wait() end
        if tok==DoorsNoteToken and DoorsNote.Parent then DoorsNote.Visible=false end
    end)
end

------------------------------------------------------------
-- PAGE CHROME
------------------------------------------------------------
Create("TextLabel",{
    Position=UDim2.fromOffset(20,12),
    Size=UDim2.new(1,-40,0,25),
    BackgroundTransparency=1,
    Text="Doors",
    TextColor3=CurrentTheme.Text,
    TextSize=18,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},DoorsPage)

Create("TextLabel",{
    Position=UDim2.fromOffset(21,37),
    Size=UDim2.new(1,-42,0,18),
    BackgroundTransparency=1,
    Text="Entity radar, auto hide and loot ESP — no game gate.",
    TextColor3=CurrentTheme.Muted,
    TextSize=10,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},DoorsPage)

DoorsPill=Create("TextLabel",{
    Name="DoorsPill",
    AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-20,0,16),
    Size=UDim2.fromOffset(230,16),
    BackgroundTransparency=1,
    Text="●  RADAR ARMED — ANY SERVER",
    TextColor3=CurrentTheme.Muted,
    TextSize=9,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Right
},DoorsPage)
DoorsPill:SetAttribute("MutedText",true)

DoorsScroll=Create("ScrollingFrame",{
    Name="DoorsScroll",
    Position=UDim2.fromOffset(20,65),
    Size=UDim2.new(1,-40,1,-78),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ScrollBarThickness=3,
    ScrollBarImageColor3=UIAccent,
    ScrollingDirection=Enum.ScrollingDirection.Y,
    CanvasSize=UDim2.new(0,0,0,854),
    AutomaticCanvasSize=Enum.AutomaticSize.None
},DoorsPage)
DoorsScroll.ScrollBarImageTransparency=0.15

function DoorsSection(title,desc,height,order)
    local sec=Create("Frame",{
        Name="DOORS"..title,
        Position=UDim2.fromOffset(0,order),
        Size=UDim2.new(1,0,0,height),
        BackgroundColor3=CurrentTheme.PanelLight,
        BorderSizePixel=0
    },DoorsScroll)
    Round(sec,9)
    local st=Stroke(sec,Color3.fromRGB(55,55,65),0.45)
    table.insert(DoorsPanels,sec)
    table.insert(DoorsStrokes,st)
    Create("TextLabel",{
        Position=UDim2.fromOffset(13,10),
        Size=UDim2.new(1,-26,0,17),
        BackgroundTransparency=1,
        Text=title,
        TextColor3=CurrentTheme.Text,
        TextSize=11,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left
    },sec)
    local sub=Create("TextLabel",{
        Position=UDim2.fromOffset(13,28),
        Size=UDim2.new(1,-26,0,14),
        BackgroundTransparency=1,
        Text=desc,
        TextColor3=CurrentTheme.Muted,
        TextSize=8,
        Font=Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left
    },sec)
    table.insert(DoorsMutedLabels,sub)
    return sec
end

function DoorsToggle(parent,label,y,key,onFlip)
    Create("TextLabel",{
        Position=UDim2.fromOffset(13,y),
        Size=UDim2.new(1,-84,0,16),
        BackgroundTransparency=1,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Left
    },parent)
    local pill=Create("TextButton",{
        Name=label.."Switch",
        AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-13,0,y-3),
        Size=UDim2.fromOffset(46,22),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0,
        Text="",
        AutoButtonColor=false
    },parent)
    Round(pill,11)
    local knob=Create("Frame",{
        AnchorPoint=Vector2.new(0,0.5),
        Position=UDim2.fromOffset(3,11),
        Size=UDim2.fromOffset(16,16),
        BackgroundColor3=CurrentTheme.Muted,
        BorderSizePixel=0
    },pill)
    Round(knob,8)
    local function paint()
        if DoorsOn[key] then
            Tween(pill,{BackgroundColor3=UIAccent:Lerp(Color3.new(0,0,0),0.55)},0.18)
            Tween(knob,{Position=UDim2.fromOffset(27,11),BackgroundColor3=UIAccent},0.18,Enum.EasingStyle.Back)
        else
            Tween(pill,{BackgroundColor3=CurrentTheme.Panel},0.18)
            Tween(knob,{Position=UDim2.fromOffset(3,11),BackgroundColor3=CurrentTheme.Muted},0.18)
        end
    end
    paint()
    table.insert(DoorsThemeRefresh,paint)
    pill.Activated:Connect(function()
        if unloading then return end
        DoorsOn[key]=not DoorsOn[key]
        paint()
        if onFlip then onFlip(DoorsOn[key]) end
    end)
    local handle={}
    function handle.Set(v)
        DoorsOn[key]=v and true or false
        paint()
        if onFlip then onFlip(DoorsOn[key]) end
    end
    return handle
end

function DoorsSlider(parent,label,y,min,max,key,onMove)
    local initial=DoorsVals[key]
    Create("TextLabel",{
        Position=UDim2.fromOffset(13,y),
        Size=UDim2.new(1,-120,0,15),
        BackgroundTransparency=1,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Left
    },parent)
    local readout=Create("TextLabel",{
        AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-13,0,y),
        Size=UDim2.fromOffset(70,15),
        BackgroundTransparency=1,
        Text=tostring(initial),
        TextColor3=UIAccent,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Right
    },parent)
    local track=Create("Frame",{
        Position=UDim2.fromOffset(13,y+19),
        Size=UDim2.new(1,-96,0,6),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0
    },parent)
    Round(track,3)
    local alpha=math.clamp((initial-min)/(max-min),0,1)
    local fill=Create("Frame",{
        Size=UDim2.new(alpha,0,1,0),
        BackgroundColor3=UIAccent,
        BorderSizePixel=0
    },track)
    Round(fill,3)
    local knob=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(alpha,0,0.5,0),
        Size=UDim2.fromOffset(14,14),
        BackgroundColor3=CurrentTheme.Text,
        BorderSizePixel=0
    },track)
    Round(knob,7)
    local draggingSlider=false
    track.InputBegan:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            draggingSlider=true
        end
    end)
    UIS.InputEnded:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            draggingSlider=false
        end
    end)
    UIS.InputChanged:Connect(function(input)
        if draggingSlider and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
            local a=math.clamp((input.Position.X-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)
            local val=math.floor(min+(max-min)*a+0.5)
            fill.Size=UDim2.new(a,0,1,0)
            knob.Position=UDim2.new(a,0,0.5,0)
            readout.Text=tostring(val)
            DoorsVals[key]=val
            if onMove then onMove(val) end
        end
    end)
end

function DoorsButton(parent,label,x,anchorRight,y,w,h,onclick)
    local btn=Create("TextButton",{
        Name="DoorsBtn"..label,
        AnchorPoint=anchorRight and Vector2.new(1,0) or Vector2.new(0,0),
        Position=anchorRight and UDim2.new(1,-13,0,y) or UDim2.fromOffset(x,y),
        Size=UDim2.fromOffset(w,h),
        BackgroundColor3=CurrentTheme.Panel,
        BorderSizePixel=0,
        Text=label,
        TextColor3=CurrentTheme.Text,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        AutoButtonColor=false
    },parent)
    Round(btn,6)
    local st=Stroke(btn,UIAccent,0.5)
    table.insert(DoorsStrokes,st)
    local function paint(on)
        Tween(btn,{BackgroundColor3=on and UIAccent:Lerp(Color3.new(0,0,0),0.65) or CurrentTheme.Panel},0.12)
    end
    btn.MouseEnter:Connect(function() if not unloading then paint(true) end end)
    btn.MouseLeave:Connect(function() if not unloading then paint(false) end end)
    btn.Activated:Connect(function()
        if unloading then return end
        paint(true)
        task.delay(0.12,function() paint(false) end)
        local ok,err=pcall(onclick)
        if not ok then warn("[BUBBA DOORS]: button error:",err) end
    end)
    table.insert(DoorsThemeRefresh,function() paint(false) end)
    return btn
end

------------------------------------------------------------
-- AUTO PARRY-STYLE ENGINE DRIVE (events every frame + watchdog)
------------------------------------------------------------
function DoorsPulse()
    if unloading then return end
    DoorsLastPulseAt=os.clock()
    if not DoorsArmed() then return end
    DoorsSweep()
    if DoorsOn.EntityESP then DoorsUpdateEntityGlow() end
    if DoorsOn.AntiScreech then DoorsAntiScreechTick() end
    if DoorsOn.EyesAvoid then DoorsEyesAvoidTick() end
    if DoorsOn.AutoHide then DoorsAutoHideTick() end
end

DoorsPcall(function()
    local RunService=game:GetService("RunService")
    RunService.RenderStepped:Connect(function()
        pcall(DoorsPulse)
    end)
    RunService.Heartbeat:Connect(function()
        pcall(DoorsPulse)
    end)
end)

-- watchdog: if both event connections ever die (executor quirk,
-- handler error), a plain loop keeps the deck alive -- this is
-- the bypass that makes the toggles impossible to kill
task.spawn(function()
    while ScreenGui.Parent and not unloading do
        task.wait(0.1)
        if os.clock()-DoorsLastPulseAt>0.3 then
            pcall(DoorsPulse)
        end
    end
end)

------------------------------------------------------------
-- STATUS LOOP (pill + live labels, runs in ANY game)
------------------------------------------------------------
task.spawn(function()
    while ScreenGui.Parent and not unloading do
        pcall(function()
            if DoorsArmed() then
                DoorsSweep()
                DoorsUpdateLoot()
            end
            if DoorsPill and DoorsPill.Parent then
                local danger=DoorsDangerEntity()
                local n=DoorsEntityCount()
                if danger then
                    if DoorsPillState~="danger" then
                        DoorsPillState="danger"
                        DoorsPill.TextColor3=Color3.fromRGB(255,80,80)
                        DoorsPill:SetAttribute("MutedText",false)
                    end
                    DoorsPill.Text="●  DOORS  •  "..string.upper(tostring(danger.Name)).." — HIDE"
                elseif n>0 then
                    if DoorsPillState~="tracked" then
                        DoorsPillState="tracked"
                        DoorsPill.TextColor3=UIAccent
                        DoorsPill:SetAttribute("MutedText",false)
                    end
                    DoorsPill.Text="●  DOORS  •  "..tostring(n).." ENTIT"..(n==1 and "Y" or "IES").." ON RADAR"
                elseif DoorsIsDoors() then
                    if DoorsPillState~="waiting" then
                        DoorsPillState="waiting"
                        DoorsPill.TextColor3=UIAccent
                        DoorsPill:SetAttribute("MutedText",false)
                    end
                    DoorsPill.Text="●  IN DOORS  •  RADAR ARMED"
                else
                    if DoorsPillState~="scan" then
                        DoorsPillState="scan"
                        DoorsPill.TextColor3=CurrentTheme.Muted
                        DoorsPill:SetAttribute("MutedText",true)
                    end
                    DoorsPill.Text="●  RADAR ARMED — ANY SERVER"
                end
            end
            if DoorsEntityLabel and DoorsEntityLabel.Parent then
                local n=DoorsEntityCount()
                if n>0 then
                    DoorsEntityLabel.Text="ENTITIES: "..tostring(n).." ON RADAR  •  "..tostring(DoorsDangerAlerts).." DANGER ALERTS"
                else
                    DoorsEntityLabel.Text="ENTITIES: NONE ON RADAR  •  "..tostring(DoorsDangerAlerts).." DANGER ALERTS"
                end
            end
            if DoorsHideLabel and DoorsHideLabel.Parent then
                if DoorsHidden then
                    DoorsHideLabel.Text="HIDE STATUS: INSIDE — WAITING FOR CLEAR"
                    DoorsHideLabel.TextColor3=UIAccent
                else
                    DoorsHideLabel.Text="HIDE STATUS: STANDING BY"
                    DoorsHideLabel.TextColor3=CurrentTheme.Muted
                end
            end
            if DoorsLootLabel and DoorsLootLabel.Parent then
                DoorsLootLabel.Text="TRACKED: "..tostring(DoorsLootCounts.door).." DOORS  •  "..tostring(DoorsLootCounts.item).." ITEMS  •  "..tostring(DoorsLootCounts.gold).." GOLD"
            end
            if DoorsEngineLabel and DoorsEngineLabel.Parent then
                if not DoorsArmed() then
                    DoorsEngineLabel.Text="ENGINE: OFF — FLIP ANY SWITCH, IT FIRES IN ANY GAME"
                    DoorsEngineLabel.TextColor3=CurrentTheme.Muted
                else
                    DoorsEngineLabel.Text="ENGINE: LIVE — WATCHDOG RUNNING (PULSE OK)"
                    DoorsEngineLabel.TextColor3=UIAccent
                end
            end
        end)
        task.wait(0.25)
    end
end)

------------------------------------------------------------
-- SECTIONS + CONTROLS
------------------------------------------------------------
-- ENTITY RADAR (y 0, height 300)
DoorsSecRadar=DoorsSection("ENTITY RADAR","Red flash + beep the second danger spawns.",300,0)
DoorsTgl.Radar=DoorsToggle(DoorsSecRadar,"ENTITY RADAR (FLASH + BEEP)",46,"EntityRadar",function(on)
    if on then
        DoorsSweep(true)
        local n=DoorsEntityCount()
        DoorsNotify("Entity radar ON — "..tostring(n).." tracked right now (any server)")
    else
        DoorsNotify("Entity radar off")
    end
end)
DoorsTgl.Esp=DoorsToggle(DoorsSecRadar,"ENTITY ESP (RED GLOW)",84,"EntityESP",function(on)
    if on then
        DoorsSweep(true)
        DoorsUpdateEntityGlow()
        DoorsNotify("Entity ESP on — red glow + distance tags")
    else
        DoorsUpdateEntityGlow()
        DoorsNotify("Entity ESP off")
    end
end)
DoorsButton(DoorsSecRadar,"SWEEP NOW",13,false,122,140,26,function()
    DoorsSweep(true)
    local n=DoorsEntityCount()
    if n>0 then
        local names={}
        for _,rec in pairs(DoorsActive) do
            names[#names+1]=string.upper(tostring(rec.Name))
        end
        DoorsNotify("RADAR SWEEP: "..table.concat(names," + ").." TRACKED")
    else
        DoorsNotify("RADAR SWEEP: no entities on the map — radar armed")
    end
end)
DoorsButton(DoorsSecRadar,"TEST ALERT",13,true,122,140,26,function()
    DoorsDangerAlerts=DoorsDangerAlerts+1
    DoorsLastDanger="TEST"
    DoorsBeep()
    DoorsFlashHit()
    DoorsNotify("RUSH INCOMING — HIDE NOW (ALERT CHECK, ANY GAME)")
    if DoorsAlertLabel and DoorsAlertLabel.Parent then
        DoorsAlertLabel.Text="LAST ALERT: TEST"
    end
end)
DoorsEntityLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(13,160),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="ENTITIES: NONE ON RADAR  •  0 DANGER ALERTS",
    TextColor3=UIAccent,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},DoorsSecRadar)
DoorsAlertLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(13,176),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="LAST ALERT: NONE YET",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},DoorsSecRadar)
table.insert(DoorsMutedLabels,DoorsAlertLabel)
DoorsEngineLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(13,200),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="ENGINE: OFF — FLIP ANY SWITCH, IT FIRES IN ANY GAME",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},DoorsSecRadar)
local doorsRadarNote=Create("TextLabel",{
    Position=UDim2.fromOffset(13,246),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="RUSH / AMBUSH / HALT / VOID / DREAD = RED ALERT. SCREECH / EYES / FIGURE / SEEK = TRACKED.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},DoorsSecRadar)
table.insert(DoorsMutedLabels,doorsRadarNote)

-- AUTO SURVIVAL (y 312, height 290)
DoorsSecSurvive=DoorsSection("AUTO SURVIVAL","Duck in on danger, walk out when clear.",290,312)
DoorsTgl.Hide=DoorsToggle(DoorsSecSurvive,"AUTO HIDE (RUSH + AMBUSH)",46,"AutoHide",function(on)
    if on then
        DoorsSweep(true)
        DoorsNotify("Auto hide on — nearest closet in range, any server")
    else
        DoorsExitHide()
        DoorsNotify("Auto hide off")
    end
end)
DoorsSlider(DoorsSecSurvive,"HIDE RANGE (STUDS)",88,20,150,"HideRange")
DoorsTgl.Screech=DoorsToggle(DoorsSecSurvive,"ANTI-SCREECH (AUTO LOOK)",134,"AntiScreech",function(on)
    DoorsNotify(on and "Anti-screech on — camera snaps onto Screech the frame it spawns" or "Anti-screech off")
end)
DoorsTgl.Eyes=DoorsToggle(DoorsSecSurvive,"EYES AVOID (LOOK AWAY)",172,"EyesAvoid",function(on)
    DoorsNotify(on and "Eyes avoid on — camera pinned at the floor while Eyes is in the room" or "Eyes avoid off")
end)
DoorsHideLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(13,210),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="HIDE STATUS: STANDING BY",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},DoorsSecSurvive)
table.insert(DoorsMutedLabels,DoorsHideLabel)
local doorsHideNote=Create("TextLabel",{
    Position=UDim2.fromOffset(13,254),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="DUCKS INTO THE NEAREST CLOSET / WARDROBE / LOCKER / FREEZER ON DANGER, THEN WALKS YOU BACK OUT.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},DoorsSecSurvive)
table.insert(DoorsMutedLabels,doorsHideNote)

-- LOOT ESP (y 614, height 240)
DoorsSecLoot=DoorsSection("LOOT ESP","Doors, keys, items and gold through walls.",240,614)
DoorsTgl.Door=DoorsToggle(DoorsSecLoot,"DOOR / EXIT ESP (CYAN)",46,"DoorESP",function(on)
    if on then
        DoorsUpdateLoot(true)
        DoorsNotify("Door ESP on — "..tostring(DoorsLootCounts.door).." doors glowing")
    else
        DoorsUpdateLoot(true)
        DoorsNotify("Door ESP off")
    end
end)
DoorsTgl.Item=DoorsToggle(DoorsSecLoot,"ITEM ESP (KEYS + TOOLS)",84,"ItemESP",function(on)
    if on then
        DoorsUpdateLoot(true)
        DoorsNotify("Item ESP on — "..tostring(DoorsLootCounts.item).." items glowing")
    else
        DoorsUpdateLoot(true)
        DoorsNotify("Item ESP off")
    end
end)
DoorsTgl.Gold=DoorsToggle(DoorsSecLoot,"GOLD ESP (GOLD PILES)",122,"GoldESP",function(on)
    if on then
        DoorsUpdateLoot(true)
        DoorsNotify("Gold ESP on — "..tostring(DoorsLootCounts.gold).." piles glowing")
    else
        DoorsUpdateLoot(true)
        DoorsNotify("Gold ESP off")
    end
end)
DoorsLootLabel=Create("TextLabel",{
    Position=UDim2.fromOffset(13,158),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="TRACKED: 0 DOORS  •  0 ITEMS  •  0 GOLD",
    TextColor3=UIAccent,
    TextSize=8,
    Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left
},DoorsSecLoot)
local doorsLootNote=Create("TextLabel",{
    Position=UDim2.fromOffset(13,186),
    Size=UDim2.new(1,-26,0,14),
    BackgroundTransparency=1,
    Text="CYAN DOORS • YELLOW ITEMS + KEYS • GOLD PILES. DEEP SCANS RUN WHILE A SWITCH IS ON.",
    TextColor3=CurrentTheme.Muted,
    TextSize=8,
    Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left
},DoorsSecLoot)
table.insert(DoorsMutedLabels,doorsLootNote)

------------------------------------------------------------
-- CLEANUP + THEME CHAIN
------------------------------------------------------------
function DoorsStopAll()
    DoorsPcall(function()
        for inst,g in pairs(DoorsGlow) do
            pcall(function() g.Hi:Destroy() end)
            pcall(function() g.Tag:Destroy() end)
        end
        for k in pairs(DoorsGlow) do DoorsGlow[k]=nil end
        for k in pairs(DoorsActive) do DoorsActive[k]=nil end
        DoorsClearLoot()
        DoorsExitHide()
        if DoorsFlash and DoorsFlash.Parent then
            DoorsFlash.BackgroundTransparency=1
            DoorsFlash.Visible=false
        end
    end)
end

ScreenGui.Destroying:Connect(function()
    pcall(function() DoorsStopAll() end)
end)

task.spawn(function()
    while ScreenGui.Parent and not unloading do
        task.wait(0.5)
    end
    pcall(function() DoorsStopAll() end)
end)

DoorsBaseTheme=ApplyTheme
ApplyTheme=function(theme)
    DoorsBaseTheme(theme)
    for _,sec in ipairs(DoorsPanels) do
        Tween(sec,{BackgroundColor3=theme.PanelLight},0.2)
    end
    for _,st in ipairs(DoorsStrokes) do
        st.Color=theme.Accent
        st.Transparency=0.65
    end
    for _,l in ipairs(DoorsMutedLabels) do
        l.TextColor3=theme.Muted
    end
    if DoorsEntityLabel and DoorsEntityLabel.Parent then
        DoorsEntityLabel.TextColor3=theme.Accent
    end
    if DoorsLootLabel and DoorsLootLabel.Parent then
        DoorsLootLabel.TextColor3=theme.Accent
    end
    for _,paint in ipairs(DoorsThemeRefresh) do
        paint()
    end
    if DoorsPill and DoorsPill.Parent then
        if DoorsPillState=="scan" then
            DoorsPill.TextColor3=theme.Muted
        else
            DoorsPill.TextColor3=theme.Accent
        end
    end
    if DoorsNote and DoorsNote.Parent then
        DoorsNote.BackgroundColor3=theme.PanelLight
        DoorsNoteStroke.Color=theme.Accent
        DoorsNoteLabel.TextColor3=theme.Text
    end
end
end)
if not doorsOk then warn("[BUBBA DOORS]:",doorsErr) end
end


local KEY_GATE_KEY="FREE123"
local KEY_GATE_DISCORD="https://discord.gg/gEhxqtF6t"

-- 24-HOUR KEY MEMORY, shared across every game you join:
--   1) executor file system (writefile / readfile / isfile) — the
--      key is saved once and stays valid for 24 hours in every
--      game, even after rejoining or restarting the executor.
--   2) getgenv() / _G fallback — for executors without file APIs
--      the memory lasts for the executor session instead.
-- these live as globals on purpose: the main chunk is already at the
-- 200 local limit, and the hub's own boot flags use the same style.

function KeyNormalize(raw)
    local text=tostring(raw or "")
    text=string.gsub(text,"%s+","")
    return string.lower(text)
end

function KeyNow()
    local stamp=nil
    pcall(function() stamp=os.time() end)
    if type(stamp)=="number" then return stamp end
    pcall(function() stamp=tick() end)
    return stamp or 0
end

function KeyFormatRemaining(seconds)
    local total=math.max(0,math.floor(tonumber(seconds) or 0))
    local hours=math.floor(total/3600)
    local minutes=math.floor((total%3600)/60)
    if hours>0 then
        return string.format("%dH %02dM",hours,minutes)
    elseif minutes>0 then
        return string.format("%dM",minutes)
    end
    return string.format("%dS",total)
end

function KeyStoreSave(key)
    -- persists the key for the next 24 hours. returns "file"
    -- (cross-game, survives executor restarts), "genv" (executor
    -- session) or nil if nothing could be persisted.
    local normalized=KeyNormalize(key)
    if normalized=="" then return nil end
    local expires=KeyNow()+(24*60*60)
    local mode=nil

    pcall(function()
        if type(writefile)=="function" and type(readfile)=="function" and type(isfile)=="function" then
            writefile("BubbaUI.key","v1|"..normalized.."|"..expires)
            -- verify the round-trip so a sandboxed no-op writefile
            -- can't pretend the save worked
            if isfile("BubbaUI.key") then
                local readBack=readfile("BubbaUI.key")
                if type(readBack)=="string" and string.find(readBack,normalized,1,true) then
                    mode="file"
                end
            end
        end
    end)

    if not mode then
        pcall(function()
            if getgenv then
                local env=getgenv()
                env.BUBBA_KEY_VERIFIED=true
                env.BUBBA_KEY_UNTIL=expires
                mode="genv"
            end
        end)
    end
    if not mode then
        pcall(function()
            _G.BUBBA_KEY_VERIFIED=true
            _G.BUBBA_KEY_UNTIL=expires
            mode="genv"
        end)
    end
    return mode
end

function KeyStoreRestore()
    -- returns the seconds left on a remembered key, or nil when the
    -- 24 hours ran out, nothing was saved or the key changed
    local now=KeyNow()
    local remaining=nil

    -- 1) executor file system (works across every game)
    pcall(function()
        if type(isfile)=="function" and type(readfile)=="function" and isfile("BubbaUI.key") then
            local content=readfile("BubbaUI.key")
            if type(content)=="string" then
                local version,savedKey,expires=string.match(content,"^(v1)|([^|]+)|(%d+)$")
                if version=="v1" and savedKey==KeyNormalize(KEY_GATE_KEY) then
                    local left=(tonumber(expires) or 0)-now
                    if left>0 then
                        remaining=left
                    elseif type(delfile)=="function" then
                        pcall(function() delfile("BubbaUI.key") end)
                    end
                end
            end
        end
    end)

    -- 2) executor session memory (executors without file APIs)
    if not remaining then
        pcall(function()
            if getgenv then
                local env=getgenv()
                if env.BUBBA_KEY_VERIFIED==true and type(env.BUBBA_KEY_UNTIL)=="number" then
                    local left=env.BUBBA_KEY_UNTIL-now
                    if left>0 then remaining=left end
                end
            end
        end)
    end
    if not remaining then
        pcall(function()
            if _G.BUBBA_KEY_VERIFIED==true and type(_G.BUBBA_KEY_UNTIL)=="number" then
                local left=_G.BUBBA_KEY_UNTIL-now
                if left>0 then remaining=left end
            end
        end)
    end
    return remaining
end

function RememberKeyVerified()
    -- legacy session flag: re-executing in the same executor session
    -- skips the gate instantly
    pcall(function()
        if getgenv then
            getgenv().BUBBA_KEY_VERIFIED=true
        end
    end)
    pcall(function()
        _G.BUBBA_KEY_VERIFIED=true
    end)
    -- 24-hour memory (file first, session fallback)
    return KeyStoreSave(KEY_GATE_KEY)
end

function KeyRememberedThisSession()
    local remembered=false
    pcall(function()
        if getgenv and getgenv().BUBBA_KEY_VERIFIED==true then
            remembered=true
        end
    end)
    if not remembered then
        pcall(function()
            if _G.BUBBA_KEY_VERIFIED==true then
                remembered=true
            end
        end)
    end
    return remembered==true
end

--[[ ================================================================
    SECURE KEY GATE
    A two-phase entrance inspired by the top-tier hub loaders
    (Rayfield / Hanami / nazuro style):
      PHASE 1 - GATE BOOT: rotating radar rings around a keyhole
                core, a decrypting auth terminal, CRT scanlines,
                a slow light sweep and an eased percentage that
                ends on GATE LOCKED - KEY REQUIRED.
      PHASE 2 - KEY CARD: glass card with a live LOCKED chip,
                one-tap invite copy, hover / focus states, a
                shine sweep CTA and a green ACCESS GRANTED burst
                before the hub window reveals.
      WELCOME BACK: while the 24h device memory holds a valid key
                the whole gate is replaced by a short green welcome
                flash and the hub opens straight away — no typing,
                in every game, on every executor with file access.
    Extras: wrong keys cost one of 5 attempt dots and 5 misses
    triggers a 10s countdown lockout before trying again. The key
    stays exactly FREE123 (spaces and case are ignored).
================================================================= ]]
local function ShowKeyGate(onUnlocked)
    KeyGatePending=true

    local theme=CurrentTheme
    local gateAccent=theme.Accent
    local lockedRed=Color3.fromRGB(255,86,104)
    local grantedGreen=Color3.fromRGB(96,235,150)

    local viewSize=Vector2.new(1920,1080)
    pcall(function()
        local camera=workspace.CurrentCamera
        if camera and camera.ViewportSize then
            viewSize=camera.ViewportSize
        end
    end)
    local smallScreen=viewSize.X<720
    local ringScale=math.min(1,viewSize.X/620,viewSize.Y/620)

    local bootActive={true}
    local unlocked=false
    local maxAttempts=5
    local attempts=0
    local lockedOut=false

    local function gateHex(color)
        return string.format("#%02X%02X%02X",
            math.floor(color.R*255+0.5),
            math.floor(color.G*255+0.5),
            math.floor(color.B*255+0.5))
    end

    ----------------------------------------------------------------
    -- GATE ROOT + AMBIENCE
    ----------------------------------------------------------------
    local gate=Create("Frame",{
        Name="KeySystemGate",
        Size=UDim2.fromScale(1,1),
        Position=UDim2.fromScale(0,0),
        BackgroundColor3=Color3.fromRGB(5,5,9),
        BorderSizePixel=0,
        ZIndex=500,
        ClipsDescendants=true
    },ScreenGui)

    local gateGradient=Create("UIGradient",{
        Color=ColorSequence.new({
            ColorSequenceKeypoint.new(0,Color3.fromRGB(5,5,9)),
            ColorSequenceKeypoint.new(0.5,theme.Background),
            ColorSequenceKeypoint.new(1,Color3.fromRGB(8,8,14))
        }),
        Rotation=35
    },gate)

    local glowA=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.fromScale(0.24,0.42),
        Size=UDim2.fromScale(0.55,0.7),
        BackgroundColor3=gateAccent,
        BackgroundTransparency=0.93,
        BorderSizePixel=0,
        ZIndex=501
    },gate)
    Round(glowA,500)
    Create("UIGradient",{
        Transparency=NumberSequence.new({
            NumberSequenceKeypoint.new(0,1),
            NumberSequenceKeypoint.new(0.5,0.2),
            NumberSequenceKeypoint.new(1,1)
        }),
        Rotation=45
    },glowA)

    local glowB=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.fromScale(0.78,0.68),
        Size=UDim2.fromScale(0.5,0.6),
        BackgroundColor3=gateAccent,
        BackgroundTransparency=0.94,
        BorderSizePixel=0,
        ZIndex=501
    },gate)
    Round(glowB,500)
    Create("UIGradient",{
        Transparency=NumberSequence.new({
            NumberSequenceKeypoint.new(0,1),
            NumberSequenceKeypoint.new(0.5,0.15),
            NumberSequenceKeypoint.new(1,1)
        }),
        Rotation=130
    },glowB)

    -- CRT scanlines across the whole gate
    local scanHolder=Create("Frame",{
        Size=UDim2.fromScale(1,1),
        BackgroundTransparency=1,
        BorderSizePixel=0,
        ZIndex=501
    },gate)

    for i=1,24 do
        Create("Frame",{
            Position=UDim2.new(0,0,(i-1)/24,0),
            Size=UDim2.new(1,0,0,1),
            BackgroundColor3=Color3.fromRGB(255,255,255),
            BackgroundTransparency=0.965,
            BorderSizePixel=0,
            ZIndex=501
        },scanHolder)
    end

    -- slow light sweep that travels across the gate
    local sweep=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0),
        Position=UDim2.new(-0.18,0,0,0),
        Size=UDim2.new(0.14,0,1,0),
        BackgroundColor3=gateAccent,
        BackgroundTransparency=0.94,
        BorderSizePixel=0,
        ZIndex=501
    },gate)
    Create("UIGradient",{
        Transparency=NumberSequence.new({
            NumberSequenceKeypoint.new(0,1),
            NumberSequenceKeypoint.new(0.5,0.4),
            NumberSequenceKeypoint.new(1,1)
        }),
        Rotation=90
    },sweep)

    local gateFooter=Create("TextLabel",{
        AnchorPoint=Vector2.new(0.5,1),
        Position=UDim2.new(0.5,0,1,-20),
        Size=UDim2.fromOffset(300,14),
        BackgroundTransparency=1,
        Text="B U B B A   S C R I P T S",
        TextColor3=theme.Muted,
        TextSize=8,
        Font=Enum.Font.GothamMedium,
        ZIndex=502
    },gate)

    ----------------------------------------------------------------
    -- SHARED EXIT: fade the whole gate out, then hand over to hub
    ----------------------------------------------------------------
    local function dissolveGate()
        KeyGatePending=false
        if not gate.Parent then
            if onUnlocked then onUnlocked() end
            return
        end
        Tween(gate,{BackgroundTransparency=1},0.55)
        for _,object in ipairs(gate:GetDescendants()) do
            if object:IsA("Frame") then
                Tween(object,{BackgroundTransparency=1},0.45)
            elseif object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
                Tween(object,{TextTransparency=1,BackgroundTransparency=1},0.45)
            elseif object:IsA("UIStroke") then
                Tween(object,{Transparency=1},0.45)
            end
        end
        task.delay(0.5,function()
            if gate.Parent then
                gate:Destroy()
            end
            if onUnlocked then
                onUnlocked()
            end
        end)
    end

    -- shared ambience loops (they run for the gate AND the welcome
    -- back flash, and end the moment the gate is destroyed)
    task.spawn(function()
        while gate.Parent do
            Tween(glowA,{Position=UDim2.fromScale(0.72,0.32),Size=UDim2.fromScale(0.7,0.85)},5,Enum.EasingStyle.Sine)
            Tween(glowB,{Position=UDim2.fromScale(0.24,0.7),Size=UDim2.fromScale(0.62,0.72)},5,Enum.EasingStyle.Sine)
            task.wait(5)
            if not gate.Parent then break end
            Tween(glowA,{Position=UDim2.fromScale(0.24,0.42),Size=UDim2.fromScale(0.55,0.7)},5,Enum.EasingStyle.Sine)
            Tween(glowB,{Position=UDim2.fromScale(0.78,0.68),Size=UDim2.fromScale(0.5,0.6)},5,Enum.EasingStyle.Sine)
            task.wait(5)
        end
    end)

    task.spawn(function()
        while gate.Parent do
            local rotationTween=Tween(gateGradient,{Rotation=gateGradient.Rotation+90},8,Enum.EasingStyle.Linear)
            if rotationTween then rotationTween.Completed:Wait() end
        end
    end)

    task.spawn(function()
        while gate.Parent do
            sweep.Position=UDim2.new(-0.18,0,0,0)
            local sweepTween=Tween(sweep,{Position=UDim2.new(1.18,0,0,0)},6.5,Enum.EasingStyle.Sine)
            if sweepTween then sweepTween.Completed:Wait() end
            task.wait(1.1)
        end
    end)

    ----------------------------------------------------------------
    -- 24H MEMORY: a valid remembered key swaps the whole gate for
    -- a short green "welcome back" flash that opens the hub directly
    ----------------------------------------------------------------
    local cardScaleValue=math.min(1,viewSize.X/424,viewSize.Y/492)

    local function showWelcomeBack(remaining)
        print("[BUBBA GATE]: key remembered on this device - skipping the gate ("..KeyFormatRemaining(remaining).." left)")

        local finished=false
        local function finish()
            if finished then return end
            finished=true
            dissolveGate()
        end

        local welcome=Create("Frame",{
            Name="WelcomeBackLayer",
            Size=UDim2.fromScale(1,1),
            BackgroundTransparency=1,
            BorderSizePixel=0,
            ZIndex=502
        },gate)

        local panel=Create("Frame",{
            Name="WelcomePanel",
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0.5,14),
            Size=UDim2.fromOffset(322,218),
            BackgroundColor3=theme.Panel,
            BorderSizePixel=0,
            ZIndex=510
        },welcome)
        Round(panel,16)
        local panelScale=Create("UIScale",{Scale=cardScaleValue*0.86},panel)
        local panelStroke=Stroke(panel,grantedGreen,0.3,1.3)

        local panelGlass=Create("Frame",{
            Position=UDim2.fromOffset(1,1),
            Size=UDim2.new(1,-2,1,-2),
            BackgroundColor3=Color3.fromRGB(255,255,255),
            BackgroundTransparency=0.965,
            BorderSizePixel=0,
            ZIndex=511
        },panel)
        Round(panelGlass,15)

        local panelTopGlow=Create("Frame",{
            Position=UDim2.fromOffset(16,1),
            Size=UDim2.new(1,-32,0,2),
            BackgroundColor3=grantedGreen,
            BackgroundTransparency=0.3,
            BorderSizePixel=0,
            ZIndex=511
        },panel)
        Round(panelTopGlow,100)
        Create("UIGradient",{
            Transparency=NumberSequence.new({
                NumberSequenceKeypoint.new(0,1),
                NumberSequenceKeypoint.new(0.5,0.1),
                NumberSequenceKeypoint.new(1,1)
            })
        },panelTopGlow)

        -- green check badge with a drawn tick
        local checkBadge=Create("Frame",{
            Name="WelcomeBadge",
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0,54),
            Size=UDim2.fromOffset(56,56),
            BackgroundColor3=Color3.fromRGB(10,10,16),
            BorderSizePixel=0,
            ZIndex=512
        },panel)
        Round(checkBadge,100)
        Stroke(checkBadge,grantedGreen,0.15,1.8)
        Create("UIGradient",{
            Color=ColorSequence.new({
                ColorSequenceKeypoint.new(0,Color3.fromRGB(24,24,34)),
                ColorSequenceKeypoint.new(1,Color3.fromRGB(8,8,12))
            }),
            Rotation=115
        },checkBadge)
        local badgeScale=Create("UIScale",{Scale=0.2},checkBadge)

        local tickShort=Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0,20,0,32),
            Size=UDim2.fromOffset(3,12),
            BackgroundColor3=grantedGreen,
            BackgroundTransparency=0.05,
            BorderSizePixel=0,
            Rotation=-45,
            ZIndex=513
        },checkBadge)
        Round(tickShort,2)

        local tickLong=Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0,33,0,27),
            Size=UDim2.fromOffset(3,25),
            BackgroundColor3=grantedGreen,
            BackgroundTransparency=0.05,
            BorderSizePixel=0,
            Rotation=45,
            ZIndex=513
        },checkBadge)
        Round(tickLong,2)

        Create("TextLabel",{
            Name="WelcomeTitle",
            AnchorPoint=Vector2.new(0.5,0),
            Position=UDim2.new(0.5,0,0,96),
            Size=UDim2.new(1,-32,0,22),
            BackgroundTransparency=1,
            Text="WELCOME BACK",
            TextColor3=theme.Text,
            TextSize=20,
            Font=Enum.Font.GothamBlack,
            ZIndex=512
        },panel)

        Create("TextLabel",{
            Name="WelcomeSub",
            AnchorPoint=Vector2.new(0.5,0),
            Position=UDim2.new(0.5,0,0,120),
            Size=UDim2.new(1,-36,0,14),
            BackgroundTransparency=1,
            Text="YOUR ACCESS KEY IS REMEMBERED ON THIS DEVICE",
            TextColor3=theme.Muted,
            TextSize=9,
            Font=Enum.Font.GothamBold,
            ZIndex=512
        },panel)

        local timeChip=Create("Frame",{
            Name="WelcomeTimeChip",
            AnchorPoint=Vector2.new(0.5,0),
            Position=UDim2.new(0.5,0,0,146),
            Size=UDim2.fromOffset(158,22),
            BackgroundColor3=grantedGreen,
            BackgroundTransparency=0.88,
            BorderSizePixel=0,
            ZIndex=512
        },panel)
        Round(timeChip,100)
        Stroke(timeChip,grantedGreen,0.35,1)
        local timeDot=Create("Frame",{
            AnchorPoint=Vector2.new(0,0.5),
            Position=UDim2.new(0,10,0.5,0),
            Size=UDim2.fromOffset(6,6),
            BackgroundColor3=grantedGreen,
            BackgroundTransparency=0.1,
            BorderSizePixel=0,
            ZIndex=513
        },timeChip)
        Round(timeDot,100)
        Create("TextLabel",{
            Name="WelcomeTimeText",
            Position=UDim2.new(0,22,0,0),
            Size=UDim2.new(1,-26,1,0),
            BackgroundTransparency=1,
            Text="ACTIVE FOR "..KeyFormatRemaining(remaining),
            TextColor3=grantedGreen,
            TextSize=9,
            Font=Enum.Font.GothamBlack,
            TextXAlignment=Enum.TextXAlignment.Left,
            ZIndex=513
        },timeChip)

        local welcomeBarBack=Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0),
            Position=UDim2.new(0.5,0,0,182),
            Size=UDim2.fromOffset(210,3),
            BackgroundColor3=theme.PanelLight,
            BackgroundTransparency=0.2,
            BorderSizePixel=0,
            ZIndex=512
        },panel)
        Round(welcomeBarBack,100)

        local welcomeBarFill=Create("Frame",{
            Name="WelcomeBarFill",
            Size=UDim2.new(0,0,1,0),
            BackgroundColor3=grantedGreen,
            BorderSizePixel=0,
            ZIndex=513
        },welcomeBarBack)
        Round(welcomeBarFill,100)
        Create("UIGradient",{
            Color=ColorSequence.new({
                ColorSequenceKeypoint.new(0,grantedGreen:Lerp(Color3.new(1,1,1),0.35)),
                ColorSequenceKeypoint.new(1,grantedGreen)
            })
        },welcomeBarFill)

        Create("TextLabel",{
            Name="WelcomeHint",
            AnchorPoint=Vector2.new(0.5,0),
            Position=UDim2.new(0.5,0,0,192),
            Size=UDim2.new(1,-32,0,12),
            BackgroundTransparency=1,
            Text="ENTERING BUBBA SCRIPTS — TAP ANYWHERE TO SKIP",
            TextColor3=theme.Muted,
            TextTransparency=0.35,
            TextSize=8,
            Font=Enum.Font.GothamBold,
            ZIndex=512
        },panel)

        -- entrance: the panel rises in while a green ring bursts out
        Tween(panel,{Position=UDim2.new(0.5,0,0.5,0)},0.5,Enum.EasingStyle.Quart)
        Tween(panelScale,{Scale=cardScaleValue},0.55,Enum.EasingStyle.Back)
        Tween(panelStroke,{Transparency=0.3},0.4)

        local burst=Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0.5,0),
            Size=UDim2.fromOffset(150,150),
            BackgroundTransparency=1,
            BorderSizePixel=0,
            ZIndex=509
        },gate)
        Round(burst,100)
        local burstStroke=Stroke(burst,grantedGreen,0.15,2.5)
        Tween(burst,{Size=UDim2.fromOffset(520,520)},0.55,Enum.EasingStyle.Quart)
        Tween(burstStroke,{Transparency=1},0.55)
        task.delay(0.6,function()
            if burst.Parent then burst:Destroy() end
        end)

        -- tap anywhere to skip straight into the hub
        gate.InputBegan:Connect(function() finish() end)
        welcome.InputBegan:Connect(function() finish() end)
        panel.InputBegan:Connect(function() finish() end)

        task.spawn(function()
            task.delay(0.1,function()
                if badgeScale and badgeScale.Parent then
                    Tween(badgeScale,{Scale=1},0.5,Enum.EasingStyle.Back)
                end
            end)
            for step=1,26 do
                if not gate.Parent or finished then return end
                welcomeBarFill.Size=UDim2.new(step/26,0,1,0)
                task.wait(0.04)
            end
            if not gate.Parent then return end
            task.wait(0.1)
            finish()
        end)
    end

    ----------------------------------------------------------------
    -- MASTER ENTRY: a remembered key skips the gate with a short
    -- welcome flash; otherwise boot the full gate experience
    ----------------------------------------------------------------
    local rememberedRemaining=KeyStoreRestore()
    if rememberedRemaining then
        showWelcomeBack(rememberedRemaining)
        return
    end

    ----------------------------------------------------------------
    -- PHASE 1 - GATE BOOT LAYER
    ----------------------------------------------------------------
    local bootLayer=Create("Frame",{
        Name="GateBootLayer",
        Size=UDim2.fromScale(1,1),
        BackgroundTransparency=1,
        BorderSizePixel=0,
        ZIndex=502
    },gate)

    -- auth terminal (PC only - mobile keeps the center stage clean)
    local gateConsole=nil
    local consoleStroke=nil
    if not smallScreen then
        gateConsole=Create("Frame",{
            Name="GateConsole",
            Position=UDim2.new(0.025,0,0.05,0),
            Size=UDim2.new(0.42,0,0,154),
            BackgroundColor3=Color3.fromRGB(6,6,12),
            BackgroundTransparency=1,
            BorderSizePixel=0,
            ZIndex=505
        },bootLayer)
        Round(gateConsole,8)
        consoleStroke=Stroke(gateConsole,gateAccent,1,1)
        Create("UIPadding",{
            PaddingLeft=UDim.new(0,10),
            PaddingRight=UDim.new(0,10),
            PaddingTop=UDim.new(0,9)
        },gateConsole)
        Create("UIListLayout",{
            Padding=UDim.new(0,3),
            SortOrder=Enum.SortOrder.LayoutOrder
        },gateConsole)
        Create("TextLabel",{
            Size=UDim2.new(1,-20,0,12),
            BackgroundTransparency=1,
            Text="GATE AUTH // SECURE CHANNEL",
            TextColor3=gateAccent,
            TextSize=8,
            Font=Enum.Font.GothamBold,
            TextXAlignment=Enum.TextXAlignment.Left,
            ZIndex=506,
            LayoutOrder=1
        },gateConsole)
    end

    local consoleCount=0

    local function gateScramble(label,finalText,richSuffix)
        task.spawn(function()
            if not label or not label.Parent then return end
            local garbage="ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789#%*+-=<>"
            local length=#finalText
            for step=1,4 do
                if not label.Parent or not gate.Parent then return end
                local scrambled=""
                for i=1,length do
                    local character=finalText:sub(i,i)
                    if character==" " then
                        scrambled=scrambled.." "
                    else
                        local index=math.random(1,#garbage)
                        scrambled=scrambled..garbage:sub(index,index)
                    end
                end
                label.Text=scrambled
                label.TextTransparency=0.35
                task.wait(0.03)
            end
            if not label.Parent or not gate.Parent then return end
            label.Text=finalText..(richSuffix or "")
            label.TextTransparency=0
        end)
    end

    local function addConsoleLine(plainText,okSuffix,okColor)
        if not gateConsole or not gateConsole.Parent then return end
        consoleCount=consoleCount+1
        local richSuffix=nil
        if okSuffix then
            richSuffix=" <font color=\""..gateHex(okColor or gateAccent).."\">"..okSuffix.."</font>"
        end
        local label=Create("TextLabel",{
            Size=UDim2.new(1,-20,0,13),
            BackgroundTransparency=1,
            Text="",
            TextColor3=theme.Muted,
            TextSize=10,
            Font=Enum.Font.Code,
            TextXAlignment=Enum.TextXAlignment.Left,
            RichText=true,
            TextTransparency=1,
            ZIndex=506,
            LayoutOrder=consoleCount+1
        },gateConsole)
        gateScramble(label,plainText,richSuffix)
    end

    -- the keyhole core with dual rotating radar rings
    local lockHolder=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(0.5,0,0.38,0),
        Size=UDim2.fromOffset(0,0),
        BackgroundTransparency=1,
        BorderSizePixel=0,
        ZIndex=503
    },bootLayer)

    local ringA=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.fromOffset(0,0),
        Size=UDim2.fromOffset(0,0),
        BackgroundTransparency=1,
        BorderSizePixel=0,
        ZIndex=503
    },lockHolder)

    for i=1,26 do
        local angle=math.rad((i/26)*360)
        local radius=80*ringScale
        Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.fromOffset(math.cos(angle)*radius,math.sin(angle)*radius),
            Size=UDim2.fromOffset(2,10),
            BackgroundColor3=gateAccent,
            BackgroundTransparency=(i%3==0) and 0.2 or 0.68,
            BorderSizePixel=0,
            Rotation=90-math.deg(angle),
            ZIndex=503
        },ringA)
    end

    local ringB=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.fromOffset(0,0),
        Size=UDim2.fromOffset(0,0),
        BackgroundTransparency=1,
        BorderSizePixel=0,
        ZIndex=503
    },lockHolder)

    for i=1,16 do
        local angle=math.rad((i/16)*360)
        local radius=62*ringScale
        Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.fromOffset(math.cos(angle)*radius,math.sin(angle)*radius),
            Size=UDim2.fromOffset(2,6),
            BackgroundColor3=gateAccent,
            BackgroundTransparency=(i%4==0) and 0.35 or 0.75,
            BorderSizePixel=0,
            Rotation=101-math.deg(angle),
            ZIndex=503
        },ringB)
    end

    local badge=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.fromOffset(0,0),
        Size=UDim2.fromOffset(66,66),
        BackgroundColor3=Color3.fromRGB(10,10,16),
        BorderSizePixel=0,
        ZIndex=504
    },lockHolder)
    Round(badge,18)
    local badgeStroke=Stroke(badge,gateAccent,0.25,1.8)
    Create("UIGradient",{
        Color=ColorSequence.new({
            ColorSequenceKeypoint.new(0,Color3.fromRGB(24,24,34)),
            ColorSequenceKeypoint.new(1,Color3.fromRGB(8,8,12))
        }),
        Rotation=115
    },badge)

    local keyhole=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.fromOffset(0,0),
        Size=UDim2.fromOffset(0,0),
        BackgroundTransparency=1,
        BorderSizePixel=0,
        ZIndex=505
    },badge)

    local keyDot=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.fromOffset(0,-5),
        Size=UDim2.fromOffset(15,15),
        BackgroundColor3=theme.Text,
        BackgroundTransparency=0.05,
        BorderSizePixel=0,
        ZIndex=505
    },keyhole)
    Round(keyDot,100)

    local keyStem=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0),
        Position=UDim2.fromOffset(0,5),
        Size=UDim2.fromOffset(5,15),
        BackgroundColor3=theme.Text,
        BackgroundTransparency=0.05,
        BorderSizePixel=0,
        ZIndex=505
    },keyhole)
    Round(keyStem,3)

    -- wordmark + scramble status + eased percentage + thin bar
    local gateWordmark=Create("TextLabel",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(0.5,0,0.38,96),
        Size=UDim2.fromOffset(240,16),
        BackgroundTransparency=1,
        Text="B U B B A   S C R I P T S",
        TextColor3=theme.Muted,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        TextTransparency=1,
        ZIndex=503
    },bootLayer)

    local gateStatus=Create("TextLabel",{
        Name="GateStatus",
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(0.5,0,0.38,126),
        Size=UDim2.new(0.8,0,0,16),
        BackgroundTransparency=1,
        Text="ESTABLISHING SECURE CHANNEL",
        TextColor3=theme.Muted,
        TextSize=9,
        Font=Enum.Font.GothamSemibold,
        TextTransparency=1,
        ZIndex=503
    },bootLayer)

    local gatePercent=Create("TextLabel",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(0.5,0,0.38,158),
        Size=UDim2.fromOffset(160,32),
        BackgroundTransparency=1,
        Text="0%",
        TextColor3=theme.Text,
        TextSize=25,
        Font=Enum.Font.GothamBlack,
        TextTransparency=1,
        ZIndex=503
    },bootLayer)

    local percentBack=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(0.5,0,0.38,196),
        Size=UDim2.fromOffset(210,3),
        BackgroundColor3=theme.PanelLight,
        BackgroundTransparency=0.2,
        BorderSizePixel=0,
        ZIndex=503
    },bootLayer)
    Round(percentBack,100)

    local percentFill=Create("Frame",{
        Size=UDim2.new(0,0,1,0),
        BackgroundColor3=gateAccent,
        BorderSizePixel=0,
        ClipsDescendants=true,
        ZIndex=504
    },percentBack)
    Round(percentFill,100)
    Create("UIGradient",{
        Color=ColorSequence.new({
            ColorSequenceKeypoint.new(0,gateAccent:Lerp(Color3.new(1,1,1),0.35)),
            ColorSequenceKeypoint.new(1,gateAccent)
        })
    },percentFill)

    ----------------------------------------------------------------
    -- PHASE 2 - KEY CARD (hidden until the boot layer dissolves)
    ----------------------------------------------------------------
    local card=Create("Frame",{
        Name="KeyCard",
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(0.5,0,0.5,0),
        Size=UDim2.fromOffset(400,424),
        BackgroundColor3=theme.Panel,
        BorderSizePixel=0,
        ZIndex=510,
        Visible=false
    },gate)
    Round(card,16)
    local cardScale=Create("UIScale",{Scale=cardScaleValue},card)
    local cardStroke=Stroke(card,gateAccent,0.4,1.3)

    local cardGlass=Create("Frame",{
        Position=UDim2.fromOffset(1,1),
        Size=UDim2.new(1,-2,1,-2),
        BackgroundColor3=Color3.fromRGB(255,255,255),
        BackgroundTransparency=0.965,
        BorderSizePixel=0,
        ZIndex=511
    },card)
    Round(cardGlass,15)

    local cardTopGlow=Create("Frame",{
        Position=UDim2.fromOffset(18,1),
        Size=UDim2.new(1,-36,0,2),
        BackgroundColor3=gateAccent,
        BackgroundTransparency=0.3,
        BorderSizePixel=0,
        ZIndex=511
    },card)
    Round(cardTopGlow,100)
    Create("UIGradient",{
        Transparency=NumberSequence.new({
            NumberSequenceKeypoint.new(0,1),
            NumberSequenceKeypoint.new(0.5,0.1),
            NumberSequenceKeypoint.new(1,1)
        })
    },cardTopGlow)

    -- brand block, top-left
    local brand=Create("Frame",{
        Name="KeyBrand",
        Position=UDim2.fromOffset(20,18),
        Size=UDim2.fromOffset(44,44),
        BackgroundColor3=Color3.fromRGB(0,0,0),
        BackgroundTransparency=0.15,
        BorderSizePixel=0,
        ClipsDescendants=true,
        ZIndex=511
    },card)
    Round(brand,12)
    Stroke(brand,gateAccent,0.2,1.6)
    Create("TextLabel",{
        Size=UDim2.fromScale(1,1),
        BackgroundTransparency=1,
        Text="B",
        TextColor3=theme.Text,
        TextSize=25,
        Font=Enum.Font.GothamBlack,
        ZIndex=512
    },brand)

    Create("TextLabel",{
        Position=UDim2.fromOffset(74,24),
        Size=UDim2.fromOffset(200,14),
        BackgroundTransparency=1,
        Text="BUBBA SCRIPTS",
        TextColor3=theme.Text,
        TextSize=12,
        Font=Enum.Font.GothamBlack,
        TextXAlignment=Enum.TextXAlignment.Left,
        ZIndex=511
    },card)

    Create("TextLabel",{
        Position=UDim2.fromOffset(74,42),
        Size=UDim2.fromOffset(200,12),
        BackgroundTransparency=1,
        Text="S E C U R E   K E Y   G A T E",
        TextColor3=gateAccent,
        TextSize=8,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left,
        ZIndex=511
    },card)

    -- live LOCKED chip, top-right
    local chip=Create("Frame",{
        Name="KeyChip",
        AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-20,0,20),
        Size=UDim2.fromOffset(80,24),
        BackgroundColor3=lockedRed,
        BackgroundTransparency=0.88,
        BorderSizePixel=0,
        ZIndex=511
    },card)
    Round(chip,100)
    local chipStroke=Stroke(chip,lockedRed,0.4,1)
    local chipDot=Create("Frame",{
        AnchorPoint=Vector2.new(0,0.5),
        Position=UDim2.new(0,10,0.5,0),
        Size=UDim2.fromOffset(6,6),
        BackgroundColor3=lockedRed,
        BackgroundTransparency=0.1,
        BorderSizePixel=0,
        ZIndex=512
    },chip)
    Round(chipDot,100)
    local chipText=Create("TextLabel",{
        Name="KeyChipText",
        Position=UDim2.new(0,22,0,0),
        Size=UDim2.new(1,-26,1,0),
        BackgroundTransparency=1,
        Text="LOCKED",
        TextColor3=lockedRed,
        TextSize=8,
        Font=Enum.Font.GothamBlack,
        TextXAlignment=Enum.TextXAlignment.Left,
        ZIndex=512
    },chip)

    -- title block
    Create("TextLabel",{
        AnchorPoint=Vector2.new(0.5,0),
        Position=UDim2.new(0.5,0,0,80),
        Size=UDim2.fromOffset(300,24),
        BackgroundTransparency=1,
        Text="ENTER ACCESS KEY",
        TextColor3=theme.Text,
        TextSize=20,
        Font=Enum.Font.GothamBlack,
        ZIndex=511
    },card)

    local titleBar=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0),
        Position=UDim2.new(0.5,0,0,108),
        Size=UDim2.fromOffset(64,2),
        BackgroundColor3=gateAccent,
        BackgroundTransparency=0.2,
        BorderSizePixel=0,
        ZIndex=511
    },card)
    Round(titleBar,100)

    Create("TextLabel",{
        AnchorPoint=Vector2.new(0.5,0),
        Position=UDim2.new(0.5,0,0,118),
        Size=UDim2.new(1,-56,0,24),
        BackgroundTransparency=1,
        Text="Grab the key from our Discord server and paste it below — after one unlock it is remembered on this device for 24 hours.",
        TextColor3=theme.Muted,
        TextSize=9,
        Font=Enum.Font.Gotham,
        TextWrapped=true,
        ZIndex=511
    },card)

    -- discord panel with one-tap invite copy
    local discordPanel=Create("Frame",{
        Name="KeyDiscordPanel",
        Position=UDim2.fromOffset(20,150),
        Size=UDim2.new(1,-40,0,104),
        BackgroundColor3=theme.PanelLight,
        BackgroundTransparency=0.25,
        BorderSizePixel=0,
        ZIndex=511
    },card)
    Round(discordPanel,12)
    Stroke(discordPanel,gateAccent,0.6,1)

    Create("TextLabel",{
        Position=UDim2.fromOffset(16,12),
        Size=UDim2.new(1,-104,0,10),
        BackgroundTransparency=1,
        Text="GET THE KEY ON DISCORD",
        TextColor3=gateAccent,
        TextSize=8,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left,
        ZIndex=512
    },discordPanel)

    local inviteText=Create("TextLabel",{
        Position=UDim2.fromOffset(16,32),
        Size=UDim2.new(1,-32,0,20),
        BackgroundTransparency=1,
        Text=KEY_GATE_DISCORD,
        TextColor3=theme.Text,
        TextSize=14,
        Font=Enum.Font.GothamBlack,
        TextXAlignment=Enum.TextXAlignment.Left,
        ZIndex=512
    },discordPanel)

    local inviteDivider=Create("Frame",{
        Position=UDim2.fromOffset(16,60),
        Size=UDim2.new(1,-32,0,1),
        BackgroundColor3=theme.Muted,
        BackgroundTransparency=0.78,
        BorderSizePixel=0,
        ZIndex=512
    },discordPanel)
    Round(inviteDivider,100)

    Create("TextLabel",{
        Position=UDim2.fromOffset(16,68),
        Size=UDim2.new(1,-32,0,26),
        BackgroundTransparency=1,
        Text="Join with the invite above, open the key channel and grab today's key, then paste it below.",
        TextColor3=theme.Muted,
        TextSize=8,
        Font=Enum.Font.Gotham,
        TextWrapped=true,
        TextXAlignment=Enum.TextXAlignment.Left,
        ZIndex=512
    },discordPanel)

    local copyBtn=Create("TextButton",{
        Name="KeyCopyBtn",
        AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-12,0,10),
        Size=UDim2.fromOffset(76,22),
        BackgroundColor3=ButtonColor(),
        BorderSizePixel=0,
        AutoButtonColor=false,
        Text="COPY INVITE",
        TextColor3=theme.Text,
        TextSize=8,
        Font=Enum.Font.GothamBlack,
        ZIndex=512
    },discordPanel)
    Round(copyBtn,7)
    local copyBtnStroke=Stroke(copyBtn,gateAccent,0.35,1)

    -- key input row with a drawn key glyph
    local inputRow=Create("Frame",{
        Name="KeyInputRow",
        Position=UDim2.fromOffset(20,266),
        Size=UDim2.new(1,-40,0,44),
        BackgroundColor3=theme.PanelLight,
        BackgroundTransparency=0.1,
        BorderSizePixel=0,
        ClipsDescendants=true,
        ZIndex=511
    },card)
    Round(inputRow,10)
    local inputStroke=Stroke(inputRow,gateAccent,0.45,1.3)

    local keyGlyph=Create("Frame",{
        AnchorPoint=Vector2.new(0,0.5),
        Position=UDim2.new(0,14,0.5,0),
        Size=UDim2.fromOffset(22,12),
        BackgroundTransparency=1,
        BorderSizePixel=0,
        ZIndex=512
    },inputRow)

    local glyphBow=Create("Frame",{
        AnchorPoint=Vector2.new(0,0.5),
        Position=UDim2.new(0,0,0.5,0),
        Size=UDim2.fromOffset(9,9),
        BackgroundColor3=gateAccent,
        BackgroundTransparency=0.25,
        BorderSizePixel=0,
        ZIndex=512
    },keyGlyph)
    Round(glyphBow,100)

    local glyphShaft=Create("Frame",{
        AnchorPoint=Vector2.new(0,0.5),
        Position=UDim2.new(0,10,0.5,0),
        Size=UDim2.fromOffset(11,3),
        BackgroundColor3=gateAccent,
        BackgroundTransparency=0.25,
        BorderSizePixel=0,
        ZIndex=512
    },keyGlyph)
    Round(glyphShaft,2)

    local glyphTooth=Create("Frame",{
        Position=UDim2.new(0,17,0,7),
        Size=UDim2.fromOffset(3,4),
        BackgroundColor3=gateAccent,
        BackgroundTransparency=0.25,
        BorderSizePixel=0,
        ZIndex=512
    },keyGlyph)
    Round(glyphTooth,1)

    local keyInput=Create("TextBox",{
        Name="KeyInput",
        AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-14,0,0),
        Size=UDim2.new(1,-58,1,0),
        BackgroundTransparency=1,
        Text="",
        PlaceholderText="PASTE YOUR KEY HERE",
        PlaceholderColor3=theme.Muted,
        TextColor3=theme.Text,
        TextSize=13,
        Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Center,
        ClearTextOnFocus=false,
        ClipsDescendants=true,
        ZIndex=512
    },inputRow)

    -- gradient CTA with a shine sweep
    local unlockBtn=Create("TextButton",{
        Name="KeyUnlockBtn",
        Position=UDim2.fromOffset(20,324),
        Size=UDim2.new(1,-40,0,44),
        BackgroundColor3=gateAccent,
        BorderSizePixel=0,
        AutoButtonColor=false,
        Text="UNLOCK",
        TextColor3=Color3.fromRGB(10,10,14),
        TextSize=13,
        Font=Enum.Font.GothamBlack,
        ClipsDescendants=true,
        ZIndex=511
    },card)
    Round(unlockBtn,10)
    Create("UIGradient",{
        Color=ColorSequence.new({
            ColorSequenceKeypoint.new(0,gateAccent:Lerp(Color3.new(1,1,1),0.22)),
            ColorSequenceKeypoint.new(1,gateAccent)
        }),
        Rotation=90
    },unlockBtn)
    Stroke(unlockBtn,Color3.new(1,1,1),0.65,1.2)

    local unlockShine=Create("Frame",{
        Position=UDim2.new(-0.35,0,0,0),
        Size=UDim2.new(0.35,0,1,0),
        BackgroundColor3=Color3.fromRGB(255,255,255),
        BackgroundTransparency=0.75,
        BorderSizePixel=0,
        ZIndex=512
    },unlockBtn)
    Create("UIGradient",{
        Transparency=NumberSequence.new({
            NumberSequenceKeypoint.new(0,1),
            NumberSequenceKeypoint.new(0.5,0.2),
            NumberSequenceKeypoint.new(1,1)
        })
    },unlockShine)

    local errorLabel=Create("TextLabel",{
        Name="KeyError",
        AnchorPoint=Vector2.new(0.5,0),
        Position=UDim2.new(0.5,0,0,374),
        Size=UDim2.new(1,-40,0,14),
        BackgroundTransparency=1,
        Text="",
        TextColor3=lockedRed,
        TextSize=9,
        Font=Enum.Font.GothamBold,
        ZIndex=511
    },card)

    -- attempt dots: one per try, spent dots dim to red
    local attemptsHolder=Create("Frame",{
        Name="KeyAttempts",
        AnchorPoint=Vector2.new(0.5,0),
        Position=UDim2.new(0.5,0,0,392),
        Size=UDim2.fromOffset(70,6),
        BackgroundTransparency=1,
        BorderSizePixel=0,
        ZIndex=511
    },card)
    Create("UIListLayout",{
        FillDirection=Enum.FillDirection.Horizontal,
        HorizontalAlignment=Enum.HorizontalAlignment.Center,
        VerticalAlignment=Enum.VerticalAlignment.Center,
        Padding=UDim.new(0,5),
        SortOrder=Enum.SortOrder.LayoutOrder
    },attemptsHolder)

    local attemptDots={}
    for i=1,maxAttempts do
        local dot=Create("Frame",{
            Size=UDim2.fromOffset(6,6),
            BackgroundColor3=gateAccent,
            BackgroundTransparency=0.25,
            BorderSizePixel=0,
            ZIndex=512,
            LayoutOrder=i
        },attemptsHolder)
        Round(dot,100)
        table.insert(attemptDots,dot)
    end

    local function updateAttemptDots()
        for index=1,maxAttempts do
            local dot=attemptDots[index]
            if dot and dot.Parent then
                if index<=attempts then
                    dot.BackgroundColor3=lockedRed
                    dot.BackgroundTransparency=0.62
                else
                    dot.BackgroundColor3=gateAccent
                    dot.BackgroundTransparency=0.25
                end
            end
        end
    end

    Create("TextLabel",{
        AnchorPoint=Vector2.new(0.5,1),
        Position=UDim2.new(0.5,0,1,-12),
        Size=UDim2.fromOffset(300,10),
        BackgroundTransparency=1,
        Text="P R O T E C T E D   B Y   B U B B A   G A T E",
        TextColor3=theme.Muted,
        TextTransparency=0.55,
        TextSize=7,
        Font=Enum.Font.GothamMedium,
        ZIndex=511
    },card)

    ----------------------------------------------------------------
    -- CARD ENTRANCE
    ----------------------------------------------------------------
    local function presentCard()
        if not gate.Parent then return end
        card.Visible=true
        card.Position=UDim2.new(0.5,0,0.5,92)
        cardScale.Scale=cardScaleValue*0.9
        Tween(card,{Position=UDim2.new(0.5,0,0.5,0)},0.55,Enum.EasingStyle.Quart)
        Tween(cardScale,{Scale=cardScaleValue},0.6,Enum.EasingStyle.Back)

        local landRing=Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0.5,0),
            Size=UDim2.fromOffset(140,140),
            BackgroundTransparency=1,
            BorderSizePixel=0,
            ZIndex=509
        },gate)
        Round(landRing,100)
        local landStroke=Stroke(landRing,gateAccent,0.2,2.5)
        Tween(landRing,{Size=UDim2.fromOffset(540,540)},0.55,Enum.EasingStyle.Quart)
        Tween(landStroke,{Transparency=1},0.55)
        task.delay(0.6,function()
            if landRing.Parent then landRing:Destroy() end
        end)
    end

    ----------------------------------------------------------------
    -- KEY LOGIC
    ----------------------------------------------------------------
    local correctKey=KeyNormalize(KEY_GATE_KEY)

    local function startLockout()
        lockedOut=true
        keyInput.Text=""
        pcall(function() keyInput.TextEditable=false end)
        unlockBtn.Active=false
        Tween(unlockBtn,{BackgroundColor3=gateAccent:Lerp(Color3.new(0,0,0),0.45)},0.3)
        errorLabel.TextColor3=lockedRed
        errorLabel.Text="TOO MANY ATTEMPTS — COOLDOWN"
        task.spawn(function()
            for remaining=10,1,-1 do
                if not gate.Parent or unlocked then return end
                unlockBtn.Text="WAIT "..remaining.."s"
                task.wait(1)
            end
            if not gate.Parent or unlocked then return end
            lockedOut=false
            attempts=0
            updateAttemptDots()
            unlockBtn.Active=true
            unlockBtn.Text="UNLOCK"
            Tween(unlockBtn,{BackgroundColor3=gateAccent},0.3)
            pcall(function() keyInput.TextEditable=true end)
            errorLabel.TextColor3=gateAccent
            errorLabel.Text="COOLDOWN OVER — GET THE KEY FROM THE DISCORD"
            task.delay(2.4,function()
                if errorLabel.Parent and not unlocked and not lockedOut then
                    errorLabel.Text=""
                end
            end)
        end)
    end

    local function tryUnlock()
        if unlocked or lockedOut or not gate.Parent then return end
        if correctKey~="" and KeyNormalize(keyInput.Text)==correctKey then
            unlocked=true
            KeyGatePending=false
            local saveMode=RememberKeyVerified()
            pcall(function() keyInput.TextEditable=false end)

            inputStroke.Color=grantedGreen
            inputStroke.Transparency=0.1
            Tween(unlockBtn,{BackgroundColor3=grantedGreen},0.25)
            unlockBtn.Text="UNLOCKED"
            chipStroke.Color=grantedGreen
            chip.BackgroundColor3=grantedGreen
            chipDot.BackgroundColor3=grantedGreen
            chipText.Text="UNLOCKED"
            chipText.TextColor3=grantedGreen
            errorLabel.TextColor3=grantedGreen
            if saveMode=="file" then
                errorLabel.Text="ACCESS GRANTED — KEY SAVED FOR 24 HOURS"
            elseif saveMode then
                errorLabel.Text="ACCESS GRANTED — KEY REMEMBERED THIS SESSION"
            else
                errorLabel.Text="ACCESS GRANTED — WELCOME TO BUBBA"
            end

            for _,dot in ipairs(attemptDots) do
                if dot.Parent then
                    dot.BackgroundColor3=grantedGreen
                    dot.BackgroundTransparency=0.15
                end
            end

            task.spawn(function()
                for i=1,2 do
                    if i==2 then task.wait(0.18) end
                    if not gate.Parent then return end
                    local burst=Create("Frame",{
                        AnchorPoint=Vector2.new(0.5,0.5),
                        Position=UDim2.new(0.5,0,0.5,0),
                        Size=UDim2.fromOffset(150,150),
                        BackgroundTransparency=1,
                        BorderSizePixel=0,
                        ZIndex=509
                    },gate)
                    Round(burst,100)
                    local burstStroke=Stroke(burst,grantedGreen,0.15,2.5)
                    Tween(burst,{Size=UDim2.fromOffset(560,560)},0.55,Enum.EasingStyle.Quart)
                    Tween(burstStroke,{Transparency=1},0.55)
                    task.delay(0.6,function()
                        if burst.Parent then burst:Destroy() end
                    end)
                end
            end)

            task.delay(0.85,function()
                dissolveGate()
            end)
        else
            keyInput.Text=""
            attempts=attempts+1
            updateAttemptDots()

            errorLabel.TextColor3=lockedRed
            inputStroke.Color=lockedRed
            inputStroke.Transparency=0.1

            task.spawn(function()
                card.Position=UDim2.new(0.5,0,0.5,0)
                Tween(card,{Position=UDim2.new(0.5,-13,0.5,0)},0.07,Enum.EasingStyle.Quart)
                task.wait(0.08)
                if not card.Parent then return end
                Tween(card,{Position=UDim2.new(0.5,13,0.5,0)},0.07,Enum.EasingStyle.Quart)
                task.wait(0.08)
                if not card.Parent then return end
                Tween(card,{Position=UDim2.new(0.5,0,0.5,0)},0.09,Enum.EasingStyle.Quart)
            end)

            local remaining=maxAttempts-attempts
            if remaining>0 then
                errorLabel.Text="INVALID KEY — "..remaining.." ATTEMPT"..(remaining==1 and "" or "S").." LEFT"
            else
                startLockout()
            end

            task.delay(1.5,function()
                if inputStroke.Parent and not unlocked and not lockedOut then
                    inputStroke.Color=gateAccent
                    inputStroke.Transparency=0.45
                end
                if errorLabel.Parent and not unlocked and not lockedOut then
                    errorLabel.Text=""
                end
            end)
        end
    end

    local function copyInvite()
        local copied=false
        pcall(function()
            if setclipboard then
                setclipboard(KEY_GATE_DISCORD)
                copied=true
            end
        end)
        if copied then
            copyBtnStroke.Color=grantedGreen
            copyBtnStroke.Transparency=0.15
            copyBtn.Text="COPIED!"
            inviteText.TextColor3=grantedGreen
        else
            copyBtnStroke.Color=lockedRed
            copyBtnStroke.Transparency=0.15
            copyBtn.Text="COPY IT"
            inviteText.TextColor3=lockedRed
        end
        task.delay(2.2,function()
            if not copyBtn.Parent or unlocked then return end
            copyBtnStroke.Color=gateAccent
            copyBtnStroke.Transparency=0.35
            copyBtn.Text="COPY INVITE"
            inviteText.TextColor3=theme.Text
        end)
    end

    copyBtn.Activated:Connect(copyInvite)
    unlockBtn.Activated:Connect(tryUnlock)

    keyInput.Focused:Connect(function()
        if unlocked or lockedOut then return end
        inputStroke.Transparency=0.15
    end)

    keyInput.FocusLost:Connect(function(enterPressed)
        if unlocked or lockedOut then return end
        inputStroke.Transparency=0.45
        if enterPressed then
            tryUnlock()
        end
    end)

    copyBtn.MouseEnter:Connect(function()
        if not unlocked then Tween(copyBtn,{BackgroundColor3=ButtonHoverColor()},0.15) end
    end)
    copyBtn.MouseLeave:Connect(function()
        if not unlocked then Tween(copyBtn,{BackgroundColor3=ButtonColor()},0.15) end
    end)
    unlockBtn.MouseEnter:Connect(function()
        if not unlocked and not lockedOut then Tween(unlockBtn,{BackgroundColor3=gateAccent:Lerp(Color3.new(1,1,1),0.2)},0.15) end
    end)
    unlockBtn.MouseLeave:Connect(function()
        if not unlocked and not lockedOut then Tween(unlockBtn,{BackgroundColor3=gateAccent},0.15) end
    end)

    ----------------------------------------------------------------
    -- GATE-ONLY AMBIENT LOOPS (the ambience shared with the welcome
    -- flash lives above, next to the shared exit)
    ----------------------------------------------------------------
    task.spawn(function()
        while gate.Parent and bootActive[1] do
            local rotationTween=Tween(ringA,{Rotation=ringA.Rotation+360},10,Enum.EasingStyle.Linear)
            if rotationTween then rotationTween.Completed:Wait() end
        end
    end)

    task.spawn(function()
        while gate.Parent and bootActive[1] do
            local rotationTween=Tween(ringB,{Rotation=ringB.Rotation-360},8,Enum.EasingStyle.Linear)
            if rotationTween then rotationTween.Completed:Wait() end
        end
    end)

    task.spawn(function()
        while gate.Parent and bootActive[1] do
            local pulse=Create("Frame",{
                AnchorPoint=Vector2.new(0.5,0.5),
                Position=UDim2.fromOffset(0,0),
                Size=UDim2.fromOffset(72*ringScale,72*ringScale),
                BackgroundTransparency=1,
                BorderSizePixel=0,
                ZIndex=503
            },lockHolder)
            Round(pulse,100)
            local pulseStroke=Stroke(pulse,gateAccent,0.35,1.6)
            Tween(pulse,{Size=UDim2.fromOffset(200*ringScale,200*ringScale)},1.4,Enum.EasingStyle.Sine)
            Tween(pulseStroke,{Transparency=1},1.4)
            task.delay(1.5,function()
                if pulse.Parent then pulse:Destroy() end
            end)
            task.wait(0.75)
        end
    end)

    task.spawn(function()
        while gate.Parent and KeyGatePending and not unlocked do
            Tween(chipDot,{BackgroundTransparency=0.1},0.5)
            task.wait(0.55)
            if not gate.Parent or unlocked then break end
            Tween(chipDot,{BackgroundTransparency=0.7},0.5)
            task.wait(0.55)
        end
    end)

    task.spawn(function()
        while gate.Parent and KeyGatePending and not unlocked do
            if lockedOut then
                task.wait(0.3)
            else
                unlockShine.Position=UDim2.new(-0.35,0,0,0)
                local shineTween=Tween(unlockShine,{Position=UDim2.new(1,0,0,0)},1.1,Enum.EasingStyle.Quad)
                if shineTween then shineTween.Completed:Wait() end
                task.wait(1.3)
            end
        end
    end)

    ----------------------------------------------------------------
    -- MASTER SEQUENCE: boot, locked beat, dissolve, card
    ----------------------------------------------------------------
    task.spawn(function()
        if not gate.Parent then return end
        task.wait(0.3)

        if not gate.Parent then return end

        if gateConsole and gateConsole.Parent then
            Tween(gateConsole,{BackgroundTransparency=0.25},0.3)
            Tween(consoleStroke,{Transparency=0.72},0.3)
        end

        Tween(gateWordmark,{TextTransparency=0},0.4)
        Tween(gateStatus,{TextTransparency=0},0.35)
        Tween(gatePercent,{TextTransparency=0},0.35)

        local displayed=0
        local target=0

        task.spawn(function()
            while gate.Parent and bootActive[1] do
                displayed=displayed+(target-displayed)*0.14
                if target-displayed<0.4 then displayed=target end
                gatePercent.Text=tostring(math.floor(displayed+0.5)).."%"
                percentFill.Size=UDim2.new(math.clamp(displayed/100,0,1),0,1,0)
                task.wait(0.04)
            end
        end)

        local bootSteps={
            {Percent=8,Text="ESTABLISHING SECURE CHANNEL",Console={"> secure channel established","[OK]"}},
            {Percent=24,Text="VERIFYING CLIENT SESSION",Console={"> verifying client session","[OK]"}},
            {Percent=42,Text="FETCHING GATE CREDENTIALS",Console={"> fetching gate credentials","[OK]"}},
            {Percent=63,Text="DECRYPTING ACCESS TOKEN",Console={"> decrypting access token","[OK]"}},
            {Percent=82,Text="GATE HANDSHAKE COMPLETE",Console={"> gate handshake complete","[OK]"}},
            {Percent=100,Text="GATE LOCKED — KEY REQUIRED",Console={"> status: LOCKED — key required","[!!]",lockedRed},Locked=true}
        }

        for _,step in ipairs(bootSteps) do
            if not gate.Parent or not bootActive[1] then return end
            gateScramble(gateStatus,step.Text)
            if step.Console then
                addConsoleLine(step.Console[1],step.Console[2],step.Console[3])
            end
            target=step.Percent
            if step.Locked then
                gateStatus.TextColor3=lockedRed
                badgeStroke.Color=lockedRed
            end
            task.wait(0.6)
        end

        if not gate.Parent then return end
        target=100
        gatePercent.Text="100%"
        percentFill.Size=UDim2.new(1,0,1,0)

        -- locked beat: the core denies you with a wiggle + red pulse
        task.spawn(function()
            local wiggle={-9,7,-4,0}
            for _,tilt in ipairs(wiggle) do
                if not keyhole.Parent then return end
                Tween(keyhole,{Rotation=tilt},0.06)
                task.wait(0.07)
            end
        end)

        local denyRing=Create("Frame",{
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0.38,0),
            Size=UDim2.fromOffset(80,80),
            BackgroundTransparency=1,
            BorderSizePixel=0,
            ZIndex=505
        },gate)
        Round(denyRing,100)
        local denyStroke=Stroke(denyRing,lockedRed,0.15,3)
        Tween(denyRing,{Size=UDim2.fromOffset(280,280)},0.5,Enum.EasingStyle.Quart)
        Tween(denyStroke,{Transparency=1},0.5)
        task.delay(0.55,function()
            if denyRing.Parent then denyRing:Destroy() end
        end)

        task.wait(0.85)
        if not gate.Parent then return end
        bootActive[1]=false

        -- dissolve the boot layer, then raise the key card
        for _,object in ipairs(bootLayer:GetDescendants()) do
            if object:IsA("Frame") then
                Tween(object,{BackgroundTransparency=1},0.4)
            elseif object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
                Tween(object,{TextTransparency=1,BackgroundTransparency=1},0.4)
            elseif object:IsA("UIStroke") then
                Tween(object,{Transparency=1},0.4)
            end
        end

        task.wait(0.42)
        if not gate.Parent then return end
        bootLayer.Visible=false

        presentCard()
    end)
end


local function RevealMainWindow()
    if not ScreenGui.Parent then return end
    if not Main or not Main.Parent then return end

    local theme=CurrentTheme

    local RevealRing=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.fromScale(0.5,0.5),
        Size=UDim2.fromOffset(140,140),
        BackgroundTransparency=1,
        BorderSizePixel=0,
        ZIndex=0
    },ScreenGui)
    Round(RevealRing,100)
    local RevealRingStroke=Stroke(RevealRing,theme.Accent,0.2,3)
    Tween(RevealRing,{Size=UDim2.fromOffset(1000,800)},0.6,Enum.EasingStyle.Quart)
    Tween(RevealRingStroke,{Transparency=1},0.6)
    task.delay(0.65,function()
        if RevealRing.Parent then RevealRing:Destroy() end
    end)

    local RevealVeil=Create("Frame",{
        Name="RevealVeil",
        Size=UDim2.fromScale(1,1),
        BackgroundColor3=theme.Background,
        BorderSizePixel=0,
        ZIndex=60
    },Main)
    Round(RevealVeil,12)

    Main.Visible=true
    Main.BackgroundTransparency=1
    Main.Position=UDim2.new(0.5,-380,0.5,-170)
    Main.Rotation=-2

    local mainTween=Tween(Main,{
        BackgroundTransparency=0,
        Position=UDim2.new(0.5,-380,0.5,-230),
        Rotation=0
    },0.65,Enum.EasingStyle.Quart)

    Tween(RevealVeil,{BackgroundTransparency=1},0.65,Enum.EasingStyle.Quart)
    task.delay(0.7,function()
        if RevealVeil.Parent then RevealVeil:Destroy() end
    end)

    if mainTween then mainTween.Completed:Wait() end

    if Main and Main.Parent then
        Main.BackgroundTransparency=0
        Main.Position=UDim2.new(0.5,-380,0.5,-230)
        Main.Rotation=0
        Main.Visible=true
    end

    CacheMobileTransparency()
    if MobileToggle then
        MobileToggle.Visible=false
    end
    ShowMobileNotification()
end

local function PlayCinematicLoading(onComplete)
    if LoadingStarted or not LoadingScreen.Parent then return end
    LoadingStarted=true

    local theme=CurrentTheme

    ----------------------------------------------------------------
    -- BEAT 1: CRT POWER-ON (the mirror of the unload crt death)
    ----------------------------------------------------------------
    LoadingScreen.BackgroundColor3=Color3.fromRGB(4,4,8)

    local PowerDot=Create("Frame",{
        Name="PowerDot",
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.fromScale(0.5,0.5),
        Size=UDim2.fromOffset(2,2),
        BackgroundColor3=Color3.fromRGB(255,255,255),
        BorderSizePixel=0,
        ZIndex=300
    },LoadingScreen)
    Round(PowerDot,100)
    Tween(PowerDot,{Size=UDim2.fromOffset(8,8)},0.16,Enum.EasingStyle.Back)
    task.wait(0.2)

    -- the dot tears open into a horizontal line
    Tween(PowerDot,{Size=UDim2.fromOffset(520,3)},0.14,Enum.EasingStyle.Quart,Enum.EasingDirection.Out)
    task.wait(0.16)

    -- the line rips open into a full screen of light
    Tween(PowerDot,{Size=UDim2.fromScale(1,1)},0.22,Enum.EasingStyle.Quart,Enum.EasingDirection.Out)
    task.wait(0.24)

    -- the light burns off and reveals the bubba void
    Tween(PowerDot,{BackgroundTransparency=1},0.3,Enum.EasingStyle.Quart)
    Tween(LoadingScreen,{BackgroundColor3=theme.Background},0.5,Enum.EasingStyle.Quart)
    task.delay(0.4,function()
        if PowerDot.Parent then PowerDot:Destroy() end
    end)

    task.wait(0.15)

    StartLoadingAnimations()

    ----------------------------------------------------------------
    -- BEAT 2: BOOT TERMINAL decrypts the startup log
    ----------------------------------------------------------------
    task.spawn(function()
        task.wait(0.1)
        if not LoadingScreen.Parent or LoadingCancelled then return end
        Tween(BootTerminal,{BackgroundTransparency=0.25},0.3)
        Tween(BootTerminalStroke,{Transparency=0.7},0.3)

        local bootLines={
            {Text="> BUBBA ENGINE v2.4"},
            {Text="> mounting interface core",Ok="[OK]"},
            {Text="> auto-detected game: "..string.lower(DetectedGame.Name or "resolving"),Ok="[OK]",Game=true},
            {Text="> injecting 24 themes",Ok="[OK]"},
            {Text="> arming modules",Ok="[OK]"},
            {Text="> handshake: session verified",Ok="[OK]"},
            {Text="> rendering interface",Ok="[OK]"}
        }

        local gameLineLabel=nil

        for _,line in ipairs(bootLines) do
            if not LoadingScreen.Parent or LoadingCancelled then return end
            local label=AddBootLine(line.Text,line.Ok)
            if line.Game then
                gameLineLabel=label
                -- if the marketplace lookup lands mid-boot, retarget the
                -- terminal line so the detection always reads accurate
                OnGameResolved(function(name)
                    if gameLineLabel and gameLineLabel.Parent and LoadingScreen.Parent and not LoadingCancelled then
                        LoadingScramble(gameLineLabel,"> auto-detected game: "..string.lower(name)," <font color=\""..LoadingAccentHex(CurrentTheme).."\">[OK]</font>")
                    end
                end)
            end
            task.wait(0.22)
        end

        -- the terminal parks in the corner while the interface builds
        task.wait(2.4)
        if BootTerminal.Parent and not LoadingCancelled then
            Tween(BootTerminal,{BackgroundTransparency=1},0.4)
            Tween(BootTerminalStroke,{Transparency=1},0.4)
            for _,entry in ipairs(BootLines) do
                Tween(entry.Label,{TextTransparency=1},0.35)
            end
            task.delay(0.5,function()
                if BootTerminal.Parent then BootTerminal.Visible=false end
            end)
        end
    end)

    task.wait(1.7)

    ----------------------------------------------------------------
    -- BEAT 4: the BUBBA title slams in letter by letter
    ----------------------------------------------------------------
    for index,letter in ipairs(BubbaTitleLetters) do
        task.delay((index-1)*0.06,function()
            if letter.Parent then
                Tween(letter,{TextTransparency=0,TextSize=30},0.4,Enum.EasingStyle.Back)
            end
        end)
    end

    task.wait(0.42)
    Tween(TitleUnderline,{Size=UDim2.new(0,132,0,2)},0.45,Enum.EasingStyle.Quart)
    Tween(BubbaSubtitle,{TextTransparency=0},0.5)

    task.wait(0.35)

    ----------------------------------------------------------------
    -- BEAT 5: progress run with decrypting statuses
    ----------------------------------------------------------------
    Tween(LoadingStatus,{TextTransparency=0},0.4)
    Tween(LoadingPercent,{TextTransparency=0},0.4)
    Tween(LoadingFooter,{TextTransparency=0},0.5)

    local displayed=0
    local target=0

    task.spawn(function()
        while LoadingScreen.Parent and not LoadingCancelled do
            displayed+=(target-displayed)*0.16
            if target-displayed<0.4 then displayed=target end
            LoadingPercent.Text=tostring(math.floor(displayed+0.5)).."%"
            task.wait(0.045)
        end
    end)

    local statuses={
        {Percent=12,Text="INITIALIZING BUBBA"},
        {Percent=28,Text="LOADING INTERFACE"},
        {Percent=45,Text="PREPARING THEMES"},
        {Percent=62,Text=DetectedGame.Name and ("SYNCING WITH "..string.upper(DetectedGame.Name)) or "DETECTING GAME"},
        {Percent=79,Text="CONNECTING INTERFACE"},
        {Percent=92,Text="FINALIZING"},
        {Percent=100,Text="BUBBA READY"}
    }

    for _,step in ipairs(statuses) do
        if not LoadingScreen.Parent or LoadingCancelled then return end
        LoadingScramble(LoadingStatus,step.Text)
        target=step.Percent

        local progressTween=Tween(ProgressFill,{
            Size=UDim2.new(step.Percent/100,0,1,0)
        },0.5,Enum.EasingStyle.Quart)

        if progressTween then progressTween.Completed:Wait() end
        if not LoadingScreen.Parent or LoadingCancelled then return end
        task.wait(0.08)
    end

    LoadingStatus.Text="BUBBA READY"
    target=100
    LoadingPercent.Text="100%"
    ProgressFill.Size=UDim2.new(1,0,1,0)

    ----------------------------------------------------------------
    -- BEAT 6: ready pulse
    ----------------------------------------------------------------
    local ReadyRing=Create("Frame",{
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(0.5,0,0.34,0),
        Size=UDim2.fromOffset(90,90),
        BackgroundTransparency=1,
        BorderSizePixel=0,
        ZIndex=209
    },LoadingScreen)
    Round(ReadyRing,100)
    local ReadyRingStroke=Stroke(ReadyRing,theme.Accent,0.1,3)
    Tween(ReadyRing,{Size=UDim2.fromOffset(430,430)},0.55,Enum.EasingStyle.Quart)
    Tween(ReadyRingStroke,{Transparency=1},0.55)

    Tween(LoadingStatus,{TextColor3=theme.Accent},0.3)

    task.wait(0.6)
    LoadingFinished=true
    LoadingCancelled=true
    FadeLoadingScreen()

    if not ScreenGui.Parent then return end

    if onComplete then
        onComplete()
    end
end

local function StartHubBoot()
    task.spawn(function()
        local function afterLoading()
            if IsOwner then
                RevealMainWindow()
            else
                ShowKeyGate(RevealMainWindow)
            end
        end

        local success,errorMessage=pcall(PlayCinematicLoading, afterLoading)

        if not success then
            warn("[BUBBA LOADING ERROR]:",errorMessage)
            LoadingCancelled=true
            LoadingFinished=true

            if LoadingScreen and LoadingScreen.Parent then
                LoadingScreen:Destroy()
            end

            if Main and Main.Parent then
                Main.Visible=true
                Main.BackgroundTransparency=0
                Main.Position=UDim2.new(0.5,-380,0.5,-230)
            end

            CacheMobileTransparency()
            ShowMobileNotification()
        end
    end)

    task.delay(26,function()
        if unloading or MobileUIHidden or KeyGatePending then return end
        if ScreenGui and ScreenGui:FindFirstChild("KeySystemGate") then return end
        if ScreenGui and ScreenGui.Parent and Main and Main.Parent and not Main.Visible then
            warn("[BUBBA BOOT WATCHDOG]: intro stalled, force-showing the hub window")

            if LoadingScreen and LoadingScreen.Parent then
                LoadingScreen:Destroy()
            end

            Main.Visible=true
            Main.BackgroundTransparency=0
            Main.Position=UDim2.new(0.5,-380,0.5,-230)
            Main.Rotation=0

            CacheMobileTransparency()
            if MobileToggle and MobileToggle.Parent then
                MobileToggle.Visible=false
            end
            ShowMobileNotification()
        end
    end)
end

StartHubBoot()

print("BUBBA SCRIPTS | BUBBA UI loaded — auto-boot on join (drop in auto-execute), game auto-detected: "..tostring(DetectedGame.Name or "still resolving")..", 24 themes, mobile B/minus controls + PC Right Shift hide/show with the draggable B bubble, PC-only device-detection notification, teleport menu (players / walking / spawn / waypoints / random) with view player inspection, unlimited numeric settings, session configs, a SETTINGS tab that now carries the camera FOV + time of day controls (the FREEBIES tab is gone), a Blox Fruits deck with NO game gate (fruit spawn notifier with beep + distance, fruit ESP with glow + live distance tags, scan now + test alert, universal player ESP, sea beast alert, low HP flash + beep alert, FPS boost with full restore) and a Doors deck with NO game gate (entity radar with red flash + beep + toasts, entity ESP, auto hide in closets on Rush/Ambush with auto exit, anti-Screech auto look, Eyes avoid, door + item + gold loot ESP, sweep now) and a Tower of Hell deck with NO game gate (walk speed + jump power sliders applied instantly with stat lock that survives round resets, infinite jump, noclip with full restore, velocity fly with WASD + hold-jump mobile flight, click teleport with a hub UI guard, checkpoint save + return in a game that has none, teleport to top with a layered tower finder, auto top re-teleport every new round, neon top beacon with live height), FRUITS / DOORS / MM2 / TOWER detection pills on their tabs, and a boot supervisor that force-reveals the window if any build step ever errors.")





