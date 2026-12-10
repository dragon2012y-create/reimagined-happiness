--// UI สไตล์ Linoria ภาษาไทย (ทำตามรูป)
--// ฟังก์ชันที่ใช้งานได้: Crosshair, Color Correction, Bloom, Gun/Hand Chams, Visualize LocalPlayer
--// (ทั้งหมดเป็นเอฟเฟกต์บนจอของตัวเองเท่านั้น)

local repo = "https://raw.githubusercontent.com/violin-suzutsuki/LinoriaLib/main/"

--// แก้ปัญหา "กดอะไรไม่ได้" บนมือถือ:
--// Linoria ดั้งเดิมรับแค่ MouseButton1 แต่การแตะจอเป็น Touch จึงกดไม่ติด
--// เลยแพตช์ซอร์สให้นับ Touch เป็นการคลิกด้วย (ก่อน loadstring)
local UIS = game:GetService("UserInputService")
local env = (getgenv and getgenv()) or _G
env.__DragonTouchDown = false
UIS.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch then env.__DragonTouchDown = true end
end)
UIS.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch then env.__DragonTouchDown = false end
end)

local function loadLinoria()
    local src = game:HttpGet(repo .. "Library.lua")
    local patched = src
    -- X.UserInputType == MouseButton1  ->  (… หรือ Touch)
    patched = patched:gsub("([%w_%.]+)%.UserInputType == Enum%.UserInputType%.MouseButton1", function(v)
        return "(" .. v .. ".UserInputType == Enum.UserInputType.MouseButton1 or "
            .. v .. ".UserInputType == Enum.UserInputType.Touch)"
    end)
    -- สไลเดอร์/ลากที่ใช้ IsMouseButtonPressed
    patched = patched:gsub("([%w_]+):IsMouseButtonPressed%(Enum%.UserInputType%.MouseButton1%)", function(v)
        return "(" .. v .. ":IsMouseButtonPressed(Enum.UserInputType.MouseButton1) or getgenv().__DragonTouchDown)"
    end)
    local fn = loadstring(patched)
    if not fn then fn = loadstring(src) end   -- ถ้าแพตช์พัง ใช้ของเดิม
    return fn()
end

local Library = loadLinoria()

local Toggles = getgenv().Toggles or Library.Toggles
local Options = getgenv().Options or Library.Options

local Players          = game:GetService("Players")
local Lighting         = game:GetService("Lighting")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Camera      = workspace.CurrentCamera

-- ฟอนต์ที่แสดงภาษาไทยได้
Library.Font = Enum.Font.SourceSans

--------------------------------------------------
-- หน้าต่างหลัก
--------------------------------------------------
-- หัวหน้าต่างแบบในรูป: "DRAGON HUB — พรีเมี่ยม | วันศุกร์ 10 ธันวาคม 2026"
local THAI_DAYS   = { "วันอาทิตย์", "วันจันทร์", "วันอังคาร", "วันพุธ", "วันพฤหัสบดี", "วันศุกร์", "วันเสาร์" }
local THAI_MONTHS = { "มกราคม", "กุมภาพันธ์", "มีนาคม", "เมษายน", "พฤษภาคม", "มิถุนายน",
                      "กรกฎาคม", "สิงหาคม", "กันยายน", "ตุลาคม", "พฤศจิกายน", "ธันวาคม" }
local now = os.date("*t")
local TITLE = string.format("DRAGON HUB   —   พรีเมี่ยม  |   %s %d %s %d",
    THAI_DAYS[now.wday], now.day, THAI_MONTHS[now.month], now.year)

local WINDOW_W, WINDOW_H = 700, 600   -- กว้างขึ้นให้แท็บ 7 อันพอดี

-- ปิดระบบลากของ Linoria เฉพาะหน้าต่างหลัก (ใช้ของเราตัวเดียวด้านล่าง)
-- ของ Linoria คิดตำแหน่งไม่รวม UIScale/AnchorPoint เลยแย่งกับของเราจน UI เด้ง
local _origMakeDraggable = Library.MakeDraggable
Library.MakeDraggable = function() end

local Window = Library:CreateWindow({
    Title = TITLE,
    Size = UDim2.fromOffset(WINDOW_W, WINDOW_H),
    Center = true,
    AutoShow = true,
    TabPadding = 8,
    MenuFadeTime = 0.2,
})

Library.MakeDraggable = _origMakeDraggable

--------------------------------------------------
-- ขยายขนาด UI (ปรับตัวเลขได้ที่ UI_SCALE: 1 = ขนาดเดิม, 1.25 = ใหญ่ขึ้น)
--------------------------------------------------
local UI_SCALE = 1.25
local uiScale = 1
local scaleObj
do
    local holder = Window.Holder
    if holder then
        local vp = workspace.CurrentCamera.ViewportSize
        -- กันไม่ให้สูงหรือกว้างเกินจอ
        uiScale = math.clamp(math.min(UI_SCALE, (vp.Y - 40) / WINDOW_H, (vp.X - 20) / WINDOW_W), 0.4, 2)
        local s = Instance.new("UIScale")
        s.Name = "DRAGON_Scale"
        s.Scale = uiScale
        s.Parent = holder
        scaleObj = s
        -- ให้ขยาย/ย่อจากกึ่งกลางจอ (ไม่งั้นหน้าต่างจะเลื่อนไปมุมขวาล่าง)
        holder.AnchorPoint = Vector2.new(0.5, 0.5)
        holder.Position = UDim2.fromScale(0.5, 0.5)
    end
end

--------------------------------------------------
-- ลากย้ายหน้าต่าง (เมาส์ + นิ้ว) : ลากที่แถบชื่อด้านบน
--------------------------------------------------
do
    local holder = Window.Holder
    if not holder then return end
    local TITLE_H = 30
    local dragging, startInput, startPos, startMouse

    local function isPress(i)
        return i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch
    end

    -- เช็กว่าจุดที่แตะอยู่บนแถบชื่อของหน้าต่างไหม (ใช้ตำแหน่งจริงบนจอ รวมขนาดที่ขยายแล้ว)
    local function onTitleBar(pos)
        if not holder.Visible then return false end
        local p, s = holder.AbsolutePosition, holder.AbsoluteSize
        return pos.X >= p.X and pos.X <= p.X + s.X
            and pos.Y >= p.Y and pos.Y <= p.Y + TITLE_H * uiScale
    end

    -- ไม่ให้ลากแถบชื่อหลุดออกนอกจอ
    local function clampPos(udim)
        local vp = workspace.CurrentCamera.ViewportSize
        local s = holder.AbsoluteSize
        local cx = vp.X * udim.X.Scale + udim.X.Offset   -- จุดกึ่งกลาง (AnchorPoint 0.5)
        local cy = vp.Y * udim.Y.Scale + udim.Y.Offset
        cx = math.clamp(cx, -s.X / 2 + 60, vp.X + s.X / 2 - 60)
        cy = math.clamp(cy, s.Y / 2, vp.Y + s.Y / 2 - TITLE_H * uiScale)
        return UDim2.new(udim.X.Scale, cx - vp.X * udim.X.Scale, udim.Y.Scale, cy - vp.Y * udim.Y.Scale)
    end

    UserInputService.InputBegan:Connect(function(i)
        if dragging or not isPress(i) then return end
        if Toggles.LockUI and Toggles.LockUI.Value then return end
        if not onTitleBar(i.Position) then return end
        dragging, startInput = true, i
        startPos, startMouse = holder.Position, Vector2.new(i.Position.X, i.Position.Y)
    end)

    UserInputService.InputChanged:Connect(function(i)
        if not dragging then return end
        if Toggles.LockUI and Toggles.LockUI.Value then dragging = false return end
        if i.UserInputType == Enum.UserInputType.Touch then
            if i ~= startInput then return end           -- สนใจแค่นิ้วที่เริ่มลาก
        elseif i.UserInputType ~= Enum.UserInputType.MouseMovement then
            return
        end
        local d = Vector2.new(i.Position.X, i.Position.Y) - startMouse
        holder.Position = clampPos(UDim2.new(
            startPos.X.Scale, startPos.X.Offset + d.X,
            startPos.Y.Scale, startPos.Y.Offset + d.Y))
    end)

    UserInputService.InputEnded:Connect(function(i)
        if not dragging then return end
        if i == startInput or i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging, startInput = false, nil
        end
    end)
end

--------------------------------------------------
-- แท็บ (เรียงตามในรูป)
--------------------------------------------------
local Tabs = {}
Tabs.AutoFarm  = Window:AddTab("ออโต้ฟาร์ม")
Tabs.Trying    = Window:AddTab("เขากำลังพยายาม")
Tabs.Island    = Window:AddTab("เกาะ")
Tabs.Visuals   = Window:AddTab("ภาพ")
Tabs.Abilities = Window:AddTab("ความสามารถ")
Tabs.Misc      = Window:AddTab("เบ็ดเตล็ด")
Tabs.Settings  = Window:AddTab("การตั้งค่า")

-- หัวข้อย่อยแบบ "──── ชื่อ ────" อยู่กลางกล่อง
local function Section(box, text)
    local lbl = box:AddLabel("──────  " .. text .. "  ──────")
    pcall(function() lbl.TextLabel.TextXAlignment = Enum.TextXAlignment.Center end)
    return lbl
end

local NOOP = function() end   -- ปุ่มที่ยังไม่มีฟังก์ชัน

--==================================================
-- แท็บ ออโต้ฟาร์ม  (หน้าตาตามรูป ยังไม่มีฟังก์ชัน)
--==================================================

------------------------- ซ้าย -------------------------
local FarmMain = Tabs.AutoFarm:AddLeftGroupbox("ผู้เล่น")

FarmMain:AddDropdown("AF_SelectPlayer", {
    Text = "เลือกผู้เล่น",
    SpecialType = "Player",
    Multi = false,
})
FarmMain:AddToggle("AF_Spectate", { Text = "การแสดง", Default = false })
FarmMain:AddSlider("AF_Distance", {
    Text = "ระยะทาง", Default = 15, Min = 0, Max = 100, Rounding = 0,
})

Section(FarmMain, "สิ่งของ")
FarmMain:AddDropdown("AF_Weapon", {
    Text = "เลือกการต่อสู้ / อาวุธ",
    Values = { "ยอดมนุษย์" },
    Default = 1,
    Multi = false,
})
FarmMain:AddButton({ Text = "รีเฟรชอาวุธ", Func = NOOP })
FarmMain:AddButton({ Text = "เกิดใหม่", Func = NOOP })

Section(FarmMain, "ออโต้ฟาร์ม")
FarmMain:AddToggle("AF_AutoFarmPlayer", { Text = "ผู้เล่นฟาร์มอัตโนมัติ", Default = false })
FarmMain:AddToggle("AF_Teleport", { Text = "เทเลพอร์ต", Default = false })

Section(FarmMain, "ปลอดภัย")
FarmMain:AddSlider("AF_SafeModeAt", {
    Text = "โหมดปลอดภัยที่", Default = 20, Min = 0, Max = 100, Rounding = 0,
})
FarmMain:AddToggle("AF_SafeMode", { Text = "เซฟโหมด", Default = true })

Section(FarmMain, "สถิติ")
FarmMain:AddDropdown("AF_SelectStat", {
    Text = "เลือก สถิติ",
    Values = {},
    AllowNull = true,
    Multi = false,
})
FarmMain:AddSlider("AF_StatPoints", {
    Text = "คะแนน", Default = 1, Min = 1, Max = 100, Rounding = 0,
})
FarmMain:AddToggle("AF_AutoStat", { Text = "สถิติอัตโนมัติ", Default = false })

local FruitBox = Tabs.AutoFarm:AddLeftGroupbox("ผลไม้ปีศาจ")
Section(FruitBox, "สไนเปอร์ผลไม้ปีศาจ")
FruitBox:AddDropdown("AF_SelectFruit", {
    Text = "เลือกผลไม้",
    Values = {},
    AllowNull = true,
    Multi = false,
})

------------------------- ขวา -------------------------
local Combat = Tabs.AutoFarm:AddRightGroupbox("การต่อสู้")

Section(Combat, "อีพีเอส")
Combat:AddSlider("AF_ESPMaxDistance", {
    Text = "ระยะทาง ESP สูงสุด", Default = 1387, Min = 0, Max = 50000, Rounding = 0,
})
Combat:AddToggle("AF_ESPEnabled",      { Text = "เปิดใช้งานแล้ว",   Default = false })
Combat:AddToggle("AF_ESPBox",          { Text = "กล่องแสดง",       Default = false })
Combat:AddToggle("AF_ESPTracers",      { Text = "แสดง Tracers",    Default = false })
Combat:AddToggle("AF_ESPTeam",         { Text = "ทีมโชว์",          Default = true })
Combat:AddToggle("AF_ESPDistance",     { Text = "แสดงระยะทาง",     Default = true })
Combat:AddToggle("AF_ESPName",         { Text = "ชื่อรายการ",       Default = true })
Combat:AddToggle("AF_ESPHealth",       { Text = "แสดงสุขภาพ",      Default = true })
Combat:AddToggle("AF_ESPOutlineText",  { Text = "ข้อความโครงร่าง",  Default = true })

Section(Combat, "พีวีพี")
Combat:AddToggle("AF_EnablePvP",       { Text = "เปิดใช้งาน PvP",               Default = true })
Combat:AddToggle("AF_NoStun",          { Text = "ไม่มีความเสียหายจากการสตัน",   Default = true })

Section(Combat, "การต่อสู้")
Combat:AddToggle("AF_GunAimbot",       { Text = "ปืนเอมบอท",       Default = true })
Combat:AddToggle("AF_SkillAimbot",     { Text = "ทักษะเล็งบอท",     Default = false })

Section(Combat, "การตั้งค่าการต่อสู้")
Combat:AddToggle("AF_IgnoreAllies",    { Text = "ไม่สนใจพันธมิตร",   Default = false })

local Bounty = Tabs.AutoFarm:AddRightGroupbox("ค่าหัว")
Section(Bounty, "ค่าหัวฟาร์มอัตโนมัติ")
-- เก็บป้ายไว้ใช้อัปเดตตัวเลขทีหลัง (Labels.X:SetText("..."))
local Labels = {}
Labels.BountyTotal   = Bounty:AddLabel("เงินรางวัลรวม 0  :  ดอลลาร์สหรัฐ")
Labels.BountyCurrent = Bounty:AddLabel("ปัจจุบัน: 0 ดอลลาร์สหรัฐ")
Labels.BountyEarned  = Bounty:AddLabel("ได้รับ : $0")
Section(Bounty, "เบ็ดเตล็ด")

--------------------------------------------------
-- ซ้ายบน : [อีเอสพีศัตรู | การตั้งค่าอีเอสพี]  (หน้าตา UI เท่านั้น)
--------------------------------------------------
local EspBox      = Tabs.Visuals:AddLeftTabbox()
local EnemyESP    = EspBox:AddTab("อีเอสพีศัตรู")
local ESPSettings = EspBox:AddTab("การตั้งค่าอีเอสพี")

EnemyESP:AddToggle("Nametags", { Text = "ป้ายชื่อ", Default = true })
    :AddColorPicker("NametagsColor", { Default = Color3.fromRGB(255, 255, 255), Title = "ป้ายชื่อ" })

EnemyESP:AddToggle("DisplayDistance", { Text = "แสดงระยะทาง", Default = true })

EnemyESP:AddToggle("Boxes", { Text = "กล่อง", Default = true })
    :AddColorPicker("BoxesColor", { Default = Color3.fromRGB(255, 255, 255), Title = "กล่อง" })
    :AddColorPicker("BoxesOutline", { Default = Color3.fromRGB(255, 255, 255), Title = "ขอบกล่อง" })

EnemyESP:AddToggle("Healthbars", { Text = "แถบสุขภาพ", Default = true })
    :AddColorPicker("HealthbarsColor", { Default = Color3.fromRGB(140, 170, 255), Title = "แถบสุขภาพ" })

EnemyESP:AddToggle("OffscreenArrows", { Text = "ลูกศรนอกจอ", Default = true })
    :AddColorPicker("OffscreenArrowsColor", { Default = Color3.fromRGB(255, 0, 255), Title = "ลูกศรนอกจอ" })

--------------------------------------------------
-- ซ้ายล่าง : [ท้องถิ่น | ศัตรู]
--------------------------------------------------
local ChamsBox = Tabs.Visuals:AddLeftTabbox()
local LocalTab = ChamsBox:AddTab("ท้องถิ่น")
local EnemyTab = ChamsBox:AddTab("ศัตรู")

LocalTab:AddToggle("GunChams", { Text = "กัน ชัมส์", Default = true })
    :AddColorPicker("GunChamsColor", { Default = Color3.fromRGB(110, 40, 255), Title = "กัน ชัมส์" })
LocalTab:AddSlider("GunChamsTransparency", {
    Text = "ความโปร่งใสของ Gun Chams", Default = 33, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

LocalTab:AddToggle("HandChams", { Text = "จามมือ", Default = true })
    :AddColorPicker("HandChamsColor", { Default = Color3.fromRGB(80, 30, 255), Title = "จามมือ" })
LocalTab:AddSlider("HandChamsTransparency", {
    Text = "ความโปร่งใสของ Hand Chams", Default = 33, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

LocalTab:AddToggle("VisualizeLocalPlayer", { Text = "เห็นภาพ LocalPlayer", Default = true })
    :AddColorPicker("VisualizeLocalPlayerColor", { Default = Color3.fromRGB(80, 30, 255), Title = "LocalPlayer" })
LocalTab:AddSlider("LocalPlayerTransparency", {
    Text = "ความโปร่งใสของ LocalPlayer", Default = 78, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

LocalTab:AddToggle("UseCustomCharacterModel", { Text = "ใช้โมเดลตัวละครแบบกำหนดเอง", Default = false })
LocalTab:AddDropdown("SelectedCharacterModel", {
    Text = "โมเดลตัวละครที่เลือก",
    Values = { "เสื้อคลุม (กำหนดเอง)" },
    Default = 1,
    Multi = false,
})
LocalTab:AddSlider("CharacterModelTransparency", {
    Text = "ความโปร่งใสของโมเดลตัวละคร", Default = 0, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

--------------------------------------------------
-- ขวาบน : ครอสแฮร์
--------------------------------------------------
local Crosshair = Tabs.Visuals:AddRightGroupbox("ครอสแฮร์")

Crosshair:AddToggle("EnableCrosshair", { Text = "เปิดใช้งาน Crosshair", Default = true })
    :AddColorPicker("CrosshairColor", { Default = Color3.fromRGB(140, 0, 255), Title = "Crosshair" })
Crosshair:AddToggle("AttachToMouse", { Text = "แนบไปกับเมาส์", Default = true })
Crosshair:AddToggle("ShowCrosshairDot", { Text = "แสดงจุดเล็ง", Default = false })
Crosshair:AddSlider("CrosshairSize", {
    Text = "ขนาดเป้าเล็ง", Default = 7, Min = 0, Max = 100, Rounding = 0, Suffix = "px",
})
Crosshair:AddSlider("CrosshairSpacing", {
    Text = "ระยะห่างของ Crosshair", Default = 2, Min = 0, Max = 20, Rounding = 0, Suffix = "px",
})

--------------------------------------------------
-- ขวาล่าง : [เรนเดอร์ | โลก]
--------------------------------------------------
local WorldBox  = Tabs.Visuals:AddRightTabbox()
local RenderTab = WorldBox:AddTab("เรนเดอร์")
local WorldTab  = WorldBox:AddTab("โลก")

RenderTab:AddToggle("ColorCorrection", { Text = "การแก้ไขสี", Default = true })
    :AddColorPicker("ColorCorrectionColor", { Default = Color3.fromRGB(170, 150, 220), Title = "การแก้ไขสี" })
RenderTab:AddSlider("Brightness", {
    Text = "ความสว่าง", Default = 0, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})
RenderTab:AddSlider("Contrast", {
    Text = "ตัดกัน", Default = 0, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})
RenderTab:AddSlider("Saturation", {
    Text = "ความอิ่มตัว", Default = 65, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

RenderTab:AddToggle("Bloom", { Text = "บลูม", Default = false })
RenderTab:AddSlider("BloomIntensity", { Text = "ความเข้ม", Default = 12, Min = 0, Max = 40, Rounding = 0 })
RenderTab:AddSlider("BloomSize",      { Text = "ขนาด",     Default = 24, Min = 0, Max = 56, Rounding = 0 })
RenderTab:AddSlider("BloomThreshold", { Text = "เกณฑ์",    Default = 8,  Min = 0, Max = 40, Rounding = 0 })

--------------------------------------------------
-- แท็บ การตั้งค่า : ล็อก UI + ปรับขนาด UI
--------------------------------------------------
local UIGroup = Tabs.Settings:AddLeftGroupbox("ตั้งค่า UI")

-- แผ่นโปร่งใสคลุมแถบชื่อ เพื่อกันการลากย้ายของ Linoria ตอนล็อก
local lockOverlay = Instance.new("TextButton")
lockOverlay.Name = "DRAGON_LockOverlay"
lockOverlay.Size = UDim2.new(1, 0, 0, 26)
lockOverlay.BackgroundTransparency = 1
lockOverlay.Text = ""
lockOverlay.AutoButtonColor = false
lockOverlay.Active = true
lockOverlay.ZIndex = 1000
lockOverlay.Visible = false
if Window.Holder then lockOverlay.Parent = Window.Holder end

UIGroup:AddToggle("LockUI", { Text = "ล็อก UI (กันเผลอลากย้าย)", Default = false })
Toggles.LockUI:OnChanged(function()
    lockOverlay.Visible = Toggles.LockUI.Value
end)

UIGroup:AddSlider("UISize", {
    Text = "ขนาด UI", Default = uiScale, Min = 0.5, Max = 2, Rounding = 2, Suffix = "x",
})
Options.UISize:OnChanged(function()
    uiScale = Options.UISize.Value
    if scaleObj then scaleObj.Scale = uiScale end
end)

UIGroup:AddButton({
    Text = "รีเซ็ตขนาด / ตำแหน่ง",
    Func = function()
        Options.UISize:SetValue(1.25)
        if Window.Holder then Window.Holder.Position = UDim2.fromScale(0.5, 0.5) end
    end,
})

--==================================================
-- ฟังก์ชันการทำงาน
--==================================================
local connections, cleanups = {}, {}
local function connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(connections, c)
    return c
end

--------------------------------------------------
-- Crosshair (ใช้ Drawing API)
--------------------------------------------------
local lines = {}
for i = 1, 4 do
    local l = Drawing.new("Line")
    l.Thickness = 1.5
    l.Visible = false
    lines[i] = l
end
local dot = Drawing.new("Circle")
dot.Radius = 2
dot.Filled = true
dot.NumSides = 16
dot.Visible = false

connect(RunService.RenderStepped, function()
    if not Toggles.EnableCrosshair.Value then
        for _, l in ipairs(lines) do l.Visible = false end
        dot.Visible = false
        return
    end

    local center = Toggles.AttachToMouse.Value
        and UserInputService:GetMouseLocation()
        or (Camera.ViewportSize / 2)

    local size  = Options.CrosshairSize.Value
    local gap   = Options.CrosshairSpacing.Value
    local color = Options.CrosshairColor.Value

    local dirs = { Vector2.new(0, -1), Vector2.new(0, 1), Vector2.new(-1, 0), Vector2.new(1, 0) }
    for i, d in ipairs(dirs) do
        local l = lines[i]
        l.From = center + d * gap
        l.To   = center + d * (gap + size)
        l.Color = color
        l.Visible = size > 0
    end

    dot.Position = center
    dot.Color = color
    dot.Visible = Toggles.ShowCrosshairDot.Value
end)

table.insert(cleanups, function()
    for _, l in ipairs(lines) do l:Remove() end
    dot:Remove()
end)

--------------------------------------------------
-- Color Correction + Bloom (Lighting)
--------------------------------------------------
local cc = Instance.new("ColorCorrectionEffect")
cc.Name = "UI_ColorCorrection"
cc.Parent = Lighting

local bloom = Instance.new("BloomEffect")
bloom.Name = "UI_Bloom"
bloom.Parent = Lighting

local function updateRender()
    cc.Enabled = Toggles.ColorCorrection.Value
    cc.Brightness = Options.Brightness.Value / 100
    cc.Contrast   = Options.Contrast.Value / 100
    cc.Saturation = Options.Saturation.Value / 100
    cc.TintColor  = Options.ColorCorrectionColor.Value

    bloom.Enabled   = Toggles.Bloom.Value
    bloom.Intensity = Options.BloomIntensity.Value / 10
    bloom.Size      = Options.BloomSize.Value
    bloom.Threshold = Options.BloomThreshold.Value / 10
end

for _, id in ipairs({ "ColorCorrection", "Bloom" }) do
    Toggles[id]:OnChanged(updateRender)
end
for _, id in ipairs({ "Brightness", "Contrast", "Saturation", "ColorCorrectionColor",
                      "BloomIntensity", "BloomSize", "BloomThreshold" }) do
    Options[id]:OnChanged(updateRender)
end
updateRender()

table.insert(cleanups, function()
    cc:Destroy()
    bloom:Destroy()
end)

--------------------------------------------------
-- Gun Chams / Hand Chams (viewmodel ของตัวเองบน Camera)
--------------------------------------------------
local original = setmetatable({}, { __mode = "k" })

local function isHandPart(part)
    local m = part:FindFirstAncestorWhichIsA("Model")
    while m do
        if m.Name:lower():find("arm") or m.Name:lower():find("hand") then return true end
        m = m:FindFirstAncestorWhichIsA("Model")
    end
    return false
end

local function paint(part, enabled, color, transparency)
    if enabled then
        if not original[part] then
            original[part] = { part.Material, part.Color, part.Transparency }
        end
        part.Material = Enum.Material.ForceField
        part.Color = color
        part.Transparency = transparency
    elseif original[part] then
        local o = original[part]
        part.Material, part.Color, part.Transparency = o[1], o[2], o[3]
        original[part] = nil
    end
end

connect(RunService.RenderStepped, function()
    for _, obj in ipairs(Camera:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Name ~= "HumanoidRootPart" then
            if isHandPart(obj) then
                paint(obj, Toggles.HandChams.Value,
                    Options.HandChamsColor.Value, Options.HandChamsTransparency.Value / 100)
            else
                paint(obj, Toggles.GunChams.Value,
                    Options.GunChamsColor.Value, Options.GunChamsTransparency.Value / 100)
            end
        end
    end
end)

table.insert(cleanups, function()
    for part, o in pairs(original) do
        if part and part.Parent then
            part.Material, part.Color, part.Transparency = o[1], o[2], o[3]
        end
    end
end)

--------------------------------------------------
-- Visualize LocalPlayer (Highlight บนตัวละครตัวเอง)
--------------------------------------------------
local hl = Instance.new("Highlight")
hl.Name = "UI_LocalHighlight"
hl.DepthMode = Enum.HighlightDepthMode.Occluded
hl.OutlineTransparency = 1

connect(RunService.RenderStepped, function()
    local char = LocalPlayer.Character
    if Toggles.VisualizeLocalPlayer.Value and char then
        hl.Adornee = char
        hl.Parent = char
        hl.FillColor = Options.VisualizeLocalPlayerColor.Value
        hl.FillTransparency = Options.LocalPlayerTransparency.Value / 100
        hl.Enabled = true
    else
        hl.Enabled = false
    end
end)
table.insert(cleanups, function() hl:Destroy() end)

--------------------------------------------------
-- แตะ 3 นิ้ว 2 ครั้ง เพื่อเปิด/ปิดเมนู (มือถือ)
--   ใช้ท่าเดียวกันทั้งเปิดและปิด
--------------------------------------------------
local REQUIRED_FINGERS = 3
local REQUIRED_TAPS    = 2
local TAP_GAP          = 1.5   -- แตะครั้งที่ 2 ต้องตามมาภายในกี่วินาที

local touches, armed = {}, true
local tapCount, lastTap = 0, 0

local function count()
    local n = 0
    for input in pairs(touches) do
        if input.UserInputState == Enum.UserInputState.End
            or input.UserInputState == Enum.UserInputState.Cancel then
            touches[input] = nil
        else
            n += 1
        end
    end
    return n
end

connect(UserInputService.InputBegan, function(input)
    if input.UserInputType ~= Enum.UserInputType.Touch then return end
    touches[input] = true

    if armed and count() >= REQUIRED_FINGERS then
        armed = false
        local now = os.clock()
        if now - lastTap > TAP_GAP then tapCount = 0 end
        lastTap = now
        tapCount += 1

        if tapCount >= REQUIRED_TAPS then
            tapCount = 0
            Library:Toggle()
        end
    end
end)

connect(UserInputService.InputEnded, function(input)
    if input.UserInputType ~= Enum.UserInputType.Touch then return end
    touches[input] = nil
    if count() < REQUIRED_FINGERS then armed = true end   -- ต้องยกนิ้วก่อนถึงนับครั้งต่อไป
end)

--------------------------------------------------
-- เก็บกวาดตอนปิดสคริปต์
--------------------------------------------------
Library:OnUnload(function()
    for _, c in ipairs(connections) do c:Disconnect() end
    for _, f in ipairs(cleanups) do pcall(f) end
end)
