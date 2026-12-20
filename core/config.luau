-- Newsoyes Hub | Multi-Profile JSON Config & Teleport Persistence Manager
-- โครงสร้างโฟลเดอร์ใน Executor Workspace:
--   NewsoyesHub/global.json
--   NewsoyesHub/configs/<gameId>/<profileName>.json
--   NewsoyesHub/autoload_bundle.luau

local HttpService = game:GetService("HttpService")

local Config = {}

-- Capture getgenv() once per module load (Real notes-getgenv-identity safe)
local sharedGenv: { [string]: any } = if type(getgenv) == "function" then getgenv() else {}

local ROOT_DIR = "NewsoyesHub"
local CONFIGS_DIR = ROOT_DIR .. "/configs"
local GLOBAL_FILE = ROOT_DIR .. "/global.json"
local AUTOLOAD_BUNDLE_FILE = ROOT_DIR .. "/autoload_bundle.luau"

local hasFS = type(writefile) == "function"
	and type(readfile) == "function"
	and type(isfile) == "function"
	and type(isfolder) == "function"
	and type(makefolder) == "function"

local function ensureDir(path: string)
	if not hasFS then
		return
	end
	pcall(function()
		if not isfolder(path) then
			makefolder(path)
		end
	end)
end

local function sanitizeName(name: string): string
	local cleaned = string.gsub(name or "", "[^%w_%-%s]", "")
	cleaned = string.gsub(cleaned, "^%s*(.-)%s*$", "%1")
	if cleaned == "" then
		return "Default"
	end
	return string.sub(cleaned, 1, 32)
end

local function deepCopy(tbl: any): any
	if type(tbl) ~= "table" then
		return tbl
	end
	local copy = {}
	for k, v in pairs(tbl) do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function mergeDefaults(defaults: { [string]: any }, loaded: { [string]: any }?): { [string]: any }
	local out = deepCopy(defaults)
	if type(loaded) == "table" then
		for k, v in pairs(loaded) do
			if type(v) == "table" and type(out[k]) == "table" then
				out[k] = mergeDefaults(out[k], v)
			else
				out[k] = v
			end
		end
	end
	return out
end

local GLOBAL_DEFAULTS = {
	language = "TH",
	theme = "Newsoyes Cyber",
	toggleKey = "RightControl",
	autoTeleport = true,
	watermarkEnabled = true,
	watermarkPosition = "TopRight",
	crosshairEnabled = false,
	webhookUrl = "",
	webhookEnabled = false,
	webhookRebirthEvery = 1,
	webhookHourly = true,
	webhookLoot = true,
	webhookMission = true,
	companionEnabled = true,
	companionUrl = "ws://127.0.0.1:8765",
	autoLoadGames = {} :: { [string]: boolean },
	activeProfiles = {} :: { [string]: string },
}

local cachedGlobal: { [string]: any }? = nil

function Config.HasFilesystem(): boolean
	return hasFS
end

function Config.LoadGlobal(): { [string]: any }
	if cachedGlobal then
		return cachedGlobal
	end
	ensureDir(ROOT_DIR)
	ensureDir(CONFIGS_DIR)

	local loaded: { [string]: any }? = nil
	if hasFS and isfile(GLOBAL_FILE) then
		local ok, raw = pcall(readfile, GLOBAL_FILE)
		if ok and type(raw) == "string" and raw ~= "" then
			local decOk, decoded = pcall(function()
				return HttpService:JSONDecode(raw)
			end)
			if decOk and type(decoded) == "table" then
				loaded = decoded
			end
		end
	end

	local merged = mergeDefaults(GLOBAL_DEFAULTS, loaded)
	cachedGlobal = merged
	return merged
end

function Config.SaveGlobal()
	if not hasFS or not cachedGlobal then
		return
	end
	ensureDir(ROOT_DIR)
	pcall(function()
		local encoded = HttpService:JSONEncode(cachedGlobal)
		writefile(GLOBAL_FILE, encoded)
	end)
end

function Config.GetActiveProfileName(gameId: string): string
	local g = Config.LoadGlobal()
	local name = g.activeProfiles[gameId]
	if type(name) == "string" and name ~= "" then
		return sanitizeName(name)
	end
	return "Default"
end

function Config.SetActiveProfileName(gameId: string, profileName: string)
	local g = Config.LoadGlobal()
	g.activeProfiles[gameId] = sanitizeName(profileName)
	Config.SaveGlobal()
end

function Config.ListProfiles(gameId: string): { string }
	local profiles = { "Default" }
	local seen: { [string]: boolean } = { Default = true }
	if not hasFS or type(listfiles) ~= "function" then
		return profiles
	end

	local dir = CONFIGS_DIR .. "/" .. gameId
	ensureDir(CONFIGS_DIR)
	ensureDir(dir)

	local ok, files = pcall(listfiles, dir)
	if ok and type(files) == "table" then
		for _, fullPath in ipairs(files) do
			local fileName = string.match(fullPath, "([^/\\]+)%.json$")
			if fileName and fileName ~= "" and not seen[fileName] then
				seen[fileName] = true
				table.insert(profiles, fileName)
			end
		end
	end
	table.sort(profiles, function(a, b)
		if a == "Default" then
			return true
		end
		if b == "Default" then
			return false
		end
		return a < b
	end)
	return profiles
end

function Config.LoadProfile(gameId: string, profileName: string, defaults: { [string]: any }): { [string]: any }
	local cleanName = sanitizeName(profileName)
	local dir = CONFIGS_DIR .. "/" .. gameId
	local path = dir .. "/" .. cleanName .. ".json"

	ensureDir(CONFIGS_DIR)
	ensureDir(dir)

	local loaded: { [string]: any }? = nil
	if hasFS and isfile(path) then
		local ok, raw = pcall(readfile, path)
		if ok and type(raw) == "string" and raw ~= "" then
			local decOk, decoded = pcall(function()
				return HttpService:JSONDecode(raw)
			end)
			if decOk and type(decoded) == "table" then
				loaded = decoded
			end
		end
	end
	return mergeDefaults(defaults, loaded)
end

function Config.SaveProfile(gameId: string, profileName: string, data: { [string]: any }): boolean
	if not hasFS then
		return false
	end
	local cleanName = sanitizeName(profileName)
	local dir = CONFIGS_DIR .. "/" .. gameId
	local path = dir .. "/" .. cleanName .. ".json"

	ensureDir(CONFIGS_DIR)
	ensureDir(dir)

	local ok = pcall(function()
		writefile(path, HttpService:JSONEncode(data))
	end)
	return ok
end

function Config.DeleteProfile(gameId: string, profileName: string): boolean
	local cleanName = sanitizeName(profileName)
	if cleanName == "Default" then
		return false
	end
	if not hasFS or type(delfile) ~= "function" then
		return false
	end
	local path = CONFIGS_DIR .. "/" .. gameId .. "/" .. cleanName .. ".json"
	if isfile(path) then
		return pcall(delfile, path)
	end
	return false
end

-- Export / Import Config Share Code (NEWSOYES:<base64>) สำหรับแชร์ค่าตั้งค่าในทีม
local function b64Encode(str: string): string?
	local ok, res
	if type(crypt) == "table" then
		if type(crypt.base64_encode) == "function" then
			ok, res = pcall(crypt.base64_encode, str)
			if ok and type(res) == "string" then
				return res
			end
		elseif type(crypt.base64encode) == "function" then
			ok, res = pcall(crypt.base64encode, str)
			if ok and type(res) == "string" then
				return res
			end
		end
	end
	if type(base64_encode) == "function" then
		ok, res = pcall(base64_encode, str)
		if ok and type(res) == "string" then
			return res
		end
	end
	if type(base64) == "table" and type(base64.encode) == "function" then
		ok, res = pcall(base64.encode, str)
		if ok and type(res) == "string" then
			return res
		end
	end
	return nil
end

local function b64Decode(str: string): string?
	local ok, res
	if type(crypt) == "table" then
		if type(crypt.base64_decode) == "function" then
			ok, res = pcall(crypt.base64_decode, str)
			if ok and type(res) == "string" then
				return res
			end
		elseif type(crypt.base64decode) == "function" then
			ok, res = pcall(crypt.base64decode, str)
			if ok and type(res) == "string" then
				return res
			end
		end
	end
	if type(base64_decode) == "function" then
		ok, res = pcall(base64_decode, str)
		if ok and type(res) == "string" then
			return res
		end
	end
	if type(base64) == "table" and type(base64.decode) == "function" then
		ok, res = pcall(base64.decode, str)
		if ok and type(res) == "string" then
			return res
		end
	end
	return nil
end

function Config.ExportShareCode(gameId: string, data: { [string]: any }): (boolean, string)
	local ok, json = pcall(function()
		return HttpService:JSONEncode({
			g = gameId,
			v = 3,
			d = data,
		})
	end)
	if not ok or type(json) ~= "string" then
		return false, "JSON encode failed"
	end
	local enc = b64Encode(json)
	if not enc then
		return false, "Base64 API unavailable"
	end
	return true, "NEWSOYES:" .. enc
end

function Config.ImportShareCode(code: string, expectedGameId: string, defaults: { [string]: any }): (boolean, any)
	local trimmed = string.gsub(code or "", "^%s*(.-)%s*$", "%1")
	if string.sub(trimmed, 1, 9) ~= "NEWSOYES:" then
		return false, "โค้ดไม่ถูกต้อง (ต้องขึ้นต้นด้วย NEWSOYES:)"
	end
	local body = string.sub(trimmed, 10)
	local decOk, raw = pcall(b64Decode, body)
	if not decOk or type(raw) ~= "string" or raw == "" then
		return false, "ถอดรหัส Base64 ไม่สำเร็จ"
	end
	local jsonOk, decoded = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not jsonOk or type(decoded) ~= "table" or type(decoded.d) ~= "table" then
		return false, "โครงสร้าง Config ไม่ถูกต้อง"
	end
	if decoded.g ~= expectedGameId then
		return false, "โค้ดนี้เป็นของเกม '" .. tostring(decoded.g) .. "' ไม่ตรงกับเกมปัจจุบัน"
	end
	return true, mergeDefaults(defaults, decoded.d)
end

-- สร้าง Debounced Auto-Saver เพื่อไม่ให้เขียนไฟล์ถี่เกินไปตอนลาก Slider
function Config.CreateAutoSaver(gameId: string, getProfileName: () -> string, getData: () -> { [string]: any })
	local token = 0
	return function()
		token += 1
		local myToken = token
		task.delay(0.45, function()
			if myToken ~= token then
				return
			end
			Config.SaveProfile(gameId, getProfileName(), getData())
		end)
	end
end

-- บันทึก Bundle ไว้สำหรับ queue_on_teleport เวลาวาร์ปข้ามเซิร์ฟเวอร์ (เช่น HQ <-> Missions)
function Config.CacheBundleSource(sourceCode: string)
	if not hasFS or type(sourceCode) ~= "string" or #sourceCode < 100 then
		return
	end
	ensureDir(ROOT_DIR)
	pcall(writefile, AUTOLOAD_BUNDLE_FILE, sourceCode)
end

function Config.ClearTeleportQueue()
	sharedGenv.__NewsoyesTeleportQueued = false
	sharedGenv.__NewsoyesTeleportGameId = nil
	local clearFn = clear_teleport_queue or clearteleportqueue or clear_tp_queue
	if type(clearFn) == "function" then
		pcall(clearFn)
	end
end

function Config.ArmTeleportQueue(forceGameId: string?)
	local g = Config.LoadGlobal()
	if not g.autoTeleport then
		Config.ClearTeleportQueue()
		return
	end
	local queueFn = queue_on_teleport or queueonteleport
	if type(queueFn) ~= "function" then
		return
	end

	local targetTag = if type(forceGameId) == "string" and forceGameId ~= "" then forceGameId else "__LAUNCHER__"
	if sharedGenv.__NewsoyesTeleportQueued and sharedGenv.__NewsoyesTeleportGameId == targetTag then
		return
	end
	if sharedGenv.__NewsoyesTeleportQueued then
		Config.ClearTeleportQueue()
	end
	sharedGenv.__NewsoyesTeleportQueued = true
	sharedGenv.__NewsoyesTeleportGameId = targetTag

	local overrideLine = if type(forceGameId) == "string" and forceGameId ~= ""
		then string.format('getgenv().__NewsoyesForceGameId = %q\n', forceGameId)
		else ""

	local payload = overrideLine
		.. 'task.spawn(function()\n'
		.. '  pcall(function()\n'
		.. '    if not game:IsLoaded() then game.Loaded:Wait() end\n'
		.. '    local plrs = game:GetService("Players")\n'
		.. '    local t0 = os.clock()\n'
		.. '    while not plrs.LocalPlayer and (os.clock() - t0) < 10 do task.wait(0.1) end\n'
		.. '    task.wait(2.4)\n'
		.. string.format('    if type(isfile) == "function" and isfile(%q) then\n', AUTOLOAD_BUNDLE_FILE)
		.. '      local fn = nil\n'
		.. string.format('      if type(readfile) == "function" and type(loadstring) == "function" then\n        local src = readfile(%q)\n        if type(src) == "string" and #src > 100 then fn = loadstring(src, "@NewsoyesAutoload") end\n      elseif type(loadfile) == "function" then\n        fn = loadfile(%q)\n      end\n', AUTOLOAD_BUNDLE_FILE, AUTOLOAD_BUNDLE_FILE)
		.. '      if type(fn) == "function" then fn() end\n'
		.. '    end\n'
		.. '  end)\n'
		.. 'end)\n'

	pcall(queueFn, payload)
end

return Config
