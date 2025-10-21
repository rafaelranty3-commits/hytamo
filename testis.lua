loadstring([[
    function LPH_NO_VIRTUALIZE(f) return f end;
]])();

local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()


--// Services
local S = {
    Players = game:GetService("Players"),
    ReplicatedStorage = game:GetService("ReplicatedStorage"),
    RunService = game:GetService("RunService"),
    HttpService = game:GetService("HttpService"),
    VirtualInputManager = game:GetService("VirtualInputManager"),
    Camera = workspace.CurrentCamera,
    Workspace = workspace,
}

local player = S.Players.LocalPlayer
local RS = S.ReplicatedStorage

--// Modules
local Net = RS.Packages._Index["sleitnick_net@0.2.0"].net
local Replion = require(RS.Packages.Replion)
local FishingController = require(RS.Controllers.FishingController)
local ItemUtility = require(RS.Shared.ItemUtility)
local VendorUtility = require(RS.Shared.VendorUtility)
local Data = Replion.Client:WaitReplion("Data")
local Items = RS:WaitForChild("Items")

--// Remotes
local RE = {
    ReplicateCutscene = Net:FindFirstChild("RE/ReplicateCutscene"),
    StopCutscene = Net:FindFirstChild("RE/StopCutscene"),
    FavoriteItem = Net:FindFirstChild("RE/FavoriteItem"),
    FavoriteStateChanged = Net:FindFirstChild("RE/FavoriteStateChanged"),
    FishingCompleted = Net:FindFirstChild("RE/FishingCompleted"),
    FishCaught = Net:FindFirstChild("RE/FishCaught"),
    TextNotification = Net:FindFirstChild("RE/TextNotification"),
    EquipItem = Net:FindFirstChild("RE/EquipItem"),
    ActivateAltar = Net:FindFirstChild("RE/ActivateEnchantingAltar"),
    EquipTool = Net:FindFirstChild("RE/EquipToolFromHotbar"),
}

local RF = {
    PurchaseRod = Net:FindFirstChild("RF/PurchaseFishingRod"),
    PurchaseBait = Net:FindFirstChild("RF/PurchaseBait"),
    PurchaseWeather = Net:FindFirstChild("RF/PurchaseWeatherEvent"),
    ChargeRod = Net:FindFirstChild("RF/ChargeFishingRod"),
    Minigame = Net:FindFirstChild("RF/RequestFishingMinigameStarted"),
    UpdateSell = Net:FindFirstChild("RF/UpdateAutoSellThreshold"),
}

--// States
local st = {
    canFish = true,
    autoInstant = false,
    autoFinish = false,
    sellMode = "Delay",
    sellDelay = 60,
    autoSellEnabled = false,
    autoFavEnabled = false,
}

_G.Celestial = _G.Celestial or {}
_G.Celestial.InstantCount = _G.Celestial.InstantCount or 0

--// Remote listeners
local REFishCaught = RE.FishCaught or Net:WaitForChild("RE/FishCaught")
local REFishingCompleted = RE.FishingCompleted or Net:WaitForChild("RE/FishingCompleted")

if REFishCaught then
    REFishCaught.OnClientEvent:Connect(function()
        st.canFish = true
    end)
end

if REFishingCompleted then
    REFishingCompleted.OnClientEvent:Connect(function()
        st.canFish = true
    end)
end

if RE.ReplicateCutscene then
    RE.ReplicateCutscene.OnClientEvent:Connect(function(...)
        warn("[Seraphin] Blocked ReplicateCutscene event!", ...)
    end)
end

if RE.StopCutscene then
    RE.StopCutscene.OnClientEvent:Connect(function()
        warn("[Seraphin] Blocked StopCutscene event!")
    end)
end

spawn( LPH_NO_VIRTUALIZE( function()
    local ok, CutsceneController = pcall(function()
        return require(S.ReplicatedStorage.Controllers.CutsceneController)
    end)

    if ok and CutsceneController then
        CutsceneController.Play = function(...)
            warn("[Seraphin] Cutscene skipped (Play).")
        end
        CutsceneController.Stop = function(...)
            warn("[Seraphin] Cutscene skipped (Stop).")
        end
        warn("[Seraphin] Cutscene Controller hooked successfully!")
    else
        warn("[Seraphin] CutsceneController not found or already overridden.")
    end
end))

function notify(title, content, duration, icon)
    WindUI:Notify({
        Title = title or "Seraphin",
        Content = content or "",
        Duration = duration or 3,
        Icon = icon or "rbxassetid://120248611602330"
    })
end

tierToRarity = {
    [1] = "Uncommon",
    [2] = "Common",
    [3] = "Rare",
    [4] = "Epic",
    [5] = "Legendary",
    [6] = "Mythic",
    [7] = "Secret"
}

fishNames = {}
for _, module in ipairs(Items:GetChildren()) do
    if module:IsA("ModuleScript") then
        local ok, data = pcall(require, module)
        if ok and data.Data and data.Data.Type == "Fishes" then
            table.insert(fishNames, data.Data.Name)
        end
    end
end
table.sort(fishNames)

local favState, selectedName, selectedRarity = {}, {}, {}

if RE.FavoriteStateChanged then
    RE.FavoriteStateChanged.OnClientEvent:Connect(function(uuid, fav)
        if uuid then favState[uuid] = fav end
    end)
end

local function checkAndFavorite(item)
    if not st.autoFavEnabled then return end
    local info = ItemUtility.GetItemDataFromItemType("Items", item.Id)
    if not info or info.Data.Type ~= "Fishes" then return end

    local rarity = tierToRarity[info.Data.Tier]
    local nameMatches = table.find(selectedName, info.Data.Name)
    local rarityMatches = table.find(selectedRarity, rarity)
    local isFav = favState[item.UUID] or item.Favorited or false
    local shouldFav = (nameMatches or rarityMatches) and not isFav

    if shouldFav and RE.FavoriteItem then
        RE.FavoriteItem:FireServer(item.UUID, true)
        favState[item.UUID] = true
    end
end

local function scanInventory()
    if not st.autoFavEnabled then return end
    local inv = Data:GetExpect({ "Inventory", "Items" })
    if not inv then return end
    for _, item in ipairs(inv) do checkAndFavorite(item) end
end

Data:OnChange({ "Inventory", "Items" }, function()
    if st.autoFavEnabled then scanInventory() end
end)

function getPlayerNames()
    local names = {}
    for _, player in pairs(S.Players:GetPlayers()) do
        if player ~= S.Players.LocalPlayer then
            table.insert(names, player.Name)
        end
    end
    return names
end

function notify(title, content, duration, icon)
    WindUI:Notify({
        Title = title or "Seraphin",
        Content = content or "",
        Duration = duration or 3,
        Icon = icon or "rbxassetid://120248611602330"
    })
end

local rodDataList = {}
local rodDisplayNames = {}

for _, item in ipairs(Items:GetChildren()) do
    if item:IsA("ModuleScript") and item.Name:match("^!!! .+ Rod$") then
        local success, moduleData = pcall(require, item)
        if success and typeof(moduleData) == "table" and moduleData.Data then
            local name = moduleData.Data.Name or "Unknown"
            local id = moduleData.Data.Id or "Unknown"
            local price = moduleData.Price or "???"
            local display = name .. " ($" .. price .. ")"
            table.insert(rodDataList, { Name = name, Id = id, Display = display })
            table.insert(rodDisplayNames, display)
        end
    end
end

local baitDataList = {}
local baitDisplayNames = {}

BaitsFolder = S.ReplicatedStorage:WaitForChild("Baits")
for _, module in ipairs(BaitsFolder:GetChildren()) do
    if module:IsA("ModuleScript") then
        local success, data = pcall(require, module)
        if success and typeof(data) == "table" and data.Data then
            local name = data.Data.Name or "Unknown"
            local id = data.Data.Id or "Unknown"
            local price = data.Price or "???"
            local display = name .. " ($" .. price .. ")"
            table.insert(baitDataList, { Name = name, Id = id, Display = display })
            table.insert(baitDisplayNames, display)
        end
    end
end

weatherData = {
    { Name = "Cloudy", Price = 10000 },
    { Name = "Wind", Price = 10000 },
    { Name = "Snow", Price = 15000 },
    { Name = "Storm", Price = 35000 },
    { Name = "Radiant", Price = 50000 },
    { Name = "Shark Hunt", Price = 300000 }
}

local dropdownValues = {}
for _, w in ipairs(weatherData) do
    table.insert(dropdownValues, string.format("%s $%d", w.Name, w.Price))
end

local selectedWeathers = {}
local playerList = getPlayerNames()
local selectedPlayer = playerList[1] or nil

local abaikanEvent = {
    Cloudy = true,
    Day = true,
    ["Increased Luck"] = true,
    Mutated = true,
    Night = true,
    Snow = true,
    ["Sparkling Cove"] = true,
    Storm = true,
    Wind = true,
    UIListLayout = true,
    ["Admin - Shocked"] = true,
    ["Admin - Super Mutated"] = true,
    Radiant = true,
}

local eventOffsets = { ["Worm Hunt"] = 25 }

currentEventCFrame, originalCFrame = nil, nil
FloatPartName = "CelestialFloatPart"
Floating = false
FloatPart = nil
atFarm, atEvent = false, false
selectedEvents, autoEventActive = {}, false

function getEventList()
    local list = {}
    local playerGui = S.Players.LocalPlayer:WaitForChild("PlayerGui")
    local eventsGui = playerGui:FindFirstChild("Events")
        and playerGui.Events:FindFirstChild("Frame")
        and playerGui.Events.Frame:FindFirstChild("Events")

    if eventsGui then
        for _, e in ipairs(eventsGui:GetChildren()) do
            local displayName
            if e:IsA("Frame") and e:FindFirstChild("DisplayName") then
                displayName = e.DisplayName.Text
            else
                displayName = e.Name
            end
            if displayName and not abaikanEvent[displayName] then
                if displayName:match("^Admin %- (.+)$") then
                    displayName = displayName:gsub("^Admin %- ", "")
                end
                table.insert(list, displayName)
            end
        end
    end
    return list
end

function getRoot(character)
    return character and (character:FindFirstChild("HumanoidRootPart") or character:FindFirstChildWhichIsA("BasePart"))
end

function disableFloat(char)
    Floating = false
    if char then
        local part = char:FindFirstChild(FloatPartName)
        if part then pcall(function() part:Destroy() end) end
    end
end

function enableFloat(char, root)
    disableFloat(char)
    Floating = true
    local Float = Instance.new("Part")
    Float.Name, Float.Size = FloatPartName, Vector3.new(3, 0.2, 3)
    Float.Transparency, Float.Anchored, Float.CanCollide = 1, true, true
    Float.Parent = char
    spawn( LPH_NO_VIRTUALIZE( function()
        while Floating do
            if char and char.Parent and Float and root and root.Parent then
                Float.CFrame = root.CFrame * CFrame.new(0, -3.1, 0)
            else
                disableFloat(char)
                break
            end
            task.wait(0.016)
        end
    end))
end

function findEventTarget(eventName)
    if not eventName or type(eventName) ~= "string" then return nil end
    if eventName:match("^Admin %-") then
        eventName = eventName:gsub("^Admin %- ", "")
    end
    if eventName == "Megalodon Hunt" then
        local props = workspace:FindFirstChild("Props")
            or (workspace:FindFirstChild("!!! MENU RINGS") and workspace["!!! MENU RINGS"]:FindFirstChild("Props"))
        if props then
            local model = props:FindFirstChild("Megalodon Hunt")
            if model and model:IsA("Model") then
                local part = model:FindFirstChild("Megalodon Hunt")
                if part and part:IsA("BasePart") then
                    return part
                end
            end
        end
        return nil
    end
    local propLocations = {}
    if workspace:FindFirstChild("Props") then
        table.insert(propLocations, workspace.Props)
    end
    local menuRings = workspace:FindFirstChild("!!! MENU RINGS")
    if menuRings then
        for _, child in ipairs(menuRings:GetChildren()) do
            if child.Name:match("^Props") then
                table.insert(propLocations, child)
            end
        end
    end
    for _, props in ipairs(propLocations) do
        for _, model in ipairs(props:GetChildren()) do
            if model:IsA("Model") then
                for _, obj in ipairs(model:GetDescendants()) do
                    if obj:IsA("TextLabel") and obj.Name == "DisplayName" then
                        local txt = obj.ContentText ~= "" and obj.ContentText or obj.Text
                        if txt and string.lower(txt) == string.lower(eventName) then
                            local ancestor = obj:FindFirstAncestorOfClass("Model")
                            if ancestor then
                                local part = ancestor:FindFirstChild("Part") or model:FindFirstChild("Part")
                                if part and part:IsA("BasePart") then
                                    return part
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return nil
end

function teleportToTarget(eventTarget, offsetY)
    local char, root = S.Players.LocalPlayer.Character, getRoot(S.Players.LocalPlayer.Character)
    if not char or not root or not eventTarget then return end
    local targetCFrame = eventTarget.CFrame + Vector3.new(0, offsetY or 7, 0)
    currentEventCFrame = targetCFrame
    char:PivotTo(targetCFrame)
    enableFloat(char, root)
end

function saveFarmCFrame()
    local char, root = S.Players.LocalPlayer.Character, getRoot(S.Players.LocalPlayer.Character)
    if char and root then
        originalCFrame = root.CFrame
    end
end

function isNearEvent(eventTarget, maxDist)
    local char, root = S.Players.LocalPlayer.Character, getRoot(S.Players.LocalPlayer.Character)
    if not char or not root or not eventTarget then return false end
    return (root.Position - eventTarget.Position).Magnitude <= (maxDist or 50)
end

S.Players.LocalPlayer.CharacterAdded:Connect(function(newChar)
    if autoEventActive then
        spawn( LPH_NO_VIRTUALIZE( function()
            local root = newChar:WaitForChild("HumanoidRootPart", 5)
            if root then
                task.wait(0.3)
                if currentEventCFrame then
                    newChar:PivotTo(currentEventCFrame)
                    enableFloat(newChar, root)
                    notify("Respawned", "Ohnoo got respawned! Back to position..", 3, "refresh-cw")
                elseif originalCFrame then
                    newChar:PivotTo(originalCFrame)
                    enableFloat(newChar, root)
                    notify("Back to Spot", "Success back to position :3", 3, "map-pin")
                end
            end
        end))
    end
end)

function autoEventLoop()
    saveFarmCFrame()
    while autoEventActive do
        local char, root = S.Players.LocalPlayer.Character, getRoot(S.Players.LocalPlayer.Character)
        if char and root then
            local foundEvent = nil
            for _, eventName in ipairs(selectedEvents) do
                local eventTarget = findEventTarget(eventName)
                if eventTarget then
                    foundEvent = { target = eventTarget, name = eventName }
                    break
                end
            end
            if foundEvent then
                if not isNearEvent(foundEvent.target, 40) then
                    local offsetY = eventOffsets[foundEvent.name] or 7
                    teleportToTarget(foundEvent.target, offsetY)
                    notify("Event Spawned", "Teleporting to " .. foundEvent.name, 3, "map-pin")
                end
                atEvent, atFarm = true, false
            else
                if not atFarm and originalCFrame and S.Players.LocalPlayer.Character then
                    local newRoot = getRoot(S.Players.LocalPlayer.Character)
                    if newRoot then
                        S.Players.LocalPlayer.Character:PivotTo(originalCFrame)
                        enableFloat(S.Players.LocalPlayer.Character, newRoot)
                        currentEventCFrame = nil
                        atFarm, atEvent = true, false
                        notify("Event Ended", "Event ended → Back to spot :3", 3, "flag")
                    end
                end
            end
        end
        task.wait(0.1)
    end
    disableFloat(S.Players.LocalPlayer.Character)
    if originalCFrame and S.Players.LocalPlayer.Character then
        local root = getRoot(S.Players.LocalPlayer.Character)
        if root then
            S.Players.LocalPlayer.Character:PivotTo(originalCFrame)
            atFarm, atEvent = true, false
            notify("Auto Event Off", "Back to original spot :3", 3, "power")
        end
    end
    originalCFrame = nil
end

local Window = WindUI:CreateWindow({
	Title = "Seraphin",
	Icon = "rbxassetid://122161637583306",
	Author = "Fish It  Winshot",
	Folder = "Seraphin",
	Size = UDim2.fromOffset(270, 300),
    Background = "rbxassetid://83544214508994",
    BackgroundTransparency = 0.37
})

Window:EditOpenButton({ Enabled = false })
Window:SetToggleKey(nil)

local Chloe = Instance.new('ScreenGui')
local Button = Instance.new('ImageButton')
local Corner = Instance.new('UICorner')
local Scale = Instance.new('UIScale')
local Stroke = Instance.new("UIStroke")
local Gradient = Instance.new("UIGradient")

Chloe.Name = 'ChloeImup'
Chloe.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Chloe.ResetOnSpawn = false
Chloe.Parent = game:GetService('CoreGui')

Button.Name = 'ChloeGemoy'
Button.Parent = Chloe
Button.BackgroundTransparency = 0
Button.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
Button.Size = UDim2.new(0, 40, 0, 40)
Button.Position = UDim2.new(0, 10, 0, 50)
Button.Image = 'rbxassetid://136505615779937'
Button.Draggable = true

Corner.CornerRadius = UDim.new(0, 8)
Corner.Parent = Button
Scale.Scale = 1
Scale.Parent = Button

local TweenService = game:GetService("TweenService")
Button.MouseEnter:Connect(function()
    TweenService:Create(Scale, TweenInfo.new(0.1), { Scale = 1.2 }):Play()
end)
Button.MouseLeave:Connect(function()
    TweenService:Create(Scale, TweenInfo.new(0.1), { Scale = 1 }):Play()
end)

Stroke.Thickness = 4
Stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
Stroke.LineJoinMode = Enum.LineJoinMode.Round
Stroke.Color = Color3.fromRGB(145, 110, 255)
Stroke.Parent = Button

Gradient.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0.00, Color3.fromRGB(90, 0, 130)),
    ColorSequenceKeypoint.new(0.15, Color3.fromRGB(70, 0, 110)),
    ColorSequenceKeypoint.new(0.30, Color3.fromRGB(50, 0, 80)),
    ColorSequenceKeypoint.new(0.50, Color3.fromRGB(30, 0, 50)),
    ColorSequenceKeypoint.new(0.70, Color3.fromRGB(10, 0, 20)),
    ColorSequenceKeypoint.new(0.85, Color3.fromRGB(0, 0, 0)),
    ColorSequenceKeypoint.new(1.00, Color3.fromRGB(90, 0, 130))
})

Gradient.Rotation = 0
Gradient.Parent = Stroke

local isWindowOpen = true
Button.MouseButton1Click:Connect(function()
    if isWindowOpen then
        Window:Close()
    else
        Window:Open()
    end
    isWindowOpen = not isWindowOpen
end)

Window:OnDestroy(function()
    if Chloe then
        Chloe:Destroy()
    end
end)

local I = Window:Tab({ Title = 'Info', Icon = 'badge-info', Locked = false, })
local M = Window:Tab({ Title = 'Main', Icon = 'house', Locked = false, })
local S = Window:Tab({ Title = 'Shop', Icon = 'shopping-basket', Locked = false, })
local T = Window:Tab({ Title = 'Map', Icon = 'map-pinned', Locked = false, })
local W = Window:Tab({ Title = 'Webhook', Icon = 'globe'})
local MSC = Window:Tab({ Title = 'Misc', Icon = 'chart-no-axes-gantt', Locked = false, })
local CFG = Window:Tab({ Title = 'Config', Icon = 'folder-open', Locked = false, })

Window:SelectTab(1)

I:Section({
    Title = 'Info Script',
    TextXAlignment = 'Left',
    TextSize = 17,
})

I:Paragraph({
    Title = "Seraphin Hub",
    Desc =
    "This script is still under development. Check for updates on our Discord! Please report to us if you find any bugs, errors, or patched!."
})

I:Button({
    Title = "Discord",
    Desc = "click to copy link",
    Callback = function()
        if setclipboard then
            setclipboard("discord.gg/getseraphin")
        end
    end
})

M:Section({
    Title = "Minigame Features",
    TextXAlignment = "Left",
    TextSize = 17,
})


local function getFishCount()
    local success, bagLabel = pcall(function()
        return player.PlayerGui:WaitForChild("Inventory")
            :WaitForChild("Main")
            :WaitForChild("Top")
            :WaitForChild("Options")
            :WaitForChild("Fish")
            :WaitForChild("Label")
            :WaitForChild("BagSize")
    end)
    if success and bagLabel and bagLabel.Text then
        return tonumber(bagLabel.Text:match("(%d+)/")) or 0
    end
    return 0
end

local ST, SE, FT, SCF = 15, false, 0, nil
local fishingTimer, LFC = 0, getFishCount()

AX = M:Input({
    Title = "Detector Stuck",
    Placeholder = "Input Here",
    Default = "15",
    Numeric = true,
    Callback = function(val)
        ST = tonumber(val) or 15
    end
})

spawn( LPH_NO_VIRTUALIZE( function()
    while true do
        task.wait(0.1)
        if SE then
            fishingTimer += 0.1
            FT += 0.1
            local CF = getFishCount()
            if CF > LFC then
                fishingTimer, FT = 0, 0
                LFC = CF
            elseif CF < LFC then
                LFC = CF
                fishingTimer, FT = 0, 0
            elseif FT >= ST then
                notify("Stuck Detected!", "Resetting...", 3)
                local CH = player.Character
                local RC = CH and CH:FindFirstChild("HumanoidRootPart")
                if RC then SCF = RC.CFrame end
                if CH then CH:BreakJoints() end
                local NCR = player.CharacterAdded:Wait()
                local NR = NCR:WaitForChild("HumanoidRootPart")
                NR.CFrame = SCF
                FT, fishingTimer = 0, 0
            end
        else
            fishingTimer, FT = 0, 0
        end
    end
end))

spawn( LPH_NO_VIRTUALIZE( function()
    while true do
        task.wait(0.5)
        if SE and RE.EquipTool then
            pcall(function()
                RE.EquipTool:FireServer(1)
            end)
        end
    end
end))

BX = M:Toggle({
    Title = "Start",
    Default = false,
    Callback = function(stateToggle, skipNotify)
        SE = stateToggle
        if SE then
            local CH = player.Character or player.CharacterAdded:Wait()
            SCF = CH:WaitForChild("HumanoidRootPart").CFrame
            LFC, FT, fishingTimer = getFishCount(), 0, 0
            if not skipNotify then
                notify("Support Online", "Detector started.", 3)
            end
        else
            if not skipNotify then
                notify("Support Offline", "Detector stopped.", 3)
            end
        end
    end
})

CX = M:Toggle({
    Title = "Legit Fishing",
    Default = false,
    Callback = function(state)
        local FC = FishingController

        local function CastOnce()
            local cam = workspace.CurrentCamera
            local vim = game:GetService("VirtualInputManager")
            if not (cam and vim) then return end

            local v = cam.ViewportSize
            vim:SendMouseButtonEvent(v.X / 2, v.Y / 2, 0, true, game, 0)
            vim:SendMouseButtonEvent(v.X / 2, v.Y / 2, 0, false, game, 0)
        end

        if not FC._o then
            FC._o = FC._getPower
        end

        if state then
            FC._getPower = function() return 1 end
            task.delay(0.3, CastOnce)
            FC._a = true

            spawn( LPH_NO_VIRTUALIZE( function()
                while FC._a do
                    pcall(function()
                        if RE.EquipTool then
                            RE.EquipTool:FireServer(1)
                        end
                    end)

                    if not FC:GetCurrentGUID() then
                        task.wait(0.1)
                        CastOnce()
                        task.wait(0.1)
                    else
                        FC:RequestFishingMinigameClick()
                        if RE.FishingCompleted then
                            RE.FishingCompleted:FireServer()
                        end
                    end

                    task.wait(0.1)
                end
            end))
        else
            if FC._o then
                FC._getPower = FC._o
            end
            FC._a = false
        end
    end
})

DX = M:Toggle({
    Title = "Super Instant Fishing",
    Default = false,
    Callback = function(state)
        st.autoInstant = state
        if state then
            _G.Celestial.InstantCount = getFishCount()
            spawn( LPH_NO_VIRTUALIZE( function()
                while st.autoInstant do
                    if st.canFish then
                        st.canFish = false
                        local now = workspace:GetServerTimeNow()
                        local ok = pcall(function()
                            return RF.ChargeRod and RF.ChargeRod:InvokeServer(now)
                        end)
                        if ok then
                            if RF.Minigame then
                                RF.Minigame:InvokeServer(-1, 1)
                            end
                            local startCount = getFishCount()
                            local start = tick()
                            repeat
                                if RE.FishingCompleted then
                                    RE.FishingCompleted:FireServer()
                                end
                                task.wait(0.1)
                            until getFishCount() > startCount or tick() - start >= 5
                            local cur = getFishCount()
                            if cur > _G.Celestial.InstantCount then
                                _G.Celestial.InstantCount = cur
                            end
                        end
                        st.canFish = true
                    end
                    task.wait(0.1)
                end
            end))
        end
    end
})

EX = M:Toggle({
    Title = "Auto Finish Fishing",
    Default = false,
    Callback = function(state)
        st.autoFinish = state
        if state then
            spawn( LPH_NO_VIRTUALIZE( function()
                while st.autoFinish do
                    if RE.FishingCompleted then
                        RE.FishingCompleted:FireServer()
                    end
                    task.wait(0.1)
                end
            end))
        end
    end
})

M:Section({
    Title = 'Selling Features',
    TextXAlignment = 'Left',
    TextSize = 17,
})

function gfap()
    local inv = Data:GetExpect({ "Inventory", "Items" })
    local f, p = 0, 0
    if not inv then return f, p end
    for _, it in pairs(inv) do
        local info = ItemUtility:GetItemData(it.Id)
        if info and info.Data and info.Data.Type == "Fishes" then
            local q = it.Quantity or 1
            f += q
            local pr = VendorUtility.GetSellPrice(nil, it) or 0
            p += pr * q
        end
    end
    return f, p
end

function ges()
    local inv = Data:GetExpect({ "Inventory", "Items" })
    local c = 0
    if not inv then return c end
    for _, it in pairs(inv) do
        local info = ItemUtility:GetItemData(it.Id)
        if info and info.Data and info.Data.Type == "EnchantStones" then
            c += 1
        end
    end
    return c
end

local TierMap = { Mythic = 6, Secret = 7, Legendary = 5 }
local selectedTier, sellMode, sellDelay, inputSellCount = "Mythic", "Delay", 60, 50

FX = M:Dropdown({
    Title = "Sell Mode",
    Values = { "Delay", "Input" },
    Default = "Delay",
    Callback = function(opt)
        sellMode = opt
    end
})

GX = M:Dropdown({
    Title = "Select Sell Tier",
    Values = { "Mythic", "Secret", "Legendary" },
    Default = "Mythic",
    Callback = function(opt)
        selectedTier = opt
        notify("Selected tier: " .. opt)
    end
})

HX = M:Input({
    Title = "Set Value",
    Placeholder = "Input Here",
    Numeric = true,
    Callback = function(val)
        local num = tonumber(val) or 1
        if sellMode == "Delay" then sellDelay = num else inputSellCount = num end
    end
})

IX = M:Button({
    Title = "Apply Sell Tier",
    Callback = function()
        local id = TierMap[selectedTier]
        if RF.UpdateSell and id then
            RF.UpdateSell:InvokeServer(id)
            notify("Selling set to: " .. selectedTier)
        end
    end
})

JX = M:Toggle({
    Title = "Start Selling",
    Default = false,
    Callback = function(state)
        st.autoSellEnabled = state
        if state then
            spawn(LPH_NO_VIRTUALIZE(function()
                local SellAll = game:GetService("ReplicatedStorage")
                    :WaitForChild("Packages")
                    :WaitForChild("_Index")
                    :WaitForChild("sleitnick_net@0.2.0")
                    :WaitForChild("net")
                    :WaitForChild("RF/SellAllItems")

                if not SellAll then
                    warn("Ga ketemu")
                    return
                end

                while st.autoSellEnabled do
                    local bagText = player.PlayerGui:WaitForChild("Inventory")
                        .Main.Top.Options.Fish.Label.BagSize.Text
                    local current = tonumber(bagText:match("(%d+)/")) or 0

                    if sellMode == "Delay" then
                        pcall(function()
                            SellAll:InvokeServer()
                        end)
                        task.wait(sellDelay)
                    elseif current >= inputSellCount then
                        pcall(function()
                            SellAll:InvokeServer(inputSellCount)
                        end)
                    end

                    task.wait()
                end
            end))
        end
    end
})

M:Section({
    Title = 'Favorited Features',
    TextXAlignment = 'Left',
    TextSize = 17,
})

KX = M:Dropdown({
    Title = "Favorite by Name",
    Values = #fishNames > 0 and fishNames or { "No Data" },
    Multi = true,
    SearchBarEnabled = true,
    AllowNone = true,
    Default = {},
    Callback = function(opts)
        selectedName = opts or {}
        if st.autoFavEnabled then scanInventory() end
    end
})

LX = M:Dropdown({
    Title = "Favorite by Rarity",
    Values = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" },
    Multi = true,
    SearchBarEnabled = true,
    AllowNone = true,
    Default = {},
    Callback = function(opts)
        selectedRarity = opts or {}
        if st.autoFavEnabled then scanInventory() end
    end
})

MX = M:Toggle({
    Title = "Start",
    Default = false,
    Callback = function(state)
        st.autoFavEnabled = state
        if st.autoFavEnabled then scanInventory() end
    end
})

M:Button({
    Title = "Unfavorite All",
    Callback = function()
        local inv = Data:GetExpect({ "Inventory", "Items" })
        if not inv then return end
        for _, item in ipairs(inv) do
            if (item.Favorited or favState[item.UUID]) and RE.FavoriteItem then
                RE.FavoriteItem:FireServer(item.UUID, false)
                favState[item.UUID] = false
            end
        end
    end
})

S:Section({
    Title = 'Buy Rod',
    TextXAlignment = 'Left',
    TextSize = 17,
})

S:Dropdown({
    Title = "Select Rod",
    Values = rodDisplayNames,
    Value = rodDisplayNames[1] or "None",
    Callback = function(selected)
        for _, rod in ipairs(rodDataList) do
            if rod.Display == selected then
                selectedRodId = rod.Id
                break
            end
        end
    end
})

S:Button({
    Title = "Buy Selected Rod",
    Callback = function()
        if not selectedRodId or not RF.PurchaseRod then return end
        RF.PurchaseRod:InvokeServer(selectedRodId)
    end
})

S:Section({
    Title = 'Buy Baits',
    TextXAlignment = 'Left',
    TextSize = 17,
})

S:Dropdown({
    Title = "Select Bait",
    Values = baitDisplayNames,
    Value = baitDisplayNames[1] or "None",
    Callback = function(selected)
        for _, bait in ipairs(baitDataList) do
            if bait.Display == selected then
                selectedBaitId = bait.Id
                break
            end
        end
    end
})

S:Button({
    Title = "Buy Selected Bait",
    Callback = function()
        if not selectedBaitId or not RF.PurchaseBait then return end
        RF.PurchaseBait:InvokeServer(selectedBaitId)
    end
})

S:Section({
    Title = 'Buy Weather',
    TextXAlignment = 'Left',
    TextSize = 17,
})

NX = S:Dropdown({
    Title = "Select Weather",
    Values = dropdownValues,
    Value = {},
    Multi = true,
    AllowNone = true,
    Callback = function(selected)
        selectedWeathers = {}
        for _, fullName in ipairs(selected) do
            local name = fullName:match("^(.-) %$") or fullName
            table.insert(selectedWeathers, name)
        end
    end
})

OX = S:Toggle({
    Title = "Auto Buy Weather",
    Default = false,
    Callback = function(state)
        if not RF.PurchaseWeather then return end
        if state then
            spawn( LPH_NO_VIRTUALIZE( function()
                while state do
                    for _, weatherName in ipairs(selectedWeathers) do
                        pcall(function()
                            RF.PurchaseWeather:InvokeServer(weatherName)
                        end)
                        task.wait(0.1)
                    end
                    task.wait(0.1)
                end
            end))
        end
    end
})

T:Section({
    Title = 'Teleport Island',
    TextXAlignment = 'Left',
    TextSize = 17,
})

function getKeys(tbl)
    local keyset = {}
    for k in pairs(tbl) do
        table.insert(keyset, k)
    end
    return keyset
end
local locations = {
    ["Treasure Room"] = Vector3.new(-3602.01, -266.57, -1577.18),
    ["Sisyphus Statue"] = Vector3.new(-3703.69, -135.57, -1017.17),
    ["Crater Island Top"] = Vector3.new(1011.29, 22.68, 5076.27),
    ["Crater Island Ground"] = Vector3.new(1079.57, 3.64, 5080.35),
    ["Coral Reefs 1"] = Vector3.new(-3031.88, 2.52, 2276.36),
    ["Coral Reefs 2"] = Vector3.new(-3270.86, 2.50, 2228.10),
    ["Coral Reefs 3"] = Vector3.new(-3136.10, 2.61, 2126.11),
    ["Lost Shore"] = Vector3.new(-3737.97, 5.43, -854.68),
    ["Weather Machine"] = Vector3.new(-1524.88, 2.87, 1915.56),
    ["Kohana Volcano"] = Vector3.new(-561.81, 21.24, 156.72),
    ["Kohana 1"] = Vector3.new(-367.77, 6.75, 521.91),
    ["Kohana 2"] = Vector3.new(-623.96, 19.25, 419.36),
    ["Stingray Shores"] = Vector3.new(44.41, 28.83, 3048.93),
    ["Tropical Grove"] = Vector3.new(-2018.91, 9.04, 3750.59),
    ["Ice Sea"] = Vector3.new(2164, 7, 3269),
    ["Tropical Grove Cave 1"] = Vector3.new(-2151, 3, 3671),
    ["Tropical Grove Cave 2"] = Vector3.new(-2018, 5, 3756),
    ["Tropical Grove Highground"] = Vector3.new(-2139, 53, 3624),
    ["Fisherman Island Underground"] = Vector3.new(-62, 3, 2846),
    ["Fisherman Island Mid"] = Vector3.new(33, 3, 2764),
    ["Fisherman Island Left"] = Vector3.new(-26, 10, 2686),
    ["Fisherman Island Right"] = Vector3.new(95, 10, 2684),
    ["Jungle"] = Vector3.new(1491.21667, 6.35540199, -848.057617),
    ["Temple Guardian"] = Vector3.new(1481.58691, 127.624985, -596.321777),
    ["Underground Cellar"] = Vector3.new(2113.85693, -91.1985855, -699.206787),
    ["Sacred Temple"] = Vector3.new(1478.45508, -21.8498955, -630.773315),
}

local locationNames = getKeys(locations)
local selectedLocation = locationNames[1]

T:Dropdown({
    Title = "Teleport Location",
    Values = locationNames,
    Default = selectedLocation,
    Multi = false,
    Callback = function(value)
        selectedLocation = value
    end,
})

T:Button({
    Title = "Teleport",
    Callback = function()
        local pos = locations[selectedLocation]
        if pos then
            local hrp = game.Players.LocalPlayer.Character and
                game.Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                hrp.CFrame = CFrame.new(pos)
            end
        end
    end,
})

T:Section({
    Title = 'Teleport Event',
    TextXAlignment = 'Left',
    TextSize = 17,
})

PX = T:Dropdown({
    Title = "Select Event",
    Values = getEventList(),
    Value = {},
    Multi = true,
    AllowNone = true,
    Callback = function(options)
        selectedEvents = options
    end
})

T:Button({
    Title = "Refresh Event List",
    Callback = function()
        local events = getEventList()
        L:SetValues(events)
        notify("Event List Updated", "Refreshed available events!", 3, "refresh-cw")
    end
})

QX = T:Toggle({
    Title = "Auto Event",
    Default = false,
    Callback = function(state)
        local Players = game:GetService("Players")
        local LocalPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
        if not LocalPlayer.Character then
            LocalPlayer.CharacterAdded:Wait()
        end

        autoEventActive = state

        if state and #selectedEvents > 0 then
            saveFarmCFrame()
            task.spawn(LPH_NO_VIRTUALIZE(function()
                autoEventLoop()
            end))
        else
            autoEventActive = false

            local char = LocalPlayer.Character
            if char then
                disableFloat(char)
                if originalCFrame then
                    local root = getRoot(char)
                    if root then
                        char:PivotTo(originalCFrame)
                        notify("Auto Event Off", "Back to original spot :3", 3, "power")
                    end
                end
                originalCFrame = nil
            end
        end
    end
})

W:Section({ Title = "Webhook Fish Caught", TextXAlignment = "Left", TextSize = 17 })

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local httpRequest = syn and syn.request or http and http.request or http_request or (fluxus and fluxus.request) or
    request
if not httpRequest then return end

local ItemUtility, Replion, DataService
local fishDB = {}
local rarityList = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "SECRET" }
local tierToRarity = {
    [1] = "Common",
    [2] = "Uncommon",
    [3] = "Rare",
    [4] = "Epic",
    [5] = "Legendary",
    [6] = "Mythic",
    [7] = "SECRET"
}
local knownFishUUIDs = {}

pcall(function()
    ItemUtility = require(ReplicatedStorage.Shared.ItemUtility)
    Replion = require(ReplicatedStorage.Packages.Replion)
    DataService = Replion.Client:WaitReplion("Data")
end)

function buildFishDatabase()
    local RS = game:GetService("ReplicatedStorage")
    local itemsContainer = RS:WaitForChild("Items")
    if not itemsContainer then return end

    for _, itemModule in ipairs(itemsContainer:GetChildren()) do
        local success, itemData = pcall(require, itemModule)
        if success and type(itemData) == "table" and itemData.Data and itemData.Data.Type == "Fishes" then
            local data = itemData.Data
            if data.Id and data.Name then
                fishDB[data.Id] = {
                    Name = data.Name,
                    Tier = data.Tier,
                    Icon = data.Icon,
                    SellPrice = itemData.SellPrice
                }
            end
        end
    end
end
function getInventoryFish()
    if not (DataService and ItemUtility) then return {} end
    local inventoryItems = DataService:GetExpect({ "Inventory", "Items" })
    local fishes = {}
    for _, v in pairs(inventoryItems) do
        local itemData = ItemUtility.GetItemDataFromItemType("Items", v.Id)
        if itemData and itemData.Data.Type == "Fishes" then
            table.insert(fishes, { Id = v.Id, UUID = v.UUID, Metadata = v.Metadata })
        end
    end
    return fishes
end

function getPlayerCoins()
    if not DataService then return "N/A" end
    local success, coins = pcall(function() return DataService:Get("Coins") end)
    if success and coins then return string.format("%d", coins):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "") end
    return "N/A"
end

function getThumbnailURL(assetString)
    local assetId = assetString:match("rbxassetid://(%d+)")
    if not assetId then return nil end
    local api = string.format("https://thumbnails.roblox.com/v1/assets?assetIds=%s&type=Asset&size=420x420&format=Png",
        assetId)
    local success, response = pcall(function() return HttpService:JSONDecode(game:HttpGet(api)) end)
    return success and response and response.data and response.data[1] and response.data[1].imageUrl
end

function sendTestWebhook()
    if not httpRequest or not _G.WebhookURL or not _G.WebhookURL:match("discord.com/api/webhooks") then
        WindUI:Notify({ Title = "Error", Content = "Webhook URL Empty" })
        return
    end

    local payload = {
        username = "Seraphin Webhook",
        avatar_url = "https://i.imgur.com/IvNLsLU.png",
        embeds = {{
            title = "Test Webhook Connected",
            description = "Webhook connection successful!",
            color = 0x00FF00
        }}
    }

    pcall(function()
        httpRequest({
            Url = _G.WebhookURL,
            Method = "POST",
            Headers = { ["Content-Type"] = "application/json" },
            Body = HttpService:JSONEncode(payload)
        })
    end)
end

function sendNewFishWebhook(newlyCaughtFish)
    if not httpRequest or not _G.WebhookURL or not _G.WebhookURL:match("discord.com/api/webhooks") then return end

    local newFishDetails = fishDB[newlyCaughtFish.Id]
    if not newFishDetails then return end

    local newFishRarity = tierToRarity[newFishDetails.Tier] or "Unknown"
    if #_G.WebhookRarities > 0 and not table.find(_G.WebhookRarities, newFishRarity) then return end

    local fishWeight = (newlyCaughtFish.Metadata and newlyCaughtFish.Metadata.Weight and string.format("%.2f Kg", newlyCaughtFish.Metadata.Weight)) or "N/A"
    local mutation   = (newlyCaughtFish.Metadata and newlyCaughtFish.Metadata.VariantId and tostring(newlyCaughtFish.Metadata.VariantId)) or "None"
    local sellPrice  = (newFishDetails.SellPrice and ("$"..string.format("%d", newFishDetails.SellPrice):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "").." Coins")) or "N/A"
    local currentCoins = getPlayerCoins()

    local totalFishInInventory = #getInventoryFish()
    local backpackInfo = string.format("%d/5000", totalFishInInventory)

    local playerName = game.Players.LocalPlayer.Name

    local payload = {
        content = nil,
        embeds = {{
            title = "Seraphin Fish caught!",
            description = string.format("Congrats! **%s** You obtained new **%s** here for full detail fish :", playerName, newFishRarity),
            url = "https://discord.gg/getseraphin",
            color = 10027263,
            fields = {
                { name = "Name Fish :",        value = "```\n"..newFishDetails.Name.."```" },
                { name = "Rarity :",           value = "```"..newFishRarity.."```" },
                { name = "Weight :",           value = "```"..fishWeight.."```" },
                { name = "Mutation :",         value = "```"..mutation.."```" },
                { name = "Sell Price :",       value = "```"..sellPrice.."```" },
                { name = "Backpack Counter :", value = "```"..backpackInfo.."```" },
                { name = "Current Coin :",     value = "```"..currentCoins.."```" },
            },
            footer = {
                text = "Seraphin Webhook",
                icon_url = "https://i.imgur.com/IvNLsLU.png"
            },
            timestamp = os.date("!%Y-%m-%dT%H:%M:%S.000Z"),
            thumbnail = {
                url = getThumbnailURL(newFishDetails.Icon)
            }
        }},
        username = "Seraphin Webhook",
        avatar_url = "https://i.imgur.com/IvNLsLU.png",
        attachments = {}
    }

    pcall(function()
        httpRequest({
            Url = _G.WebhookURL,
            Method = "POST",
            Headers = { ["Content-Type"] = "application/json" },
            Body = HttpService:JSONEncode(payload)
        })
    end)
end

RX = W:Input({
    Title = "URL Webhook",
    Placeholder = "Paste your Discord Webhook URL here",
    Value = _G.WebhookURL or "",
    Callback = function(text)
        _G.WebhookURL = text
    end
})

XX = W:Dropdown({
    Title = "Rarity Filter",
    Values = rarityList,
    Multi = true,
    AllowNone = true,
    Value = _G.WebhookRarities or {},
    Callback = function(selected_options)
        _G.WebhookRarities = selected_options
    end
})

TX = W:Toggle({
    Title = "Send Webhook",
    Value = _G.DetectNewFishActive or false,
    Callback = function(state)
        _G.DetectNewFishActive = state
    end
})

W:Button({
    Title = "Test Webhook",
    Callback = sendTestWebhook
})

buildFishDatabase()

spawn( LPH_NO_VIRTUALIZE( function()
    local initialFishList = getInventoryFish()
    for _, fish in ipairs(initialFishList) do
        if fish and fish.UUID then
            knownFishUUIDs[fish.UUID] = true
        end
    end
end))

spawn( LPH_NO_VIRTUALIZE( function()
    while wait(0.1) do
        if _G.DetectNewFishActive then
            local currentFishList = getInventoryFish()
            for _, fish in ipairs(currentFishList) do
                if fish and fish.UUID and not knownFishUUIDs[fish.UUID] then
                    knownFishUUIDs[fish.UUID] = true
                    sendNewFishWebhook(fish)
                end
            end
        end
        wait(3)
    end
end))

MSC:Section({
    Title = 'Utility Features',
    TextXAlignment = 'Left',
    TextSize = 17,
})

MSC:Toggle({
    Title = "Disable 3D Render",
    Default = false,
    Callback = function(state)
        if state then
            pcall(function()
                LPH_NO_VIRTUALIZE( function()
                    game:GetService("RunService"):Set3dRenderingEnabled(false)
                end)()
            end)
        else
            pcall(function()
                LPH_NO_VIRTUALIZE( function()
                    game:GetService("RunService"):Set3dRenderingEnabled(true)
                end)()
            end)
        end
    end
})

local disableNotifs = true
local disableCharFx = false
local delEffects = false
local hideRod = false

MSC:Toggle({
    Title = "Disable Notification",
    Default = true,
    Callback = function(state)
        disableNotifs = state
        if state then
            for _, ev in ipairs({
                Net["RE/ObtainedNewFishNotification"],
                Net["RE/TextNotification"],
                Net["RE/ClaimNotification"]
            }) do
                if ev and ev.OnClientEvent then
                    for _, conn in ipairs(getconnections(ev.OnClientEvent)) do
                        conn:Disconnect()
                    end
                end
            end
        end
    end
})

MSC:Toggle({
    Title = "Disable Char Effect",
    Default = false,
    Callback = function(state)
        disableCharFx = state
        if state then
            local effectEvents = {
                Net["RE/ReplicateTextEffect"],
                Net["RE/PlayFishingEffect"]
            }

            for _, ev in ipairs(effectEvents) do
                if ev and ev.OnClientEvent then
                    for _, conn in ipairs(getconnections(ev.OnClientEvent)) do
                        conn:Disconnect()
                    end
                    ev.OnClientEvent:Connect(function() end)
                end
            end

            if FishingController then
                if not _fxBackup then
                    _fxBackup = {
                        PlayFishingEffect = FishingController.PlayFishingEffect,
                        ReplicateTextEffect = FishingController.ReplicateTextEffect,
                        ReplicateCutscene = FishingController.ReplicateCutscene
                    }
                end
                FishingController.PlayFishingEffect = function() end
                FishingController.ReplicateTextEffect = function() end
                FishingController.ReplicateCutscene = function() end
            end
        else
            if _fxBackup then
                for k, v in pairs(_fxBackup) do
                    FishingController[k] = v
                end
            end
        end
    end
})

MSC:Toggle({
    Title = "Delete Fishing Effects",
    Default = false,
    Callback = function(state)
        delEffects = state
        if state then
            task.spawn(function()
                while delEffects do
                    local cosmetic = workspace:FindFirstChild("CosmeticFolder")
                    if cosmetic then
                        cosmetic:Destroy()
                    end
                    task.wait(60)
                end
            end)
        end
    end
})

MSC:Toggle({
    Title = "Hide Rod On Hand",
    Default = false,
    Callback = function(state)
        hideRod = state
        if state then
            task.spawn(function()
                while hideRod do
                    for _, char in ipairs(workspace.Characters:GetChildren()) do
                        local toolFolder = char:FindFirstChild("!!!EQUIPPED_TOOL!!!")
                        if toolFolder then
                            toolFolder:Destroy()
                        end
                    end
                    task.wait(1)
                end
            end)
        end
    end
})

local ConfigManager = Window.ConfigManager
local myConfig = ConfigManager:CreateConfig("fishit")

local configElems = {
    AA = AX,
    BB = BX,
    CC = CX,
    DD = DX,
    EE = EX,
    FF = FX,
    GG = GX,
    HH = HX,
    II = IX,
    JJ = JX,
    KK = KX,
    LL = LX,
    MM = MX,
    NN = NX,
    OO = OX,
    pp = PX,
    QQ = QX,
    RR = RX,
    SS = SX,
    TT = TX,
}
for n, e in pairs(configElems) do myConfig:Register(n, e) end

function myConfig:ApplyAll(skip)
    for _, e in pairs(configElems) do
        if e and e.Value ~= nil and e.Callback then
            e
                .Callback(e.Value, skip)
        end
    end
end

local autoFile = "workspace/WindUI/" .. Window.Folder .. "/config/fishit/autoload.txt"
function configNotify(ok, successMsg, failMsg)
    notify(ok and successMsg or failMsg, 3)
end

CFG:Button({
    Title = "Save Config",
    Callback = function()
        configNotify(myConfig:Save(),
            "Config Saved\nYour config got saved now!", "Save Failed\nTry again.")
    end
})
CFG:Button({
    Title = "Load Config",
    Callback = function()
        local ok = myConfig:Load()
        if ok then myConfig:ApplyAll() end
        configNotify(ok, "Config Loaded\nConfig has been applied back...", "Load Failed\nMissing file.")
    end
})
CFG:Button({
    Title = "Set Auto Load",
    Callback = function()
        writefile(autoFile, "fishit")
        notify("Auto Load Set\nConfig will auto load next time.", 3)
    end
})
CFG:Button({
    Title = "Reset Auto Load",
    Callback = function()
        if isfile(autoFile) then delfile(autoFile) end
        notify("Auto Load Reset\nLoad manually if needed.", 3)
    end
})

spawn( LPH_NO_VIRTUALIZE( function()
    if isfile(autoFile) and readfile(autoFile) == "fishit" then
        local ok = myConfig:Load()
        if ok then myConfig:ApplyAll(true) end
        configNotify(ok, "Auto Load Success\nConfig has been applied back...", "Auto Load Failed\nMissing file.")
    end
end))

--// ANTI IDLE
local GC = getconnections or get_signal_cons
if GC then
    for _, v in pairs(GC(player.Idled)) do
        if v.Disable then
            v:Disable()
        elseif v.Disconnect then
            v:Disconnect()
        end
    end
else
    local VirtualUser = cloneref and cloneref(game:GetService("VirtualUser")) or game:GetService("VirtualUser")
    player.Idled:Connect(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end
