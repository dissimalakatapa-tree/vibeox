--!strict
-- Bygger hela hinderbanan av vanliga Parts när servern startar.
-- Banan går rakt fram längs +Z. Rörliga hinder får bara taggar och attribut här;
-- själva rörelsen körs på klienten (src/client/Obstacles.client.luau) så att den blir mjuk.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Tags = Config.Tags

local ObbyBuilder = {}

export type Course = {
	folder: Folder,
	checkpoints: { SpawnLocation }, -- index 1..N är banornas start, N+1 är målet
	lowestY: number,
}

type Context = {
	folder: Instance,
	z: number, -- bortre kanten på det senast byggda
	y: number, -- höjden på ovansidan av det senast byggda
	lowestY: number,
	color: Color3,
}

local LAVA_COLOR = Color3.fromRGB(255, 60, 40)

local function makePart(ctx: Context, size: Vector3, cframe: CFrame, color: Color3, name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = ctx.folder
	return part
end

-- Lägger en plattform `gap` studs framför förra och flyttar fram markören.
local function platform(ctx: Context, width: number, length: number, gap: number, rise: number, x: number): Part
	local top = ctx.y + rise
	local center = Vector3.new(x, top - 0.5, ctx.z + gap + length / 2)
	local part = makePart(ctx, Vector3.new(width, 1, length), CFrame.new(center), ctx.color, "Platform")
	ctx.z += gap + length
	ctx.y = top
	ctx.lowestY = math.min(ctx.lowestY, top)
	return part
end

local function makeLava(ctx: Context, size: Vector3, cframe: CFrame): Part
	local part = makePart(ctx, size, cframe, LAVA_COLOR, "Lava")
	part.Material = Enum.Material.Neon
	part:AddTag(Tags.Kill)
	return part
end

local function addSign(part: BasePart, text: string)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Sign"
	billboard.Size = UDim2.fromScale(10, 3)
	billboard.StudsOffset = Vector3.new(0, 9, 0)
	billboard.MaxDistance = 250
	billboard.LightInfluence = 0

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Parent = billboard

	billboard.Parent = part
end

local function checkpoint(ctx: Context, index: number, gap: number, text: string, padColor: Color3): SpawnLocation
	local size = 14
	platform(ctx, size, size, gap, 0, 0)

	local pad = Instance.new("SpawnLocation")
	pad.Name = "Checkpoint" .. index
	pad.Anchored = true
	pad.Size = Vector3.new(8, 0.2, 8)
	pad.CFrame = CFrame.lookAt(
		Vector3.new(0, ctx.y + 0.1, ctx.z - size / 2),
		Vector3.new(0, ctx.y + 0.1, ctx.z + 100)
	)
	pad.Color = padColor
	pad.Material = Enum.Material.Neon
	pad.TopSurface = Enum.SurfaceType.Smooth
	pad.Neutral = true
	pad.Duration = 0 -- ingen sköld efter respawn
	pad:SetAttribute("Index", index)
	pad.Parent = ctx.folder
	addSign(pad, text)
	return pad
end

-- ── Hindertyper ─────────────────────────────────────────────────────────────

local builders: { [string]: (ctx: Context, d: number) -> () } = {}

-- Vanliga hopp mellan plattformar. Svårare = längre hopp, sidled och uppåt.
function builders.jumps(ctx, d)
	local gap = 3.5 + 0.75 * d
	local sway = d - 1
	local rise = if d >= 3 then 1.5 elseif d == 2 then 0.75 else 0
	for i = 1, 4 + d do
		local x = if i % 2 == 0 then sway else -sway
		platform(ctx, 6, 6, gap, rise, x)
	end
	platform(ctx, 8, 8, gap, 0, 0)
end

-- Ett långt golv med lavaränder som man måste hoppa över.
function builders.lava(ctx, d)
	local strips = 2 + d
	local stripLength = 2 + d
	local spacing = 11
	local width = 12
	local length = 10 + strips * spacing
	local startZ = ctx.z + 4
	platform(ctx, width, length, 4, 0, 0)
	for i = 1, strips do
		local z = startZ + i * spacing - stripLength / 2
		makeLava(ctx, Vector3.new(width, 0.6, stripLength), CFrame.new(0, ctx.y + 0.05, z))
	end
end

-- Plattformar som åker fram och tillbaka: varannan framåt/bakåt, varannan i sidled.
function builders.movers(ctx, d)
	for i = 1, 1 + d do
		local alongCourse = i % 2 == 1
		local gap = if alongCourse then 24 else 12
		local origin = CFrame.new(0, ctx.y - 0.5, ctx.z + gap / 2)
		local mover = makePart(ctx, Vector3.new(6, 1, 6), origin, Color3.fromRGB(255, 200, 60), "Mover")
		mover:SetAttribute("Origin", origin)
		mover:SetAttribute("Offset", if alongCourse then Vector3.new(0, 0, 8) else Vector3.new(7, 0, 0))
		mover:SetAttribute("Period", (if alongCourse then 6.5 else 5) - 0.5 * d)
		mover:SetAttribute("Phase", i * 0.7)
		mover:AddTag(Tags.Mover)
		platform(ctx, 8, 8, gap, 0, 0)
	end
end

-- Plattformar som försvinner och kommer tillbaka i tur och ordning.
function builders.blinkers(ctx, d)
	for i = 1, 4 + d do
		local part = platform(ctx, 6, 6, 4, 0, 0)
		part.Name = "Blinker"
		part.Color = Color3.fromRGB(120, 200, 255)
		part:SetAttribute("OnTime", 3.2 - 0.4 * d)
		part:SetAttribute("OffTime", 1.5)
		part:SetAttribute("Phase", i * 0.8)
		part:AddTag(Tags.Blinker)
	end
	platform(ctx, 8, 8, 4, 0, 0)
end

-- En smal balk att balansera på. På högre svårighet ligger det lava på balken.
function builders.beam(ctx, d)
	local width = if d >= 3 then 1.2 elseif d == 2 then 1.5 else 2
	local length = 28
	local startZ = ctx.z + 2
	platform(ctx, width, length, 2, 0, 0)
	if d >= 2 then
		for _, fraction in { 1 / 3, 2 / 3 } do
			makeLava(
				ctx,
				Vector3.new(width + 0.2, 0.8, 1),
				CFrame.new(0, ctx.y + 0.4, startZ + length * fraction)
			)
		end
	end
	platform(ctx, 8, 8, 2, 0, 0)
end

-- En stor platta med snurrande lavabalkar som man hoppar över.
function builders.spinner(ctx, d)
	local size = 26
	local floor = platform(ctx, size, size, 4, 0, 0)
	local center = CFrame.new(0, ctx.y + 0.9, floor.CFrame.Position.Z)
	local arms = if d >= 2 then 2 else 1
	for arm = 1, arms do
		local origin = center * CFrame.Angles(0, (arm - 1) * math.pi / 2, 0)
		local beam = makeLava(ctx, Vector3.new(size - 2, 1.6, 1.2), origin)
		beam.Name = "Spinner"
		beam:SetAttribute("Origin", origin)
		beam:SetAttribute("Period", 4.5 - 0.5 * d)
		beam:AddTag(Tags.Spinner)
	end
end

-- ── Hela banan ──────────────────────────────────────────────────────────────

function ObbyBuilder.build(parent: Instance): Course
	local folder = Instance.new("Folder")
	folder.Name = "Obby"

	local ctx: Context = {
		folder = folder,
		z = 0,
		y = Config.StartHeight,
		lowestY = Config.StartHeight,
		color = Color3.new(1, 1, 1),
	}
	local checkpoints: { SpawnLocation } = {}
	local stageCount = #Config.Stages

	for index, stage in Config.Stages do
		ctx.color = Color3.fromHSV((index - 1) / stageCount, 0.55, 0.95)

		local sign = string.format(Config.Text.CheckpointSign, index)
		local gap = if index == 1 then 0 else 4
		checkpoints[index] = checkpoint(ctx, index, gap, sign, Color3.fromRGB(80, 255, 120))

		local build = builders[stage.kind]
		assert(build, `Okänd bantyp i Config.Stages: {stage.kind}`)
		build(ctx, math.clamp(stage.difficulty, 1, 3))
	end

	ctx.color = Color3.fromRGB(255, 215, 80)
	checkpoints[stageCount + 1] =
		checkpoint(ctx, stageCount + 1, 4, Config.Text.FinishSign, Color3.fromRGB(255, 230, 0))

	folder.Parent = parent
	return {
		folder = folder,
		checkpoints = checkpoints,
		lowestY = ctx.lowestY,
	}
end

return ObbyBuilder
