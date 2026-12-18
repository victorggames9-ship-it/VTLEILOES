--[[
    VTLEIloes V1.3
    Anime Pixels Legends | Delta Mobile

    Diagnostico da interface de leiloes e vendas.
    Esta versao identifica textos visiveis da interface.
    NAO envia lances, NAO compra itens e NAO publica anuncios.

    Para usar:
    1. Abra a tela de leiloes/vendas no jogo.
    2. Execute este arquivo no executor.
    3. Toque em ANALISAR.
    4. Confira os textos encontrados na janela.
    5. (Opcional) Toque em COPIAR para copiar os textos.

    Mudancas da V1.3:
    - Janela arrastavel apenas pela barra do topo (nao briga mais com a rolagem).
    - Arrastar corrigido para funcionar com UIScale e com multitoque.
    - Janela nao sai mais da tela.
    - Varredura em lotes (nao trava o celular em interfaces grandes).
    - Contagem de componentes visiveis corrigida (antes parava em 80).
    - Ignora textos totalmente transparentes e componentes sem tamanho.
    - Botoes maiores para toque e texto um pouco maior.
    - Botao COPIAR e protecao contra toques repetidos em ANALISAR.
    - Constantes agrupadas em CONFIG.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
    warn("[VTLEIloes] Jogador local indisponivel.")
    return
end

local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local ENV = (getgenv and getgenv()) or _G

local CONFIG = {
    VERSION = "V1.3",
    BASE_WIDTH = 310,
    BASE_HEIGHT = 378,
    MIN_SCALE = 0.72,
    SCREEN_MARGIN = 12,
    MAX_RESULTS = 80,
    YIELD_EVERY = 250, -- a cada N objetos, cede tempo ao jogo
}

local TEXT_CLASSES = {
    TextLabel = true,
    TextButton = true,
    TextBox = true,
}

-- Encerra uma versao anterior sem interromper esta execucao.
if type(ENV.VTLEIloes_Stop) == "function" then
    pcall(ENV.VTLEIloes_Stop)
end

local running = true
local scanning = false
local scanGeneration = 0
local lastResults = {}
local connections = {}

local function track(connection)
    if connection then
        table.insert(connections, connection)
    end
    return connection
end

local function disconnectAll()
    for _, connection in ipairs(connections) do
        pcall(function()
            connection:Disconnect()
        end)
    end
    table.clear(connections)
end

local oldGui = PlayerGui:FindFirstChild("VTLEIloesUI")
if oldGui then
    oldGui:Destroy()
end

------------------------------------------------------------------
-- Interface
------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "VTLEIloesUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 999
gui.Parent = PlayerGui

local frame = Instance.new("Frame")
frame.Name = "Main"
frame.AnchorPoint = Vector2.new(0.5, 0)
frame.Size = UDim2.new(0, CONFIG.BASE_WIDTH, 0, CONFIG.BASE_HEIGHT)
frame.Position = UDim2.new(0.5, 0, 0.12, 0)
frame.BackgroundColor3 = Color3.fromRGB(22, 23, 34)
frame.BorderSizePixel = 0
frame.Active = true
frame.Parent = gui

local frameCorner = Instance.new("UICorner")
frameCorner.CornerRadius = UDim.new(0, 12)
frameCorner.Parent = frame

local frameStroke = Instance.new("UIStroke")
frameStroke.Color = Color3.fromRGB(125, 91, 205)
frameStroke.Thickness = 1.4
frameStroke.Parent = frame

local scale = Instance.new("UIScale")
scale.Parent = frame

-- Mantem a janela inteira dentro da tela.
local function clampToScreen()
    if not running then
        return
    end

    local area = gui.AbsoluteSize
    local size = frame.AbsoluteSize
    local position = frame.AbsolutePosition
    local dx, dy = 0, 0

    if position.X < 0 then
        dx = -position.X
    elseif position.X + size.X > area.X then
        dx = area.X - (position.X + size.X)
    end

    if position.Y < 0 then
        dy = -position.Y
    elseif position.Y + size.Y > area.Y then
        dy = area.Y - (position.Y + size.Y)
    end

    if dx ~= 0 or dy ~= 0 then
        local current = frame.Position
        frame.Position = UDim2.new(
            current.X.Scale, current.X.Offset + dx / scale.Scale,
            current.Y.Scale, current.Y.Offset + dy / scale.Scale
        )
    end
end

local function updateScale()
    local camera = workspace.CurrentCamera
    if not camera then
        return
    end

    local viewport = camera.ViewportSize
    local margin = CONFIG.SCREEN_MARGIN * 2
    local widthScale = (viewport.X - margin) / CONFIG.BASE_WIDTH
    local heightScale = (viewport.Y - margin - 16) / CONFIG.BASE_HEIGHT
    scale.Scale = math.clamp(
        math.min(widthScale, heightScale, 1),
        CONFIG.MIN_SCALE,
        1
    )
    task.defer(clampToScreen)
end

updateScale()
if workspace.CurrentCamera then
    track(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale))
end

local function makeLabel(name, text, position, size, fontSize, color)
    local label = Instance.new("TextLabel")
    label.Name = name
    label.Position = position
    label.Size = size
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = color or Color3.fromRGB(235, 235, 245)
    label.Font = Enum.Font.Gotham
    label.TextSize = fontSize or 12
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextYAlignment = Enum.TextYAlignment.Center
    label.TextWrapped = true
    label.Parent = frame
    return label
end

-- Barra do topo: unica area usada para arrastar a janela.
local dragBar = Instance.new("Frame")
dragBar.Name = "DragBar"
dragBar.Size = UDim2.new(1, 0, 0, 56)
dragBar.BackgroundTransparency = 1
dragBar.Active = true
dragBar.Parent = frame

local title = makeLabel(
    "Title",
    "VTLEIloes | LEILOES",
    UDim2.fromOffset(12, 8),
    UDim2.new(1, -24, 0, 27),
    16,
    Color3.fromRGB(195, 170, 255)
)
title.Font = Enum.Font.GothamBold

makeLabel(
    "Subtitle",
    CONFIG.VERSION .. " - Diagnostico da interface (arraste por aqui)",
    UDim2.fromOffset(12, 36),
    UDim2.new(1, -24, 0, 18),
    10,
    Color3.fromRGB(155, 155, 175)
)

local statusLabel = makeLabel(
    "Status",
    "Status: Script carregado.",
    UDim2.fromOffset(12, 59),
    UDim2.new(1, -24, 0, 30),
    11,
    Color3.fromRGB(110, 220, 160)
)

local countLabel = makeLabel(
    "Count",
    "Elementos visiveis: aguardando analise.",
    UDim2.fromOffset(12, 91),
    UDim2.new(1, -24, 0, 22),
    10,
    Color3.fromRGB(205, 205, 220)
)

local resultTitle = makeLabel(
    "ResultTitle",
    "RESULTADOS ENCONTRADOS",
    UDim2.fromOffset(12, 117),
    UDim2.new(1, -24, 0, 18),
    10,
    Color3.fromRGB(195, 170, 255)
)
resultTitle.Font = Enum.Font.GothamBold

local resultsFrame = Instance.new("ScrollingFrame")
resultsFrame.Name = "Results"
resultsFrame.Position = UDim2.fromOffset(12, 139)
resultsFrame.Size = UDim2.new(1, -24, 0, 150)
resultsFrame.BackgroundColor3 = Color3.fromRGB(15, 16, 25)
resultsFrame.BorderSizePixel = 0
resultsFrame.ScrollBarThickness = 4
resultsFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
resultsFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
resultsFrame.ScrollingDirection = Enum.ScrollingDirection.Y
resultsFrame.Parent = frame

local resultsCorner = Instance.new("UICorner")
resultsCorner.CornerRadius = UDim.new(0, 7)
resultsCorner.Parent = resultsFrame

local resultsPadding = Instance.new("UIPadding")
resultsPadding.PaddingTop = UDim.new(0, 7)
resultsPadding.PaddingBottom = UDim.new(0, 7)
resultsPadding.PaddingLeft = UDim.new(0, 8)
resultsPadding.PaddingRight = UDim.new(0, 8)
resultsPadding.Parent = resultsFrame

local resultsLayout = Instance.new("UIListLayout")
resultsLayout.Padding = UDim.new(0, 5)
resultsLayout.SortOrder = Enum.SortOrder.LayoutOrder
resultsLayout.Parent = resultsFrame

local function clearResults()
    for _, child in ipairs(resultsFrame:GetChildren()) do
        if child:IsA("TextLabel") then
            child:Destroy()
        end
    end
end

local function addResult(text, index)
    local label = Instance.new("TextLabel")
    label.Name = "Result_" .. tostring(index)
    label.LayoutOrder = index
    label.Size = UDim2.new(1, -4, 0, 0)
    label.AutomaticSize = Enum.AutomaticSize.Y
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = Color3.fromRGB(225, 225, 238)
    label.Font = Enum.Font.Gotham
    label.TextSize = 11
    label.TextWrapped = true
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextYAlignment = Enum.TextYAlignment.Top
    label.Parent = resultsFrame
end

local function makeButton(name, text, position, size, color)
    local button = Instance.new("TextButton")
    button.Name = name
    button.Position = position
    button.Size = size
    button.BackgroundColor3 = color
    button.BorderSizePixel = 0
    button.Text = text
    button.TextColor3 = Color3.new(1, 1, 1)
    button.Font = Enum.Font.GothamBold
    button.TextSize = 12
    button.AutoButtonColor = true
    button.Parent = frame

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 7)
    corner.Parent = button

    return button
end

-- Duas linhas de botoes, todos com 32 px de altura (mais facil de tocar).
local HALF_WIDTH = UDim2.new(0.5, -18, 0, 32)

local analyzeButton = makeButton(
    "Analyze", "ANALISAR",
    UDim2.fromOffset(12, 297), HALF_WIDTH,
    Color3.fromRGB(104, 73, 175)
)
local clearButton = makeButton(
    "Clear", "LIMPAR",
    UDim2.new(0.5, 6, 0, 297), HALF_WIDTH,
    Color3.fromRGB(65, 75, 100)
)
local copyButton = makeButton(
    "Copy", "COPIAR",
    UDim2.fromOffset(12, 335), HALF_WIDTH,
    Color3.fromRGB(50, 110, 120)
)
local closeButton = makeButton(
    "Close", "FECHAR",
    UDim2.new(0.5, 6, 0, 335), HALF_WIDTH,
    Color3.fromRGB(135, 58, 68)
)

------------------------------------------------------------------
-- Arrastar a janela (toque ou mouse), somente pela barra do topo
------------------------------------------------------------------

local dragging = false
local dragInput
local dragStart
local startPosition

track(dragBar.InputBegan:Connect(function(input)
    if dragging then
        return
    end

    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragInput = input
        dragStart = input.Position
        startPosition = frame.Position

        local stateConnection
        stateConnection = input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
                dragInput = nil
                if stateConnection then
                    stateConnection:Disconnect()
                end
                clampToScreen()
            end
        end)
        track(stateConnection)
    end
end))

track(UserInputService.InputChanged:Connect(function(input)
    if not dragging then
        return
    end

    -- Mouse: o movimento chega como MouseMovement.
    -- Toque: o mesmo objeto de input que iniciou o arraste e atualizado.
    local isMove = input.UserInputType == Enum.UserInputType.MouseMovement
        or input == dragInput
    if not isMove then
        return
    end

    -- Divide pela escala porque a janela esta dentro de um UIScale.
    local delta = (input.Position - dragStart) / scale.Scale
    frame.Position = UDim2.new(
        startPosition.X.Scale, startPosition.X.Offset + delta.X,
        startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
    )
end))

------------------------------------------------------------------
-- Leitura dos textos visiveis (somente leitura)
------------------------------------------------------------------

local function isActuallyVisible(instance)
    local current = instance
    while current and current ~= PlayerGui do
        if current:IsA("GuiObject") and not current.Visible then
            return false
        end
        if current:IsA("ScreenGui") and not current.Enabled then
            return false
        end
        current = current.Parent
    end
    return current == PlayerGui
end

local function normalizeText(value)
    value = tostring(value or "")
    value = value:gsub("%c", " ")
    value = value:gsub("%s+", " ")
    return value:match("^%s*(.-)%s*$") or ""
end

-- Retorna: lista de textos unicos, total de componentes visiveis, se foi limitado.
-- Retorna nil se a leitura foi cancelada.
local function scanVisibleText(generation)
    local found, seen = {}, {}
    local scanned = 0
    local visited = 0
    local truncated = false

    for _, object in ipairs(PlayerGui:GetDescendants()) do
        visited += 1
        if visited % CONFIG.YIELD_EVERY == 0 then
            task.wait()
            if not running or generation ~= scanGeneration then
                return nil
            end
        end

        if TEXT_CLASSES[object.ClassName]
            and not object:IsDescendantOf(gui)
            and object.TextTransparency < 1
            and object.AbsoluteSize.X > 0
            and object.AbsoluteSize.Y > 0
            and isActuallyVisible(object) then
            scanned += 1
            local value = normalizeText(object.Text)
            if value ~= "" and not seen[value] then
                seen[value] = true
                if #found < CONFIG.MAX_RESULTS then
                    table.insert(found, value)
                else
                    truncated = true
                end
            end
        end
    end

    return found, scanned, truncated
end

local function setStatus(message, color)
    statusLabel.Text = "Status: " .. message
    statusLabel.TextColor3 = color or Color3.fromRGB(110, 220, 160)
end

local function analyze()
    if not running or scanning then
        return
    end

    scanning = true
    scanGeneration += 1
    local thisScan = scanGeneration
    setStatus("Analisando textos visiveis...", Color3.fromRGB(245, 205, 110))
    analyzeButton.Text = "ANALISANDO..."

    task.spawn(function()
        local ok, results, scanned, truncated = pcall(scanVisibleText, thisScan)
        if not running or thisScan ~= scanGeneration then
            return -- cancelado por LIMPAR, FECHAR ou nova execucao
        end

        scanning = false
        analyzeButton.Text = "ANALISAR"
        clearResults()

        if not ok then
            lastResults = {}
            countLabel.Text = "Nao foi possivel concluir a leitura."
            setStatus("Falha ao analisar a interface.", Color3.fromRGB(245, 120, 120))
            warn("[VTLEIloes] Erro na analise: " .. tostring(results))
            return
        end

        lastResults = results
        countLabel.Text = string.format(
            "Textos unicos: %d%s | Componentes visiveis: %d",
            #results, truncated and "+" or "", scanned
        )

        if #results == 0 then
            addResult(
                "Nenhum texto visivel encontrado. Abra a tela de leiloes ou vendas e tente novamente.",
                1
            )
            setStatus("Nenhum texto encontrado.", Color3.fromRGB(245, 205, 110))
        else
            for index, value in ipairs(results) do
                addResult(string.format("%02d. %s", index, value), index)
            end
            if truncated then
                setStatus(
                    "Analise concluida (limitada a " .. CONFIG.MAX_RESULTS .. " textos).",
                    Color3.fromRGB(245, 205, 110)
                )
            else
                setStatus("Analise concluida.", Color3.fromRGB(110, 220, 160))
            end
        end
    end)
end

local function copyResults()
    if #lastResults == 0 then
        setStatus("Nada para copiar. Toque em ANALISAR primeiro.", Color3.fromRGB(245, 205, 110))
        return
    end

    local clipboard = setclipboard or toclipboard
    if type(clipboard) ~= "function" then
        setStatus("Este executor nao suporta copiar.", Color3.fromRGB(245, 120, 120))
        return
    end

    local ok = pcall(clipboard, table.concat(lastResults, "\n"))
    if ok then
        setStatus("Textos copiados.", Color3.fromRGB(110, 220, 160))
    else
        setStatus("Falha ao copiar.", Color3.fromRGB(245, 120, 120))
    end
end

local function stop()
    if not running then
        return
    end
    running = false
    scanning = false
    scanGeneration += 1
    disconnectAll()
    if gui and gui.Parent then
        gui:Destroy()
    end
    if ENV.VTLEIloes_Stop == stop then
        ENV.VTLEIloes_Stop = nil
    end
end

track(analyzeButton.Activated:Connect(analyze))
track(copyButton.Activated:Connect(copyResults))
track(clearButton.Activated:Connect(function()
    scanning = false
    scanGeneration += 1 -- cancela qualquer leitura em andamento
    lastResults = {}
    clearResults()
    countLabel.Text = "Elementos visiveis: aguardando analise."
    setStatus("Resultados limpos.", Color3.fromRGB(205, 205, 220))
    analyzeButton.Text = "ANALISAR"
end))
track(closeButton.Activated:Connect(stop))

ENV.VTLEIloes_Stop = stop

setStatus("Pronto. Abra leiloes/vendas e toque em ANALISAR.")
print("[VTLEIloes] " .. CONFIG.VERSION .. " carregado. Ferramenta de diagnostico somente leitura.")
