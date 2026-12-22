-- ============================================================
--  Newsoyes Hub | Anime Pixel Legends
--  Team: Newsoyes
--  Universe: 10774764208 | Place: 127888232241302
-- ============================================================

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AnimePixelLegends = {}

local function getDefaultState(universalDefaults: { [string]: any }): { [string]: any }
	local s: { [string]: any } = {
		autoReady = false,
		autoSpecial = false,
		autoGear = false,
		autoClaim = false,
		autoRoll = false,
		battleSpeed = 2,
	}
	for k, v in pairs(universalDefaults) do
		s[k] = v
	end
	return s
end

local function getRemote(name: string): Instance?
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	return if remotes then remotes:FindFirstChild(name) else nil
end

function AnimePixelLegends.Init(ctx: any)
	local WindUI = ctx.WindUI
	local Config = ctx.Config
	local UF = ctx.UniversalFeatures
	local entry = ctx.GameEntry
	local g = Config.LoadGlobal()

	local maid = ctx.Maid.new(ctx.LiveState)
	ctx.SetActiveMaid(maid)

	local defaults = getDefaultState(UF.DEFAULTS)
	local activeProfile = ctx.RequestedProfile or Config.GetActiveProfileName(entry.id)
	local state = Config.LoadProfile(entry.id, activeProfile, defaults)

	local autoSave = Config.CreateAutoSaver(entry.id, function()
		return activeProfile
	end, function()
		return state
	end)

	local toggleKeyCode = (Enum.KeyCode :: any)[g.toggleKey or "RightControl"] or Enum.KeyCode.RightControl

	local Window = WindUI:CreateWindow({
		Title = "Newsoyes Hub  •  Anime Pixel Legends",
		Author = "Team Newsoyes",
		Icon = "crown",
		Folder = "NewsoyesHub",
		Size = UDim2.fromOffset(620, 445),
		MinSize = Vector2.new(500, 350),
		MaxSize = Vector2.new(880, 620),
		Transparent = true,
		Theme = g.theme or "Newsoyes Cyber",
		Resizable = true,
		SideBarWidth = 165,
		HideSearchBar = true,
		ScrollBarEnabled = false,
		ToggleKey = toggleKeyCode,
		Topbar = { Height = 48, ButtonsType = "Mac" },
		User = { Enabled = true, Anonymous = false },
	})

	if ctx.OnWindowCreated then
		ctx.OnWindowCreated(Window)
	end

	-- ============================================================
	--  Battle & Farm Tab
	-- ============================================================
	local FarmTab = Window:Tab({ Title = "Battle & Farm", Icon = "swords" })
	FarmTab:Section({ Title = "Auto Combat" })

	FarmTab:Toggle({
		Title = "Auto Ready",
		Desc = "Automatically readies up in battles",
		Value = state.autoReady,
		Callback = function(v: boolean)
			state.autoReady = v
			autoSave()
		end,
	})

	FarmTab:Toggle({
		Title = "Auto Special / Ultimate",
		Desc = "Automatically triggers Special ability",
		Value = state.autoSpecial,
		Callback = function(v: boolean)
			state.autoSpecial = v
			autoSave()
		end,
	})

	FarmTab:Toggle({
		Title = "Auto Gear Ability",
		Desc = "Automatically triggers GearAbility",
		Value = state.autoGear,
		Callback = function(v: boolean)
			state.autoGear = v
			autoSave()
		end,
	})

	FarmTab:Section({ Title = "Speed & Rewards" })

	FarmTab:Slider({
		Title = "Battle Speed",
		Step = 1,
		Value = { Min = 1, Max = 5, Default = state.battleSpeed },
		Callback = function(v: number)
			state.battleSpeed = v
			local spd = getRemote("Speed")
			if spd and spd:IsA("RemoteFunction") then
				task.spawn(function()
					pcall(function()
						spd:InvokeServer(v)
					end)
				end)
			end
			autoSave()
		end,
	})

	FarmTab:Toggle({
		Title = "Auto Claim Rewards",
		Desc = "Auto-claims Claim & PixelmasClaim",
		Value = state.autoClaim,
		Callback = function(v: boolean)
			state.autoClaim = v
			autoSave()
		end,
	})

	-- ============================================================
	--  Gacha & Modes Tab
	-- ============================================================
	local GachaTab = Window:Tab({ Title = "Gacha & Modes", Icon = "sparkles" })
	GachaTab:Section({ Title = "Summon / Roll" })

	GachaTab:Toggle({
		Title = "Auto Roll (Summon)",
		Value = state.autoRoll,
		Callback = function(v: boolean)
			state.autoRoll = v
			autoSave()
		end,
	})

	GachaTab:Button({
		Title = "Roll Once",
		Callback = function()
			local r = getRemote("Roll")
			if r and r:IsA("RemoteFunction") then
				task.spawn(function()
					pcall(function()
						r:InvokeServer()
					end)
				end)
			end
		end,
	})

	GachaTab:Section({ Title = "Script Control" })

	GachaTab:Button({
		Title = "Unload / Close Script",
		Desc = "Stops all loops and closes Hub",
		Callback = function()
			Window:Destroy()
		end,
	})

	-- ============================================================
	--  Universal & Settings
	-- ============================================================
	local ufEngine = UF.AttachEngine(maid, state)
	UF.BuildPlayerAndUtilityTabs(ctx, Window, state, ufEngine, autoSave)
	UF.BuildSharedFooterTabs(ctx, Window, entry.id, activeProfile, function(newProfile: string)
		activeProfile = newProfile
	end, function()
		return state
	end, function(profileName: string)
		if ctx.SwitchProfile then
			ctx.SwitchProfile(profileName)
		end
	end)

	-- ============================================================
	--  Runtime Loop (1s throttled)
	-- ============================================================
	local lastTick = 0
	maid:Connect(RunService.Heartbeat, function()
		local now = os.clock()
		if (now - lastTick) < 1.0 then
			return
		end
		lastTick = now

		if state.autoReady then
			local r = getRemote("Ready")
			if r and r:IsA("RemoteEvent") then
				pcall(function()
					r:FireServer()
				end)
			end
		end

		if state.autoSpecial then
			local r = getRemote("Special")
			if r and r:IsA("RemoteEvent") then
				pcall(function()
					r:FireServer()
				end)
			end
		end

		if state.autoGear then
			local r = getRemote("GearAbility")
			if r and r:IsA("RemoteEvent") then
				pcall(function()
					r:FireServer()
				end)
			end
		end

		if state.autoClaim then
			for _, name in ipairs({ "Claim", "PixelmasClaim" }) do
				local r = getRemote(name)
				if r and r:IsA("RemoteFunction") then
					task.spawn(function()
						pcall(function()
							r:InvokeServer()
						end)
					end)
				end
			end
		end

		if state.autoRoll then
			local r = getRemote("Roll")
			if r and r:IsA("RemoteFunction") then
				task.spawn(function()
					pcall(function()
						r:InvokeServer()
					end)
				end)
			end
		end
	end)

	Window:OnDestroy(function()
		autoSave(true)
		maid:Destroy()
	end)
end

return AnimePixelLegends
