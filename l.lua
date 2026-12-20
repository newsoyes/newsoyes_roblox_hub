-- ============================================================
--  Newsoyes Hub | Short 1-Line Instant Cloud Loader (Smart SHA)
--  Team: Newsoyes
--  1-Line Run Command:
--    loadstring(game:HttpGet("https://raw.githubusercontent.com/newsoyes/newsoyes_roblox_hub/main/l.lua"))()
-- ============================================================

local REPO = "newsoyes/newsoyes_roblox_hub"
local BRANCH = "main"

local HttpService = game:GetService("HttpService")
local CACHE_DIR = "NewsoyesHub"
local BUNDLE_FILE = CACHE_DIR .. "/autoload_bundle.luau"
local SHA_FILE = CACHE_DIR .. "/last_seen_sha.txt"
local VER_FILE = CACHE_DIR .. "/last_seen_version.txt"

local canFS = type(isfile) == "function" and type(readfile) == "function" and type(writefile) == "function"
local forceRefresh = type(getgenv) == "function" and getgenv().__NewsoyesForceRefresh == true
if forceRefresh and type(getgenv) == "function" then
	getgenv().__NewsoyesForceRefresh = nil
end

local function ensureDir()
	if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder(CACHE_DIR) then
		pcall(makefolder, CACHE_DIR)
	end
end

local function httpGet(url: string): (boolean, string)
	local ok, res = pcall(function()
		return game:HttpGet(url)
	end)
	if ok and type(res) == "string" and #res > 0 then
		return true, res
	end
	return false, tostring(res)
end

-- 1) Fetch exact latest commit SHA via lightweight GitHub Git Ref API (~350 bytes, bypasses 5-min Raw CDN cache)
local latestSha: string? = nil
local okRef, rawRef = httpGet(string.format("https://api.github.com/repos/%s/git/ref/heads/%s?t=%d", REPO, BRANCH, os.time()))
if okRef then
	local okDec, data = pcall(HttpService.JSONDecode, HttpService, rawRef)
	if okDec and type(data) == "table" and type(data.object) == "table" and type(data.object.sha) == "string" and #data.object.sha >= 7 then
		latestSha = data.object.sha
	end
end

-- 2) If local cached bundle already matches latest GitHub SHA, boot immediately (0 KB download)
local bundleSrc: string? = nil
local cachedSha = (canFS and isfile(SHA_FILE)) and readfile(SHA_FILE) or ""
if not forceRefresh and latestSha and cachedSha == latestSha and canFS and isfile(BUNDLE_FILE) then
	local cached = readfile(BUNDLE_FILE)
	if type(cached) == "string" and #cached > 1000 then
		bundleSrc = cached
		print(string.format("[Newsoyes Cloud] ใช้แคชล่าสุดตรง GitHub [%s] (เปิดทันที)", string.sub(latestSha, 1, 7)))
	end
end

-- 3) Otherwise download pinned to exact SHA (0-second CDN lag) or cache-busted main branch
if not bundleSrc then
	local ref = latestSha or BRANCH
	local base = string.format("https://raw.githubusercontent.com/%s/%s", REPO, ref)
	local bust = latestSha and "" or ("?t=" .. tostring(os.time()))

	local okBundle, fetched = httpGet(base .. "/dist/NewsoyesHub.luau" .. bust)
	if okBundle and #fetched > 1000 then
		bundleSrc = fetched

		-- Optional manifest check for version/game-count notice
		local latestVer = "latest"
		local gamesCount = 0
		local okMan, rawMan = httpGet(base .. "/manifest.json" .. bust)
		if okMan then
			local okJ, man = pcall(HttpService.JSONDecode, HttpService, rawMan)
			if okJ and type(man) == "table" then
				latestVer = tostring(man.version or "latest")
				if type(man.games) == "table" then
					gamesCount = #man.games
				end
			end
		end

		if canFS then
			pcall(function()
				ensureDir()
				writefile(BUNDLE_FILE, fetched)
				if latestSha then
					writefile(SHA_FILE, latestSha)
				end
				writefile(VER_FILE, latestVer)
			end)
		end

		local shaTag = latestSha and string.sub(latestSha, 1, 7) or "main"
		print(string.format("[Newsoyes Cloud] โหลดเวอร์ชันล่าสุด v%s (%d เกม) [%s] สำเร็จ!", latestVer, gamesCount, shaTag))
	elseif canFS and isfile(BUNDLE_FILE) then
		local fallback = readfile(BUNDLE_FILE)
		if type(fallback) == "string" and #fallback > 1000 then
			bundleSrc = fallback
			warn("[Newsoyes Cloud] ดาวน์โหลดจาก GitHub ไม่สำเร็จ — ใช้ไฟล์แคชในเครื่องแทน")
		end
	end
end

if not bundleSrc then
	error("[Newsoyes Cloud] ไม่สามารถโหลด NewsoyesHub.luau จาก GitHub หรือแคชในเครื่องได้")
end

local fn, compileErr = loadstring(bundleSrc, "@NewsoyesHub_Cloud")
if not fn then
	error("[Newsoyes Cloud] Compile error: " .. tostring(compileErr))
end
fn()
