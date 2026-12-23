--!strict
-- Kör alla rörliga hinder lokalt hos spelaren. Positionerna räknas ut från serverns
-- klocka, så alla spelare ser samma sak utan att servern behöver skicka varje rörelse.

local CollectionService = game:GetService("CollectionService")
local HapticService = game:GetService("HapticService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Tags = Config.Tags
local TAU = 2 * math.pi
local BLINK_WARNING = 0.7 -- sekunder av "snart försvinner jag" innan en plattform släcks

local player = Players.LocalPlayer

type Mover = { origin: CFrame, offset: Vector3, period: number, phase: number }
type Spinner = { origin: CFrame, period: number, kills: boolean }
type Blinker = { onTime: number, offTime: number, phase: number, state: number }

local movers: { [BasePart]: Mover } = {}
local spinners: { [BasePart]: Spinner } = {}
local blinkers: { [BasePart]: Blinker } = {}

-- ── Död ─────────────────────────────────────────────────────────────────────

local characterFilter = OverlapParams.new()
characterFilter.FilterType = Enum.RaycastFilterType.Include

local function rumble()
	local gamepad = Enum.UserInputType.Gamepad1
	local motor = Enum.VibrationMotor.Large
	local ok, supported = pcall(function()
		return HapticService:IsVibrationSupported(gamepad) and HapticService:IsMotorSupported(gamepad, motor)
	end)
	if not ok or not supported then
		return
	end
	HapticService:SetMotor(gamepad, motor, 0.7)
	task.delay(0.25, function()
		HapticService:SetMotor(gamepad, motor, 0)
	end)
end

local function killLocalCharacter()
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid and humanoid.Health > 0 then
		humanoid.Health = 0
		rumble()
	end
end

local function onCharacterAdded(character: Model)
	characterFilter.FilterDescendantsInstances = { character }
end
player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	onCharacterAdded(player.Character)
end

-- ── Registrering via taggar (fungerar även när delar av banan strömmas in) ───

local function track(tag: string, added: (BasePart) -> (), removed: ((BasePart) -> ())?)
	local function onAdded(instance: Instance)
		if instance:IsA("BasePart") then
			added(instance)
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(onAdded)
	if removed then
		local onRemoved = removed
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(instance)
			if instance:IsA("BasePart") then
				onRemoved(instance)
			end
		end)
	end
	for _, instance in CollectionService:GetTagged(tag) do
		onAdded(instance)
	end
end

local function numberAttribute(part: BasePart, name: string, default: number): number
	local value = part:GetAttribute(name)
	return if typeof(value) == "number" then value else default
end

local function originOf(part: BasePart): CFrame
	local value = part:GetAttribute("Origin")
	return if typeof(value) == "CFrame" then value else part.CFrame
end

track(Tags.Kill, function(part)
	part.Touched:Connect(function(hit)
		local character = player.Character
		if character and hit:IsDescendantOf(character) then
			killLocalCharacter()
		end
	end)
end)

track(Tags.Mover, function(part)
	local offset = part:GetAttribute("Offset")
	movers[part] = {
		origin = originOf(part),
		offset = if typeof(offset) == "Vector3" then offset else Vector3.zero,
		period = math.max(0.5, numberAttribute(part, "Period", 5)),
		phase = numberAttribute(part, "Phase", 0),
	}
end, function(part)
	movers[part] = nil
end)

track(Tags.Spinner, function(part)
	spinners[part] = {
		origin = originOf(part),
		period = math.max(0.5, numberAttribute(part, "Period", 4)),
		kills = part:HasTag(Tags.Kill),
	}
end, function(part)
	spinners[part] = nil
end)

track(Tags.Blinker, function(part)
	blinkers[part] = {
		onTime = math.max(0.5, numberAttribute(part, "OnTime", 2.5)),
		offTime = math.max(0.2, numberAttribute(part, "OffTime", 1.5)),
		phase = numberAttribute(part, "Phase", 0),
		state = -1,
	}
end, function(part)
	blinkers[part] = nil
end)

-- ── Uppdatering varje bildruta, före fysiken ────────────────────────────────

RunService.PreSimulation:Connect(function()
	local now = workspace:GetServerTimeNow()

	for part, mover in movers do
		local angle = (now / mover.period) * TAU + mover.phase
		part.CFrame = mover.origin + mover.offset * math.sin(angle)
		-- Hastigheten gör att den som står på plattformen följer med i rörelsen.
		part.AssemblyLinearVelocity = mover.offset * (math.cos(angle) * TAU / mover.period)
	end

	for part, spinner in spinners do
		local angle = ((now / spinner.period) % 1) * TAU
		part.CFrame = spinner.origin * CFrame.Angles(0, angle, 0)
		-- Touched missar ibland delar som flyttas med CFrame, så kolla överlapp direkt.
		if spinner.kills and #workspace:GetPartsInPart(part, characterFilter) > 0 then
			killLocalCharacter()
		end
	end

	for part, blinker in blinkers do
		local t = (now + blinker.phase) % (blinker.onTime + blinker.offTime)
		-- 0 = fast, 1 = varnar, 2 = borta
		local state = if t >= blinker.onTime then 2 elseif t >= blinker.onTime - BLINK_WARNING then 1 else 0
		if state ~= blinker.state then
			blinker.state = state
			part.CanCollide = state ~= 2
			part.Transparency = if state == 2 then 0.88 elseif state == 1 then 0.5 else 0
		end
	end
end)
