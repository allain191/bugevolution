--==================================================
-- FEASTFRUIT SIMPLE V4.16 FULL
-- SCROLL MENU + ESP REAL SIZE + TP PLAYER
-- AUTO EVENT + AUTO EXP + FPS/PICKUP MONITOR
-- NO AUTO VOIDORB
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

local COLLECT_TIME = 6
local FRUIT_DELAY = 0.5
local WAIT_AFTER = 1
local WAIT_BRING = 12
local EAT_DELAY = 0.5
local SPIN_DELAY = 2
local ANTI_AFK_DELAY = 30
local ORB_DELAY = 0.01

local CYCLE_STATE = "IDLE"
local stateStart = 0
local lastFruitTeleport = 0
local lastEat = 0
local lastSpin = 0
local lastAntiAfk = os.clock()
local lastOrbTeleport = 0

local antiAfkStatus = "Chưa bấm"
local cachedBag = nil
local cachedFeast = nil

local fruits = {}
local fruitQueue = {}
local fruitIndex = 1
local lastFruit = nil
local visitedFruits = {}
local cycleFruitCount = 0

local ESP_MODE = "OFF"
local ESP_FOLDER_NAME = "FeastFruit_ESP_V16"
local ESP_REFRESH = 0.5
local lastESPRefresh = 0

--==================================================
-- COLORS
--==================================================

local BG = Color3.fromRGB(10, 12, 22)
local PANEL = Color3.fromRGB(20, 24, 40)
local CARD = Color3.fromRGB(28, 33, 52)
local BUTTON = Color3.fromRGB(38, 44, 68)
local PURPLE = Color3.fromRGB(145, 75, 255)
local PURPLE_DARK = Color3.fromRGB(75, 30, 145)
local GREEN = Color3.fromRGB(35, 210, 145)
local RED = Color3.fromRGB(255, 80, 80)
local WHITE = Color3.fromRGB(245, 247, 255)
local MUTED = Color3.fromRGB(160, 165, 190)
local YELLOW = Color3.fromRGB(255, 220, 55)
local CYAN = Color3.fromRGB(70, 220, 255)
local ORANGE = Color3.fromRGB(255, 150, 50)

--==================================================
-- CLEAN OLD UI
--==================================================

for _, name in ipairs({
    "FeastFruitSimple",
    "FeastFruitV14_0",
    ESP_FOLDER_NAME
}) do
    local old = PlayerGui:FindFirstChild(name)
    if old then
        old:Destroy()
    end
end

local ESP_FOLDER = Instance.new("Folder")
ESP_FOLDER.Name = ESP_FOLDER_NAME
ESP_FOLDER.Parent = PlayerGui

--==================================================
-- HELPERS
--==================================================

local function log(...)
    print("[FEASTFRUIT]", ...)
end

local function getRoot(plr)
    plr = plr or player
    local char = plr.Character
    return char and char:FindFirstChild("HumanoidRootPart")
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

local function teleport(pos)
    local root = getRoot()
    if root then
        root.CFrame = CFrame.new(pos + Vector3.new(0, 5, 0))
    end
end

local function getText(obj)
    if not obj then return nil end

    local ok, value = pcall(function()
        return obj.Text
    end)

    if ok and type(value) == "string" then
        return value
    end
end

local function parseFood(value)
    if not value then return nil end

    local number = value:match("(%d+)%s*/%s*10")
    if number then
        return math.clamp(tonumber(number), 0, 10)
    end
end

local function makeCorner(obj, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius or 10)
    corner.Parent = obj
    return corner
end

local function makeStroke(obj, color, thickness)
    local stroke = Instance.new("UIStroke")
    stroke.Color = color or PURPLE
    stroke.Thickness = thickness or 1.5
    stroke.Parent = obj
    return stroke
end

local function makeLabel(parent, text, size, position, textSize, color)
    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Size = size
    label.Position = position
    label.Text = text
    label.TextColor3 = color or WHITE
    label.Font = Enum.Font.GothamBold
    label.TextSize = textSize or 13
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = parent
    return label
end

local function makeButton(parent, text, position, size, callback)
    local button = Instance.new("TextButton")
    button.Size = size
    button.Position = position
    button.BackgroundColor3 = BUTTON
    button.BorderSizePixel = 0
    button.Text = text
    button.TextColor3 = WHITE
    button.Font = Enum.Font.GothamBold
    button.TextSize = 13
    button.AutoButtonColor = false
    button.Parent = parent
    makeCorner(button, 10)

    if callback then
        button.MouseButton1Click:Connect(callback)
    end

    return button
end

--==================================================
-- SCROLL PAGE
--==================================================

local function makePage(parent)
    local page = Instance.new("ScrollingFrame")
    page.Size = UDim2.new(1, -16, 1, -16)
    page.Position = UDim2.fromOffset(8, 8)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.ScrollBarThickness = 4
    page.ScrollBarImageColor3 = PURPLE
    page.ScrollingDirection = Enum.ScrollingDirection.Y
    page.ScrollingEnabled = true
    page.Active = true
    page.ClipsDescendants = true
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.CanvasSize = UDim2.new(0, 0, 0, 0)
    page.Parent = parent

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 10)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = page

    return page
end

local function makeCard(parent, height)
    local card = Instance.new("Frame")
    card.Size = UDim2.new(1, -4, 0, height)
    card.BackgroundColor3 = CARD
    card.BorderSizePixel = 0
    card.Parent = parent
    makeCorner(card, 12)
    return card
end

--==================================================
-- ANTI AFK
--==================================================

local function antiAfkTick()
    local success = pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:Button1Down(Vector2.new(250, 250))
        VirtualUser:Button1Up(Vector2.new(250, 250))
    end)

    antiAfkStatus = success and "Đã bấm" or "Không khả dụng"
end

--==================================================
-- FOOD READERS
--==================================================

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

--==================================================
-- FRUIT
--==================================================

local function getFruitFolder()
    return workspace:FindFirstChild("FeastFruit", true)
end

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
-- ORB
--==================================================

local function getOrbFolder()
    return workspace:FindFirstChild("Orbs", true)
end

local function getClosestOrb()
    local root = getRoot()
    local folder = getOrbFolder()

    if not root or not folder then return nil end

    local closest
    local shortest = math.huge

    for _, obj in ipairs(folder:GetChildren()) do
        local pos = getPosition(obj)

        if pos then
            local distance = (root.Position - pos).Magnitude

            if distance < shortest then
                shortest = distance
                closest = obj
            end
        end
    end

    return closest
end

local function farmOneOrb()
    local orb = getClosestOrb()
    local pos = getPosition(orb)

    if pos then
        teleport(pos)
        return orb
    end
end

--==================================================
-- PROMPT + SPIN
--==================================================

local function activatePrompt(prompt)
    if not prompt or not prompt:IsA("ProximityPrompt") then
        return false
    end

    if not prompt.Enabled then return false end

    local root = getRoot()
    local parent = prompt.Parent

    if not root or not parent then return false end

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
    local voidSpin = feastSpin and feastSpin:FindFirstChild("VoidSpin", true)
    local wheel = voidSpin and voidSpin:FindFirstChild("SpinWheel", true)
    return wheel and wheel:FindFirstChild("SpinButton", true)
end

--==================================================
-- GUI ROOT
--==================================================

local gui = Instance.new("ScreenGui")
gui.Name = "FeastFruitSimple"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 50
gui.Parent = PlayerGui

--==================================================
-- RESPONSIVE MENU
--==================================================

local camera = workspace.CurrentCamera
local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)

local menuWidth = math.min(viewport.X * 0.96, 1050)
local menuHeight = math.min(viewport.Y * 0.90, 720)

local main = Instance.new("Frame")
main.Name = "MainMenu"
main.Size = UDim2.fromOffset(menuWidth, menuHeight)
main.Position = UDim2.new(0.5, -menuWidth/2, 0.5, -menuHeight/2)
main.BackgroundColor3 = BG
main.BorderSizePixel = 0
main.Active = true
main.ClipsDescendants = true
main.Parent = gui
makeCorner(main, 18)
makeStroke(main, PURPLE, 2)

--==================================================
-- HEADER
--==================================================

local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 76)
header.BackgroundColor3 = PANEL
header.BorderSizePixel = 0
header.Active = true
header.Parent = main
makeCorner(header, 16)

makeLabel(
    header, "♛",
    UDim2.fromOffset(55, 55),
    UDim2.fromOffset(18, 8), 42, PURPLE
)

makeLabel(
    header, "FeastFruit Simple",
    UDim2.new(1, -170, 0, 34),
    UDim2.fromOffset(78, 10), 23, WHITE
)

makeLabel(
    header, "By NetErrror • Enjoy the script!",
    UDim2.new(1, -170, 0, 22),
    UDim2.fromOffset(80, 43), 13, MUTED
)

local minimize = makeButton(
    header, "−",
    UDim2.new(1, -105, 0, 14),
    UDim2.fromOffset(40, 42),
    nil
)
minimize.TextSize = 25

local closeBtn = makeButton(
    header, "×",
    UDim2.new(1, -55, 0, 14),
    UDim2.fromOffset(40, 42),
    function()
        gui:Destroy()
    end
)
closeBtn.TextSize = 24

--==================================================
-- MENU DRAG
--==================================================

local dragging = false
local dragStart
local startPosition

header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then

        local x = input.Position.X
        local buttonArea = header.AbsolutePosition.X + header.AbsoluteSize.X - 115

        if x >= buttonArea then return end

        dragging = true
        dragStart = input.Position
        startPosition = main.Position
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if not dragging then return end

    if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then

        local delta = input.Position - dragStart

        main.Position = UDim2.new(
            startPosition.X.Scale,
            startPosition.X.Offset + delta.X,
            startPosition.Y.Scale,
            startPosition.Y.Offset + delta.Y
        )
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

--==================================================
-- BODY + SCROLL SIDEBAR
--==================================================

local body = Instance.new("Frame")
body.Size = UDim2.new(1, 0, 1, -76)
body.Position = UDim2.fromOffset(0, 76)
body.BackgroundTransparency = 1
body.Parent = main

local sidebarWidth = math.clamp(menuWidth * 0.23, 105, 190)

local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, sidebarWidth, 1, 0)
sidebar.BackgroundColor3 = PANEL
sidebar.BorderSizePixel = 0
sidebar.ClipsDescendants = true
sidebar.Parent = body

local content = Instance.new("Frame")
content.Size = UDim2.new(1, -sidebarWidth, 1, 0)
content.Position = UDim2.fromOffset(sidebarWidth, 0)
content.BackgroundTransparency = 1
content.ClipsDescendants = true
content.Parent = body

makeLabel(
    sidebar, "MENU",
    UDim2.new(1, -24, 0, 30),
    UDim2.fromOffset(14, 12), 12, MUTED
)

local sideScroll = Instance.new("ScrollingFrame")
sideScroll.Name = "SidebarScroll"
sideScroll.Size = UDim2.new(1, -8, 1, -82)
sideScroll.Position = UDim2.fromOffset(4, 48)
sideScroll.BackgroundTransparency = 1
sideScroll.BorderSizePixel = 0
sideScroll.ScrollBarThickness = 3
sideScroll.ScrollBarImageColor3 = PURPLE
sideScroll.ScrollingDirection = Enum.ScrollingDirection.Y
sideScroll.ScrollingEnabled = true
sideScroll.Active = true
sideScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
sideScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
sideScroll.Parent = sidebar

local sideLayout = Instance.new("UIListLayout")
sideLayout.Padding = UDim.new(0, 8)
sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
sideLayout.Parent = sideScroll

local sidePadding = Instance.new("UIPadding")
sidePadding.PaddingTop = UDim.new(0, 4)
sidePadding.PaddingLeft = UDim.new(0, 4)
sidePadding.PaddingRight = UDim.new(0, 4)
sidePadding.PaddingBottom = UDim.new(0, 8)
sidePadding.Parent = sideScroll

local versionLabel = makeLabel(
    sidebar, "♛ FeastFruit\n    V4.16",
    UDim2.new(1, -20, 0, 42),
    UDim2.new(0, 12, 1, -48), 12, WHITE
)

local tabButtons = {}
local pages = {}

local function createTab(name, symbol)
    local button = makeButton(
        sideScroll,
        symbol .. "   " .. name,
        UDim2.new(),
        UDim2.new(1, -4, 0, 46),
        nil
    )

    button.TextXAlignment = Enum.TextXAlignment.Left
    button.TextSize = menuWidth < 450 and 12 or 14
    button.LayoutOrder = #tabButtons + 1

    tabButtons[name] = button
    return button
end

createTab("Home", "⌂")
createTab("Farming", "⚒")
createTab("ESP", "◎")
createTab("Teleport", "➤")
createTab("Settings", "⚙")

for name in pairs(tabButtons) do
    local page = makePage(content)
    page.Visible = false
    pages[name] = page
end

local currentTab = "Home"

local function switchTab(name)
    currentTab = name

    for pageName, page in pairs(pages) do
        page.Visible = pageName == name
        page.CanvasPosition = Vector2.new(0, 0)
    end

    for buttonName, button in pairs(tabButtons) do
        button.BackgroundColor3 =
            buttonName == name and PURPLE_DARK or BUTTON
    end
end

for name, button in pairs(tabButtons) do
    button.MouseButton1Click:Connect(function()
        switchTab(name)
    end)
end

switchTab("Home")

--==================================================
-- HOME PAGE
--==================================================

local homeCard = makeCard(pages.Home, 170)

makeLabel(
    homeCard, "FEASTFRUIT SIMPLE",
    UDim2.new(1, -28, 0, 35),
    UDim2.fromOffset(16, 14), 20, PURPLE
)

local homeInfo = makeLabel(
    homeCard,
    "Chào mừng bạn đến với FeastFruit Simple!\n\n"
    .. "• Auto Event\n"
    .. "• Auto EXP\n"
    .. "• Auto Eat / Auto Spin\n"
    .. "• Player ESP / FeastFruit ESP / Orb ESP\n"
    .. "• Teleport Player\n"
    .. "• FPS + Pickup Monitor\n"
    .. "• Anti-AFK",
    UDim2.new(1, -28, 1, -60),
    UDim2.fromOffset(16, 55), 13, MUTED
)
homeInfo.TextWrapped = true

--==================================================
-- FARM PAGE
--==================================================

local farmStatus = makeCard(pages.Farming, 115)

local stateLabel = makeLabel(
    farmStatus, "STATE: IDLE",
    UDim2.new(1, -24, 0, 24),
    UDim2.fromOffset(14, 10), 14, YELLOW
)

local bagLabel = makeLabel(
    farmStatus, "BAG: --/10",
    UDim2.new(1, -24, 0, 22),
    UDim2.fromOffset(14, 42), 13, GREEN
)

local feastLabel = makeLabel(
    farmStatus, "FEAST: --/10",
    UDim2.new(1, -24, 0, 22),
    UDim2.fromOffset(14, 70), 13, CYAN
)

local function createToggle(parent, name, getter, setter)
    local button = makeButton(
        parent,
        name .. "   [TẮT]",
        UDim2.new(),
        UDim2.new(1, -4, 0, 44),
        nil
    )

    local function update()
        local enabled = getter()
        button.Text = name .. (enabled and "   [BẬT]" or "   [TẮT]")
        button.BackgroundColor3 = enabled and PURPLE_DARK or BUTTON
    end

    button.MouseButton1Click:Connect(function()
        setter(not getter())
        update()
    end)

    update()
    return button
end

local farmToggleCard = makeCard(pages.Farming, 260)

local farmLayout = Instance.new("UIListLayout")
farmLayout.Padding = UDim.new(0, 8)
farmLayout.Parent = farmToggleCard

local farmPadding = Instance.new("UIPadding")
farmPadding.PaddingTop = UDim.new(0, 10)
farmPadding.PaddingLeft = UDim.new(0, 10)
farmPadding.PaddingRight = UDim.new(0, 10)
farmPadding.Parent = farmToggleCard

createToggle(
    farmToggleCard, "AUTO EVENT",
    function() return AUTO_FARM end,
    function(value)
        AUTO_FARM = value
        CYCLE_STATE = "IDLE"
        stateStart = os.clock()
        lastFruitTeleport = 0
        if value then resetFruitCycle() end
    end
)

createToggle(
    farmToggleCard, "AUTO EXP",
    function() return AUTO_EXP end,
    function(value)
        AUTO_EXP = value
        lastOrbTeleport = 0
    end
)

createToggle(
    farmToggleCard, "AUTO EAT",
    function() return AUTO_EAT end,
    function(value)
        AUTO_EAT = value
    end
)

createToggle(
    farmToggleCard, "AUTO SPIN",
    function() return AUTO_SPIN end,
    function(value)
        AUTO_SPIN = value
    end
)

local farmActions = makeCard(pages.Farming, 110)

local bringButton = makeButton(
    farmActions, "TP BRING FOOD",
    UDim2.fromOffset(10, 10),
    UDim2.new(0.48, -12, 0, 40),
    function()
        teleport(BRING_FOOD)
    end
)
bringButton.BackgroundColor3 = PURPLE_DARK

local nextFruitButton = makeButton(
    farmActions, "TP NEXT FRUIT",
    UDim2.new(0.5, 2, 0, 10),
    UDim2.new(0.48, -12, 0, 40),
    function()
        refreshFruits()
        local fruit = getNextFruit()
        local pos = getPosition(fruit)
        if pos then teleport(pos) end
    end
)
nextFruitButton.BackgroundColor3 = ORANGE

makeLabel(
    farmActions, "Spin Delay: 2 giây",
    UDim2.new(1, -20, 0, 25),
    UDim2.fromOffset(12, 62), 12, MUTED
)

--==================================================
-- ESP PAGE
--==================================================

local espCard = makeCard(pages.ESP, 300)

makeLabel(
    espCard, "◎  ESP",
    UDim2.new(1, -24, 0, 35),
    UDim2.fromOffset(16, 10), 21, PURPLE
)

makeLabel(
    espCard, "Chọn loại ESP bạn muốn hiển thị",
    UDim2.new(1, -24, 0, 24),
    UDim2.fromOffset(16, 44), 12, MUTED
)

local espStatus = makeLabel(
    espCard, "Đang tắt ESP",
    UDim2.new(1, -24, 0, 22),
    UDim2.fromOffset(16, 260), 12, MUTED
)

local espOptions = {
    {name = "Người chơi", mode = "PLAYER"},
    {name = "FeastFruit", mode = "FRUIT"},
    {name = "Orb", mode = "ORB"}
}

local espButtons = {}

local function clearESP()
    for _, obj in ipairs(ESP_FOLDER:GetChildren()) do
        obj:Destroy()
    end
end

local function setESP(mode)
    if ESP_MODE == mode then
        ESP_MODE = "OFF"
    else
        ESP_MODE = mode
    end

    clearESP()

    for _, data in ipairs(espOptions) do
        local button = espButtons[data.mode]

        if button then
            local selected = ESP_MODE == data.mode
            button.BackgroundColor3 = selected and PURPLE_DARK or BUTTON
            button.Text = (selected and "✓  " or "○  ") .. data.name
        end
    end

    espStatus.Text = ESP_MODE == "OFF"
        and "Đang tắt ESP"
        or "Đang bật: " .. ESP_MODE
end

for index, data in ipairs(espOptions) do
    local button = makeButton(
        espCard,
        "○  " .. data.name,
        UDim2.fromOffset(14, 82 + (index - 1) * 54),
        UDim2.new(1, -28, 0, 44),
        function()
            setESP(data.mode)
        end
    )

    espButtons[data.mode] = button
end

makeLabel(
    espCard, "Chỉ hiển thị 1 loại ESP cùng lúc.",
    UDim2.new(1, -24, 0, 22),
    UDim2.fromOffset(16, 220), 11, MUTED
)

--==================================================
-- ESP REAL SIZE V4.16
--==================================================

local function findAdornee(obj)
    if not obj then return nil end

    if obj:IsA("BasePart") then
        return obj
    end

    if obj:IsA("Model") then
        return obj:FindFirstChild("HumanoidRootPart")
            or obj.PrimaryPart
            or obj:FindFirstChildWhichIsA("BasePart", true)
    end

    return obj:FindFirstChildWhichIsA("BasePart", true)
end

local function getObjectBounds(obj, adornee)
    if obj:IsA("BasePart") then
        return obj.CFrame, obj.Size
    end

    if obj:IsA("Model") then
        local ok, boxCF, boxSize = pcall(function()
            return obj:GetBoundingBox()
        end)

        if ok and boxCF and boxSize then
            return boxCF, boxSize
        end
    end

    if adornee then
        return adornee.CFrame, adornee.Size
    end

    return nil, nil
end

local function makeESPBox(obj, titleText, color)
    if not obj or not obj.Parent then return end

    local adornee = findAdornee(obj)
    if not adornee then return end

    local boxCF, boxSize = getObjectBounds(obj, adornee)
    if not boxCF or not boxSize then return end

    -- Khung 3D theo kích thước thật của mục tiêu
    local box = Instance.new("BoxHandleAdornment")
    box.Name = "ESP_3D_Box"
    box.Adornee = adornee
    box.AlwaysOnTop = true
    box.ZIndex = 10
    box.Transparency = 0.25
    box.Color3 = color
    box.Size = boxSize + Vector3.new(0.08, 0.08, 0.08)
    box.CFrame = adornee.CFrame:ToObjectSpace(boxCF)
    box.Parent = ESP_FOLDER

    -- Nhãn nhỏ phía trên mục tiêu
    local billboard = Instance.new("BillboardGui")
    billboard.Name = "ESP_Label"
    billboard.Adornee = adornee
    billboard.AlwaysOnTop = true
    billboard.LightInfluence = 0
    billboard.Size = UDim2.fromOffset(135, 22)
    billboard.StudsOffset = Vector3.new(0, boxSize.Y / 2 + 0.45, 0)
    billboard.Parent = ESP_FOLDER

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 1, 0)
    label.BackgroundTransparency = 1
    label.Text = titleText
    label.TextColor3 = color
    label.TextStrokeTransparency = 0
    label.Font = Enum.Font.GothamBold
    label.TextSize = 12
    label.TextScaled = false
    label.Parent = billboard
end

local function updateESP()
    clearESP()

    if ESP_MODE == "OFF" then return end

    local myRoot = getRoot()
    if not myRoot then return end

    if ESP_MODE == "PLAYER" then
        for _, target in ipairs(Players:GetPlayers()) do
            if target ~= player then
                local character = target.Character
                local root = getRoot(target)
                local humanoid = character
                    and character:FindFirstChildOfClass("Humanoid")

                if character and root and humanoid and humanoid.Health > 0 then
                    local distance = math.floor(
                        (myRoot.Position - root.Position).Magnitude + 0.5
                    )

                    makeESPBox(
                        character,
                        target.DisplayName .. " (" .. distance .. "m)",
                        PURPLE
                    )
                end
            end
        end

    elseif ESP_MODE == "FRUIT" then
        local folder = getFruitFolder()

        if folder then
            for _, obj in ipairs(folder:GetChildren()) do
                if obj.Name == "FeastFruit" then
                    makeESPBox(obj, "FeastFruit", YELLOW)
                end
            end
        end

    elseif ESP_MODE == "ORB" then
        local folder = getOrbFolder()

        if folder then
            for _, obj in ipairs(folder:GetChildren()) do
                makeESPBox(obj, "Orb", CYAN)
            end
        end
    end
end

--==================================================
-- TELEPORT PLAYER PAGE
--==================================================

local playerListCard = makeCard(pages.Teleport, 340)

makeLabel(
    playerListCard, "Danh sách người chơi",
    UDim2.new(1, -20, 0, 30),
    UDim2.fromOffset(12, 8), 16, WHITE
)

local selectedPlayer = nil
local playerButtons = {}

local playerList = Instance.new("ScrollingFrame")
playerList.Size = UDim2.new(1, -20, 1, -95)
playerList.Position = UDim2.fromOffset(10, 45)
playerList.BackgroundColor3 = BG
playerList.BorderSizePixel = 0
playerList.ScrollBarThickness = 4
playerList.ScrollBarImageColor3 = PURPLE
playerList.ScrollingEnabled = true
playerList.Active = true
playerList.AutomaticCanvasSize = Enum.AutomaticSize.Y
playerList.CanvasSize = UDim2.new(0, 0, 0, 0)
playerList.Parent = playerListCard
makeCorner(playerList, 10)

local playerLayout = Instance.new("UIListLayout")
playerLayout.Padding = UDim.new(0, 5)
playerLayout.Parent = playerList

local playerPadding = Instance.new("UIPadding")
playerPadding.PaddingTop = UDim.new(0, 6)
playerPadding.PaddingLeft = UDim.new(0, 6)
playerPadding.PaddingRight = UDim.new(0, 6)
playerPadding.Parent = playerList

local selectedLabel = makeLabel(
    playerListCard, "Chưa chọn người chơi",
    UDim2.new(1, -120, 0, 28),
    UDim2.new(0, 12, 1, -40), 12, MUTED
)

local function clearPlayerButtons()
    for _, button in ipairs(playerButtons) do
        button:Destroy()
    end

    table.clear(playerButtons)
end

local function refreshPlayerList()
    clearPlayerButtons()

    for _, target in ipairs(Players:GetPlayers()) do
        if target ~= player then
            local button

            button = makeButton(
                playerList,
                target.DisplayName .. "  @" .. target.Name,
                UDim2.new(),
                UDim2.new(1, -4, 0, 42),
                function()
                    selectedPlayer = target
                    selectedLabel.Text = "Đã chọn: " .. target.DisplayName

                    for _, otherButton in ipairs(playerButtons) do
                        otherButton.BackgroundColor3 = BUTTON
                    end

                    button.BackgroundColor3 = PURPLE_DARK
                end
            )

            button.TextXAlignment = Enum.TextXAlignment.Left
            table.insert(playerButtons, button)
        end
    end
end

local refreshPlayersButton = makeButton(
    playerListCard, "↻ Làm mới",
    UDim2.new(1, -105, 1, -43),
    UDim2.fromOffset(92, 30),
    refreshPlayerList
)
refreshPlayersButton.BackgroundColor3 = PURPLE_DARK

local teleportCard = makeCard(pages.Teleport, 125)

makeLabel(
    teleportCard, "TP PLAYER",
    UDim2.new(1, -20, 0, 25),
    UDim2.fromOffset(12, 8), 16, PURPLE
)

local teleportPlayerButton = makeButton(
    teleportCard, "➤  TELEPORT ĐẾN NGƯỜI CHƠI",
    UDim2.fromOffset(10, 42),
    UDim2.new(1, -20, 0, 48),
    function()
        if not selectedPlayer or not selectedPlayer.Parent then
            selectedLabel.Text = "Người chơi không còn trong server"
            return
        end

        local targetRoot = getRoot(selectedPlayer)
        local myRoot = getRoot()

        if targetRoot and myRoot then
            myRoot.CFrame = targetRoot.CFrame
            selectedLabel.Text = "Đã TP đến: " .. selectedPlayer.DisplayName
        else
            selectedLabel.Text = "Không tìm thấy nhân vật"
        end
    end
)
teleportPlayerButton.BackgroundColor3 = PURPLE_DARK

Players.PlayerAdded:Connect(function()
    task.delay(1, refreshPlayerList)
end)

Players.PlayerRemoving:Connect(function(target)
    if selectedPlayer == target then
        selectedPlayer = nil
        selectedLabel.Text = "Người chơi đã rời server"
    end

    task.delay(0.2, refreshPlayerList)
end)

refreshPlayerList()

--==================================================
-- SETTINGS PAGE
--==================================================

local settingsCard = makeCard(pages.Settings, 300)

makeLabel(
    settingsCard, "CÀI ĐẶT",
    UDim2.new(1, -20, 0, 30),
    UDim2.fromOffset(12, 10), 18, PURPLE
)

local monitorButton

monitorButton = makeButton(
    settingsCard, "FPS + PICKUP MONITOR  [TẮT]",
    UDim2.fromOffset(10, 52),
    UDim2.new(1, -20, 0, 42),
    function()
        MONITOR_ENABLED = not MONITOR_ENABLED

        monitorButton.Text = "FPS + PICKUP MONITOR  "
            .. (MONITOR_ENABLED and "[BẬT]" or "[TẮT]")

        monitorButton.BackgroundColor3 =
            MONITOR_ENABLED and PURPLE_DARK or BUTTON
    end
)

local antiAfkButton

antiAfkButton = makeButton(
    settingsCard, "ANTI-AFK  [BẬT]",
    UDim2.fromOffset(10, 102),
    UDim2.new(1, -20, 0, 42),
    function()
        ANTI_AFK_ENABLED = not ANTI_AFK_ENABLED
        lastAntiAfk = os.clock()

        antiAfkButton.Text = "ANTI-AFK  "
            .. (ANTI_AFK_ENABLED and "[BẬT]" or "[TẮT]")

        antiAfkButton.BackgroundColor3 =
            ANTI_AFK_ENABLED and PURPLE_DARK or BUTTON
    end
)
antiAfkButton.BackgroundColor3 = PURPLE_DARK

local antiAfkLabel = makeLabel(
    settingsCard, "Anti-AFK: Đang khởi động...",
    UDim2.new(1, -20, 0, 22),
    UDim2.fromOffset(12, 152), 12, GREEN
)

local rejoinButton = makeButton(
    settingsCard, "REJOIN SERVER",
    UDim2.fromOffset(10, 184),
    UDim2.new(1, -20, 0, 42),
    function()
        pcall(function()
            TeleportService:Teleport(game.PlaceId, player)
        end)
    end
)
rejoinButton.BackgroundColor3 = ORANGE

--==================================================
-- AVATAR SETTINGS
--==================================================

local avatarCard = makeCard(pages.Settings, 190)

makeLabel(
    avatarCard, "AVATAR IMAGE ID",
    UDim2.new(1, -20, 0, 25),
    UDim2.fromOffset(12, 8), 15, PURPLE
)

local idBox = Instance.new("TextBox")
idBox.Size = UDim2.new(1, -20, 0, 38)
idBox.Position = UDim2.fromOffset(10, 42)
idBox.BackgroundColor3 = BG
idBox.TextColor3 = WHITE
idBox.PlaceholderText = "Nhập ID ảnh..."
idBox.Text = defaultAvatarID:gsub("rbxassetid://", "")
idBox.Font = Enum.Font.Gotham
idBox.TextSize = 13
idBox.ClearTextOnFocus = false
idBox.Parent = avatarCard
makeCorner(idBox, 8)

local avatarStatus = makeLabel(
    avatarCard, "Chưa kiểm tra",
    UDim2.new(1, -20, 0, 22),
    UDim2.fromOffset(12, 85), 11, MUTED
)

local avatarButton

local applyAvatarButton = makeButton(
    avatarCard, "KIỂM TRA & ÁP DỤNG",
    UDim2.fromOffset(10, 115),
    UDim2.new(1, -20, 0, 40),
    function()
        local id = idBox.Text:gsub("%D", "")

        if id == "" then
            avatarStatus.Text = "ID không hợp lệ"
            avatarStatus.TextColor3 = RED
            return
        end

        local url = "rbxassetid://" .. id
        avatarStatus.Text = "Đang kiểm tra..."
        avatarStatus.TextColor3 = YELLOW

        task.spawn(function()
            local ok = pcall(function()
                ContentProvider:PreloadAsync({url})
            end)

            if ok then
                currentAvatarID = url
                avatarStatus.Text = "Đã áp dụng ID"
                avatarStatus.TextColor3 = GREEN

                if avatarButton then
                    avatarButton.Image = url
                end
            else
                avatarStatus.Text = "Không tải được ảnh"
                avatarStatus.TextColor3 = RED
            end
        end)
    end
)
applyAvatarButton.BackgroundColor3 = PURPLE_DARK

--==================================================
-- AVATAR BUTTON
--==================================================

avatarButton = Instance.new("ImageButton")
avatarButton.Name = "AvatarButton"
avatarButton.Size = UDim2.fromOffset(62, 62)
avatarButton.Position = UDim2.new(0, 18, 0.45, 0)
avatarButton.BackgroundColor3 = PANEL
avatarButton.BorderSizePixel = 0
avatarButton.Image = currentAvatarID
avatarButton.ScaleType = Enum.ScaleType.Crop
avatarButton.Visible = false
avatarButton.Active = true
avatarButton.Parent = gui
makeCorner(avatarButton, 100)
makeStroke(avatarButton, PURPLE, 3)

local savedMenuPosition = main.Position
local minimized = false

local function minimizeMenu()
    if minimized then return end

    savedMenuPosition = main.Position
    main.Visible = false
    avatarButton.Visible = true
    minimized = true
end

local function restoreMenu()
    if not minimized then return end

    main.Position = savedMenuPosition
    main.Visible = true
    avatarButton.Visible = false
    minimized = false
end

minimize.MouseButton1Click:Connect(minimizeMenu)
avatarButton.MouseButton1Click:Connect(restoreMenu)

-- Avatar drag
local avatarDragging = false
local avatarDragStart
local avatarStartPosition

avatarButton.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then

        avatarDragging = true
        avatarDragStart = input.Position
        avatarStartPosition = avatarButton.Position
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if avatarDragging
        and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then

        local delta = input.Position - avatarDragStart

        avatarButton.Position = UDim2.new(
            avatarStartPosition.X.Scale,
            avatarStartPosition.X.Offset + delta.X,
            avatarStartPosition.Y.Scale,
            avatarStartPosition.Y.Offset + delta.Y
        )
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        avatarDragging = false
    end
end)

--==================================================
-- FPS MONITOR
--==================================================

local fpsValue = 0
local fpsFrames = 0
local fpsLastUpdate = os.clock()

local eventSamples = {}
local orbSamples = {}
local eventTracking = {}
local orbTracking = {}

local function addSample(list, value)
    table.insert(list, value)

    while #list > 10 do
        table.remove(list, 1)
    end
end

local function getAverage(list)
    if #list == 0 then return nil end

    local total = 0

    for _, value in ipairs(list) do
        total += value
    end

    return total / #list
end

local function trackPickup(trackTable, obj)
    if obj and not trackTable[obj] then
        trackTable[obj] = os.clock()
    end
end

local function updateTracking(trackTable, sampleList)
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

RunService.RenderStepped:Connect(function()
    fpsFrames += 1

    local now = os.clock()

    if now - fpsLastUpdate >= 1 then
        fpsValue = fpsFrames / (now - fpsLastUpdate)
        fpsFrames = 0
        fpsLastUpdate = now
    end
end)

local monitorText = Instance.new("TextLabel")
monitorText.Name = "PickupMonitor"
monitorText.Size = UDim2.fromOffset(240, 65)
monitorText.Position = UDim2.new(0, 12, 1, -110)
monitorText.BackgroundTransparency = 1
monitorText.TextColor3 = WHITE
monitorText.Font = Enum.Font.GothamBold
monitorText.TextSize = 13
monitorText.TextXAlignment = Enum.TextXAlignment.Left
monitorText.TextYAlignment = Enum.TextYAlignment.Top
monitorText.RichText = true
monitorText.Visible = false
monitorText.ZIndex = 100
monitorText.Parent = gui

local function formatAverage(list)
    local avg = getAverage(list)
    return avg and string.format("%.2fs", avg) or "--"
end

--==================================================
-- POLL DATA
--==================================================

task.spawn(function()
    while gui.Parent do
        local value = readBagFood()

        if value ~= nil then
            cachedBag = value
        end

        task.wait(0.1)
    end
end)

task.spawn(function()
    while gui.Parent do
        local value = readFeast()

        if value ~= nil then
            cachedFeast = value
        end

        task.wait(0.2)
    end
end)

--==================================================
-- ANTI AFK LOOP
--==================================================

task.spawn(function()
    while gui.Parent do
        if ANTI_AFK_ENABLED
            and os.clock() - lastAntiAfk >= ANTI_AFK_DELAY then

            antiAfkTick()
            lastAntiAfk = os.clock()
        end

        antiAfkLabel.Text = "Anti-AFK: " .. antiAfkStatus
        antiAfkLabel.TextColor3 =
            ANTI_AFK_ENABLED and GREEN or RED

        task.wait(0.5)
    end
end)

--==================================================
-- MONITOR LOOP
--==================================================

task.spawn(function()
    while gui.Parent do
        updateTracking(eventTracking, eventSamples)
        updateTracking(orbTracking, orbSamples)

        monitorText.Visible = MONITOR_ENABLED

        if MONITOR_ENABLED then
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
        end

        task.wait(0.1)
    end
end)

--==================================================
-- ESP LOOP
--==================================================

task.spawn(function()
    while gui.Parent do
        if ESP_MODE ~= "OFF"
            and os.clock() - lastESPRefresh >= ESP_REFRESH then

            updateESP()
            lastESPRefresh = os.clock()
        end

        task.wait(0.1)
    end
end)

--==================================================
-- COUNTER LOOP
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
-- AUTO EAT
--==================================================

task.spawn(function()
    while gui.Parent do
        if AUTO_EAT and os.clock() - lastEat >= EAT_DELAY then
            for _, prompt in ipairs(workspace:GetDescendants()) do
                if prompt:IsA("ProximityPrompt") then
                    local action = (prompt.ActionText or ""):lower()
                    local object = (prompt.ObjectText or ""):lower()

                    if action == "eat" and object:find("feast") then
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

            if spin and spin:IsA("GuiButton")
                and spin.Visible and spin.Active then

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
-- AUTO EXP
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
                    elapsed, COLLECT_TIME
                )

                if elapsed >= COLLECT_TIME then
                    CYCLE_STATE = "WAIT"
                    stateStart = now

                elseif now - lastFruitTeleport >= FRUIT_DELAY then
                    refreshFruits()

                    local fruit = getNextFruit()
                    local pos = getPosition(fruit)

                    if pos then
                        teleport(pos)
                        trackPickup(eventTracking, fruit)
                        lastFruitTeleport = now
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
                    elapsed, WAIT_BRING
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

--==================================================
-- CHARACTER RESPAWN
--==================================================

player.CharacterAdded:Connect(function()
    task.wait(1)
    resetFruitCycle()
    clearESP()

    if AUTO_FARM then
        CYCLE_STATE = "IDLE"
        stateStart = os.clock()
    end
end)

log("FEASTFRUIT SIMPLE V4.16 READY")
