-- Newsoyes Hub v3.0 | Discord Webhook Embed Reporter
-- ส่งรายงาน Rebirth, รายงานฟาร์มรายชั่วโมง, Mythic/Crate Loot, และสรุปจบด่านเข้า Discord

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local Webhook = {}
Webhook.Version = "3.10.0"

local lastSentAt = 0
local MIN_INTERVAL = 1.2

local function getRequestFn(): ((any) -> any)?
	if type(request) == "function" then
		return request
	end
	if type(http_request) == "function" then
		return http_request
	end
	if type(http) == "table" and type(http.request) == "function" then
		return http.request
	end
	return nil
end

function Webhook.IsValidUrl(url: string?): boolean
	if type(url) ~= "string" then
		return false
	end
	local trimmed = string.gsub(url, "^%s*(.-)%s*$", "%1")
	return string.match(trimmed, "^https://discord%.com/api/webhooks/") ~= nil
		or string.match(trimmed, "^https://discordapp%.com/api/webhooks/") ~= nil
		or string.match(trimmed, "^https://ptb%.discord%.com/api/webhooks/") ~= nil
		or string.match(trimmed, "^https://canary%.discord%.com/api/webhooks/") ~= nil
end

function Webhook.SendEmbed(url: string, embed: {
	title: string,
	description: string?,
	color: number?,
	fields: { { name: string, value: string, inline: boolean? } }?,
}): (boolean, string)
	if not Webhook.IsValidUrl(url) then
		return false, "Invalid Discord Webhook URL"
	end
	local reqFn = getRequestFn()
	if not reqFn then
		return false, "Executor does not provide request()"
	end

	local now = os.clock()
	if now - lastSentAt < MIN_INTERVAL then
		task.wait(MIN_INTERVAL - (now - lastSentAt))
	end
	lastSentAt = os.clock()

	local lp = Players.LocalPlayer
	local payload = {
		username = "Newsoyes Hub",
		embeds = {
			{
				title = embed.title,
				description = embed.description or "",
				color = embed.color or 0x00E5FF,
				fields = embed.fields or {},
				footer = {
					text = string.format(
						"Team Newsoyes  •  Newsoyes Hub v%s  •  %s",
						tostring(Webhook.Version or "3.10.0"),
						if lp then lp.DisplayName else "Player"
					),
				},
				timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
			},
		},
	}

	local ok, resp = pcall(function()
		return reqFn({
			Url = string.gsub(url, "^%s*(.-)%s*$", "%1"),
			Method = "POST",
			Headers = {
				["Content-Type"] = "application/json",
			},
			Body = HttpService:JSONEncode(payload),
		})
	end)

	if not ok then
		return false, tostring(resp)
	end
	if type(resp) == "table" then
		local code = resp.StatusCode or resp.status_code or 0
		if code >= 200 and code < 300 then
			return true, "HTTP " .. tostring(code)
		end
		return false, "HTTP " .. tostring(code)
	end
	return true, "Sent"
end

function Webhook.SendAsync(url: string, embed: any)
	if not Webhook.IsValidUrl(url) then
		return
	end
	task.spawn(function()
		Webhook.SendEmbed(url, embed)
	end)
end

function Webhook.SendTest(url: string): (boolean, string)
	local lp = Players.LocalPlayer
	return Webhook.SendEmbed(url, {
		title = "👑 Newsoyes Hub v" .. tostring(Webhook.Version or "3.10.0") .. " — Webhook Connected!",
		description = "เชื่อมต่อ Discord Webhook สำเร็จแล้ว ระบบพร้อมส่งรายงานการฟาร์มและแจ้งเตือนแบบเรียลไทม์ครับ",
		color = 0x00E5FF,
		fields = {
			{ name = "Player", value = if lp then (lp.DisplayName .. " (@" .. lp.Name .. ")") else "-", inline = true },
			{ name = "PlaceId", value = tostring(game.PlaceId), inline = true },
			{ name = "Team", value = "Team Newsoyes", inline = true },
		},
	})
end

function Webhook.SendRebirth(url: string, info: {
	rebirths: number,
	maxRebirths: number,
	skillPoints: number,
	nextTarget: number,
	sessionGained: number,
})
	Webhook.SendAsync(url, {
		title = string.format("⚡ Rebirth #%d สำเร็จ!", info.rebirths),
		description = "Operation Z-Day — Gym Auto-Rebirth โดย Team Newsoyes",
		color = 0x7C4DFF,
		fields = {
			{ name = "Rebirths", value = string.format("%d / %d (+%d รอบ)", info.rebirths, info.maxRebirths, info.sessionGained), inline = true },
			{ name = "Skill Points", value = tostring(info.skillPoints), inline = true },
			{ name = "เป้าถัดไป", value = "Lv. " .. tostring(info.nextTarget), inline = true },
		},
	})
end

function Webhook.SendHourlySummary(url: string, info: {
	gameName: string,
	rebirths: number,
	sessionRebirths: number,
	strengthLevel: number,
	rebirthAt: number,
	credits: string,
	bells: string,
	uptimeStr: string,
})
	Webhook.SendAsync(url, {
		title = "📊 รายงานสรุปการฟาร์มประจำชั่วโมง",
		description = info.gameName .. " — รายงานอัตโนมัติจาก Newsoyes Hub",
		color = 0x22C55E,
		fields = {
			{ name = "Rebirths", value = string.format("%d (+%d เซสชันนี้)", info.rebirths, info.sessionRebirths), inline = true },
			{ name = "Strength Lv", value = string.format("%d / %d", info.strengthLevel, info.rebirthAt), inline = true },
			{ name = "Credits / Bells", value = info.credits .. " / " .. info.bells, inline = true },
			{ name = "เวลาฟาร์มสะสม", value = info.uptimeStr, inline = true },
		},
	})
end

function Webhook.SendLootAlert(url: string, title: string, detail: string)
	Webhook.SendAsync(url, {
		title = "🎁 " .. title,
		description = detail,
		color = 0xF5C542,
	})
end

function Webhook.SendMissionSummary(url: string, detail: string)
	Webhook.SendAsync(url, {
		title = "🏆 จบด่าน Mission — Operation Z-Day",
		description = detail,
		color = 0xF97316,
	})
end

function Webhook.SendImplantAlert(url: string, title: string, detail: string)
	Webhook.SendAsync(url, {
		title = "🧬 " .. title,
		description = detail,
		color = 0xFF3670,
	})
end

return Webhook
