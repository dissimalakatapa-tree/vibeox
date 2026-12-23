--!strict
-- Skärmtext och knappen "tillbaka till checkpoint".
-- Allt går att göra med handkontroll: inget i spelet kräver mus, tangentbord eller pekskärm.
-- Texten är stor och ligger en bit in från kanterna så att den syns bra på en TV.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local RESET_ACTION = "ObbyResetToCheckpoint"
local RESET_GAMEPAD_KEY = Enum.KeyCode.ButtonY -- visas som triangel på PlayStation
local RESET_KEYBOARD_KEY = Enum.KeyCode.R

local player = Players.LocalPlayer
local stageCount = #Config.Stages

local resetRemote = ReplicatedStorage:WaitForChild(Config.RemotesFolder):WaitForChild(Config.ResetRemote) :: RemoteEvent

-- ── Gränssnitt ──────────────────────────────────────────────────────────────

local gui = Instance.new("ScreenGui")
gui.Name = "ObbyHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

local function makeLabel(name: string, parent: Instance): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Parent = parent
	return label
end

local stageLabel = makeLabel("Stage", gui)
stageLabel.AnchorPoint = Vector2.new(0.5, 0)
stageLabel.Position = UDim2.fromScale(0.5, 0.05)
stageLabel.Size = UDim2.fromScale(0.3, 0.07)

local banner = makeLabel("Banner", gui)
banner.AnchorPoint = Vector2.new(0.5, 0.5)
banner.Position = UDim2.fromScale(0.5, 0.3)
banner.Size = UDim2.fromScale(0.6, 0.1)
banner.TextColor3 = Color3.fromRGB(255, 230, 80)
banner.TextTransparency = 1
banner.TextStrokeTransparency = 1

local hint = Instance.new("Frame")
hint.Name = "ResetHint"
hint.AnchorPoint = Vector2.new(1, 1)
hint.Position = UDim2.fromScale(0.95, 0.93)
hint.Size = UDim2.fromScale(0.26, 0.06)
hint.BackgroundTransparency = 1
hint.Parent = gui

local hintLayout = Instance.new("UIListLayout")
hintLayout.FillDirection = Enum.FillDirection.Horizontal
hintLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
hintLayout.VerticalAlignment = Enum.VerticalAlignment.Center
hintLayout.Padding = UDim.new(0.04, 0)
hintLayout.SortOrder = Enum.SortOrder.LayoutOrder
hintLayout.Parent = hint

local hintIcon = Instance.new("ImageLabel")
hintIcon.Name = "Icon"
hintIcon.BackgroundTransparency = 1
hintIcon.Size = UDim2.fromScale(1, 1)
hintIcon.SizeConstraint = Enum.SizeConstraint.RelativeYY
hintIcon.ScaleType = Enum.ScaleType.Fit
hintIcon.LayoutOrder = 1
hintIcon.Parent = hint

local hintKey = makeLabel("Key", hint)
hintKey.Size = UDim2.fromScale(1, 1)
hintKey.SizeConstraint = Enum.SizeConstraint.RelativeYY
hintKey.LayoutOrder = 1

local hintText = makeLabel("Text", hint)
hintText.Size = UDim2.fromScale(0.75, 0.8)
hintText.TextXAlignment = Enum.TextXAlignment.Left
hintText.Text = Config.Text.ResetHint
hintText.LayoutOrder = 2

gui.Parent = player:WaitForChild("PlayerGui")

-- ── Bana och meddelanden ────────────────────────────────────────────────────

local bannerTween: Tween? = nil

local function showBanner(text: string, seconds: number)
	if bannerTween then
		bannerTween:Cancel()
	end
	banner.Text = text
	banner.TextTransparency = 0
	banner.TextStrokeTransparency = 0.4
	local tween = TweenService:Create(
		banner,
		TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, seconds),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	)
	bannerTween = tween
	tween:Play()
end

local function readNumber(name: string, default: number): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" then value else default
end

local lastStage = readNumber("Stage", 1)
local lastWins = readNumber("Wins", 0)

local function updateStage()
	local stage = readNumber("Stage", 1)
	stageLabel.Text = string.format(Config.Text.StageLabel, stage, stageCount)
	if stage > lastStage then
		showBanner(Config.Text.CheckpointReached, 1.2)
	end
	lastStage = stage
end

local function updateWins()
	local wins = readNumber("Wins", 0)
	if wins > lastWins then
		showBanner(Config.Text.Finished, Config.FinishDelay - 1)
	end
	lastWins = wins
end

player:GetAttributeChangedSignal("Stage"):Connect(updateStage)
player:GetAttributeChangedSignal("Wins"):Connect(updateWins)
updateStage()

-- ── Tillbaka till checkpoint ────────────────────────────────────────────────

ContextActionService:BindAction(RESET_ACTION, function(_, inputState)
	if inputState == Enum.UserInputState.Begin then
		resetRemote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, RESET_GAMEPAD_KEY, RESET_KEYBOARD_KEY)
ContextActionService:SetTitle(RESET_ACTION, Config.Text.ResetButton)

-- Visa rätt knapp för det som spelaren faktiskt håller i handen.
local function updateHint()
	local inputType = UserInputService:GetLastInputType()
	local isGamepad = inputType.Name:match("^Gamepad") ~= nil
	local isTouch = inputType == Enum.UserInputType.Touch

	hint.Visible = not isTouch -- på pekskärm finns en egen knapp på skärmen
	hintIcon.Visible = isGamepad
	hintKey.Visible = not isGamepad
	if isGamepad then
		-- Ger rätt bild för plattformen: triangel på PlayStation, Y på Xbox.
		hintIcon.Image = UserInputService:GetImageForKeyCode(RESET_GAMEPAD_KEY)
	else
		hintKey.Text = `[{UserInputService:GetStringForKeyCode(RESET_KEYBOARD_KEY)}]`
	end
end

UserInputService.LastInputTypeChanged:Connect(updateHint)
updateHint()
