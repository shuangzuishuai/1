-- ============================================================
-- FNAF 2 自动过夜 + 监控（辞制作）
-- 用法：进入 Roblox 的 FNAF 2 后，把本文件全部内容粘贴到执行器运行；
--       或直接用同名的 .lua 文件加载。
-- 功能：
--   * 极简毛玻璃状态栏：居中、半透明、自动缩放适配不同屏幕，带开机动画
--   * 自动识别单人/合作：合作显示队员头像+名字（★=host），单人显示自己
--   * 单人自动过夜默认开启（autoWinSolo=true）；合作自动戴/脱面具、脉冲大厅灯、自动拧音乐盒
--   * 大厅灯脉冲省电：Foxy/Mangle 出现先亮 1 秒，之后每个 5 秒 AI tick 前 1.5 秒 + 后 0.5 秒亮灯
--   * 灯灭空档拧音乐盒；平时低于 70% 开始，补到 97% 才停
--   * 动作变化由每帧快路径直接发送，不等客户端 50ms 节流
--   * 游戏内聊天自动给队友发关键警报（TextChatService；默认只有非 host 的脚本发，避免双发）
--   * 队友如果也运行本文件，他本地也会自动弹同样的警报（不依赖聊天）
--   * 可选 Discord/ntfy webhook；日志 fnaf2_monitor.log
-- 配置说明：
--   teamChatAlerts = "auto" 默认只有非 host 发；"always" 双方都发；"host"/"guest" 指定一方；false 关闭
--   想走外部推送：把 webhook 填成 Discord webhook 或 https://ntfy.sh/<主题>，webhookKind 对应 discord/ntfy
-- 停止：
--   getgenv().FNAF2_MONITOR.stop()
--   getgenv().FNAF2_AUTOPILOT.stop()
-- 电量说明：合作服电量由服务器控制，无法本地改满；脉冲灯就是省电方案。
-- 安卓注入器：需要支持 getgenv 和 debug.getupvalue（合作自动过夜用；纯监控不需要）
-- 注意：合作局如果 host 和 guest 都运行本脚本，聊天默认由非 host 一方发，避免重复。
-- ============================================================
getgenv().FNAF2_MONITOR_CONFIG = {
    autoWinSolo = true,        -- 单人局自动过夜（默认开；改成 false 可关）
    brand = "辞制作",
    showOverlay = true,
    toast = true,
    blur = true,
    blurSize = 12,
    bootAnimation = true,
    teamChatAlerts = "auto",   -- auto / always / host / guest / false
    webhook = "",              -- 可选：Discord webhook 或 https://ntfy.sh/<主题>
    webhookKind = "discord",   -- discord / ntfy / generic
}
getgenv().FNAF2_AUTOPILOT_CONFIG = {
    lightOnBeforeTick = 1.5,
    lightOnAfterTick = 0.5,
    reactiveBurst = 1.0,
    boxWindThreshold = 0.70,
    boxFullThreshold = 0.97,
}
local function __FNAF2InstallMonitor()
-- FNAF2 实时监控 / 威胁通知
-- 数据源：
--   合作局：ReplicatedStorage.FNAF2.CoopOut 的 "state" 消息（服务端权威 AI 状态）
--   单人局：包装 FNAF2.AI.new / AI.Update，拿到运行中的 AI 对象
-- 功能：
--   - 极简毛玻璃状态栏（居中、响应式缩放、开机淡入动画、顶部队伍头像/名字）
--   - 自动识别单人/合作；合作显示 CoopSession 队员，单人显示自己
--   - 威胁监控（通风管/办公室/大厅/音乐盒/电量等）
--   - 游戏内 Roblox 通知 toast（新威胁出现时）
--   - 写入执行器工作区 fnaf2_monitor.log（可给外部通知器 tail）
--   - 可选 HTTP webhook（Discord / ntfy / 通用 JSON），可用于给队友外部推送
--   - 单人模式自动过夜（默认开；把 AI.Time 推到 6 AM，由客户端正常流程结算）
-- 用法：执行一次即后台常驻；再执行一次会先卸载旧实例。
-- 可通过 getgenv().FNAF2_MONITOR_CONFIG 覆盖 CONFIG（见下）。

local CONFIG = {
    webhook = "",              -- 例如 Discord webhook URL 或 https://ntfy.sh/<topic>
    webhookKind = "discord",   -- "discord" | "ntfy" | "generic"
    showOverlay = true,
    brand = "辞制作",           -- 状态栏里的署名
    toast = true,
    pollInterval = 0.15,
    notifyOnClear = false,
    autoWinSolo = true,        -- 单人局：自动把本夜推进到 6 AM；默认开
    autoContinueSolo = nil,    -- 单人局：赢后自动跳过 AfterNight 提示进入下一夜；nil=跟随 autoWinSolo
    webhookMinInterval = 1.2,
    debug = false,
    blur = true,               -- 毛玻璃：在 Lighting 放 BlurEffect 模糊背景
    blurSize = 12,
    bootAnimation = true,      -- UI 创建时播放开机动画
    uiScaleMin = 0.65,
    uiScaleMax = 1.15,
    teamChatAlerts = "auto",   -- 游戏内聊天推送：auto=非host发(避免双发) / always / host / guest / false
    teamChatMinInterval = 2.0,
}

local genv = (getgenv and getgenv()) or _G
if type(genv.FNAF2_MONITOR_CONFIG) == "table" then
    for k, v in pairs(genv.FNAF2_MONITOR_CONFIG) do CONFIG[k] = v end
end

if genv.FNAF2_MONITOR and type(genv.FNAF2_MONITOR.stop) == "function" then
    pcall(genv.FNAF2_MONITOR.stop)
end

local RS = game:GetService("ReplicatedStorage")
local FNAF2 = RS:WaitForChild("FNAF2", 10)
if not FNAF2 then return "FNAF2 folder not found" end
local AI = require(FNAF2:WaitForChild("AI"))
local Config = require(FNAF2:WaitForChild("Config"))
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local StarterGui = game:GetService("StarterGui")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local NAMES = Config.Names or {}
local HALL_POS = Config.HallPositions or { Hall = true, HallFar = true, HallNear = true }
local LOG = "fnaf2_monitor.log"

local state = {
    latestAI = nil,
    aiCreatedAt = 0,
    lastUpdateAt = 0,
    coopState = nil,
    coopAt = 0,
    coopRun = nil,
    coopNight = nil,
    coopOver = false,
    coopEvents = {},
    lastSource = nil,
    lastRunKey = nil,
}
local seen = {}
local lastWon = false
local lastKillText = nil
local running = true
local conn = nil
local gui, guiLabel, guiStatus, guiResource, guiPanel, guiTeamRow, guiBrand, guiScale, guiBlur
local lastGuiText = ""
local lastTeamKey = ""
local uiAnimating = false
local lastWebhookAt = 0
local pendingWebhook = {}
local requestFn = nil
local afterNightModule = nil
local afterNightOriginalAsk = nil
local afterNightPatched = false

local function now() return os.clock() end

local function logLine(text)
    local line = string.format("[%s] %s\n", os.date("%H:%M:%S"), text)
    pcall(function()
        local ok = pcall(appendfile, LOG, line)
        if not ok then
            local old = ""
            if type(isfile) == "function" and isfile(LOG) then
                local okr, data = pcall(readfile, LOG)
                if okr and type(data) == "string" then old = data end
            end
            writefile(LOG, old .. line)
        end
    end)
    if CONFIG.debug then print("[fnaf2-monitor] " .. text) end
end

local function findRequest()
    if requestFn then return requestFn end
    local candidates = {
        function() return request end,
        function() return (getgenv and getgenv().request) or nil end,
        function() return http_request end,
        function() return syn and syn.request end,
    }
    for _, getter in ipairs(candidates) do
        local ok, fn = pcall(getter)
        if ok and type(fn) == "function" then
            requestFn = fn
            return fn
        end
    end
    return nil
end

local function sendWebhook(text)
    if CONFIG.webhook == "" then return end
    local fn = findRequest()
    if not fn then return end
    local kind = CONFIG.webhookKind or "discord"
    local body, headers
    if kind == "discord" then
        body = HttpService:JSONEncode({ content = text:sub(1, 1900), username = "FNAF2 监控" })
        headers = { ["Content-Type"] = "application/json" }
    elseif kind == "ntfy" then
        body = text
        headers = { ["Title"] = "FNAF2 警报", ["Priority"] = "high", ["Content-Type"] = "text/plain" }
    else
        body = HttpService:JSONEncode({ text = text, time = os.date("%Y-%m-%d %H:%M:%S") })
        headers = { ["Content-Type"] = "application/json" }
    end
    task.spawn(function()
        pcall(fn, {
            Url = CONFIG.webhook,
            Method = "POST",
            Headers = headers,
            Body = body,
        })
    end)
end

local function toastNotify(text)
    if not CONFIG.toast then return end
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = "FNAF2 警报",
            Text = text:sub(1, 220),
            Duration = 4,
        })
    end)
end

local function notify(level, title, text, key)
    local line = string.format("[%s] %s %s", string.upper(level or "info"), title or "", text or "")
    logLine(line)
    if level == "crit" or level == "warn" then
        toastNotify((title and (title .. ": ") or "") .. text)
        if CONFIG.webhook ~= "" then
            local t = now()
            local msg = "[FNAF2] " .. (title and (title .. ": ") or "") .. text
            if t - lastWebhookAt >= CONFIG.webhookMinInterval then
                lastWebhookAt = t
                sendWebhook(msg)
            else
                pendingWebhook[#pendingWebhook + 1] = msg
            end
        end
    end
end

-- Flush aggregated webhook messages at most once per interval
local function flushWebhook()
    if CONFIG.webhook == "" or #pendingWebhook == 0 then return end
    local t = now()
    if t - lastWebhookAt < CONFIG.webhookMinInterval then return end
    local msg = table.concat(pendingWebhook, "\n")
    pendingWebhook = {}
    lastWebhookAt = t
    sendWebhook(msg:sub(1, 1900))
end

local function nameOf(n)
    return NAMES[n] or tostring(n)
end

local function fieldWho(v)
    if type(v) == "table" then return v.Who end
    return v
end

local function computeUiScale()
    local camera = Workspace.CurrentCamera
    local vp = camera and camera.ViewportSize or Vector2.new(1280, 720)
    local base = math.min(vp.X / 1280, vp.Y / 720)
    return math.clamp(base, CONFIG.uiScaleMin or 0.65, CONFIG.uiScaleMax or 1.15)
end

local function updateUiScale()
    if not guiScale or uiAnimating then return end
    local target = computeUiScale()
    if math.abs(guiScale.Scale - target) > 0.005 then
        guiScale.Scale = target
    end
end

local function installGui()
    if not CONFIG.showOverlay then return end
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return end
    local existing = pg:FindFirstChild("FNAF2_MonitorOverlay")
    if existing then existing:Destroy() end

    -- 毛玻璃背景：ScreenGui 没有局部背景模糊 API，用 Lighting 的全局 BlurEffect 近似。
    local oldBlur = Lighting:FindFirstChild("FNAF2_MonitorBlur")
    if oldBlur then oldBlur:Destroy() end
    if CONFIG.blur then
        pcall(function()
            guiBlur = Instance.new("BlurEffect")
            guiBlur.Name = "FNAF2_MonitorBlur"
            guiBlur.Size = tonumber(CONFIG.blurSize) or 12
            guiBlur.Parent = Lighting
        end)
    end

    gui = Instance.new("ScreenGui")
    gui.Name = "FNAF2_MonitorOverlay"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 9999
    gui.Parent = pg

    local panel = Instance.new("CanvasGroup")
    guiPanel = panel
    panel.Name = "Panel"
    panel.AnchorPoint = Vector2.new(0.5, 0.5)
    panel.Position = UDim2.new(0.5, 0, 0.5, 0)
    panel.Size = UDim2.new(0, 420, 0, 258)
    panel.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
    panel.BackgroundTransparency = 0.35
    panel.BorderSizePixel = 0
    panel.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 22)
    corner.Parent = panel

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(255, 255, 255)
    stroke.Transparency = 0.82
    stroke.Thickness = 1
    stroke.Parent = panel

    -- 顶部：队伍头像 + 名字
    guiTeamRow = Instance.new("Frame")
    guiTeamRow.Name = "Team"
    guiTeamRow.BackgroundTransparency = 1
    guiTeamRow.Position = UDim2.new(0, 18, 0, 12)
    guiTeamRow.Size = UDim2.new(1, -36, 0, 60)
    guiTeamRow.Parent = panel
    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.VerticalAlignment = Enum.VerticalAlignment.Top
    layout.Padding = UDim.new(0, 18)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = guiTeamRow

    guiBrand = Instance.new("TextLabel")
    guiBrand.Name = "Brand"
    guiBrand.BackgroundTransparency = 1
    guiBrand.AnchorPoint = Vector2.new(0.5, 0)
    guiBrand.Position = UDim2.new(0.5, 0, 0, 78)
    guiBrand.Size = UDim2.new(1, -40, 0, 14)
    guiBrand.Font = Enum.Font.GothamBold
    guiBrand.TextSize = 10
    guiBrand.TextColor3 = Color3.fromRGB(255, 225, 170)
    guiBrand.TextTransparency = 0.45
    guiBrand.TextXAlignment = Enum.TextXAlignment.Center
    guiBrand.Text = CONFIG.brand or "辞制作"
    guiBrand.Parent = panel

    guiStatus = Instance.new("TextLabel")
    guiStatus.Name = "Status"
    guiStatus.BackgroundTransparency = 1
    guiStatus.Position = UDim2.new(0, 18, 0, 96)
    guiStatus.Size = UDim2.new(1, -36, 0, 22)
    guiStatus.Font = Enum.Font.GothamBold
    guiStatus.TextSize = 14
    guiStatus.TextColor3 = Color3.fromRGB(238, 240, 247)
    guiStatus.TextXAlignment = Enum.TextXAlignment.Center
    guiStatus.Text = ""
    guiStatus.Parent = panel

    guiResource = Instance.new("TextLabel")
    guiResource.Name = "Resource"
    guiResource.BackgroundTransparency = 1
    guiResource.Position = UDim2.new(0, 18, 0, 121)
    guiResource.Size = UDim2.new(1, -36, 0, 16)
    guiResource.Font = Enum.Font.Gotham
    guiResource.TextSize = 11
    guiResource.TextColor3 = Color3.fromRGB(210, 216, 230)
    guiResource.TextTransparency = 0.28
    guiResource.TextXAlignment = Enum.TextXAlignment.Center
    guiResource.Text = ""
    guiResource.Parent = panel

    guiLabel = Instance.new("TextLabel")
    guiLabel.Name = "Alerts"
    guiLabel.BackgroundTransparency = 1
    guiLabel.Position = UDim2.new(0, 22, 0, 146)
    guiLabel.Size = UDim2.new(1, -44, 1, -166)
    guiLabel.Font = Enum.Font.Gotham
    guiLabel.TextSize = 13
    guiLabel.TextColor3 = Color3.fromRGB(235, 237, 242)
    guiLabel.TextXAlignment = Enum.TextXAlignment.Left
    guiLabel.TextYAlignment = Enum.TextYAlignment.Top
    guiLabel.TextWrapped = true
    guiLabel.RichText = true
    guiLabel.Text = ""
    guiLabel.Parent = panel

    guiScale = Instance.new("UIScale")
    guiScale.Parent = panel
    guiScale.Scale = computeUiScale()

    lastGuiText = ""
    lastTeamKey = ""
    uiAnimating = false
end

local function destroyGui()
    if gui then
        pcall(function() gui:Destroy() end)
        gui = nil
    end
    if guiBlur then
        pcall(function() guiBlur:Destroy() end)
        guiBlur = nil
    end
    guiLabel, guiStatus, guiResource, guiPanel, guiTeamRow, guiBrand, guiScale = nil, nil, nil, nil, nil, nil, nil
    uiAnimating = false
end

local function playBootAnimation()
    if not CONFIG.bootAnimation then return end
    if not guiPanel or not guiScale then return end
    local panel = guiPanel
    local target = computeUiScale()
    uiAnimating = true
    guiScale.Scale = target * 0.86
    panel.Position = UDim2.new(0.5, 0, 0.5, 12)
    if panel:IsA("CanvasGroup") then
        panel.GroupTransparency = 1
        TweenService:Create(panel, TweenInfo.new(0.75, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
            { GroupTransparency = 0 }):Play()
    end
    TweenService:Create(guiScale, TweenInfo.new(0.8, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
        { Scale = target }):Play()
    TweenService:Create(panel, TweenInfo.new(0.65, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
        { Position = UDim2.new(0.5, 0, 0.5, 0) }):Play()
    task.delay(1.0, function()
        uiAnimating = false
        if guiScale then guiScale.Scale = computeUiScale() end
    end)
end

local function escapeRich(text)
    return tostring(text):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
end

local function formatClock(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    return string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function getCoopSession()
    local raw = LocalPlayer:GetAttribute("CoopSession")
    if type(raw) == "table" then return raw end
    if type(raw) == "string" and raw ~= "" then
        local ok, data = pcall(function() return HttpService:JSONDecode(raw) end)
        if ok and type(data) == "table" then return data end
    end
    return nil
end

local function getTeamInfo(source, st)
    local session = getCoopSession()
    local mode
    if source == "solo" then
        mode = "solo"
    elseif source == "coop" then
        mode = "coop"
    else
        mode = (session and type(session.Members) == "table" and #session.Members > 0) and "coop" or "solo"
    end
    local ids, seen = {}, {}
    local function add(uid)
        uid = tonumber(uid) or uid
        if uid ~= nil and not seen[uid] then
            seen[uid] = true
            ids[#ids + 1] = uid
        end
    end
    local host = nil
    if mode == "coop" then
        if session and type(session.Members) == "table" then
            for _, uid in ipairs(session.Members) do add(uid) end
        end
        host = session and (tonumber(session.Host) or session.Host) or nil
        if #ids == 0 and st and type(st.P) == "table" then
            for uid in pairs(st.P) do add(uid) end
        end
        if #ids == 0 then add(LocalPlayer.UserId) end
    else
        add(LocalPlayer.UserId)
    end
    return mode, ids, host
end

local function displayNameFor(uid)
    local p = Players:GetPlayerByUserId(uid)
    if p then
        local dn = p.DisplayName
        if dn and dn ~= "" then return dn end
        return p.Name
    end
    return "玩家 " .. tostring(uid)
end

local function updateTeam(mode, ids, host)
    if not guiTeamRow then return end
    local keyParts = { mode, tostring(host or "") }
    for _, uid in ipairs(ids) do keyParts[#keyParts + 1] = tostring(uid) end
    local key = table.concat(keyParts, "|")
    if key == lastTeamKey then return end
    lastTeamKey = key
    for _, child in ipairs(guiTeamRow:GetChildren()) do
        if child:IsA("GuiObject") then child:Destroy() end
    end
    local count = #ids
    local cardW = count > 2 and 50 or 64
    local avatarSize = count > 2 and 28 or 34
    for i, uid in ipairs(ids) do
        local card = Instance.new("Frame")
        card.Name = "Member" .. tostring(i)
        card.BackgroundTransparency = 1
        card.Size = UDim2.new(0, cardW, 0, 58)
        card.LayoutOrder = i
        card.Parent = guiTeamRow

        local avatarFrame = Instance.new("Frame")
        avatarFrame.Name = "Avatar"
        avatarFrame.AnchorPoint = Vector2.new(0.5, 0)
        avatarFrame.Position = UDim2.new(0.5, 0, 0, 0)
        avatarFrame.Size = UDim2.new(0, avatarSize, 0, avatarSize)
        avatarFrame.BackgroundColor3 = Color3.fromRGB(30, 36, 48)
        avatarFrame.BackgroundTransparency = 0.2
        avatarFrame.BorderSizePixel = 0
        avatarFrame.ClipsDescendants = true
        avatarFrame.Parent = card
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(1, 0)
        c.Parent = avatarFrame
        local s = Instance.new("UIStroke")
        s.Color = Color3.fromRGB(255, 255, 255)
        s.Transparency = 0.78
        s.Thickness = 1
        s.Parent = avatarFrame
        local img = Instance.new("ImageLabel")
        img.Name = "Image"
        img.BackgroundTransparency = 1
        img.Size = UDim2.new(1, 0, 1, 0)
        img.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", tonumber(uid) or 0)
        img.ScaleType = Enum.ScaleType.Crop
        img.Parent = avatarFrame

        local name = Instance.new("TextLabel")
        name.Name = "Name"
        name.BackgroundTransparency = 1
        name.AnchorPoint = Vector2.new(0.5, 0)
        name.Position = UDim2.new(0.5, 0, 0, avatarSize + 4)
        name.Size = UDim2.new(1, 0, 0, 14)
        name.Font = Enum.Font.Gotham
        name.TextSize = 11
        name.TextColor3 = Color3.fromRGB(238, 240, 247)
        name.TextXAlignment = Enum.TextXAlignment.Center
        name.TextTruncate = Enum.TextTruncate.AtEnd
        local nm = displayNameFor(uid)
        if host and tonumber(uid) == tonumber(host) then
            nm = "★ " .. nm
        end
        name.Text = nm
        name.Parent = card
    end
end

-- ============================================================
-- 游戏内聊天推送（合作局给队友）
-- TextChatService 的 TextChannel:SendAsync 可以从客户端发送当前玩家的聊天消息。
-- 默认 teamChatAlerts="auto"：只在非 host 的客户端发送，避免双方都跑脚本时重复。
-- 注意：这是服务器公共聊天，加入同一服务器的其他玩家也能看到；聊天被禁用时无法发送。
-- ============================================================
local teamChatPending = {}
local lastTeamChatAt = 0
local teamChatWarned = false

local function shouldPushTeamChat()
    local cfg = CONFIG.teamChatAlerts
    if cfg == nil then cfg = "auto" end
    if cfg == false or cfg == "off" or cfg == "none" then return false end
    if not (state.coopState and os.clock() - state.coopAt < 2.0) then return false end
    local session = getCoopSession()
    local host = session and tonumber(session.Host) or nil
    if cfg == "always" then return true end
    if cfg == "host" then return host ~= nil and host == LocalPlayer.UserId end
    if cfg == "guest" then return host ~= nil and host ~= LocalPlayer.UserId end
    if host == nil then return true end
    return host ~= LocalPlayer.UserId
end

local function sendGameChat(text)
    if not text or text == "" then return end
    local sent = false
    pcall(function()
        local tcs = game:GetService("TextChatService")
        if tcs then
            local okv, version = pcall(function() return tcs.ChatVersion end)
            if okv and version == Enum.ChatVersion.TextChatService then
                local channel = nil
                pcall(function()
                    local bar = tcs.ChatInputBarConfiguration
                    channel = bar and bar.TargetTextChannel or nil
                end)
                if not channel then
                    pcall(function()
                        local channels = tcs:FindFirstChild("TextChannels")
                        if channels then
                            channel = channels:FindFirstChild("RBXGeneral") or channels:GetChildren()[1]
                        end
                    end)
                end
                if channel then
                    channel:SendAsync(text)
                    sent = true
                end
            end
        end
    end)
    if not sent then
        -- 旧版聊天兼容
        local events = RS:FindFirstChild("DefaultChatSystemChatEvents")
        local say = events and events:FindFirstChild("SayMessageRequest") or RS:FindFirstChild("SayMessageRequest")
        if say and say:IsA("RemoteEvent") then
            sent = pcall(function() say:FireServer(text, "All") end)
        end
    end
    if not sent and not teamChatWarned then
        teamChatWarned = true
        logLine("TEAM CHAT: 无法自动发送游戏聊天（聊天可能被关闭或 API 不支持）")
    end
end

local function queueTeamChat(text)
    if not text or text == "" then return end
    if not shouldPushTeamChat() then return end
    teamChatPending[#teamChatPending + 1] = text
end

local function clearTeamChat()
    teamChatPending = {}
end

local function flushTeamChat()
    if #teamChatPending == 0 then return end
    if not shouldPushTeamChat() then
        teamChatPending = {}
        return
    end
    local nowClock = os.clock()
    local interval = CONFIG.teamChatMinInterval or 2.0
    if nowClock - lastTeamChatAt < interval then return end
    lastTeamChatAt = nowClock
    local msg = table.concat(teamChatPending, " | ")
    teamChatPending = {}
    msg = "[FNAF2] " .. msg
    if #msg > 190 then msg = msg:sub(1, 190) end
    task.spawn(function()
        pcall(sendGameChat, msg)
    end)
end

local function installHooks()
    local hk = "__FNAF2_MONITOR_HOOKS"
    if genv[hk] then return end
    local hooks = { origNew = AI.new, origUpdate = AI.Update }
    local origNew, origUpdate = AI.new, AI.Update
    AI.new = function(...)
        local obj = origNew(...)
        state.latestAI = obj
        state.aiCreatedAt = now()
        return obj
    end
    hooks.newFn = AI.new
    AI.Update = function(self, dt, ctx)
        state.latestAI = self
        state.lastUpdateAt = now()
        return origUpdate(self, dt, ctx)
    end
    hooks.updateFn = AI.Update
    genv[hk] = hooks
end

local function removeHooks()
    local hk = "__FNAF2_MONITOR_HOOKS"
    local hooks = genv[hk]
    if not hooks then return end
    if AI.new == hooks.newFn then AI.new = hooks.origNew end
    if AI.Update == hooks.updateFn then AI.Update = hooks.origUpdate end
    genv[hk] = nil
end

installHooks()

-- 合作局：直接监听服务端下发的权威状态
local coopOut = FNAF2:FindFirstChild("CoopOut")
if coopOut and coopOut:IsA("RemoteEvent") then
    conn = coopOut.OnClientEvent:Connect(function(kind, data, events)
        if kind == "state" and type(data) == "table" then
            state.coopState = data
            state.coopAt = now()
            state.coopRun = data.Run
            if type(events) == "table" then
                for _, ev in ipairs(events) do
                    if type(ev) == "table" then
                        state.coopEvents[#state.coopEvents + 1] = ev
                        if #state.coopEvents > 200 then table.remove(state.coopEvents, 1) end
                    end
                end
            end
        elseif kind == "begin" and type(data) == "table" then
            state.coopRun = data.Run
            state.coopNight = data.Night or data.NightNo
            state.coopOver = false
            state.coopNightCustom = data.Custom
            state.coopAt = now()
            logLine("合作局开始: Run=" .. tostring(data.Run) .. " Night=" .. tostring(state.coopNight))
        elseif kind == "over" then
            state.coopOver = true
        end
    end)
end

installGui()

local function analyze(st)
    local alerts = {}
    local active = {}
    local function add(key, level, text)
        active[key] = true
        alerts[#alerts + 1] = { key = key, level = level, text = text }
    end

    local A = st.A or {}
    for n, ent in pairs(A) do
        local pos = type(ent) == "table" and ent.Pos or ent
        if pos == "VentL" then
            add("ventL:" .. n, "crit", nameOf(n) .. " 在左通风管 — 戴面具")
        elseif pos == "VentR" then
            add("ventR:" .. n, "crit", nameOf(n) .. " 在右通风管 — 戴面具")
        elseif pos == "HallNear" then
            add("near:" .. n, "crit", nameOf(n) .. " 在办公室正门口 (HallNear)")
        elseif HALL_POS[pos] then
            add("hall:" .. n .. ":" .. tostring(pos), "warn", nameOf(n) .. " 在大厅 (" .. tostring(pos) .. ")")
        end
    end

    local officeWho = fieldWho(st.Office)
    local blackoutWho = fieldWho(st.Blackout)
    if officeWho then
        add("office:" .. tostring(officeWho), "crit", nameOf(officeWho) .. " 进了办公室 — 戴面具")
    end
    if blackoutWho and tostring(blackoutWho) ~= tostring(officeWho) then
        add("blackout:" .. tostring(blackoutWho), "crit", nameOf(blackoutWho) .. " 在办公室 — 快戴面具")
    end
    if st.BBIn then add("bbIn", "warn", "Balloon Boy 在办公室 — 灯被禁用，戴面具送走") end
    if st.MangleIn then add("mangleIn", "warn", "Mangle 在办公室") end
    if st.MangleArmed then add("mangleArmed", "crit", "Mangle 已就位 — 千万别放下摄像头") end
    if st.CamDoom then
        local who = fieldWho(st.CamDoom)
        add("camdoom:" .. tostring(who), "crit", "摄像头锁定: " .. nameOf(who))
    end
    if st.GoldenIn then add("goldenIn", "crit", "Golden Freddy 在办公室 — 戴面具") end
    if st.GoldenHall then add("goldenHall", "crit", "Golden Freddy 在大厅 — 别开大厅灯") end

    if st.Foxy then
        if st.Foxy.State == "Hall" then
            if st.Foxy.GotYou then
                add("foxyGotYou", "crit", "Foxy 已锁定 — 不要开大厅灯")
            else
                add("foxyHall", "crit", "Foxy 在大厅 — 开大厅灯照退")
            end
        end
    end

    local puppet = st.Puppet
    if puppet then
        if puppet.Phase ~= "Box" then
            add("puppetOut", "crit", "音乐盒空了 / 傀儡出盒 — 立刻去 CAM 11 上发条")
        elseif puppet.InOffice then
            add("puppetInOffice", "crit", "The Puppet 在办公室")
        end
    end
    if st.BoxLow then add("boxLow", "warn", "音乐盒快空了 — CAM 11 上发条") end
    if st.Queue and #st.Queue > 0 then
        add("queue", "warn", "门口排队: " .. table.concat(st.Queue, ", "))
    end

    local danger = 0
    if st.Office or (st.Foxy and st.Foxy.State == "Hall") or st.GoldenHall or st.GoldenIn
        or st.CamDoom or st.MangleArmed or (puppet and puppet.InOffice) then
        danger = 10
    elseif puppet and puppet.Phase ~= "Box" then
        danger = st.PuppetOut and 10 or 9
    else
        danger = (#(st.Queue or {}) > 0 or st.BoxLow) and 8 or 0
        for _, ent in pairs(A) do
            local pos = type(ent) == "table" and ent.Pos or ent
            if pos == "VentL" or pos == "VentR" or pos == "HallNear" then
                danger = math.max(danger, 8)
            elseif HALL_POS[pos] then
                danger = math.max(danger, 7)
            elseif pos == "Cam05" or pos == "Cam06" then
                danger = math.max(danger, 6)
            elseif pos == "Cam01" or pos == "Cam02" or pos == "Cam07" then
                danger = math.max(danger, 4)
            end
        end
    end

    local hour = st.Hour or 0
    local timeLeft = math.max(0, (Config.HourLength * Config.HoursPerNight) - (st.Time or 0))
    local boxMax = (Config.Puppet and Config.Puppet.Box) or 2000
    local boxPct = math.clamp((st.Box or 0) / boxMax * 100, 0, 100)
    local battPct = 100
    if st.Battery ~= nil and st.BatteryMax and st.BatteryMax > 0 then
        battPct = math.clamp(st.Battery / st.BatteryMax * 100, 0, 100)
    end
    if battPct < 20 then add("batteryLow", "warn", string.format("电量低 (%.0f%%)", battPct)) end
    return alerts, active, danger, hour, timeLeft, boxPct, battPct
end

local function freshState()
    local t = now()
    if state.coopState and t - state.coopAt < 1.5 then
        return state.coopState, "coop", state.coopRun
    end
    if state.latestAI and t - state.lastUpdateAt < 1.0 then
        return state.latestAI, "solo", state.latestAI
    end
    return nil, nil, nil
end

local function refreshOverlay(source, st, alerts, danger, hour, timeLeft, boxPct, battPct)
    if not CONFIG.showOverlay or not guiLabel then return end
    updateUiScale()
    local mode, ids, host = getTeamInfo(source, st)
    updateTeam(mode, ids, host)

    local modeLabel = mode == "coop" and "合作模式" or "单人模式"
    local statusText, resourceText, alertBody
    if st then
        local night
        if source == "coop" then
            night = state.coopNight or LocalPlayer:GetAttribute("FNAF2Night")
        else
            night = st.Night
        end
        statusText = modeLabel
        if night ~= nil then
            statusText = statusText .. " · 第 " .. tostring(night) .. " 夜"
        end
        statusText = statusText .. " · 剩余 " .. formatClock(timeLeft)
        resourceText = string.format("音乐盒 %d%%   电量 %d%%",
            math.floor((boxPct or 0) + 0.5), math.floor((battPct or 0) + 0.5))

        local ordered = {}
        for _, a in ipairs(alerts) do ordered[#ordered + 1] = a end
        table.sort(ordered, function(a, b)
            if a.level == b.level then return a.key < b.key end
            return a.level == "crit"
        end)
        if #ordered == 0 then
            alertBody = '<font color="#a0a6b8">局势平稳</font>'
        else
            local rows = {}
            for i = 1, math.min(#ordered, 4) do
                local a = ordered[i]
                local color = (a.level == "crit") and "#ff9a9a" or "#ffd08a"
                rows[#rows + 1] = '<font color="' .. color .. '">●</font>  ' .. escapeRich(a.text)
            end
            if #ordered > 4 then
                rows[#rows + 1] = '<font color="#8c93a6">… 还有 ' .. (#ordered - 4) .. ' 条</font>'
            end
            alertBody = table.concat(rows, "\n")
        end
    else
        statusText = modeLabel .. " · 等待对局"
        resourceText = ""
        alertBody = '<font color="#7f8699">正在等待 FNAF 2 开始…</font>'
    end

    local sig = statusText .. "|" .. resourceText .. "|" .. alertBody .. "|" .. mode .. "|" .. tostring(danger)
    if sig ~= lastGuiText then
        lastGuiText = sig
        guiStatus.Text = statusText
        guiResource.Text = resourceText
        guiLabel.Text = alertBody
        guiStatus.TextColor3 = (danger and danger >= 8) and Color3.fromRGB(255, 160, 160)
            or Color3.fromRGB(238, 240, 247)
    end
end

local function ensureAfterNightAuto()
    if afterNightPatched then return end
    local collection = RS:FindFirstChild("Collection")
    local mod = collection and collection:FindFirstChild("AfterNight")
    if not mod or not mod:IsA("ModuleScript") then return end
    local ok, module = pcall(require, mod)
    if not ok or type(module) ~= "table" or type(module.Ask) ~= "function" then return end
    afterNightModule = module
    afterNightOriginalAsk = module.Ask
    module.Ask = function()
        return "continue"
    end
    afterNightPatched = true
    logLine("AUTO-CONTINUE: AfterNight.Ask 已改为自动 continue（单人多夜）")
end

local function restoreAfterNightAuto()
    if not afterNightPatched then return end
    if afterNightModule and afterNightModule.Ask ~= afterNightOriginalAsk then
        afterNightModule.Ask = afterNightOriginalAsk
    end
    afterNightPatched = false
    afterNightModule, afterNightOriginalAsk = nil, nil
end

local function poll()
    local st, source, runKey = freshState()
    if not st then
        refreshOverlay(nil, nil, {}, 0, 0, 0, 0, 0)
        flushTeamChat()
        local wantAutoContinue = CONFIG.autoWinSolo and (CONFIG.autoContinueSolo ~= false)
        if not wantAutoContinue then restoreAfterNightAuto() end
        return
    end

    local currentRun = tostring(runKey or "?")
    if currentRun ~= state.lastRunKey then
        state.lastRunKey = currentRun
        seen = {}
        lastWon = false
        lastKillText = nil
        logLine("开始/切换对局: " .. currentRun .. " (" .. tostring(source) .. ")")
    end

    local alerts, active, danger, hour, timeLeft, boxPct, battPct = analyze(st)
    refreshOverlay(source, st, alerts, danger, hour, timeLeft, boxPct, battPct)

    -- 新威胁通知
    local newOnes = {}
    for _, a in ipairs(alerts) do
        if not seen[a.key] then
            seen[a.key] = true
            newOnes[#newOnes + 1] = a
        end
    end
    for key in pairs(seen) do
        if not active[key] then
            seen[key] = nil
            if CONFIG.notifyOnClear then
                logLine("解除: " .. key)
            end
        end
    end
    if #newOnes > 0 then
        local crit, warn = {}, {}
        for _, a in ipairs(newOnes) do
            if a.level == "crit" then crit[#crit + 1] = a.text
            else warn[#warn + 1] = a.text end
        end
        local parts = {}
        for _, s in ipairs(crit) do parts[#parts + 1] = "⚠ " .. s end
        for _, s in ipairs(warn) do parts[#parts + 1] = "· " .. s end
        local text = table.concat(parts, "  |  ")
        notify(#crit > 0 and "crit" or "warn", "新威胁", text)
        if #crit > 0 then
            queueTeamChat("⚠ " .. table.concat(crit, " | "))
        end
    end

    -- 合作局事件（kill / sixAM）
    if source == "coop" then
        while #state.coopEvents > 0 do
            local ev = table.remove(state.coopEvents, 1)
            if ev.Type == "kill" and ev.Who then
                local text = nameOf(ev.Who) .. " 抓到了你 (" .. tostring(ev.Kind or "jumpscare") .. ")"
                if lastKillText ~= text then
                    lastKillText = text
                    logLine("KILL: " .. text)
                    toastNotify("被抓: " .. text)
                    queueTeamChat("被抓: " .. text)
                    if CONFIG.webhook ~= "" then
                        sendWebhook("[FNAF2] 被抓: " .. text)
                    end
                end
            elseif ev.Type == "sixAM" then
                if not lastWon then
                    lastWon = true
                    logLine("WIN: 6 AM，本夜通过")
                    toastNotify("🎉 6 AM — 本夜通过")
                    queueTeamChat("6 AM — 本夜通过")
                    if CONFIG.webhook ~= "" then sendWebhook("[FNAF2] 6 AM — 本夜通过") end
                end
            end
        end
    end

    -- 单人局 kill / won 状态
    if source == "solo" then
        if st.Kill and not lastKillText then
            local kill = st.Kill
            local text = tostring(type(kill) == "table" and (kill.Who or "?") or kill)
            lastKillText = text
            logLine("KILL: " .. text)
            toastNotify("被抓: " .. text)
            if CONFIG.webhook ~= "" then sendWebhook("[FNAF2] 被抓: " .. text) end
        end
        if st.Won and not lastWon then
            lastWon = true
            logLine("WIN: 6 AM，本夜通过")
            toastNotify("🎉 6 AM — 本夜通过")
            if CONFIG.webhook ~= "" then sendWebhook("[FNAF2] 6 AM — 本夜通过") end
        end
        -- 单人自动过夜：把本地 AI 的 Time 推到 6 AM，让客户端走正常胜利结算
        if CONFIG.autoWinSolo and not st.Won and not st.Kill
            and rawget(st, "Update") == nil -- 有自己 Update 的是合作局镜像，不能强推
            and now() - state.lastUpdateAt < 0.6
            and not st.__fnaf2MonitorForced then
            st.__fnaf2MonitorForced = true
            local target = Config.HourLength * Config.HoursPerNight
            if (st.Time or 0) < target then
                st.Time = target
                logLine(string.format("AUTO-WIN: 单人局把 Time 推到 %.1fs (6 AM)", target))
            end
        end
    end

    -- 单人自动过夜的配套：赢后自动 continue，进入下一夜
    local wantAutoContinue = CONFIG.autoWinSolo and (CONFIG.autoContinueSolo ~= false)
    if wantAutoContinue then
        ensureAfterNightAuto()
    else
        restoreAfterNightAuto()
    end

    flushWebhook()
    flushTeamChat()
end

local api = {}
function api.stop()
    running = false
    if conn then pcall(function() conn:Disconnect() end); conn = nil end
    clearTeamChat()
    restoreAfterNightAuto()
    removeHooks()
    destroyGui()
    if genv.FNAF2_MONITOR == api then genv.FNAF2_MONITOR = nil end
end
function api.poll() poll() end
api.state = state
api.config = CONFIG
api.setAutoWinSolo = function(v) CONFIG.autoWinSolo = v and true or false end
api.setAutoContinueSolo = function(v) CONFIG.autoContinueSolo = v and true or false end
api.forceWebhook = function(text) sendWebhook(text) end
genv.FNAF2_MONITOR = api

task.spawn(function()
    while running do
        local ok, err = xpcall(poll, debug.traceback)
        if not ok then
            logLine("poll error: " .. tostring(err))
            task.wait(1)
        else
            task.wait(CONFIG.pollInterval)
        end
    end
end)

-- 立即同步一次，返回当前检测结果
pcall(poll)
playBootAnimation()
local st, source = freshState()
local alerts = {}
if st then
    local _, active = analyze(st)
    for k in pairs(active) do alerts[#alerts + 1] = k end
    table.sort(alerts)
end
return "FNAF2 monitor installed; source=" .. tostring(source) .. "; active=" .. (#alerts > 0 and table.concat(alerts, ",") or "none")

end

local function __FNAF2InstallAutopilot()
-- FNAF2 合作局自动过夜（ctx 自动接管）
-- 当前版本：
--   * 真正危险（Office/Blackout/GoldenIn/Vent）才强制面具；预判面具（Queue/Ready/前一步）
--     在 Foxy/Mangle 需要大厅灯时让位，空闲时自动脱面具。
--   * Foxy/Mangle 大厅灯改为「脉冲」：每个 5 秒 AI tick 前 1.5 秒 + 后 0.5 秒亮灯，
--     覆盖 foxyTick / moveWalker 的检查点；其余时间关灯省电，并利用空档给音乐盒上发条。
--   * 状态变化直接 M.Send("ctx", ...) 立即发送（CoopOut 监听 + 每帧 Heartbeat 快路径），
--     不等客户端 CoopMirror 的 50ms 节流。
--   * 音乐盒：正常 <60% 上发条；大厅灯空档 <75% 就上发条；<35%/BoxLow/出盒优先上发条。
-- 依赖 CoopOut 的权威状态做决策。
-- 停止：getgenv().FNAF2_AUTOPILOT.stop() 或 .enabled = false

local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local genv = (getgenv and getgenv()) or _G
local FNAF2 = RS:WaitForChild("FNAF2", 10)
if not FNAF2 then return "FNAF2 folder not found" end
local Config = require(FNAF2:WaitForChild("Config"))
local M = require(FNAF2:WaitForChild("CoopMirror"))

if genv.FNAF2_AUTOPILOT and type(genv.FNAF2_AUTOPILOT.stop) == "function" then
    pcall(genv.FNAF2_AUTOPILOT.stop)
end

-- 可调参数：大厅灯脉冲窗口、音乐盒阈值。可通过 getgenv().FNAF2_AUTOPILOT_CONFIG 覆盖。
local TUNE = {
    lightOnBeforeTick = 1.5,   -- 每个 Tick(5s) 前多少秒开始亮灯
    lightOnAfterTick = 0.5,    -- Tick 后继续亮多少秒
    reactiveBurst = 1.0,       -- Foxy/Mangle 刚出现时先立刻亮多少秒（之后按 Tick 脉冲）
    boxWindThreshold = 0.70,   -- 平时音乐盒低于 70% 就开始上发条
    boxFullThreshold = 0.97,   -- 一旦开始上发条，会充到 97% 才停（防止在阈值附近抖动）
}
if type(genv.FNAF2_AUTOPILOT_CONFIG) == "table" then
    for k, v in pairs(genv.FNAF2_AUTOPILOT_CONFIG) do
        if TUNE[k] ~= nil then TUNE[k] = v end
    end
end

local LOG = "fnaf2_monitor.log"
local function logLine(text)
    local line = string.format("[%s] [AUTOPILOT] %s\n", os.date("%H:%M:%S"), text)
    pcall(function() appendfile(LOG, line) end)
end

local function upvalues(fn)
    local list = {}
    local ok, info = pcall(debug.getinfo, fn, "u")
    if not ok or not info then return list end
    for i = 1, info.nups do list[i] = debug.getupvalue(fn, i) end
    return list
end

-- 从 CoopClient 包装函数的 upvalue 里找到 FNAF2 自己的内部 t 表（含 Ctx/AI/Apply/Local）
local function findInternal()
    for _, name in ipairs({ "Mirror", "Bind", "Send", "AfterDeath", "ClaimBoost" }) do
        local fn = M[name]
        if type(fn) == "function" then
            for _, v in ipairs(upvalues(fn)) do
                if type(v) == "table" and type(v.Ctx) == "function" and type(v.AI) == "table" and v.Folder then
                    return v
                end
            end
        end
    end
    return nil
end
local internal = findInternal()
if not internal then return "CoopMirror internal table not found" end

if not genv.__FNAF2_AUTOPILOT_ORIG_CTX then
    genv.__FNAF2_AUTOPILOT_ORIG_CTX = internal.Ctx
end
local origCtx = genv.__FNAF2_AUTOPILOT_ORIG_CTX

local state = {
    coop = nil, coopAt = 0, enabled = true, decisions = 0, actionCounts = {},
    urgentSends = 0, lastWhy = nil, lastRaw = nil, boxLatch = false,
    hallNeedActive = false, reactiveHallUntil = 0,
    foxyLightWas = false, mangleHallWas = false,
}
local api = {}
local decide
local maskHallEnabled = false
local idleUnmaskEnabled = true
local lastPushSig = nil
local heartbeatConn = nil

local function sendCtxNow(want)
    if not want then return end
    pcall(function()
        M.Send("ctx", want.View, want.Cam, want.Mask, want.Light, want.Winding)
    end)
end

local function actionSig(want, why)
    if not want then return nil end
    return tostring(why) .. "|" .. tostring(want.View) .. "|" .. tostring(want.Cam) .. "|"
        .. tostring(want.Mask) .. "|" .. tostring(want.Light) .. "|" .. tostring(want.Winding)
end

local function sendRelease(st)
    local raw = state.lastRaw
    local view = raw and raw.View or "Office"
    local cam = raw and raw.Cam or nil
    local light = raw and raw.Light or nil
    local winding = raw and raw.Winding or false
    sendCtxNow({ View = view, Cam = cam, Mask = false, Light = light, Winding = winding })
    lastPushSig = nil
    state.urgentSends += 1
    logLine("释放 ctx（自动脱面具/关灯） (Hour=" .. tostring(st and st.Hour) .. ")")
end

local function pushAction(want, why, st)
    if not api.enabled then return end
    if not want then
        if lastPushSig ~= nil then sendRelease(st) end
        return
    end
    local sig = actionSig(want, why)
    if sig == lastPushSig then return end
    lastPushSig = sig
    state.urgentSends += 1
    sendCtxNow(want)
    logLine("到达即发 ctx: " .. tostring(why) .. " (Hour=" .. tostring(st and st.Hour) .. ")")
end

local function nameOf(n) return (Config.Names and Config.Names[n]) or tostring(n) end

-- 该玩偶当前所在位置是否「下一步就进危险区」（通风管 / Ready / Office）
local function leadsToDanger(name, pos)
    local path = Config.Paths and Config.Paths[name]
    local nxt = path and path.Next and path.Next[pos]
    if type(nxt) ~= "table" then return false end
    for _, p in ipairs(nxt) do
        if p == "VentL" or p == "VentR" or p == "Ready" or p == "Office" then
            return true
        end
    end
    return false
end

-- cfg 示例：
--   { View="Office", Cam=nil, Mask=false, Light=nil, Winding=false }
local function wantCtx(view, cam, mask, light, winding)
    return { View = view, Cam = cam, Mask = mask, Light = light, Winding = winding }
end

-- CoopOut 监听：只负责更新权威状态；动作变化通过下面的 Heartbeat/立即 push 发送。
local conn = FNAF2.CoopOut.OnClientEvent:Connect(function(kind, data)
    if kind == "state" and type(data) == "table" then
        state.coop = data
        state.coopAt = os.clock()
        if api.enabled and decide then
            local ok, want, why = pcall(decide, data)
            if ok then pushAction(want, why, data) end
        end
    end
end)

decide = function(st)
    if not st then return nil end
    local A = st.A or {}
    local vent = {}
    local toyBonnieVentR = false
    -- 预判面具：Queue/Ready/前一步位置。它只用来在「没有大厅灯需求」时提前戴，
    -- 不再是最高优先级（避免一直戴着面具、开不了灯）。
    local preMask = #(st.Queue or {}) > 0
    for n, ent in pairs(A) do
        local pos = type(ent) == "table" and ent.Pos or ent
        if pos == "VentL" or pos == "VentR" then
            vent[#vent + 1] = nameOf(n) .. "@" .. pos
            if n == "ToyBonnie" and pos == "VentR" then toyBonnieVentR = true end
        end
        if pos == "Ready"
            or (pos ~= "Hall" and pos ~= "HallFar" and leadsToDanger(n, pos)) then
            preMask = true
        end
    end
    local office = type(st.Office) == "table" and st.Office.Who or st.Office
    local blackout = type(st.Blackout) == "table" and st.Blackout.Who or st.Blackout

    -- 大厅灯需求：Foxy 在大厅（未 GotYou）或 Mangle 在 HallPositions。
    -- Mangle 的 Paths.Mangle 标了 Watched=true / HallLightHolds=true：
    -- moveWalker 的 v34 判定需要 Light=="Hall" 才会把他扣在 Hall；移动检查发生在每个 Tick(5s)。
    local hallPos = Config.HallPositions or { Hall = true, HallFar = true, HallNear = true }
    local mangleEnt = A.Mangle
    local manglePos = mangleEnt and (type(mangleEnt) == "table" and mangleEnt.Pos or mangleEnt) or nil
    local mangleHall = manglePos ~= nil and hallPos[manglePos] == true
    local foxyHall = st.Foxy and st.Foxy.State == "Hall"
    local foxyGotYou = foxyHall and st.Foxy.GotYou == true
    local foxyNeedsLight = foxyHall and not foxyGotYou
    local hallWho = ""
    if foxyNeedsLight and mangleHall then
        hallWho = "foxy+mangle"
    elseif foxyNeedsLight then
        hallWho = "foxy"
    elseif mangleHall then
        hallWho = "mangle"
    end
    local needHallLight = (not foxyGotYou) and hallWho ~= ""
    if not needHallLight then
        state.hallNeedActive = false
        state.reactiveHallUntil = nil
    end
    -- Foxy 或 Mangle “刚出现”时，各自都触发一次即时亮灯；
    -- 即使另一个已经在场（例如 Mangle 已在 Hall，Foxy 又进来），也能马上响应。
    if needHallLight then
        if foxyNeedsLight and not state.foxyLightWas then
            state.reactiveHallUntil = os.clock() + TUNE.reactiveBurst
        end
        if mangleHall and not state.mangleHallWas then
            state.reactiveHallUntil = os.clock() + TUNE.reactiveBurst
        end
    end
    state.foxyLightWas = foxyNeedsLight
    state.mangleHallWas = mangleHall

    -- 音乐盒状态 + 充到高位的迟滞（避免只在阈值附近来回）
    local puppet = st.Puppet or {}
    local boxMax = (Config.Puppet and Config.Puppet.Box) or 2000
    local boxValue = tonumber(st.Box) or boxMax
    local boxFrac = boxValue / boxMax
    local puppetOut = puppet.Phase ~= nil and puppet.Phase ~= "Box"
    if boxFrac >= TUNE.boxFullThreshold then
        state.boxLatch = false
    elseif boxFrac < TUNE.boxWindThreshold or st.BoxLow == true or puppetOut then
        state.boxLatch = true
    end
    local boxNeed = state.boxLatch == true and boxFrac < TUNE.boxFullThreshold
    local boxGapNeed = boxFrac < TUNE.boxFullThreshold or st.BoxLow == true or puppetOut

    -- 估算当前 AI 时间，用于把 5 秒一次的 Tick 对齐到亮灯窗口。
    -- 服务器 tick 发生在 Time = 5,10,15,...；我们在 tick 前 1.5s 到后 0.5s 开灯，
    -- 保证 foxyTick / moveWalker 检查时灯是亮的，其余时间关灯省电。
    local tick = Config.Tick or 5
    local aiTime = tonumber(st.Time) or 0
    if state.coopAt and state.coopAt > 0 then
        aiTime = aiTime + math.max(0, os.clock() - state.coopAt)
    end
    local phase = aiTime % tick
    local lightOnNow = phase >= (tick - TUNE.lightOnBeforeTick) or phase < TUNE.lightOnAfterTick

    -- 1) 真正必须戴面具（优先于灯和音乐盒；不戴会直接死人）
    local urgentMask = office or blackout or st.GoldenIn or #vent > 0
    if urgentMask then
        local want = wantCtx("Office", nil, true, nil, false)
        -- 实验开关（线上已证实服务器不认同一 ctx 的 mask+light，默认关）
        if maskHallEnabled and needHallLight then
            want.Light = "Hall"
        end
        if needHallLight then
            -- 被面具抢占后，等面具结束重新进入大厅灯时再触发一次即时亮灯
            state.hallNeedActive = false
            state.reactiveHallUntil = nil
        end
        return want, "mask"
    end

    -- 2) Mangle 已就位：必须保持摄像头；顺便在 Cams 上把音乐盒补满。
    if st.MangleArmed then
        if needHallLight then
            state.hallNeedActive = false
            state.reactiveHallUntil = nil
        end
        local winding = boxFrac < TUNE.boxFullThreshold and not toyBonnieVentR
        return wantCtx("Cams", 11, false, nil, winding),
            (winding and "cams(mangle)+wind" or "cams(mangle)")
    end

    -- 3) Foxy / Mangle 大厅灯：刚出现时立刻亮 TUNE.reactiveBurst 秒；之后按 Tick 脉冲。
    if needHallLight then
        if not state.hallNeedActive then
            state.hallNeedActive = true
            state.reactiveHallUntil = os.clock() + TUNE.reactiveBurst
        end
        local reactiveOn = state.reactiveHallUntil and os.clock() < state.reactiveHallUntil
        if lightOnNow or reactiveOn then
            return wantCtx("Office", nil, false, "Hall", false), "hallLight(" .. hallWho .. ")"
        end
        if boxGapNeed and not toyBonnieVentR then
            return wantCtx("Cams", 11, false, nil, true), "lightGap:wind(" .. hallWho .. ")"
        end
        return wantCtx("Office", nil, false, nil, false), "lightOff(" .. hallWho .. ")"
    end

    -- 4) 音乐盒低电量迟滞：一旦进入上发条状态就补到 97% 再停；优先于预判面具
    if boxNeed and not toyBonnieVentR then
        return wantCtx("Cams", 11, false, nil, true), "wind"
    end

    -- 5) 预判面具：只在没有大厅灯需求时生效
    if preMask then
        return wantCtx("Office", nil, true, nil, false), "mask(pre)"
    end

    -- 6) 否则交回玩家（Ctx 包装会强制 Mask=false；这里不主动推送）
    return nil
end

local function report(msg)
    state.decisions += 1
    logLine(msg)
end

internal.Ctx = function(ctx)
    -- 先拿玩家真实输入并保存，供“释放 ctx”和空闲脱面具使用
    local rawView, rawCam, rawMask, rawLight, rawWinding = origCtx(ctx)
    state.lastRaw = {
        View = rawView, Cam = rawCam, Mask = rawMask, Light = rawLight, Winding = rawWinding,
    }
    if not api.enabled then
        return rawView, rawCam, rawMask, rawLight, rawWinding
    end

    local st = state.coop
    if st and os.clock() - state.coopAt < 1.5 then
        local ok, want, why = pcall(decide, st)
        if ok and want then
            state.actionCounts[why] = (state.actionCounts[why] or 0) + 1
            if state.lastWhy ~= why then
                state.lastWhy = why
                report("接管: " .. why .. " (Hour=" .. tostring(st.Hour) .. ")")
            end
            return want.View, want.Cam, want.Mask, want.Light, want.Winding
        end
    end

    if state.lastWhy ~= nil then
        state.lastWhy = nil
        report("交回玩家操作 / 空闲脱面具")
    end
    if idleUnmaskEnabled and rawMask == true then
        rawMask = false
    end
    return rawView, rawCam, rawMask, rawLight, rawWinding
end

local function stop()
    api.enabled = false
    state.enabled = false
    lastPushSig = nil
    if internal.Ctx ~= nil and genv.__FNAF2_AUTOPILOT_ORIG_CTX then
        internal.Ctx = genv.__FNAF2_AUTOPILOT_ORIG_CTX
        genv.__FNAF2_AUTOPILOT_ORIG_CTX = nil
    end
    if conn then pcall(function() conn:Disconnect() end); conn = nil end
    if heartbeatConn then pcall(function() heartbeatConn:Disconnect() end); heartbeatConn = nil end
    if genv.FNAF2_AUTOPILOT == api then genv.FNAF2_AUTOPILOT = nil end
    logLine("已卸载")
end

api.stop = stop
api.state = state
api.decide = decide
api.tune = TUNE
api.setMaskHall = function(v) maskHallEnabled = v and true or false end
api.setIdleUnmask = function(v) idleUnmaskEnabled = v and true or false end
api.enabled = true
genv.FNAF2_AUTOPILOT = api

-- 每帧快路径：动作（包括脉冲窗口切换）一变化就立即发 ctx，
-- 不必等客户端 CoopMirror 的 50ms 节流，也不用等下一次 state 消息。
heartbeatConn = RunService.Heartbeat:Connect(function()
    if not api.enabled then return end
    local st = state.coop
    if not st or (os.clock() - state.coopAt) >= 1.5 then return end
    local ok, want, why = pcall(decide, st)
    if not ok then return end
    pushAction(want, why, st)
end)

-- 是否启用：默认启用；可通过 getgenv().FNAF2_AUTOPILOT.enabled = false 暂停
state.enabled = true
logLine("已安装（合作局 ctx 自动接管；大厅灯脉冲省电；默认启用）")

-- 返回当前初始状态，方便立即验证
local st = state.coop
local _, why = decide(st)
return "FNAF2 autopilot installed; enabled=true; currentDecision=" .. tostring(why or "none")

end

local __fnaf2_ok_monitor, __fnaf2_res_monitor = pcall(__FNAF2InstallMonitor)
local __fnaf2_ok_autopilot, __fnaf2_res_autopilot = pcall(__FNAF2InstallAutopilot)
if not __fnaf2_ok_monitor then warn("[FNAF2] monitor install error: " .. tostring(__fnaf2_res_monitor)) end
if not __fnaf2_ok_autopilot then warn("[FNAF2] autopilot install error: " .. tostring(__fnaf2_res_autopilot)) end
return "FNAF2 one-click installed; monitor=" .. tostring(__fnaf2_ok_monitor) .. "; autopilot=" .. tostring(__fnaf2_ok_autopilot)