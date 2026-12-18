--[[
VTLEILOES V2.0 BETA - Anime Pixel Legends
Passive Auction House monitor for Delta / Roblox Luau.

What this build does:
- Scans visible text in PlayerGui/CoreGui while Auction House is open.
- Detects listing-like UI containers, extracts text, prices and bid counts when visible.
- Tracks first-seen listings and changes between scans during this session.
- Provides manual scan, continuous monitoring, pause and clear-history controls.

Important:
- This is a passive UI observer. It does NOT invoke hidden game remotes,
  place bids, purchase items, or simulate clicks on game buttons.
- The supplied diagnostics do not reveal the game's authoritative auction
  API, remote names, argument formats, or confirmation flow. Auto-bidding
  would be guesswork and could spend gems or affect the account unexpectedly.
- If the game's UI structure changes, extraction may need adapting.
]]

if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local LocalPlayer = Players.LocalPlayer

local ENV = (getgenv and getgenv()) or _G
if ENV.VTLEILOES_V2 and ENV.VTLEILOES_V2.Destroy then
    pcall(function() ENV.VTLEILOES_V2:Destroy() end)
end

local State = {
    Alive = true,
    Monitoring = false,
    Interval = 5,
    LastSnapshot = {},
    Seen = {},
    History = {},
    LastScan = "Ainda não analisado",
    ScanCount = 0,
}

local function safeDestroy(x)
    if x then pcall(function() x:Destroy() end) end
end

local Gui = Instance.new("ScreenGui")
Gui.Name = "VTLEILOES_V2"
Gui.ResetOnSpawn = false
Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function() Gui.Parent = (gethui and gethui()) or CoreGui end)
if not Gui.Parent then Gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

local Main = Instance.new("Frame")
Main.Name = "Main"
Main.Size = UDim2.new(0, 340, 0, 390)
Main.Position = UDim2.new(0.5, -170, 0.5, -195)
Main.BackgroundColor3 = Color3.fromRGB(20, 23, 30)
Main.BorderSizePixel = 0
Main.Active = true
Main.Parent = Gui
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 10)

local Stroke = Instance.new("UIStroke")
Stroke.Color = Color3.fromRGB(65, 110, 180)
Stroke.Thickness = 1.3
Stroke.Parent = Main

local Top = Instance.new("Frame")
Top.Size = UDim2.new(1, 0, 0, 42)
Top.BackgroundColor3 = Color3.fromRGB(29, 37, 51)
Top.BorderSizePixel = 0
Top.Parent = Main
Instance.new("UICorner", Top).CornerRadius = UDim.new(0, 10)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -55, 1, 0)
Title.Position = UDim2.new(0, 12, 0, 0)
Title.BackgroundTransparency = 1
Title.Font = Enum.Font.GothamBold
Title.Text = "VTLEILOES  V2.0 BETA"
Title.TextColor3 = Color3.fromRGB(235, 242, 255)
Title.TextSize = 15
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Top

local Close = Instance.new("TextButton")
Close.Size = UDim2.new(0, 34, 0, 30)
Close.Position = UDim2.new(1, -39, 0, 6)
Close.BackgroundColor3 = Color3.fromRGB(150, 55, 60)
Close.Text = "X"
Close.TextColor3 = Color3.new(1,1,1)
Close.Font = Enum.Font.GothamBold
Close.TextSize = 14
Close.Parent = Top
Instance.new("UICorner", Close).CornerRadius = UDim.new(0, 7)

local Status = Instance.new("TextLabel")
Status.Position = UDim2.new(0, 12, 0, 50)
Status.Size = UDim2.new(1, -24, 0, 34)
Status.BackgroundTransparency = 1
Status.Font = Enum.Font.Gotham
Status.Text = "Status: pronto | Abra Auction House > Browse"
Status.TextColor3 = Color3.fromRGB(180, 195, 215)
Status.TextSize = 11
Status.TextWrapped = true
Status.TextXAlignment = Enum.TextXAlignment.Left
Status.Parent = Main

local function makeButton(text, x, width)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, width, 0, 30)
    b.Position = UDim2.new(0, x, 0, 88)
    b.BackgroundColor3 = Color3.fromRGB(45, 91, 145)
    b.TextColor3 = Color3.new(1,1,1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 11
    b.Text = text
    b.Parent = Main
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    return b
end

local ScanButton = makeButton("ANALISAR", 12, 92)
local MonitorButton = makeButton("MONITOR: OFF", 112, 105)
local ClearButton = makeButton("LIMPAR", 225, 103)

local Info = Instance.new("TextLabel")
Info.Position = UDim2.new(0, 12, 0, 125)
Info.Size = UDim2.new(1, -24, 0, 34)
Info.BackgroundTransparency = 1
Info.Font = Enum.Font.Gotham
Info.Text = "Capturas: 0 | Anúncios acompanhados: 0"
Info.TextColor3 = Color3.fromRGB(150, 170, 195)
Info.TextSize = 10
Info.TextXAlignment = Enum.TextXAlignment.Left
Info.Parent = Main

local List = Instance.new("ScrollingFrame")
List.Position = UDim2.new(0, 12, 0, 160)
List.Size = UDim2.new(1, -24, 1, -172)
List.BackgroundColor3 = Color3.fromRGB(14, 17, 23)
List.BorderSizePixel = 0
List.ScrollBarThickness = 4
List.CanvasSize = UDim2.new(0,0,0,0)
List.Parent = Main
Instance.new("UICorner", List).CornerRadius = UDim.new(0, 7)
local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 5)
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = List
local Pad = Instance.new("UIPadding")
Pad.PaddingTop = UDim.new(0, 6)
Pad.PaddingLeft = UDim.new(0, 6)
Pad.PaddingRight = UDim.new(0, 6)
Pad.Parent = List

local function addLine(text, color)
    local row = Instance.new("TextLabel")
    row.Size = UDim2.new(1, -4, 0, 48)
    row.BackgroundColor3 = Color3.fromRGB(27, 33, 43)
    row.BorderSizePixel = 0
    row.Font = Enum.Font.Gotham
    row.Text = text
    row.TextColor3 = color or Color3.fromRGB(220, 228, 240)
    row.TextSize = 10
    row.TextWrapped = true
    row.TextXAlignment = Enum.TextXAlignment.Left
    row.TextYAlignment = Enum.TextYAlignment.Center
    row.Parent = List
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 5)
    return row
end

local function clearRows()
    for _, child in ipairs(List:GetChildren()) do
        if child:IsA("TextLabel") then child:Destroy() end
    end
end

local function visibleText(label)
    if not label:IsA("TextLabel") and not label:IsA("TextButton") then return nil end
    if label.Visible == false or label.Text == "" then return nil end
    local s = tostring(label.Text)
    s = s:gsub("\r", " "):gsub("\n", " "):gsub("%s+", " ")
    if #s > 180 then s = s:sub(1, 180) end
    return s
end

local function normalizeNumber(s)
    if not s then return nil end
    local digits = s:gsub("[^%d]", "")
    if digits == "" then return nil end
    return tonumber(digits)
end

local function isAuctionContext(text)
    local u = string.upper(text)
    return u:find("AUCTION HOUSE", 1, true) or u:find("BROWSE", 1, true)
        or u:find("ENDING SOON", 1, true) or u:find("BUYABLE", 1, true)
end

local function collectLabels(root)
    local out = {}
    for _, obj in ipairs(root:GetDescendants()) do
        local s = visibleText(obj)
        if s then out[#out + 1] = s end
    end
    return out
end

local function getRoots()
    local roots = {}
    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if pg then roots[#roots + 1] = pg end
    -- CoreGui is included only as a read-only UI source.
    roots[#roots + 1] = CoreGui
    return roots
end

local function makeSnapshot()
    local texts, joined = {}, ""
    for _, root in ipairs(getRoots()) do
        for _, s in ipairs(collectLabels(root)) do
            texts[#texts + 1] = s
            joined = joined .. "\n" .. s
        end
    end
    return texts, joined
end

local function extractListings(texts)
    local listings, current = {}, nil
    local function flush()
        if current and current.name and current.name ~= "" then
            current.raw = table.concat(current.lines, " | ")
            current.key = string.lower(current.name):gsub("[^%w]", "")
            if current.key ~= "" then listings[#listings + 1] = current end
        end
        current = nil
    end

    for _, line in ipairs(texts) do
        local upper = string.upper(line)
        local ended = upper:find("ENDED", 1, true) ~= nil
        local hasStats = upper:find("ATK", 1, true) or upper:find("DEFENSE", 1, true)
            or upper:find("CRIT", 1, true) or upper:find("HP", 1, true)
            or upper:find("DODGE", 1, true) or upper:find("SPECIAL DMG", 1, true)
        local isHeader = upper:find("AUCTION HOUSE", 1, true) or upper == "BROWSE"
            or upper == "SELL" or upper == "MY AUCTIONS" or upper == "MAIL"
            or upper == "RULES" or upper == "REFRESH" or upper:find("YOUR GEMS", 1, true)

        if hasStats then
            if current then
                current.lines[#current.lines + 1] = line
            else
                current = {name = "Equipamento detectado", lines = {line}}
            end
        elseif current then
            current.lines[#current.lines + 1] = line
            local price = line:match("([%d,]+)%s*$")
            local n = normalizeNumber(price)
            if n and n >= 100 then current.price = n end
            local bids = upper:match("(%d+)%s+BIDS")
            if bids then current.bids = tonumber(bids) end
            if ended then current.status = "ENCERRADO" end
            if #current.lines >= 7 then flush() end
        elseif not isHeader and #line >= 5 and not line:match("^%d+[%.Kk]?$") then
            -- Candidate item title; later attribute text confirms the listing.
            -- Keep only likely title-like strings to avoid treating every UI label as an item.
            if upper:match("^[A-Z0-9][A-Z0-9 '%-]+$") and not upper:find("WAVE",1,true)
                and not upper:find("WORLD BOSS",1,true) and not upper:find("SOUL KING",1,true)
                and not upper:find("MOON FANG",1,true) then
                current = {name = line, lines = {line}}
            end
        end
    end
    flush()

    -- Merge nearby extracted blocks and remove obvious duplicate keys.
    local unique, result = {}, {}
    for _, item in ipairs(listings) do
        if item.key and not unique[item.key] then
            unique[item.key] = true
            result[#result + 1] = item
        end
    end
    return result
end

local function updateInfo()
    local count = 0
    for _ in pairs(State.Seen) do count = count + 1 end
    Info.Text = string.format("Capturas: %d | Itens na sessão: %d", State.ScanCount, count)
end

local function scan()
    if not State.Alive then return end
    local texts, joined = makeSnapshot()
    State.ScanCount += 1
    local auctionVisible = isAuctionContext(joined)
    State.LastScan = os.date("%H:%M:%S")

    if not auctionVisible then
        Status.Text = "Status: Auction House não detectada. Abra More > Auction House > Browse."
        addLine("Nenhuma tela de leilão reconhecida nesta captura.", Color3.fromRGB(235, 190, 120))
        updateInfo()
        return
    end

    local listings = extractListings(texts)
    local changes = {}
    for _, item in ipairs(listings) do
        local old = State.Seen[item.key]
        if not old then
            State.Seen[item.key] = {price = item.price, bids = item.bids, first = State.LastScan, raw = item.raw}
            changes[#changes + 1] = {kind = "NOVO", item = item}
            table.insert(State.History, {time = State.LastScan, kind = "NOVO", name = item.name, price = item.price})
        else
            local changed = false
            if item.price and old.price and item.price ~= old.price then
                changes[#changes + 1] = {kind = "PREÇO ALTERADO", item = item, before = old.price}
                table.insert(State.History, {time = State.LastScan, kind = "PREÇO", name = item.name, price = item.price})
                changed = true
            end
            if item.bids and old.bids and item.bids ~= old.bids then
                changes[#changes + 1] = {kind = "LANCES ALTERADOS", item = item, before = old.bids}
                table.insert(State.History, {time = State.LastScan, kind = "LANCES", name = item.name, price = item.price})
                changed = true
            end
            if item.price then old.price = item.price end
            if item.bids then old.bids = item.bids end
            old.raw = item.raw
            if not changed and item.status == "ENCERRADO" then
                old.status = "ENCERRADO"
            end
        end
    end

    clearRows()
    if #listings == 0 then
        addLine("Auction House detectada, mas não consegui separar os cards dos anúncios. Envie um novo diagnóstico para ajustar o parser.", Color3.fromRGB(235, 190, 120))
    else
        for _, entry in ipairs(changes) do
            local item = entry.item
            local price = item.price and tostring(item.price) .. " gemas" or "preço não identificado"
            local bids = item.bids and (" | " .. item.bids .. " lances") or ""
            local color = entry.kind == "NOVO" and Color3.fromRGB(120, 220, 150) or Color3.fromRGB(245, 205, 115)
            addLine(entry.kind .. " | " .. item.name .. "\n" .. price .. bids, color)
        end
        if #changes == 0 then
            addLine("Nenhuma mudança detectada nesta captura. " .. #listings .. " bloco(s) lido(s).", Color3.fromRGB(160, 190, 220))
        end
        for _, item in ipairs(listings) do
            addLine(item.name .. "\n" .. (item.price and (tostring(item.price) .. " gemas") or "preço não identificado") .. (item.bids and (" | " .. item.bids .. " lances") or "") .. (item.status and (" | " .. item.status) or ""))
        end
    end
    Status.Text = "Status: monitorando interface | última leitura " .. State.LastScan
    updateInfo()
    task.defer(function()
        List.CanvasSize = UDim2.new(0, 0, 0, Layout.AbsoluteContentSize.Y + 12)
    end)
end

ScanButton.MouseButton1Click:Connect(scan)
MonitorButton.MouseButton1Click:Connect(function()
    State.Monitoring = not State.Monitoring
    MonitorButton.Text = State.Monitoring and "MONITOR: ON" or "MONITOR: OFF"
    MonitorButton.BackgroundColor3 = State.Monitoring and Color3.fromRGB(35, 130, 85) or Color3.fromRGB(45, 91, 145)
    Status.Text = State.Monitoring and "Status: monitoramento ativo (intervalo 5s)" or "Status: monitoramento pausado"
end)
ClearButton.MouseButton1Click:Connect(function()
    State.Seen = {}
    State.History = {}
    clearRows()
    addLine("Histórico desta sessão limpo.", Color3.fromRGB(160, 190, 220))
    updateInfo()
end)
Close.MouseButton1Click:Connect(function()
    State.Alive = false
    State.Monitoring = false
    safeDestroy(Gui)
    if ENV.VTLEILOES_V2 == State then ENV.VTLEILOES_V2 = nil end
end)

-- Basic drag support for mobile and desktop.
do
    local UserInputService = game:GetService("UserInputService")
    local dragging, dragInput, dragStart, startPos
    Top.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = Main.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    Top.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then dragInput = input end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and input == dragInput then
            local delta = input.Position - dragStart
            Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

ENV.VTLEILOES_V2 = State
State.Destroy = function()
    State.Alive = false
    State.Monitoring = false
    safeDestroy(Gui)
end

-- Single heartbeat loop; no game remotes or purchase calls are made.
task.spawn(function()
    while State.Alive do
        if State.Monitoring then
            pcall(scan)
        end
        task.wait(State.Interval)
    end
end)

addLine("VTLEILÕES V2.0 BETA carregada. Abra Browse e toque ANALISAR.", Color3.fromRGB(120, 220, 150))
print("[VTLEILOES] V2.0 BETA carregada - scanner passivo iniciado.")
