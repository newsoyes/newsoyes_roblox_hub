-- Newsoyes Hub v3.0 | Local WebSocket Companion Client
-- เชื่อมต่อแบบเรียลไทม์กับ Newsoyes Web Companion Dashboard (ws://127.0.0.1:8765)
-- หากไม่ได้เปิดเซิร์ฟเวอร์ Dashboard ไว้ จะรอเงียบๆ โดยไม่หน่วงเกมและไม่มี error

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StatsService = game:GetService("Stats")

local Companion = {}

local function getWebSocketConnect(): ((string) -> any)?
	if type(WebSocket) == "table" and type(WebSocket.connect) == "function" then
		return WebSocket.connect
	end
	if type(websocket) == "table" and type(websocket.connect) == "function" then
		return websocket.connect
	end
	return nil
end

function Companion.Attach(maid: any, opts: {
	getEnabled: () -> boolean,
	getUrl: () -> string,
	getTelemetry: () -> { [string]: any },
	onCommand: (string, { [string]: any }) -> (),
	version: string?,
})
	local connectFn = getWebSocketConnect()
	local activeSocket: any = nil
	local socketConns: { RBXScriptConnection } = {}
	local connected = false
	local startClock = os.clock()
	local hubVersion = opts.version or "3.11.0"

	local fpsAccum = 0
	local fpsFrames = 0
	local currentFps = 60

	maid:Connect(RunService.RenderStepped, function(dt: number)
		fpsAccum += dt
		fpsFrames += 1
		if fpsAccum >= 0.5 then
			currentFps = math.floor((fpsFrames / fpsAccum) + 0.5)
			fpsAccum = 0
			fpsFrames = 0
		end
	end)

	local function getPing(): number
		local ok, val = pcall(function()
			local net = StatsService:FindFirstChild("Network")
			local s = net and net:FindFirstChild("ServerStatsItem")
			local p = s and s:FindFirstChild("Data Ping")
			return if p then math.floor((p :: any):GetValue()) else 0
		end)
		return if ok and type(val) == "number" then val else 0
	end

	local function safeSend(tbl: { [string]: any })
		if not connected or not activeSocket then
			return
		end
		local ok, raw = pcall(function()
			return HttpService:JSONEncode(tbl)
		end)
		if not ok or type(raw) ~= "string" then
			return
		end
		local sendOk = pcall(function()
			if type(activeSocket.Send) == "function" then
				activeSocket:Send(raw)
			elseif type(WebSocket) == "table" and type(WebSocket.Send) == "function" then
				WebSocket.Send(activeSocket, raw)
			end
		end)
		if not sendOk then
			connected = false
			activeSocket = nil
		end
	end

	local function clearSocketConns()
		for _, c in ipairs(socketConns) do
			pcall(function()
				if c.Connected then
					c:Disconnect()
				end
			end)
		end
		table.clear(socketConns)
	end

	local function closeSocket()
		connected = false
		clearSocketConns()
		if activeSocket then
			local s = activeSocket
			activeSocket = nil
			pcall(function()
				if type(s.Close) == "function" then
					s:Close()
				elseif type(WebSocket) == "table" and type(WebSocket.Close) == "function" then
					WebSocket.Close(s)
				end
			end)
		end
	end

	maid:Add(closeSocket)

	-- Background connection & telemetry heartbeat loop
	maid:Spawn(function(m)
		local lastAttempt = -999
		while m:IsAlive() do
			if not opts.getEnabled() or not connectFn then
				if connected then
					closeSocket()
				end
				task.wait(1.5)
				continue
			end

			if not connected then
				local now = os.clock()
				if now - lastAttempt >= 5.0 then
					lastAttempt = now
					local url = opts.getUrl()
					if type(url) == "string" and (string.sub(url, 1, 5) == "ws://" or string.sub(url, 1, 6) == "wss://") then
						local ok, sock = pcall(connectFn, url)
						if ok and sock and m:IsAlive() then
							activeSocket = sock
							connected = true

							clearSocketConns()
							pcall(function()
								if sock.OnMessage then
									local msgConn = sock.OnMessage:Connect(function(msg: any)
										if not m:IsAlive() or type(msg) ~= "string" then
											return
										end
										local decOk, data = pcall(function()
											return HttpService:JSONDecode(msg)
										end)
										if decOk and type(data) == "table" and data.type == "cmd" and type(data.action) == "string" then
											pcall(opts.onCommand, data.action, data)
										end
									end)
									table.insert(socketConns, msgConn)
								end
								if sock.OnClose then
									local closeConn = sock.OnClose:Connect(function()
										connected = false
										activeSocket = nil
										clearSocketConns()
									end)
									table.insert(socketConns, closeConn)
								end
							end)

							local lp = Players.LocalPlayer
							safeSend({
								type = "hello",
								version = hubVersion,
								team = "Newsoyes",
								player = if lp then lp.DisplayName else "Unknown",
								username = if lp then lp.Name else "Unknown",
								placeId = game.PlaceId,
								gameId = game.GameId,
							})
						end
					end
				end
				task.wait(1.0)
				continue
			end

			-- Stream live telemetry every 1.0s
			local ok, payload = pcall(opts.getTelemetry)
			if ok and type(payload) == "table" then
				payload.type = "telemetry"
				payload.fps = currentFps
				payload.ping = getPing()
				payload.uptime = math.floor(os.clock() - startClock)
				safeSend(payload)
			end

			task.wait(1.0)
		end
	end)

	return {
		IsConnected = function(): boolean
			return connected
		end,
		SendEvent = function(eventName: string, detail: string, extra: { [string]: any }?)
			safeSend({
				type = "event",
				event = eventName,
				detail = detail,
				extra = extra,
				ts = os.time(),
			})
		end,
		Disconnect = closeSocket,
	}
end

return Companion
