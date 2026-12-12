-- ==========================================
-- ROBLOX CHAT COMMANDS SCRIPT (20 COMANDI)
-- Posizione: ServerScriptService -> Script
-- ==========================================

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")

local PREFIX = ";"
local FLY_SPEED = 55
local DEFAULT_WALKSPEED = 16
local DEFAULT_JUMPPOWER = 50

-- Stato per il comando ;fly
local flyingPlayers = {}
local savedWalkSpeeds = {}

-- Funzione helper per trovare un giocatore tramite nome parziale o "me"
local function findPlayer(query, speaker)
	if not query or query == "" then
		return speaker
	end
	local lowerQuery = string.lower(query)
	if lowerQuery == "me" or lowerQuery == "io" then
		return speaker
	end
	if lowerQuery == "all" or lowerQuery == "tutti" then
		return Players:GetPlayers()
	end
	if lowerQuery == "others" or lowerQuery == "altri" then
		local list = {}
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= speaker then
				table.insert(list, plr)
			end
		end
		return list
	end

	for _, plr in ipairs(Players:GetPlayers()) do
		if string.find(string.lower(plr.Name), lowerQuery, 1, true)
			or string.find(string.lower(plr.DisplayName), lowerQuery, 1, true) then
			return plr
		end
	end
	return nil
end

local function forEachTarget(targetOrList, callback)
	if type(targetOrList) == "table" then
		for _, plr in ipairs(targetOrList) do
			if plr and plr:IsA("Player") then
				callback(plr)
			end
		end
	elseif targetOrList and targetOrList:IsA("Player") then
		callback(targetOrList)
	end
end

-- ==========================================
-- LOGICA DI VOLO (;fly / ;unfly)
-- ==========================================
local function stopFly(player)
	local data = flyingPlayers[player]
	if not data then return end

	if data.conn then
		data.conn:Disconnect()
	end
	if data.bodyVelocity then
		data.bodyVelocity:Destroy()
	end
	if data.bodyGyro then
		data.bodyGyro:Destroy()
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.PlatformStand = false
		humanoid.WalkSpeed = savedWalkSpeeds[player] or DEFAULT_WALKSPEED
	end

	flyingPlayers[player] = nil
	savedWalkSpeeds[player] = nil
end

local function startFly(player, speed)
	stopFly(player)

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not rootPart then return end

	local activeSpeed = tonumber(speed) or FLY_SPEED
	savedWalkSpeeds[player] = humanoid.WalkSpeed
	humanoid.PlatformStand = true

	local bv = Instance.new("BodyVelocity")
	bv.Name = "CHX_FlyVelocity"
	bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
	bv.Velocity = Vector3.zero
	bv.Parent = rootPart

	local bg = Instance.new("BodyGyro")
	bg.Name = "CHX_FlyGyro"
	bg.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
	bg.P = 1e4
	bg.CFrame = rootPart.CFrame
	bg.Parent = rootPart

	local conn = RunService.Heartbeat:Connect(function()
		if not player.Parent or not character.Parent or not rootPart.Parent then
			stopFly(player)
			return
		end

		local moveDir = humanoid.MoveDirection
		local camCF = workspace.CurrentCamera and workspace.CurrentCamera.CFrame or rootPart.CFrame
		local vel = Vector3.zero

		if moveDir.Magnitude > 0 then
			-- Usa la direzione del movimento e l'inclinazione verticale della camera
			local forwardFlat = Vector3.new(camCF.LookVector.X, 0, camCF.LookVector.Z)
			if forwardFlat.Magnitude > 0 then
				forwardFlat = forwardFlat.Unit
			end
			local rightFlat = Vector3.new(camCF.RightVector.X, 0, camCF.RightVector.Z)
			if rightFlat.Magnitude > 0 then
				rightFlat = rightFlat.Unit
			end

			local inputForward = moveDir:Dot(forwardFlat)
			local inputRight = moveDir:Dot(rightFlat)
			local dir = (camCF.LookVector * inputForward + rightFlat * inputRight)
			if dir.Magnitude > 0 then
				vel = dir.Unit * activeSpeed
			end
		end

		bv.Velocity = vel
		bg.CFrame = CFrame.lookAt(rootPart.Position, rootPart.Position + camCF.LookVector)
	end)

	flyingPlayers[player] = {
		conn = conn,
		bodyVelocity = bv,
		bodyGyro = bg
	}
end

-- ==========================================
-- LOGICA DIMENSIONE (;size)
-- ==========================================
local function setPlayerSize(player, scaleFactor)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid then return end

	local clampedScale = math.clamp(scaleFactor, 0.2, 10)

	-- Metodo moderno ScaleTo (supporta rig R15/R6 con Scale)
	if type(character.ScaleTo) == "function" then
		character:ScaleTo(clampedScale)
	end

	-- Aggiorna anche eventuali valori di scala standard su R15
	for _, propName in ipairs({ "BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale" }) do
		local scaleVal = humanoid:FindFirstChild(propName)
		if scaleVal and scaleVal:IsA("NumberValue") then
			scaleVal.Value = clampedScale
		end
	end

	-- Adatta leggermente velocità e salto in base alla taglia
	humanoid.WalkSpeed = math.clamp(DEFAULT_WALKSPEED * math.sqrt(clampedScale), 8, 120)
	humanoid.JumpPower = math.clamp(DEFAULT_JUMPPOWER * math.sqrt(clampedScale), 20, 250)
end

-- ==========================================
-- REGISTRO DEI 20 COMANDI
-- ==========================================
local commands = {}

-- 1. ;fly [target] [speed]
commands["fly"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	local speed = tonumber(args[2]) or FLY_SPEED
	forEachTarget(target, function(plr)
		startFly(plr, speed)
	end)
end

-- 2. ;unfly [target]
commands["unfly"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	forEachTarget(target, function(plr)
		stopFly(plr)
	end)
end

-- 3. ;size [target] [moltiplicatore] (es. ;size me 2.5 oppure ;size me 0.4)
commands["size"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	local scale = tonumber(args[2]) or 1
	forEachTarget(target, function(plr)
		setPlayerSize(plr, scale)
	end)
end

-- 4. ;normalsize [target]
commands["normalsize"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	forEachTarget(target, function(plr)
		setPlayerSize(plr, 1)
	end)
end

-- 5. ;speed [target] [valore]
commands["speed"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	local spd = tonumber(args[2]) or DEFAULT_WALKSPEED
	forEachTarget(target, function(plr)
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.WalkSpeed = math.clamp(spd, 0, 250)
		end
	end)
end

-- 6. ;jump [target] [valore]
commands["jump"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	local jp = tonumber(args[2]) or DEFAULT_JUMPPOWER
	forEachTarget(target, function(plr)
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.UseJumpPower = true
			hum.JumpPower = math.clamp(jp, 0, 350)
		end
	end)
end

-- 7. ;reset [target]
commands["reset"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	forEachTarget(target, function(plr)
		stopFly(plr)
		plr:LoadCharacter()
	end)
end

-- 8. ;kill [target]
commands["kill"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	forEachTarget(target, function(plr)
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Health = 0
		end
	end)
end

-- 9. ;heal [target]
commands["heal"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	forEachTarget(target, function(plr)
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Health = hum.MaxHealth
		end
	end)
end

-- 10. ;god [target]
commands["god"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	forEachTarget(target, function(plr)
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.MaxHealth = math.huge
			hum.Health = math.huge
		end
	end)
end

-- 11. ;ungod [target]
commands["ungod"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	forEachTarget(target, function(plr)
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.MaxHealth = 100
			hum.Health = 100
		end
	end)
end

-- 12. ;tp [target] [destinazione]
commands["tp"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	local dest = findPlayer(args[2], speaker)
	local destRoot = dest and dest.Character and dest.Character:FindFirstChild("HumanoidRootPart")
	if not destRoot then return end

	forEachTarget(target, function(plr)
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if root then
			root.CFrame = destRoot.CFrame * CFrame.new(3, 0, 0)
		end
	end)
end

-- 13. ;bring [target]
commands["bring"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	local myRoot = speaker.Character and speaker.Character:FindFirstChild("HumanoidRootPart")
	if not myRoot then return end

	forEachTarget(target, function(plr)
		if plr ~= speaker then
			local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			if root then
				root.CFrame = myRoot.CFrame * CFrame.new(3, 0, 0)
			end
		end
	end)
end

-- 14. ;ff [target] (ForceField)
commands["ff"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	forEachTarget(target, function(plr)
		if plr.Character and not plr.Character:FindFirstChildOfClass("ForceField") then
			local ff = Instance.new("ForceField")
			ff.Parent = plr.Character
		end
	end)
end

-- 15. ;unff [target]
commands["unff"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	forEachTarget(target, function(plr)
		if plr.Character then
			for _, item in ipairs(plr.Character:GetChildren()) do
				if item:IsA("ForceField") then
					item:Destroy()
				end
			end
		end
	end)
end

-- 16. ;invisible [target]
commands["invisible"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	forEachTarget(target, function(plr)
		if plr.Character then
			for _, part in ipairs(plr.Character:GetDescendants()) do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
					part.Transparency = 1
				elseif part:IsA("Decal") then
					part.Transparency = 1
				end
			end
		end
	end)
end

-- 17. ;visible [target]
commands["visible"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	forEachTarget(target, function(plr)
		if plr.Character then
			for _, part in ipairs(plr.Character:GetDescendants()) do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
					part.Transparency = 0
				elseif part:IsA("Decal") then
					part.Transparency = 0
				end
			end
		end
	end)
end

-- 18. ;freeze [target]
commands["freeze"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	forEachTarget(target, function(plr)
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if root then
			root.Anchored = true
		end
	end)
end

-- 19. ;unfreeze [target]
commands["unfreeze"] = function(speaker, args)
	local target = findPlayer(args[1], speaker)
	forEachTarget(target, function(plr)
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if root then
			root.Anchored = false
		end
	end)
end

-- 20. ;time [ora] (es. ;time 0 notte, ;time 14 giorno)
commands["time"] = function(_, args)
	local hour = tonumber(args[1])
	if hour then
		Lighting.ClockTime = math.clamp(hour, 0, 24)
	end
end

-- ==========================================
-- PARSER DEI MESSAGGI IN CHAT
-- ==========================================
local function processChatMessage(player, message)
	if type(message) ~= "string" then return end
	if string.sub(message, 1, #PREFIX) ~= PREFIX then return end

	local body = string.sub(message, #PREFIX + 1)
	local parts = string.split(body, " ")
	local cmdName = string.lower(parts[1] or "")
	table.remove(parts, 1)

	local handler = commands[cmdName]
	if handler then
		handler(player, parts)
	end
end

Players.PlayerAdded:Connect(function(player)
	player.Chatted:Connect(function(msg)
		processChatMessage(player, msg)
	end)
	player.CharacterRemoving:Connect(function()
		stopFly(player)
	end)
end)

for _, plr in ipairs(Players:GetPlayers()) do
	plr.Chatted:Connect(function(msg)
		processChatMessage(plr, msg)
	end)
end
