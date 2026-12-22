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
		opAutoMode = false,
		fastLoop = false,
		autoBattle = false,
		autoTarget = false,
		autoSpecial = false,
		autoGear = false,
		autoRevive = false,
		autoClaim = false,
		autoRoll = false,
		autoStory = false,
		autoRush = false,
		autoWorldBoss = false,
		autoArena = false,
		autoEvolve = false,
		autoSkill = false,
		autoBond = false,
		autoGearUpgrade = false,
		autoTavern = false,
		smartUpgrade = false,
		autoOpenBanners = false,
		bannerChoice = "All",
		autoClaimAll = false,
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
	FarmTab:Section({ Title = "OP Auto Mode & Speed" })

	FarmTab:Toggle({
		Title = "OP Auto-All (โหมดออโต้โหดๆ)",
		Desc = "Auto Ready, Battle, Target, Special, Gear, Revive & Claim (0.15s)",
		Value = state.opAutoMode,
		Callback = function(v: boolean)
			state.opAutoMode = v
			state.fastLoop = v
			autoSave()
		end,
	})

	FarmTab:Button({
		Title = "Boost Game FPS (240 FPS)",
		Desc = "Unlocks FPS cap for faster animations & ticks",
		Callback = function()
			if typeof(setfpscap) == "function" then
				pcall(setfpscap, 240)
			end
		end,
	})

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
		Title = "Auto Battle Start",
		Desc = "Automatically fires Battle remote",
		Value = state.autoBattle,
		Callback = function(v: boolean)
			state.autoBattle = v
			autoSave()
		end,
	})

	FarmTab:Toggle({
		Title = "Auto Target",
		Desc = "Automatically fires Target remote",
		Value = state.autoTarget,
		Callback = function(v: boolean)
			state.autoTarget = v
			autoSave()
		end,
	})

	FarmTab:Toggle({
		Title = "Auto Revive",
		Desc = "Automatically revives when downed",
		Value = state.autoRevive,
		Callback = function(v: boolean)
			state.autoRevive = v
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

	GachaTab:Section({ Title = "Auto Modes" })

	GachaTab:Toggle({
		Title = "Auto Story",
		Value = state.autoStory,
		Callback = function(v: boolean)
			state.autoStory = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto Rush",
		Value = state.autoRush,
		Callback = function(v: boolean)
			state.autoRush = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto WorldBoss",
		Value = state.autoWorldBoss,
		Callback = function(v: boolean)
			state.autoWorldBoss = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto Arena",
		Value = state.autoArena,
		Callback = function(v: boolean)
			state.autoArena = v
			autoSave()
		end,
	})

	GachaTab:Section({ Title = "Auto Upgrades" })

	GachaTab:Toggle({
		Title = "Auto Evolve",
		Value = state.autoEvolve,
		Callback = function(v: boolean)
			state.autoEvolve = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto Skill Upgrade",
		Value = state.autoSkill,
		Callback = function(v: boolean)
			state.autoSkill = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto Bond",
		Value = state.autoBond,
		Callback = function(v: boolean)
			state.autoBond = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto Gear Upgrade",
		Value = state.autoGearUpgrade,
		Callback = function(v: boolean)
			state.autoGearUpgrade = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto Tavern",
		Value = state.autoTavern,
		Callback = function(v: boolean)
			state.autoTavern = v
			autoSave()
		end,
	})

	GachaTab:Section({ Title = "Smart Systems" })

	GachaTab:Toggle({
		Title = "Auto Smart Upgrade (All)",
		Desc = "Safely cycles Evolve, Skill, Bond, Gear without blocking",
		Value = state.smartUpgrade,
		Callback = function(v: boolean)
			state.smartUpgrade = v
			autoSave()
		end,
	})

	GachaTab:Dropdown({
		Title = "Banner / Case Target",
		Values = { "All", "Roll", "PixelmasCrystal", "Tavern" },
		Value = state.bannerChoice,
		Callback = function(v: string)
			state.bannerChoice = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto Open Banners / Cases",
		Desc = "Opens selected banners/cases automatically",
		Value = state.autoOpenBanners,
		Callback = function(v: boolean)
			state.autoOpenBanners = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto Claim All (Events & Rewards)",
		Desc = "Claims Claim, PixelmasClaim, and GiveReward",
		Value = state.autoClaimAll,
		Callback = function(v: boolean)
			state.autoClaimAll = v
			autoSave()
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
		local interval = if (state.opAutoMode or state.fastLoop) then 0.15 else 1.0
		if (now - lastTick) < interval then
			return
		end
		lastTick = now

		local op = state.opAutoMode
		local eventMap = {
			{ flag = op or state.autoReady, name = "Ready" },
			{ flag = op or state.autoBattle, name = "Battle" },
			{ flag = op or state.autoTarget, name = "Target" },
			{ flag = op or state.autoSpecial, name = "Special" },
			{ flag = op or state.autoGear, name = "GearAbility" },
		}
		for _, item in ipairs(eventMap) do
			if item.flag then
				local r = getRemote(item.name)
				if r and r:IsA("RemoteEvent") then
					pcall(function()
						r:FireServer()
					end)
				end
			end
		end

		local fnMap = {
			{ flag = op or state.autoRevive, name = "Revive" },
			{ flag = state.autoRoll, name = "Roll" },
			{ flag = state.autoStory, name = "Story" },
			{ flag = state.autoRush, name = "Rush" },
			{ flag = state.autoWorldBoss, name = "WorldBoss" },
			{ flag = state.autoArena, name = "Arena" },
			{ flag = state.autoEvolve, name = "Evolve" },
			{ flag = state.autoSkill, name = "Skill" },
			{ flag = state.autoBond, name = "Bond" },
			{ flag = state.autoGearUpgrade, name = "Gear" },
			{ flag = state.autoTavern, name = "Tavern" },
		}
		for _, item in ipairs(fnMap) do
			if item.flag then
				local r = getRemote(item.name)
				if r and r:IsA("RemoteFunction") then
					task.spawn(function()
						pcall(function()
							r:InvokeServer()
						end)
					end)
				end
			end
		end

		if op or state.autoClaim or state.autoClaimAll then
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
			if state.autoClaimAll then
				local gr = getRemote("GiveReward")
				if gr and gr:IsA("RemoteEvent") then
					pcall(function()
						gr:FireServer()
					end)
				end
			end
		end

		if state.smartUpgrade then
			for _, name in ipairs({ "Evolve", "Skill", "Bond", "Gear" }) do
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

		if state.autoOpenBanners then
			local targets = if state.bannerChoice == "All"
				then { "Roll", "PixelmasCrystal", "Tavern" }
				else { state.bannerChoice }
			for _, name in ipairs(targets) do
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
	end)

	Window:OnDestroy(function()
		autoSave(true)
		maid:Destroy()
	end)
end

return AnimePixelLegends
