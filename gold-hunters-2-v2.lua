-- ============================================================================
--  Gold Hunters 2.0 — Auto Farm v2 (Delta Executor)
--  Game   : Gold Hunters 2.0 (PlaceId 107175140535005)
--  Video  : TikTok "FREE UGC LIMITED - GOLD HUNTER 2.0" (@ommungky)
--           https://vt.tiktok.com/ZSsoGYYgp/ (52 detik)
--
--  ISI VIDEO (yang terlihat, bukan karangan):
--   * UGC 1: "the armoured gold blazer"  — STOK 10.300
--   * UGC 2: "the armoured karat cargos" — STOK 6.850
--   * Syarat gold bar tiap UGC TIDAK disebut di video -> di script tertulis
--     "cek di game". Jangan percaya angka syarat dari sumber lain sebelum
--     dicek sendiri di dalam game.
--   * Alur: Lobby (Smelter "SMELT GOLD") -> portal "The Ground is LAVA"
--     -> partner game round lava: ROUND BEGINS -> LAVA RISES -> LAVA STAYS
--     -> gali batu coklat pakai prompt E "WGC Gold Hunters / Dig"
--     -> LAVA LOWERS -> RESULTS (yang survive diumumkan)
--     -> balik Lobby -> smelt ore jadi Gold Bar -> ulang.
--   * Counter di partner game: "x/30 COLLECTED" (3 -> 12 -> 18 terlihat).
--   * Akhir video: "Gold Bar x9" setelah 18/30 terkumpul — awalnya dikira
--     2 ore = 1 gold bar, tapi Paduka koreksi 9 Des 2026: 10 ore = 1 gold.
--     Jadi OrePerBar = 10 (bisa diubah di Pengaturan).
--   * Ada alat "SCAN FOR GOLD" di partner game untuk mencari titik gali.
--
--  ⚠ PENTING — BELUM DITES IN-GAME. Clay tidak bisa join Roblox, dan nama
--  objek di dalam game TIDAK dipublikasikan. Script ini pakai auto-discovery
--  (cari objek berdasarkan nama/prompt). Kalau ada langkah yang gagal:
--  tekan tombol SCAN di UI, kirim isi log console Delta ke Clay, nanti
--  diperbaiki nama objeknya. Jangan klaim script ini sudah jalan.
--
--  CARA PAKAI:
--   1. Masuk lobby Gold Hunters 2.0, buka Delta, paste script ini, Execute.
--   2. Pilih TARGET UGC (Blazer / Cargos / Farm Gold saja).
--   3. Pilih KECEPATAN (Slow / Normal / Fast).
--   4. Buka ⚙ PENGATURAN kalau mau ubah angka / toggle.
--   5. Tekan START. STOP untuk berhenti.
--   6. Habis teleport lobby <-> partner game, script lanjut sendiri kalau
--      "Reload otomatis: ON" (lihat panel info). Kalau OFF, tekan Execute
--      lagi di Delta — progres tetap lanjut dari file GH2_state.json.
--
--  AUTO-RELOAD ANTAR MAP (3 lapis — biar tidak perlu Execute ulang):
--   Lapis 1 — queue_on_teleport: sebelum tiap teleport, script mendaftarkan
--     LOADER ke antrean teleport. Habis pindah map, Roblox menjalankan
--     loader itu: tunggu game load + karakter spawn, lalu loadstring script
--     ini dari GitHub (raw.githubusercontent.com/cloudss8844-commits/
--     gold-hunters-2-auto-grind/main/gold-hunters-2-v2.lua).
--     ⚠ FILE INI HARUS SUDAH DI-UPLOAD ke repo itu — saat ini BELUM
--     di-upload (nunggu Paduka setuju tampilan). Kalau belum di-upload,
--     loader gagal (HttpGet 404) dan lapis 2/3 yang menyelamatkan.
--   Lapis 2 — file GH2_state.json (writefile/readfile Delta): settings +
--     progres sesi (Gold Bar, Trip, Ore, waktu jalan) disimpan sebelum
--     teleport, habis smelt, tiap 30 detik, dan tiap ubah pengaturan.
--     Habis reload, script baca file ini dan lanjut dari progres terakhir.
--   Lapis 3 — Execute manual: kalau lapis 1 gagal (executor tidak support
--     queue_on_teleport / repo belum di-upload), tekan Execute lagi di
--     Delta — script tetap baca GH2_state.json dan lanjut dari progres
--     terakhir, bukan dari nol.
--  Jawaban singkat: TIDAK perlu reload manual kalau lapis 1 jalan (repo
--  sudah di-upload + Delta support queue_on_teleport). Kalau tidak, cukup
--  Execute ulang sekali — progres tetap aman berkat file state.
-- ============================================================================

-- ============================ KONFIG ========================================
getgenv().GH2 = getgenv().GH2 or {}
local CFG = getgenv().GH2
local function def(k, v) if CFG[k] == nil then CFG[k] = v end end

def("LobbyPlaceId", 107175140535005) -- PlaceId lobby Gold Hunters 2.0
def("Enabled", false)
def("Target", "blazer")             -- "blazer" | "cargos" | "gold"
def("Speed", "normal")              -- "slow" | "normal" | "fast"
def("MaxOrePerTrip", 30)            -- maks ore per round (video: counter /30)
def("WalkSpeed", 40)                -- studs/detik saat tween jalan
def("DigWait", 1.2)                 -- jeda tiap gali (detik)
def("ScanWait", 3)                  -- jeda setelah Scan
def("SmeltWait", 6)                 -- jeda tunggu smelter proses
def("TeleportWait", 8)              -- jeda tunggu loading setelah teleport
def("OrePerBar", 10)                -- 10 ore = 1 gold (info Paduka, 9 Des 2026)
def("TargetBars", 0)                -- target Gold Bar sesi ini (0 = tanpa target)
def("AutoSmelt", true)              -- smelt otomatis tiap balik lobby
def("AutoTeleport", true)           -- teleport otomatis ke partner game
def("AntiAFK", true)                -- anti-AFK
def("AvoidLava", true)              -- jeda gali saat lava naik (best-effort)
def("Debug", true)                  -- print log ke console Delta

-- Target UGC dari video TikTok. Syarat TIDAK disebut di video -> "cek di game".
local TARGETS = {
    blazer = { label = "Blazer",  full = "Armoured Gold Blazer",  stock = "10.300", req = "cek di game" },
    cargos = { label = "Cargos",  full = "Armoured Karat Cargos", stock = "6.850",  req = "cek di game" },
    gold   = { label = "Gold saja", full = "Farm Gold saja",      stock = "-",      req = "-" },
}

-- Preset kecepatan: ubah WalkSpeed + DigWait + jeda antar langkah
local SPEEDS = {
    slow   = { label = "Slow",   walk = 25, dig = 2.0, step = 0.5 },
    normal = { label = "Normal", walk = 40, dig = 1.2, step = 0.3 },
    fast   = { label = "Fast",   walk = 60, dig = 0.6, step = 0.15 },
}

local Players         = game:GetService("Players")
local TweenService    = game:GetService("TweenService")
local TeleportService = game:GetService("TeleportService")
local VirtualUser     = game:GetService("VirtualUser")
local LP              = Players.LocalPlayer

-- Statistik sesi (reset tiap START)
local OreCounted    = 0
local SessionOre    = 0
local SessionBars   = 0 -- dihitung dari ore (10 ore = 1 bar), bukan angka resmi game
local Trips         = 0
local StartTick     = 0
local StatusText    = "Siap. Tekan START."

local function log(...)
    if CFG.Debug then print("[GH2]", ...) end
end

-- ================== STATE PERSISTEN + AUTO-RELOAD (3 lapis) =================
-- Lapis 2: file GH2_state.json — Delta mendukung writefile/readfile/isfile.
-- Semua pcall: kalau executor tidak support file, script tetap jalan normal
-- (state cuma tidak tersimpan antar teleport).
local HttpService = game:GetService("HttpService")
local STATE_FILE = "GH2_state.json"
local QueueOK = false -- true kalau queue_on_teleport tersedia & antrean terdaftar
local StateLoaded = false

-- URL script ini di GitHub (lapis 1). HARUS di-upload dulu supaya loader jalan.
local LOADER_URL = "https://raw.githubusercontent.com/cloudss8844-commits/gold-hunters-2-auto-grind/main/gold-hunters-2-v2.lua"

local function saveState()
    if typeof(writefile) ~= "function" then return false end
    local data = {
        settings = {
            Target = CFG.Target, Speed = CFG.Speed,
            MaxOrePerTrip = CFG.MaxOrePerTrip, WalkSpeed = CFG.WalkSpeed,
            DigWait = CFG.DigWait, ScanWait = CFG.ScanWait,
            SmeltWait = CFG.SmeltWait, TeleportWait = CFG.TeleportWait,
            OrePerBar = CFG.OrePerBar, TargetBars = CFG.TargetBars,
            AutoSmelt = CFG.AutoSmelt, AutoTeleport = CFG.AutoTeleport,
            AntiAFK = CFG.AntiAFK, AvoidLava = CFG.AvoidLava,
        },
        session = {
            Enabled = CFG.Enabled,
            OreCounted = OreCounted, SessionOre = SessionOre,
            SessionBars = SessionBars, Trips = Trips,
            Elapsed = StartTick > 0 and (tick() - StartTick) or 0,
        },
    }
    local ok, json = pcall(function() return HttpService:JSONEncode(data) end)
    if not ok then return false end
    local ok2 = pcall(writefile, STATE_FILE, json)
    if ok2 then log("State tersimpan:", STATE_FILE) end
    return ok2
end

local function loadState()
    if typeof(readfile) ~= "function" or typeof(isfile) ~= "function" then return false end
    local ok, exists = pcall(isfile, STATE_FILE)
    if not ok or not exists then return false end
    local ok2, json = pcall(readfile, STATE_FILE)
    if not ok2 or type(json) ~= "string" then return false end
    local ok3, data = pcall(function() return HttpService:JSONDecode(json) end)
    if not ok3 or type(data) ~= "table" then
        log("State file rusak, mulai dari nol.")
        return false
    end
    if type(data.settings) == "table" then
        for k, v in pairs(data.settings) do CFG[k] = v end
    end
    -- Validasi ringan: kunci yang tidak dikenal jangan bikin error.
    if not SPEEDS[CFG.Speed] then CFG.Speed = "normal" end
    if not TARGETS[CFG.Target] then CFG.Target = "blazer" end
    -- StepDelay diturunkan dari Speed (tidak disimpan di file), supaya
    -- applySpeed di bawah tidak menimpa WalkSpeed/DigWait hasil restore.
    local s = SPEEDS[CFG.Speed]
    if s then CFG.StepDelay = s.step end
    if type(data.session) == "table" then
        local sess = data.session
        CFG.Enabled = sess.Enabled == true
        if type(sess.OreCounted) == "number" then OreCounted = sess.OreCounted end
        if type(sess.SessionOre) == "number" then SessionOre = sess.SessionOre end
        if type(sess.SessionBars) == "number" then SessionBars = sess.SessionBars end
        if type(sess.Trips) == "number" then Trips = sess.Trips end
        if type(sess.Elapsed) == "number" and sess.Elapsed > 0 then
            StartTick = tick() - sess.Elapsed
        end
    end
    StateLoaded = true
    log("State dipulihkan dari", STATE_FILE, "| Enabled:", tostring(CFG.Enabled),
        "| Bar sesi:", SessionBars, "| Trip:", Trips)
    return true
end

-- Lapis 1: daftarkan LOADER ke antrean teleport. Loader ini yang dijalankan
-- Roblox habis pindah map — dia load ulang script ini dari GitHub.
-- WAJIB dipanggil SEBELUM tiap teleport, dan di setiap startup (tiap
-- teleport menghapus antrean lama). Kalau queue_on_teleport tidak ada di
-- executor, kembalikan false dan UI tampil "Reload otomatis: OFF".
local function registerTeleportQueue()
    if typeof(queue_on_teleport) ~= "function" then
        QueueOK = false
        log("queue_on_teleport TIDAK tersedia di executor ini — reload otomatis OFF.")
        return false
    end
    local src = "-- GH2 v2 loader (auto-reload habis teleport)\n"
        .. "repeat task.wait() until game:IsLoaded()\n"
        .. "local _lp = game:GetService('Players').LocalPlayer\n"
        .. "repeat task.wait() until _lp.Character and _lp.Character:FindFirstChild('HumanoidRootPart')\n"
        .. "loadstring(game:HttpGet('" .. LOADER_URL .. "'))()\n"
    local ok, err = pcall(queue_on_teleport, src)
    QueueOK = ok
    if ok then
        log("queue_on_teleport terdaftar — reload otomatis ON.")
    else
        log("queue_on_teleport GAGAL didaftarkan:", tostring(err))
    end
    return ok
end

-- Pulihkan state sedini mungkin, sebelum applySpeed pakai CFG.Speed.
loadState()

local function applySpeed(name)
    local s = SPEEDS[name]
    if not s then return end
    CFG.Speed = name
    CFG.WalkSpeed = s.walk
    CFG.DigWait = s.dig
    CFG.StepDelay = s.step
    log("Kecepatan:", s.label, "| Walk", s.walk, "| DigWait", s.dig)
end
if CFG.StepDelay == nil then applySpeed(CFG.Speed) end

-- ============================ ANTI-AFK ======================================
local function setupAntiAFK()
    if not CFG.AntiAFK then return end
    LP.Idled:Connect(function()
        if not CFG.AntiAFK then return end
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end)
end
setupAntiAFK()

-- Daftarkan antrean reload di SETIAP startup (tiap teleport menghapus
-- antrean lama). Tanpa ini, teleport yang dipicu game sendiri (mis. round
-- selesai / kena lava) akan mematikan script tanpa loader pengganti.
registerTeleportQueue()

-- ============================ HELPERS =======================================
local function myChar() return LP.Character end
local function myRoot()
    local c = myChar()
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function myHumanoid()
    local c = myChar()
    return c and c:FindFirstChildOfClass("Humanoid")
end

-- Tunggu karakter selesai load (penting habis teleport/reload — main loop
-- tidak boleh jalan sebelum HumanoidRootPart ada).
local function waitForCharacter(timeout)
    local t0 = tick()
    while tick() - t0 < (timeout or 15) do
        local c = LP.Character
        if c and c:FindFirstChild("HumanoidRootPart") and c:FindFirstChildOfClass("Humanoid") then
            return true
        end
        task.wait(0.5)
    end
    log("Karakter tidak load dalam", timeout or 15, "detik.")
    return false
end

-- Cari semua descendant yang namanya cocok pola (case-insensitive)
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

-- Coba semua cara interaksi: ProximityPrompt -> ClickDetector -> Tool
local function interact(obj)
    if not obj then return false end
    local prompts = {}
    if obj:IsA("ProximityPrompt") then
        table.insert(prompts, obj)
    else
        for _, d in ipairs(obj:GetDescendants()) do
            if d:IsA("ProximityPrompt") then table.insert(prompts, d) end
        end
    end
    for _, pr in ipairs(prompts) do
        log("Fire prompt:", pr:GetFullName(), "|", pr.ActionText)
        pcall(function() fireproximityprompt(pr) end)
        task.wait(0.5)
        return true
    end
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

-- ============================ BACA STAT GAME ================================
-- Baca angka dari leaderstats (nama aslinya belum diketahui -> cari pola).
-- Kalau tidak ketemu, kembalikan nil supaya UI tampil "?" (jangan dikarang).
local function getStat(patterns)
    local ls = LP:FindFirstChild("leaderstats")
    if not ls then return nil end
    for _, v in ipairs(ls:GetChildren()) do
        if v:IsA("IntValue") or v:IsA("NumberValue") then
            local n = v.Name:lower()
            for _, p in ipairs(patterns) do
                if n:find(p:lower(), 1, true) then return v.Value end
            end
        end
    end
    return nil
end

local function getGold()  return getStat({"gold"}) end
local function getBars()  return getStat({"bar"}) end
local function getOreCount()
    local v = getStat({"ore"})
    if v ~= nil then return v end
    return OreCounted
end

-- Fase lava di partner game, dibaca dari teks GUI game (best-effort).
-- "rising"/"stays" = bahaya, "lowering"/"results"/"begins"/nil = aman.
local function getLavaPhase()
    local pg = LP:FindFirstChild("PlayerGui")
    if not pg then return nil end
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("TextLabel") or d:IsA("TextButton") then
            local t = (d.Text or ""):upper()
            if t:find("LAVA IS RISING") then return "rising" end
            if t:find("LAVA STAYS") then return "stays" end
            if t:find("LAVA IS LOWERING") then return "lowering" end
            if t:find("RESULTS FOR") then return "results" end
            if t:find("ROUND BEGINS") then return "begins" end
        end
    end
    return nil
end

-- ============================ UI ============================================
local gui, main, settingsFrame, miniBtn
local lblGold, lblBars, lblOre, lblTrip, lblTime, lblStatus, lblTargetInfo, lblReload
local barFill, lblProgress
local targetBtns, speedBtns = {}, {}

local GOLD  = Color3.fromRGB(212, 175, 55)
local GOLD2 = Color3.fromRGB(255, 215, 0)
local DARK  = Color3.fromRGB(18, 15, 8)
local DARK2 = Color3.fromRGB(30, 25, 14)
local DARK3 = Color3.fromRGB(48, 40, 20)
local WHITE = Color3.fromRGB(240, 235, 220)
local GREY  = Color3.fromRGB(160, 155, 140)

local function corner(p, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 8)
    c.Parent = p
    return c
end

local function stroke(p, color, thick)
    local s = Instance.new("UIStroke")
    s.Color = color or GOLD
    s.Thickness = thick or 1
    s.Parent = p
    return s
end

local function mkLabel(parent, name, text, size, pos, color, bold, align)
    local l = Instance.new("TextLabel")
    l.Name = name
    l.Size = size
    l.Position = pos
    l.BackgroundTransparency = 1
    l.Text = text
    l.TextColor3 = color or WHITE
    l.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
    l.TextSize = 13
    l.TextXAlignment = align or Enum.TextXAlignment.Left
    l.TextYAlignment = Enum.TextYAlignment.Center
    l.Parent = parent
    return l
end

local function mkBtn(parent, name, text, size, pos, bg, txtColor, textSize)
    local b = Instance.new("TextButton")
    b.Name = name
    b.Size = size
    b.Position = pos
    b.BackgroundColor3 = bg
    b.Text = text
    b.TextColor3 = txtColor or WHITE
    b.Font = Enum.Font.GothamBold
    b.TextSize = textSize or 13
    b.AutoButtonColor = true
    b.Parent = parent
    corner(b, 8)
    return b
end

local function fmtTime(sec)
    local m = math.floor(sec / 60)
    local s = math.floor(sec % 60)
    return string.format("%02d:%02d", m, s)
end

local function refreshTargetUI()
    local t = TARGETS[CFG.Target]
    lblTargetInfo.Text = t.full .. "  •  Stok " .. t.stock .. "\nSyarat: " .. t.req
    for key, btn in pairs(targetBtns) do
        if key == CFG.Target then
            btn.BackgroundColor3 = GOLD
            btn.TextColor3 = Color3.fromRGB(20, 15, 5)
        else
            btn.BackgroundColor3 = DARK3
            btn.TextColor3 = WHITE
        end
    end
    for key, btn in pairs(speedBtns) do
        if key == CFG.Speed then
            btn.BackgroundColor3 = GOLD
            btn.TextColor3 = Color3.fromRGB(20, 15, 5)
        else
            btn.BackgroundColor3 = DARK3
            btn.TextColor3 = WHITE
        end
    end
end

local function refreshStats()
    local gold = getGold()
    local bars = getBars()
    lblGold.Text = "🪙  Gold: " .. (gold ~= nil and tostring(gold) or "?")
    lblBars.Text = "🧱  Gold Bar: " .. (bars ~= nil and tostring(bars) or "? (sesi ~" .. SessionBars .. ")")
    lblOre.Text  = "⛏  Ore: " .. tostring(getOreCount()) .. " / " .. tostring(CFG.MaxOrePerTrip)
    lblTrip.Text = "🔁  Trip: " .. tostring(Trips)
    lblTime.Text = "⏱  Waktu: " .. fmtTime(StartTick > 0 and (tick() - StartTick) or 0)
    lblStatus.Text = "📌  " .. StatusText
    -- Baris reload otomatis (lapis 1): ON = script lanjut sendiri habis
    -- teleport, OFF = harus Execute manual (progres tetap aman via file).
    if lblReload then
        if QueueOK then
            lblReload.Text = "🔄  Reload otomatis: ON"
            lblReload.TextColor3 = Color3.fromRGB(120, 220, 130)
        else
            lblReload.Text = "🔄  Reload otomatis: OFF — Execute manual tiap teleport"
            lblReload.TextColor3 = Color3.fromRGB(255, 180, 80)
        end
    end
    -- progress bar target (pakai Gold Bar sesi)
    if CFG.TargetBars and CFG.TargetBars > 0 then
        local p = math.clamp(SessionBars / CFG.TargetBars, 0, 1)
        barFill.Size = UDim2.new(p, 0, 1, 0)
        lblProgress.Text = "Target: " .. SessionBars .. " / " .. CFG.TargetBars .. " bar (" .. math.floor(p * 100) .. "%)"
    else
        barFill.Size = UDim2.new(0, 0, 1, 0)
        lblProgress.Text = "Target: " .. SessionBars .. " bar sesi ini (tanpa target)"
    end
end

local function setStatus(txt)
    StatusText = txt
    pcall(refreshStats)
    log("STATUS:", txt)
end

local function buildSettingsUI()
    settingsFrame = Instance.new("Frame")
    settingsFrame.Name = "Settings"
    settingsFrame.Size = UDim2.new(0, 300, 0, 410)
    settingsFrame.Position = UDim2.new(0, 20, 0, 200) -- popup di atas panel utama, bisa di-drag
    settingsFrame.BackgroundColor3 = DARK
    settingsFrame.BorderSizePixel = 0
    settingsFrame.Visible = false
    settingsFrame.Active = true
    settingsFrame.Draggable = true
    settingsFrame.Parent = gui
    corner(settingsFrame, 12)
    stroke(settingsFrame, GOLD, 1.5)

    mkLabel(settingsFrame, "Title", "⚙  PENGATURAN", UDim2.new(1, -50, 0, 30), UDim2.new(0, 12, 0, 0), GOLD2, true)
    local closeBtn = mkBtn(settingsFrame, "Close", "✕", UDim2.new(0, 26, 0, 26), UDim2.new(1, -34, 0, 4), DARK3, WHITE, 13)
    closeBtn.MouseButton1Click:Connect(function() settingsFrame.Visible = false end)

    -- TextBox angka: label kiri, box kanan
    local numRows = {
        { "MaxOre",    "Max Ore / trip",   "MaxOrePerTrip" },
        { "Walk",      "WalkSpeed",        "WalkSpeed" },
        { "Dig",       "DigWait (detik)",  "DigWait" },
        { "Smelt",     "SmeltWait (detik)","SmeltWait" },
        { "OrePerBar", "Ore per Bar (10)", "OrePerBar" },
        { "TargetBar", "Target Bar (0=off)", "TargetBars" },
    }
    local y = 36
    for _, row in ipairs(numRows) do
        mkLabel(settingsFrame, row[1] .. "Lbl", row[2], UDim2.new(0, 150, 0, 26), UDim2.new(0, 12, 0, y), WHITE, false)
        local tb = Instance.new("TextBox")
        tb.Name = row[1] .. "Box"
        tb.Size = UDim2.new(0, 110, 0, 26)
        tb.Position = UDim2.new(1, -122, 0, y)
        tb.BackgroundColor3 = DARK2
        tb.Text = tostring(CFG[row[3]])
        tb.TextColor3 = GOLD2
        tb.Font = Enum.Font.GothamBold
        tb.TextSize = 13
        tb.ClearTextOnFocus = false
        tb.Parent = settingsFrame
        corner(tb, 6)
        stroke(tb, DARK3, 1)
        tb.FocusLost:Connect(function(enter)
            local n = tonumber(tb.Text)
            if n then
                CFG[row[3]] = n
                log("Setting:", row[3], "=", n)
            else
                tb.Text = tostring(CFG[row[3]])
            end
            saveState()
            refreshStats()
        end)
        y = y + 32
    end

    -- Toggle ON/OFF
    local toggles = {
        { "AutoSmelt",    "Auto-Smelt di lobby" },
        { "AutoTeleport", "Auto-Teleport ke partner game" },
        { "AntiAFK",      "Anti-AFK" },
        { "AvoidLava",    "Jeda gali saat lava naik" },
    }
    for _, tg in ipairs(toggles) do
        mkLabel(settingsFrame, tg[1] .. "Lbl", tg[2], UDim2.new(0, 190, 0, 26), UDim2.new(0, 12, 0, y), WHITE, false)
        local b = mkBtn(settingsFrame, tg[1] .. "Btn", CFG[tg[1]] and "ON" or "OFF",
            UDim2.new(0, 64, 0, 26), UDim2.new(1, -76, 0, y),
            CFG[tg[1]] and Color3.fromRGB(0, 170, 90) or Color3.fromRGB(120, 40, 40), WHITE, 12)
        b.MouseButton1Click:Connect(function()
            CFG[tg[1]] = not CFG[tg[1]]
            b.Text = CFG[tg[1]] and "ON" or "OFF"
            b.BackgroundColor3 = CFG[tg[1]] and Color3.fromRGB(0, 170, 90) or Color3.fromRGB(120, 40, 40)
            log("Toggle:", tg[1], "=", tostring(CFG[tg[1]]))
            saveState()
            if tg[1] == "AntiAFK" and CFG.AntiAFK then setupAntiAFK() end
        end)
        y = y + 32
    end

    mkLabel(settingsFrame, "Note", "⚠ Belum dites in-game.\nKalau gagal: tekan SCAN, kirim log\nconsole Delta ke Clay.",
        UDim2.new(1, -24, 0, 44), UDim2.new(0, 12, 0, y + 2), GREY, false)
end

local function buildUI()
    local old = LP.PlayerGui:FindFirstChild("GH2_AutoFarm")
    if old then old:Destroy() end

    gui = Instance.new("ScreenGui")
    gui.Name = "GH2_AutoFarm"
    gui.ResetOnSpawn = false
    gui.Parent = LP.PlayerGui

    -- Tombol mini saat UI di-minimize
    miniBtn = Instance.new("TextButton")
    miniBtn.Name = "Mini"
    miniBtn.Size = UDim2.new(0, 74, 0, 34)
    miniBtn.Position = UDim2.new(0, 20, 0, 120)
    miniBtn.BackgroundColor3 = GOLD
    miniBtn.Text = "⛏ GH2"
    miniBtn.TextColor3 = Color3.fromRGB(20, 15, 5)
    miniBtn.Font = Enum.Font.GothamBold
    miniBtn.TextSize = 14
    miniBtn.Visible = false
    miniBtn.Parent = gui
    corner(miniBtn, 10)
    miniBtn.MouseButton1Click:Connect(function()
        miniBtn.Visible = false
        main.Visible = true
    end)

    main = Instance.new("Frame")
    main.Name = "Main"
    main.Size = UDim2.new(0, 300, 0, 406)
    main.Position = UDim2.new(0, 20, 0, 120)
    main.BackgroundColor3 = DARK
    main.BorderSizePixel = 0
    main.Active = true
    main.Draggable = true
    main.Parent = gui
    corner(main, 12)
    stroke(main, GOLD, 1.5)

    -- Judul + minimize
    mkLabel(main, "Title", "⛏  GH2 AUTO FARM v2", UDim2.new(1, -50, 0, 30), UDim2.new(0, 12, 0, 0), GOLD2, true)
    local minBtn = mkBtn(main, "Min", "—", UDim2.new(0, 26, 0, 26), UDim2.new(1, -34, 0, 4), DARK3, WHITE, 14)
    minBtn.MouseButton1Click:Connect(function()
        main.Visible = false
        settingsFrame.Visible = false
        miniBtn.Visible = true
    end)

    local y = 34
    -- Target UGC
    mkLabel(main, "TargetLbl", "🎯  TARGET UGC", UDim2.new(1, -24, 0, 20), UDim2.new(0, 12, 0, y), GOLD, true)
    y = y + 22
    local tKeys = { "blazer", "cargos", "gold" }
    for i, key in ipairs(tKeys) do
        local b = mkBtn(main, "T_" .. key, TARGETS[key].label,
            UDim2.new(0, 88, 0, 30), UDim2.new(0, 12 + (i - 1) * 94, 0, y), DARK3, WHITE, 12)
        targetBtns[key] = b
        b.MouseButton1Click:Connect(function()
            CFG.Target = key
            log("Target:", TARGETS[key].full)
            saveState()
            refreshTargetUI()
            refreshStats()
        end)
    end
    y = y + 36
    lblTargetInfo = mkLabel(main, "TargetInfo", "", UDim2.new(1, -24, 0, 32), UDim2.new(0, 12, 0, y), GREY, false)
    y = y + 34
    -- Progress bar target
    local barBg = Instance.new("Frame")
    barBg.Size = UDim2.new(1, -24, 0, 10)
    barBg.Position = UDim2.new(0, 12, 0, y)
    barBg.BackgroundColor3 = DARK2
    barBg.BorderSizePixel = 0
    barBg.Parent = main
    corner(barBg, 5)
    barFill = Instance.new("Frame")
    barFill.Size = UDim2.new(0, 0, 1, 0)
    barFill.BackgroundColor3 = GOLD2
    barFill.BorderSizePixel = 0
    barFill.Parent = barBg
    corner(barFill, 5)
    y = y + 13
    lblProgress = mkLabel(main, "Progress", "", UDim2.new(1, -24, 0, 16), UDim2.new(0, 12, 0, y), GREY, false)
    y = y + 22

    -- Kecepatan
    mkLabel(main, "SpeedLbl", "⚡  KECEPATAN FARMING", UDim2.new(1, -24, 0, 20), UDim2.new(0, 12, 0, y), GOLD, true)
    y = y + 22
    local sKeys = { "slow", "normal", "fast" }
    for i, key in ipairs(sKeys) do
        local b = mkBtn(main, "S_" .. key, SPEEDS[key].label,
            UDim2.new(0, 88, 0, 30), UDim2.new(0, 12 + (i - 1) * 94, 0, y), DARK3, WHITE, 12)
        speedBtns[key] = b
        b.MouseButton1Click:Connect(function()
            applySpeed(key)
            saveState()
            refreshTargetUI()
        end)
    end
    y = y + 38

    -- Panel info live
    local info = Instance.new("Frame")
    info.Name = "Info"
    info.Size = UDim2.new(1, -24, 0, 116)
    info.Position = UDim2.new(0, 12, 0, y)
    info.BackgroundColor3 = DARK2
    info.BorderSizePixel = 0
    info.Parent = main
    corner(info, 8)
    lblGold  = mkLabel(info, "Gold",  "🪙  Gold: ?",      UDim2.new(0.5, -8, 0, 20), UDim2.new(0, 10, 0, 6), WHITE, true)
    lblBars  = mkLabel(info, "Bars",  "🧱  Gold Bar: ?",  UDim2.new(0.5, -8, 0, 20), UDim2.new(0.5, 0, 0, 6), GOLD2, true)
    lblOre   = mkLabel(info, "Ore",   "⛏  Ore: 0 / 30",   UDim2.new(0.5, -8, 0, 20), UDim2.new(0, 10, 0, 30), WHITE, false)
    lblTrip  = mkLabel(info, "Trip",  "🔁  Trip: 0",       UDim2.new(0.5, -8, 0, 20), UDim2.new(0.5, 0, 0, 30), WHITE, false)
    lblTime  = mkLabel(info, "Time",  "⏱  Waktu: 00:00",   UDim2.new(0.5, -8, 0, 20), UDim2.new(0, 10, 0, 54), WHITE, false)
    lblStatus = mkLabel(info, "Status","📌  Siap.",        UDim2.new(1, -20, 0, 20), UDim2.new(0, 10, 0, 74), GREY, false)
    lblReload = mkLabel(info, "Reload","🔄  Reload otomatis: ?", UDim2.new(1, -20, 0, 20), UDim2.new(0, 10, 0, 94), GREY, false)
    y = y + 124

    -- START / STOP
    local startBtn = mkBtn(main, "Start", "▶  START", UDim2.new(0, 134, 0, 36), UDim2.new(0, 12, 0, y), Color3.fromRGB(0, 170, 90), WHITE, 14)
    local stopBtn = mkBtn(main, "Stop", "■  STOP", UDim2.new(0, 134, 0, 36), UDim2.new(1, -146, 0, y), Color3.fromRGB(200, 40, 40), WHITE, 14)
    y = y + 44
    -- SETTINGS / SCAN
    local setBtn = mkBtn(main, "Settings", "⚙  PENGATURAN", UDim2.new(0, 134, 0, 30), UDim2.new(0, 12, 0, y), DARK3, GOLD2, 12)
    local scanBtn = mkBtn(main, "Scan", "🔍  SCAN (debug)", UDim2.new(0, 134, 0, 30), UDim2.new(1, -146, 0, y), DARK3, WHITE, 12)

    startBtn.MouseButton1Click:Connect(function()
        if CFG.Enabled then return end
        CFG.Enabled = true
        OreCounted = 0
        SessionOre = 0
        SessionBars = 0
        Trips = 0
        StartTick = tick()
        saveState()
        setStatus("Mulai...")
        task.spawn(mainLoop)
    end)

    stopBtn.MouseButton1Click:Connect(function()
        CFG.Enabled = false
        saveState()
        setStatus("Berhenti.")
    end)

    setBtn.MouseButton1Click:Connect(function()
        settingsFrame.Visible = not settingsFrame.Visible
    end)

    scanBtn.MouseButton1Click:Connect(function()
        print("========== [GH2 v2] SCAN OBJEK ==========")
        print("PlaceId:", game.PlaceId, "| Lobby?", isLobby())
        print("--- leaderstats ---")
        local ls = LP:FindFirstChild("leaderstats")
        if ls then
            for _, v in ipairs(ls:GetChildren()) do
                print("STAT:", v.Name, "=", tostring(v.Value))
            end
        else
            print("leaderstats TIDAK ADA")
        end
        print("--- ProximityPrompt (semua) ---")
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("ProximityPrompt") then
                print("PROMPT:", d:GetFullName(), "| Action:", d.ActionText, "| Object:", d.ObjectText)
            end
        end
        print("--- Smelter / Scan / Portal / Lava / Dig ---")
        for _, o in ipairs(findAll(workspace, {"smelt", "scan", "portal", "lava", "dig", "ore", "rock", "gold"})) do
            print(o.ClassName, o:GetFullName())
        end
        print("--- Fase lava saat ini:", tostring(getLavaPhase()))
        print("========== [GH2 v2] SCAN SELESAI ==========")
        setStatus("Scan selesai - cek console Delta.")
    end)

    buildSettingsUI()
    refreshTargetUI()
    refreshStats()

    -- Update info live tiap 0.5 detik
    task.spawn(function()
        while gui.Parent do
            task.wait(0.5)
            pcall(refreshStats)
        end
    end)

    -- Simpan state berkala (lapis 2) — progres aman walau teleport mendadak.
    task.spawn(function()
        while gui.Parent do
            task.wait(30)
            if CFG.Enabled then saveState() end
        end
    end)

    -- auto-start kalau flag sudah true (habis teleport / Execute ulang).
    -- StartTick TIDAK di-reset: waktu jalan dilanjutkan dari file state.
    if CFG.Enabled then
        if StartTick == 0 then StartTick = tick() end
        task.spawn(mainLoop)
    end
end

-- ============================ LOBBY: SMELT =================================
local function doSmelt()
    if not CFG.AutoSmelt then
        log("Auto-Smelt OFF, lewati smelt.")
        return true
    end
    setStatus("Cari Smelter...")
    -- Di video: tulisan lantai "SMELT GOLD" di depan 3 tangki smelter
    local smelter = findOne(workspace, {"smelt", "furnace"})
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
    -- Bar dari ore yang dibawa trip ini (10 ore = 1 gold, info Paduka).
    -- Pengaman: kalau OrePerBar diisi 0 di Pengaturan, pakai 10.
    local perBar = (type(CFG.OrePerBar) == "number" and CFG.OrePerBar > 0) and CFG.OrePerBar or 10
    local gained = math.floor(OreCounted / perBar)
    SessionBars = SessionBars + gained
    log("Smelt selesai (asumsi). Ore:", OreCounted, "-> Bar ~", gained)
    OreCounted = 0
    refreshStats()
    saveState()
    return true
end

-- ============================ PARTNER GAME: SCAN + GALI ====================
local function doScan()
    setStatus("Cari alat Scan...")
    -- Di video: alat "SCAN FOR GOLD" di dekat portal spawn partner game
    local podium = findOne(workspace, {"scan"})
    if not podium then
        log("Alat Scan tidak ketemu. Lanjut cari site langsung.")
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
    -- Prioritas 1: objek yang prompt-nya bertuliskan "Dig"
    -- (di video: prompt E "WGC Gold Hunters / Dig" di batu coklat)
    local sites = {}
    local seen = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") and (d.ActionText or ""):lower():find("dig") then
            local obj = d.Parent
            local pos = getPos(obj)
            if pos and not seen[obj:GetFullName()] then
                seen[obj:GetFullName()] = true
                table.insert(sites, { obj = obj, pos = pos })
            end
        end
    end
    if #sites > 0 then
        log("Dig site (prompt Dig) ketemu:", #sites)
        return sites
    end
    -- Prioritas 2: nama objek (digsite / ore / rock / mound / deposit)
    local cands = findAll(workspace, {"digsite", "dig site", "digspot", "ore", "goldore", "mound", "deposit", "dig spot", "rock", "boulder"})
    for _, o in ipairs(cands) do
        local pos = getPos(o)
        if pos and not seen[o:GetFullName()] then
            seen[o:GetFullName()] = true
            table.insert(sites, { obj = o, pos = pos })
        end
    end
    log("Dig site ketemu:", #sites)
    return sites
end

local function digAt(site)
    local pos = site.pos
    if not walkTo(pos) then return false end
    local ok = interact(site.obj)
    if not ok then
        equipDigTool()
        swingTool(4)
    end
    task.wait(CFG.DigWait)
    OreCounted = OreCounted + 1
    SessionOre = SessionOre + 1
    refreshStats()
    return true
end

-- Tunggu sampai fase lava aman (kalau toggle AvoidLava ON).
-- Hanya jeda kalau teks fase TERBACA "rising"/"stays". Kalau tidak ada
-- teks fase (belum mulai / GUI beda), jangan blokir farming.
local function waitLavaSafe()
    if not CFG.AvoidLava then return true end
    local waited = 0
    while CFG.Enabled do
        local phase = getLavaPhase()
        if phase == "rising" or phase == "stays" then
            setStatus("🌋 Lava naik - tunggu aman...")
            task.wait(1)
            waited = waited + 1
            if waited > 60 then return false end -- jangan nunggu selamanya
        else
            return true
        end
    end
    return false
end

local function farmPartnerGame()
    setStatus("Scan emas...")
    doScan()
    local dug = 0
    local tries = 0
    while CFG.Enabled and dug < CFG.MaxOrePerTrip and tries < 3 do
        if not waitLavaSafe() then break end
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
                if not waitLavaSafe() then break end
                setStatus("Gali site " .. (dug + 1) .. "/" .. CFG.MaxOrePerTrip)
                if digAt(site) then dug = dug + 1 end
                task.wait(CFG.StepDelay or 0.3)
                -- cek target bar tercapai
                if CFG.TargetBars and CFG.TargetBars > 0 and SessionBars >= CFG.TargetBars then
                    setStatus("Target " .. CFG.TargetBars .. " bar tercapai! 🎉")
                    CFG.Enabled = false
                    return dug
                end
            end
        end
    end
    log("Selesai gali. Ore digali trip ini:", dug)
    return dug
end

-- ============================ TELEPORT ======================================
local function goToLobby()
    setStatus("Balik ke Lobby...")
    -- Simpan progres + daftarkan loader SEBELUM teleport (habis teleport
    -- script ini mati; yang jalan cuma loader dari antrean).
    saveState()
    registerTeleportQueue()
    pcall(function()
        TeleportService:Teleport(CFG.LobbyPlaceId, LP)
    end)
    task.wait(CFG.TeleportWait)
    -- Kalau masih di sini, teleport gagal / tidak terjadi — tunggu karakter.
    waitForCharacter(10)
end

local function goToPartnerGame()
    if not CFG.AutoTeleport then
        setStatus("Auto-Teleport OFF - teleport manual")
        log("Auto-Teleport OFF. Masuk portal partner game manual, lalu tekan START.")
        return false
    end
    -- Di video: portal bertuliskan "The Ground is LAVA" (prompt E Teleport)
    setStatus("Cari portal partner game...")
    -- Portal ini yang me-teleport: simpan + daftar loader dulu.
    saveState()
    registerTeleportQueue()
    local portals = findAll(workspace, {"lava", "portal", "partner"})
    -- Prioritaskan portal yang prompt-nya menyebut LAVA
    table.sort(portals, function(a, b)
        local function hasLava(p)
            for _, d in ipairs(p:GetDescendants()) do
                if d:IsA("ProximityPrompt") and ((d.ObjectText or "") .. (d.ActionText or "")):lower():find("lava") then
                    return true
                end
            end
            return p.Name:lower():find("lava") ~= nil
        end
        return hasLava(a) and not hasLava(b)
    end)
    for _, p in ipairs(portals) do
        local pos = getPos(p)
        if pos then
            walkTo(pos)
            if interact(p) then
                task.wait(CFG.TeleportWait)
                waitForCharacter(10)
                return true
            end
        end
    end
    log("Portal tidak ketemu otomatis. Teleport manual ke partner game dulu, lalu tekan START lagi.")
    setStatus("Portal tidak ketemu - teleport manual")
    return false
end

-- ============================ MAIN LOOP =====================================
-- Deteksi tempat yang tahan teleport: PlaceId dulu, cadangan cek Smelter.
-- Kalau Smelter ketemu di workspace, hampir pasti di lobby (partner game
-- tidak punya smelter). Berguna kalau PlaceId berubah / teleport ke tempat
-- yang tidak dikenali.
local function isLobby()
    if game.PlaceId == CFG.LobbyPlaceId then return true end
    return findOne(workspace, {"smelt", "furnace"}) ~= nil
end

local function mainLoop()
    while CFG.Enabled do
        -- Habis teleport, karakter bisa belum load — jangan jalan buta.
        if not myRoot() then waitForCharacter(15) end
        if isLobby() then
            setStatus("Di Lobby - smelt dulu...")
            doSmelt()
            task.wait(1)
            if not CFG.Enabled then break end
            Trips = Trips + 1
            refreshStats()
            if not goToPartnerGame() then
                task.wait(5)
            end
        else
            setStatus("Di partner game - farming...")
            farmPartnerGame()
            task.wait(1)
            if CFG.Enabled then goToLobby() end
        end
        task.wait(1)
    end
    setStatus("Berhenti.")
end

-- ============================ JALANKAN ======================================
-- Tunggu karakter load dulu (penting habis teleport/reload).
waitForCharacter(15)
buildUI()
log("GH2 Auto Farm v2 loaded. PlaceId:", game.PlaceId, "| Lobby?", isLobby())
log("Target:", TARGETS[CFG.Target].full, "| Stok:", TARGETS[CFG.Target].stock, "| Syarat: cek di game")
log("Kecepatan:", CFG.Speed, "| MaxOre:", CFG.MaxOrePerTrip, "| OrePerBar:", CFG.OrePerBar)
log("Reload otomatis:", QueueOK and "ON (queue_on_teleport terdaftar)" or "OFF - Execute manual tiap teleport, progres tetap aman via GH2_state.json")
log("State file:", StateLoaded and "dipulihkan dari GH2_state.json" or "tidak ada / baru")
setStatus("Siap. Tekan START.")
