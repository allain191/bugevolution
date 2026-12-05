local Players = game:GetService("Players")
local player = Players.LocalPlayer
local PlayerGui = player:WaitForChild("PlayerGui")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local ContentProvider = game:GetService("ContentProvider")
local TeleportService = game:GetService("TeleportService")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BRING_FOOD = Vector3.new(443.25, 5.20, 97.34)
local DEFAULT_AVATAR_ID = "rbxassetid://89808666754400"
local AUTO_FARM, AUTO_EXP, AUTO_EAT, AUTO_SPIN = false, false, false, false
local ANTI_AFK_ENABLED, MONITOR_ENABLED = true, false
local COLLECT_TIME, FRUIT_DELAY = 6, 0.5
local WAIT_AFTER, WAIT_BRING = 1, 12
local EAT_DELAY, SPIN_DELAY = 0.6, 3
local ANTI_AFK_DELAY, ORB_DELAY = 30, 0.06
local ESP_REFRESH, PROMPT_REFRESH = 0.6, 2.5
local CYCLE_STATE, stateStart = "IDLE", os.clock()
local lastFruitTeleport, lastEat, lastSpin = 0, 0, 0
local lastAntiAfk, lastOrbTeleport = os.clock(), 0
local antiAfkStatus = "Not started"
local cachedBag, cachedFeast = nil, nil
local fruitQueue, visitedFruits = {}, {}
local lastFruit = nil
local orbCache, orbCacheTime = {}, 0
local promptCache, promptCacheTime = {}, 0
local ESP_MODE = "OFF"
local ESP_FOLDER_NAME = "FeastFruit_ESP_V14_12"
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

for _, name in ipairs({"FeastFruitSimple", "FeastFruitV14_0", "FeastFruit_ESP_V14_8", "FeastFruit_ESP_V14_9", "FeastFruit_ESP_V14_12", "FeastFruit_ESP_V16", "FeastFruit_ESP_V17"}) do
    local old = PlayerGui:FindFirstChild(name)
    if old then old:Destroy() end
end
local oldWorldESP = workspace:FindFirstChild(ESP_FOLDER_NAME)
if oldWorldESP then oldWorldESP:Destroy() end
local ESP_FOLDER = Instance.new("Folder")
ESP_FOLDER.Name = ESP_FOLDER_NAME
ESP_FOLDER.Parent = workspace

local function log(...) print("[FEASTFRUIT V15.2]", ...) end
local function getRoot(plr) local char = (plr or player).Character; return char and char:FindFirstChild("HumanoidRootPart") end
local function getPosition(obj)
    if not obj then return nil end
    if obj:IsA("BasePart") then return obj.Position end
    if obj:IsA("Model") then local ok, cf = pcall(function() return obj:GetPivot() end); if ok and cf then return cf.Position end end
    local part = obj:FindFirstChildWhichIsA("BasePart", true); return part and part.Position
end
local function teleport(pos) local root = getRoot(); if root and pos then root.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0)); return true end; return false end
local function getText(obj) if not obj then return nil end; local ok, value = pcall(function() return obj.Text end); if ok and type(value) == "string" then return value end end
local function parseFood(value) if not value then return nil end; local n = value:match("(%d+)%s*/%s*10"); return n and math.clamp(tonumber(n), 0, 10) or nil end
local function makeCorner(obj, radius) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, radius or 10); c.Parent = obj; return c end
local function makeStroke(obj, color, thickness) local s = Instance.new("UIStroke"); s.Color = color or PURPLE; s.Thickness = thickness or 1.5; s.Parent = obj; return s end
local function makeLabel(parent, text, size, position, textSize, color)
    local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size, l.Position = size, position; l.Text, l.TextColor3 = text, color or WHITE; l.Font, l.TextSize = Enum.Font.GothamBold, textSize or 13; l.TextXAlignment = Enum.TextXAlignment.Left; l.Parent = parent; return l
end
local function makeButton(parent, text, position, size, callback)
    local b = Instance.new("TextButton"); b.Size, b.Position = size, position; b.BackgroundColor3 = BUTTON; b.BorderSizePixel = 0; b.Text, b.TextColor3 = text, WHITE; b.Font, b.TextSize = Enum.Font.GothamBold, 13; b.AutoButtonColor = false; b.Parent = parent; makeCorner(b, 10)
    b.MouseEnter:Connect(function() b.BackgroundColor3 = Color3.fromRGB(66, 112, 148) end)
    b.MouseLeave:Connect(function() b.BackgroundColor3 = BUTTON end)
    if callback then b.MouseButton1Click:Connect(callback) end
    return b
end
local function makePage(parent)
    local page = Instance.new("ScrollingFrame"); page.Size = UDim2.new(1, -16, 1, -16); page.Position = UDim2.fromOffset(8, 8); page.BackgroundTransparency = 1; page.BorderSizePixel = 0; page.ScrollBarThickness = 5; page.ScrollBarImageColor3 = MUTED; page.ScrollingDirection = Enum.ScrollingDirection.Y; page.ScrollingEnabled, page.Active = true, true; page.ClipsDescendants = true; page.AutomaticCanvasSize = Enum.AutomaticSize.None; page.CanvasSize = UDim2.new(0, 0, 0, 0); page.Parent = parent
    local padding = Instance.new("UIPadding"); padding.PaddingTop = UDim.new(0, 2); padding.PaddingBottom = UDim.new(0, 16); padding.PaddingLeft = UDim.new(0, 2); padding.PaddingRight = UDim.new(0, 2); padding.Parent = page
    local layout = Instance.new("UIListLayout"); layout.Padding = UDim.new(0, 10); layout.SortOrder = Enum.SortOrder.LayoutOrder; layout.Parent = page
    local function updateCanvas() page.CanvasSize = UDim2.new(0, 0, 0, math.ceil(layout.AbsoluteContentSize.Y + padding.PaddingTop.Offset + padding.PaddingBottom.Offset + 8)) end
    layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateCanvas); page:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateCanvas); task.defer(updateCanvas); return page
end
local function makeCard(parent, height)
    local c = Instance.new("Frame"); c.Size = UDim2.new(1, -4, 0, height); c.BackgroundColor3 = CARD; c.BackgroundTransparency = 0.12; c.BorderSizePixel = 0; c.Parent = parent; makeCorner(c, 12); return c
end
local function addSample(list, value) table.insert(list, value); while #list > 10 do table.remove(list, 1) end end
local function average(list) if #list == 0 then return nil end; local sum = 0; for _, n in ipairs(list) do sum += n end; return sum / #list end
local function formatAverage(list) local a = average(list); return a and string.format("%.2fs", a) or "--" end
local function readBagFood() local map = PlayerGui:FindFirstChild("MapButton"); local carry = map and map:FindFirstChild("FeastCarry"); local count = carry and carry:FindFirstChild("Count"); return parseFood(getText(count)) end
local function readPromptFeast()
    local prompts = PlayerGui:FindFirstChild("ProximityPrompts"); if not prompts then return nil end
    for _, obj in ipairs(prompts:GetDescendants()) do
        if obj.Name == "ActionText" then local p = obj.Parent; local objectText = p and p:FindFirstChild("ObjectText"); if getText(objectText) == "The Feast" then local n = parseFood(getText(obj)); if n ~= nil then return n end end end
    end
end
local function readSignFeast() local area = workspace:FindFirstChild("FeastArea"); local sign = area and area:FindFirstChild("FeastSign"); local board = sign and sign:FindFirstChild("FeastBoard"); local bar = board and board:FindFirstChild("Bar"); local count = bar and bar:FindFirstChild("Count"); return parseFood(getText(count)) end
local function readFeast() return readPromptFeast() or readSignFeast() end
local function scanFruits() table.clear(fruitQueue); for _, obj in ipairs(workspace:GetDescendants()) do if obj.Name == "FeastFruit" and (obj:IsA("BasePart") or obj:IsA("Model")) then table.insert(fruitQueue, obj) end end end
local function refreshFruits()
    local known = {}; for _, obj in ipairs(fruitQueue) do known[obj] = true end
    for _, obj in ipairs(workspace:GetDescendants()) do if obj.Name == "FeastFruit" and (obj:IsA("BasePart") or obj:IsA("Model")) and not known[obj] then table.insert(fruitQueue, obj); known[obj] = true end end
    for i = #fruitQueue, 1, -1 do local obj = fruitQueue[i]; if not obj or not obj:IsDescendantOf(workspace) then table.remove(fruitQueue, i) end end
end
local function getNextFruit()
    refreshFruits(); local choices = {}
    for _, obj in ipairs(fruitQueue) do if obj and obj.Parent and not visitedFruits[obj] and obj ~= lastFruit then table.insert(choices, obj) end end
    if #choices == 0 then table.clear(visitedFruits); for _, obj in ipairs(fruitQueue) do if obj and obj.Parent and obj ~= lastFruit then table.insert(choices, obj) end end end
    if #choices == 0 then return nil end
    local chosen = choices[math.random(1, #choices)]; visitedFruits[chosen] = true; lastFruit = chosen; return chosen
end
local function resetFruitCycle() table.clear(visitedFruits); table.clear(fruitQueue); lastFruit = nil; scanFruits() end
local function refreshOrbCache(force)
    if not force and os.clock() - orbCacheTime < 1.2 then return orbCache end
    orbCacheTime = os.clock(); table.clear(orbCache)
    for _, obj in ipairs(workspace:GetDescendants()) do if obj:IsA("BasePart") and string.find(string.lower(obj.Name), "orb", 1, true) then table.insert(orbCache, obj) end end
    return orbCache
end
local function getClosestOrb()
    local root = getRoot(); if not root then return nil end
    local best, bestDistance = nil, math.huge
    for _, orb in ipairs(refreshOrbCache()) do if orb and orb:IsDescendantOf(workspace) then local d = (root.Position - orb.Position).Magnitude; if d < bestDistance then best, bestDistance = orb, d end end end
    return best
end
local function farmOneOrb() local orb = getClosestOrb(); if orb then teleport(orb.Position); return orb end end
local function refreshPromptCache()
    table.clear(promptCache); promptCacheTime = os.clock()
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("ProximityPrompt") then local action = string.lower(obj.ActionText or ""); local objectText = string.lower(obj.ObjectText or ""); local parentName = string.lower(obj.Parent and obj.Parent.Name or ""); table.insert(promptCache, {prompt = obj, text = action .. " | " .. objectText .. " | " .. parentName}) end
    end
end
local function getPromptsMatching(patterns)
    if os.clock() - promptCacheTime > PROMPT_REFRESH then refreshPromptCache() end
    local out = {}
    for _, entry in ipairs(promptCache) do local p = entry.prompt; if p and p.Parent and p.Enabled then for _, pat in ipairs(patterns) do if string.find(entry.text, pat, 1, true) then table.insert(out, p); break end end end end
    return out
end
local function activatePrompt(prompt)
    if not prompt or not prompt.Parent or not prompt.Enabled then return false end
    local root = getRoot(); local parent = prompt.Parent; local part = parent:IsA("Attachment") and parent.Parent or parent
    if not root or not part or not part:IsA("BasePart") then return false end
    if (root.Position - part.Position).Magnitude > prompt.MaxActivationDistance then return false end
    local env = (getgenv and getgenv()) or _G
    if type(env.fireproximityprompt) == "function" then return pcall(env.fireproximityprompt, prompt) end
    return false
end
local function getSpinButton() local feastSpin = PlayerGui:FindFirstChild("FeastSpin"); local voidSpin = feastSpin and feastSpin:FindFirstChild("VoidSpin", true); local wheel = voidSpin and voidSpin:FindFirstChild("SpinWheel", true); return wheel and wheel:FindFirstChild("SpinButton", true) end

local gui = Instance.new("ScreenGui"); gui.Name = "FeastFruitSimple"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 50; gui.Parent = PlayerGui
local camera = workspace.CurrentCamera
local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
local menuWidth = math.min(viewport.X * 0.96, 1050)
local menuHeight = math.min(viewport.Y * 0.90, 720)

local main = Instance.new("Frame"); main.Name = "MainMenu"; main.Size = UDim2.fromOffset(menuWidth, menuHeight); main.Position = UDim2.new(0.5, -menuWidth/2, 0.5, -menuHeight/2); main.BackgroundColor3 = BG; main.BorderSizePixel = 0; main.Active = true; main.ClipsDescendants = true; main.Parent = gui; makeCorner(main, 18); makeStroke(main, Color3.fromRGB(85, 85, 88), 1.2)

local backgroundImage = Instance.new("ImageLabel"); backgroundImage.Name = "BlackChillBackground"; backgroundImage.Size = UDim2.fromScale(1, 1); backgroundImage.Position = UDim2.fromScale(0, 0); backgroundImage.BackgroundColor3 = BG; backgroundImage.BackgroundTransparency = 0; backgroundImage.Image = BACKGROUND_IMAGE_ID; backgroundImage.ImageTransparency = 0.06; backgroundImage.ScaleType = Enum.ScaleType.Crop; backgroundImage.ZIndex = 0; backgroundImage.Parent = main; makeCorner(backgroundImage, 18)

local backgroundShade = Instance.new("Frame"); backgroundShade.Name = "BackgroundShade"; backgroundShade.Size = UDim2.fromScale(1, 1); backgroundShade.BackgroundColor3 = Color3.fromRGB(0, 0, 0); backgroundShade.BackgroundTransparency = 0.72; backgroundShade.BorderSizePixel = 0; backgroundShade.ZIndex = 0; backgroundShade.Parent = main; makeCorner(backgroundShade, 18)

local header = Instance.new("Frame"); header.Size = UDim2.new(1, 0, 0, 76); header.BackgroundColor3 = Color3.fromRGB(8, 8, 9); header.BackgroundTransparency = 0.32; header.BorderSizePixel = 0; header.Active = true; header.Parent = main; makeCorner(header, 16)
makeLabel(header, "♛", UDim2.fromOffset(55, 55), UDim2.fromOffset(18, 8), 42, WHITE)
makeLabel(header, "FEASTFRUIT HUB V15.2", UDim2.new(1, -170, 0, 34), UDim2.fromOffset(78, 10), menuWidth < 450 and 15 or 21, WHITE)
makeLabel(header, "BLACK CHILL • Good Vibes Only", UDim2.new(1, -170, 0, 22), UDim2.fromOffset(80, 43), 10, MUTED)

local searchBox = Instance.new("TextBox"); searchBox.Name = "FunctionSearch"; searchBox.Size = UDim2.new(0, math.clamp(menuWidth * 0.22, 88, 190), 0, 38); searchBox.Position = UDim2.new(1, -205 - searchBox.Size.X.Offset, 0, 18); searchBox.Visible = menuWidth >= 560; searchBox.BackgroundColor3 = BUTTON; searchBox.BackgroundTransparency = 0.08; searchBox.BorderSizePixel = 0; searchBox.Text = ""; searchBox.PlaceholderText = "⌕  Search"; searchBox.PlaceholderColor3 = MUTED; searchBox.TextColor3 = WHITE; searchBox.Font = Enum.Font.Gotham; searchBox.TextSize = 12; searchBox.ClearTextOnFocus = false; searchBox.Parent = header; makeCorner(searchBox, 12); makeStroke(searchBox, Color3.fromRGB(65,65,67), 1)

local minimize = makeButton(header, "−", UDim2.new(1, -105, 0, 14), UDim2.fromOffset(40, 42), nil); minimize.TextSize = 25
local closeBtn = makeButton(header, "×", UDim2.new(1, -55, 0, 14), UDim2.fromOffset(40, 42), function() if musicSound then pcall(function() musicSound:Stop() end) end; gui:Destroy(); ESP_FOLDER:Destroy() end); closeBtn.TextSize = 24

local dragging, dragStart, startPosition = false, nil, nil
header.InputBegan:Connect(function(input) if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then local x = input.Position.X; local buttonArea = header.AbsolutePosition.X + header.AbsoluteSize.X - 115; if x >= buttonArea then return end; dragging, dragStart, startPosition = true, input.Position, main.Position end end)
UserInputService.InputChanged:Connect(function(input) if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then local delta = input.Position - dragStart; main.Position = UDim2.new(startPosition.X.Scale, startPosition.X.Offset + delta.X, startPosition.Y.Scale, startPosition.Y.Offset + delta.Y) end end)
UserInputService.InputEnded:Connect(function(input) if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end end)

local body = Instance.new("Frame"); body.Size = UDim2.new(1, 0, 1, -76); body.Position = UDim2.fromOffset(0, 76); body.BackgroundTransparency = 1; body.Parent = main
local sidebarWidth = math.clamp(menuWidth * 0.23, 105, 190)
local sidebar = Instance.new("Frame"); sidebar.Size = UDim2.new(0, sidebarWidth, 1, 0); sidebar.BackgroundColor3 = Color3.fromRGB(7, 7, 8); sidebar.BackgroundTransparency = 0.30; sidebar.BorderSizePixel = 0; sidebar.ClipsDescendants = true; sidebar.Parent = body
local content = Instance.new("Frame"); content.Size = UDim2.new(1, -sidebarWidth, 1, 0); content.Position = UDim2.fromOffset(sidebarWidth, 0); content.BackgroundTransparency = 1; content.ClipsDescendants = true; content.Parent = body

local profileAvatar = Instance.new("ImageLabel"); profileAvatar.Name = "FixedAvatar"; profileAvatar.Size = UDim2.fromOffset(54, 54); profileAvatar.Position = UDim2.fromOffset(13, 10); profileAvatar.BackgroundColor3 = BUTTON; profileAvatar.Image = DEFAULT_AVATAR_ID; profileAvatar.ScaleType = Enum.ScaleType.Crop; profileAvatar.Parent = sidebar; makeCorner(profileAvatar, 100); makeStroke(profileAvatar, Color3.fromRGB(125,125,128), 1.5)
makeLabel(sidebar, "bekendzggg", UDim2.new(1, -78, 0, 25), UDim2.fromOffset(76, 15), 13, WHITE)
makeLabel(sidebar, "V15.2 • BLACK CHILL", UDim2.new(1, -78, 0, 20), UDim2.fromOffset(76, 39), 9, MUTED)

local sideScroll = Instance.new("ScrollingFrame"); sideScroll.Name = "SidebarScroll"; sideScroll.Size = UDim2.new(1, -8, 1, -108); sideScroll.Position = UDim2.fromOffset(4, 74); sideScroll.BackgroundTransparency = 1; sideScroll.BorderSizePixel = 0; sideScroll.ScrollBarThickness = 3; sideScroll.ScrollBarImageColor3 = MUTED; sideScroll.ScrollingDirection = Enum.ScrollingDirection.Y; sideScroll.ScrollingEnabled, sideScroll.Active = true, true; sideScroll.AutomaticCanvasSize = Enum.AutomaticSize.None; sideScroll.CanvasSize = UDim2.new(0, 0, 0, 0); sideScroll.Parent = sidebar
local sideLayout = Instance.new("UIListLayout"); sideLayout.Padding = UDim.new(0, 8); sideLayout.SortOrder = Enum.SortOrder.LayoutOrder; sideLayout.Parent = sideScroll
sideLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() sideScroll.CanvasSize = UDim2.new(0, 0, 0, math.ceil(sideLayout.AbsoluteContentSize.Y + 20)) end)
local sidePadding = Instance.new("UIPadding"); sidePadding.PaddingTop = UDim.new(0, 4); sidePadding.PaddingLeft = UDim.new(0, 4); sidePadding.PaddingRight = UDim.new(0, 4); sidePadding.PaddingBottom = UDim.new(0, 8); sidePadding.Parent = sideScroll
makeLabel(sidebar, "●  FEASTFRUIT HUB\n    © V15.2", UDim2.new(1, -20, 0, 42), UDim2.new(0, 12, 1, -48), 10, MUTED)

local tabButtons, pages = {}, {}
local tabCount = 0
local function createTab(name, symbol) tabCount += 1; local b = makeButton(sideScroll, symbol .. "   " .. name, UDim2.new(), UDim2.new(1, -4, 0, 46), nil); b.TextXAlignment = Enum.TextXAlignment.Left; b.TextSize = menuWidth < 450 and 12 or 14; b.LayoutOrder = tabCount; tabButtons[name] = b end
for _, tab in ipairs({ {"Home", "⌂"}, {"Farming", "✦"}, {"ESP", "◎"}, {"Teleport", "➤"}, {"Traits", "♜"}, {"Settings", "⚙"}, {"Music Player", "♫"}, {"About", "ⓘ"} }) do createTab(tab[1], tab[2]) end
for name in pairs(tabButtons) do local p = makePage(content); p.Visible = false; pages[name] = p end

local currentTab = "Home"
local function applySearch()
    local query = string.lower(searchBox.Text or ""); local page = pages[currentTab]; if not page then return end
    for _, card in ipairs(page:GetChildren()) do if card:IsA("GuiObject") and not card:IsA("UIListLayout") and not card:IsA("UIPadding") then if query == "" then card.Visible = true else local found = false; for _, item in ipairs(card:GetDescendants()) do if item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then if string.find(string.lower(item.Text or ""), query, 1, true) then found = true break end end end; card.Visible = found end end end
end
searchBox:GetPropertyChangedSignal("Text"):Connect(applySearch)
local function switchTab(name)
    currentTab = name
    for pageName, page in pairs(pages) do page.Visible = pageName == name; if pageName == name then page.BackgroundTransparency = 1; page.CanvasPosition = Vector2.new(0, 0) end end
    for buttonName, b in pairs(tabButtons) do b.BackgroundColor3 = buttonName == name and PURPLE_DARK or BUTTON; b.TextColor3 = WHITE end
    applySearch()
end
for name, b in pairs(tabButtons) do b.MouseButton1Click:Connect(function() switchTab(name) end) end
switchTab("Home")

local homeCard = makeCard(pages.Home, 190)
makeLabel(homeCard, "FEASTFRUIT HUB V15.2", UDim2.new(1, -28, 0, 35), UDim2.fromOffset(16, 14), 20, WHITE)
local homeInfo = makeLabel(homeCard, "BLACK CHILL • Monochrome Interface\n\n• Auto Event / Auto EXP\n• Auto Eat / Auto Spin / Anti-AFK\n• Player / FeastFruit / Orb Outline ESP\n• Teleport Player • Music Player\n• Pickup Monitor • Return to Menu", UDim2.new(1, -28, 1, -60), UDim2.fromOffset(16, 55), 13, MUTED); homeInfo.TextWrapped = true

local farmStatus = makeCard(pages.Farming, 115)
local stateLabel = makeLabel(farmStatus, "STATE: IDLE", UDim2.new(1, -24, 0, 24), UDim2.fromOffset(14, 10), 14, YELLOW)
local bagLabel = makeLabel(farmStatus, "BAG: --/10", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(14, 42), 13, GREEN)
local feastLabel = makeLabel(farmStatus, "FEAST: --/10", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(14, 70), 13, CYAN)

local function createToggle(parent, name, getter, setter)
    local b = makeButton(parent, name .. "   [OFF]", UDim2.new(), UDim2.new(1, -4, 0, 44), nil)
    local function update() local on = getter(); b.Text = name .. (on and "   [ON]" or "   [OFF]"); b.BackgroundColor3 = on and PURPLE_DARK or BUTTON end
    b.MouseButton1Click:Connect(function() setter(not getter()); update() end); update(); return b
end

local farmToggleCard = makeCard(pages.Farming, 260)
local farmLayout = Instance.new("UIListLayout"); farmLayout.Padding = UDim.new(0, 8); farmLayout.Parent = farmToggleCard
local farmPadding = Instance.new("UIPadding"); farmPadding.PaddingTop = UDim.new(0, 10); farmPadding.PaddingLeft = UDim.new(0, 10); farmPadding.PaddingRight = UDim.new(0, 10); farmPadding.Parent = farmToggleCard
createToggle(farmToggleCard, "AUTO EVENT", function() return AUTO_FARM end, function(v) AUTO_FARM = v; CYCLE_STATE, stateStart, lastFruitTeleport = "IDLE", os.clock(), 0; if v then resetFruitCycle() end end)
createToggle(farmToggleCard, "AUTO EXP", function() return AUTO_EXP end, function(v) AUTO_EXP, lastOrbTeleport = v, 0 end)
createToggle(farmToggleCard, "AUTO EAT", function() return AUTO_EAT end, function(v) AUTO_EAT = v end)
createToggle(farmToggleCard, "AUTO SPIN", function() return AUTO_SPIN end, function(v) AUTO_SPIN = v end)

local farmActions = makeCard(pages.Farming, 110)
local bringButton = makeButton(farmActions, "TP BRING FOOD", UDim2.fromOffset(10, 10), UDim2.new(0.48, -12, 0, 40), function() teleport(BRING_FOOD) end); bringButton.BackgroundColor3 = PURPLE_DARK
local nextFruitButton = makeButton(farmActions, "TP NEXT FRUIT", UDim2.new(0.5, 2, 0, 10), UDim2.new(0.48, -12, 0, 40), function() local fruit = getNextFruit(); local pos = getPosition(fruit); if pos then teleport(pos) end end); nextFruitButton.BackgroundColor3 = ORANGE
makeLabel(farmActions, "Auto Spin Delay: 3 seconds", UDim2.new(1, -20, 0, 25), UDim2.fromOffset(12, 62), 12, MUTED)

local espCard = makeCard(pages.ESP, 300)
makeLabel(espCard, "◎  ESP", UDim2.new(1, -24, 0, 35), UDim2.fromOffset(16, 10), 21, PURPLE)
makeLabel(espCard, "Select an ESP type to display", UDim2.new(1, -24, 0, 24), UDim2.fromOffset(16, 44), 12, MUTED)
local espStatus = makeLabel(espCard, "ESP is off", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(16, 260), 12, MUTED)
local espOptions = { {name = "Players", mode = "PLAYER"}, {name = "FeastFruit", mode = "FRUIT"}, {name = "Orbs", mode = "ORB"} }
local espButtons = {}
local function clearESP() for _, obj in ipairs(ESP_FOLDER:GetChildren()) do obj:Destroy() end; table.clear(espEntries) end
local function getAdornee(obj) if not obj then return nil end; if obj:IsA("BasePart") then return obj end; if obj:IsA("Model") then return obj.PrimaryPart or obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChildWhichIsA("BasePart", true) end; return obj:FindFirstChildWhichIsA("BasePart", true) end
local function getBounds(obj, adornee) if obj:IsA("BasePart") then return CFrame.new(), obj.Size elseif obj:IsA("Model") then local ok, cf, size = pcall(function() return obj:GetBoundingBox() end); if ok and cf and size then return adornee.CFrame:ToObjectSpace(cf), size end end; return CFrame.new(), adornee.Size end
local function addESP(obj, title, color)
    if not obj or not obj.Parent or espEntries[obj] then return end
    local adornee = getAdornee(obj); if not adornee then return end
    local relativeCF, size = getBounds(obj, adornee); if not size then return end
    local box = Instance.new("SelectionBox"); box.Name = "ESP_Outline_Only"; box.Adornee = obj:IsA("Model") and obj or adornee; box.Color3 = color; box.LineThickness = 0.045; box.SurfaceTransparency = 1; box.Transparency = 0; box.Parent = ESP_FOLDER
    local labelGui = Instance.new("BillboardGui"); labelGui.Name = "ESP_Name"; labelGui.Adornee = adornee; labelGui.AlwaysOnTop = true; labelGui.LightInfluence = 0; labelGui.Size = UDim2.fromOffset(150, 22); labelGui.StudsOffsetWorldSpace = Vector3.new(0, size.Y / 2 + 0.5, 0); labelGui.Parent = ESP_FOLDER
    local label = Instance.new("TextLabel"); label.Size = UDim2.fromScale(1, 1); label.BackgroundTransparency = 1; label.Text = title; label.TextColor3 = color; label.TextStrokeTransparency = 0; label.Font = Enum.Font.GothamBold; label.TextSize = 12; label.Parent = labelGui
    espEntries[obj] = {box = box, label = labelGui}
end
local function collectFruitTargets() local found = {}; for _, obj in ipairs(workspace:GetDescendants()) do if obj.Name == "FeastFruit" and (obj:IsA("BasePart") or obj:IsA("Model")) then table.insert(found, obj) end end; return found end
local function collectOrbTargets() local found = {}; for _, obj in ipairs(workspace:GetDescendants()) do if obj:IsA("BasePart") and string.find(string.lower(obj.Name), "orb", 1, true) then table.insert(found, obj) end end; return found end
local function updateESP()
    if ESP_MODE == "OFF" then clearESP(); return end
    local wanted = {}
    if ESP_MODE == "PLAYER" then for _, target in ipairs(Players:GetPlayers()) do if target ~= player and target.Character then local char = target.Character; local hum = char:FindFirstChildOfClass("Humanoid"); if hum and hum.Health > 0 and getAdornee(char) then wanted[char] = {text = target.DisplayName .. "  @" .. target.Name, color = WHITE} end end end
    elseif ESP_MODE == "FRUIT" then for _, obj in ipairs(collectFruitTargets()) do wanted[obj] = {text = "FeastFruit", color = WHITE} end
    elseif ESP_MODE == "ORB" then for _, obj in ipairs(collectOrbTargets()) do wanted[obj] = {text = "Orb", color = WHITE} end end
    for obj, data in pairs(wanted) do if obj and obj.Parent and not espEntries[obj] then pcall(addESP, obj, data.text, data.color) end end
    for obj, entry in pairs(espEntries) do if not wanted[obj] or not obj or not obj.Parent then if entry.box then entry.box:Destroy() end; if entry.label then entry.label:Destroy() end; espEntries[obj] = nil end end
end
local function setESP(mode) ESP_MODE = (ESP_MODE == mode) and "OFF" or mode; clearESP(); for _, data in ipairs(espOptions) do local b = espButtons[data.mode]; if b then local selected = ESP_MODE == data.mode; b.BackgroundColor3 = selected and PURPLE_DARK or BUTTON; b.Text = (selected and "✓  " or "○  ") .. data.name end end; espStatus.Text = ESP_MODE == "OFF" and "ESP is off" or ("Active: " .. ESP_MODE) end
for i, data in ipairs(espOptions) do espButtons[data.mode] = makeButton(espCard, "○  " .. data.name, UDim2.fromOffset(14, 82 + (i - 1) * 54), UDim2.new(1, -28, 0, 44), function() setESP(data.mode) end) end
makeLabel(espCard, "Real-size outline only • No fill", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(16, 220), 11, MUTED)

local playerListCard = makeCard(pages.Teleport, 340)
makeLabel(playerListCard, "Player list • Press TP to teleport", UDim2.new(1, -20, 0, 30), UDim2.fromOffset(12, 8), 14, WHITE)
local playerButtons = {}
local playerList = Instance.new("ScrollingFrame"); playerList.Size = UDim2.new(1, -20, 1, -95); playerList.Position = UDim2.fromOffset(10, 45); playerList.BackgroundColor3 = BG; playerList.BorderSizePixel = 0; playerList.ScrollBarThickness = 4; playerList.ScrollBarImageColor3 = MUTED; playerList.ScrollingEnabled, playerList.Active = true, true; playerList.AutomaticCanvasSize = Enum.AutomaticSize.None; playerList.CanvasSize = UDim2.new(0, 0, 0, 0); playerList.Parent = playerListCard; makeCorner(playerList, 10)
local playerLayout = Instance.new("UIListLayout"); playerLayout.Padding = UDim.new(0, 5); playerLayout.Parent = playerList
playerLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() playerList.CanvasSize = UDim2.new(0, 0, 0, math.ceil(playerLayout.AbsoluteContentSize.Y + 18)) end)
local playerPadding = Instance.new("UIPadding"); playerPadding.PaddingTop = UDim.new(0, 6); playerPadding.PaddingLeft = UDim.new(0, 6); playerPadding.PaddingRight = UDim.new(0, 6); playerPadding.Parent = playerList
local playerListStatus = makeLabel(playerListCard, "", UDim2.new(1, -125, 0, 28), UDim2.new(0, 12, 1, -40), 11, MUTED)
local function clearPlayerButtons() for _, row in ipairs(playerButtons) do row:Destroy() end; table.clear(playerButtons) end
local function teleportToPlayer(target) if not target or not target.Parent then playerListStatus.Text = "Player is no longer in the server"; return end; local targetRoot, myRoot = getRoot(target), getRoot(); if targetRoot and myRoot then myRoot.CFrame = targetRoot.CFrame * CFrame.new(0, 0, 3); playerListStatus.Text = "Teleported to: " .. target.Name else playerListStatus.Text = "Character not found" end end
local function refreshPlayerList()
    clearPlayerButtons()
    for _, target in ipairs(Players:GetPlayers()) do if target ~= player then local row = Instance.new("Frame"); row.Name = "PlayerRow_" .. target.Name; row.Size = UDim2.new(1, -4, 0, 40); row.BackgroundColor3 = BUTTON; row.BorderSizePixel = 0; row.Parent = playerList; makeCorner(row, 8); local nameLabel = makeLabel(row, target.Name, UDim2.new(1, -72, 1, 0), UDim2.fromOffset(10, 0), 12, WHITE); nameLabel.TextTruncate = Enum.TextTruncate.AtEnd; local tp = makeButton(row, "TP", UDim2.new(1, -58, 0, 4), UDim2.fromOffset(52, 32), function() teleportToPlayer(target) end); tp.BackgroundColor3 = PURPLE_DARK; table.insert(playerButtons, row) end end
    if #playerButtons == 0 then playerListStatus.Text = "No other players found" else playerListStatus.Text = #playerButtons .. " player(s) found" end
end
makeButton(playerListCard, "↻ Refresh", UDim2.new(1, -105, 1, -43), UDim2.fromOffset(92, 30), refreshPlayerList).BackgroundColor3 = PURPLE_DARK
Players.PlayerAdded:Connect(function() task.delay(1, refreshPlayerList) end); Players.PlayerRemoving:Connect(function() task.delay(0.2, refreshPlayerList) end); refreshPlayerList()

--==================================================
-- TRAITS MODULE (AUTO SELECT & RETURN)
--==================================================
local setupTraitModule = function(page)
    local RARITY_LIST = {"LEGENDARY", "EPIC", "RARE", "COMMON"}
    local TRAIT_LIST = {"Lifesteal", "Sprint Cost", "Jump Cost", "Bite Speed", "Healing", "XP Gain", "Move Speed", "Crit Chance", "Max Stamina", "Bite Reach", "Bite Damage", "Damage Taken", "Max Health"}
    local selectedRarity = RARITY_LIST[1]
    local selectedTrait = TRAIT_LIST[1]
    local autoSelect, autoReturn = false, true
    local lastSignature = ""
    local pickBusy, returnBusy = false, false
    local rerollCount, lastReturnAt = 0, 0
    local returnFails = 0

    local function matchList(text, list) if type(text) ~= "string" or text == "" then return nil end; local lower = string.lower(text); for _, name in ipairs(list) do if lower == string.lower(name) then return name end end; return nil end

    local function findRow() local traitsGui = PlayerGui:FindFirstChild("Traits"); if not traitsGui then return nil end; local frame = traitsGui:FindFirstChild("Frame"); local row = frame and frame:FindFirstChild("Row"); if row then return row end; for _, obj in ipairs(traitsGui:GetDescendants()) do if obj.Name == "Row" and obj:FindFirstChild("Card1") then return obj end end; return nil end
    local function findCard(row, index) local direct = row:FindFirstChild("Card" .. index); if direct then return direct end; for _, obj in ipairs(row:GetDescendants()) do if obj.Name == "Card" .. index then return obj end end; return nil end
    local function readCard(card, index) if not card or not card.Visible then return nil end; local face = card:FindFirstChild("Face") or card; local rarity, trait; for _, obj in ipairs(face:GetDescendants()) do if obj:IsA("TextLabel") or obj:IsA("TextButton") then rarity = rarity or matchList(obj.Text, RARITY_LIST); trait = trait or matchList(obj.Text, TRAIT_LIST) end; if rarity and trait then break end end; if not rarity or not trait then return nil end; return {Index = index, Rarity = rarity, Trait = trait, Card = card} end
    local function getBestMatch(row) local candidates = {}; for i = 1, 3 do local data = readCard(findCard(row, i), i); if data and data.Rarity == selectedRarity and data.Trait == selectedTrait then table.insert(candidates, data) end end; return candidates[1], candidates end

    local function trySelect(match)
        local remotes = ReplicatedStorage:FindFirstChild("Remotes"); if not remotes then return false, "Thiếu Remotes folder" end
        local pickTrait = remotes:FindFirstChild("PickTrait"); if not pickTrait then return false, "Thiếu PickTrait Remote" end
        local ok = pcall(function() pickTrait:FireServer(match.Index) end); if not ok then return false, "Lỗi FireServer" end
        local traitOffer = remotes:FindFirstChild("TraitOffer"); if traitOffer then pcall(function() traitOffer:FireServer(match.Index) end) end
        return true, "Đã chọn thẻ " .. match.Index
    end

    local function safeClick(button)
        if not button or not button:IsA("GuiButton") then return false end
        local env = (getgenv and getgenv()) or _G
        if type(env.firesignal) == "function" then local ok = pcall(env.firesignal, button.Activated); if ok then return true end end
        local pos = button.AbsolutePosition; local size = button.AbsoluteSize; local center = pos + (size / 2)
        pcall(function() VirtualUser:CaptureController(); VirtualUser:Button1Down(center); task.wait(0.05); VirtualUser:Button1Up(center) end)
        return true
    end

    local function returnToMenu()
        local titleScreen = PlayerGui:FindFirstChild("TitleScreen")
        if not (titleScreen and titleScreen.Enabled == true) then
            local hud = PlayerGui:FindFirstChild("HUD"); local menuButton = hud and hud:FindFirstChild("Menu") and hud.Menu:FindFirstChild("TitleButton")
            if not menuButton then return false, "Không tìm thấy nút Menu" end
            if not safeClick(menuButton) then return false, "Không click được Menu" end
            
            -- CHỜ MENU MỞ (Tối đa 5s)
            local startWait = os.clock()
            repeat task.wait(0.2) until (PlayerGui:FindFirstChild("TitleScreen") and PlayerGui.TitleScreen.Enabled == true) or (os.clock() - startWait > 5)
            
            titleScreen = PlayerGui:FindFirstChild("TitleScreen")
            if not (titleScreen and titleScreen.Enabled == true) then return false, "Menu không mở" end
        end
        
        -- CHỜ NÚT PLAY XUẤT HIỆN (Tối đa 15s)
        local playButton
        local startWaitPlay = os.clock()
        repeat
            task.wait(0.2)
            for _, obj in ipairs(titleScreen:GetDescendants()) do
                if obj:IsA("TextButton") and obj.Text == "PLAY" and obj.Visible and obj.Active then
                    if obj.AbsoluteSize.X > 0 and obj.AbsoluteSize.Y > 0 then
                        playButton = obj
                        break
                    end
                end
            end
        until playButton ~= nil or (os.clock() - startWaitPlay > 15)
        
        if not playButton then return false, "Hết 15s không thấy nút PLAY" end
        
        -- Đợi thêm 0.5s cho màn hình loading biến mất
        task.wait(0.5)
        
        if not safeClick(playButton) then return false, "Không click được PLAY" end
        return true, "Đã bấm PLAY"
    end

    local headCard = makeCard(page, 96); headCard.LayoutOrder = 1
    makeLabel(headCard, "♜  TRAITS", UDim2.new(1, -24, 0, 32), UDim2.fromOffset(16, 12), 20, PURPLE)
    local headInfo = makeLabel(headCard, "Auto pick the best card on the Trait board.\nFilters apply live - no extra window.", UDim2.new(1, -24, 0, 40), UDim2.fromOffset(16, 48), 11, MUTED); headInfo.TextWrapped = true

    local autoCard = makeCard(page, 132); autoCard.LayoutOrder = 2
    local statusLabel = makeLabel(autoCard, "READY | waiting for the Trait board...", UDim2.new(1, -20, 0, 46), UDim2.fromOffset(12, 74), 11, MUTED); statusLabel.TextWrapped = true
    local autoButton = makeButton(autoCard, "AUTO SELECT  [OFF]", UDim2.fromOffset(10, 12), UDim2.new(1, -20, 0, 48), function() autoSelect = not autoSelect; autoButton.Text = "AUTO SELECT  " .. (autoSelect and "[ON]" or "[OFF]"); autoButton.BackgroundColor3 = autoSelect and PURPLE_DARK or BUTTON; if not autoSelect then statusLabel.Text = "OFF | paused"; statusLabel.TextColor3 = MUTED; lastSignature = "" end end)

    local dropdownLayer = Instance.new("Frame"); dropdownLayer.Name = "TraitDropdownLayer"; dropdownLayer.Size = UDim2.fromScale(1, 1); dropdownLayer.BackgroundTransparency = 1; dropdownLayer.Visible = false; dropdownLayer.ZIndex = 200; dropdownLayer.Parent = gui
    local dropdownBackdrop = Instance.new("TextButton"); dropdownBackdrop.Size = UDim2.fromScale(1, 1); dropdownBackdrop.BackgroundTransparency = 1; dropdownBackdrop.Text = ""; dropdownBackdrop.AutoButtonColor = false; dropdownBackdrop.ZIndex = 200; dropdownBackdrop.Parent = dropdownLayer
    local dropdownPopup = Instance.new("Frame"); dropdownPopup.BackgroundColor3 = Color3.fromRGB(16, 16, 18); dropdownPopup.BorderSizePixel = 0; dropdownPopup.Visible = false; dropdownPopup.ZIndex = 201; dropdownPopup.Parent = dropdownLayer; makeCorner(dropdownPopup, 10); makeStroke(dropdownPopup, PURPLE_DARK, 1.2)
    local dropdownList = Instance.new("ScrollingFrame"); dropdownList.Size = UDim2.fromScale(1, 1); dropdownList.BackgroundTransparency = 1; dropdownList.BorderSizePixel = 0; dropdownList.ScrollBarThickness = 4; dropdownList.ScrollBarImageColor3 = MUTED; dropdownList.ScrollingEnabled, dropdownList.Active = true, true; dropdownList.CanvasSize = UDim2.new(0, 0, 0, 0); dropdownList.ZIndex = 202; dropdownList.Parent = dropdownPopup
    local dropdownLayout = Instance.new("UIListLayout"); dropdownLayout.Padding = UDim.new(0, 4); dropdownLayout.SortOrder = Enum.SortOrder.LayoutOrder; dropdownLayout.Parent = dropdownList
    local dropdownPadding = Instance.new("UIPadding"); dropdownPadding.PaddingTop = UDim.new(0, 4); dropdownPadding.PaddingBottom = UDim.new(0, 4); dropdownPadding.PaddingLeft = UDim.new(0, 4); dropdownPadding.PaddingRight = UDim.new(0, 4); dropdownPadding.Parent = dropdownList
    local dropdownOpen, dropdownArrowReset = false, nil

    local function closeDropdown() dropdownOpen = false; dropdownPopup.Visible = false; dropdownLayer.Visible = false; if dropdownArrowReset then dropdownArrowReset() end; for _, child in ipairs(dropdownList:GetChildren()) do if child:IsA("GuiButton") then child:Destroy() end end end
    dropdownBackdrop.MouseButton1Click:Connect(closeDropdown)

    local function openDropdown(header, options, current, onPick)
        for _, child in ipairs(dropdownList:GetChildren()) do if child:IsA("GuiButton") then child:Destroy() end end
        local itemHeight, itemPad, maxHeight = 34, 4, 260; local fullHeight = #options * (itemHeight + itemPad) + 8; local height = math.min(fullHeight, maxHeight)
        local headerX, headerY = header.AbsolutePosition.X, header.AbsolutePosition.Y; local headerW, headerH = header.AbsoluteSize.X, header.AbsoluteSize.Y
        if not headerW or headerW < 80 then headerW = 180 end; if not headerH or headerH <= 0 then headerH = 42 end
        local boxX = math.max(6, math.min(headerX, viewport.X - headerW - 6)); local boxY = headerY + headerH + 4; if boxY + height > viewport.Y - 6 then boxY = math.max(6, headerY - height - 4) end
        dropdownPopup.Size = UDim2.fromOffset(headerW, height); dropdownPopup.Position = UDim2.fromOffset(boxX, boxY); dropdownList.CanvasSize = UDim2.new(0, 0, 0, fullHeight); dropdownList.CanvasPosition = Vector2.new(0, 0)
        for i, option in ipairs(options) do
            local isCurrent = (option == current); local b = Instance.new("TextButton"); b.Size = UDim2.new(1, -8, 0, itemHeight); b.BackgroundColor3 = isCurrent and PURPLE_DARK or Color3.fromRGB(28, 28, 31); b.BorderSizePixel = 0; b.AutoButtonColor = false; b.Text = (isCurrent and "✓  " or "     ") .. option; b.TextColor3 = WHITE; b.Font = Enum.Font.GothamBold; b.TextSize = 12; b.TextXAlignment = Enum.TextXAlignment.Left; b.LayoutOrder = i; b.ZIndex = 202; b.Parent = dropdownList; makeCorner(b, 8)
            b.MouseEnter:Connect(function() if option ~= current then b.BackgroundColor3 = Color3.fromRGB(44, 62, 78) end end); b.MouseLeave:Connect(function() b.BackgroundColor3 = (option == current) and PURPLE_DARK or Color3.fromRGB(28, 28, 31) end)
            b.MouseButton1Click:Connect(function() closeDropdown(); onPick(option) end)
        end
        dropdownPopup.Visible = true; dropdownLayer.Visible = true; dropdownOpen = true
    end

    local function makeDropdown(parent, position, options, current, onPick)
        local header = Instance.new("TextButton"); header.Size = UDim2.new(1, -20, 0, 42); header.Position = position; header.BackgroundColor3 = BUTTON; header.BorderSizePixel = 0; header.AutoButtonColor = false; header.Text = ""; header.Parent = parent; makeCorner(header, 10)
        local valueLabel = makeLabel(header, "", UDim2.new(1, -48, 1, 0), UDim2.fromOffset(12, 0), 13, WHITE); valueLabel.TextYAlignment = Enum.TextYAlignment.Center; valueLabel.TextTruncate = Enum.TextTruncate.AtEnd
        local arrow = makeLabel(header, "▾", UDim2.new(0, 30, 1, 0), UDim2.new(1, -36, 0, 0), 16, MUTED); arrow.TextXAlignment = Enum.TextXAlignment.Center; arrow.TextYAlignment = Enum.TextYAlignment.Center
        header.MouseButton1Click:Connect(function() if dropdownOpen then closeDropdown(); return end; dropdownArrowReset = function() arrow.Text = "▾" end; arrow.Text = "▴"; openDropdown(header, options, valueLabel.Text, function(option) valueLabel.Text = option; onPick(option) end) end)
        valueLabel.Text = current; return header
    end

    local rarityCard = makeCard(page, 104); rarityCard.LayoutOrder = 3
    makeLabel(rarityCard, "RARITY FILTER", UDim2.new(1, -20, 0, 22), UDim2.fromOffset(12, 10), 11, MUTED)
    makeDropdown(rarityCard, UDim2.fromOffset(10, 40), RARITY_LIST, selectedRarity, function(option) selectedRarity = option; lastSignature = "" end)

    local listCard = makeCard(page, 104); listCard.LayoutOrder = 4
    makeLabel(listCard, "TRAIT FILTER  •  " .. #TRAIT_LIST .. " traits", UDim2.new(1, -20, 0, 22), UDim2.fromOffset(12, 10), 11, MUTED)
    makeDropdown(listCard, UDim2.fromOffset(10, 40), TRAIT_LIST, selectedTrait, function(option) selectedTrait = option; lastSignature = "" end)

    page:GetPropertyChangedSignal("Visible"):Connect(function() if not page.Visible and dropdownOpen then closeDropdown() end end)
    main:GetPropertyChangedSignal("Visible"):Connect(function() if not main.Visible and dropdownOpen then closeDropdown() end end)

    local returnCard = makeCard(page, 138); returnCard.LayoutOrder = 5
    local returnButton = makeButton(returnCard, "AUTO RETURN  [ON]", UDim2.fromOffset(10, 10), UDim2.new(1, -20, 0, 44), function() autoReturn = not autoReturn; returnButton.Text = "AUTO RETURN  " .. (autoReturn and "[ON]" or "[OFF]"); returnButton.BackgroundColor3 = autoReturn and PURPLE_DARK or BUTTON; lastReturnAt = 0 end)
    returnButton.BackgroundColor3 = PURPLE_DARK
    makeButton(returnCard, "RETURN TO MENU NOW (TEST)", UDim2.fromOffset(10, 62), UDim2.new(1, -20, 0, 38), function() if returnBusy then return end; returnBusy = true; statusLabel.Text = "RETURN | opening menu..."; statusLabel.TextColor3 = YELLOW; task.spawn(function() local ok, message = returnToMenu(); statusLabel.Text = ok and "RETURN | back at the PLAY screen" or ("RETURN FAILED | " .. tostring(message)); statusLabel.TextColor3 = ok and GREEN or RED; task.wait(1); returnBusy = false end) end)
    makeLabel(returnCard, "No matching card -> Menu -> wait 3s -> PLAY", UDim2.new(1, -20, 0, 30), UDim2.fromOffset(12, 104), 10, MUTED)

    task.spawn(function()
        while page.Parent do
            task.wait(0.25)
            if autoSelect and not pickBusy then
                local row = findRow()
                if not row then statusLabel.Text = "READY | waiting for the Trait board..."; statusLabel.TextColor3 = MUTED; lastSignature = "" else
                    local best, candidates = getBestMatch(row)
                    if best then
                        local signature = ""; for _, data in ipairs(candidates) do signature = signature .. data.Index .. ":" .. data.Rarity .. ":" .. data.Trait .. "|" end
                        if signature ~= lastSignature then lastSignature = signature; pickBusy = true; local ok, message = trySelect(best); statusLabel.Text = ok and ("PICKED #" .. best.Index .. "  •  " .. best.Rarity .. "  •  " .. best.Trait) or ("ERROR | " .. tostring(message)); statusLabel.TextColor3 = ok and GREEN or RED; if ok then rerollCount = 0 end; task.delay(1, function() pickBusy = false end) end
                    elseif not returnBusy then
                        lastSignature = ""
                        if autoReturn and rerollCount < 60 then
                            if os.clock() - lastReturnAt >= 5 then
                                returnBusy = true; lastReturnAt = os.clock(); rerollCount += 1; statusLabel.Text = "NO MATCH | " .. selectedRarity .. " · " .. selectedTrait .. " | đổi lại lần " .. rerollCount; statusLabel.TextColor3 = YELLOW
                                task.spawn(function()
                                    local ok, message = returnToMenu()
                                    if ok then returnFails = 0; statusLabel.Text = "RETURN | đang chờ bàn trait mới..."; statusLabel.TextColor3 = GREEN; task.wait(3)
                                    else returnFails += 1; statusLabel.Text = "RETURN FAILED | " .. tostring(message); statusLabel.TextColor3 = RED; task.wait(6); if returnFails >= 3 then autoReturn = false; rerollCount = 0; returnButton.Text = "AUTO RETURN  [OFF]"; returnButton.BackgroundColor3 = BUTTON; statusLabel.Text = "RETURN OFF | Executor không bấm menu được"; statusLabel.TextColor3 = RED end end
                                    returnBusy = false
                                end)
                            end
                        else statusLabel.Text = autoReturn and "NO MATCH | đã đổi 60 lần - đổi filter khác" or "NO MATCH | bật AUTO RETURN để tự về menu đổi lại"; statusLabel.TextColor3 = YELLOW end
                    end
                end
            end
        end
    end)
end
setupTraitModule(pages.Traits)

-- CÁC PHẦN CÒN LẠI (Settings, Music, About...)
local settingsCard = makeCard(pages.Settings, 350)
makeLabel(settingsCard, "SETTINGS", UDim2.new(1, -20, 0, 30), UDim2.fromOffset(12, 10), 18, PURPLE)
local monitorButton = makeButton(settingsCard, "PICKUP MONITOR  [OFF]", UDim2.fromOffset(10, 52), UDim2.new(1, -20, 0, 42), function() MONITOR_ENABLED = not MONITOR_ENABLED; monitorButton.Text = "PICKUP MONITOR  " .. (MONITOR_ENABLED and "[ON]" or "[OFF]"); monitorButton.BackgroundColor3 = MONITOR_ENABLED and PURPLE_DARK or BUTTON end)
local antiAfkButton = makeButton(settingsCard, "ANTI-AFK  [ON]", UDim2.fromOffset(10, 102), UDim2.new(1, -20, 0, 42), function() ANTI_AFK_ENABLED = not ANTI_AFK_ENABLED; lastAntiAfk = os.clock(); antiAfkButton.Text = "ANTI-AFK  " .. (ANTI_AFK_ENABLED and "[ON]" or "[OFF]"); antiAfkButton.BackgroundColor3 = ANTI_AFK_ENABLED and PURPLE_DARK or BUTTON end)
antiAfkButton.BackgroundColor3 = PURPLE_DARK
local antiAfkLabel = makeLabel(settingsCard, "Anti-AFK: Starting...", UDim2.new(1, -20, 0, 22), UDim2.fromOffset(12, 152), 12, GREEN)

local menuBusy = false
local menuStatus = makeLabel(settingsCard, "Return to menu: Ready", UDim2.new(1, -20, 0, 22), UDim2.fromOffset(12, 228), 12, MUTED)
local menuControllerButton = makeButton(settingsCard, "RETURN TO MENU  (WAIT 3 SECONDS → PLAY)", UDim2.fromOffset(10, 184), UDim2.new(1, -20, 0, 40), function()
    if menuBusy then return end
    menuBusy = true
    menuControllerButton.Text = "PROCESSING..."
    menuControllerButton.BackgroundColor3 = ORANGE
    menuStatus.TextColor3 = YELLOW
    menuStatus.Text = "Opening in-game menu..."
    task.spawn(function()
        local function finish(message, color) menuStatus.Text = message; menuStatus.TextColor3 = color or MUTED; menuControllerButton.Text = "RETURN TO MENU  (WAIT 3 SECONDS → PLAY)"; menuControllerButton.BackgroundColor3 = PURPLE_DARK; menuBusy = false end
        local titleScreen = PlayerGui:FindFirstChild("TitleScreen")
        local hud = PlayerGui:FindFirstChild("HUD")
        local alreadyAtMenu = titleScreen and titleScreen.Enabled == true
        if not alreadyAtMenu then
            local menuButton = hud and hud:FindFirstChild("Menu") and hud.Menu:FindFirstChild("TitleButton")
            if not menuButton or not menuButton:IsA("GuiButton") then finish("HUD.Menu.TitleButton not found", RED) return end
            local env = (getgenv and getgenv()) or _G
            if type(env.firesignal) ~= "function" then finish("Executor does not support firesignal", RED) return end
            local fired = pcall(env.firesignal, menuButton.Activated)
            if not fired then finish("Could not activate the Menu button", RED) return end
        end
        menuStatus.Text = "Menu activated — waiting 3 seconds..."
        menuStatus.TextColor3 = YELLOW
        task.wait(3)
        titleScreen = PlayerGui:FindFirstChild("TitleScreen")
        if not titleScreen or titleScreen.Enabled ~= true then finish("Menu did not open; try again", RED) return end
        local playButton
        for _, obj in ipairs(titleScreen:GetDescendants()) do if obj:IsA("TextButton") and obj.Text == "PLAY" and obj.Visible and obj.Active then playButton = obj break end end
        task.wait(0.5)
        if not playButton then finish("PLAY button not found", RED) return end
        local env = (getgenv and getgenv()) or _G
        if type(env.firesignal) ~= "function" then finish("Executor does not support firesignal", RED) return end
        local fired = pcall(env.firesignal, playButton.Activated)
        if not fired then finish("Could not activate PLAY", RED) return end
        task.wait(0.25)
        finish("PLAY activated — returning to game", GREEN)
    end)
end)
menuControllerButton.BackgroundColor3 = PURPLE_DARK

local rejoinButton = makeButton(settingsCard, "REJOIN SERVER", UDim2.fromOffset(10, 260), UDim2.new(1, -20, 0, 40), function() pcall(function() TeleportService:Teleport(game.PlaceId, player) end) end); rejoinButton.BackgroundColor3 = ORANGE

local musicCard = makeCard(pages["Music Player"], 260)
makeLabel(musicCard, "♫  MUSIC PLAYER", UDim2.new(1, -24, 0, 32), UDim2.fromOffset(14, 10), 19, WHITE)
makeLabel(musicCard, "Enter a Roblox Sound ID, then press PLAY", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(14, 43), 11, MUTED)
local soundIdBox = Instance.new("TextBox"); soundIdBox.Size = UDim2.new(1, -28, 0, 42); soundIdBox.Position = UDim2.fromOffset(14, 76); soundIdBox.BackgroundColor3 = BG; soundIdBox.TextColor3 = WHITE; soundIdBox.PlaceholderColor3 = MUTED; soundIdBox.PlaceholderText = "Enter Sound ID..."; soundIdBox.Text = ""; soundIdBox.ClearTextOnFocus = false; soundIdBox.Font = Enum.Font.Gotham; soundIdBox.TextSize = 13; soundIdBox.Parent = musicCard; makeCorner(soundIdBox, 9); makeStroke(soundIdBox, Color3.fromRGB(65,65,67), 1)
local musicStatus = makeLabel(musicCard, "No music playing", UDim2.new(1, -28, 0, 22), UDim2.fromOffset(14, 124), 11, MUTED)
local musicSound = SoundService:FindFirstChild("FeastFruitHubMusic")
if not musicSound then musicSound = Instance.new("Sound"); musicSound.Name = "FeastFruitHubMusic"; musicSound.Looped = true; musicSound.Parent = SoundService end
musicSound.Volume = 1
gui.Destroying:Connect(function() pcall(function() musicSound:Stop() end) end)
local function playMusic() local id = (soundIdBox.Text or ""):match("%d+"); if not id then musicStatus.Text = "Invalid Sound ID"; return end; musicSound:Stop(); musicSound.SoundId = "rbxassetid://" .. id; musicSound:Play(); musicStatus.Text = "Playing ID: " .. id end
local playMusicButton = makeButton(musicCard, "PLAY", UDim2.fromOffset(14, 158), UDim2.new(0.31, -12, 0, 40), playMusic)
local pauseMusicButton = makeButton(musicCard, "PAUSE", UDim2.new(0.345, 0, 0, 158), UDim2.new(0.31, -12, 0, 40), function() if musicSound.IsPlaying then musicSound:Pause(); musicStatus.Text = "Paused" end end)
local stopMusicButton = makeButton(musicCard, "STOP", UDim2.new(0.69, -2, 0, 158), UDim2.new(0.31, -12, 0, 40), function() musicSound:Stop(); musicStatus.Text = "Music stopped" end)

local aboutCard = makeCard(pages.About, 245)
makeLabel(aboutCard, "FEASTFRUIT HUB", UDim2.new(1, -28, 0, 38), UDim2.fromOffset(16, 14), 23, WHITE)
makeLabel(aboutCard, "V15.2  •  BLACK CHILL", UDim2.new(1, -28, 0, 25), UDim2.fromOffset(16, 54), 13, MUTED)
local aboutText = makeLabel(aboutCard, "Welcome, bekendzggg!\n\nThank you for using FEASTFRUIT HUB.\nThe BLACK CHILL interface features a clean monochrome design optimized for mobile.\n\n• Navigation Sidebar\n• Outline ESP\n• Player Teleport\n• Music Player\n• Pickup Monitor", UDim2.new(1, -32, 1, -95), UDim2.fromOffset(16, 88), 13, MUTED); aboutText.TextWrapped = true; aboutText.TextYAlignment = Enum.TextYAlignment.Top

local avatarButton = Instance.new("ImageButton"); avatarButton.Name = "AvatarButton"; avatarButton.Size = UDim2.fromOffset(62, 62); avatarButton.Position = UDim2.new(0, 18, 0.45, 0); avatarButton.BackgroundColor3 = PANEL; avatarButton.BorderSizePixel = 0; avatarButton.Image = DEFAULT_AVATAR_ID; avatarButton.ScaleType = Enum.ScaleType.Crop; avatarButton.Visible = false; avatarButton.Active = true; avatarButton.Parent = gui; makeCorner(avatarButton, 100); makeStroke(avatarButton, PURPLE, 3)

local savedMenuPosition = main.Position
local minimized = false
local function minimizeMenu() if minimized then return end; savedMenuPosition = main.Position; main.Visible, avatarButton.Visible, minimized = false, true, true end
local function restoreMenu() if not minimized then return end; main.Position = savedMenuPosition; main.Visible, avatarButton.Visible, minimized = true, false, false end
minimize.MouseButton1Click:Connect(minimizeMenu); avatarButton.MouseButton1Click:Connect(restoreMenu)

local avatarDragging, avatarDragStart, avatarStartPosition = false, nil, nil
avatarButton.InputBegan:Connect(function(input) if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then avatarDragging, avatarDragStart, avatarStartPosition = true, input.Position, avatarButton.Position end end)
UserInputService.InputChanged:Connect(function(input) if avatarDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then local delta = input.Position - avatarDragStart; avatarButton.Position = UDim2.new(avatarStartPosition.X.Scale, avatarStartPosition.X.Offset + delta.X, avatarStartPosition.Y.Scale, avatarStartPosition.Y.Offset + delta.Y) end end)
UserInputService.InputEnded:Connect(function(input) if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then avatarDragging = false end end)

local monitorText = Instance.new("TextLabel"); monitorText.Name = "PickupMonitor"; monitorText.Size = UDim2.fromOffset(240, 65); monitorText.Position = UDim2.new(0, 12, 1, -110); monitorText.BackgroundTransparency = 1; monitorText.TextColor3 = WHITE; monitorText.Font = Enum.Font.GothamBold; monitorText.TextSize = 13; monitorText.TextXAlignment = Enum.TextXAlignment.Left; monitorText.TextYAlignment = Enum.TextYAlignment.Top; monitorText.RichText = true; monitorText.Visible = false; monitorText.ZIndex = 100; monitorText.Parent = gui

local function trackPickup(tbl, obj) if obj and not tbl[obj] then tbl[obj] = os.clock() end end
local function updateTracking(tbl, samples) for obj, started in pairs(tbl) do local exists = false; pcall(function() exists = obj:IsDescendantOf(workspace) end); if not exists then local elapsed = os.clock() - started; if elapsed > 0 and elapsed < 60 then addSample(samples, elapsed) end; tbl[obj] = nil elseif os.clock() - started > 60 then tbl[obj] = nil end end end

task.spawn(function() while gui.Parent do local v = readBagFood(); if v ~= nil then cachedBag = v end; task.wait(0.1) end end)
task.spawn(function() while gui.Parent do local v = readFeast(); if v ~= nil then cachedFeast = v end; task.wait(0.2) end end)

task.spawn(function()
    while gui.Parent do
        if ANTI_AFK_ENABLED and os.clock() - lastAntiAfk >= ANTI_AFK_DELAY then
            local ok = pcall(function() VirtualUser:CaptureController(); VirtualUser:Button1Down(Vector2.new(250, 250)); VirtualUser:Button1Up(Vector2.new(250, 250)) end)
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
        updateTracking(eventTracking, eventSamples); updateTracking(orbTracking, orbSamples)
        monitorText.Visible = MONITOR_ENABLED
        if MONITOR_ENABLED then monitorText.Text = '<font color="#D8D8D8">ORB: ' .. formatAverage(orbSamples) .. ' / 10</font>\n' .. '<font color="#AFAFAF">EVENT: ' .. formatAverage(eventSamples) .. ' / 10</font>' end
        task.wait(0.1)
    end
end)

task.spawn(function() while gui.Parent do if ESP_MODE ~= "OFF" then local ok, err = pcall(updateESP); if not ok then log("ESP error:", err) end end; task.wait(ESP_REFRESH) end end)

task.spawn(function()
    while gui.Parent do
        if cachedBag ~= nil then bagLabel.Text = "BAG: " .. cachedBag .. "/10"; bagLabel.TextColor3 = cachedBag >= 10 and GREEN or WHITE end
        if cachedFeast ~= nil then feastLabel.Text = "FEAST: " .. cachedFeast .. "/10" end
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
            if ok and list then for _, prompt in ipairs(list) do activatePrompt(prompt) end end
        end
        if AUTO_SPIN and now - lastSpin >= SPIN_DELAY then
            lastSpin = now
            local spin = getSpinButton()
            if spin and spin:IsA("GuiButton") and spin.Visible and spin.Active then
                local env = (getgenv and getgenv()) or _G
                if type(env.firesignal) == "function" then pcall(env.firesignal, spin.Activated) end
            end
        end
        task.wait(0.2)
    end
end)

task.spawn(function()
    while gui.Parent do
        if AUTO_EXP and os.clock() - lastOrbTeleport >= ORB_DELAY then
            local orb = farmOneOrb()
            if orb then trackPickup(orbTracking, orb); lastOrbTeleport = os.clock() end
        end
        task.wait(ORB_DELAY)
    end
end)

task.spawn(function()
    while gui.Parent do
        if AUTO_FARM then
            local now = os.clock()
            local elapsed = now - stateStart
            if CYCLE_STATE == "IDLE" then CYCLE_STATE, stateStart = "COLLECT", now; lastFruitTeleport = 0; resetFruitCycle()
            elseif CYCLE_STATE == "COLLECT" then
                stateLabel.Text = string.format("STATE: COLLECT (%.1f/%.1fs)", elapsed, COLLECT_TIME)
                if elapsed >= COLLECT_TIME then CYCLE_STATE, stateStart = "WAIT", now
                elseif now - lastFruitTeleport >= FRUIT_DELAY then
                    local fruit = getNextFruit(); local pos = getPosition(fruit)
                    if pos then teleport(pos); trackPickup(eventTracking, fruit); lastFruitTeleport = now end
                end
            elseif CYCLE_STATE == "WAIT" then
                stateLabel.Text = string.format("STATE: WAIT %.1fs", math.max(0, WAIT_AFTER - elapsed))
                if elapsed >= WAIT_AFTER then teleport(BRING_FOOD); CYCLE_STATE, stateStart = "BRING", now end
            elseif CYCLE_STATE == "BRING" then
                stateLabel.Text = string.format("STATE: BRING (%.1f/%.1fs)", elapsed, WAIT_BRING)
                if elapsed >= WAIT_BRING then CYCLE_STATE, stateStart = "IDLE", now; resetFruitCycle() end
            end
        else
            if CYCLE_STATE ~= "IDLE" then CYCLE_STATE, stateStart = "IDLE", os.clock(); lastFruitTeleport = 0 end
            stateLabel.Text = "STATE: IDLE (0s)"
        end
        task.wait(0.05)
    end
end)

player.CharacterAdded:Connect(function() task.wait(1); resetFruitCycle(); clearESP(); if AUTO_FARM then CYCLE_STATE, stateStart = "IDLE", os.clock() end end)
gui.Destroying:Connect(function() pcall(clearESP); if ESP_FOLDER and ESP_FOLDER.Parent then ESP_FOLDER:Destroy() end end)

main.Visible = false
local splash = Instance.new("Frame"); splash.Name = "BlackChillSplash"; splash.Size = UDim2.fromScale(1, 1); splash.BackgroundColor3 = Color3.fromRGB(5, 5, 6); splash.BorderSizePixel = 0; splash.ZIndex = 200; splash.Parent = gui
local splashImage = Instance.new("ImageLabel"); splashImage.Size = UDim2.fromScale(1, 1); splashImage.BackgroundTransparency = 1; splashImage.Image = BACKGROUND_IMAGE_ID; splashImage.ImageTransparency = 0.10; splashImage.ScaleType = Enum.ScaleType.Crop; splashImage.ZIndex = 200; splashImage.Parent = splash
task.spawn(function()
    local function loadStartupImage(imageObject)
        imageObject.Image = BACKGROUND_IMAGE_ID
        local ok = pcall(function() ContentProvider:PreloadAsync({imageObject}) end)
        if ok and imageObject.IsLoaded then return end
        local id = BACKGROUND_IMAGE_ID:match("(%d+)")
        if id then imageObject.Image = "rbxthumb://type=Asset&id=" .. id .. "&w=420&h=420"; pcall(function() ContentProvider:PreloadAsync({imageObject}) end) end
    end
    loadStartupImage(backgroundImage)
    loadStartupImage(splashImage)
end)
local splashShade = Instance.new("Frame"); splashShade.Size = UDim2.fromScale(1, 1); splashShade.BackgroundColor3 = Color3.new(0,0,0); splashShade.BackgroundTransparency = 0.68; splashShade.BorderSizePixel = 0; splashShade.ZIndex = 201; splashShade.Parent = splash
local splashAvatar = Instance.new("ImageLabel"); splashAvatar.Size = UDim2.fromOffset(82, 82); splashAvatar.AnchorPoint = Vector2.new(0.5, 0.5); splashAvatar.Position = UDim2.new(0.5, 0, 0.38, 0); splashAvatar.BackgroundColor3 = BUTTON; splashAvatar.Image = DEFAULT_AVATAR_ID; splashAvatar.ZIndex = 202; splashAvatar.Parent = splash
local splashCorner = Instance.new("UICorner"); splashCorner.CornerRadius = UDim.new(1, 0); splashCorner.Parent = splashAvatar
local splashStroke = Instance.new("UIStroke"); splashStroke.Color = WHITE; splashStroke.Thickness = 1.5; splashStroke.Parent = splashAvatar
local splashTitle = Instance.new("TextLabel"); splashTitle.Size = UDim2.new(1, -30, 0, 34); splashTitle.Position = UDim2.new(0, 15, 0.53, 0); splashTitle.BackgroundTransparency = 1; splashTitle.Text = "FEASTFRUIT HUB"; splashTitle.TextColor3 = WHITE; splashTitle.Font = Enum.Font.GothamBold; splashTitle.TextSize = 22; splashTitle.ZIndex = 202; splashTitle.Parent = splash
local splashGreeting = Instance.new("TextLabel"); splashGreeting.Size = UDim2.new(1, -30, 0, 26); splashGreeting.Position = UDim2.new(0, 15, 0.59, 0); splashGreeting.BackgroundTransparency = 1; splashGreeting.Text = "Welcome, bekendzggg!"; splashGreeting.TextColor3 = MUTED; splashGreeting.Font = Enum.Font.Gotham; splashGreeting.TextSize = 14; splashGreeting.ZIndex = 202; splashGreeting.Parent = splash
local progressBack = Instance.new("Frame"); progressBack.Size = UDim2.new(0.62, 0, 0, 6); progressBack.AnchorPoint = Vector2.new(0.5, 0.5); progressBack.Position = UDim2.new(0.5, 0, 0.69, 0); progressBack.BackgroundColor3 = Color3.fromRGB(55,55,57); progressBack.BorderSizePixel = 0; progressBack.ZIndex = 202; progressBack.Parent = splash; makeCorner(progressBack, 6)
local progressFill = Instance.new("Frame"); progressFill.Size = UDim2.new(0, 0, 1, 0); progressFill.BackgroundColor3 = WHITE; progressFill.BorderSizePixel = 0; progressFill.ZIndex = 203; progressFill.Parent = progressBack; makeCorner(progressFill, 6)
local progressText = Instance.new("TextLabel"); progressText.Size = UDim2.new(1, 0, 0, 22); progressText.Position = UDim2.new(0, 0, 0.72, 0); progressText.BackgroundTransparency = 1; progressText.Text = "LOADING • BLACK CHILL"; progressText.TextColor3 = MUTED; progressText.Font = Enum.Font.Gotham; progressText.TextSize = 10; progressText.ZIndex = 202; progressText.Parent = splash
local TweenService = game:GetService("TweenService")
TweenService:Create(progressFill, TweenInfo.new(3, Enum.EasingStyle.Linear), {Size = UDim2.new(1,0,1,0)}):Play()
task.delay(3, function() if gui and gui.Parent then splash:Destroy(); main.Visible = true end end)
log("FEASTFRUIT HUB V15.2 BLACK CHILL READY")
