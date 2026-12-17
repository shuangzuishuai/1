-- ============================================================
-- AURA v1.0 · Arsenal · 紧凑滑动版
-- 作者：辞
-- 小型横向滑动面板（一次只显示一张小卡片，可一直左右滑动）
-- 设置页同理 · 导航胶囊丝滑过渡 · 适配安卓/PC 注入器
-- 实时状态：玩家头像 + 名称 + 关键数据
-- 热键：F2 ESP · F3 自瞄 · F4 自动开火 · F5 卸载
-- ============================================================
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RF = game:GetService("ReplicatedFirst")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local WS = game:GetService("Workspace")
local LP = Players.LocalPlayer
local env = (type(getgenv) == "function" and getgenv()) or _G

if env.__AURA and type(env.__AURA) == "table" and env.__AURA.stop then
    pcall(env.__AURA.stop)
end
if env.__JB_CHEAT and type(env.__JB_CHEAT) == "table" and env.__JB_CHEAT.stopFn then
    pcall(env.__JB_CHEAT.stopFn)
end

-- ============================================================
-- 配置
-- ============================================================
local cfg = {
    esp = true, box = true, health = true, name = true, tracer = true, headdot = true, mates = true,
    aimbot = true, autofire = true, los = true, teamCheck = true,
    fov = 25, smooth = 1, maxDist = 600, fireAngle = 1.2,
}

local S = {
    stop = false,
    collapsed = false,
    lang = "zh",
    page = "home",
    currentTarget = nil,
    targetAng = nil,
    drawn = 0,
    conns = {},
    drawings = {},
    espObjs = {},
    chips = {},
    sliders = {},
    langChips = {},
    cards = {},
    logoPos = nil,
    winPos = nil,
    vp = nil,
    scale = 1,
}
local api = { cfg = cfg, state = S }
env.__AURA = api

local function addConn(c)
    table.insert(S.conns, c)
    return c
end

-- ============================================================
-- 语言表
-- ============================================================
local T = {
    zh = {
        navHome = "主页", navSettings = "设置",
        visualLabel = "VISUAL · 视觉", espTitle = "ESP 透视",
        chipEsp = "ESP 总开关", chipBox = "方框", chipHealth = "血条", chipName = "名称",
        chipTracer = "连线", chipHeaddot = "头点", chipMates = "队友",
        espHint = "每帧投影 · 墙后可见",
        visibleNow = "VISIBLE NOW", marked = "名玩家已被标记",
        combatLabel = "COMBAT · 战斗", aimTitle = "Aimbot 自瞄",
        chipAim = "自瞄", chipAutoFire = "自动开火", chipLos = "隔墙检测",
        slFov = "FOV 视野", slSmooth = "SMOOTH 平滑", slDist = "DIST 距离", slFire = "FIRE 开火角",
        aimHint = "锁定头部 · 隔墙不锁 · 仅对手",
        statusLabel = "STATUS · 状态", statusTitle = "实时状态",
        rowGun = "武器", rowAmmo = "弹药", rowTarget = "目标", rowKills = "击杀",
        rowWeapon = "武器",
        stateAlive = "存活", stateSpectate = "观战",
        systemLabel = "SYSTEM · 系统", systemTitle = "操作",
        btnDeploy = "快速部署", btnCollapse = "收起", btnSettings = "设置", btnUnload = "卸载脚本",
        hotkeysHint = "F2 ESP · F3 自瞄\nF4 开火 · F5 卸载",
        swipeHint = "左右滑动可查看更多卡片 →",
        settingsLabel = "SETTINGS · 设置", settingsTitle = "设置",
        langLabel = "语言", langHint = "界面文案即时切换",
        aboutLabel = "ABOUT · 关于", aboutTitle = "关于",
        rowVersion = "版本", versionVal = "AURA v1.0",
        rowAuthor = "作者", authorVal = "辞",
        rowGame = "平台", gameVal = "Roblox",
        notesLabel = "NOTES · 小字", notesTitle = "小字",
        notesText = "客户端叠加层 · 仅本地测试\nESP / Aimbot / Wall Check\n作者：辞 · AURA v1.0\nF2 ESP · F3 自瞄 · F4 开火 · F5 卸载",
        langZh = "中文", langEn = "English",
        onlineShort = "%d 在线",
    },
    en = {
        navHome = "Home", navSettings = "Settings",
        visualLabel = "VISUAL", espTitle = "ESP Overlay",
        chipEsp = "ESP", chipBox = "Box", chipHealth = "Health", chipName = "Name",
        chipTracer = "Tracer", chipHeaddot = "Head", chipMates = "Mates",
        espHint = "Per-frame projection · through walls",
        visibleNow = "VISIBLE NOW", marked = "players tracked",
        combatLabel = "COMBAT", aimTitle = "Aimbot",
        chipAim = "Aim", chipAutoFire = "Auto Fire", chipLos = "Wall Check",
        slFov = "FOV", slSmooth = "SMOOTH", slDist = "DIST", slFire = "FIRE Angle",
        aimHint = "Head lock · no wall lock · enemies only",
        statusLabel = "STATUS", statusTitle = "Live Status",
        rowGun = "Weapon", rowAmmo = "Ammo", rowTarget = "Target", rowKills = "Kills",
        stateAlive = "Alive", stateSpectate = "Spectating",
        systemLabel = "SYSTEM", systemTitle = "Actions",
        btnDeploy = "Quick Deploy", btnCollapse = "Minimize", btnSettings = "Settings", btnUnload = "Unload",
        hotkeysHint = "F2 ESP · F3 Aim\nF4 Fire · F5 Unload",
        swipeHint = "Swipe left / right for more cards →",
        settingsLabel = "SETTINGS", settingsTitle = "Settings",
        langLabel = "Language", langHint = "UI text switches instantly",
        aboutLabel = "ABOUT", aboutTitle = "About",
        rowVersion = "Version", versionVal = "AURA v1.0",
        rowAuthor = "Author", authorVal = "辞",
        rowGame = "Platform", gameVal = "Roblox",
        notesLabel = "NOTES", notesTitle = "Notes",
        notesText = "Client overlay · local testing only\nESP / Aimbot / Wall Check\nAuthor: 辞 · AURA v1.0\nF2 ESP · F3 Aim · F4 Fire · F5 Unload",
        langZh = "中文", langEn = "English",
        onlineShort = "%d online",
    },
}
local function Tt(key)
    local t = T[S.lang]
    return t[key] or T.zh[key] or tostring(key)
end

-- ============================================================
-- 游戏状态 / Input 接口
-- ============================================================
local State, Input
do
    local ok1, m = pcall(require, RF.Client.Utility.State)
    if ok1 and type(m) == "table" then State = m end
    local ok2, m2 = pcall(require, RF.Client.Utility.Input)
    if ok2 and type(m2) == "table" then Input = m2 end
end

local COL_ENEMY = Color3.fromRGB(255, 70, 70)
local COL_MATE = Color3.fromRGB(90, 255, 140)
local COL_HEAD = Color3.fromRGB(255, 220, 90)

local C = {
    bg = Color3.fromRGB(246, 245, 241),
    card = Color3.fromRGB(255, 255, 255),
    border = Color3.fromRGB(229, 228, 222),
    soft = Color3.fromRGB(240, 239, 234),
    text = Color3.fromRGB(20, 22, 26),
    muted = Color3.fromRGB(132, 136, 145),
    faint = Color3.fromRGB(168, 171, 178),
    dark = Color3.fromRGB(21, 23, 28),
    darkHover = Color3.fromRGB(37, 40, 48),
    mint = Color3.fromRGB(72, 205, 130),
    mintSoft = Color3.fromRGB(223, 247, 233),
    red = Color3.fromRGB(224, 86, 86),
}

-- ============================================================
-- 绘制（Drawing API）
-- ============================================================
local function mk(kind)
    local ok, d = pcall(function() return Drawing.new(kind) end)
    if ok and d then table.insert(S.drawings, d) end
    return d
end
local function setp(obj, props)
    if not obj then return end
    for k, v in pairs(props) do pcall(function() obj[k] = v end) end
end

local function getEspObjs(pl)
    local t = S.espObjs[pl]
    if not t then
        t = {
            box = mk("Square"),
            hpBg = mk("Square"),
            hp = mk("Square"),
            txt = mk("Text"),
            tracer = mk("Line"),
            head = mk("Circle"),
        }
        S.espObjs[pl] = t
    end
    return t
end
local function hideEsp(t)
    for _, d in pairs(t) do pcall(function() d.Visible = false end) end
end

-- ============================================================
-- 实体 / 战斗逻辑
-- ============================================================
local function isAlivePlayer(pl)
    local ok, v = pcall(function() return pl.Status and pl.Status.Alive and pl.Status.Alive.Value == true end)
    if ok and v then return true end
    local ch = pl.Character
    if not ch then return false end
    local h = ch:FindFirstChildOfClass("Humanoid")
    return h ~= nil and h.Health > 0
end
local function isEnemy(pl)
    if pl == LP then return false end
    if not cfg.teamCheck then return true end
    local t = LP.Team
    return t == nil or pl.Team ~= t
end
local function headPart(pl)
    local ch = pl.Character
    if not ch then return nil end
    return ch:FindFirstChild("Head") or ch:FindFirstChild("HeadHB") or ch:FindFirstChild("HumanoidRootPart")
end
local function rootPart(pl)
    local ch = pl.Character
    if not ch then return nil end
    return ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("LowerTorso") or ch:FindFirstChild("Torso")
end
local function healthOf(pl)
    local ch = pl.Character
    if not ch then return 0, 100 end
    local h = ch:FindFirstChildOfClass("Humanoid")
    if h then return h.Health, math.max(h.MaxHealth, 1) end
    return 0, 100
end
local function canShootLocal()
    if not isAlivePlayer(LP) then return false end
    if not State then return false end
    local gun = State.gun
    if typeof(gun) ~= "Instance" or not gun.Parent then return false end
    if State.equipped == "melee" or State.equipped == "none" then return false end
    if State.reloading or State.DISABLED then return false end
    return true
end

-- 隔墙检测：从摄像机到目标头部做射线，排除全部角色，只检测场景遮挡
local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude
losParams.IgnoreWater = true
local function hasLOS(targetPos)
    local cam = WS.CurrentCamera
    if not cam then return false end
    local origin = cam.CFrame.Position
    local exclude = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then table.insert(exclude, p.Character) end
    end
    if cam.Parent then table.insert(exclude, cam) end
    losParams.FilterDescendantsInstances = exclude
    local dir = targetPos - origin
    local ok, res = pcall(WS.Raycast, WS, origin, dir, losParams)
    if not ok or not res then return true end
    local inst = res.Instance
    if inst and not inst.CanCollide and inst.Transparency >= 0.95 then
        return true
    end
    return res.Distance >= dir.Magnitude - 1
end

local weFired = false
local function setFiring(on)
    if on == weFired then return end
    weFired = on
    if on then
        if Input and Input.Trigger and Input.Binds then pcall(Input.Trigger, Input.Binds.Mouse1, true) end
        if State and State.Held1 ~= true then State.Held1 = true end
    else
        if Input and Input.Trigger and Input.Binds then pcall(Input.Trigger, Input.Binds.Mouse1, false) end
        if State then State.Held1 = false end
    end
end
api.setFiring = setFiring

local function findTarget(cam)
    local camPos = cam.CFrame.Position
    local look = cam.CFrame.LookVector
    local best, bestAng, bestPos = nil, math.rad(cfg.fov), nil
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP and isEnemy(pl) and isAlivePlayer(pl) then
            local hp = headPart(pl)
            if hp then
                local pos = hp.Position
                local delta = pos - camPos
                local dist = delta.Magnitude
                if dist > 1 and dist <= cfg.maxDist then
                    local ang = math.acos(math.clamp(look:Dot(delta.Unit), -1, 1))
                    if ang < bestAng then
                        if (not cfg.los) or hasLOS(pos) then
                            bestAng = ang
                            best = pl
                            bestPos = pos
                        end
                    end
                end
            end
        end
    end
    return best, bestAng, bestPos
end

-- ============================================================
-- UI 基础
-- ============================================================
local function make(className, props, parent)
    local obj = Instance.new(className)
    for k, v in pairs(props or {}) do obj[k] = v end
    if parent then obj.Parent = parent end
    return obj
end
local function corner(obj, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 12)
    c.Parent = obj
    return c
end
local function stroke(obj, color, thickness)
    local s = Instance.new("UIStroke")
    s.Color = color or C.border
    s.Thickness = thickness or 1
    s.Parent = obj
    return s
end

-- 跨注入器/跨端：优先 gethui()，回退 PlayerGui
local function getGuiParent()
    local ok, h = pcall(function()
        if type(gethui) == "function" then return gethui() end
        return nil
    end)
    if ok and h then return h end
    return LP:WaitForChild("PlayerGui", 10)
end
local guiParent = getGuiParent()
local oldNames = { "AuraV1UI", "AuraV2UI" }
for _, parent in ipairs({ guiParent, LP:FindFirstChild("PlayerGui") }) do
    if parent then
        for _, old in ipairs(parent:GetChildren()) do
            for _, n in ipairs(oldNames) do
                if old.Name == n then old:Destroy() end
            end
        end
    end
end
local screen = make("ScreenGui", {
    Name = "AuraV1UI",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 9999,
}, guiParent)
pcall(function()
    if type(protectgui) == "function" then protectgui(screen) end
end)

local textBinds = {}
local function bindText(obj, key)
    table.insert(textBinds, { obj = obj, key = key })
    obj.Text = Tt(key)
    return obj
end

-- 紧凑尺寸
local W, H = 392, 300
local CARD_W, CARD_H = 340, 214
local LOGO_W, LOGO_H = 84, 34

local window = make("Frame", {
    Name = "Window",
    Parent = screen,
    Size = UDim2.new(0, W, 0, H),
    Position = UDim2.new(0, 40, 0, 40),
    BackgroundColor3 = C.bg,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Active = true,
}, screen)
corner(window, 16)
stroke(window, C.border, 1)
local uiScale = Instance.new("UIScale")
uiScale.Scale = 1
uiScale.Parent = window

-- ---------------- Header（高 50） ----------------
local header = make("Frame", {
    Parent = window,
    Size = UDim2.new(1, 0, 0, 50),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Active = true,
}, window)

local dragZone = make("Frame", {
    Name = "DragZone",
    Parent = header,
    Position = UDim2.new(0, 0, 0, 0),
    Size = UDim2.new(0, 92, 0, 50),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Active = true,
}, header)

local brandDot = make("Frame", {
    Parent = dragZone,
    Position = UDim2.new(0, 14, 0, 18),
    Size = UDim2.new(0, 6, 0, 14),
    BackgroundColor3 = C.mint,
    BorderSizePixel = 0,
}, dragZone)
corner(brandDot, 3)
make("TextLabel", {
    Parent = dragZone,
    Position = UDim2.new(0, 25, 0, 9),
    Size = UDim2.new(0, 70, 0, 32),
    BackgroundTransparency = 1,
    Text = "AURA",
    TextColor3 = C.text,
    Font = Enum.Font.GothamBold,
    TextSize = 20,
    TextXAlignment = Enum.TextXAlignment.Left,
}, dragZone)

-- 主页 / 设置 导航（滑块用 Tween 丝滑过渡）
local navBg = make("Frame", {
    Parent = header,
    Position = UDim2.new(0, 94, 0, 11),
    Size = UDim2.new(0, 150, 0, 28),
    BackgroundColor3 = C.soft,
    BorderSizePixel = 0,
}, header)
corner(navBg, 14)
stroke(navBg, C.border, 1)
local navSlider = make("Frame", {
    Parent = navBg,
    Position = UDim2.new(0, 3, 0, 3),
    Size = UDim2.new(0, 71, 0, 22),
    BackgroundColor3 = C.dark,
    BorderSizePixel = 0,
}, navBg)
corner(navSlider, 11)
local navTween = nil
local function makeNavBtn(x, key, onClick)
    local b = make("TextButton", {
        Parent = navBg,
        Position = UDim2.new(0, x, 0, 3),
        Size = UDim2.new(0, 71, 0, 22),
        BackgroundColor3 = C.dark,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = Tt(key),
        TextColor3 = C.muted,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
    }, navBg)
    corner(b, 11)
    table.insert(textBinds, { obj = b, key = key })
    b.MouseButton1Click:Connect(onClick)
    return b
end
local navHome, navSettings
navHome = makeNavBtn(3, "navHome", function() end)
navSettings = makeNavBtn(76, "navSettings", function() end)

local statePill = make("Frame", {
    Parent = header,
    Position = UDim2.new(0, 250, 0, 14),
    Size = UDim2.new(0, 96, 0, 22),
    BackgroundColor3 = C.mintSoft,
    BorderSizePixel = 0,
}, header)
corner(statePill, 11)
local stateDot = make("Frame", {
    Parent = statePill,
    Position = UDim2.new(0, 8, 0.5, -2.5),
    Size = UDim2.new(0, 5, 0, 5),
    BackgroundColor3 = C.mint,
    BorderSizePixel = 0,
}, statePill)
corner(stateDot, 2.5)
local statePillLabel = make("TextLabel", {
    Parent = statePill,
    Position = UDim2.new(0, 17, 0, 0),
    Size = UDim2.new(1, -20, 1, 0),
    BackgroundTransparency = 1,
    Text = "",
    TextColor3 = C.dark,
    Font = Enum.Font.GothamBold,
    TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left,
}, statePill)

local collapseBtn = make("TextButton", {
    Parent = header,
    Position = UDim2.new(0, W - 14 - 26, 0, 12),
    Size = UDim2.new(0, 26, 0, 26),
    BackgroundColor3 = C.soft,
    BorderSizePixel = 0,
    AutoButtonColor = false,
    Text = "–",
    TextColor3 = C.muted,
    Font = Enum.Font.GothamBold,
    TextSize = 14,
}, header)
corner(collapseBtn, 8)
stroke(collapseBtn, C.border, 1)
collapseBtn.MouseEnter:Connect(function()
    collapseBtn.BackgroundColor3 = C.card
    collapseBtn.TextColor3 = C.text
end)
collapseBtn.MouseLeave:Connect(function()
    collapseBtn.BackgroundColor3 = C.soft
    collapseBtn.TextColor3 = C.muted
end)

-- ============================================================
-- 通用控件（紧凑版）
-- ============================================================
local function makeSmallLabel(parent, key)
    local l = make("TextLabel", {
        Parent = parent, Position = UDim2.new(0, 14, 0, 9), Size = UDim2.new(0, 200, 0, 11),
        BackgroundTransparency = 1, Text = "",
        TextColor3 = C.faint, Font = Enum.Font.GothamBold, TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, parent)
    return bindText(l, key)
end
local function makeTitleLabel(parent, key)
    local l = make("TextLabel", {
        Parent = parent, Position = UDim2.new(0, 14, 0, 20), Size = UDim2.new(0, 240, 0, 26),
        BackgroundTransparency = 1, Text = "",
        TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 19,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, parent)
    return bindText(l, key)
end
local function makeCard(parent, w, order, labelKey, titleKey)
    local card = make("Frame", {
        Parent = parent,
        LayoutOrder = order,
        Size = UDim2.new(0, w, 0, CARD_H),
        BackgroundColor3 = C.card,
        BorderSizePixel = 0,
        -- PC 端：卡片空白处可拖动窗口；触屏端保持 False 以免影响横向滑动
        Active = not UIS.TouchEnabled,
    }, parent)
    corner(card, 14)
    stroke(card, C.border, 1)
    if labelKey then makeSmallLabel(card, labelKey) end
    if titleKey then makeTitleLabel(card, titleKey) end
    table.insert(S.cards, card)
    return card
end
local function makeChip(parent, x, y, w, key, labelKey, onChanged)
    local b = make("TextButton", {
        Parent = parent,
        Position = UDim2.new(0, x, 0, y),
        Size = UDim2.new(0, w, 0, 26),
        BackgroundColor3 = C.soft,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        TextColor3 = C.muted,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        ClipsDescendants = true,
    }, parent)
    corner(b, 9)
    local s = stroke(b, C.border, 1)
    local function refresh()
        local on = cfg[key]
        b.Text = Tt(labelKey)
        b.BackgroundColor3 = on and C.dark or C.soft
        b.TextColor3 = on and C.card or C.muted
        s.Color = on and C.dark or C.border
    end
    b.MouseButton1Click:Connect(function()
        cfg[key] = not cfg[key]
        refresh()
        if onChanged then pcall(onChanged, cfg[key]) end
    end)
    S.chips[key] = { btn = b, refresh = refresh }
    refresh()
    return b
end
local function makeBtn(parent, x, y, w, h, labelKey, dark, onClick)
    local b = make("TextButton", {
        Parent = parent,
        Position = UDim2.new(0, x, 0, y),
        Size = UDim2.new(0, w, 0, h),
        BackgroundColor3 = dark and C.dark or C.soft,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        TextColor3 = dark and C.card or C.text,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        ClipsDescendants = true,
    }, parent)
    corner(b, 9)
    stroke(b, dark and C.dark or C.border, 1)
    bindText(b, labelKey)
    b.MouseEnter:Connect(function()
        b.BackgroundColor3 = dark and C.darkHover or C.card
    end)
    b.MouseLeave:Connect(function()
        b.BackgroundColor3 = dark and C.dark or C.soft
    end)
    b.MouseButton1Click:Connect(function()
        if onClick then pcall(onClick) end
    end)
    return b
end
local function makeSlider(parent, x, y, w, key, min, max, step, fmt, labelKey)
    local box = make("Frame", {
        Parent = parent,
        Position = UDim2.new(0, x, 0, y),
        Size = UDim2.new(0, w, 0, 38),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, parent)
    local lab = make("TextLabel", {
        Parent = box,
        Position = UDim2.new(0, 0, 0, 0),
        Size = UDim2.new(0, w * 0.58, 0, 14),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = C.muted,
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, box)
    table.insert(textBinds, { obj = lab, key = labelKey })
    lab.Text = Tt(labelKey)
    local val = make("TextLabel", {
        Parent = box,
        Position = UDim2.new(0, w * 0.42, 0, 0),
        Size = UDim2.new(0, w * 0.58, 0, 14),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = C.text,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, box)
    local track = make("Frame", {
        Parent = box,
        Position = UDim2.new(0, 0, 0, 20),
        Size = UDim2.new(1, 0, 0, 4),
        BackgroundColor3 = C.soft,
        BorderSizePixel = 0,
    }, box)
    corner(track, 2)
    local fill = make("Frame", {
        Parent = track,
        Position = UDim2.new(0, 0, 0, 0),
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = C.dark,
        BorderSizePixel = 0,
    }, track)
    corner(fill, 2)
    local knob = make("Frame", {
        Parent = box,
        Position = UDim2.new(0, 0, 0, 17),
        Size = UDim2.new(0, 10, 0, 10),
        BackgroundColor3 = C.dark,
        BorderSizePixel = 0,
    }, box)
    corner(knob, 5)
    local hit = make("Frame", {
        Parent = box,
        Position = UDim2.new(0, 0, 0, 10),
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Active = true,
    }, box)
    local function refresh()
        local v = cfg[key]
        local frac = math.clamp((v - min) / (max - min), 0, 1)
        fill.Size = UDim2.new(frac, 0, 1, 0)
        knob.Position = UDim2.new(frac, -5, 0, 17)
        val.Text = fmt and fmt(v) or tostring(v)
    end
    local dragging = false
    local function applyX(px)
        local ax = track.AbsolutePosition.X
        local aw = track.AbsoluteSize.X
        local frac = math.clamp((px - ax) / math.max(aw, 1), 0, 1)
        local v = min + frac * (max - min)
        if step and step > 0 then v = math.floor(v / step + 0.5) * step end
        cfg[key] = math.clamp(v, min, max)
        refresh()
    end
    hit.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            applyX(input.Position.X)
        end
    end)
    addConn(UIS.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            applyX(input.Position.X)
        end
    end))
    addConn(UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
    refresh()
    table.insert(S.sliders, { refresh = refresh })
end

-- ============================================================
-- 页面容器（小窗口 + 横向滑动）
-- ============================================================
local function makeScroller(parent)
    local sf = make("ScrollingFrame", {
        Parent = parent,
        Position = UDim2.new(0, 12, 0, 52),
        Size = UDim2.new(1, -24, 0, H - 52 - 10),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.X,
        ScrollingDirection = Enum.ScrollingDirection.X,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = C.border,
        ScrollBarImageTransparency = 0.2,
        ClipsDescendants = true,
        ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
    }, window)
    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.VerticalAlignment = Enum.VerticalAlignment.Top
    layout.Parent = sf
    return sf
end
local homeFrame = makeScroller(window)

-- ============================================================
-- 主页卡片
-- ============================================================
-- 1) ESP
local cardEsp = makeCard(homeFrame, CARD_W, 1, "visualLabel", "espTitle")
makeChip(cardEsp, 14, 54, 96, "esp", "chipEsp")
makeChip(cardEsp, 116, 54, 56, "box", "chipBox")
makeChip(cardEsp, 178, 54, 56, "health", "chipHealth")
makeChip(cardEsp, 240, 54, 56, "name", "chipName")
makeChip(cardEsp, 14, 86, 56, "tracer", "chipTracer")
makeChip(cardEsp, 76, 86, 56, "headdot", "chipHeaddot")
makeChip(cardEsp, 138, 86, 56, "mates", "chipMates")
local espHint = make("TextLabel", {
    Parent = cardEsp, Position = UDim2.new(0, 14, 0, 118), Size = UDim2.new(1, -28, 0, 14),
    BackgroundTransparency = 1, Text = "", TextColor3 = C.muted,
    Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
}, cardEsp)
bindText(espHint, "espHint")
local visNow = make("TextLabel", {
    Parent = cardEsp, Position = UDim2.new(0, 14, 0, 140), Size = UDim2.new(0, 100, 0, 11),
    BackgroundTransparency = 1, Text = "", TextColor3 = C.faint,
    Font = Enum.Font.GothamBold, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Left,
}, cardEsp)
bindText(visNow, "visibleNow")
local espCountLabel = make("TextLabel", {
    Parent = cardEsp, Position = UDim2.new(0, 14, 0, 152), Size = UDim2.new(0, 60, 0, 32),
    BackgroundTransparency = 1, Text = "0", TextColor3 = C.text,
    Font = Enum.Font.GothamBold, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left,
}, cardEsp)
local markedLabel = make("TextLabel", {
    Parent = cardEsp, Position = UDim2.new(0, 56, 0, 162), Size = UDim2.new(0, 180, 0, 20),
    BackgroundTransparency = 1, Text = "", TextColor3 = C.muted,
    Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
}, cardEsp)
bindText(markedLabel, "marked")

-- 2) Aimbot
local cardAim = makeCard(homeFrame, CARD_W, 2, "combatLabel", "aimTitle")
makeChip(cardAim, 14, 54, 68, "aimbot", "chipAim", function(on) if not on then setFiring(false) end end)
makeChip(cardAim, 88, 54, 86, "autofire", "chipAutoFire", function(on) if not on then setFiring(false) end end)
makeChip(cardAim, 180, 54, 86, "los", "chipLos")
makeSlider(cardAim, 14, 90, 146, "fov", 5, 90, 1, function(v) return string.format("%d°", v) end, "slFov")
makeSlider(cardAim, 170, 90, 146, "smooth", 1, 10, 1, function(v) return string.format("%d×", v) end, "slSmooth")
makeSlider(cardAim, 14, 134, 146, "maxDist", 50, 1500, 10, function(v) return string.format("%d", v) end, "slDist")
makeSlider(cardAim, 170, 134, 146, "fireAngle", 0.3, 5, 0.1, function(v) return string.format("%.1f°", v) end, "slFire")
local aimHint = make("TextLabel", {
    Parent = cardAim, Position = UDim2.new(0, 14, 0, 180), Size = UDim2.new(1, -28, 0, 14),
    BackgroundTransparency = 1, Text = "", TextColor3 = C.muted,
    Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
}, cardAim)
bindText(aimHint, "aimHint")

-- 3) 实时状态（头像 + 名称 + 数据）
local cardSt = makeCard(homeFrame, CARD_W, 3, "statusLabel", "statusTitle")
local avatarFrame = make("Frame", {
    Parent = cardSt, Position = UDim2.new(0, 14, 0, 54), Size = UDim2.new(0, 40, 0, 40),
    BackgroundColor3 = C.soft, BorderSizePixel = 0, ClipsDescendants = true,
}, cardSt)
corner(avatarFrame, 10)
stroke(avatarFrame, C.border, 1)
local avatarImg = make("ImageLabel", {
    Parent = avatarFrame, Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
    Image = "", ScaleType = Enum.ScaleType.Crop, BorderSizePixel = 0,
}, avatarFrame)
corner(avatarImg, 10)
local avatarLetter = make("TextLabel", {
    Parent = avatarFrame, Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
    Text = string.upper(string.sub(LP.Name, 1, 1)), TextColor3 = C.muted,
    Font = Enum.Font.GothamBold, TextSize = 16,
}, avatarFrame)
local avatarName = make("TextLabel", {
    Parent = cardSt, Position = UDim2.new(0, 60, 0, 52), Size = UDim2.new(0, 240, 0, 18),
    BackgroundTransparency = 1, Text = LP.Name, TextColor3 = C.text,
    Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, cardSt)
local avatarSub = make("TextLabel", {
    Parent = cardSt, Position = UDim2.new(0, 60, 0, 70), Size = UDim2.new(0, 240, 0, 14),
    BackgroundTransparency = 1, Text = "—", TextColor3 = C.muted,
    Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
}, cardSt)
local function makeStat(parent, x, y, labelKey)
    local l = make("TextLabel", {
        Parent = parent, Position = UDim2.new(0, x, 0, y), Size = UDim2.new(0, 150, 0, 11),
        BackgroundTransparency = 1, Text = "", TextColor3 = C.faint,
        Font = Enum.Font.GothamBold, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Left,
    }, parent)
    bindText(l, labelKey)
    return make("TextLabel", {
        Parent = parent, Position = UDim2.new(0, x, 0, y + 12), Size = UDim2.new(0, 150, 0, 18),
        BackgroundTransparency = 1, Text = "—", TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, parent)
end
local stGun = makeStat(cardSt, 14, 100, "rowGun")
local stAmmo = makeStat(cardSt, 176, 100, "rowAmmo")
local stTarget = makeStat(cardSt, 14, 136, "rowTarget")
local stKills = makeStat(cardSt, 176, 136, "rowKills")
local stHint = make("TextLabel", {
    Parent = cardSt, Position = UDim2.new(0, 14, 0, 174), Size = UDim2.new(1, -28, 0, 26),
    BackgroundTransparency = 1, Text = "", TextColor3 = C.muted,
    Font = Enum.Font.GothamMedium, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true,
}, cardSt)
bindText(stHint, "hotkeysHint")

-- 4) 操作
local cardAct = makeCard(homeFrame, CARD_W, 4, "systemLabel", "systemTitle")
local swipeHint = make("TextLabel", {
    Parent = cardAct, Position = UDim2.new(0, 14, 0, 54), Size = UDim2.new(1, -28, 0, 13),
    BackgroundTransparency = 1, Text = "", TextColor3 = C.muted,
    Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
}, cardAct)
bindText(swipeHint, "swipeHint")

-- ============================================================
-- 设置页（横向滑动）
-- ============================================================
local settingsFrame = makeScroller(window)
settingsFrame.Visible = false

local cardLang = makeCard(settingsFrame, CARD_W, 1, "settingsLabel", "settingsTitle")
local langLabel = make("TextLabel", {
    Parent = cardLang, Position = UDim2.new(0, 14, 0, 56), Size = UDim2.new(0, 120, 0, 14),
    BackgroundTransparency = 1, Text = "", TextColor3 = C.muted,
    Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
}, cardLang)
bindText(langLabel, "langLabel")
local function makeLangChip(x, w, code, labelKey)
    local b = make("TextButton", {
        Parent = cardLang,
        Position = UDim2.new(0, x, 0, 76),
        Size = UDim2.new(0, w, 0, 32),
        BackgroundColor3 = C.soft,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        TextColor3 = C.muted,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
    }, cardLang)
    corner(b, 10)
    local s = stroke(b, C.border, 1)
    local function refresh()
        local on = S.lang == code
        b.Text = T[code][labelKey]
        b.BackgroundColor3 = on and C.dark or C.soft
        b.TextColor3 = on and C.card or C.muted
        s.Color = on and C.dark or C.border
    end
    b.MouseButton1Click:Connect(function()
        if S.lang ~= code then
            S.lang = code
            applyLang()
        end
    end)
    table.insert(S.langChips, { refresh = refresh })
    refresh()
    return b
end
makeLangChip(14, 130, "zh", "langZh")
makeLangChip(154, 130, "en", "langEn")
local langHint = make("TextLabel", {
    Parent = cardLang, Position = UDim2.new(0, 14, 0, 122), Size = UDim2.new(1, -28, 0, 14),
    BackgroundTransparency = 1, Text = "", TextColor3 = C.muted,
    Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
}, cardLang)
bindText(langHint, "langHint")

local cardAbout = makeCard(settingsFrame, CARD_W, 2, "aboutLabel", "aboutTitle")
local aboutRows = {}
local function makeAboutRow(y, labelKey, valueText, accent)
    local l = make("TextLabel", {
        Parent = cardAbout, Position = UDim2.new(0, 14, 0, y), Size = UDim2.new(0, 80, 0, 22),
        BackgroundTransparency = 1, Text = "", TextColor3 = C.muted,
        Font = Enum.Font.GothamMedium, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
    }, cardAbout)
    bindText(l, labelKey)
    return make("TextLabel", {
        Parent = cardAbout, Position = UDim2.new(0, 100, 0, y), Size = UDim2.new(0, 226, 0, 22),
        BackgroundTransparency = 1, Text = valueText, TextColor3 = accent or C.text,
        Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right,
    }, cardAbout)
end
aboutRows.version = makeAboutRow(64, "rowVersion", Tt("versionVal"), C.mint)
aboutRows.author = makeAboutRow(94, "rowAuthor", Tt("authorVal"))
aboutRows.game = makeAboutRow(124, "rowGame", Tt("gameVal"))

local cardNotes = makeCard(settingsFrame, CARD_W, 3, "notesLabel", "notesTitle")
local notesText = make("TextLabel", {
    Parent = cardNotes,
    Position = UDim2.new(0, 14, 0, 56),
    Size = UDim2.new(1, -28, 0, 130),
    BackgroundTransparency = 1,
    Text = "",
    TextColor3 = C.muted,
    Font = Enum.Font.GothamMedium,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true,
}, cardNotes)
bindText(notesText, "notesText")
make("TextLabel", {
    Parent = cardNotes, Position = UDim2.new(0, 14, 0, 190), Size = UDim2.new(1, -28, 0, 14),
    BackgroundTransparency = 1, Text = "AURA v1.0", TextColor3 = C.faint,
    Font = Enum.Font.GothamBold, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
}, cardNotes)

-- ============================================================
-- 导航（丝滑切换）/ 语言
-- ============================================================
local function refreshNav(instant)
    local home = S.page == "home"
    local target = UDim2.new(0, home and 3 or 76, 0, 3)
    if navTween then pcall(function() navTween:Cancel() end); navTween = nil end
    if instant then
        navSlider.Position = target
    else
        navTween = TweenService:Create(navSlider, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = target })
        navTween:Play()
    end
    navHome.TextColor3 = home and C.card or C.muted
    navSettings.TextColor3 = home and C.muted or C.card
end
local function setPage(page, instant)
    S.page = (page == "settings") and "settings" or "home"
    homeFrame.Visible = S.page == "home"
    settingsFrame.Visible = S.page == "settings"
    refreshNav(instant)
end
navHome.MouseButton1Click:Connect(function() setPage("home") end)
navSettings.MouseButton1Click:Connect(function() setPage("settings") end)

function applyLang()
    for _, b in ipairs(textBinds) do b.obj.Text = Tt(b.key) end
    for _, c in pairs(S.chips) do c.refresh() end
    for _, s in ipairs(S.sliders) do s.refresh() end
    for _, lc in ipairs(S.langChips) do lc.refresh() end
    aboutRows.version.Text = Tt("versionVal")
    aboutRows.author.Text = Tt("authorVal")
    aboutRows.game.Text = Tt("gameVal")
    refreshNav(true)
    updateStatus()
end
api.setLang = function(code)
    S.lang = (code == "en") and "en" or "zh"
    applyLang()
end

-- ============================================================
-- 折叠标志（固定不动 · 可拖动 · 单击展开）
-- ============================================================
local logo = make("Frame", {
    Name = "AuraLogo",
    Parent = screen,
    Size = UDim2.new(0, LOGO_W, 0, LOGO_H),
    Position = UDim2.new(0, 100, 0, 100),
    BackgroundColor3 = C.dark,
    BorderSizePixel = 0,
    Visible = false,
    Active = true,
}, screen)
corner(logo, 17)
stroke(logo, C.mint, 1.2)
local logoScale = Instance.new("UIScale")
logoScale.Scale = 1
logoScale.Parent = logo
local logoDot = make("Frame", {
    Parent = logo,
    Position = UDim2.new(0, 11, 0.5, -3),
    Size = UDim2.new(0, 6, 0, 6),
    BackgroundColor3 = C.mint,
    BorderSizePixel = 0,
}, logo)
corner(logoDot, 3)
make("TextLabel", {
    Parent = logo,
    Position = UDim2.new(0, 23, 0, 0),
    Size = UDim2.new(1, -23, 1, 0),
    BackgroundTransparency = 1,
    Text = "AURA",
    TextColor3 = C.card,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left,
}, logo)

-- ============================================================
-- 响应式布局（安卓 / PC 适配）
-- ============================================================
local function viewportSize()
    local cam = WS.CurrentCamera
    if cam then return cam.ViewportSize end
    return Vector2.new(1920, 1080)
end
local function clampWindow()
    local vp = S.vp or viewportSize()
    local sc = S.scale or 1
    local p = S.winPos or Vector2.new(0, 0)
    local x = math.clamp(p.X, 0, math.max(0, vp.X - W * sc))
    local y = math.clamp(p.Y, 0, math.max(0, vp.Y - H * sc))
    S.winPos = Vector2.new(x, y)
    window.Position = UDim2.new(0, x, 0, y)
end
local function clampLogoPos()
    local vp = S.vp or viewportSize()
    local sc = S.scale or 1
    local p = S.logoPos or Vector2.new(0, 0)
    local x = math.clamp(p.X, 2, math.max(2, vp.X - LOGO_W * sc - 2))
    local y = math.clamp(p.Y, 2, math.max(2, vp.Y - LOGO_H * sc - 2))
    S.logoPos = Vector2.new(x, y)
    logo.Position = UDim2.new(0, x, 0, y)
end
local function applyResponsive()
    local vp = viewportSize()
    S.vp = vp
    local sc = math.clamp(math.min(vp.X / (W + 36), vp.Y / (H + 32)), 0.62, 1)
    S.scale = sc
    uiScale.Scale = sc
    logoScale.Scale = sc
    if not S.winPos then
        S.winPos = Vector2.new((vp.X - W * sc) / 2, (vp.Y - H * sc) / 2)
    end
    clampWindow()
    if S.logoPos then clampLogoPos() end
end

local function minimize()
    S.collapsed = true
    window.Visible = false
    logo.Visible = true
    if not S.logoPos then
        local vp = S.vp or viewportSize()
        local sc = S.scale or 1
        S.logoPos = Vector2.new(vp.X - LOGO_W * sc - 16, 16)
    end
    clampLogoPos()
end
local function expand()
    S.collapsed = false
    logo.Visible = false
    window.Visible = true
end
api.minimize = minimize
api.expand = expand
collapseBtn.MouseButton1Click:Connect(minimize)

-- 标志拖拽（支持鼠标 + 触摸；松手定住）
local logoDrag = { active = false, moved = false, startPos = Vector3.zero, origin = Vector2.zero }
logo.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        logoDrag.active = true
        logoDrag.moved = false
        logoDrag.startPos = input.Position
        logoDrag.origin = S.logoPos or Vector2.new(logo.AbsolutePosition.X, logo.AbsolutePosition.Y)
    end
end)
addConn(UIS.InputChanged:Connect(function(input)
    if not logoDrag.active then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        local delta = input.Position - logoDrag.startPos
        if delta.Magnitude > 6 then logoDrag.moved = true end
        if logoDrag.moved then
            S.logoPos = Vector2.new(logoDrag.origin.X + delta.X, logoDrag.origin.Y + delta.Y)
            clampLogoPos()
        end
    end
end))
addConn(UIS.InputEnded:Connect(function(input)
    if not logoDrag.active then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        logoDrag.active = false
        if not logoDrag.moved then
            expand()
        else
            clampLogoPos()
        end
    end
end))

-- 窗口拖拽（支持鼠标 + 触摸；整块空白区/卡片/标题/背景都可拖动，松手定住）
local winDrag = { active = false, startPos = nil, origin = Vector2.zero }
local function beginWinDrag(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        winDrag.active = true
        winDrag.startPos = input.Position
        winDrag.origin = S.winPos or Vector2.new(window.AbsolutePosition.X, window.AbsolutePosition.Y)
    end
end
window.InputBegan:Connect(beginWinDrag)
header.InputBegan:Connect(beginWinDrag)
dragZone.InputBegan:Connect(beginWinDrag)
for _, card in ipairs(S.cards) do
    card.InputBegan:Connect(beginWinDrag)
end
addConn(UIS.InputChanged:Connect(function(input)
    if not winDrag.active then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        if input.UserInputType == Enum.UserInputType.MouseMovement and not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            winDrag.active = false
            return
        end
        local delta = input.Position - winDrag.startPos
        S.winPos = Vector2.new(winDrag.origin.X + delta.X, winDrag.origin.Y + delta.Y)
        clampWindow()
    end
end))
addConn(UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        winDrag.active = false
    end
end))

-- ============================================================
-- 操作卡片按钮
-- ============================================================
local function quickDeploy()
    local pgui = LP:FindFirstChild("PlayerGui")
    if not pgui then return end
    local play = pgui:FindFirstChild("Menew_Main")
    play = play and play:FindFirstChild("Container") and play.Container:FindFirstChild("Play")
    if play and play:IsA("GuiButton") and firesignal then pcall(firesignal, play.MouseButton1Click) end
    task.delay(1.2, function()
        local gui = pgui:FindFirstChild("GUI")
        local ts = gui and gui:FindFirstChild("TeamSelection")
        local btns = ts and ts:FindFirstChild("Buttons")
        if not btns then return end
        for _, name in ipairs({ "Rd", "Blu", "Grn", "Ylw" }) do
            local b = btns:FindFirstChild(name)
            local lock = b and b:FindFirstChild("lock")
            if b and lock and not lock.Visible and firesignal then
                pcall(firesignal, b.MouseButton1Down)
                break
            end
        end
    end)
end

local function stop()
    if S.stop then return end
    S.stop = true
    pcall(setFiring, false)
    pcall(function() RunService:UnbindFromRenderStep("AuraV1_Render") end)
    for _, c in ipairs(S.conns) do pcall(function() c:Disconnect() end) end
    for _, d in ipairs(S.drawings) do pcall(function() d:Remove() end) end
    table.clear(S.conns)
    table.clear(S.drawings)
    table.clear(S.espObjs)
    pcall(function() screen:Destroy() end)
    if env.__AURA == api then env.__AURA = nil end
end
api.stop = stop

makeBtn(cardAct, 14, 80, 312, 32, "btnDeploy", true, quickDeploy)
makeBtn(cardAct, 14, 120, 100, 28, "btnCollapse", false, minimize)
makeBtn(cardAct, 120, 120, 100, 28, "btnSettings", false, function() setPage("settings") end)
makeBtn(cardAct, 226, 120, 100, 28, "btnUnload", false, stop)
local actHint = make("TextLabel", {
    Parent = cardAct, Position = UDim2.new(0, 14, 0, 158), Size = UDim2.new(1, -28, 0, 40),
    BackgroundTransparency = 1, Text = "", TextColor3 = C.muted,
    Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true,
}, cardAct)
bindText(actHint, "hotkeysHint")

-- ============================================================
-- 玩家头像加载（异步，失败时显示名字首字母）
-- ============================================================
local avatarReady = false
task.spawn(function()
    local ok, img = pcall(function()
        return Players:GetUserThumbnailAsync(LP.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
    end)
    if ok and type(img) == "string" and img ~= "" and not S.stop then
        avatarImg.Image = img
        avatarLetter.Visible = false
        avatarReady = true
    end
end)
api.avatarReady = function() return avatarReady end

-- ============================================================
-- 热键
-- ============================================================
addConn(UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    local k = input.KeyCode
    local function flip(key)
        cfg[key] = not cfg[key]
        local c = S.chips[key]
        if c then c.refresh() end
        return cfg[key]
    end
    if k == Enum.KeyCode.F2 then
        local on = flip("esp")
        if not on then for _, o in pairs(S.espObjs) do hideEsp(o) end end
    elseif k == Enum.KeyCode.F3 then
        local on = flip("aimbot")
        if not on then setFiring(false) end
    elseif k == Enum.KeyCode.F4 then
        local on = flip("autofire")
        if not on then setFiring(false) end
    elseif k == Enum.KeyCode.F5 then
        stop()
    end
end))

-- ============================================================
-- 状态面板刷新
-- ============================================================
local statusAcc = 0
function updateStatus()
    statePillLabel.Text = string.format(Tt("onlineShort"), #Players:GetPlayers())
    espCountLabel.Text = tostring(S.drawn)
    avatarName.Text = LP.Name
    local alive = isAlivePlayer(LP)
    avatarSub.Text = ((LP.Team and LP.Team.Name) or "—") .. " · " .. (alive and Tt("stateAlive") or Tt("stateSpectate"))
    avatarSub.TextColor3 = alive and C.mint or C.muted
    if State then
        local gun = State.gun
        stGun.Text = typeof(gun) == "Instance" and gun.Name or tostring(State.equipped or "—")
        stAmmo.Text = tostring(State.ammocount or 0)
        stKills.Text = tostring(LP.Status and LP.Status.SessionKills and LP.Status.SessionKills.Value or 0)
    end
    if S.currentTarget then
        stTarget.Text = string.format("%s %.1f°", S.currentTarget.Name, math.deg(S.targetAng or 0))
    else
        stTarget.Text = "—"
    end
end

-- ============================================================
-- 渲染循环
-- ============================================================
local lastVp = nil
local function renderStep(dt)
    if S.stop then return end
    local cam = WS.CurrentCamera
    if not cam then return end
    if cam.ViewportSize ~= lastVp then
        lastVp = cam.ViewportSize
        applyResponsive()
    end
    local vp = cam.ViewportSize
    local cx = vp.X / 2

    -- 自瞄
    local target, tAng, tPos = nil, nil, nil
    if cfg.aimbot and canShootLocal() then
        target, tAng, tPos = findTarget(cam)
        if target and tPos then
            local camPos = cam.CFrame.Position
            local want = CFrame.new(camPos, tPos)
            if cfg.smooth and cfg.smooth > 1 then
                cam.CFrame = cam.CFrame:Lerp(want, 1 / cfg.smooth)
            else
                cam.CFrame = want
            end
            if cfg.autofire and tAng <= math.rad(cfg.fireAngle) then
                setFiring(true)
            else
                setFiring(false)
            end
        else
            setFiring(false)
        end
    else
        setFiring(false)
    end
    S.currentTarget = target
    S.targetAng = tAng

    -- ESP
    for _, o in pairs(S.espObjs) do hideEsp(o) end
    S.drawn = 0
    if cfg.esp then
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LP and isAlivePlayer(pl) and (cfg.mates or isEnemy(pl)) then
                local ch = pl.Character
                local hp = ch and (ch:FindFirstChild("Head") or ch:FindFirstChild("HeadHB"))
                local rp = rootPart(pl)
                if hp and rp then
                    local topPos = hp.Position + Vector3.new(0, 0.8, 0)
                    local botPos = rp.Position - Vector3.new(0, 3.2, 0)
                    local topScreen, topOn = cam:WorldToViewportPoint(topPos)
                    local botScreen, botOn = cam:WorldToViewportPoint(botPos)
                    if topOn and botOn and topScreen.Z > 0 and botScreen.Z > 0 then
                        local objs = getEspObjs(pl)
                        local h = math.max(botScreen.Y - topScreen.Y, 12)
                        local w = h * 0.58
                        local left = topScreen.X - w / 2
                        local topY = topScreen.Y
                        local enemy = isEnemy(pl)
                        local col = enemy and COL_ENEMY or COL_MATE
                        local dist = (hp.Position - cam.CFrame.Position).Magnitude
                        S.drawn += 1

                        if cfg.box then
                            setp(objs.box, { Visible = true, Position = Vector2.new(left, topY), Size = Vector2.new(w, h), Color = col, Thickness = 1, Filled = false })
                        end
                        if cfg.health then
                            local curHp, maxHp = healthOf(pl)
                            local frac = math.clamp(curHp / maxHp, 0, 1)
                            local bx = left + w + 4
                            setp(objs.hpBg, { Visible = true, Position = Vector2.new(bx, topY), Size = Vector2.new(3, h), Color = Color3.fromRGB(20, 20, 20), Thickness = 0, Filled = true, Transparency = 0.35 })
                            setp(objs.hp, { Visible = true, Position = Vector2.new(bx, topY + h * (1 - frac)), Size = Vector2.new(3, h * frac), Color = curHp / maxHp > 0.5 and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 90, 60), Thickness = 0, Filled = true, Transparency = 0 })
                        end
                        if cfg.name then
                            setp(objs.txt, { Visible = true, Text = string.format("%s  %dm  [%s]", pl.Name, math.floor(dist), (pl.Team and pl.Team.Name) or "?"), Size = 13, Position = Vector2.new(topScreen.X, topY - 16), Color = col, Center = true, Outline = true, OutlineColor = Color3.new(0, 0, 0) })
                        end
                        if cfg.tracer then
                            setp(objs.tracer, { Visible = true, From = Vector2.new(cx, vp.Y - 1), To = Vector2.new(topScreen.X, topY), Color = col, Thickness = 1, Transparency = 0.5 })
                        end
                        if cfg.headdot then
                            setp(objs.head, { Visible = true, Position = Vector2.new(topScreen.X, topY + 6), Radius = 2, Color = COL_HEAD, Filled = true, Thickness = 0, Transparency = 0 })
                        end
                    end
                end
            end
        end
    end

    statusAcc += dt
    if statusAcc >= 0.15 then
        statusAcc = 0
        updateStatus()
    end
end

local lastClock = os.clock()
RunService:BindToRenderStep("AuraV1_Render", Enum.RenderPriority.Camera.Value + 10, function()
    local now = os.clock()
    local dt = math.clamp(now - lastClock, 0, 0.1)
    lastClock = now
    renderStep(dt)
end)

applyResponsive()
setPage("home", true)
applyLang()
print("[AURA v1.0] loaded · compact swipe UI · author: 辞")
return "AURA v1.0 loaded"
