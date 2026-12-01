
--==================================================
-- FEASTFRUIT SIMPLE V4.14 FULL
-- AUTO EVENT + AUTO EXP + FPS/PICKUP MONITOR
-- DRAG MENU + SCROLL MENU
-- KHÔNG CÓ AUTO VOIDORB
--==================================================

local Players = game:GetService("Players")
local player = Players.LocalPlayer
local PlayerGui = player:WaitForChild("PlayerGui")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local ContentProvider = game:GetService("ContentProvider")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")

--==================================================
-- CONFIG
--==================================================

local BRING_FOOD = Vector3.new(443.25, 5.20, 97.34)
local defaultAvatarID = "rbxassetid://89808666754400"
local currentAvatarID = defaultAvatarID

local AUTO_FARM = false
local AUTO_EXP = false
local AUTO_EAT = false
local AUTO_SPIN = false
local ANTI_AFK_ENABLED = true
local MONITOR_ENABLED = false

local COLLECT_TIME = 6.0
local FRUIT_DELAY = 0.5
local WAIT_AFTER = 1.0
local WAIT_BRING = 12.0
local EAT_DELAY = 0.5
local SPIN_DELAY = 3.0
local ANTI_AFK_DELAY = 30.0
local ORB_DELAY = 0.01

local CYCLE_STATE = "IDLE"
local stateStart = 0
local lastFruitTeleport = 0
local lastEat = 0
local lastSpin = 0
local lastAntiAfk = os.clock()
local lastOrbTeleport = 0

local antiAfkStatus = "Chưa bấm"
local antiAfkMethod = "Click ảo"

local cachedBag = nil
local cachedFeast = nil

local fruits = {}
local fruitQueue = {}
local fruitIndex = 1
local lastFruit = nil
local visitedFruits = {}
local cycleFruitCount = 0

--==================================================
-- MONITOR DATA
--==================================================

local eventSamples = {}
local orbSamples = {}

local eventTracking = {}
local orbTracking = {}

local fpsValue = 0
local fpsFrames = 0
local fpsLastUpdate = os.clock()

local function addSample(sampleList, value)
    table.insert(sampleList, value)

    while #sampleList > 10 do
        table.remove(sampleList, 1)
    end
end

local function getAverage(sampleList)
    if #sampleList == 0 then
        return nil
    end

    local total = 0

    for _, value in ipairs(sampleList) do
        total += value
    end

    return total / #sampleList
end

local function trackPickup(trackTable, obj)
    if not obj then return end

    if not trackTable[obj] then
        trackTable[obj] = os.clock()
    end
end

local function updatePickupTracking(trackTable, sampleList)
    for obj, startTime in pairs(trackTable) do
        local exists = false

        pcall(function()
            exists = obj:IsDescendantOf(workspace)
        end)

        if not exists then
            local elapsed = os.clock() - startTime

            if elapsed > 0 and elapsed < 60 then
                addSample(sampleList, elapsed)
            end

            trackTable[obj] = nil
        elseif os.clock() - startTime > 60 then
            trackTable[obj] = nil
        end
    end
end

-- FPS
RunService.RenderStepped:Connect(function()
    fpsFrames += 1

    local now = os.clock()

    if now - fpsLastUpdate >= 1 then
        fpsValue = fpsFrames / (now - fpsLastUpdate)
        fpsFrames = 0
        fpsLastUpdate = now
    end
end)

--==================================================
-- MÀU SẮC
--==================================================

local BG = Color3.fromRGB(10,12,22)
local PANEL = Color3.fromRGB(20,24,40)
local CARD = Color3.fromRGB(28,33,52)
local BUTTON = Color3.fromRGB(38,44,68)
local PURPLE = Color3.fromRGB(133,91,255)
local GREEN = Color3.fromRGB(35,210,145)
local RED = Color3.fromRGB(255,80,80)
local WHITE = Color3.fromRGB(245,247,255)
local MUTED = Color3.fromRGB(130,140,165)
local YELLOW = Color3.fromRGB(255,200,80)
local CYAN = Color3.fromRGB(80,200,255)
local ORANGE = Color3.fromRGB(255,150,50)

local function log(...)
    local args = {...}
    local str = ""

    for i = 1, #args do
        if i > 1 then
            str = str .. " "
        end

        str = str .. tostring(args[i])
    end

    print("[SIMPLE]", str)
end

for _, name in ipairs({
    "FeastFruitV14_0",
    "FeastFruitSimple"
}) do
    local old = PlayerGui:FindFirstChild(name)

    if old then
        old:Destroy()
    end
end

--==================================================
-- ANTI-AFK
--==================================================

local function getPlatform()
    if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
        return "mobile"
    elseif UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled then
        return "pc"
    else
        return "hybrid"
    end
end

local PLATFORM = getPlatform()

local function antiAfkTick()
    local clickSuccess = false

    pcall(function()
        VirtualUser:CaptureController()

        if PLATFORM == "pc" then
            VirtualUser:ClickButton2(Vector2.new(0, 0))
        else
            VirtualUser:Button1Down(Vector2.new(250, 250))
            VirtualUser:Button1Up(Vector2.new(250, 250))
        end

        clickSuccess = true
    end)

    if clickSuccess then
        antiAfkStatus = "Đã bấm"
        antiAfkMethod = "Click ảo (OK)"
        log("Anti-AFK: Click ảo thành công")
    else
        antiAfkStatus = "Bị chặn (Xoay Cam)"
        antiAfkMethod = "Xoay Camera"

        pcall(function()
            local camera = workspace.CurrentCamera

            if camera then
                local currentCFrame = camera.CFrame
                camera.CFrame = currentCFrame * CFrame.Angles(0, math.rad(10), 0)
                task.wait(0.1)
                camera.CFrame = currentCFrame
            end
        end)

        log("Anti-AFK: Click bị chặn -> Đã xoay Camera")
    end
end

--==================================================
-- HÀM CHUNG
--==================================================

local function getRoot()
    local char = player.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function teleport(pos)
    local root = getRoot()

    if root then
        root.CFrame = CFrame.new(pos + Vector3.new(0,5,0))
    end
end

local function getText(obj)
    if not obj then return nil end

    local ok, v = pcall(function()
        return obj.Text
    end)

    if ok and type(v) == "string" then
        return v
    end
end

local function parseFood(v)
    if not v then return nil end

    local n = v:match("(%d+)%s*/%s*10")

    if n then
        return math.clamp(tonumber(n), 0, 10)
    end
end

local function readBagFood()
    local map = PlayerGui:FindFirstChild("MapButton")
    local carry = map and map:FindFirstChild("FeastCarry")
    local count = carry and carry:FindFirstChild("Count")

    return parseFood(getText(count))
end

local function readPromptFeast()
    local prompts = PlayerGui:FindFirstChild("ProximityPrompts")

    if not prompts then return nil end

    for _, obj in ipairs(prompts:GetDescendants()) do
        if obj.Name == "ActionText" then
            local parent = obj.Parent
            local objectText = parent and parent:FindFirstChild("ObjectText")

            if getText(objectText) == "The Feast" then
                return parseFood(getText(obj))
            end
        end
    end

    return nil
end

local function readSignFeast()
    local area = workspace:FindFirstChild("FeastArea")
    local sign = area and area:FindFirstChild("FeastSign")
    local board = sign and sign:FindFirstChild("FeastBoard")
    local bar = board and board:FindFirstChild("Bar")
    local count = bar and bar:FindFirstChild("Count")

    return parseFood(getText(count))
end

local function readFeast()
    return readPromptFeast() or readSignFeast()
end

local function getFruitFolder()
    return workspace:FindFirstChild("FeastFruit", true)
end

local function getPosition(obj)
    if not obj then return nil end

    if obj:IsA("BasePart") then
        return obj.Position
    elseif obj:IsA("Model") then
        return obj:GetPivot().Position
    end

    local part = obj:FindFirstChildWhichIsA("BasePart", true)

    return part and part.Position
end

--==================================================
-- AUTO EVENT
--==================================================

local function scanFruits()
    table.clear(fruits)
    table.clear(fruitQueue)

    local folder = getFruitFolder()

    if not folder then return end

    for _, obj in ipairs(folder:GetChildren()) do
        if obj.Name == "FeastFruit" then
            fruits[obj] = true
            table.insert(fruitQueue, obj)
        end
    end

    fruitIndex = 1
end

local function refreshFruits()
    local folder = getFruitFolder()

    if not folder then return end

    local inQueue = {}

    for _, obj in ipairs(fruitQueue) do
        inQueue[obj] = true
    end

    for _, obj in ipairs(folder:GetChildren()) do
        if obj.Name == "FeastFruit" and not inQueue[obj] then
            table.insert(fruitQueue, obj)
            fruits[obj] = true
        end
    end

    for i = #fruitQueue, 1, -1 do
        local obj = fruitQueue[i]

        if not obj or not obj.Parent then
            table.remove(fruitQueue, i)
            fruits[obj] = nil

            if i < fruitIndex then
                fruitIndex -= 1
            end
        end
    end
end

local function getNextFruit()
    if #fruitQueue == 0 then
        scanFruits()
    end

    refreshFruits()

    local candidates = {}

    for i, obj in ipairs(fruitQueue) do
        if obj and obj.Parent and obj.Name == "FeastFruit"
            and not visitedFruits[obj] and obj ~= lastFruit then

            table.insert(candidates, {
                index = i,
                obj = obj
            })
        end
    end

    if #candidates > 0 then
        local pick = candidates[math.random(1, #candidates)]

        fruitIndex = pick.index + 1
        lastFruit = pick.obj
        visitedFruits[pick.obj] = true
        cycleFruitCount += 1

        return pick.obj
    end

    for _, obj in ipairs(fruitQueue) do
        if obj and obj.Parent and obj.Name == "FeastFruit"
            and obj ~= lastFruit then

            visitedFruits[obj] = true
            lastFruit = obj
            cycleFruitCount += 1

            return obj
        end
    end

    return nil
end

local function resetFruitCycle()
    fruitIndex = 1
    lastFruit = nil

    table.clear(visitedFruits)

    cycleFruitCount = 0

    scanFruits()
end

--==================================================
-- AUTO EXP | CHỈ ORBS
--==================================================

local function getOrbFolder()
    return workspace:FindFirstChild("Orbs", true)
end

local function getClosestOrb()
    local root = getRoot()
    local folder = getOrbFolder()

    if not root or not folder then
        return nil
    end

    local closestOrb = nil
    local closestDistance = math.huge

    for _, obj in ipairs(folder:GetChildren()) do
        local pos = getPosition(obj)

        if pos then
            local distance = (root.Position - pos).Magnitude

            if distance < closestDistance then
                closestDistance = distance
                closestOrb = obj
            end
        end
    end

    return closestOrb
end

local function farmOneOrb()
    local orb = getClosestOrb()

    if not orb then
        return nil
    end

    local pos = getPosition(orb)

    if not pos then
        return nil
    end

    teleport(pos)

    return orb
end

--==================================================
-- PROMPT / SPIN
--==================================================

local function activatePrompt(prompt)
    if not prompt or not prompt:IsA("ProximityPrompt") then
        return false
    end

    if not prompt.Enabled then
        return false
    end

    local root = getRoot()
    local parent = prompt.Parent

    if not root or not parent then
        return false
    end

    local part = parent:IsA("Attachment") and parent.Parent or parent

    if not part or not part:IsA("BasePart") then
        return false
    end

    if (root.Position - part.Position).Magnitude > prompt.MaxActivationDistance then
        return false
    end

    if typeof(fireproximityprompt) == "function" then
        return pcall(function()
            fireproximityprompt(prompt)
        end)
    end

    return false
end

local function getSpinButton()
    local feastSpin = PlayerGui:FindFirstChild("FeastSpin")

    if not feastSpin then return nil end

    local voidSpin = feastSpin:FindFirstChild("VoidSpin", true)

    if not voidSpin then return nil end

    local wheel = voidSpin:FindFirstChild("SpinWheel", true)

    if not wheel then return nil end

    return wheel:FindFirstChild("SpinButton", true)
end

--==================================================
-- UI CHÍNH
--==================================================

local gui = Instance.new("ScreenGui")
gui.Name = "FeastFruitSimple"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20
gui.Parent = PlayerGui

task.spawn(function()
    while gui.Parent do
        if ANTI_AFK_ENABLED and os.clock() - lastAntiAfk >= ANTI_AFK_DELAY then
            antiAfkTick()
            lastAntiAfk = os.clock()
        end

        task.wait(1)
    end
end)

--==================================================
-- FPS MONITOR | DƯỚI BÊN TRÁI
--==================================================

local monitorText = Instance.new("TextLabel")
monitorText.Name = "PickupMonitor"
monitorText.Size = UDim2.fromOffset(290, 66)
monitorText.Position = UDim2.new(0, 12, 1, -155)
monitorText.BackgroundTransparency = 1
monitorText.BorderSizePixel = 0
monitorText.TextColor3 = WHITE
monitorText.Font = Enum.Font.GothamBold
monitorText.TextSize = 13
monitorText.TextXAlignment = Enum.TextXAlignment.Left
monitorText.TextYAlignment = Enum.TextYAlignment.Top
monitorText.TextWrapped = false
monitorText.RichText = true
monitorText.Rotation = 0
monitorText.Visible = false
monitorText.ZIndex = 50
monitorText.Parent = gui

local function formatAverage(sampleList)
    local avg = getAverage(sampleList)

    if not avg then
        return "--"
    end

    return string.format("%.2fs", avg)
end

task.spawn(function()
    while gui.Parent do
        updatePickupTracking(eventTracking, eventSamples)
        updatePickupTracking(orbTracking, orbSamples)

        if MONITOR_ENABLED then
            monitorText.Visible = true

            monitorText.Text =
                '<font color="#55E889">FPS: '
                .. tostring(math.floor(fpsValue + 0.5))
                .. '</font>\n'
                .. '<font color="#65B9FF">ORB: '
                .. formatAverage(orbSamples)
                .. ' / 10</font>\n'
                .. '<font color="#FFB45C">EVENT: '
                .. formatAverage(eventSamples)
                .. ' / 10</font>'
        else
            monitorText.Visible = false
        end

        task.wait(0.1)
    end
end)

--==================================================
-- AVATAR BUTTON
--==================================================

local avatarBtn = Instance.new("ImageButton")
avatarBtn.Name = "AvatarButton"
avatarBtn.Size = UDim2.fromOffset(60, 60)
avatarBtn.Position = UDim2.new(0, 18, 0.10, 0)
avatarBtn.BackgroundColor3 = PANEL
avatarBtn.BorderSizePixel = 0
avatarBtn.Visible = false
avatarBtn.Active = true
avatarBtn.Draggable = true
avatarBtn.Image = currentAvatarID
avatarBtn.ScaleType = Enum.ScaleType.Crop
avatarBtn.Parent = gui

Instance.new("UICorner", avatarBtn).CornerRadius = UDim.new(1, 0)

local avatarStroke = Instance.new("UIStroke")
avatarStroke.Color = PURPLE
avatarStroke.Thickness = 2
avatarStroke.Parent = avatarBtn

--==================================================
-- MAIN FRAME
--==================================================

local main = Instance.new("Frame")
main.Size = UDim2.fromOffset(420, 480)
main.Position = UDim2.new(0, 18, 0.10, 0)
main.BackgroundColor3 = BG
main.BorderSizePixel = 0
main.Active = true
main.Draggable = false
main.Parent = gui

Instance.new("UICorner", main).CornerRadius = UDim.new(0, 16)

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = PURPLE
mainStroke.Thickness = 1.5
mainStroke.Transparency = 0.3
mainStroke.Parent = main

local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 44)
header.BackgroundColor3 = PANEL
header.BorderSizePixel = 0
header.Active = true
header.Parent = main

Instance.new("UICorner", header).CornerRadius = UDim.new(0, 16)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -60, 0, 24)
title.Position = UDim2.fromOffset(12, 6)
title.BackgroundTransparency = 1
title.Text = "FEAST SIMPLE V4.14"
title.TextColor3 = WHITE
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = header

--==================================================
-- KÉO MENU BẰNG THANH TIÊU ĐỀ
--==================================================

local draggingMenu = false
local dragStart = nil
local startMenuPosition = nil

header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then

        -- Không bắt đầu kéo nếu bấm vào vùng nút thu nhỏ
        local touchX = input.Position.X
        local minimizeStartX = header.AbsolutePosition.X + header.AbsoluteSize.X - 52

        if touchX >= minimizeStartX then
            return
        end

        draggingMenu = true
        dragStart = input.Position
        startMenuPosition = main.Position
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if not draggingMenu then return end

    if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then

        if dragStart and startMenuPosition then
            local delta = input.Position - dragStart

            main.Position = UDim2.new(
                startMenuPosition.X.Scale,
                startMenuPosition.X.Offset + delta.X,
                startMenuPosition.Y.Scale,
                startMenuPosition.Y.Offset + delta.Y
            )
        end
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then

        draggingMenu = false
        dragStart = nil
        startMenuPosition = nil
    end
end)

local minimize = Instance.new("TextButton")
minimize.Size = UDim2.fromOffset(34, 34)
minimize.Position = UDim2.new(1, -44, 0, 5)
minimize.BackgroundColor3 = PURPLE
minimize.Text = "−"
minimize.TextColor3 = WHITE
minimize.Font = Enum.Font.GothamBold
minimize.TextSize = 20
minimize.AutoButtonColor = false
minimize.Parent = header

Instance.new("UICorner", minimize).CornerRadius = UDim.new(0, 10)

local body = Instance.new("Frame")
body.Size = UDim2.new(1, 0, 1, -44)
body.Position = UDim2.fromOffset(0, 44)
body.BackgroundTransparency = 1
body.ClipsDescendants = true
body.Parent = main

local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.fromOffset(120, 436)
sidebar.BackgroundColor3 = CARD
sidebar.BorderSizePixel = 0
sidebar.Parent = body

Instance.new("UICorner", sidebar).CornerRadius = UDim.new(0, 12)

local function makeTab(name, y, color)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -20, 0, 36)
    b.Position = UDim2.fromOffset(10, y)
    b.BackgroundColor3 = color
    b.Text = name
    b.TextColor3 = WHITE
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    b.Parent = sidebar

    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)

    return b
end

local tabHome = makeTab("Trang Chủ", 20, BUTTON)
local tabFarm = makeTab("Farm Đồ", 70, PURPLE)
local tabSettings = makeTab("Cài Đặt", 120, BUTTON)

--==================================================
-- SCROLLING CONTENT
--==================================================

local contentFrame = Instance.new("ScrollingFrame")
contentFrame.Name = "MenuScroll"
contentFrame.Size = UDim2.new(1, -120, 1, 0)
contentFrame.Position = UDim2.fromOffset(120, 0)
contentFrame.BackgroundTransparency = 1
contentFrame.BorderSizePixel = 0
contentFrame.Active = true
contentFrame.ScrollingEnabled = true
contentFrame.ScrollingDirection = Enum.ScrollingDirection.Y
contentFrame.ScrollBarThickness = 4
contentFrame.ScrollBarImageColor3 = PURPLE
contentFrame.CanvasSize = UDim2.new(0, 0, 0, 500)
contentFrame.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
contentFrame.Parent = body

--==================================================
-- TRANG CHỦ
--==================================================

local pageHome = Instance.new("Frame")
pageHome.Size = UDim2.new(1, -20, 0, 480)
pageHome.Position = UDim2.fromOffset(10, 10)
pageHome.BackgroundTransparency = 1
pageHome.Visible = true
pageHome.Parent = contentFrame

local homeTitle = Instance.new("TextLabel")
homeTitle.Size = UDim2.new(1, 0, 0, 30)
homeTitle.BackgroundTransparency = 1
homeTitle.Text = "GIỚI THIỆU"
homeTitle.TextColor3 = CYAN
homeTitle.Font = Enum.Font.GothamBold
homeTitle.TextSize = 16
homeTitle.TextXAlignment = Enum.TextXAlignment.Left
homeTitle.Parent = pageHome

local homeText = Instance.new("TextLabel")
homeText.Size = UDim2.new(1, 0, 1, -40)
homeText.Position = UDim2.fromOffset(0, 30)
homeText.BackgroundTransparency = 1
homeText.Text =
    "Chào mừng bạn đến với FEAST FRUIT SIMPLE!\n\n"
    .. "Các tính năng chính:\n"
    .. "- AUTO EVENT: Tự động nhặt trái cây.\n"
    .. "- AUTO EXP: Tự động nhặt ORB.\n"
    .. "- Tự động Tele về Bring Food.\n"
    .. "- Tự động Ăn (Eat).\n"
    .. "- Tự động Quay (Spin).\n"
    .. "- Chống AFK.\n"
    .. "- FPS / Pickup Monitor.\n\n"
    .. "Phiên bản: V4.14"

homeText.TextColor3 = MUTED
homeText.Font = Enum.Font.Gotham
homeText.TextSize = 11
homeText.TextWrapped = true
homeText.TextYAlignment = Enum.TextYAlignment.Top
homeText.TextXAlignment = Enum.TextXAlignment.Left
homeText.Parent = pageHome

--==================================================
-- FARM ĐỒ
--==================================================

local pageFarm = Instance.new("Frame")
pageFarm.Size = UDim2.new(1, -20, 0, 480)
pageFarm.Position = UDim2.fromOffset(10, 10)
pageFarm.BackgroundTransparency = 1
pageFarm.Visible = false
pageFarm.Parent = contentFrame

local stateLabel = Instance.new("TextLabel")
stateLabel.Size = UDim2.new(1, 0, 0, 20)
stateLabel.BackgroundTransparency = 1
stateLabel.Text = "STATE: IDLE"
stateLabel.TextColor3 = YELLOW
stateLabel.Font = Enum.Font.GothamBold
stateLabel.TextSize = 12
stateLabel.TextXAlignment = Enum.TextXAlignment.Left
stateLabel.Parent = pageFarm

local bagLabel = Instance.new("TextLabel")
bagLabel.Size = UDim2.new(1, 0, 0, 20)
bagLabel.Position = UDim2.fromOffset(0, 24)
bagLabel.BackgroundTransparency = 1
bagLabel.Text = "BAG: --/10"
bagLabel.TextColor3 = GREEN
bagLabel.Font = Enum.Font.GothamBold
bagLabel.TextSize = 12
bagLabel.TextXAlignment = Enum.TextXAlignment.Left
bagLabel.Parent = pageFarm

local feastLabel = Instance.new("TextLabel")
feastLabel.Size = UDim2.new(1, 0, 0, 20)
feastLabel.Position = UDim2.fromOffset(0, 48)
feastLabel.BackgroundTransparency = 1
feastLabel.Text = "FEAST: --/10"
feastLabel.TextColor3 = CYAN
feastLabel.Font = Enum.Font.GothamBold
feastLabel.TextSize = 12
feastLabel.TextXAlignment = Enum.TextXAlignment.Left
feastLabel.Parent = pageFarm

local function makeButton(name, cb, color, parentFrame)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, 0, 0, 32)
    b.BackgroundColor3 = color or BUTTON
    b.BorderSizePixel = 0
    b.Text = name
    b.TextColor3 = WHITE
    b.Font = Enum.Font.GothamBold
    b.TextSize = 11
    b.AutoButtonColor = false
    b.Parent = parentFrame

    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)

    if cb then
        b.MouseButton1Click:Connect(cb)
    end

    return b
end

local function createToggle(name, getter, setter, yPos, parentFrame)
    local b

    local function update()
        local enabled = getter()

        b.Text = name .. "  |  " .. (enabled and "[BẬT]" or "[TẮT]")
        b.BackgroundColor3 = enabled and GREEN or BUTTON
        b.TextColor3 = enabled and BG or WHITE
    end

    b = makeButton(
        name .. " | [TẮT]",
        function()
            setter(not getter())
            update()
        end,
        nil,
        parentFrame
    )

    b.Position = UDim2.fromOffset(0, yPos)

    update()

    return b
end

local toggleFarm = createToggle(
    "AUTO EVENT",
    function() return AUTO_FARM end,
    function(v)
        AUTO_FARM = v
        CYCLE_STATE = "IDLE"
        stateStart = os.clock()
        lastFruitTeleport = 0

        if v then
            resetFruitCycle()
        else
            stateLabel.Text = "STATE: IDLE (0s)"
        end
    end,
    80,
    pageFarm
)

local toggleEat = createToggle(
    "AUTO EAT",
    function() return AUTO_EAT end,
    function(v)
        AUTO_EAT = v
    end,
    120,
    pageFarm
)

local toggleSpin = createToggle(
    "AUTO SPIN",
    function() return AUTO_SPIN end,
    function(v)
        AUTO_SPIN = v
    end,
    160,
    pageFarm
)

local toggleExp = createToggle(
    "AUTO EXP",
    function() return AUTO_EXP end,
    function(v)
        AUTO_EXP = v
        lastOrbTeleport = 0
    end,
    200,
    pageFarm
)

local btnTP = makeButton(
    "TP BRING FOOD",
    function()
        teleport(BRING_FOOD)
    end,
    PURPLE,
    pageFarm
)

btnTP.Position = UDim2.fromOffset(0, 240)

local btnNext = makeButton(
    "TP NEXT FRUIT",
    function()
        refreshFruits()

        local fruit = getNextFruit()

        if fruit then
            local pos = getPosition(fruit)

            if pos then
                teleport(pos)
                trackPickup(eventTracking, fruit)
            end
        end
    end,
    ORANGE,
    pageFarm
)

btnNext.Position = UDim2.fromOffset(0, 280)

--==================================================
-- CÀI ĐẶT
--==================================================

local pageSettings = Instance.new("Frame")
pageSettings.Size = UDim2.new(1, -20, 0, 480)
pageSettings.Position = UDim2.fromOffset(10, 10)
pageSettings.BackgroundTransparency = 1
pageSettings.Visible = false
pageSettings.Parent = contentFrame

local settingsTitle = Instance.new("TextLabel")
settingsTitle.Size = UDim2.new(1, 0, 0, 24)
settingsTitle.BackgroundTransparency = 1
settingsTitle.Text = "CÀI ĐẶT"
settingsTitle.TextColor3 = WHITE
settingsTitle.Font = Enum.Font.GothamBold
settingsTitle.TextSize = 14
settingsTitle.TextXAlignment = Enum.TextXAlignment.Left
settingsTitle.Parent = pageSettings

-- MONITOR BUTTON
local toggleMonitor = createToggle(
    "FPS + PICKUP MONITOR",
    function()
        return MONITOR_ENABLED
    end,
    function(v)
        MONITOR_ENABLED = v
        monitorText.Visible = v
    end,
    30,
    pageSettings
)

local toggleAntiAfk = createToggle(
    "ANTI-AFK",
    function()
        return ANTI_AFK_ENABLED
    end,
    function(v)
        ANTI_AFK_ENABLED = v
        lastAntiAfk = os.clock()
    end,
    70,
    pageSettings
)

local antiAfkDisplay = Instance.new("TextLabel")
antiAfkDisplay.Size = UDim2.new(1, 0, 0, 20)
antiAfkDisplay.Position = UDim2.fromOffset(0, 110)
antiAfkDisplay.BackgroundTransparency = 1
antiAfkDisplay.Text = "Anti-AFK: Đang khởi động..."
antiAfkDisplay.TextColor3 = GREEN
antiAfkDisplay.Font = Enum.Font.GothamBold
antiAfkDisplay.TextSize = 11
antiAfkDisplay.TextXAlignment = Enum.TextXAlignment.Left
antiAfkDisplay.Parent = pageSettings

--==================================================
-- REJOIN SERVER
--==================================================

local rejoinBtn = makeButton(
    "REJOIN SERVER",
    function()
        log("Rejoin V4.14: Starting...")

        local ok, err = pcall(function()
            TeleportService:Teleport(game.PlaceId, player)
        end)

        if ok then
            log("Rejoin: Teleport requested")
        else
            log("Rejoin FAILED:", err)
        end
    end,
    ORANGE,
    pageSettings
)

rejoinBtn.Position = UDim2.fromOffset(0, 140)

local avatarLabel = Instance.new("TextLabel")
avatarLabel.Size = UDim2.new(1, 0, 0, 20)
avatarLabel.Position = UDim2.fromOffset(0, 180)
avatarLabel.BackgroundTransparency = 1
avatarLabel.Text = "Nhập ID ảnh (Avatar):"
avatarLabel.TextColor3 = MUTED
avatarLabel.Font = Enum.Font.Gotham
avatarLabel.TextSize = 10
avatarLabel.TextXAlignment = Enum.TextXAlignment.Left
avatarLabel.Parent = pageSettings

local idBox = Instance.new("TextBox")
idBox.Size = UDim2.new(1, 0, 0, 34)
idBox.Position = UDim2.fromOffset(0, 205)
idBox.BackgroundColor3 = BG
idBox.TextColor3 = WHITE
idBox.Font = Enum.Font.Gotham
idBox.TextSize = 12
idBox.PlaceholderText = "Nhập ID mới..."
idBox.Text = defaultAvatarID:gsub("rbxassetid://", "")
idBox.ClearTextOnFocus = false
idBox.Parent = pageSettings

Instance.new("UICorner", idBox).CornerRadius = UDim.new(0, 8)

local statusLabel = Instance.new("TextLabel")
statusLabel.Size = UDim2.new(1, 0, 0, 20)
statusLabel.Position = UDim2.fromOffset(0, 245)
statusLabel.BackgroundTransparency = 1
statusLabel.Text = "Chưa kiểm tra"
statusLabel.TextColor3 = MUTED
statusLabel.Font = Enum.Font.Gotham
statusLabel.TextSize = 10
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.Parent = pageSettings

local applyBtn = makeButton(
    "KIỂM TRA & ÁP DỤNG",
    nil,
    PURPLE,
    pageSettings
)

applyBtn.Position = UDim2.fromOffset(0, 270)

local function checkAndApplyImage()
    local rawId = idBox.Text:gsub("%D", "")

    if rawId == "" then
        statusLabel.Text = "LỖI: ID rỗng"
        statusLabel.TextColor3 = RED
        return
    end

    statusLabel.Text = "Đang kiểm tra ảnh..."
    statusLabel.TextColor3 = YELLOW

    local assetUrl = "rbxassetid://" .. rawId

    task.spawn(function()
        local success = pcall(function()
            ContentProvider:PreloadAsync({avatarBtn})

            currentAvatarID = assetUrl
            avatarBtn.Image = currentAvatarID

            task.wait(0.5)

            ContentProvider:PreloadAsync({avatarBtn})
        end)

        if success then
            task.wait(0.5)

            if avatarBtn.Image == assetUrl then
                statusLabel.Text = "Ảnh hợp lệ (đã duyệt)"
                statusLabel.TextColor3 = GREEN
                idBox.Text = rawId
            end
        else
            statusLabel.Text = "Ảnh chưa duyệt hoặc lỗi"
            statusLabel.TextColor3 = RED

            currentAvatarID = defaultAvatarID
            avatarBtn.Image = currentAvatarID
        end
    end)
end

applyBtn.MouseButton1Click:Connect(checkAndApplyImage)

--==================================================
-- CHUYỂN TAB
--==================================================

local function switchTab(page)
    pageHome.Visible = (page == "home")
    pageFarm.Visible = (page == "farm")
    pageSettings.Visible = (page == "settings")

    -- Đưa nội dung về đầu khi đổi tab
    contentFrame.CanvasPosition = Vector2.new(0, 0)

    tabHome.BackgroundColor3 = (page == "home") and PURPLE or BUTTON
    tabFarm.BackgroundColor3 = (page == "farm") and PURPLE or BUTTON
    tabSettings.BackgroundColor3 = (page == "settings") and PURPLE or BUTTON
end

tabHome.MouseButton1Click:Connect(function()
    switchTab("home")
end)

tabFarm.MouseButton1Click:Connect(function()
    switchTab("farm")
end)

tabSettings.MouseButton1Click:Connect(function()
    switchTab("settings")
end)

--==================================================
-- MINIMIZE
--==================================================

local minimized = false

local function toggleMinimize()
    minimized = not minimized

    if minimized then
        local mainPos = main.Position

        main.Visible = false

        avatarBtn.Position = mainPos
        avatarBtn.Visible = true
    else
        local avatarPos = avatarBtn.Position

        avatarBtn.Visible = false

        main.Position = avatarPos
        main.Visible = true
    end
end

minimize.MouseButton1Click:Connect(toggleMinimize)
avatarBtn.MouseButton1Click:Connect(toggleMinimize)

--==================================================
-- POLL BAG / FEAST
--==================================================

task.spawn(function()
    while gui.Parent do
        local b = readBagFood()

        if b ~= nil then
            cachedBag = b
        end

        task.wait(0.1)
    end
end)

task.spawn(function()
    while gui.Parent do
        local f = readFeast()

        if f ~= nil then
            cachedFeast = f
        end

        task.wait(0.2)
    end
end)

--==================================================
-- AUTO EAT
--==================================================

task.spawn(function()
    while gui.Parent do
        if AUTO_EAT and os.clock() - lastEat >= EAT_DELAY then
            for _, prompt in ipairs(workspace:GetDescendants()) do
                if prompt:IsA("ProximityPrompt") then
                    local a = (prompt.ActionText or ""):lower()
                    local o = (prompt.ObjectText or ""):lower()

                    if a == "eat" and o:find("feast") then
                        if activatePrompt(prompt) then
                            lastEat = os.clock()
                            break
                        end
                    end
                end
            end
        end

        task.wait(0.2)
    end
end)

--==================================================
-- AUTO SPIN
--==================================================

task.spawn(function()
    while gui.Parent do
        if AUTO_SPIN and os.clock() - lastSpin >= SPIN_DELAY then
            local spin = getSpinButton()

            if spin and spin:IsA("GuiButton") and spin.Visible and spin.Active then
                if typeof(firesignal) == "function" then
                    local ok = pcall(function()
                        firesignal(spin.Activated)
                    end)

                    if ok then
                        lastSpin = os.clock()
                    end
                end
            end
        end

        task.wait(0.2)
    end
end)

--==================================================
-- AUTO EXP LOOP | 0.01s
--==================================================

task.spawn(function()
    while gui.Parent do
        if AUTO_EXP and os.clock() - lastOrbTeleport >= ORB_DELAY then
            local orb = farmOneOrb()

            if orb then
                trackPickup(orbTracking, orb)
                lastOrbTeleport = os.clock()
            end
        end

        task.wait(ORB_DELAY)
    end
end)

--==================================================
-- HIỂN THỊ ANTI-AFK
--==================================================

task.spawn(function()
    while gui.Parent do
        if ANTI_AFK_ENABLED then
            antiAfkDisplay.Text = "Anti-AFK: " .. antiAfkStatus

            antiAfkDisplay.TextColor3 =
                (antiAfkStatus == "Đã bấm") and GREEN
                or (antiAfkStatus == "Bị chặn (Xoay Cam)" and ORANGE or MUTED)
        else
            antiAfkDisplay.Text = "Anti-AFK: Đã Tắt"
            antiAfkDisplay.TextColor3 = RED
        end

        task.wait(0.5)
    end
end)

--==================================================
-- COUNTER
--==================================================

task.spawn(function()
    while gui.Parent do
        if cachedBag ~= nil then
            bagLabel.Text = "BAG: " .. cachedBag .. "/10"
            bagLabel.TextColor3 = cachedBag >= 10 and GREEN or WHITE
        end

        if cachedFeast ~= nil then
            feastLabel.Text = "FEAST: " .. cachedFeast .. "/10"
        end

        task.wait(0.5)
    end
end)

--==================================================
-- AUTO EVENT CYCLE
--==================================================

task.spawn(function()
    while gui.Parent do
        if AUTO_FARM then
            local now = os.clock()
            local elapsed = now - stateStart

            if CYCLE_STATE == "IDLE" then
                CYCLE_STATE = "COLLECT"
                stateStart = now
                lastFruitTeleport = 0

                resetFruitCycle()

            elseif CYCLE_STATE == "COLLECT" then
                stateLabel.Text = string.format(
                    "STATE: COLLECT (%.1f/%.1fs)",
                    elapsed,
                    COLLECT_TIME
                )

                if elapsed >= COLLECT_TIME then
                    CYCLE_STATE = "WAIT"
                    stateStart = now

                elseif now - lastFruitTeleport >= FRUIT_DELAY then
                    refreshFruits()

                    local fruit = getNextFruit()

                    if fruit then
                        local pos = getPosition(fruit)

                        if pos then
                            teleport(pos)
                            trackPickup(eventTracking, fruit)
                            lastFruitTeleport = now
                        end
                    end
                end

            elseif CYCLE_STATE == "WAIT" then
                local remain = WAIT_AFTER - elapsed

                stateLabel.Text = string.format(
                    "STATE: WAIT %.1fs",
                    math.max(0, remain)
                )

                if elapsed >= WAIT_AFTER then
                    teleport(BRING_FOOD)

                    CYCLE_STATE = "BRING"
                    stateStart = now
                end

            elseif CYCLE_STATE == "BRING" then
                stateLabel.Text = string.format(
                    "STATE: BRING (%.1f/%.1fs)",
                    elapsed,
                    WAIT_BRING
                )

                if elapsed >= WAIT_BRING then
                    CYCLE_STATE = "IDLE"
                    stateStart = now
                    lastFruitTeleport = 0

                    resetFruitCycle()
                end
            end
        else
            if CYCLE_STATE ~= "IDLE" then
                CYCLE_STATE = "IDLE"
                stateStart = os.clock()
                lastFruitTeleport = 0
            end

            stateLabel.Text = "STATE: IDLE (0s)"
        end

        task.wait(0.05)
    end
end)

player.CharacterAdded:Connect(function()
    task.wait(1)

    resetFruitCycle()

    if AUTO_FARM then
        CYCLE_STATE = "IDLE"
        stateStart = os.clock()
    end
end)

log("SIMPLE V4.14 READY — DRAG MENU + SCROLL + MONITOR")
