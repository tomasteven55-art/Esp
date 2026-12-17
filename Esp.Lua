-- LocalScript: Visor / Espía de Jugadores (Espiar todos ON/OFF con auto-espía a nuevos jugadores)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

-- Contenedor seguro para que persista al morir hasta salir del juego
local function getGuiParent()
	local ok, coreGui = pcall(function()
		return game:GetService("CoreGui")
	end)
	if ok and coreGui then
		local testOk = pcall(function()
			local f = Instance.new("Folder")
			f.Name = "EspiaTestFolder"
			f.Parent = coreGui
			f:Destroy()
		end)
		if testOk then
			return coreGui
		end
	end
	return LocalPlayer:WaitForChild("PlayerGui")
end

local guiParent = getGuiParent()
local oldGui = guiParent:FindFirstChild("EspiaJugadoresUI")
if oldGui then
	oldGui:Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "EspiaJugadoresUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.IgnoreGuiInset = true
ScreenGui.Parent = guiParent

-- Capa limpia para mostrar Nombre - X m encima de cada jugador espiado
local LabelsLayer = Instance.new("Frame")
LabelsLayer.Name = "LabelsLayer"
LabelsLayer.Size = UDim2.new(1, 0, 1, 0)
LabelsLayer.BackgroundTransparency = 1
LabelsLayer.ZIndex = 10
LabelsLayer.Parent = ScreenGui

-- Estado de jugadores espiados y modos ON/OFF
local spiedPlayers = {}
local showNames = true
local spyAllMode = false

-- Paleta de colores vivos para diferenciar múltiples objetivos
local palette = {
	Color3.fromRGB(0, 195, 255),
	Color3.fromRGB(255, 175, 0),
	Color3.fromRGB(70, 255, 135),
	Color3.fromRGB(255, 90, 155),
	Color3.fromRGB(185, 115, 255),
	Color3.fromRGB(255, 235, 65),
}
local colorIndex = 0

local function nextColor()
	colorIndex += 1
	return palette[((colorIndex - 1) % #palette) + 1]
end

local function getPartPosition(model)
	if not model then return nil end
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position
	end
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return head.Position
	end
	local anyPart = model:FindFirstChildWhichIsA("BasePart")
	return anyPart and anyPart.Position or nil
end

local function getOriginPosition()
	local myPos = getPartPosition(LocalPlayer.Character)
	if myPos then
		return myPos
	end
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.Position or nil
end

local function getDistanceMeters(targetPlayer)
	local originPos = getOriginPosition()
	local targetPos = getPartPosition(targetPlayer.Character)
	if not originPos or not targetPos then
		return nil
	end
	local studs = (originPos - targetPos).Magnitude
	return math.round(studs / 3.57)
end

local function createScreenLabel(color)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0, 260, 0, 20)
	lbl.AnchorPoint = Vector2.new(0.5, 1)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = color
	lbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	lbl.TextStrokeTransparency = 0.15
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 11
	lbl.TextWrapped = false
	lbl.ZIndex = 20
	lbl.Visible = false
	lbl.Parent = LabelsLayer
	return lbl
end

local function ensureHighlight(player, data)
	local char = player.Character
	if not char then
		if data.Highlight then
			data.Highlight:Destroy()
			data.Highlight = nil
		end
		return
	end

	local hl = data.Highlight
	if not hl or not hl.Parent then
		hl = Instance.new("Highlight")
		hl.Name = "EspiaHighlight"
		hl.FillTransparency = 0.45
		hl.OutlineTransparency = 0
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		data.Highlight = hl
	end

	hl.Adornee = char
	hl.FillColor = data.Color
	hl.OutlineColor = data.Color
	if hl.Parent ~= char then
		hl.Parent = char
	end
end

local refreshListUI
local updateSpyAllButtonUI

local function stopSpying(player, skipRefresh)
	local data = spiedPlayers[player]
	if data then
		if data.CharConn then
			data.CharConn:Disconnect()
		end
		if data.Highlight then
			data.Highlight:Destroy()
		end
		if data.NameLabel then
			data.NameLabel:Destroy()
		end
		spiedPlayers[player] = nil
	end
	if not skipRefresh and refreshListUI then
		refreshListUI()
	end
end

local function stopSpyingAll(turnOffMode)
	if turnOffMode then
		spyAllMode = false
		if updateSpyAllButtonUI then
			updateSpyAllButtonUI()
		end
	end
	local targets = {}
	for plr in pairs(spiedPlayers) do
		table.insert(targets, plr)
	end
	for _, plr in ipairs(targets) do
		stopSpying(plr, true)
	end
	if refreshListUI then
		refreshListUI()
	end
end

local function startSpying(player, skipRefresh)
	if not player or player == LocalPlayer or not player.Parent then
		return
	end

	if spiedPlayers[player] then
		ensureHighlight(player, spiedPlayers[player])
		if not skipRefresh and refreshListUI then
			refreshListUI()
		end
		return
	end

	local color = nextColor()
	local data = {
		Player = player,
		Color = color,
		Highlight = nil,
		NameLabel = createScreenLabel(color),
		CharConn = nil,
	}

	data.CharConn = player.CharacterAdded:Connect(function()
		if spiedPlayers[player] then
			ensureHighlight(player, data)
		end
	end)

	spiedPlayers[player] = data
	ensureHighlight(player, data)

	if not skipRefresh and refreshListUI then
		refreshListUI()
	end
end

local function startSpyingAll()
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			startSpying(plr, true)
		end
	end
	if refreshListUI then
		refreshListUI()
	end
end

local function setSpyAllMode(enabled)
	spyAllMode = enabled
	if updateSpyAllButtonUI then
		updateSpyAllButtonUI()
	end
	if spyAllMode then
		startSpyingAll()
	else
		stopSpyingAll(false)
	end
end

-- Un clic espía; otro clic en la misma persona deja de espiarla
local function toggleSpying(player)
	if spiedPlayers[player] then
		stopSpying(player)
	else
		startSpying(player)
	end
end

-- ==================== INTERFAZ (CAJÓN COMPACTO ARRASTRABLE) ====================

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 310, 0, 250)
MainFrame.Position = UDim2.new(0, 30, 0, 80)
MainFrame.BackgroundColor3 = Color3.fromRGB(22, 24, 31)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.ZIndex = 30
MainFrame.Parent = ScreenGui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 12)
mainCorner.Parent = MainFrame

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = Color3.fromRGB(55, 62, 80)
mainStroke.Thickness = 1.5
mainStroke.Parent = MainFrame

-- Barra superior (arrastrable en todas direcciones + minimizar/maximizar)
local TopBar = Instance.new("Frame")
TopBar.Name = "TopBar"
TopBar.Size = UDim2.new(1, 0, 0, 38)
TopBar.BackgroundColor3 = Color3.fromRGB(32, 36, 46)
TopBar.BorderSizePixel = 0
TopBar.Active = true
TopBar.ZIndex = 31
TopBar.Parent = MainFrame

local topCorner = Instance.new("UICorner")
topCorner.CornerRadius = UDim.new(0, 12)
topCorner.Parent = TopBar

local topCover = Instance.new("Frame")
topCover.Size = UDim2.new(1, 0, 0, 12)
topCover.Position = UDim2.new(0, 0, 1, -12)
topCover.BackgroundColor3 = Color3.fromRGB(32, 36, 46)
topCover.BorderSizePixel = 0
topCover.ZIndex = 31
topCover.Parent = TopBar

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -46, 1, 0)
TitleLabel.Position = UDim2.new(0, 10, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "Radar"
TitleLabel.TextColor3 = Color3.fromRGB(240, 244, 255)
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextSize = 13
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.TextTruncate = Enum.TextTruncate.AtEnd
TitleLabel.ZIndex = 32
TitleLabel.Parent = TopBar

local MinMaxBtn = Instance.new("TextButton")
MinMaxBtn.Name = "MinMaxBtn"
MinMaxBtn.Size = UDim2.new(0, 28, 0, 26)
MinMaxBtn.Position = UDim2.new(1, -33, 0.5, -13)
MinMaxBtn.BackgroundColor3 = Color3.fromRGB(50, 58, 76)
MinMaxBtn.Text = "—"
MinMaxBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
MinMaxBtn.Font = Enum.Font.GothamBold
MinMaxBtn.TextSize = 14
MinMaxBtn.ZIndex = 32
MinMaxBtn.Parent = TopBar

local minMaxCorner = Instance.new("UICorner")
minMaxCorner.CornerRadius = UDim.new(0, 7)
minMaxCorner.Parent = MinMaxBtn

-- Arrastre libre en todas direcciones (ratón y táctil)
do
	local dragging = false
	local dragInput = nil
	local dragStart = nil
	local startPos = nil

	local function updateDrag(input)
		local delta = input.Position - dragStart
		MainFrame.Position = UDim2.new(
			startPos.X.Scale,
			startPos.X.Offset + delta.X,
			startPos.Y.Scale,
			startPos.Y.Offset + delta.Y
		)
	end

	TopBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = MainFrame.Position

			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	TopBar.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging and input == dragInput then
			updateDrag(input)
		end
	end)
end

-- Cuerpo del cajón
local BodyFrame = Instance.new("Frame")
BodyFrame.Name = "BodyFrame"
BodyFrame.Size = UDim2.new(1, -16, 1, -46)
BodyFrame.Position = UDim2.new(0, 8, 0, 42)
BodyFrame.BackgroundTransparency = 1
BodyFrame.ZIndex = 31
BodyFrame.Parent = MainFrame

local minimized = false
local expandedSize = MainFrame.Size
local minimizedSize = UDim2.new(0, 106, 0, 38)

MinMaxBtn.Activated:Connect(function()
	minimized = not minimized
	if minimized then
		expandedSize = MainFrame.Size
		BodyFrame.Visible = false
		topCover.Visible = false
		TitleLabel.Text = "Radar"
		MainFrame.Size = minimizedSize
		MinMaxBtn.Text = "+"
	else
		MainFrame.Size = expandedSize
		BodyFrame.Visible = true
		topCover.Visible = true
		TitleLabel.Text = "Radar"
		MinMaxBtn.Text = "—"
	end
end)

-- 1. Fila de botones arriba del cajón (deslizable horizontalmente para mover hacia un lado)
local ActionBar = Instance.new("ScrollingFrame")
ActionBar.Name = "ActionBar"
ActionBar.Size = UDim2.new(1, 0, 0, 32)
ActionBar.Position = UDim2.new(0, 0, 0, 0)
ActionBar.BackgroundTransparency = 1
ActionBar.BorderSizePixel = 0
ActionBar.ScrollBarThickness = 3
ActionBar.ScrollingDirection = Enum.ScrollingDirection.X
ActionBar.AutomaticCanvasSize = Enum.AutomaticSize.X
ActionBar.CanvasSize = UDim2.new(0, 0, 0, 0)
ActionBar.ZIndex = 32
ActionBar.Parent = BodyFrame

local aLayout = Instance.new("UIListLayout")
aLayout.FillDirection = Enum.FillDirection.Horizontal
aLayout.Padding = UDim.new(0, 6)
aLayout.SortOrder = Enum.SortOrder.LayoutOrder
aLayout.VerticalAlignment = Enum.VerticalAlignment.Center
aLayout.Parent = ActionBar

local function makeActionBtn(name, text, bgColor, widthPx)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = UDim2.new(0, widthPx, 0, 25)
	btn.BackgroundColor3 = bgColor
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 10
	btn.Text = text
	btn.ZIndex = 33
	btn.Parent = ActionBar

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 7)
	corner.Parent = btn

	return btn
end

local StopAllBtn = makeActionBtn("StopAllBtn", "Dejar de espiar todos", Color3.fromRGB(165, 42, 58), 118)
local SpyAllToggleBtn = makeActionBtn("SpyAllToggleBtn", "Espiar todos: OFF", Color3.fromRGB(45, 50, 62), 112)
local RefreshBtn = makeActionBtn("RefreshBtn", "Actualizar lista", Color3.fromRGB(45, 52, 68), 92)
local NamesToggleBtn = makeActionBtn("NamesToggleBtn", "Nombres: ON", Color3.fromRGB(32, 58, 92), 92)

local spyAllStroke = Instance.new("UIStroke")
spyAllStroke.Color = Color3.fromRGB(0, 195, 255)
spyAllStroke.Thickness = 1.6
spyAllStroke.Enabled = false
spyAllStroke.Parent = SpyAllToggleBtn

local namesStroke = Instance.new("UIStroke")
namesStroke.Color = Color3.fromRGB(0, 195, 255)
namesStroke.Thickness = 1.6
namesStroke.Parent = NamesToggleBtn

updateSpyAllButtonUI = function()
	if spyAllMode then
		SpyAllToggleBtn.Text = "Espiar todos: ON"
		SpyAllToggleBtn.BackgroundColor3 = Color3.fromRGB(32, 58, 92)
		spyAllStroke.Enabled = true
	else
		SpyAllToggleBtn.Text = "Espiar todos: OFF"
		SpyAllToggleBtn.BackgroundColor3 = Color3.fromRGB(45, 50, 62)
		spyAllStroke.Enabled = false
	end
end

local function updateNamesButtonUI()
	if showNames then
		NamesToggleBtn.Text = "Nombres: ON"
		NamesToggleBtn.BackgroundColor3 = Color3.fromRGB(32, 58, 92)
		namesStroke.Enabled = true
	else
		NamesToggleBtn.Text = "Nombres: OFF"
		NamesToggleBtn.BackgroundColor3 = Color3.fromRGB(45, 50, 62)
		namesStroke.Enabled = false
	end
end

SpyAllToggleBtn.Activated:Connect(function()
	setSpyAllMode(not spyAllMode)
end)

NamesToggleBtn.Activated:Connect(function()
	showNames = not showNames
	updateNamesButtonUI()
end)

StopAllBtn.Activated:Connect(function()
	stopSpyingAll(true)
end)

updateSpyAllButtonUI()
updateNamesButtonUI()

-- 2. Lista desplazable de jugadores (1 clic espía / otro clic deja de espiar)
local PlayersScroll = Instance.new("ScrollingFrame")
PlayersScroll.Name = "PlayersScroll"
PlayersScroll.Size = UDim2.new(1, 0, 1, -36)
PlayersScroll.Position = UDim2.new(0, 0, 0, 36)
PlayersScroll.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
PlayersScroll.BorderSizePixel = 0
PlayersScroll.ScrollBarThickness = 5
PlayersScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
PlayersScroll.ZIndex = 32
PlayersScroll.Parent = BodyFrame

local pScrollCorner = Instance.new("UICorner")
pScrollCorner.CornerRadius = UDim.new(0, 8)
pScrollCorner.Parent = PlayersScroll

local pLayout = Instance.new("UIListLayout")
pLayout.Padding = UDim.new(0, 5)
pLayout.SortOrder = Enum.SortOrder.Name
pLayout.Parent = PlayersScroll

local pPad = Instance.new("UIPadding")
pPad.PaddingTop = UDim.new(0, 6)
pPad.PaddingBottom = UDim.new(0, 6)
pPad.PaddingLeft = UDim.new(0, 6)
pPad.PaddingRight = UDim.new(0, 6)
pPad.Parent = PlayersScroll

local function updateCanvasSize()
	PlayersScroll.CanvasSize = UDim2.new(0, 0, 0, pLayout.AbsoluteContentSize.Y + 14)
end

pLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateCanvasSize)

refreshListUI = function()
	for _, child in ipairs(PlayersScroll:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	local others = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			table.insert(others, plr)
		end
	end

	if #others == 0 then
		local emptyLbl = Instance.new("TextLabel")
		emptyLbl.Size = UDim2.new(1, 0, 0, 28)
		emptyLbl.BackgroundTransparency = 1
		emptyLbl.Text = "No hay otros jugadores en el servidor."
		emptyLbl.TextColor3 = Color3.fromRGB(150, 158, 178)
		emptyLbl.Font = Enum.Font.Gotham
		emptyLbl.TextSize = 12
		emptyLbl.ZIndex = 33
		emptyLbl.Parent = PlayersScroll
	else
		for _, plr in ipairs(others) do
			local data = spiedPlayers[plr]
			local isSpied = data ~= nil

			local rowBtn = Instance.new("TextButton")
			rowBtn.Size = UDim2.new(1, 0, 0, 28)
			rowBtn.BackgroundColor3 = isSpied and Color3.fromRGB(0, 110, 195) or Color3.fromRGB(40, 45, 58)
			rowBtn.TextColor3 = isSpied and data.Color or Color3.fromRGB(255, 255, 255)
			rowBtn.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
			rowBtn.TextStrokeTransparency = isSpied and 0.35 or 1
			rowBtn.Font = Enum.Font.GothamBold
			rowBtn.TextSize = 12
			rowBtn.TextXAlignment = Enum.TextXAlignment.Left
			rowBtn.Text = (isSpied and "  [Espiando] " or "  ") .. plr.DisplayName .. " (@" .. plr.Name .. ")"
			rowBtn.ZIndex = 33
			rowBtn.Parent = PlayersScroll

			local rCorner = Instance.new("UICorner")
			rCorner.CornerRadius = UDim.new(0, 6)
			rCorner.Parent = rowBtn

			local targetPlr = plr
			rowBtn.Activated:Connect(function()
				toggleSpying(targetPlr)
			end)
		end
	end

	updateCanvasSize()
end

RefreshBtn.Activated:Connect(refreshListUI)

Players.PlayerAdded:Connect(function(plr)
	if spyAllMode and plr ~= LocalPlayer then
		startSpying(plr, true)
	end
	refreshListUI()
end)

Players.PlayerRemoving:Connect(function(plr)
	if spiedPlayers[plr] then
		stopSpying(plr)
	else
		refreshListUI()
	end
end)

-- Actualizar contorno y etiqueta ("Nombre - 120 m") en tiempo real sin límite de distancia
RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	for plr, data in pairs(spiedPlayers) do
		if not plr.Parent then
			stopSpying(plr)
		else
			ensureHighlight(plr, data)

			local lbl = data.NameLabel
			if not lbl or not lbl.Parent then
				lbl = createScreenLabel(data.Color)
				data.NameLabel = lbl
			end

			if not showNames then
				lbl.Visible = false
			else
				lbl.TextColor3 = data.Color
				local dist = getDistanceMeters(plr)
				lbl.Text = plr.DisplayName .. " - " .. tostring(dist or 0) .. " m"

				local targetPos = getPartPosition(plr.Character)
				if cam and targetPos then
					local abovePos = targetPos + Vector3.new(0, 3.6, 0)
					local screenPos, onScreen = cam:WorldToViewportPoint(abovePos)
					if onScreen and screenPos.Z > 0 then
						lbl.Position = UDim2.fromOffset(screenPos.X, screenPos.Y)
						lbl.Visible = true
					else
						lbl.Visible = false
					end
				else
					lbl.Visible = false
				end
			end
		end
	end
end)

refreshListUI()
