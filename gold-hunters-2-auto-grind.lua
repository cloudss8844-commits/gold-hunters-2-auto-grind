-- ============================================================================
--  Gold Hunters 2.0 — Auto Grind Emas (Delta Executor)
--  Game   : Gold Hunters 2.0 (PlaceId 107175140535005)
--  Cara   : Paste script ini di Delta, tekan Execute setelah masuk lobby.
--  Alur   : Lobby -> Portal partner game -> Scan -> Gali ore (maks 10) ->
--           balik Lobby -> Smelter -> ulang.
--  CATATAN: Script ini TIDAK dites di dalam game (Clay tidak bisa join
--  Roblox). Nama objek di dalam game TIDAK dipublikasikan, jadi script ini
--  pakai auto-discovery (cari objek berdasarkan nama). Kalau ada langkah
--  yang gagal, tekan tombol SCAN di UI, kirim isi log ke Clay, nanti
--  diperbaiki nama objeknya.
-- ============================================================================

-- ============================ KONFIG ========================================
getgenv().GH2 = getgenv().GH2 or {}
local CFG = getgenv().GH2
CFG.LobbyPlaceId   = 107175140535005 -- PlaceId lobby Gold Hunters 2.0
CFG.Enabled        = CFG.Enabled ~= false and true or false -- jalan saat Start
CFG.MaxOrePerTrip  = 10   -- maks ore per kunjungan partner game (aturan game)
CFG.WalkSpeed      = 40   -- studs/detik saat tween jalan
CFG.DigWait        = 1.2  -- jeda tiap gali (detik)
CFG.ScanWait       = 3    -- jeda setelah Scan sebelum cari site
CFG.SmeltWait      = 6    -- jeda tunggu smelter proses
CFG.TeleportWait   = 8    -- jeda tunggu loading setelah teleport
CFG.Debug          = true -- print log ke console Delta

local Players           = game:GetService("Players")
local TweenService      = game:GetService("TweenService")
local TeleportService   = game:GetService("TeleportService")
local VirtualUser       = game:GetService("VirtualUser")
local RunService        = game:GetService("RunService")
local LP                = Players.LocalPlayer

local function log(...)
    if CFG.Debug then
        print("[GH2]", ...)
    end
end

-- ============================ ANTI-AFK ======================================
LP.Idled:Connect(function()
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end)

-- Supaya script tetap jalan habis teleport lobby <-> partner game
pcall(function()
    if queue_on_teleport and CFG.Enabled then
        local src = "-- auto re-run after teleport\n" .. [[
            getgenv().GH2 = getgenv().GH2 or {}
            getgenv().GH2.Enabled = true
        ]]
        -- Delta: queue ulang script yang sama (file sudah di-load ulang manual
        -- oleh user jika perlu). Baris ini aman walau executor tidak support.
        queue_on_teleport(src)
    end
end)

-- ============================ HELPERS =======================================
local function myChar()
    return LP.Character
end

local function myRoot()
    local c = myChar()
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function myHumanoid()
    local c = myChar()
    return c and c:FindFirstChildOfClass("Humanoid")
end

-- Cari semua descendant yang namanya cocok dengan pola (case-insensitive)
local function findAll(parent, patterns)
    local out = {}
    if not parent then return out end
    for _, d in ipairs(parent:GetDescendants()) do
        local n = d.Name:lower()
        for _, p in ipairs(patterns) do
            if n:find(p:lower(), 1, true) then
                table.insert(out, d)
                break
            end
        end
    end
    return out
end

local function findOne(parent, patterns)
    local t = findAll(parent, patterns)
    return t[1]
end

-- Ambil posisi sebuah objek (Part / Model / Attachment)
local function getPos(obj)
    if not obj then return nil end
    if obj:IsA("BasePart") then return obj.Position end
    if obj:IsA("Model") then
        local cf = obj:GetPivot()
        return cf and cf.Position or nil
    end
    if obj:IsA("Attachment") then return obj.WorldPosition end
    local p = obj:FindFirstChildWhichIsA("BasePart", true)
    if p then return p.Position end
    return nil
end

-- Jalan (tween) ke posisi target
local function walkTo(pos)
    local root = myRoot()
    local hum = myHumanoid()
    if not root or not hum or not pos then return false end
    local dist = (root.Position - pos).Magnitude
    if dist < 4 then return true end
    local dur = math.max(0.5, dist / CFG.WalkSpeed)
    local tween = TweenService:Create(root, TweenInfo.new(dur, Enum.EasingStyle.Linear), {
        CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
    })
    tween:Play()
    local done = false
    local conn
    conn = tween.Completed:Connect(function() done = true conn:Disconnect() end)
    local t0 = tick()
    while not done and tick() - t0 < dur + 3 do
        if not CFG.Enabled then tween:Cancel() return false end
        task.wait(0.1)
    end
    return true
end

-- Coba semua cara interaksi di satu objek: ProximityPrompt -> ClickDetector -> Tool
local function interact(obj)
    if not obj then return false end
    -- 1) ProximityPrompt
    local prompts = {}
    if obj:IsA("ProximityPrompt") then
        table.insert(prompts, obj)
    else
        for _, d in ipairs(obj:GetDescendants()) do
            if d:IsA("ProximityPrompt") then table.insert(prompts, d) end
        end
    end
    for _, pr in ipairs(prompts) do
        log("Fire prompt:", pr:GetFullName())
        pcall(function() fireproximityprompt(pr) end)
        task.wait(0.5)
        return true
    end
    -- 2) ClickDetector
    local cds = {}
    if obj:IsA("ClickDetector") then
        table.insert(cds, obj)
    else
        for _, d in ipairs(obj:GetDescendants()) do
            if d:IsA("ClickDetector") then table.insert(cds, d) end
        end
    end
    for _, cd in ipairs(cds) do
        log("Fire clickdetector:", cd:GetFullName())
        pcall(function() fireclickdetector(cd) end)
        task.wait(0.5)
        return true
    end
    return false
end

-- Equip tool gali (Shovel / Pickaxe / Dig) kalau ada di Backpack
local function equipDigTool()
    local bp = LP:FindFirstChild("Backpack")
    if not bp then return false end
    for _, tool in ipairs(bp:GetChildren()) do
        if tool:IsA("Tool") then
            local n = tool.Name:lower()
            if n:find("shovel") or n:find("pick") or n:find("dig") or n:find("spade") then
                pcall(function() myHumanoid():EquipTool(tool) end)
                log("Equip tool:", tool.Name)
                return true
            end
        end
    end
    -- fallback: equip tool apa saja yang ada
    for _, tool in ipairs(bp:GetChildren()) do
        if tool:IsA("Tool") then
            pcall(function() myHumanoid():EquipTool(tool) end)
            return true
        end
    end
    return false
end

local function swingTool(times)
    for _ = 1, (times or 3) do
        local c = myChar()
        local tool = c and c:FindFirstChildOfClass("Tool")
        if tool then pcall(function() tool:Activate() end) end
        task.wait(0.4)
    end
end

-- ============================ BACA JUMLAH ORE ===============================
-- Coba leaderstats dulu, lalu GUI, terakhir hitung dari hasil gali.
local OreCounted = 0
local function getOreCount()
    local ls = LP:FindFirstChild("leaderstats")
    if ls then
        for _, v in ipairs(ls:GetChildren()) do
            local n = v.Name:lower()
            if (n:find("ore") or n:find("gold")) and v:IsA("IntValue") then
                return v.Value
            end
        end
    end
    return OreCounted
end

local function setStatus(txt)
    pcall(function()
        local gui = LP.PlayerGui:FindFirstChild("GH2_AutoFarm")
        if gui then
            local lbl = gui.Main.Status
            lbl.Text = txt
        end
    end)
    log("STATUS:", txt)
end

local function setOreLabel()
    pcall(function()
        local gui = LP.PlayerGui:FindFirstChild("GH2_AutoFarm")
        if gui then
            gui.Main.Ore.Text = "Ore: " .. tostring(getOreCount()) .. " / " .. CFG.MaxOrePerTrip
        end
    end)
end

-- ============================ LOBBY: SMELT =================================
local function doSmelt()
    setStatus("Cari Smelter...")
    local smelter = findOne(workspace, {"smelter", "smelt", "furnace"})
    if not smelter then
        log("Smelter tidak ketemu. Cek nama objek via tombol SCAN.")
        return false
    end
    local pos = getPos(smelter)
    if not pos then return false end
    setStatus("Ke Smelter...")
    if not walkTo(pos) then return false end
    setStatus("Smelting...")
    interact(smelter)
    task.wait(CFG.SmeltWait)
    OreCounted = 0
    setOreLabel()
    log("Smelt selesai (asumsi). Cek Gold Bars naik.")
    return true
end

-- ============================ PARTNER GAME: SCAN + GALI ====================
local function doScan()
    setStatus("Cari podium Scan...")
    local podium = findOne(workspace, {"scan"})
    if not podium then
        log("Podium Scan tidak ketemu. Lanjut cari site langsung.")
        return false
    end
    local pos = getPos(podium)
    if not pos then return false end
    walkTo(pos)
    interact(podium)
    task.wait(CFG.ScanWait)
    return true
end

local function findDigSites()
    -- Site gali biasanya bernama Dig/Site/Ore/Mound/Deposit/Gold
    local cands = findAll(workspace, {"digsite", "dig site", "digspot", "ore", "goldore", "mound", "deposit", "dig spot"})
    -- filter: hanya yang punya posisi & belum terlalu jauh dari map (apa saja)
    local sites = {}
    local seen = {}
    for _, o in ipairs(cands) do
        local pos = getPos(o)
        if pos and not seen[o:GetFullName()] then
            seen[o:GetFullName()] = true
            table.insert(sites, {obj = o, pos = pos})
        end
    end
    log("Dig site ketemu:", #sites)
    return sites
end

local function digAt(site)
    local pos = site.pos
    if not walkTo(pos) then return false end
    -- coba prompt/click dulu
    local ok = interact(site.obj)
    if not ok then
        -- fallback: equip tool & ayun
        equipDigTool()
        swingTool(4)
    end
    task.wait(CFG.DigWait)
    OreCounted = OreCounted + 1
    setOreLabel()
    return true
end

local function farmPartnerGame()
    setStatus("Scan emas...")
    doScan()
    local dug = 0
    local tries = 0
    while CFG.Enabled and dug < CFG.MaxOrePerTrip and tries < 3 do
        local sites = findDigSites()
        if #sites == 0 then
            tries = tries + 1
            log("Tidak ada site, coba scan lagi (" .. tries .. "/3)")
            doScan()
            task.wait(2)
        else
            tries = 0
            for _, site in ipairs(sites) do
                if not CFG.Enabled or dug >= CFG.MaxOrePerTrip then break end
                setStatus("Gali site " .. (dug + 1) .. "/" .. CFG.MaxOrePerTrip)
                if digAt(site) then dug = dug + 1 end
                task.wait(0.3)
            end
        end
    end
    log("Selesai gali. Ore digali:", dug)
    return dug
end

-- ============================ TELEPORT ======================================
local function goToLobby()
    setStatus("Balik ke Lobby...")
    pcall(function()
        TeleportService:Teleport(CFG.LobbyPlaceId, LP)
    end)
    task.wait(CFG.TeleportWait)
end

local function goToPartnerGame()
    -- Cari portal ke partner game di lobby (nama: Portal / Partner / nama game)
    setStatus("Cari portal partner game...")
    local portals = findAll(workspace, {"portal", "partner"})
    -- Prioritaskan yang ada prompt-nya
    for _, p in ipairs(portals) do
        local pos = getPos(p)
        if pos then
            walkTo(pos)
            if interact(p) then
                task.wait(CFG.TeleportWait)
                return true
            end
        end
    end
    log("Portal tidak ketemu otomatis. Teleport manual ke partner game dulu, lalu tekan START lagi.")
    setStatus("Portal tidak ketemu - teleport manual")
    return false
end

-- ============================ MAIN LOOP =====================================
local function isLobby()
    return game.PlaceId == CFG.LobbyPlaceId
end

local function mainLoop()
    while CFG.Enabled do
        if isLobby() then
            setStatus("Di Lobby - smelt dulu...")
            doSmelt()
            task.wait(1)
            if not CFG.Enabled then break end
            -- ke partner game
            if not goToPartnerGame() then
                -- tunggu user teleport manual, lalu lanjut
                task.wait(5)
            end
        else
            -- di partner game: gali sampai penuh
            setStatus("Di partner game - farming...")
            farmPartnerGame()
            task.wait(1)
            goToLobby()
        end
        task.wait(1)
    end
    setStatus("Berhenti.")
end

-- ============================ UI (Delta mobile) =============================
local function buildUI()
    local old = LP.PlayerGui:FindFirstChild("GH2_AutoFarm")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "GH2_AutoFarm"
    gui.ResetOnSpawn = false
    gui.Parent = LP.PlayerGui

    local main = Instance.new("Frame")
    main.Name = "Main"
    main.Size = UDim2.new(0, 220, 0, 150)
    main.Position = UDim2.new(0, 20, 0, 120)
    main.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
    main.BorderSizePixel = 0
    main.Active = true
    main.Draggable = true
    main.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = main

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 28)
    title.BackgroundTransparency = 1
    title.Text = "⛏️ GH2 Auto Grind Emas"
    title.TextColor3 = Color3.fromRGB(255, 215, 0)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 15
    title.Parent = main

    local status = Instance.new("TextLabel")
    status.Name = "Status"
    status.Size = UDim2.new(1, -16, 0, 22)
    status.Position = UDim2.new(0, 8, 0, 32)
    status.BackgroundTransparency = 1
    status.Text = "Siap. Tekan START."
    status.TextColor3 = Color3.fromRGB(255, 255, 255)
    status.Font = Enum.Font.Gotham
    status.TextSize = 13
    status.TextXAlignment = Enum.TextXAlignment.Left
    status.Parent = main

    local ore = Instance.new("TextLabel")
    ore.Name = "Ore"
    ore.Size = UDim2.new(1, -16, 0, 22)
    ore.Position = UDim2.new(0, 8, 0, 56)
    ore.BackgroundTransparency = 1
    ore.Text = "Ore: 0 / 10"
    ore.TextColor3 = Color3.fromRGB(255, 215, 0)
    ore.Font = Enum.Font.GothamBold
    ore.TextSize = 13
    ore.TextXAlignment = Enum.TextXAlignment.Left
    ore.Parent = main

    local startBtn = Instance.new("TextButton")
    startBtn.Size = UDim2.new(0, 96, 0, 34)
    startBtn.Position = UDim2.new(0, 8, 0, 86)
    startBtn.BackgroundColor3 = Color3.fromRGB(0, 170, 90)
    startBtn.Text = "▶ START"
    startBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    startBtn.Font = Enum.Font.GothamBold
    startBtn.TextSize = 14
    startBtn.Parent = main
    local c1 = Instance.new("UICorner")
    c1.CornerRadius = UDim.new(0, 8)
    c1.Parent = startBtn

    local stopBtn = Instance.new("TextButton")
    stopBtn.Size = UDim2.new(0, 96, 0, 34)
    stopBtn.Position = UDim2.new(0, 116, 0, 86)
    stopBtn.BackgroundColor3 = Color3.fromRGB(200, 40, 40)
    stopBtn.Text = "■ STOP"
    stopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    stopBtn.Font = Enum.Font.GothamBold
    stopBtn.TextSize = 14
    stopBtn.Parent = main
    local c2 = Instance.new("UICorner")
    c2.CornerRadius = UDim.new(0, 8)
    c2.Parent = stopBtn

    local scanBtn = Instance.new("TextButton")
    scanBtn.Size = UDim2.new(1, -16, 0, 24)
    scanBtn.Position = UDim2.new(0, 8, 0, 124 - 4)
    scanBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
    scanBtn.Text = "🔍 SCAN (debug: list objek di console)"
    scanBtn.TextColor3 = Color3.fromRGB(200, 200, 220)
    scanBtn.Font = Enum.Font.Gotham
    scanBtn.TextSize = 11
    scanBtn.Parent = main
    local c3 = Instance.new("UICorner")
    c3.CornerRadius = UDim.new(0, 6)
    c3.Parent = scanBtn

    startBtn.MouseButton1Click:Connect(function()
        if CFG.Enabled then return end
        CFG.Enabled = true
        OreCounted = 0
        setStatus("Mulai...")
        task.spawn(mainLoop)
    end)

    stopBtn.MouseButton1Click:Connect(function()
        CFG.Enabled = false
        setStatus("Berhenti.")
    end)

    scanBtn.MouseButton1Click:Connect(function()
        print("========== [GH2] SCAN OBJEK ==========")
        for _, pr in ipairs(findAll(workspace, {"prompt"})) do
            print("PROMPT:", pr:GetFullName())
        end
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("ProximityPrompt") then
                print("PROMPT:", d:GetFullName(), "| Action:", d.ActionText)
            end
        end
        print("--- Smelter/Scan/Portal ---")
        for _, o in ipairs(findAll(workspace, {"smelt", "scan", "portal", "dig", "ore"})) do
            print(o.ClassName, o:GetFullName())
        end
        print("========== [GH2] SCAN SELESAI ==========")
        setStatus("Scan selesai - cek console Delta.")
    end)

    -- auto-start kalau flag sudah true (habis teleport)
    if CFG.Enabled then
        task.spawn(mainLoop)
    end
end

buildUI()
log("GH2 Auto Grind loaded. PlaceId:", game.PlaceId, "| Lobby?", isLobby())
setStatus("Siap. Tekan START.")
