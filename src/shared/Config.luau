--!strict
-- Alla inställningar för spelet på ett ställe. Ändra här för att göra om banan.

export type StageKind = "jumps" | "lava" | "movers" | "blinkers" | "beam" | "spinner"
export type Stage = { kind: StageKind, difficulty: number }

local Config = {}

-- Banorna byggs i den här ordningen. difficulty är 1 (lätt), 2 eller 3 (svår).
Config.Stages = {
	{ kind = "jumps", difficulty = 1 },
	{ kind = "lava", difficulty = 1 },
	{ kind = "movers", difficulty = 1 },
	{ kind = "blinkers", difficulty = 1 },
	{ kind = "beam", difficulty = 1 },
	{ kind = "spinner", difficulty = 1 },
	{ kind = "jumps", difficulty = 3 },
	{ kind = "movers", difficulty = 2 },
	{ kind = "lava", difficulty = 3 },
	{ kind = "blinkers", difficulty = 3 },
	{ kind = "beam", difficulty = 3 },
	{ kind = "spinner", difficulty = 3 },
} :: { Stage }

Config.StartHeight = 40 -- höjden (Y) där banan börjar
Config.FallDepth = 45 -- faller man så här långt under banans lägsta punkt dör man
Config.RespawnTime = 1.2 -- sekunder innan man kommer tillbaka efter att ha dött
Config.ResetCooldown = 1 -- minsta tid mellan två "tillbaka till checkpoint"
Config.FinishDelay = 5 -- sekunder i mål innan man börjar om från bana 1
Config.DataStoreName = "VibeObby_v1"

-- Namn som delas mellan server och klient.
Config.Tags = {
	Kill = "ObbyKill",
	Mover = "ObbyMover",
	Spinner = "ObbySpinner",
	Blinker = "ObbyBlinker",
}
Config.RemotesFolder = "ObbyRemotes"
Config.ResetRemote = "ResetToCheckpoint"

-- All text som spelaren ser.
Config.Text = {
	StageStat = "Bana",
	WinsStat = "Vinster",
	StageLabel = "Bana %d / %d",
	CheckpointSign = "Bana %d",
	FinishSign = "MÅL",
	ResetHint = "Till checkpoint",
	ResetButton = "Reset",
	CheckpointReached = "Checkpoint!",
	Finished = "Du klarade hela banan!",
}

return Config
