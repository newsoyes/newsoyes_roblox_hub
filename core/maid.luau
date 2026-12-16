-- Newsoyes Hub | Core Maid & Lifecycle Manager
-- จัดการ Connections, Drawing, Table Overrides, และ Loops อย่างสะอาดไม่ให้ค้างหรือซ้อนกัน

local RunService = game:GetService("RunService")

local Maid = {}
Maid.__index = Maid

type MaidObject = typeof(setmetatable({} :: {
	_alive: boolean,
	_connections: { RBXScriptConnection },
	_renderSteps: { string },
	_drawings: { any },
	_overrides: { { tbl: any, key: any, original: any } },
	_cleanups: { () -> () },
	_liveState: any,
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
	}, Maid)
	return self
end

function Maid:IsAlive(): boolean
	if not self._alive then
		return false
	end
	if type(self._liveState) == "table" and type(self._liveState.alive) == "function" then
		return self._liveState.alive()
	end
	return true
end

function Maid:Connect(signal: RBXScriptSignal, fn: (...any) -> ()): RBXScriptConnection
	local conn = signal:Connect(function(...)
		if not self:IsAlive() then
			return
		end
		fn(...)
	end)
	table.insert(self._connections, conn)
	return conn
end

function Maid:BindRenderStep(name: string, priority: number, fn: (number) -> ())
	pcall(function()
		RunService:UnbindFromRenderStep(name)
	end)
	RunService:BindToRenderStep(name, priority, function(dt: number)
		if not self:IsAlive() then
			return
		end
		fn(dt)
	end)
	table.insert(self._renderSteps, name)
end

function Maid:Add(fn: () -> ())
	if type(fn) == "function" then
		table.insert(self._cleanups, fn)
	end
end

function Maid:AddDrawing(drawType: string, props: { [string]: any }?): any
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
			warn("[Newsoyes Maid] Task error:", err)
		end
	end)
end

function Maid:Destroy()
	if not self._alive then
		return
	end
	self._alive = false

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

	for i = #self._overrides, 1, -1 do
		local entry = self._overrides[i]
		pcall(function()
			entry.tbl[entry.key] = entry.original
		end)
	end
	table.clear(self._overrides)

	for _, obj in ipairs(self._drawings) do
		pcall(function()
			obj.Visible = false
			obj:Remove()
		end)
	end
	table.clear(self._drawings)

	for i = #self._cleanups, 1, -1 do
		pcall(self._cleanups[i])
	end
	table.clear(self._cleanups)
end

return Maid
