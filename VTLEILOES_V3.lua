--[[
VTLEILOES V3.0 - Anime Pixels Legends
Delta / Roblox Luau

Scanner passivo + assistente manual para leiloes.
IMPORTANTE:
- Nao chama RemoteEvents/RemoteFunctions desconhecidos.
- BID, Comprar e Vender abrem instrucoes para concluir pela interface oficial.
- Para automatizar transacoes reais seria necessario um contrato/API oficial
  documentado pelo desenvolvedor do jogo. Nao invente nomes de remotes.
]]

if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local ENV = (getgenv and getgenv()) or _G

pcall(function()
    if ENV.VTLEILOES_V3 and ENV.VTLEILOES_V3.Destroy then
        ENV.VTLEILOES_V3:Destroy()
    end
end)

local State = {
    Alive = true,
    Monitoring = false,
    Interval = 5,
    ScanCount = 0,
    Listings = {},
    History = {},
    Selected = nil,
    LastScan = "--",
    Tab = "LEILOES"
}

local COLORS = {
    bg = Color3.fromRGB(18, 22, 30),
    panel = Color3.fromRGB(27, 34, 46),
    panel2 = Color3.fromRGB(14, 18, 25),
    blue = Color3.fromRGB(48, 105, 170),
    green = Color3.fromRGB(40, 135, 90),
    orange = Color3.fromRGB(190, 125, 45),
    red = Color3.fromRGB(155, 60, 65),
    white = Color3.fromRGB(238, 243, 250),
    muted = Color3.fromRGB(160, 176, 198)
}

local function new(class, props, parent)
    local obj = Instance.new(class)
    for k, v in pairs(props or {}) do
        obj[k] = v
    end
    obj.Parent = parent
    return obj
end

local function corner(obj, radius)
    new("UICorner", {CornerRadius = UDim.new(0, radius or 8)}, obj)
end

local Gui = new("ScreenGui", {
    Name = "VTLEILOES_V3",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling
})
pcall(function() Gui.Parent = (gethui and gethui()) or CoreGui end)
if not Gui.Parent then Gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

local Main = new("Frame", {
    Name = "Main",
    Size = UDim2.new(0, 370, 0, 475),
    Position = UDim2.new(0.5, -185, 0.5, -237),
    BackgroundColor3 = COLORS.bg,
    BorderSizePixel = 0,
    Active = true
}, Gui)
corner(Main, 12)
new("UIStroke", {Color = COLORS.blue, Thickness = 1.4}, Main)

local Top = new("Frame", {
    Size = UDim2.new(1, 0, 0, 44),
    BackgroundColor3 = COLORS.panel,
    BorderSizePixel = 0
}, Main)
corner(Top, 12)

new("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.new(0, 13, 0, 0),
    Size = UDim2.new(1, -58, 1, 0),
    Font = Enum.Font.GothamBold,
    Text = "VTLEILOES  V3.0",
    TextColor3 = COLORS.white,
    TextSize = 16,
    TextXAlignment = Enum.TextXAlignment.Left
}, Top)

local Close = new("TextButton", {
    Size = UDim2.new(0, 32, 0, 30),
    Position = UDim2.new(1, -38, 0, 7),
    BackgroundColor3 = COLORS.red,
    Text = "X",
    TextColor3 = COLORS.white,
    Font = Enum.Font.GothamBold,
    TextSize = 14
}, Top)
corner(Close, 7)

local Status = new("TextLabel", {
    Position = UDim2.new(0, 12, 0, 49),
    Size = UDim2.new(1, -24, 0, 34),
    BackgroundTransparency = 1,
    Font = Enum.Font.Gotham,
    Text = "Pronto | Abra Auction House > Browse",
    TextColor3 = COLORS.muted,
    TextSize = 11,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left
}, Main)

local Tabs = new("Frame", {
    Position = UDim2.new(0, 10, 0, 86),
    Size = UDim2.new(1, -20, 0, 34),
    BackgroundTransparency = 1
}, Main)
new("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 5),
    SortOrder = Enum.SortOrder.LayoutOrder
}, Tabs)

local Content = new("Frame", {
    Position = UDim2.new(0, 10, 0, 126),
    Size = UDim2.new(1, -20, 1, -136),
    BackgroundTransparency = 1
}, Main)

local function clearContent()
    for _, child in ipairs(Content:GetChildren()) do child:Destroy() end
end

local function label(parent, text, pos, size, color, textSize)
    return new("TextLabel", {
        Position = pos,
        Size = size,
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        Text = text,
        TextColor3 = color or COLORS.white,
        TextSize = textSize or 11,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center
    }, parent)
end

local function button(parent, text, pos, size, callback, color)
    local b = new("TextButton", {
        Position = pos,
        Size = size,
        BackgroundColor3 = color or COLORS.blue,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        Text = text,
        TextColor3 = COLORS.white,
        TextSize = 11,
        TextWrapped = true
    }, parent)
    corner(b, 7)
    b.MouseButton1Click:Connect(callback)
    return b
end

local function addHistory(kind, detail)
    table.insert(State.History, 1, {
        time = os.date("%H:%M:%S"),
        kind = kind,
        detail = detail
    })
    while #State.History > 100 do table.remove(State.History) end
end

local function showMessage(title, body)
    local overlay = new("Frame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
        BackgroundTransparency = 0.35,
        ZIndex = 20
    }, Main)
    local box = new("Frame", {
        Size = UDim2.new(1, -34, 0, 175),
        Position = UDim2.new(0, 17, 0.5, -87),
        BackgroundColor3 = COLORS.panel,
        ZIndex = 21
    }, overlay)
    corner(box, 10)
    label(box, title, UDim2.new(0, 12, 0, 10), UDim2.new(1, -24, 0, 28), COLORS.white, 14).ZIndex = 22
    label(box, body, UDim2.new(0, 12, 0, 43), UDim2.new(1, -24, 0, 82), COLORS.muted, 11).ZIndex = 22
    local ok = button(box, "ENTENDI", UDim2.new(0, 12, 1, -39), UDim2.new(1, -24, 0, 28), function()
        overlay:Destroy()
    end, COLORS.green)
    ok.ZIndex = 22
end

local function getRoots()
    local roots = {}
    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if pg then table.insert(roots, pg) end
    table.insert(roots, CoreGui)
    return roots
end

local function normalize(s)
    s = tostring(s or ""):gsub("\r", " "):gsub("\n", " ")
    return s:gsub("%s+", " "):match("^%s*(.-)%s*$")
end

local function parseAmount(s)
    if not s then return nil end
    local raw = s:upper():gsub(",", ".")
    local number = tonumber(raw:match("[%d%.]+"))
    if not number then return nil end
    if raw:find("K", 1, true) then number = number * 1000 end
    if raw:find("M", 1, true) then number = number * 1000000 end
    return math.floor(number + 0.5)
end

local function scanVisibleText()
    local rows, all = {}, {}
    for _, root in ipairs(getRoots()) do
        local ok, descendants = pcall(function() return root:GetDescendants() end)
        if ok then
            for _, obj in ipairs(descendants) do
                if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Visible then
                    local s = normalize(obj.Text)
                    if s ~= "" and #s <= 180 then
                        table.insert(rows, {text = s, object = obj})
                        table.insert(all, s)
                    end
                end
            end
        end
    end
    return rows, table.concat(all, "\n")
end

local function isAuctionScreen(joined)
    local u = joined:upper()
    return u:find("AUCTION HOUSE", 1, true)
        or u:find("ENDING SOON", 1, true)
        or u:find("MY AUCTIONS", 1, true)
        or u:find("BUYABLE", 1, true)
end

local function extractListings(rows)
    local found, result = {}, {}
    for i, row in ipairs(rows) do
        local text = row.text
        local upper = text:upper()
        local hasStats = upper:find("ATK", 1, true)
            or upper:find("DEFENSE", 1, true)
            or upper:find("CRIT", 1, true)
            or upper:find("SPECIAL DMG", 1, true)
        if hasStats then
            local name = "Item detectado"
            for back = i - 1, math.max(1, i - 5), -1 do
                local candidate = rows[back].text
                local cu = candidate:upper()
                if #candidate >= 3
                    and not cu:find("AUCTION", 1, true)
                    and not cu:find("BROWSE", 1, true)
                    and not cu:find("SELL", 1, true)
                    and not cu:find("GEM", 1, true)
                    and not cu:find("BID", 1, true) then
                    name = candidate
                    break
                end
            end

            local parts = {}
            for j = math.max(1, i - 2), math.min(#rows, i + 5) do
                table.insert(parts, rows[j].text)
            end
            local raw = table.concat(parts, " | ")
            local price
            local bids
            for _, part in ipairs(parts) do
                local p = part:upper()
                local amountText = p:match("([%d%.%,]+%s*[KM]?)%s*GEMS?")
                    or p:match("PRICE%s*:?%s*([%d%.%,]+%s*[KM]?)")
                if amountText then price = parseAmount(amountText) end
                local bidText = p:match("(%d+)%s+BIDS?")
                if bidText then bids = tonumber(bidText) end
            end

            local key = (name .. "|" .. tostring(price or "?") .. "|" .. tostring(bids or "?")):lower()
            if not found[key] then
                found[key] = true
                table.insert(result, {
                    name = name,
                    price = price,
                    bids = bids,
                    raw = raw,
                    key = key
                })
            end
        end
    end
    return result
end

local function refreshListings()
    local rows, joined = scanVisibleText()
    State.ScanCount = State.ScanCount + 1
    State.LastScan = os.date("%H:%M:%S")
    if not isAuctionScreen(joined) then
        Status.Text = "Auction House nao detectada. Abra More > Auction House > Browse."
        return false, {}
    end

    local listings = extractListings(rows)
    local previous = State.Listings
    local merged = {}
    for _, item in ipairs(listings) do
        local old = previous[item.key]
        if not old then
            addHistory("NOVO", item.name .. " | " .. tostring(item.price or "Preco nao lido"))
        elseif old.price ~= item.price then
            addHistory("PRECO", item.name .. " | " .. tostring(old.price) .. " -> " .. tostring(item.price))
        elseif old.bids ~= item.bids then
            addHistory("BID", item.name .. " | " .. tostring(old.bids) .. " -> " .. tostring(item.bids))
        end
        merged[item.key] = item
    end
    State.Listings = merged
    Status.Text = string.format("Leitura %s | %d anuncio(s) | %d captura(s)", State.LastScan, #listings, State.ScanCount)
    return true, listings
end

local function listingArray()
    local arr = {}
    for _, item in pairs(State.Listings) do table.insert(arr, item) end
    table.sort(arr, function(a, b) return a.name < b.name end)
    return arr
end

local function renderAuctionTab()
    clearContent()
    local actions = new("Frame", {
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundTransparency = 1
    }, Content)
    button(actions, "ANALISAR", UDim2.new(0, 0, 0, 0), UDim2.new(0.32, -3, 1, 0), function()
        local ok, items = refreshListings()
        if ok then
            addHistory("SCAN", tostring(#items) .. " anuncio(s) lido(s)")
            renderAuctionTab()
        end
    end)
    local monitor = button(actions, State.Monitoring and "MONITOR: ON" or "MONITOR: OFF",
        UDim2.new(0.34, 0, 0, 0), UDim2.new(0.32, -3, 1, 0), function()
            State.Monitoring = not State.Monitoring
            renderAuctionTab()
        end, State.Monitoring and COLORS.green or COLORS.blue)
    button(actions, "LIMPAR", UDim2.new(0.68, 0, 0, 0), UDim2.new(0.32, 0, 1, 0), function()
        State.Listings = {}
        State.Selected = nil
        addHistory("SISTEMA", "Lista local limpa")
        renderAuctionTab()
    end, COLORS.orange)

    label(Content, "Toque em um anuncio para seleciona-lo.", UDim2.new(0, 2, 0, 39),
        UDim2.new(1, -4, 0, 22), COLORS.muted, 10)

    local list = new("ScrollingFrame", {
        Position = UDim2.new(0, 0, 0, 64),
        Size = UDim2.new(1, 0, 1, -64),
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        CanvasSize = UDim2.new(0, 0, 0, 0)
    }, Content)
    corner(list, 8)
    local layout = new("UIListLayout", {
        Padding = UDim.new(0, 5),
        SortOrder = Enum.SortOrder.LayoutOrder
    }, list)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 6),
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6)
    }, list)

    local items = listingArray()
    if #items == 0 then
        label(list, "Nenhum anuncio identificado ainda.\nAbra Browse e toque ANALISAR.",
            UDim2.new(0, 8, 0, 8), UDim2.new(1, -16, 0, 55), COLORS.muted, 11)
    else
        for _, item in ipairs(items) do
            local selected = State.Selected and State.Selected.key == item.key
            local b = button(list,
                item.name .. "\nPreco: " .. tostring(item.price or "Nao identificado")
                    .. " | Lances: " .. tostring(item.bids or "?"),
                UDim2.new(0, 0, 0, 0), UDim2.new(1, -4, 0, 52),
                function()
                    State.Selected = item
                    renderAuctionTab()
                end,
                selected and COLORS.green or COLORS.panel)
            b.TextXAlignment = Enum.TextXAlignment.Left
        end
    end
    task.defer(function()
        list.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 14)
    end)

    if State.Selected then
        label(Content, "Selecionado: " .. State.Selected.name,
            UDim2.new(0, 4, 1, -18), UDim2.new(1, -8, 0, 16), COLORS.green, 9)
    end
end

local function renderActionTab(kind)
    clearContent()
    local titleText, explanation
    if kind == "BID" then
        titleText = "DAR BID"
        explanation = "Assistente de lance manual.\nSelecione um anuncio na aba LEILOES, confira o valor e use o botao oficial de BID dentro do jogo."
    elseif kind == "COMPRAR" then
        titleText = "COMPRAR"
        explanation = "Assistente de compra manual.\nConfira o item, o preco e o vendedor na interface oficial antes de confirmar a compra."
    else
        titleText = "VENDER ITEM"
        explanation = "Assistente de venda manual.\nAbra SELL no Auction House, selecione o item no inventario e defina o preco no formulario oficial."
    end
    label(Content, titleText, UDim2.new(0, 4, 0, 4), UDim2.new(1, -8, 0, 30), COLORS.white, 16)
    label(Content, explanation, UDim2.new(0, 4, 0, 43), UDim2.new(1, -8, 0, 105), COLORS.muted, 12)
    local selectedText = State.Selected and
        ("Anuncio selecionado: " .. State.Selected.name .. "\nPreco lido: " .. tostring(State.Selected.price or "Nao identificado")) or
        "Nenhum anuncio selecionado."
    label(Content, selectedText, UDim2.new(0, 4, 0, 155), UDim2.new(1, -8, 0, 60), COLORS.white, 11)
    button(Content, "COMO FAZER NO JOGO", UDim2.new(0, 4, 0, 230), UDim2.new(1, -8, 0, 36), function()
        showMessage(titleText, explanation .. "\n\nO VTLEILOES V3 nao envia transacoes automaticamente. Use a confirmacao oficial do jogo.")
    end, COLORS.blue)
    label(Content, "Seguranca: nenhuma moeda ou item sera movimentado por este assistente.",
        UDim2.new(0, 4, 0, 280), UDim2.new(1, -8, 0, 42), COLORS.green, 10)
end

local function renderHistory()
    clearContent()
    button(Content, "APAGAR HISTORICO LOCAL", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 32), function()
        State.History = {}
        renderHistory()
    end, COLORS.orange)
    local list = new("ScrollingFrame", {
        Position = UDim2.new(0, 0, 0, 40),
        Size = UDim2.new(1, 0, 1, -40),
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        CanvasSize = UDim2.new(0, 0, 0, 0)
    }, Content)
    corner(list, 8)
    local layout = new("UIListLayout", {Padding = UDim.new(0, 4)}, list)
    new("UIPadding", {PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6)}, list)
    if #State.History == 0 then
        label(list, "Nenhum evento registrado nesta sessao.", UDim2.new(0, 6, 0, 8),
            UDim2.new(1, -12, 0, 30), COLORS.muted, 11)
    else
        for _, event in ipairs(State.History) do
            label(list, "[" .. event.time .. "] " .. event.kind .. "\n" .. event.detail,
                UDim2.new(0, 0, 0, 0), UDim2.new(1, -4, 0, 43), COLORS.white, 10)
        end
    end
    task.defer(function()
        list.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 14)
    end)
end

local function renderTab()
    State.Tab = State.Tab or "LEILOES"
    if State.Tab == "LEILOES" then
        renderAuctionTab()
    elseif State.Tab == "HISTORICO" then
        renderHistory()
    else
        renderActionTab(State.Tab)
    end
end

local function makeTab(name)
    local b = button(Tabs, name, UDim2.new(), UDim2.new(0, 66, 1, 0), function()
        State.Tab = name
        renderTab()
    end, COLORS.blue)
    b.LayoutOrder = ({LEILOES=1, BID=2, COMPRAR=3, VENDER=4, HISTORICO=5})[name]
end

for _, name in ipairs({"LEILOES", "BID", "COMPRAR", "VENDER", "HISTORICO"}) do
    makeTab(name)
end

Close.MouseButton1Click:Connect(function()
    State.Alive = false
    State.Monitoring = false
    pcall(function() Gui:Destroy() end)
end)

-- Arrastar janela por toque ou mouse.
do
    local dragging, dragStart, startPos
    Top.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = Main.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

ENV.VTLEILOES_V3 = {
    State = State,
    Destroy = function()
        State.Alive = false
        State.Monitoring = false
        pcall(function() Gui:Destroy() end)
    end
}

renderTab()
addHistory("SISTEMA", "VTLEILOES V3.0 iniciado")
print("[VTLEILOES] V3.0 carregado. Scanner passivo e assistentes manuais ativos.")

task.spawn(function()
    while State.Alive do
        if State.Monitoring and State.Tab == "LEILOES" then
            local ok = pcall(function()
                local success = refreshListings()
                if success then renderAuctionTab() end
            end)
            if not ok then
                Status.Text = "Erro durante leitura; tente ANALISAR novamente."
            end
        end
        task.wait(State.Interval)
    end
end)
