--==================================================
-- FEASTFRUIT HUB V14.12.6 BLACK CHILL - STABILITY FIX
-- TRAIT AUTO SELECT + OUTLINE ESP + MOBILE UI
--==================================================
-- Base: V14.12.5 BLACK CHILL + TRAIT AUTO SELECT
-- Fixes: music scope, cached world scans, trait retry state, safe cleanup
--==================================================

local Players = game:GetService("Players")
local player = Players.LocalPlayer
local PlayerGui = player:WaitForChild("PlayerGui")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local ContentProvider = game:GetService("ContentProvider")
local TeleportService = game:GetService("TeleportService")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local BRING_FOOD = Vector3.new(443.25, 5.20, 97.34)
local DEFAULT_AVATAR_ID = "rbxassetid://89808666754400"
local currentAvatarID = DEFAULT_AVATAR_ID
local musicSound = nil
local AUTO_FARM, AUTO_EXP, AUTO_EAT, AUTO_SPIN = false, false, false, false
local ANTI_AFK_ENABLED, MONITOR_ENABLED = true, false
local COLLECT_TIME, FRUIT_DELAY = 6, 0.5
local WAIT_AFTER, WAIT_BRING = 1, 12
local EAT_DELAY, SPIN_DELAY = 0.6, 3
local ANTI_AFK_DELAY, ORB_DELAY = 30, 0.06
local ESP_REFRESH, PROMPT_REFRESH = 1.25, 2.5
local CYCLE_STATE, stateStart = "IDLE", os.clock()
local lastFruitTeleport, lastEat, lastSpin = 0, 0, 0
local lastAntiAfk, lastOrbTeleport = os.clock(), 0
local antiAfkStatus = "Not started"
local cachedBag, cachedFeast = nil, nil
local fruitQueue, visitedFruits = {}, {}
local lastFruit = nil
local fruitFolderCache, fruitFolderCacheTime = nil, 0
local orbCache, orbCacheTime = {}, 0
local promptCache, promptCacheTime = {}, 0
local ESP_MODE = "OFF"
local ESP_FOLDER_NAME = "FeastFruit_ESP_V14_12_5"
local espEntries = {}
local eventTracking, orbTracking = {}, {}
local eventSamples, orbSamples = {}, {}
local BG = Color3.fromRGB(5, 5, 6)
local PANEL = Color3.fromRGB(12, 12, 13)
local CARD = Color3.fromRGB(20, 20, 21)
local BUTTON = Color3.fromRGB(48, 83, 112)
local PURPLE = Color3.fromRGB(225, 235, 242)
local PURPLE_DARK = Color3.fromRGB(35, 112, 145)
local GREEN = Color3.fromRGB(90, 205, 135)
local RED = Color3.fromRGB(235, 95, 100)
local WHITE = Color3.fromRGB(248, 250, 252)
local MUTED = Color3.fromRGB(165, 178, 190)
local YELLOW = Color3.fromRGB(255, 205, 95)
local CYAN = Color3.fromRGB(90, 205, 225)
local ORANGE = Color3.fromRGB(225, 145, 65)
local BACKGROUND_IMAGE_ID = "rbxassetid://78906989853668"
local backgroundImage, splashImage
for _, name in ipairs({
    "FeastFruitSimple", "FeastFruitV14_0",
    "FeastFruit_ESP_V14_8", "FeastFruit_ESP_V14_9", "FeastFruit_ESP_V14_12_5", "FeastFruit_ESP_V16",
    "FeastFruit_ESP_V17"
}) do
    local old = PlayerGui:FindFirstChild(name)
    if old then old:Destroy() end
end
local oldWorldESP = workspace:FindFirstChild(ESP_FOLDER_NAME)
if oldWorldESP then oldWorldESP:Destroy() end
local ESP_FOLDER = Instance.new("Folder")
ESP_FOLDER.Name = ESP_FOLDER_NAME
ESP_FOLDER.Parent = workspace
local function log(...)
    print("[FEASTFRUIT V14.12.6]", ...)
end
local function getRoot(plr)
    plr = plr or player
    local char = plr.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end
local function getPosition(obj)
    if not obj then return nil end
    if obj:IsA("BasePart") then return obj.Position end
    if obj:IsA("Model") then
        local ok, cf = pcall(function() return obj:GetPivot() end)
        if ok and cf then return cf.Position end
    end
    local part = obj:FindFirstChildWhichIsA("BasePart", true)
    return part and part.Position
end
local function teleport(pos)
    local root = getRoot()
    if root and pos then
        root.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
        return true
    end
    return false
end
local function getText(obj)
    if not obj then return nil end
    local ok, value = pcall(function() return obj.Text end)
    if ok and type(value) == "string" then return value end
end
local function parseFood(value)
    if not value then return nil end
    local n = value:match("(%d+)%s*/%s*10")
    return n and math.clamp(tonumber(n), 0, 10) or nil
end
local function makeCorner(obj, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 10)
    c.Parent = obj
    return c
end
local function makeStroke(obj, color, thickness)
    local s = Instance.new("UIStroke")
    s.Color = color or PURPLE
    s.Thickness = thickness or 1.5
    s.Parent = obj
    return s
end
local function makeLabel(parent, text, size, position, textSize, color)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Size, l.Position = size, position
    l.Text, l.TextColor3 = text, color or WHITE
    l.Font, l.TextSize = Enum.Font.GothamBold, textSize or 13
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Parent = parent
    return l
end
local function makeButton(parent, text, position, size, callback)
    local b = Instance.new("TextButton")
    b.Size, b.Position = size, position
    b.BackgroundColor3 = BUTTON
    b.BorderSizePixel = 0
    b.Text, b.TextColor3 = text, WHITE
    b.Font, b.TextSize = Enum.Font.GothamBold, 13
    b.AutoButtonColor = false
    b.Parent = parent
    makeCorner(b, 10)
    local hoverOriginalColor
    b.MouseEnter:Connect(function()
        hoverOriginalColor = b.BackgroundColor3
        b.BackgroundColor3 = Color3.fromRGB(66, 112, 148)
    end)
    b.MouseLeave:Connect(function()
        if hoverOriginalColor then
            b.BackgroundColor3 = hoverOriginalColor
            hoverOriginalColor = nil
        end
    end)
    if callback then b.MouseButton1Click:Connect(callback) end
    return b
end
local function makePage(parent)
    local page = Instance.new("ScrollingFrame")
    page.Size = UDim2.new(1, -16, 1, -16)
    page.Position = UDim2.fromOffset(8, 8)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.ScrollBarThickness = 5
    page.ScrollBarImageColor3 = MUTED
    page.ScrollingDirection = Enum.ScrollingDirection.Y
    page.ScrollingEnabled, page.Active = true, true
    page.ClipsDescendants = true
    page.AutomaticCanvasSize = Enum.AutomaticSize.None
    page.CanvasSize = UDim2.new(0, 0, 0, 0)
    page.Parent = parent
    local padding = Instance.new("UIPadding")
    padding.PaddingTop = UDim.new(0, 2)
    padding.PaddingBottom = UDim.new(0, 16)
    padding.PaddingLeft = UDim.new(0, 2)
    padding.PaddingRight = UDim.new(0, 2)
    padding.Parent = page
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 10)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = page
    local function updateCanvas()
        page.CanvasSize = UDim2.new(0, 0, 0,
            math.ceil(layout.AbsoluteContentSize.Y + padding.PaddingTop.Offset
                + padding.PaddingBottom.Offset + 8))
    end
    layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateCanvas)
    page:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateCanvas)
    task.defer(updateCanvas)
    return page
end
local function makeCard(parent, height)
    local c = Instance.new("Frame")
    c.Size = UDim2.new(1, -4, 0, height)
    c.BackgroundColor3 = CARD
    c.BackgroundTransparency = 0.12
    c.BorderSizePixel = 0
    c.Parent = parent
    makeCorner(c, 12)
    return c
end
local function addSample(list, value)
    table.insert(list, value)
    while #list > 10 do table.remove(list, 1) end
end
local function average(list)
    if #list == 0 then return nil end
    local sum = 0
    for _, n in ipairs(list) do sum += n end
    return sum / #list
end
local function formatAverage(list)
    local a = average(list)
    return a and string.format("%.2fs", a) or "--"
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
            local p = obj.Parent
            local objectText = p and p:FindFirstChild("ObjectText")
            if getText(objectText) == "The Feast" then
                local n = parseFood(getText(obj))
                if n ~= nil then return n end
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
local function scanFruits()
    table.clear(fruitQueue)
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name == "FeastFruit"
            and (obj:IsA("BasePart") or obj:IsA("Model")) then
            table.insert(fruitQueue, obj)
        end
    end
end
local function refreshFruits(force)
    local now = os.clock()
    if force or now - fruitFolderCacheTime >= 5 then
        scanFruits()
        fruitFolderCacheTime = now
    end
    for i = #fruitQueue, 1, -1 do
        local obj = fruitQueue[i]
        if not obj or not obj:IsDescendantOf(workspace) then
            table.remove(fruitQueue, i)
            visitedFruits[obj] = nil
        end
    end
end
local function getNextFruit()
    refreshFruits()
    local choices = {}
    for _, obj in ipairs(fruitQueue) do
        if obj and obj.Parent and not visitedFruits[obj] and obj ~= lastFruit then
            table.insert(choices, obj)
        end
    end
    if #choices == 0 then
        table.clear(visitedFruits)
        for _, obj in ipairs(fruitQueue) do
            if obj and obj.Parent and obj ~= lastFruit then
                table.insert(choices, obj)
            end
        end
    end
    if #choices == 0 then return nil end
    local chosen = choices[math.random(1, #choices)]
    visitedFruits[chosen] = true
    lastFruit = chosen
    return chosen
end
local function resetFruitCycle()
    table.clear(visitedFruits)
    table.clear(fruitQueue)
    lastFruit = nil
    scanFruits()
    fruitFolderCacheTime = os.clock()
end
local function refreshOrbCache(force)
    if not force and os.clock() - orbCacheTime < 5 then
        return orbCache
    end
    orbCacheTime = os.clock()
    table.clear(orbCache)
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("BasePart")
            and string.find(string.lower(obj.Name), "orb", 1, true) then
            table.insert(orbCache, obj)
        end
    end
    return orbCache
end
local function getClosestOrb()
    local root = getRoot()
    if not root then return nil end
    local best, bestDistance = nil, math.huge
    for _, orb in ipairs(refreshOrbCache()) do
        if orb and orb:IsDescendantOf(workspace) then
            local d = (root.Position - orb.Position).Magnitude
            if d < bestDistance then
                best, bestDistance = orb, d
            end
        end
    end
    return best
end
local function farmOneOrb()
    local orb = getClosestOrb()
    if orb then
        teleport(orb.Position)
        return orb
    end
end
local function refreshPromptCache()
    table.clear(promptCache)
    promptCacheTime = os.clock()
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("ProximityPrompt") then
            local action = string.lower(obj.ActionText or "")
            local objectText = string.lower(obj.ObjectText or "")
            local parentName = string.lower(obj.Parent and obj.Parent.Name or "")
            table.insert(promptCache, {
                prompt = obj,
                text = action .. " | " .. objectText .. " | " .. parentName
            })
        end
    end
end
local function getPromptsMatching(patterns)
    if os.clock() - promptCacheTime > PROMPT_REFRESH then
        refreshPromptCache()
    end
    local out = {}
    for _, entry in ipairs(promptCache) do
        local p = entry.prompt
        if p and p.Parent and p.Enabled then
            for _, pat in ipairs(patterns) do
                if string.find(entry.text, pat, 1, true) then
                    table.insert(out, p)
                    break
                end
            end
        end
    end
    return out
end
local function activatePrompt(prompt)
    if not prompt or not prompt.Parent or not prompt.Enabled then return false end
    local root = getRoot()
    local parent = prompt.Parent
    local part = parent:IsA("Attachment") and parent.Parent or parent
    if not root or not part or not part:IsA("BasePart") then return false end
    if (root.Position - part.Position).Magnitude > prompt.MaxActivationDistance then
        return false
    end
    local env = (getgenv and getgenv()) or _G
    if type(env.fireproximityprompt) == "function" then
        return pcall(env.fireproximityprompt, prompt)
    end
    return false
end
local function getSpinButton()
    local feastSpin = PlayerGui:FindFirstChild("FeastSpin")
    local voidSpin = feastSpin and feastSpin:FindFirstChild("VoidSpin", true)
    local wheel = voidSpin and voidSpin:FindFirstChild("SpinWheel", true)
    return wheel and wheel:FindFirstChild("SpinButton", true)
end
local gui = Instance.new("ScreenGui")
gui.Name = "FeastFruitSimple"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 50
gui.Parent = PlayerGui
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
makeStroke(main, Color3.fromRGB(85, 85, 88), 1.2)
backgroundImage = Instance.new("ImageLabel")
backgroundImage.Name = "BlackChillBackground"
backgroundImage.Size = UDim2.fromScale(1, 1)
backgroundImage.Position = UDim2.fromScale(0, 0)
backgroundImage.BackgroundColor3 = BG
backgroundImage.BackgroundTransparency = 0
backgroundImage.Image = BACKGROUND_IMAGE_ID
backgroundImage.ImageTransparency = 0.06
backgroundImage.ScaleType = Enum.ScaleType.Crop
backgroundImage.ZIndex = 0
backgroundImage.Parent = main
makeCorner(backgroundImage, 18)
local backgroundShade = Instance.new("Frame")
backgroundShade.Name = "BackgroundShade"
backgroundShade.Size = UDim2.fromScale(1, 1)
backgroundShade.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
backgroundShade.BackgroundTransparency = 0.72
backgroundShade.BorderSizePixel = 0
backgroundShade.ZIndex = 0
backgroundShade.Parent = main
makeCorner(backgroundShade, 18)
local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 76)
header.BackgroundColor3 = Color3.fromRGB(8, 8, 9)
header.BackgroundTransparency = 0.32
header.BorderSizePixel = 0
header.Active = true
header.Parent = main
makeCorner(header, 16)
makeLabel(header, "â™›", UDim2.fromOffset(55, 55), UDim2.fromOffset(18, 8), 42, WHITE)
makeLabel(header, "FEASTFRUIT HUB V14.12.6", UDim2.new(1, -170, 0, 34), UDim2.fromOffset(78, 10), menuWidth < 450 and 15 or 21, WHITE)
makeLabel(header, "BLACK CHILL â€¢ Good Vibes Only", UDim2.new(1, -170, 0, 22), UDim2.fromOffset(80, 43), 10, MUTED)
local searchBox = Instance.new("TextBox")
searchBox.Name = "FunctionSearch"
searchBox.Size = UDim2.new(0, math.clamp(menuWidth * 0.22, 88, 190), 0, 38)
searchBox.Position = UDim2.new(1, -205 - searchBox.Size.X.Offset, 0, 18)
searchBox.Visible = menuWidth >= 560
searchBox.BackgroundColor3 = BUTTON
searchBox.BackgroundTransparency = 0.08
searchBox.BorderSizePixel = 0
searchBox.Text = ""
searchBox.PlaceholderText = "âŒ•  Search"
searchBox.PlaceholderColor3 = MUTED
searchBox.TextColor3 = WHITE
searchBox.Font = Enum.Font.Gotham
searchBox.TextSize = 12
searchBox.ClearTextOnFocus = false
searchBox.Parent = header
makeCorner(searchBox, 12)
makeStroke(searchBox, Color3.fromRGB(65,65,67), 1)
local minimize = makeButton(header, "âˆ’", UDim2.new(1, -105, 0, 14),
    UDim2.fromOffset(40, 42), nil)
minimize.TextSize = 25
local closeBtn = makeButton(header, "Ă—", UDim2.new(1, -55, 0, 14),
    UDim2.fromOffset(40, 42), function()
        if musicSound then pcall(function() musicSound:Stop() end) end
        gui:Destroy()
        ESP_FOLDER:Destroy()
    end)
closeBtn.TextSize = 24
local dragging, dragStart, startPosition = false, nil, nil
header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        local x = input.Position.X
        local buttonArea = header.AbsolutePosition.X + header.AbsoluteSize.X - 115
        if x >= buttonArea then return end
        dragging, dragStart, startPosition = true, input.Position, main.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        main.Position = UDim2.new(startPosition.X.Scale,
            startPosition.X.Offset + delta.X,
            startPosition.Y.Scale, startPosition.Y.Offset + delta.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)
local body = Instance.new("Frame")
body.Size = UDim2.new(1, 0, 1, -76)
body.Position = UDim2.fromOffset(0, 76)
body.BackgroundTransparency = 1
body.Parent = main
local sidebarWidth = math.clamp(menuWidth * 0.23, 105, 190)
local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, sidebarWidth, 1, 0)
sidebar.BackgroundColor3 = Color3.fromRGB(7, 7, 8)
sidebar.BackgroundTransparency = 0.30
sidebar.BorderSizePixel = 0
sidebar.ClipsDescendants = true
sidebar.Parent = body
local content = Instance.new("Frame")
content.Size = UDim2.new(1, -sidebarWidth, 1, 0)
content.Position = UDim2.fromOffset(sidebarWidth, 0)
content.BackgroundTransparency = 1
content.ClipsDescendants = true
content.Parent = body
local profileAvatar = Instance.new("ImageLabel")
profileAvatar.Name = "FixedAvatar"
profileAvatar.Size = UDim2.fromOffset(54, 54)
profileAvatar.Position = UDim2.fromOffset(13, 10)
profileAvatar.BackgroundColor3 = BUTTON
profileAvatar.Image = DEFAULT_AVATAR_ID
profileAvatar.ScaleType = Enum.ScaleType.Crop
profileAvatar.Parent = sidebar
makeCorner(profileAvatar, 100)
makeStroke(profileAvatar, Color3.fromRGB(125,125,128), 1.5)
makeLabel(sidebar, "bekendzggg", UDim2.new(1, -78, 0, 25), UDim2.fromOffset(76, 15), 13, WHITE)
makeLabel(sidebar, "V14.12.6 â€¢ BLACK CHILL", UDim2.new(1, -78, 0, 20), UDim2.fromOffset(76, 39), 9, MUTED)
local sideScroll = Instance.new("ScrollingFrame")
sideScroll.Name = "SidebarScroll"
sideScroll.Size = UDim2.new(1, -8, 1, -108)
sideScroll.Position = UDim2.fromOffset(4, 74)
sideScroll.BackgroundTransparency = 1
sideScroll.BorderSizePixel = 0
sideScroll.ScrollBarThickness = 3
sideScroll.ScrollBarImageColor3 = MUTED
sideScroll.ScrollingDirection = Enum.ScrollingDirection.Y
sideScroll.ScrollingEnabled, sideScroll.Active = true, true
sideScroll.AutomaticCanvasSize = Enum.AutomaticSize.None
sideScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
sideScroll.Parent = sidebar
local sideLayout = Instance.new("UIListLayout")
sideLayout.Padding = UDim.new(0, 8)
sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
sideLayout.Parent = sideScroll
sideLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    sideScroll.CanvasSize = UDim2.new(0, 0, 0,
        math.ceil(sideLayout.AbsoluteContentSize.Y + 20))
end)
local sidePadding = Instance.new("UIPadding")
sidePadding.PaddingTop = UDim.new(0, 4)
sidePadding.PaddingLeft = UDim.new(0, 4)
sidePadding.PaddingRight = UDim.new(0, 4)
sidePadding.PaddingBottom = UDim.new(0, 8)
sidePadding.Parent = sideScroll
makeLabel(sidebar, "â—  FEASTFRUIT HUB\n    Â© V14.12.6",
    UDim2.new(1, -20, 0, 42), UDim2.new(0, 12, 1, -48), 10, MUTED)
local tabButtons, pages = {}, {}
local tabCount = 0
local function createTab(name, symbol)
    tabCount += 1
    local b = makeButton(sideScroll, symbol .. "   " .. name, UDim2.new(),
        UDim2.new(1, -4, 0, 46), nil)
    b.TextXAlignment = Enum.TextXAlignment.Left
    b.TextSize = menuWidth < 450 and 12 or 14
    b.LayoutOrder = tabCount
    tabButtons[name] = b
end
for _, tab in ipairs({
    {"Home", "âŒ‚"}, {"Farming", "âœ¦"}, {"ESP", "â—"},
    {"Teleport", "â¤"}, {"Traits", "âœ§"}, {"Settings", "â™"},
    {"Music Player", "â™«"}, {"About", "â“˜"}
}) do
    createTab(tab[1], tab[2])
end
for name in pairs(tabButtons) do
    local p = makePage(content)
    p.Visible = false
    pages[name] = p
end
local currentTab = "Home"
local function applySearch()
    local query = string.lower(searchBox.Text or "")
    local page = pages[currentTab]
    if not page then return end
    for _, card in ipairs(page:GetChildren()) do
        if card:IsA("GuiObject") and not card:IsA("UIListLayout") and not card:IsA("UIPadding") then
            if query == "" then
                card.Visible = true
            else
                local found = false
                for _, item in ipairs(card:GetDescendants()) do
                    if item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then
                        if string.find(string.lower(item.Text or ""), query, 1, true) then found = true break end
                    end
                end
                card.Visible = found
            end
        end
    end
end
searchBox:GetPropertyChangedSignal("Text"):Connect(applySearch)
local function switchTab(name)
    currentTab = name
    for pageName, page in pairs(pages) do
        page.Visible = pageName == name
        if pageName == name then
            page.BackgroundTransparency = 1
            page.CanvasPosition = Vector2.new(0, 0)
        end
    end
    for buttonName, b in pairs(tabButtons) do
        b.BackgroundColor3 = buttonName == name and PURPLE_DARK or BUTTON
        b.TextColor3 = WHITE
    end
    applySearch()
end
for name, b in pairs(tabButtons) do
    b.MouseButton1Click:Connect(function() switchTab(name) end)
end
switchTab("Home")
local homeCard = makeCard(pages.Home, 190)
makeLabel(homeCard, "FEASTFRUIT HUB V14.12.6",
    UDim2.new(1, -28, 0, 35), UDim2.fromOffset(16, 14), 20, WHITE)
local homeInfo = makeLabel(homeCard,
    "BLACK CHILL â€¢ Monochrome Interface\n\n" ..
    "â€¢ Auto Event / Auto EXP\nâ€¢ Auto Eat / Auto Spin / Anti-AFK\n" ..
    "â€¢ Player / FeastFruit / Orb Outline ESP\n" ..
    "â€¢ Teleport Player â€¢ Music Player\nâ€¢ Trait Auto Select â€¢ Pickup Monitor\nâ€¢ Return to Menu",
    UDim2.new(1, -28, 1, -60), UDim2.fromOffset(16, 55), 13, MUTED)
homeInfo.TextWrapped = true
local farmStatus = makeCard(pages.Farming, 115)
local stateLabel = makeLabel(farmStatus, "STATE: IDLE",
    UDim2.new(1, -24, 0, 24), UDim2.fromOffset(14, 10), 14, YELLOW)
local bagLabel = makeLabel(farmStatus, "BAG: --/10",
    UDim2.new(1, -24, 0, 22), UDim2.fromOffset(14, 42), 13, GREEN)
local feastLabel = makeLabel(farmStatus, "FEAST: --/10",
    UDim2.new(1, -24, 0, 22), UDim2.fromOffset(14, 70), 13, CYAN)
local function createToggle(parent, name, getter, setter)
    local b = makeButton(parent, name .. "   [OFF]", UDim2.new(),
        UDim2.new(1, -4, 0, 44), nil)
    local function update()
        local on = getter()
        b.Text = name .. (on and "   [ON]" or "   [OFF]")
        b.BackgroundColor3 = on and PURPLE_DARK or BUTTON
    end
    b.MouseButton1Click:Connect(function()
        setter(not getter())
        update()
    end)
    update()
    return b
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
createToggle(farmToggleCard, "AUTO EVENT", function() return AUTO_FARM end,
    function(v)
        AUTO_FARM = v
        CYCLE_STATE, stateStart, lastFruitTeleport = "IDLE", os.clock(), 0
        if v then resetFruitCycle() end
    end)
createToggle(farmToggleCard, "AUTO EXP", function() return AUTO_EXP end,
    function(v) AUTO_EXP, lastOrbTeleport = v, 0 end)
createToggle(farmToggleCard, "AUTO EAT", function() return AUTO_EAT end,
    function(v) AUTO_EAT = v end)
createToggle(farmToggleCard, "AUTO SPIN", function() return AUTO_SPIN end,
    function(v) AUTO_SPIN = v end)
local farmActions = makeCard(pages.Farming, 110)
local bringButton = makeButton(farmActions, "TP BRING FOOD",
    UDim2.fromOffset(10, 10), UDim2.new(0.48, -12, 0, 40),
    function() teleport(BRING_FOOD) end)
bringButton.BackgroundColor3 = PURPLE_DARK
local nextFruitButton = makeButton(farmActions, "TP NEXT FRUIT",
    UDim2.new(0.5, 2, 0, 10), UDim2.new(0.48, -12, 0, 40),
    function()
        local fruit = getNextFruit()
        local pos = getPosition(fruit)
        if pos then teleport(pos) end
    end)
nextFruitButton.BackgroundColor3 = ORANGE
makeLabel(farmActions, "Auto Spin Delay: 3 seconds",
    UDim2.new(1, -20, 0, 25), UDim2.fromOffset(12, 62), 12, MUTED)
local espCard = makeCard(pages.ESP, 300)
makeLabel(espCard, "â—  ESP",
    UDim2.new(1, -24, 0, 35), UDim2.fromOffset(16, 10), 21, PURPLE)
makeLabel(espCard, "Select an ESP type to display",
    UDim2.new(1, -24, 0, 24), UDim2.fromOffset(16, 44), 12, MUTED)
local espStatus = makeLabel(espCard, "ESP is off",
    UDim2.new(1, -24, 0, 22), UDim2.fromOffset(16, 260), 12, MUTED)
local espOptions = {
    {name = "Players", mode = "PLAYER"},
    {name = "FeastFruit", mode = "FRUIT"},
    {name = "Orbs", mode = "ORB"}
}
local espButtons = {}
local function clearESP()
    for _, obj in ipairs(ESP_FOLDER:GetChildren()) do
        obj:Destroy()
    end
    table.clear(espEntries)
end
local function getAdornee(obj)
    if not obj then return nil end
    if obj:IsA("BasePart") then return obj end
    if obj:IsA("Model") then
        return obj.PrimaryPart or obj:FindFirstChild("HumanoidRootPart")
            or obj:FindFirstChildWhichIsA("BasePart", true)
    end
    return obj:FindFirstChildWhichIsA("BasePart", true)
end
local function getBounds(obj, adornee)
    if obj:IsA("BasePart") then
        return CFrame.new(), obj.Size
    elseif obj:IsA("Model") then
        local ok, cf, size = pcall(function() return obj:GetBoundingBox() end)
        if ok and cf and size then
            return adornee.CFrame:ToObjectSpace(cf), size
        end
    end
    return CFrame.new(), adornee.Size
end
local function addESP(obj, title, color)
    if not obj or not obj.Parent or espEntries[obj] then return end
    local adornee = getAdornee(obj)
    if not adornee then return end
    local relativeCF, size = getBounds(obj, adornee)
    if not size then return end
    local box = Instance.new("SelectionBox")
    box.Name = "ESP_Outline_Only"
    box.Adornee = obj:IsA("Model") and obj or adornee
    box.Color3 = color
    box.LineThickness = 0.045
    box.SurfaceTransparency = 1
    box.Transparency = 0
    box.Parent = ESP_FOLDER
    local labelGui = Instance.new("BillboardGui")
    labelGui.Name = "ESP_Name"
    labelGui.Adornee = adornee
    labelGui.AlwaysOnTop = true
    labelGui.LightInfluence = 0
    labelGui.Size = UDim2.fromOffset(150, 22)
    labelGui.StudsOffsetWorldSpace = Vector3.new(0, size.Y / 2 + 0.5, 0)
    labelGui.Parent = ESP_FOLDER
    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Text = title
    label.TextColor3 = color
    label.TextStrokeTransparency = 0
    label.Font = Enum.Font.GothamBold
    label.TextSize = 12
    label.Parent = labelGui
    espEntries[obj] = {box = box, label = labelGui}
end
local function collectFruitTargets()
    refreshFruits()
    local found = {}
    for _, obj in ipairs(fruitQueue) do
        if obj and obj.Parent and obj:IsDescendantOf(workspace) then
            table.insert(found, obj)
        end
    end
    return found
end
local function collectOrbTargets()
    local found = {}
    for _, obj in ipairs(refreshOrbCache()) do
        if obj and obj.Parent and obj:IsDescendantOf(workspace) then
            table.insert(found, obj)
        end
    end
    return found
end
local function updateESP()
    if ESP_MODE == "OFF" then
        clearESP()
        return
    end
    local wanted = {}
    if ESP_MODE == "PLAYER" then
        for _, target in ipairs(Players:GetPlayers()) do
            if target ~= player and target.Character then
                local char = target.Character
                local hum = char:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 and getAdornee(char) then
                    wanted[char] = {
                        text = target.DisplayName .. "  @" .. target.Name,
                        color = WHITE
                    }
                end
            end
        end
    elseif ESP_MODE == "FRUIT" then
        for _, obj in ipairs(collectFruitTargets()) do
            wanted[obj] = {text = "FeastFruit", color = WHITE}
        end
    elseif ESP_MODE == "ORB" then
        for _, obj in ipairs(collectOrbTargets()) do
            wanted[obj] = {text = "Orb", color = WHITE}
        end
    end
    for obj, data in pairs(wanted) do
        if obj and obj.Parent and not espEntries[obj] then
            pcall(addESP, obj, data.text, data.color)
        end
    end
    for obj, entry in pairs(espEntries) do
        if not wanted[obj] or not obj or not obj.Parent then
            if entry.box then entry.box:Destroy() end
            if entry.label then entry.label:Destroy() end
            espEntries[obj] = nil
        end
    end
end
local function setESP(mode)
    ESP_MODE = (ESP_MODE == mode) and "OFF" or mode
    clearESP()
    for _, data in ipairs(espOptions) do
        local b = espButtons[data.mode]
        if b then
            local selected = ESP_MODE == data.mode
            b.BackgroundColor3 = selected and PURPLE_DARK or BUTTON
            b.Text = (selected and "âœ“  " or "â—‹  ") .. data.name
        end
    end
    espStatus.Text = ESP_MODE == "OFF" and "ESP is off"
        or ("Active: " .. ESP_MODE)
end
for i, data in ipairs(espOptions) do
    espButtons[data.mode] = makeButton(espCard, "â—‹  " .. data.name,
        UDim2.fromOffset(14, 82 + (i - 1) * 54),
        UDim2.new(1, -28, 0, 44),
        function() setESP(data.mode) end)
end
makeLabel(espCard, "Real-size outline only â€¢ No fill",
    UDim2.new(1, -24, 0, 22), UDim2.fromOffset(16, 220), 11, MUTED)
local playerListCard = makeCard(pages.Teleport, 340)
makeLabel(playerListCard, "Player list â€¢ Press TP to teleport",
    UDim2.new(1, -20, 0, 30), UDim2.fromOffset(12, 8), 14, WHITE)
local playerButtons = {}
local playerList = Instance.new("ScrollingFrame")
playerList.Size = UDim2.new(1, -20, 1, -95)
playerList.Position = UDim2.fromOffset(10, 45)
playerList.BackgroundColor3 = BG
playerList.BorderSizePixel = 0
playerList.ScrollBarThickness = 4
playerList.ScrollBarImageColor3 = MUTED
playerList.ScrollingEnabled, playerList.Active = true, true
playerList.AutomaticCanvasSize = Enum.AutomaticSize.None
playerList.CanvasSize = UDim2.new(0, 0, 0, 0)
playerList.Parent = playerListCard
makeCorner(playerList, 10)
local playerLayout = Instance.new("UIListLayout")
playerLayout.Padding = UDim.new(0, 5)
playerLayout.Parent = playerList
playerLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    playerList.CanvasSize = UDim2.new(0, 0, 0,
        math.ceil(playerLayout.AbsoluteContentSize.Y + 18))
end)
local playerPadding = Instance.new("UIPadding")
playerPadding.PaddingTop = UDim.new(0, 6)
playerPadding.PaddingLeft = UDim.new(0, 6)
playerPadding.PaddingRight = UDim.new(0, 6)
playerPadding.Parent = playerList
local playerListStatus = makeLabel(playerListCard, "",
    UDim2.new(1, -125, 0, 28), UDim2.new(0, 12, 1, -40), 11, MUTED)
local function clearPlayerButtons()
    for _, row in ipairs(playerButtons) do row:Destroy() end
    table.clear(playerButtons)
end
local function teleportToPlayer(target)
    if not target or not target.Parent then
        playerListStatus.Text = "Player is no longer in the server"
        return
    end
    local targetRoot, myRoot = getRoot(target), getRoot()
    if targetRoot and myRoot then
        myRoot.CFrame = targetRoot.CFrame * CFrame.new(0, 0, 3)
        playerListStatus.Text = "Teleported to: " .. target.Name
    else
        playerListStatus.Text = "Character not found"
    end
end
local function refreshPlayerList()
    clearPlayerButtons()
    for _, target in ipairs(Players:GetPlayers()) do
        if target ~= player then
            local row = Instance.new("Frame")
            row.Name = "PlayerRow_" .. target.Name
            row.Size = UDim2.new(1, -4, 0, 40)
            row.BackgroundColor3 = BUTTON
            row.BorderSizePixel = 0
            row.Parent = playerList
            makeCorner(row, 8)
            local nameLabel = makeLabel(row,
                target.Name,
                UDim2.new(1, -72, 1, 0), UDim2.fromOffset(10, 0), 12, WHITE)
            nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
            local tp = makeButton(row, "TP",
                UDim2.new(1, -58, 0, 4), UDim2.fromOffset(52, 32),
                function() teleportToPlayer(target) end)
            tp.BackgroundColor3 = PURPLE_DARK
            table.insert(playerButtons, row)
        end
    end
    if #playerButtons == 0 then
        playerListStatus.Text = "No other players found"
    else
        playerListStatus.Text = #playerButtons .. " player(s) found"
    end
end
makeButton(playerListCard, "â†» Refresh",
    UDim2.new(1, -105, 1, -43), UDim2.fromOffset(92, 30),
    refreshPlayerList).BackgroundColor3 = PURPLE_DARK
Players.PlayerAdded:Connect(function() task.delay(1, refreshPlayerList) end)
Players.PlayerRemoving:Connect(function()
    task.delay(0.2, refreshPlayerList)
end)
refreshPlayerList()
local settingsCard = makeCard(pages.Settings, 350)
makeLabel(settingsCard, "SETTINGS",
    UDim2.new(1, -20, 0, 30), UDim2.fromOffset(12, 10), 18, PURPLE)
local monitorButton
monitorButton = makeButton(settingsCard, "PICKUP MONITOR  [OFF]",
    UDim2.fromOffset(10, 52), UDim2.new(1, -20, 0, 42),
    function()
        MONITOR_ENABLED = not MONITOR_ENABLED
        monitorButton.Text = "PICKUP MONITOR  "
            .. (MONITOR_ENABLED and "[ON]" or "[OFF]")
        monitorButton.BackgroundColor3 = MONITOR_ENABLED and PURPLE_DARK or BUTTON
    end)
local antiAfkButton
antiAfkButton = makeButton(settingsCard, "ANTI-AFK  [ON]",
    UDim2.fromOffset(10, 102), UDim2.new(1, -20, 0, 42),
    function()
        ANTI_AFK_ENABLED = not ANTI_AFK_ENABLED
        lastAntiAfk = os.clock()
        antiAfkButton.Text = "ANTI-AFK  "
            .. (ANTI_AFK_ENABLED and "[ON]" or "[OFF]")
        antiAfkButton.BackgroundColor3 = ANTI_AFK_ENABLED and PURPLE_DARK or BUTTON
    end)
antiAfkButton.BackgroundColor3 = PURPLE_DARK
local antiAfkLabel = makeLabel(settingsCard, "Anti-AFK: Starting...",
    UDim2.new(1, -20, 0, 22), UDim2.fromOffset(12, 152), 12, GREEN)
local menuBusy = false
local menuStatus = makeLabel(settingsCard, "Return to menu: Ready",
    UDim2.new(1, -20, 0, 22), UDim2.fromOffset(12, 228), 12, MUTED)
local menuControllerButton
menuControllerButton = makeButton(settingsCard, "RETURN TO MENU  (WAIT 3 SECONDS â†’ PLAY)",
    UDim2.fromOffset(10, 184), UDim2.new(1, -20, 0, 40),
    function()
        if menuBusy then return end
        menuBusy = true
        menuControllerButton.Text = "PROCESSING..."
        menuControllerButton.BackgroundColor3 = ORANGE
        menuStatus.TextColor3 = YELLOW
        menuStatus.Text = "Opening in-game menu..."
        task.spawn(function()
            local function finish(message, color)
                menuStatus.Text = message
                menuStatus.TextColor3 = color or MUTED
                menuControllerButton.Text = "RETURN TO MENU  (WAIT 3 SECONDS â†’ PLAY)"
                menuControllerButton.BackgroundColor3 = PURPLE_DARK
                menuBusy = false
            end
            local titleScreen = PlayerGui:FindFirstChild("TitleScreen")
            local hud = PlayerGui:FindFirstChild("HUD")
            local alreadyAtMenu = titleScreen and titleScreen.Enabled == true
            if not alreadyAtMenu then
                local menuButton = hud
                    and hud:FindFirstChild("Menu")
                    and hud.Menu:FindFirstChild("TitleButton")
                if not menuButton or not menuButton:IsA("GuiButton") then
                    finish("HUD.Menu.TitleButton not found", RED)
                    return
                end
                local env = (getgenv and getgenv()) or _G
                if type(env.firesignal) ~= "function" then
                    finish("Executor does not support firesignal", RED)
                    return
                end
                local fired = pcall(env.firesignal, menuButton.Activated)
                if not fired then
                    finish("Could not activate the Menu button", RED)
                    return
                end
            end
            menuStatus.Text = "Menu activated â€” waiting 3 seconds..."
            menuStatus.TextColor3 = YELLOW
            task.wait(3)
            titleScreen = PlayerGui:FindFirstChild("TitleScreen")
            if not titleScreen or titleScreen.Enabled ~= true then
                finish("Menu did not open; try again", RED)
                return
            end
            local playButton
            for _, obj in ipairs(titleScreen:GetDescendants()) do
                if obj:IsA("TextButton") and obj.Text == "PLAY"
                    and obj.Visible and obj.Active then
                    playButton = obj
                    break
                end
            end
            task.wait(0.5)
            if not playButton then
                finish("PLAY button not found", RED)
                return
            end
            local env = (getgenv and getgenv()) or _G
            if type(env.firesignal) ~= "function" then
                finish("Executor does not support firesignal", RED)
                return
            end
            local fired = pcall(env.firesignal, playButton.Activated)
            if not fired then
                finish("Could not activate PLAY", RED)
                return
            end
            task.wait(0.25)
            finish("PLAY activated â€” returning to game", GREEN)
        end)
    end)
menuControllerButton.BackgroundColor3 = PURPLE_DARK

--==================================================
-- TRAIT AUTO SELECT V1 - INTEGRATED INTO HUB
--==================================================
local TRAIT_RARITIES = {"LEGENDARY", "EPIC", "RARE", "COMMON"}
local TRAIT_NAMES = {
    "Lifesteal", "Sprint Cost", "Jump Cost", "Bite Speed", "Healing",
    "XP Gain", "Move Speed", "Crit Chance", "Max Stamina", "Bite Reach",
    "Bite Damage", "Damage Taken", "Max Health"
}
local TRAIT_RARITY_RANK = {
    LEGENDARY = 1, EPIC = 2, RARE = 3, COMMON = 4
}
local selectedTraitRarity = nil
local selectedTraitName = nil
local traitAutoEnabled = false
local traitAutoBusy = false
local traitLastSignature = nil
local traitDropdownOpen = nil

local traitCard = makeCard(pages.Traits, 520)
makeLabel(traitCard, "âœ§  AUTO SELECT PHĂ™ HIá»†U",
    UDim2.new(1, -24, 0, 34), UDim2.fromOffset(14, 10), 18, WHITE)
makeLabel(traitCard, "Chá»n Ä‘á»™ hiáº¿m trÆ°á»›c, sau Ä‘Ă³ chá»n tĂªn phĂ¹ hiá»‡u",
    UDim2.new(1, -24, 0, 22), UDim2.fromOffset(14, 43), 11, MUTED)

local rarityDrop = makeButton(traitCard, "CHá»ŒN LOáº I: CHÆ¯A CHá»ŒN  â–¼",
    UDim2.fromOffset(12, 76), UDim2.new(1, -24, 0, 42), nil)
rarityDrop.TextXAlignment = Enum.TextXAlignment.Left
local rarityList = Instance.new("Frame")
rarityList.Name = "RarityDropdown"
rarityList.Position = UDim2.fromOffset(12, 122)
rarityList.Size = UDim2.new(1, -24, 0, 0)
rarityList.BackgroundColor3 = PANEL
rarityList.BorderSizePixel = 0
rarityList.ClipsDescendants = true
rarityList.Visible = false
rarityList.Parent = traitCard
makeCorner(rarityList, 9)
local rarityLayout = Instance.new("UIListLayout")
rarityLayout.Padding = UDim.new(0, 4)
rarityLayout.Parent = rarityList
local rarityPadding = Instance.new("UIPadding")
rarityPadding.PaddingTop = UDim.new(0, 5)
rarityPadding.PaddingLeft = UDim.new(0, 5)
rarityPadding.PaddingRight = UDim.new(0, 5)
rarityPadding.Parent = rarityList

local traitDrop = makeButton(traitCard, "CHá»ŒN PHĂ™ HIá»†U: CHá»ŒN Äá»˜ HIáº¾M TRÆ¯á»C  â–¼",
    UDim2.fromOffset(12, 128), UDim2.new(1, -24, 0, 42), nil)
traitDrop.TextXAlignment = Enum.TextXAlignment.Left
traitDrop.BackgroundColor3 = Color3.fromRGB(45, 48, 52)
local traitList = Instance.new("ScrollingFrame")
traitList.Name = "TraitDropdown"
traitList.Position = UDim2.fromOffset(12, 174)
traitList.Size = UDim2.new(1, -24, 0, 0)
traitList.BackgroundColor3 = PANEL
traitList.BorderSizePixel = 0
traitList.ScrollBarThickness = 4
traitList.ScrollBarImageColor3 = MUTED
traitList.ScrollingEnabled = true
traitList.Active = true
traitList.Visible = false
traitList.CanvasSize = UDim2.new(0, 0, 0, 0)
traitList.Parent = traitCard
makeCorner(traitList, 9)
local traitListLayout = Instance.new("UIListLayout")
traitListLayout.Padding = UDim.new(0, 4)
traitListLayout.Parent = traitList
local traitListPadding = Instance.new("UIPadding")
traitListPadding.PaddingTop = UDim.new(0, 5)
traitListPadding.PaddingLeft = UDim.new(0, 5)
traitListPadding.PaddingRight = UDim.new(0, 5)
traitListPadding.Parent = traitList
traitListLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    traitList.CanvasSize = UDim2.new(0, 0, 0, traitListLayout.AbsoluteContentSize.Y + 12)
end)

local traitAutoButton = makeButton(traitCard, "AUTO SELECT PHĂ™ HIá»†U  [OFF]",
    UDim2.fromOffset(12, 224), UDim2.new(1, -24, 0, 44), nil)
local traitStatus = makeLabel(traitCard,
    "Tráº¡ng thĂ¡i: ChÆ°a báº­t | ChÆ°a chá»n Ä‘á»™ hiáº¿m vĂ  phĂ¹ hiá»‡u",
    UDim2.new(1, -24, 0, 58), UDim2.fromOffset(14, 278), 11, MUTED)
traitStatus.TextWrapped = true
traitStatus.TextYAlignment = Enum.TextYAlignment.Top
local traitInfo = makeLabel(traitCard,
    "Khi khĂ´ng cĂ³ tháº» khá»›p: tá»± vá» Menu â†’ Ä‘á»£i 3 giĂ¢y â†’ Ä‘á»£i thĂªm 0,5 giĂ¢y â†’ PLAY.",
    UDim2.new(1, -24, 0, 48), UDim2.fromOffset(14, 344), 10, MUTED)
traitInfo.TextWrapped = true
traitInfo.TextYAlignment = Enum.TextYAlignment.Top

local function closeTraitDropdowns()
    rarityList.Visible = false
    rarityList.Size = UDim2.new(1, -24, 0, 0)
    traitList.Visible = false
    traitList.Size = UDim2.new(1, -24, 0, 0)
    traitDropdownOpen = nil
end

local function positionTraitControls()
    local rarityHeight = rarityList.Visible and rarityList.Size.Y.Offset or 0
    local traitTop = 128 + rarityHeight + (rarityList.Visible and 5 or 0)
    traitDrop.Position = UDim2.fromOffset(12, traitTop)
    traitList.Position = UDim2.fromOffset(12, traitTop + 46)
    local traitHeight = traitList.Visible and traitList.Size.Y.Offset or 0
    traitAutoButton.Position = UDim2.fromOffset(12, traitTop + 46 + traitHeight + (traitList.Visible and 5 or 0))
    traitStatus.Position = UDim2.fromOffset(14, traitAutoButton.Position.Y.Offset + 52)
    traitInfo.Position = UDim2.fromOffset(14, traitAutoButton.Position.Y.Offset + 116)
    local bottom = traitInfo.Position.Y.Offset + traitInfo.Size.Y.Offset + 12
    traitCard.Size = UDim2.new(1, -4, 0, math.max(420, bottom))
end

local function refreshTraitSelectionText()
    rarityDrop.Text = "CHá»ŒN LOáº I: " .. (selectedTraitRarity or "CHÆ¯A CHá»ŒN") .. "  " .. (rarityList.Visible and "â–²" or "â–¼")
    traitDrop.Text = "CHá»ŒN PHĂ™ HIá»†U: " .. (selectedTraitName or "CHÆ¯A CHá»ŒN") .. "  " .. (traitList.Visible and "â–²" or "â–¼")
    traitDrop.BackgroundColor3 = selectedTraitRarity and BUTTON or Color3.fromRGB(45, 48, 52)
end

local function buildTraitNameList()
    for _, child in ipairs(traitList:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    for index, name in ipairs(TRAIT_NAMES) do
        local b = makeButton(traitList, name, UDim2.new(), UDim2.new(1, -4, 0, 31), function()
            selectedTraitName = name
            closeTraitDropdowns()
            refreshTraitSelectionText()
            traitStatus.Text = "ÄĂ£ chá»n: " .. selectedTraitRarity .. " | " .. selectedTraitName .. "\nBáº¥m AUTO SELECT Ä‘á»ƒ báº¯t Ä‘áº§u."
            traitStatus.TextColor3 = GREEN
            positionTraitControls()
        end)
        b.LayoutOrder = index
        b.TextXAlignment = Enum.TextXAlignment.Left
    end
end

for index, rarity in ipairs(TRAIT_RARITIES) do
    local b = makeButton(rarityList, rarity, UDim2.new(), UDim2.new(1, -4, 0, 31), function()
        selectedTraitRarity = rarity
        selectedTraitName = nil
        closeTraitDropdowns()
        refreshTraitSelectionText()
        buildTraitNameList()
        traitStatus.Text = "ÄĂ£ chá»n Ä‘á»™ hiáº¿m: " .. rarity .. "\nTiáº¿p theo chá»n tĂªn phĂ¹ hiá»‡u."
        traitStatus.TextColor3 = GREEN
        positionTraitControls()
    end)
    b.LayoutOrder = index
    b.TextXAlignment = Enum.TextXAlignment.Left
end

rarityDrop.MouseButton1Click:Connect(function()
    local open = not rarityList.Visible
    closeTraitDropdowns()
    if open then
        rarityList.Visible = true
        rarityList.Size = UDim2.new(1, -24, 0, 4 * 35 + 10)
        traitDropdownOpen = "RARITY"
    end
    refreshTraitSelectionText()
    positionTraitControls()
end)

traitDrop.MouseButton1Click:Connect(function()
    if not selectedTraitRarity then
        traitStatus.Text = "HĂ£y chá»n Ä‘á»™ hiáº¿m trÆ°á»›c."
        traitStatus.TextColor3 = YELLOW
        return
    end
    local open = not traitList.Visible
    closeTraitDropdowns()
    if open then
        traitList.Visible = true
        traitList.Size = UDim2.new(1, -24, 0, 132)
        traitDropdownOpen = "TRAIT"
    end
    refreshTraitSelectionText()
    positionTraitControls()
end)

local function readTraitCard(card, index)
    if not card or not card.Visible then return nil end
    local face = card:FindFirstChild("Face")
    if not face then return nil end
    local rarity, traitName
    -- V16 confirmed rarity and primary trait name are direct children of Face.
    -- Do not scan nested stat labels: those may contain secondary traits.
    for _, obj in ipairs(face:GetChildren()) do
        if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Visible then
            local text = tostring(obj.Text or "")
            local upper = string.upper(text)
            if TRAIT_RARITY_RANK[upper] then rarity = upper end
            for _, knownName in ipairs(TRAIT_NAMES) do
                if text == knownName then traitName = knownName end
            end
        end
    end
    if not rarity or not traitName then return nil end
    local hit = face:FindFirstChild("Hit")
    if not hit or not hit:IsA("GuiButton") then return nil end
    return {Index = index, Rarity = rarity, Trait = traitName, Hit = hit}
end

local function getTraitCards()
    local traitsGui = PlayerGui:FindFirstChild("Traits")
    local frame = traitsGui and traitsGui:FindFirstChild("Frame")
    local row = frame and frame:FindFirstChild("Row")
    if not row then return {}, nil end
    local cards = {}
    for i = 1, 3 do
        local data = readTraitCard(row:FindFirstChild("Card" .. i), i)
        if data then table.insert(cards, data) end
    end
    table.sort(cards, function(a, b)
        if TRAIT_RARITY_RANK[a.Rarity] ~= TRAIT_RARITY_RANK[b.Rarity] then
            return TRAIT_RARITY_RANK[a.Rarity] < TRAIT_RARITY_RANK[b.Rarity]
        end
        return a.Index < b.Index
    end)
    local parts = {}
    for _, data in ipairs(cards) do
        table.insert(parts, data.Index .. ":" .. data.Rarity .. ":" .. data.Trait)
    end
    return cards, table.concat(parts, "|")
end

local function findSelectedTrait(cards)
    for _, data in ipairs(cards) do
        if data.Rarity == selectedTraitRarity and data.Trait == selectedTraitName then
            return data
        end
    end
    return nil
end

local function autoReturnToMenuAndPlay(previousSignature)
    if menuBusy then return false end
    menuBusy = true
    menuControllerButton.Text = "AUTO RETURNING..."
    menuControllerButton.BackgroundColor3 = ORANGE
    menuStatus.Text = "KhĂ´ng tháº¥y phĂ¹ hiá»‡u â€” Ä‘ang vá» Menu..."
    menuStatus.TextColor3 = YELLOW
    traitAutoBusy = true
    task.spawn(function()
        local function finish(ok, message)
            menuStatus.Text = message
            menuStatus.TextColor3 = ok and GREEN or RED
            menuControllerButton.Text = "RETURN TO MENU  (WAIT 3 SECONDS â†’ PLAY)"
            menuControllerButton.BackgroundColor3 = PURPLE_DARK
            menuBusy = false
            if not ok then
                traitStatus.Text = "Auto Select dá»«ng: " .. message
                traitStatus.TextColor3 = RED
                traitAutoBusy = false
                return
            end
            traitStatus.Text = "ÄĂ£ báº¥m PLAY â€” Ä‘ang chá» tháº» má»›i..."
            traitStatus.TextColor3 = YELLOW
            local started = os.clock()
            local changed = false
            local cardsTemporarilyHidden = false
            while os.clock() - started < 20 and gui.Parent and traitAutoEnabled do
                task.wait(0.4)
                local _, signature = getTraitCards()
                if not signature then
                    cardsTemporarilyHidden = true
                elseif signature ~= previousSignature or cardsTemporarilyHidden then
                    changed = true
                    traitLastSignature = nil
                    break
                end
            end
            if changed then
                traitStatus.Text = "ÄĂ£ cĂ³ bá»™ tháº» má»›i â€” Ä‘ang kiá»ƒm tra..."
                traitStatus.TextColor3 = GREEN
            else
                traitStatus.Text = "ÄĂ£ PLAY nhÆ°ng tháº» chÆ°a Ä‘á»•i â€” Ä‘ang chá» bá»™ tháº» má»›i."
                traitStatus.TextColor3 = YELLOW
            end
            traitAutoBusy = false
        end

        local titleScreen = PlayerGui:FindFirstChild("TitleScreen")
        local alreadyAtMenu = titleScreen and titleScreen.Enabled == true
        if not alreadyAtMenu then
            local hud = PlayerGui:FindFirstChild("HUD")
            local menuButton = hud and hud:FindFirstChild("Menu")
                and hud.Menu:FindFirstChild("TitleButton")
            if not menuButton or not menuButton:IsA("GuiButton") then
                finish(false, "KhĂ´ng tĂ¬m tháº¥y HUD.Menu.TitleButton")
                return
            end
            local env = (getgenv and getgenv()) or _G
            if type(env.firesignal) ~= "function" then
                finish(false, "Executor khĂ´ng há»— trá»£ firesignal")
                return
            end
            local ok = pcall(env.firesignal, menuButton.Activated)
            if not ok then
                finish(false, "KhĂ´ng báº¥m Ä‘Æ°á»£c Menu")
                return
            end
        end

        traitStatus.Text = "ÄĂ£ má»Ÿ Menu â€” chá» 3 giĂ¢y..."
        traitStatus.TextColor3 = YELLOW
        task.wait(3)
        titleScreen = PlayerGui:FindFirstChild("TitleScreen")
        if not titleScreen or titleScreen.Enabled ~= true then
            finish(false, "Menu khĂ´ng má»Ÿ Ä‘Æ°á»£c")
            return
        end

        local playButton
        for _, obj in ipairs(titleScreen:GetDescendants()) do
            if obj:IsA("TextButton") and string.upper(obj.Text) == "PLAY"
                and obj.Visible and obj.Active then
                playButton = obj
                break
            end
        end
        task.wait(0.5)
        playButton = nil
        titleScreen = PlayerGui:FindFirstChild("TitleScreen")
        if titleScreen and titleScreen.Enabled then
            for _, obj in ipairs(titleScreen:GetDescendants()) do
                if obj:IsA("TextButton") and string.upper(obj.Text) == "PLAY"
                    and obj.Visible and obj.Active then
                    playButton = obj
                    break
                end
            end
        end
        if not playButton then
            finish(false, "KhĂ´ng tĂ¬m tháº¥y nĂºt PLAY")
            return
        end
        local env = (getgenv and getgenv()) or _G
        if type(env.firesignal) ~= "function" then
            finish(false, "Executor khĂ´ng há»— trá»£ firesignal")
            return
        end
        local ok = pcall(env.firesignal, playButton.Activated)
        if not ok then
            finish(false, "KhĂ´ng báº¥m Ä‘Æ°á»£c PLAY")
            return
        end
        task.wait(0.25)
        finish(true, "PLAY Ä‘Ă£ Ä‘Æ°á»£c kĂ­ch hoáº¡t")
    end)
    return true
end

traitAutoButton.MouseButton1Click:Connect(function()
    if traitAutoBusy then return end
    if traitAutoEnabled then
        traitAutoEnabled = false
        traitAutoButton.Text = "AUTO SELECT PHĂ™ HIá»†U  [OFF]"
        traitAutoButton.BackgroundColor3 = BUTTON
        traitStatus.Text = "Auto Select Ä‘Ă£ táº¯t."
        traitStatus.TextColor3 = MUTED
        return
    end
    if not selectedTraitRarity or not selectedTraitName then
        traitStatus.Text = "HĂ£y chá»n Ä‘á»™ hiáº¿m vĂ  tĂªn phĂ¹ hiá»‡u trÆ°á»›c."
        traitStatus.TextColor3 = YELLOW
        return
    end
    traitAutoEnabled = true
    traitLastSignature = nil
    traitAutoButton.Text = "AUTO SELECT PHĂ™ HIá»†U  [ON]"
    traitAutoButton.BackgroundColor3 = PURPLE_DARK
    traitStatus.Text = "Äang tĂ¬m: " .. selectedTraitRarity .. " | " .. selectedTraitName
    traitStatus.TextColor3 = GREEN
end)

-- Poll the three visible cards. When there is no match, return to menu,
-- wait 3 seconds, wait another 0.5 seconds, then activate PLAY.
task.spawn(function()
    while gui.Parent do
        task.wait(0.35)
        if not traitAutoEnabled or traitAutoBusy or not selectedTraitRarity or not selectedTraitName then
            continue
        end
        local cards, signature = getTraitCards()
        if not signature or signature == "" then
            traitStatus.Text = "Äang chá» báº£ng phĂ¹ hiá»‡u..."
            traitStatus.TextColor3 = MUTED
            continue
        end
        if signature == traitLastSignature then
            continue
        end
        local match = findSelectedTrait(cards)
        if match then
            traitAutoBusy = true
            traitStatus.Text = "ÄĂ£ tĂ¬m tháº¥y Card" .. match.Index .. " | " .. match.Rarity .. " | " .. match.Trait .. " â€” Ä‘ang chá»n..."
            traitStatus.TextColor3 = GREEN
            local env = (getgenv and getgenv()) or _G
            local sent = false
            if type(env.firesignal) == "function" and match.Hit and match.Hit.Parent then
                sent = pcall(env.firesignal, match.Hit.Activated)
            end
            if sent then
                traitLastSignature = signature
                task.wait(0.35)
                traitStatus.Text = "ÄĂ£ gá»­i thao tĂ¡c chá»n Card" .. match.Index .. " | " .. match.Trait
                traitStatus.TextColor3 = GREEN
            else
                traitLastSignature = nil
                traitStatus.Text = "KhĂ´ng gá»­i Ä‘Æ°á»£c sá»± kiá»‡n chá»n tháº» â€” sáº½ thá»­ láº¡i."
                traitStatus.TextColor3 = RED
            end
            task.wait(0.8)
            traitAutoBusy = false
        else
            traitLastSignature = signature
            traitStatus.Text = "KhĂ´ng cĂ³ " .. selectedTraitRarity .. " | " .. selectedTraitName .. " â€” tá»± vá» Menu..."
            traitStatus.TextColor3 = YELLOW
            autoReturnToMenuAndPlay(signature)
        end
    end
end)

local rejoinButton = makeButton(settingsCard, "REJOIN SERVER",
    UDim2.fromOffset(10, 260), UDim2.new(1, -20, 0, 40),
    function()
        pcall(function() TeleportService:Teleport(game.PlaceId, player) end)
    end)
rejoinButton.BackgroundColor3 = ORANGE
local musicCard = makeCard(pages["Music Player"], 260)
makeLabel(musicCard, "â™«  MUSIC PLAYER", UDim2.new(1, -24, 0, 32), UDim2.fromOffset(14, 10), 19, WHITE)
makeLabel(musicCard, "Enter a Roblox Sound ID, then press PLAY", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(14, 43), 11, MUTED)
local soundIdBox = Instance.new("TextBox")
soundIdBox.Size = UDim2.new(1, -28, 0, 42)
soundIdBox.Position = UDim2.fromOffset(14, 76)
soundIdBox.BackgroundColor3 = BG
soundIdBox.TextColor3 = WHITE
soundIdBox.PlaceholderColor3 = MUTED
soundIdBox.PlaceholderText = "Enter Sound ID..."
soundIdBox.Text = ""
soundIdBox.ClearTextOnFocus = false
soundIdBox.Font = Enum.Font.Gotham
soundIdBox.TextSize = 13
soundIdBox.Parent = musicCard
makeCorner(soundIdBox, 9)
makeStroke(soundIdBox, Color3.fromRGB(65,65,67), 1)
local musicStatus = makeLabel(musicCard, "No music playing", UDim2.new(1, -28, 0, 22), UDim2.fromOffset(14, 124), 11, MUTED)
musicSound = SoundService:FindFirstChild("FeastFruitHubMusic")
if not musicSound then
    musicSound = Instance.new("Sound")
    musicSound.Name = "FeastFruitHubMusic"
    musicSound.Looped = true
    musicSound.Parent = SoundService
end
musicSound.Volume = 1
gui.Destroying:Connect(function()
    pcall(function() musicSound:Stop() end)
end)
local function playMusic()
    local id = (soundIdBox.Text or ""):match("%d+")
    if not id then
        musicStatus.Text = "Invalid Sound ID"
        return
    end
    musicSound:Stop()
    musicSound.SoundId = "rbxassetid://" .. id
    musicSound:Play()
    musicStatus.Text = "Playing ID: " .. id
end
local playMusicButton = makeButton(musicCard, "PLAY", UDim2.fromOffset(14, 158), UDim2.new(0.31, -12, 0, 40), playMusic)
local pauseMusicButton = makeButton(musicCard, "PAUSE", UDim2.new(0.345, 0, 0, 158), UDim2.new(0.31, -12, 0, 40), function()
    if musicSound.IsPlaying then
        musicSound:Pause()
        musicStatus.Text = "Paused"
    end
end)
local stopMusicButton = makeButton(musicCard, "STOP", UDim2.new(0.69, -2, 0, 158), UDim2.new(0.31, -12, 0, 40), function()
    musicSound:Stop()
    musicStatus.Text = "Music stopped"
end)
local aboutCard = makeCard(pages.About, 245)
makeLabel(aboutCard, "FEASTFRUIT HUB", UDim2.new(1, -28, 0, 38), UDim2.fromOffset(16, 14), 23, WHITE)
makeLabel(aboutCard, "V14.12.6  â€¢  BLACK CHILL", UDim2.new(1, -28, 0, 25), UDim2.fromOffset(16, 54), 13, MUTED)
local aboutText = makeLabel(aboutCard,
    "Welcome, bekendzggg!\n\n" ..
    "Thank you for using FEASTFRUIT HUB.\n" ..
    "The BLACK CHILL interface features a clean monochrome design optimized for mobile.\n\n" ..
    "â€¢ Navigation Sidebar\nâ€¢ Outline ESP\nâ€¢ Player Teleport\nâ€¢ Music Player\nâ€¢ Pickup Monitor",
    UDim2.new(1, -32, 1, -95), UDim2.fromOffset(16, 88), 13, MUTED)
aboutText.TextWrapped = true
aboutText.TextYAlignment = Enum.TextYAlignment.Top
local avatarButton = Instance.new("ImageButton")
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
    main.Visible, avatarButton.Visible, minimized = false, true, true
end
local function restoreMenu()
    if not minimized then return end
    main.Position = savedMenuPosition
    main.Visible, avatarButton.Visible, minimized = true, false, false
end
minimize.MouseButton1Click:Connect(minimizeMenu)
avatarButton.MouseButton1Click:Connect(restoreMenu)
local avatarDragging, avatarDragStart, avatarStartPosition = false, nil, nil
avatarButton.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        avatarDragging, avatarDragStart, avatarStartPosition =
            true, input.Position, avatarButton.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if avatarDragging and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - avatarDragStart
        avatarButton.Position = UDim2.new(avatarStartPosition.X.Scale,
            avatarStartPosition.X.Offset + delta.X,
            avatarStartPosition.Y.Scale, avatarStartPosition.Y.Offset + delta.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        avatarDragging = false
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
local function trackPickup(tbl, obj)
    if obj and not tbl[obj] then tbl[obj] = os.clock() end
end
local function updateTracking(tbl, samples)
    for obj, started in pairs(tbl) do
        local exists = false
        pcall(function() exists = obj:IsDescendantOf(workspace) end)
        if not exists then
            local elapsed = os.clock() - started
            if elapsed > 0 and elapsed < 60 then addSample(samples, elapsed) end
            tbl[obj] = nil
        elseif os.clock() - started > 60 then
            tbl[obj] = nil
        end
    end
end
task.spawn(function()
    while gui.Parent do
        local v = readBagFood()
        if v ~= nil then cachedBag = v end
        task.wait(0.1)
    end
end)
task.spawn(function()
    while gui.Parent do
        local v = readFeast()
        if v ~= nil then cachedFeast = v end
        task.wait(0.2)
    end
end)
task.spawn(function()
    while gui.Parent do
        if ANTI_AFK_ENABLED and os.clock() - lastAntiAfk >= ANTI_AFK_DELAY then
            local ok = pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:Button1Down(Vector2.new(250, 250))
                VirtualUser:Button1Up(Vector2.new(250, 250))
            end)
            antiAfkStatus = ok and "Action sent" or "Unavailable"
            lastAntiAfk = os.clock()
        end
        antiAfkLabel.Text = "Anti-AFK: " .. antiAfkStatus
        antiAfkLabel.TextColor3 = ANTI_AFK_ENABLED and GREEN or RED
        task.wait(0.5)
    end
end)
task.spawn(function()
    while gui.Parent do
        updateTracking(eventTracking, eventSamples)
        updateTracking(orbTracking, orbSamples)
        monitorText.Visible = MONITOR_ENABLED
        if MONITOR_ENABLED then
            monitorText.Text =
                '<font color="#D8D8D8">ORB: ' .. formatAverage(orbSamples) .. ' / 10</font>\n' ..
                '<font color="#AFAFAF">EVENT: ' .. formatAverage(eventSamples) .. ' / 10</font>'
        end
        task.wait(0.1)
    end
end)
task.spawn(function()
    while gui.Parent do
        if ESP_MODE ~= "OFF" then
            local ok, err = pcall(updateESP)
            if not ok then log("ESP error:", err) end
        end
        task.wait(ESP_REFRESH)
    end
end)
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
local EAT_PATTERNS = {"eat", "consume", "feast", "food", "feed"}
local SPIN_PATTERNS = {"spin", "quay", "wheel", "lucky", "reward"}
task.spawn(function()
    while gui.Parent do
        local now = os.clock()
        if AUTO_EAT and now - lastEat >= EAT_DELAY then
            lastEat = now
            local ok, list = pcall(getPromptsMatching, EAT_PATTERNS)
            if ok and list then
                for _, prompt in ipairs(list) do
                    activatePrompt(prompt)
                end
            end
        end
        if AUTO_SPIN and now - lastSpin >= SPIN_DELAY then
            lastSpin = now
            local spin = getSpinButton()
            if spin and spin:IsA("GuiButton") and spin.Visible and spin.Active then
                local env = (getgenv and getgenv()) or _G
                if type(env.firesignal) == "function" then
                    pcall(env.firesignal, spin.Activated)
                end
            end
        end
        task.wait(0.2)
    end
end)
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
task.spawn(function()
    while gui.Parent do
        if AUTO_FARM then
            local now = os.clock()
            local elapsed = now - stateStart
            if CYCLE_STATE == "IDLE" then
                CYCLE_STATE, stateStart = "COLLECT", now
                lastFruitTeleport = 0
                resetFruitCycle()
            elseif CYCLE_STATE == "COLLECT" then
                stateLabel.Text = string.format("STATE: COLLECT (%.1f/%.1fs)", elapsed, COLLECT_TIME)
                if elapsed >= COLLECT_TIME then
                    CYCLE_STATE, stateStart = "WAIT", now
                elseif now - lastFruitTeleport >= FRUIT_DELAY then
                    local fruit = getNextFruit()
                    local pos = getPosition(fruit)
                    if pos then
                        teleport(pos)
                        trackPickup(eventTracking, fruit)
                        lastFruitTeleport = now
                    end
                end
            elseif CYCLE_STATE == "WAIT" then
                stateLabel.Text = string.format("STATE: WAIT %.1fs", math.max(0, WAIT_AFTER - elapsed))
                if elapsed >= WAIT_AFTER then
                    teleport(BRING_FOOD)
                    CYCLE_STATE, stateStart = "BRING", now
                end
            elseif CYCLE_STATE == "BRING" then
                stateLabel.Text = string.format("STATE: BRING (%.1f/%.1fs)", elapsed, WAIT_BRING)
                if elapsed >= WAIT_BRING then
                    CYCLE_STATE, stateStart = "IDLE", now
                    resetFruitCycle()
                end
            end
        else
            if CYCLE_STATE ~= "IDLE" then
                CYCLE_STATE, stateStart = "IDLE", os.clock()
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
    clearESP()
    if AUTO_FARM then
        CYCLE_STATE, stateStart = "IDLE", os.clock()
    end
end)
gui.Destroying:Connect(function()
    traitAutoEnabled = false
    menuBusy = false
    pcall(clearESP)
    if musicSound then pcall(function() musicSound:Stop() end) end
    if ESP_FOLDER and ESP_FOLDER.Parent then ESP_FOLDER:Destroy() end
end)
main.Visible = false
local splash = Instance.new("Frame")
splash.Name = "BlackChillSplash"
splash.Size = UDim2.fromScale(1, 1)
splash.BackgroundColor3 = Color3.fromRGB(5, 5, 6)
splash.BorderSizePixel = 0
splash.ZIndex = 200
splash.Parent = gui
splashImage = Instance.new("ImageLabel")
splashImage.Size = UDim2.fromScale(1, 1)
splashImage.BackgroundTransparency = 1
splashImage.Image = BACKGROUND_IMAGE_ID
splashImage.ImageTransparency = 0.10
splashImage.ScaleType = Enum.ScaleType.Crop
splashImage.ZIndex = 200
splashImage.Parent = splash
task.spawn(function()
    local function loadStartupImage(imageObject)
        imageObject.Image = BACKGROUND_IMAGE_ID
        local ok = pcall(function() ContentProvider:PreloadAsync({imageObject}) end)
        if ok and imageObject.IsLoaded then return end
        local id = BACKGROUND_IMAGE_ID:match("(%d+)")
        if id then
            imageObject.Image = "rbxthumb://type=Asset&id=" .. id .. "&w=420&h=420"
            pcall(function() ContentProvider:PreloadAsync({imageObject}) end)
        end
    end
    loadStartupImage(backgroundImage)
    loadStartupImage(splashImage)
end)
local splashShade = Instance.new("Frame")
splashShade.Size = UDim2.fromScale(1, 1)
splashShade.BackgroundColor3 = Color3.new(0,0,0)
splashShade.BackgroundTransparency = 0.68
splashShade.BorderSizePixel = 0
splashShade.ZIndex = 201
splashShade.Parent = splash
local splashAvatar = Instance.new("ImageLabel")
splashAvatar.Size = UDim2.fromOffset(82, 82)
splashAvatar.AnchorPoint = Vector2.new(0.5, 0.5)
splashAvatar.Position = UDim2.new(0.5, 0, 0.38, 0)
splashAvatar.BackgroundColor3 = BUTTON
splashAvatar.Image = DEFAULT_AVATAR_ID
splashAvatar.ZIndex = 202
splashAvatar.Parent = splash
local splashCorner = Instance.new("UICorner")
splashCorner.CornerRadius = UDim.new(1, 0)
splashCorner.Parent = splashAvatar
local splashStroke = Instance.new("UIStroke")
splashStroke.Color = WHITE
splashStroke.Thickness = 1.5
splashStroke.Parent = splashAvatar
local splashTitle = Instance.new("TextLabel")
splashTitle.Size = UDim2.new(1, -30, 0, 34)
splashTitle.Position = UDim2.new(0, 15, 0.53, 0)
splashTitle.BackgroundTransparency = 1
splashTitle.Text = "FEASTFRUIT HUB"
splashTitle.TextColor3 = WHITE
splashTitle.Font = Enum.Font.GothamBold
splashTitle.TextSize = 22
splashTitle.ZIndex = 202
splashTitle.Parent = splash
local splashGreeting = Instance.new("TextLabel")
splashGreeting.Size = UDim2.new(1, -30, 0, 26)
splashGreeting.Position = UDim2.new(0, 15, 0.59, 0)
splashGreeting.BackgroundTransparency = 1
splashGreeting.Text = "Welcome, bekendzggg!"
splashGreeting.TextColor3 = MUTED
splashGreeting.Font = Enum.Font.Gotham
splashGreeting.TextSize = 14
splashGreeting.ZIndex = 202
splashGreeting.Parent = splash
local progressBack = Instance.new("Frame")
progressBack.Size = UDim2.new(0.62, 0, 0, 6)
progressBack.AnchorPoint = Vector2.new(0.5, 0.5)
progressBack.Position = UDim2.new(0.5, 0, 0.69, 0)
progressBack.BackgroundColor3 = Color3.fromRGB(55,55,57)
progressBack.BorderSizePixel = 0
progressBack.ZIndex = 202
progressBack.Parent = splash
makeCorner(progressBack, 6)
local progressFill = Instance.new("Frame")
progressFill.Size = UDim2.new(0, 0, 1, 0)
progressFill.BackgroundColor3 = WHITE
progressFill.BorderSizePixel = 0
progressFill.ZIndex = 203
progressFill.Parent = progressBack
makeCorner(progressFill, 6)
local progressText = Instance.new("TextLabel")
progressText.Size = UDim2.new(1, 0, 0, 22)
progressText.Position = UDim2.new(0, 0, 0.72, 0)
progressText.BackgroundTransparency = 1
progressText.Text = "LOADING â€¢ BLACK CHILL"
progressText.TextColor3 = MUTED
progressText.Font = Enum.Font.Gotham
progressText.TextSize = 10
progressText.ZIndex = 202
progressText.Parent = splash
local TweenService = game:GetService("TweenService")
TweenService:Create(progressFill, TweenInfo.new(3, Enum.EasingStyle.Linear), {Size = UDim2.new(1,0,1,0)}):Play()
task.delay(3, function()
    if gui and gui.Parent then
        splash:Destroy()
        main.Visible = true
    end
end)
log("FEASTFRUIT HUB V14.12.6 BLACK CHILL + TRAIT AUTO SELECT READY")
