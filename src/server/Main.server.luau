--!strict
-- Serverns spellogik: bygger banan, håller reda på vilken bana varje spelare är på,
-- sparar framsteg och ser till att man kommer tillbaka till sin senaste checkpoint.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ObbyBuilder = require(script.Parent.ObbyBuilder)

type Session = {
	stage: number,
	wins: number,
	finishing: boolean,
	lastReset: number,
	stageValue: IntValue,
	winsValue: IntValue,
}

local STAGE_COUNT = #Config.Stages
local FINISH_INDEX = STAGE_COUNT + 1

-- Mallen "Baseplate" i Studio har en bottenplatta och en egen spawn som skulle
-- fånga upp spelare som ramlar. De tas bort så att bara hinderbanan finns kvar.
for _, name in { "Baseplate", "SpawnLocation" } do
	local leftover = workspace:FindFirstChild(name)
	if leftover then
		leftover:Destroy()
	end
end

local course = ObbyBuilder.build(workspace)
local killY = course.lowestY - Config.FallDepth

local sessions: { [Player]: Session } = {}

-- Ger spelaren en ny figur vid sin senaste checkpoint. Väntar tills figuren är laddad.
local function respawn(player: Player)
	local ok, result = pcall(function()
		player:LoadCharacterAsync()
	end)
	if not ok and player:IsDescendantOf(Players) then
		warn(`[Obby] Kunde inte ladda figuren för {player.Name}: {result}`)
	end
end

-- ── Sparade framsteg ────────────────────────────────────────────────────────

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.DataStoreName)
	end)
	if ok then
		store = result
	else
		warn(`[Obby] Framsteg sparas inte i den här sessionen: {result}`)
	end
end

local function loadProgress(player: Player): (number, number)
	if not store then
		return 1, 0
	end
	local dataStore = store
	local ok, result = pcall(function()
		return dataStore:GetAsync(`player_{player.UserId}`)
	end)
	if not ok then
		warn(`[Obby] Kunde inte läsa framsteg för {player.Name}: {result}`)
		return 1, 0
	end
	if typeof(result) ~= "table" then
		return 1, 0
	end
	local stage = if typeof(result.stage) == "number" then result.stage else 1
	local wins = if typeof(result.wins) == "number" then result.wins else 0
	-- Banan kan ha blivit kortare sedan senast, så håll värdet inom giltiga gränser.
	return math.clamp(math.floor(stage), 1, STAGE_COUNT), math.max(0, math.floor(wins))
end

local function saveProgress(player: Player, session: Session)
	if not store then
		return
	end
	local dataStore = store
	local ok, result = pcall(function()
		dataStore:SetAsync(`player_{player.UserId}`, { stage = session.stage, wins = session.wins })
	end)
	if not ok then
		warn(`[Obby] Kunde inte spara framsteg för {player.Name}: {result}`)
	end
end

-- ── Banor och checkpoints ───────────────────────────────────────────────────

local function publish(player: Player, session: Session)
	session.stageValue.Value = session.stage
	session.winsValue.Value = session.wins
	player:SetAttribute("Stage", session.stage)
	player:SetAttribute("Wins", session.wins)
	player.RespawnLocation = course.checkpoints[session.stage]
end

local function onCheckpointTouched(index: number, hit: BasePart)
	local character = hit.Parent
	if not character or not character:IsA("Model") then
		return
	end
	local player = Players:GetPlayerFromCharacter(character)
	local session = if player then sessions[player] else nil
	if not player or not session or session.finishing then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	-- Bara nästa checkpoint i ordningen räknas, så att ingen kan hoppa över banor.
	if index ~= session.stage + 1 then
		return
	end

	if index < FINISH_INDEX then
		session.stage = index
		publish(player, session)
		return
	end

	-- I mål: ge en vinst och skicka sedan tillbaka spelaren till bana 1.
	session.finishing = true
	session.wins += 1
	publish(player, session)
	task.delay(Config.FinishDelay, function()
		if sessions[player] ~= session then
			return
		end
		session.finishing = false
		session.stage = 1
		publish(player, session)
		respawn(player)
	end)
end

for index, pad in course.checkpoints do
	pad.Touched:Connect(function(hit)
		onCheckpointTouched(index, hit)
	end)
end

-- ── Spelare ─────────────────────────────────────────────────────────────────

-- Vi laddar figurerna själva så att ingen hinner spawna innan framstegen är lästa.
Players.CharacterAutoLoads = false

local function onCharacterAdded(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	humanoid.Died:Once(function()
		task.wait(Config.RespawnTime)
		if player.Character == character and sessions[player] then
			respawn(player)
		end
	end)
end

local function onPlayerAdded(player: Player)
	if sessions[player] then
		return
	end

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local stageValue = Instance.new("IntValue")
	stageValue.Name = Config.Text.StageStat
	stageValue.Parent = leaderstats
	local winsValue = Instance.new("IntValue")
	winsValue.Name = Config.Text.WinsStat
	winsValue.Parent = leaderstats

	local session: Session = {
		stage = 1,
		wins = 0,
		finishing = false,
		lastReset = 0,
		stageValue = stageValue,
		winsValue = winsValue,
	}

	local stage, wins = loadProgress(player)
	if not player:IsDescendantOf(Players) then
		return -- lämnade medan vi läste
	end
	session.stage = stage
	session.wins = wins
	sessions[player] = session
	publish(player, session)
	leaderstats.Parent = player

	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	respawn(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	local session = sessions[player]
	if session then
		sessions[player] = nil
		saveProgress(player, session)
	end
end)

game:BindToClose(function()
	for player, session in sessions do
		sessions[player] = nil
		task.spawn(saveProgress, player, session)
	end
	task.wait(2)
end)

-- ── "Tillbaka till checkpoint" från klienten ────────────────────────────────

local remotes = Instance.new("Folder")
remotes.Name = Config.RemotesFolder
local resetRemote = Instance.new("RemoteEvent")
resetRemote.Name = Config.ResetRemote
resetRemote.Parent = remotes
remotes.Parent = ReplicatedStorage

resetRemote.OnServerEvent:Connect(function(player)
	local session = sessions[player]
	if not session or session.finishing then
		return
	end
	local now = os.clock()
	if now - session.lastReset < Config.ResetCooldown then
		return
	end
	session.lastReset = now
	respawn(player)
end)

-- ── Fall ────────────────────────────────────────────────────────────────────

-- Den som ramlar av banan dör direkt i stället för att falla länge.
task.spawn(function()
	while true do
		task.wait(0.25)
		for player in sessions do
			local character = player.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			if character and root and root:IsA("BasePart") and root.Position.Y < killY then
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				if humanoid and humanoid.Health > 0 then
					humanoid.Health = 0
				end
			end
		end
	end
end)
