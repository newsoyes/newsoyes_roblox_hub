-- Operation Z-Day: Gym Auto-Click & Auto-Rebirth
-- กด F6 เพื่อ เปิด/ปิด การทำงาน (สามารถพับจอหรือใช้เมาส์ทำอย่างอื่นได้ตามปกติ)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GymRemote = Remotes:WaitForChild("Gym") :: RemoteEvent

local StrengthModule = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Strength")
local Strength = require(StrengthModule) :: any

local CLICK_INTERVAL = 0.12 -- ~8.3 ครั้ง/วินาที (เซิร์ฟเวอร์จำกัดผลสูงสุด 6 ครั้ง/วินาที)
local REBIRTH_COOLDOWN = 1.0
local TOGGLE_KEY = Enum.KeyCode.F6

local enabled = true
local running = true
local lastRebirthAttempt = 0
local connections: { RBXScriptConnection } = {}

local function notify(title: string, text: string, duration: number?)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = title,
			Text = text,
			Duration = duration or 3,
		})
	end)
end

local function cleanup()
	running = false
	for _, conn in ipairs(connections) do
		if conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(connections)
end

-- รองรับทั้งการรันผ่าน MCP live-reload (STATE) และการกด Execute เองซ้ำใน Real
local env = getfenv()
local liveState = rawget(env, "STATE")
local genv = getgenv()

if type(genv.__ZDayGymAutoCleanup) == "function" then
	pcall(genv.__ZDayGymAutoCleanup)
end
genv.__ZDayGymAutoCleanup = cleanup

if type(liveState) == "table" and type(liveState.onCleanup) == "function" then
	liveState.onCleanup(cleanup)
end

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

local function isCurling(): boolean
	local character = LocalPlayer.Character
	return character ~= nil and character:GetAttribute("Curling") == true
end

local function canRebirthNow(): boolean
	local strength = (LocalPlayer:GetAttribute("Strength") :: number?) or 0
	local strengthLevel = (LocalPlayer:GetAttribute("StrengthLevel") :: number?) or Strength.level(strength)
	local rebirthAt = (LocalPlayer:GetAttribute("RebirthAt") :: number?) or Strength.First
	local rebirths = (LocalPlayer:GetAttribute("Rebirths") :: number?) or 0

	return strengthLevel >= rebirthAt and Strength.canRebirth(rebirths)
end

local function tryRebirth(): boolean
	if not enabled or not isAlive() then
		return false
	end
	if not canRebirthNow() then
		return false
	end

	local now = os.clock()
	if now - lastRebirthAttempt < REBIRTH_COOLDOWN then
		return false
	end

	lastRebirthAttempt = now
	GymRemote:FireServer("Rebirth")
	local nextRebirth = ((LocalPlayer:GetAttribute("Rebirths") :: number?) or 0) + 1
	print(string.format("[GymAuto] ส่งคำสั่ง Rebirth -> ครั้งที่ %d", nextRebirth))
	return true
end

-- ตรวจทันทีที่เลเวลกล้ามหรือเป้า Rebirth เปลี่ยน
trackConnection(LocalPlayer:GetAttributeChangedSignal("StrengthLevel"):Connect(function()
	tryRebirth()
end))

trackConnection(LocalPlayer:GetAttributeChangedSignal("RebirthAt"):Connect(function()
	tryRebirth()
end))

-- กด F6 เพื่อ เปิด/ปิด สคริปต์
trackConnection(UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == TOGGLE_KEY then
		enabled = not enabled
		local status = if enabled then "เปิดใช้งาน (ON)" else "หยุดชั่วคราว (OFF)"
		print("[GymAuto] " .. status)
		notify("Gym Auto", status .. "  (กด F6 เพื่อสลับ)", 2.5)
	end
end))

-- ลูปหลักสำหรับ Auto-Click + Auto-Rebirth
task.spawn(function()
	print("[GymAuto] เริ่มทำงานแล้ว (กด F6 เพื่อเปิด/ปิด)")
	notify("Gym Auto", "เริ่มทำงานแล้ว! กด F6 เพื่อเปิด/ปิด", 3.5)

	while isAlive() do
		if enabled then
			local didRebirth = tryRebirth()
			if not didRebirth and isCurling() and not canRebirthNow() then
				GymRemote:FireServer("Click")
			end
		end
		task.wait(CLICK_INTERVAL)
	end

	print("[GymAuto] หยุดการทำงานแล้ว")
end)
