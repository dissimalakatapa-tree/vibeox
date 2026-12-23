-- Kör banbyggaren utanför Roblox och skriver resultatet till preview/course.json,
-- som 3D-förhandsvisningen (preview/index.html) läser.
--
-- Kör från projektets rot:  lune run preview/export.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local function loadModule(path: string, env: { [string]: any }): any
	local bytecode = luau.compile(fs.readFile(path))
	return luau.load(bytecode, { debugName = path, environment = env })()
end

local base: { [string]: any } = {}
for name, value in roblox :: any do
	base[name] = value
end
for _, name in { "math", "string", "table", "assert", "typeof", "type", "error", "tostring", "print" } do
	base[name] = (getfenv() :: any)[name]
end

local Config = loadModule("src/shared/Config.luau", base)

-- Byggaren hämtar Config via ReplicatedStorage. Här får den en enkel ersättare.
local configModule = {}
base.game = {
	GetService = function()
		return { Shared = { Config = configModule } }
	end,
}
base.require = function(module)
	assert(module == configModule, "export.luau känner bara till modulen Config")
	return Config
end

local Builder = loadModule("src/server/ObbyBuilder.luau", base)
local course = Builder.build(roblox.Instance.new("Folder"))

local function round(n: number): number
	return math.round(n * 1000) / 1000
end

local function numbers(...: number): { number }
	local list = { ... }
	for i, n in list do
		list[i] = round(n)
	end
	return list
end

local function encodeValue(value: any): any
	if typeof(value) == "CFrame" then
		return numbers(value:GetComponents())
	elseif typeof(value) == "Vector3" then
		return numbers(value.X, value.Y, value.Z)
	elseif typeof(value) == "number" then
		return round(value)
	end
	return value
end

local parts = {}
for _, part in course.folder:GetChildren() do
	local attributes = {}
	for name, value in part:GetAttributes() do
		attributes[name] = encodeValue(value)
	end
	local sign = part:FindFirstChild("Sign")
	local label = if sign then sign:FindFirstChildOfClass("TextLabel") else nil
	table.insert(parts, {
		name = part.Name,
		checkpoint = part.ClassName == "SpawnLocation",
		size = encodeValue(part.Size),
		cframe = encodeValue(part.CFrame),
		color = numbers(part.Color.R, part.Color.G, part.Color.B),
		neon = part.Material == roblox.Enum.Material.Neon,
		tags = part:GetTags(),
		attributes = attributes,
		sign = if label then label.Text else nil,
	})
end

local output = {
	stages = Config.Stages,
	tags = Config.Tags,
	parts = parts,
}
fs.writeFile("preview/course.json", serde.encode("json", output, false) .. "\n")
print(`Skrev preview/course.json: {#parts} delar, {#Config.Stages} banor`)
