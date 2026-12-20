-- Newsoyes Hub | Core Maid & Anti-Crash Lifecycle Manager
-- จัดการ Connections, RenderSteps, Drawing, Table Overrides, และ Loops อย่างปลอดภัย
-- มาพร้อม pcall Guard + Error Circuit Breaker + Drawing Handle Cap เพื่อกันเกมค้างหรือ Crash

local RunService = game:GetService("RunService")

local Maid = {}
Maid.__index = Maid

local MAX_DRAWINGS_PER_MAID = 360

local function ensureIdentity()
	if type(setthreadidentity) == "function" then
		pcall(setthreadidentity, 8)
	end
end

type MaidObject = typeof(setmetatable({} :: {
	_alive: boolean,
	_connections: { RBXScriptConnection },
	_renderSteps: { string },
	_drawings: { any },
	_overrides: { { tbl: any, key: any, original: any } },
	_cleanups: { () -> () },
	_liveState: any,
	_errorCount: number,
}, Maid))

function Maid.new(liveState: any?): MaidObject
	local self = setmetatable({
		_alive = true,
		_connections = {},
		_renderSteps = {},
		_drawings = {},
		_overrides = {},
		_cleanups = {},
		_liveState = liveState,
		_errorCount = 0,
	}, Maid)
	return self
end

function Maid:IsAlive(): boolean
	if not self._alive then
		return false
	end
	if type(self._liveState) == "table" and type(self._liveState.alive) == "function" then
		local ok, res = pcall(self._liveState.alive)
		return ok and res == true
	end
	return true
end

function Maid:GetErrorCount(): number
	return self._errorCount
end

function Maid:GetDrawingCount(): number
	return #self._drawings
end

function Maid:Connect(signal: RBXScriptSignal, fn: (...any) -> ()): RBXScriptConnection
	local consecErrs = 0
	local pauseUntil = 0
	local lastWarnAt = 0

	local conn = signal:Connect(function(...)
		if not self:IsAlive() then
			return
		end
		if pauseUntil > 0 then
			if os.clock() < pauseUntil then
				return
			end
			pauseUntil = 0
		end
		local ok, err = pcall(fn, ...)
		if ok then
			consecErrs = 0
		else
			self._errorCount += 1
			consecErrs += 1
			local now = os.clock()
			if now - lastWarnAt >= 5.0 then
				lastWarnAt = now
				warn("[Newsoyes Shield] Signal error isolated:", tostring(err))
			end
			if consecErrs >= 12 then
				pauseUntil = now + 0.5
				consecErrs = 0
			end
		end
	end)
	table.insert(self._connections, conn)
	return conn
end

function Maid:BindRenderStep(name: string, priority: number, fn: (number) -> ())
	pcall(function()
		RunService:UnbindFromRenderStep(name)
	end)

	local consecErrs = 0
	local pauseUntil = 0
	local lastWarnAt = 0

	RunService:BindToRenderStep(name, priority, function(dt: number)
		if not self:IsAlive() then
			pcall(function()
				RunService:UnbindFromRenderStep(name)
			end)
			return
		end
		if pauseUntil > 0 then
			if os.clock() < pauseUntil then
				return
			end
			pauseUntil = 0
		end
		local ok, err = pcall(fn, dt)
		if ok then
			consecErrs = 0
		else
			self._errorCount += 1
			consecErrs += 1
			local now = os.clock()
			if now - lastWarnAt >= 5.0 then
				lastWarnAt = now
				warn("[Newsoyes Shield] RenderStep '" .. name .. "' error isolated:", tostring(err))
			end
			if consecErrs >= 10 then
				pauseUntil = now + 0.5
				consecErrs = 0
			end
		end
	end)
	table.insert(self._renderSteps, name)
end

function Maid:Add(fn: () -> ())
	if type(fn) == "function" then
		table.insert(self._cleanups, fn)
	end
end

function Maid:AddDrawing(drawType: string, props: { [string]: any }?): any
	if not self._alive then
		return nil
	end
	if #self._drawings >= MAX_DRAWINGS_PER_MAID then
		return nil
	end
	if typeof(Drawing) ~= "table" or type(Drawing.new) ~= "function" then
		return nil
	end
	local drawNew: any = Drawing.new
	local ok, obj = pcall(drawNew, drawType)
	if not ok or not obj then
		return nil
	end
	if props then
		for k, v in pairs(props) do
			-- Real quirk: never set NumSides on Circle
			if not (drawType == "Circle" and k == "NumSides") then
				pcall(function()
					obj[k] = v
				end)
			end
		end
	end
	table.insert(self._drawings, obj)
	return obj
end

function Maid:RemoveDrawing(obj: any)
	if not obj then
		return
	end
	for i = #self._drawings, 1, -1 do
		if self._drawings[i] == obj then
			table.remove(self._drawings, i)
			break
		end
	end
	pcall(function()
		obj.Visible = false
		obj:Remove()
	end)
end

function Maid:Override(tbl: any, key: any, replacement: any)
	if type(tbl) ~= "table" then
		return
	end
	for _, entry in ipairs(self._overrides) do
		if entry.tbl == tbl and entry.key == key then
			pcall(function()
				tbl[key] = replacement
			end)
			return
		end
	end
	local origVal = tbl[key]
	table.insert(self._overrides, {
		tbl = tbl,
		key = key,
		original = origVal,
	})
	pcall(function()
		tbl[key] = replacement
	end)
end

function Maid:RestoreOverride(tbl: any, key: any)
	for i = #self._overrides, 1, -1 do
		local entry = self._overrides[i]
		if entry.tbl == tbl and entry.key == key then
			pcall(function()
				entry.tbl[entry.key] = entry.original
			end)
			table.remove(self._overrides, i)
			return
		end
	end
end

function Maid:Spawn(fn: (MaidObject) -> ())
	task.spawn(function()
		local ok, err = pcall(fn, self)
		if not ok and self._alive then
			self._errorCount += 1
			warn("[Newsoyes Maid] Task error:", err)
		end
	end)
end

function Maid:Destroy()
	if not self._alive then
		return
	end
	self._alive = false
	ensureIdentity()

	-- 1) Unbind render loops & disconnect signals FIRST so nothing touches Drawings during teardown
	for _, stepName in ipairs(self._renderSteps) do
		pcall(function()
			RunService:UnbindFromRenderStep(stepName)
		end)
	end
	table.clear(self._renderSteps)

	for _, conn in ipairs(self._connections) do
		pcall(function()
			if conn.Connected then
				conn:Disconnect()
			end
		end)
	end
	table.clear(self._connections)

	-- 2) Restore game table overrides before removing visuals
	for i = #self._overrides, 1, -1 do
		local entry = self._overrides[i]
		pcall(function()
			entry.tbl[entry.key] = entry.original
		end)
	end
	table.clear(self._overrides)

	-- 3) Remove native Drawing handles cleanly
	for _, obj in ipairs(self._drawings) do
		pcall(function()
			obj.Visible = false
			obj:Remove()
		end)
	end
	table.clear(self._drawings)

	-- 4) Run custom cleanup callbacks
	for i = #self._cleanups, 1, -1 do
		pcall(self._cleanups[i])
	end
	table.clear(self._cleanups)
end

return Maid
