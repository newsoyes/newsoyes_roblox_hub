-- ============================================================
--  Newsoyes Hub | Operation Z-Day (Gym Auto-Click & Auto-Rebirth)
--  Team: Newsoyes
--  UI Library: WindUI (Latest)
-- ============================================================

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GymRemote = Remotes:WaitForChild("Gym") :: RemoteEvent

local StrengthModule = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Strength")
local Strength = require(StrengthModule) :: any

-- ทำความสะอาดสคริปต์เวอร์ชันเก่าที่อาจรันค้างอยู่ก่อนเริ่มใหม่
local env = getfenv()
local liveState = rawget(env, "STATE")
local genv = getgenv()

if type(genv.__ZDayGymAutoCleanup) == "function" then
	pcall(genv.__ZDayGymAutoCleanup)
	genv.__ZDayGymAutoCleanup = nil
end
if type(genv.__NewsoyesHubCleanup) == "function" then
	pcall(genv.__NewsoyesHubCleanup)
	genv.__NewsoyesHubCleanup = nil
end

-- โหลด WindUI (เวอร์ชันล่าสุด)
local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()

-- สถานะการทำงานของ Newsoyes Hub
local running = true
local autoClickEnabled = true
local autoRebirthEnabled = true
local rebirthNotifyEnabled = true
local clicksPerSecond = 8
local lastRebirthAttempt = 0
local REBIRTH_COOLDOWN = 1.0

local startRebirths = (LocalPlayer:GetAttribute("Rebirths") :: number?) or 0
local curlTimestamps: { number } = {}
local connections: { RBXScriptConnection } = {}
local Window: any = nil

local function isAlive(): boolean
	if not running then
		return false
	end
	if type(liveState) == "table" and type(liveState.alive) == "function" then
		return liveState.alive()
	end
	return true
end

local function trackConnection(conn: RBXScriptConnection)
	table.insert(connections, conn)
end

local function cleanup(destroyWindow: boolean?)
	if not running then
		return
	end
	running = false

	for _, conn in ipairs(connections) do
		if conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(connections)

	if destroyWindow ~= false and Window and not Window.Destroyed then
		pcall(function()
			Window:Destroy()
		end)
	end
end

genv.__NewsoyesHubCleanup = function()
	cleanup(true)
end

if type(liveState) == "table" and type(liveState.onCleanup) == "function" then
	liveState.onCleanup(function()
		cleanup(true)
	end)
end

-- ฟังก์ชันช่วยจัดรูปแบบตัวเลขและอ่านค่าจากเกม
local SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp" }

local function formatNumber(n: number): string
	local v = math.floor(n)
	if v < 1000 then
		return tostring(v)
	end
	local tier = math.clamp(math.floor(math.log10(v) / 3), 1, #SUFFIXES)
	local scaled = v / (10 ^ (tier * 3))
	return string.format("%.2f%s", scaled, SUFFIXES[tier])
end

local function isCurling(): boolean
	local character = LocalPlayer.Character
	return character ~= nil and character:GetAttribute("Curling") == true
end

local function getStats()
	local strength = (LocalPlayer:GetAttribute("Strength") :: number?) or 0
	local strengthLevel = (LocalPlayer:GetAttribute("StrengthLevel") :: number?) or Strength.level(strength)
	local rebirthAt = (LocalPlayer:GetAttribute("RebirthAt") :: number?) or Strength.First
	local rebirths = (LocalPlayer:GetAttribute("Rebirths") :: number?) or 0
	local skillPoints = (LocalPlayer:GetAttribute("SkillPoints") :: number?) or 0
	local operatorLevel = (LocalPlayer:GetAttribute("Level") :: number?) or 1
	local maxRebirths = Strength.MaxRebirths or 130
	local canRebirth = strengthLevel >= rebirthAt and Strength.canRebirth(rebirths)

	return {
		strength = strength,
		strengthLevel = strengthLevel,
		rebirthAt = rebirthAt,
		rebirths = rebirths,
		skillPoints = skillPoints,
		operatorLevel = operatorLevel,
		maxRebirths = maxRebirths,
		canRebirth = canRebirth,
		curling = isCurling(),
	}
end

local function getCurlsPerSec(): number
	local now = os.clock()
	while curlTimestamps[1] and (now - curlTimestamps[1] > 5) do
		table.remove(curlTimestamps, 1)
	end
	return #curlTimestamps / 5
end

-- สร้างหน้าต่าง WindUI ในนามทีม Newsoyes
Window = WindUI:CreateWindow({
	Title = "Newsoyes Hub",
	Author = "Team Newsoyes",
	Icon = "crown",
	Folder = "NewsoyesHub",
	Size = UDim2.fromOffset(600, 420),
	MinSize = Vector2.new(500, 340),
	MaxSize = Vector2.new(820, 560),
	Transparent = true,
	Theme = "Midnight",
	Resizable = true,
	SideBarWidth = 168,
	HideSearchBar = true,
	ScrollBarEnabled = false,
	ToggleKey = Enum.KeyCode.RightControl,
	Topbar = {
		Height = 48,
		ButtonsType = "Mac",
	},
	User = {
		Enabled = true,
		Anonymous = false,
	},
	OpenButton = {
		Title = "Newsoyes",
		Icon = "crown",
		CornerRadius = UDim.new(0, 14),
		StrokeThickness = 2,
		Color = ColorSequence.new(
			Color3.fromHex("#00E5FF"),
			Color3.fromHex("#7C4DFF")
		),
		OnlyMobile = false,
		Enabled = true,
		Draggable = true,
	},
})

Window:OnDestroy(function()
	cleanup(false)
end)

-- แท็กด้านบนหน้าต่าง
Window:Tag({
	Title = "v1.0",
	Icon = "sparkles",
	Color = Color3.fromHex("#7C4DFF"),
})

local StatusTag = Window:Tag({
	Title = "ACTIVE",
	Icon = "activity",
	Color = Color3.fromHex("#22C55E"),
})

-- ============================================================
--  TAB 1: Gym Farm
-- ============================================================
local GymTab = Window:Tab({
	Title = "Gym Farm",
	Icon = "dumbbell",
})

local LiveStatsParagraph = GymTab:Paragraph({
	Title = "สถานะการฝึกแบบสด (Live Stats)",
	Desc = "กำลังโหลดข้อมูลจากเกม...",
})

GymTab:Section({
	Title = "ระบบอัตโนมัติ (Automation)",
})

GymTab:Toggle({
	Title = "Auto Click (Gym)",
	Desc = "คลิกเร่งยกน้ำหนักอัตโนมัติขณะอยู่บนเสื่อ (ไม่แย่งเมาส์ พับจอได้)",
	Icon = "zap",
	Value = autoClickEnabled,
	Callback = function(state: boolean)
		autoClickEnabled = state
		WindUI:Notify({
			Title = "Newsoyes Hub",
			Content = if state then "เปิดใช้งาน Auto Click แล้ว" else "ปิด Auto Click ชั่วคราว",
			Icon = "zap",
			Duration = 2.5,
		})
	end,
})

GymTab:Toggle({
	Title = "Auto Rebirth",
	Desc = "รีเบิร์ดให้อัตโนมัติทันทีที่เลเวลกล้ามถึงเป้าหมาย",
	Icon = "refresh-cw",
	Value = autoRebirthEnabled,
	Callback = function(state: boolean)
		autoRebirthEnabled = state
		WindUI:Notify({
			Title = "Newsoyes Hub",
			Content = if state then "เปิดใช้งาน Auto Rebirth แล้ว" else "ปิด Auto Rebirth ชั่วคราว",
			Icon = "refresh-cw",
			Duration = 2.5,
		})
	end,
})

GymTab:Slider({
	Title = "ความเร็วการคลิก (Clicks / Sec)",
	Desc = "เซิร์ฟเวอร์รับผลสูงสุด 6 ครั้ง/วิ (แนะนำ 7-8 เพื่อให้เต็มสปีดเสมอ)",
	Value = {
		Min = 1,
		Max = 10,
		Default = clicksPerSecond,
	},
	Step = 1,
	Callback = function(value: number)
		clicksPerSecond = math.clamp(value, 1, 10)
	end,
})

GymTab:Section({
	Title = "คำสั่งด่วน (Quick Actions)",
})

local function tryRebirth(manual: boolean?): boolean
	if not isAlive() then
		return false
	end
	if not manual and not autoRebirthEnabled then
		return false
	end

	local stats = getStats()
	if not stats.canRebirth then
		if manual then
			local remaining = math.max(0, stats.rebirthAt - stats.strengthLevel)
			local msg = if stats.rebirths >= stats.maxRebirths
				then "คุณรีเบิร์ดครบสูงสุดแล้ว (" .. tostring(stats.maxRebirths) .. " รอบ)"
				else string.format("ยังไม่ถึงเป้า! เหลืออีก %d เลเวล (ตอนนี้ Lv.%d / %d)", remaining, stats.strengthLevel, stats.rebirthAt)
			WindUI:Notify({
				Title = "Rebirth ยังไม่พร้อม",
				Content = msg,
				Icon = "info",
				Duration = 3,
			})
		end
		return false
	end

	local now = os.clock()
	if not manual and (now - lastRebirthAttempt < REBIRTH_COOLDOWN) then
		return false
	end

	lastRebirthAttempt = now
	GymRemote:FireServer("Rebirth")

	local nextRebirth = stats.rebirths + 1
	print(string.format("[Newsoyes Hub] Rebirth -> ครั้งที่ %d", nextRebirth))

	if rebirthNotifyEnabled or manual then
		WindUI:Notify({
			Title = "Newsoyes  •  Rebirth สำเร็จ!",
			Content = string.format("รีเบิร์ดครั้งที่ %d แล้ว (+%d Skill Points)", nextRebirth, Strength.RebirthPoints or 3),
			Icon = "sparkles",
			Duration = 4,
		})
	end
	return true
end

GymTab:Button({
	Title = "Rebirth ตอนนี้เลย",
	Desc = "กดเพื่อส่งคำสั่ง Rebirth ทันทีเมื่อเลเวลกล้ามถึงเป้า",
	Icon = "sparkles",
	Callback = function()
		tryRebirth(true)
	end,
})

GymTab:Button({
	Title = "เช็กสถานะล่าสุด (Notify)",
	Desc = "เด้งแจ้งเตือนสรุป Rebirth, เลเวลกล้าม และ Skill Points",
	Icon = "bar-chart-2",
	Callback = function()
		local s = getStats()
		WindUI:Notify({
			Title = "Newsoyes Stats",
			Content = string.format(
				"Rebirths: %d/%d | Strength Lv: %d/%d | Skill Points: %d",
				s.rebirths,
				s.maxRebirths,
				s.strengthLevel,
				s.rebirthAt,
				s.skillPoints
			),
			Icon = "bar-chart-2",
			Duration = 4,
		})
	end,
})

-- ============================================================
--  TAB 2: Settings
-- ============================================================
local SettingsTab = Window:Tab({
	Title = "Settings",
	Icon = "settings",
})

SettingsTab:Dropdown({
	Title = "เปลี่ยนธีมสี (Theme)",
	Desc = "เลือกโทนสีของหน้าต่าง Newsoyes Hub",
	Values = {
		"Midnight",
		"Dark",
		"Violet",
		"Indigo",
		"Sky",
		"Emerald",
		"Amber",
		"Crimson",
		"Rose",
		"MonokaiPro",
		"Light",
	},
	Value = "Midnight",
	Callback = function(selected: string)
		if type(selected) == "string" then
			pcall(function()
				WindUI:SetTheme(selected)
			end)
		end
	end,
})

SettingsTab:Toggle({
	Title = "แจ้งเตือนทุกครั้งที่ Rebirth",
	Desc = "แสดงป๊อปอัปสวยๆ เมื่อสคริปต์รีเบิร์ดให้สำเร็จ",
	Icon = "bell",
	Value = rebirthNotifyEnabled,
	Callback = function(state: boolean)
		rebirthNotifyEnabled = state
	end,
})

SettingsTab:Keybind({
	Title = "ปุ่มลัดซ่อน / แสดงเมนู",
	Desc = "ค่าเริ่มต้นคือ RightControl (หรือกดปุ่มลอย Newsoyes ก็ได้)",
	Value = "RightControl",
	Callback = function(keyName: string)
		local keyCode = (Enum.KeyCode :: any)[keyName]
		if keyCode then
			Window:SetToggleKey(keyCode)
		end
	end,
})

SettingsTab:Divider()

SettingsTab:Button({
	Title = "หยุดสคริปต์และปิด Newsoyes Hub",
	Desc = "หยุดการทำงานทั้งหมดและปิดหน้าต่างเมนูนี้อย่างสมบูรณ์",
	Icon = "power",
	Callback = function()
		cleanup(true)
	end,
})

-- ============================================================
--  TAB 3: Team Newsoyes
-- ============================================================
local TeamTab = Window:Tab({
	Title = "Newsoyes",
	Icon = "crown",
})

TeamTab:Paragraph({
	Title = "Team Newsoyes  •  Official Script",
	Desc = "สคริปต์เฉพาะของทีม Newsoyes สำหรับ Operation Z-Day\n• ขับเคลื่อนด้วย WindUI รุ่นใหม่ล่าสุด\n• ส่งคำสั่งตรงถึงเซิร์ฟเวอร์ ไม่แย่งเมาส์ พับจอฟาร์มได้\n• กดปุ่ม RightControl หรือปุ่มลอย Newsoyes เพื่อซ่อน/เปิดเมนู",
})

local ProfileParagraph = TeamTab:Paragraph({
	Title = "ข้อมูลผู้เล่น",
	Desc = "กำลังโหลด...",
})

-- เลือกแท็บแรกเป็นค่าเริ่มต้น
pcall(function()
	Window:SelectTab(1)
end)

-- ฟังก์ชันอัปเดตข้อมูลบน GUI แบบสด
local function refreshUI()
	if not isAlive() or not Window or Window.Destroyed then
		return
	end

	local s = getStats()
	local pct = math.clamp((s.strengthLevel / math.max(1, s.rebirthAt)) * 100, 0, 100)
	local gainedRebirths = math.max(0, s.rebirths - startRebirths)
	local curlsPerSec = getCurlsPerSec()

	local trainingState: string
	if not autoClickEnabled and not autoRebirthEnabled then
		trainingState = "หยุดชั่วคราว (ปิดสวิตช์อยู่)"
		pcall(function()
			StatusTag:SetTitle("PAUSED")
			StatusTag:SetColor(Color3.fromHex("#EF4444"))
		end)
	elseif s.curling then
		trainingState = if autoClickEnabled then "กำลังยกน้ำหนัก (Auto Click ทำงานอยู่)" else "กำลังยกน้ำหนัก (ปิด Auto Click)"
		pcall(function()
			StatusTag:SetTitle("ACTIVE")
			StatusTag:SetColor(Color3.fromHex("#22C55E"))
		end)
	else
		trainingState = "รอขึ้นเสื่อ Gym (พร้อมทำงานทันทีเมื่อเริ่มยก)"
		pcall(function()
			StatusTag:SetTitle("STANDBY")
			StatusTag:SetColor(Color3.fromHex("#F59E0B"))
		end)
	end

	pcall(function()
		LiveStatsParagraph:SetDesc(string.format(
			"Rebirths: %d / %d  (+%d รอบในเซสชันนี้)\nStrength Level: %d / %d  (%.1f%%)\nStrength: %s   |   Skill Points: %d\nสถานะ: %s\nความเร็วการยก: %.2f รอบ/วินาที",
			s.rebirths,
			s.maxRebirths,
			gainedRebirths,
			s.strengthLevel,
			s.rebirthAt,
			pct,
			formatNumber(s.strength),
			s.skillPoints,
			trainingState,
			curlsPerSec
		))
	end)

	pcall(function()
		ProfileParagraph:SetDesc(string.format(
			"ผู้เล่น: %s (@%s)\nOperator Level: %d   |   Rebirths: %d\nSkill Points คงเหลือ: %d แต้ม",
			LocalPlayer.DisplayName,
			LocalPlayer.Name,
			s.operatorLevel,
			s.rebirths,
			s.skillPoints
		))
	end)
end

-- ติดตามอีเวนต์จากเกมแบบเรียลไทม์
trackConnection(GymRemote.OnClientEvent:Connect(function(action: any)
	if action == "Curl" then
		table.insert(curlTimestamps, os.clock())
	end
end))

trackConnection(LocalPlayer:GetAttributeChangedSignal("StrengthLevel"):Connect(function()
	tryRebirth(false)
end))

trackConnection(LocalPlayer:GetAttributeChangedSignal("RebirthAt"):Connect(function()
	tryRebirth(false)
end))

trackConnection(LocalPlayer:GetAttributeChangedSignal("Rebirths"):Connect(function()
	refreshUI()
end))

-- ลูป Auto-Click & Auto-Rebirth
task.spawn(function()
	while isAlive() do
		local didRebirth = tryRebirth(false)
		if not didRebirth and autoClickEnabled and isCurling() then
			local stats = getStats()
			if not stats.canRebirth then
				GymRemote:FireServer("Click")
			end
		end
		task.wait(1 / math.max(1, clicksPerSecond))
	end
end)

-- ลูปอัปเดตหน้าจอ Live Stats ทุก 0.5 วินาที
task.spawn(function()
	while isAlive() do
		refreshUI()
		task.wait(0.5)
	end
end)

WindUI:Notify({
	Title = "Newsoyes Hub พร้อมใช้งาน!",
	Content = "Auto Click & Auto Rebirth เปิดทำงานแล้ว (กด RightCtrl เพื่อซ่อน/เปิดเมนู)",
	Icon = "crown",
	Duration = 4,
})
print("[Newsoyes Hub] โหลดสำเร็จโดยทีม Newsoyes!")
