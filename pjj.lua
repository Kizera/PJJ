local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local StarterGui = game:GetService("StarterGui")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

-- ล้าง GUI เก่าถ้ามี
local UI_Parent = (pcall(function() return CoreGui.Name end) and CoreGui) or LocalPlayer:WaitForChild("PlayerGui")
if UI_Parent:FindFirstChild("ItemRadarGUI") then
    UI_Parent.ItemRadarGUI:Destroy()
end

-- ==========================================
-- 1. ตั้งค่าการกรองและไอเทมเป้าหมาย
-- ==========================================
local rareItems = {
    ["StandArrow"] = true, ["DioBone"] = true, ["RokakakaFruit"] = true,
    ["Red Aja"] = true, ["RequiemPresent"] = true, ["Present"] = true, ["MoneyBag"] = true
}

-- คำต้องห้าม (ป้องกันการดึงกับดัก, ลาวา, ประตู หรือ NPC มาแสดง)
local ignoredNames = {
    "door", "gate", "npc", "shop", "quest", "sell", "buy", "bank", "atm", 
    "chair", "spawn", "kill", "lava", "damage", "hitbox", "teleport", "portal", "seat"
}

local function IsValidItem(obj)
    if not obj or not obj.Parent then return false end
    
    -- ข้ามตัวละครผู้เล่นและซอมบี้/มอนสเตอร์
    local modelAncestor = obj:FindFirstAncestorOfClass("Model")
    if modelAncestor and modelAncestor:FindFirstChildOfClass("Humanoid") then
        return false
    end
    
    local nameLower = obj.Name:lower()
    for _, badWord in ipairs(ignoredNames) do
        if nameLower:find(badWord) then return false end
    end
    return true
end

-- ฟังก์ชันหาพิกัด (CFrame) และชิ้นส่วนหลัก (BasePart) ของไอเทม
local function GetItemPartAndCFrame(item)
    if item:IsA("BasePart") then
        return item, item.CFrame
    elseif item:IsA("Model") then
        local part = item.PrimaryPart or item:FindFirstChildWhichIsA("BasePart", true)
        if part then return part, part.CFrame end
    end
    return nil, nil
end

-- ==========================================
-- 2. สร้าง GUI (ย่อ/ขยายได้ + ลากได้)
-- ==========================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "ItemRadarGUI"
ScreenGui.Parent = UI_Parent

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 240, 0, 280)
MainFrame.Position = UDim2.new(1, -260, 0.5, -140)
MainFrame.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.ClipsDescendants = true
MainFrame.Parent = ScreenGui
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 6)

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 32)
TopBar.BackgroundColor3 = Color3.fromRGB(35, 35, 42)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame
Instance.new("UICorner", TopBar).CornerRadius = UDim.new(0, 6)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -40, 1, 0)
Title.Position = UDim2.new(0, 10, 0, 0)
Title.BackgroundTransparency = 1
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.Text = "📡 Item Radar (0)"
Title.Font = Enum.Font.GothamBold
Title.TextSize = 12
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TopBar

local MinBtn = Instance.new("TextButton")
MinBtn.Size = UDim2.new(0, 26, 0, 26)
MinBtn.Position = UDim2.new(1, -30, 0, 3)
MinBtn.BackgroundColor3 = Color3.fromRGB(55, 55, 65)
MinBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
MinBtn.Text = "-"
MinBtn.Font = Enum.Font.GothamBold
MinBtn.TextSize = 14
MinBtn.Parent = TopBar
Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(0, 4)

local ScrollFrame = Instance.new("ScrollingFrame")
ScrollFrame.Size = UDim2.new(1, -10, 1, -42)
ScrollFrame.Position = UDim2.new(0, 5, 0, 37)
ScrollFrame.BackgroundTransparency = 1
ScrollFrame.ScrollBarThickness = 4
ScrollFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
ScrollFrame.Parent = MainFrame

local UIListLayout = Instance.new("UIListLayout")
UIListLayout.Padding = UDim.new(0, 5)
UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
UIListLayout.Parent = ScrollFrame

local isMinimized = false
MinBtn.MouseButton1Click:Connect(function()
    isMinimized = not isMinimized
    if isMinimized then
        MainFrame:TweenSize(UDim2.new(0, 240, 0, 32), "Out", "Quad", 0.2, true)
        MinBtn.Text = "+"
    else
        MainFrame:TweenSize(UDim2.new(0, 240, 0, 280), "Out", "Quad", 0.2, true)
        MinBtn.Text = "-"
    end
end)

-- ==========================================
-- 3. ระบบจัดการข้อมูล & วาร์ปพร้อมเก็บอัตโนมัติ
-- ==========================================
local trackedItems = {}

local function UpdateCount()
    local count = 0
    for _ in pairs(trackedItems) do count = count + 1 end
    Title.Text = "📡 Item Radar (" .. count .. ")"
    ScrollFrame.CanvasSize = UDim2.new(0, 0, 0, UIListLayout.AbsoluteContentSize.Y + 10)
end

local function RemoveItemUI(itemObj)
    if trackedItems[itemObj] then
        trackedItems[itemObj]:Destroy()
        trackedItems[itemObj] = nil
        UpdateCount()
    end
end

local function RegisterItem(itemObj, triggerObj, collectType)
    if trackedItems[itemObj] or not IsValidItem(itemObj) then return end
    
    local targetPart, cf = GetItemPartAndCFrame(itemObj)
    if not targetPart or not cf then return end

    -- แจ้งเตือนมุมจอ
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = "✨ พบไอเทมเกิดใหม่!",
            Text = string.format("%s [%s]", itemObj.Name, collectType),
            Duration = 4
        })
    end)

    -- สร้างปุ่มใน GUI
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -6, 0, 32)
    btn.BackgroundColor3 = rareItems[itemObj.Name] and Color3.fromRGB(180, 110, 30) or Color3.fromRGB(40, 40, 48)
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Text = string.format("  📍 %s (%s)", itemObj.Name, collectType)
    btn.Font = Enum.Font.GothamSemibold
    btn.TextSize = 11
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.Parent = ScrollFrame
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 4)

    trackedItems[itemObj] = btn
    UpdateCount()

    -- กดปุ่มเพื่อวาร์ปไปหาและเก็บตามประเภท
    btn.MouseButton1Click:Connect(function()
        local currentPart, currentCF = GetItemPartAndCFrame(itemObj)
        local char = LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        
        if currentPart and currentCF and root then
            if collectType == "Touch" then
                -- แบบเดินแตะ: วาร์ปไปจุดกึ่งกลางไอเทมพอดี + จำลองการชน
                root.CFrame = currentCF
                task.wait(0.1)
                if type(firetouchinterest) == "function" then
                    pcall(function()
                        firetouchinterest(root, currentPart, 0)
                        task.wait(0.05)
                        firetouchinterest(root, currentPart, 1)
                    end)
                end
            elseif collectType == "Click" then
                -- แบบคลิก: วาร์ปไปเหนือไอเทมเล็กน้อย + จำลองการคลิก
                root.CFrame = currentCF * CFrame.new(0, 2, 0)
                task.wait(0.15)
                if triggerObj and triggerObj:IsA("ClickDetector") and type(fireclickdetector) == "function" then
                    pcall(function() fireclickdetector(triggerObj) end)
                end
            else
                -- แบบกดปุ่ม E (Prompt): วาร์ปไปใกล้ๆ + สั่งกดปุ่ม
                root.CFrame = currentCF * CFrame.new(0, 2, 0)
                task.wait(0.15)
                if triggerObj and triggerObj:IsA("ProximityPrompt") and type(fireproximityprompt) == "function" then
                    pcall(function() fireproximityprompt(triggerObj) end)
                end
            end
        else
            RemoveItemUI(itemObj)
        end
    end)

    -- ลบปุ่มทันทีเมื่อไอเทมหายไปจากแมพ
    itemObj.AncestryChanged:Connect(function(_, parent)
        if not parent then
            RemoveItemUI(itemObj)
        end
    end)
end

-- ==========================================
-- 4. ตัวสแกนครอบคลุมทั้ง Touch, Click และ Prompt
-- ==========================================
local function CheckDescendant(desc)
    local itemModel = desc.Parent
    if not itemModel or itemModel == Workspace then return end

    -- ถ้าตัวกระตุ้นอยู่ใน Part ย่อย ให้ดึงชื่อ Model หลักของไอเทมมาแสดง
    if itemModel.Parent and itemModel.Parent:IsA("Model") and itemModel.Parent ~= Workspace then
        itemModel = itemModel.Parent
    end

    if desc:IsA("ProximityPrompt") then
        RegisterItem(itemModel, desc, "E")
    elseif desc:IsA("ClickDetector") then
        RegisterItem(itemModel, desc, "Click")
    elseif desc:IsA("TouchTransmitter") then
        -- กรองเฉพาะ Part ที่ไม่ได้ล็อค (Unanchored) หรืออยู่ในลิสต์ไอเทม เพื่อกันดึงพื้นแมพทั่วไป
        local part = desc.Parent
        if (part and part:IsA("BasePart") and not part.Anchored) or rareItems[itemModel.Name] then
            RegisterItem(itemModel, desc, "Touch")
        end
    elseif rareItems[desc.Name] and (desc:IsA("Model") or desc:IsA("BasePart")) then
        -- กรณีชื่อตรงกับลิสต์แรร์ตรงๆ
        local prompt = desc:FindFirstChildWhichIsA("ProximityPrompt", true)
        local click = desc:FindFirstChildWhichIsA("ClickDetector", true)
        if prompt then
            RegisterItem(desc, prompt, "E")
        elseif click then
            RegisterItem(desc, click, "Click")
        else
            RegisterItem(desc, nil, "Touch")
        end
    end
end

-- สแกนรอบแรกตอนเปิดสคริปต์
for _, desc in ipairs(Workspace:GetDescendants()) do
    CheckDescendant(desc)
end

-- ดักจับของเกิดใหม่แบบ Real-time
Workspace.DescendantAdded:Connect(function(desc)
    task.wait(0.1)
    CheckDescendant(desc)
end)
