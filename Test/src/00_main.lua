-- ============================================================
-- MaM :: 00_main — ядро скрипта
-- Конфиг, сервисы, общий стейт, окно/вкладки UI, универсальные
-- хелперы (форматтеры, кристаллы, телепорт-ядро), планировщик.
-- Экспортирует всё в getgenv().MaMEnv — таблицу, которую
-- импортируют все остальные модули.
-- ============================================================

getgenv().MaMEnv = getgenv().MaMEnv or {}
local E = getgenv().MaMEnv

local Config = {
    MinCrystalValue = "2m",
    SpeedBoost = 35,
    NormalSpeed = 16,
    FlySpeed = 100,
    AutoRejoinBoulders = false,
    AutoBuyBombs = false,
    RuneGrabRange = 20,
    PickRange = 13,
    PickBurst = 8,
    AutoSellThreshold = 0.5,
    MountainCenter = Vector3.new(42.67, 1066.7, 102.2),
    MountainRadius = 862.7,
    RemotesFolder = "Remotes",
    KeybindMenu = "RightControl",
    KeybindAimTp = "F",
}

if getgenv().UniverseLoaded then
    if getgenv().UniverseUnload then
        pcall(getgenv().UniverseUnload)
    end
end
getgenv().UniverseLoaded = true

local Services = {
    Players = game:GetService("Players"),
    CoreGui = game:GetService("CoreGui"),
    RunService = game:GetService("RunService"),
    Workspace = game:GetService("Workspace"),
    ReplicatedStorage = game:GetService("ReplicatedStorage"),
    UserInputService = game:GetService("UserInputService"),
    HttpService = game:GetService("HttpService"),
    TeleportService = game:GetService("TeleportService"),
    GuiService = game:GetService("GuiService"),
    VirtualUser = game:GetService("VirtualUser"),
}

local LocalPlayer = Services.Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()

local State = {
    afkRunning = true,
    espActive = false,
    playerEspActive = false,
    aimTpEnabled = false,
    speedActive = false,
    autoPickupActive = false,
    instantPromptActive = false,
    autoBuyBombs = false,
    minValue = 2000000,
    valueFilter = true,
    espScale = 0.7,
    playerScale = 0.6,
    boulderScale = 0.6,
    rootPart = nil,
    lastReport = 0,
    tpState = nil,
    sweepAccumulator = math.huge,
    statsDirty = true,
    statsAccumulator = 0,
    distanceAccumulator = math.huge,
    lastPickup = 0,
    lastBagWarn = 0,
    instantAccumulator = math.huge,
    registryCount = 0,
    espCount = 0,
    containerClock = 0,
    streamMark = 0,
    streamSpot = nil,
    speedHooked = nil,
}

local Storage = {
    afkConns = {},
    registry = {},
    candidates = {},
    dirty = {},
    espCache = {},
    containerConns = {},
    playerCache = {},
    containerList = {},
    sweepSeen = {},
    lastDistanceOrigin = nil,
    pendingActions = {},
    promptRestores = {},
    claimed = {},
    promptCache = setmetatable({}, { __mode = "k" }),
    instantPatched = {},
    netConns = {},
}

local Connections = {}

do
    local function silenceIdle()
        local ok, list = pcall(function()
            return getconnections(LocalPlayer.Idled)
        end)
        if not ok or type(list) ~= "table" then
            return
        end
        for _, connection in ipairs(list) do
            pcall(function()
                connection:Disable()
            end)
        end
    end

    local function nudge()
        pcall(function()
            Services.VirtualUser:CaptureController()
            Services.VirtualUser:ClickButton2(Vector3.new())
        end)
    end

    silenceIdle()
    Storage.afkConns[#Storage.afkConns + 1] = LocalPlayer.Idled:Connect(nudge)

    task.spawn(function()
        while State.afkRunning do
            task.wait(60)
            if not State.afkRunning or not LocalPlayer.Parent then
                break
            end
            silenceIdle()
            nudge()
        end
    end)
end

local function resolveGuiRoot()
    local ok, hidden = pcall(function()
        return gethui()
    end)
    if ok and typeof(hidden) == "Instance" then
        return hidden
    end

    local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if playerGui then
        return playerGui
    end

    return LocalPlayer:WaitForChild("PlayerGui", 10) or Services.CoreGui
end

local GuiRoot = resolveGuiRoot()

for _, container in ipairs({ GuiRoot, Services.CoreGui }) do
    for _, name in ipairs({ "UniverseESPGui", "UniverseCrystalEsp" }) do
        pcall(function()
            local existing = container:FindFirstChild(name)
            if existing then
                existing:Destroy()
            end
        end)
    end
end

local function findRemote(name)
    local folder = Services.ReplicatedStorage:FindFirstChild(Config.RemotesFolder) or Services.ReplicatedStorage:WaitForChild(Config.RemotesFolder, 10)
    if not folder then
        return nil
    end
    return folder:FindFirstChild(name) or folder:WaitForChild(name, 5)
end

local Remotes = {
    SellRequest = findRemote("SellRequest"),
    GoHome = findRemote("GoHome"),
    HoldComplete = findRemote("CrystalHoldComplete"),
    ToggleFavorite = findRemote("ToggleFavorite"),
    DigRequest = findRemote("DigRequest"),
    BombShopQuery = findRemote("BombShopQuery"),
    BombBuyRequest = findRemote("BombBuyRequest"),
    BombShopRestocked = findRemote("BombShopRestocked"),
    PlotPlaceRequest = findRemote("PlotPlaceRequest"),
}

local ESP = {
    font = Enum.Font.GothamBold,
    sweep = 0.5,
    budget = 0.005,
    offset = Vector3.new(0, 3, 0),
    width = 250,
    height = 66,
    text = 16,
    ttl = 5,
}

pcall(function()
    ESP.font = Enum.Font.LuckiestGuy
end)

local PLAYER = {
    offset = Vector3.new(0, -8, 0),
    width = 220,
    height = 44,
    text = 15,
}

local PACE = {
    boost = Config.SpeedBoost,
    normal = Config.NormalSpeed,
    stats = 0.25,
    distance = 0.05,
}

local TP = {
    offset = Vector3.new(0, 4.5, 0),
    hold = 0.35,
    clear = {
        Vector3.new(0, 0, 0),
        Vector3.new(0, 3, 0),
        Vector3.new(0, 7, 0),
        Vector3.new(5, 3, 0),
        Vector3.new(-5, 3, 0),
        Vector3.new(0, 3, 5),
        Vector3.new(0, 3, -5),
        Vector3.new(0, 12, 0),
        Vector3.new(9, 6, 0),
        Vector3.new(-9, 6, 0),
        Vector3.new(0, 6, 9),
        Vector3.new(0, 6, -9),
        Vector3.new(0, 20, 0),
    },
}

local PICK = {
    aimRange = 5000,
    aimDot = 0.995,
    range = Config.PickRange,
    cooldown = 0.04,
    restore = 0.2,
    burst = Config.PickBurst,
    retry = 0.15,
    forget = 5,
    pad = 4,
    instantRadius = 60,
    instantTick = 0.25,
}

local COLORS = {
    money = Color3.fromRGB(60, 255, 90),
    default = Color3.fromRGB(0, 225, 255),
    extra = Color3.fromRGB(255, 255, 255),
    player = Color3.fromRGB(255, 40, 140),
    stroke = Color3.fromRGB(0, 0, 0),
    hexDistance = "00E5FF",
    hexLuck = "FFC400",
}

local TIER_NAMES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }

local LUCK = {
    rarity = { 1, 1.6, 2.6, 4.2, 7, 12 },
    base = 0.00045,
    exponent = 0.5,
    cap = 500,
    bomb = 3,
    blood = 4,
}

local MUTATION_LUCK = {
    Verdant = 15,
    Voltaic = 20,
    Gilded = 18,
    Onyx = 28,
    Terminus = 40,
    Frost = 1.4,
    Fire = 1.4,
    Thunder = 1.5,
    Starfall = 1.3,
    Aurora = 2.2,
    Radioactive = 2,
    Poison = 1.5,
    Wet = 1,
}

local WATCHED_ATTRIBUTES = {
    "Value",
    "Collected",
    "WeightKg",
    "Tier",
    "TierName",
    "CrystalName",
    "Mutation",
    "ExtraMutations",
}

local SUFFIXES = { "", "k", "M", "B", "T", "Qa" }
local PARSE_MULTIPLIERS = { k = 1e3, m = 1e6, b = 1e9, t = 1e12, qa = 1e15 }
local CONTAINER_NAMES = { "DroppedCrystals", "Crystals" }

-- ====================================================================
-- UI: WindUI + совместимый слой (старый Obsidian-подобный API)
-- Модули ниже по-прежнему вызывают AddLeftGroupbox/AddToggle/... —
-- этот слой переводит их на нативные элементы WindUI.
-- ====================================================================
local WINDUI_URL = "https://raw.githubusercontent.com/Skeltx/Mine-a-Mountain-Script/main/lib/WindUI.lua"

local windOk, WindUI = pcall(function()
    return loadstring(game:HttpGet(WINDUI_URL))()
end)

if not windOk or type(WindUI) ~= "table" then
    error("[MaM] WindUI load failed: " .. tostring(WindUI))
end

-- Выбранная тема живёт отдельным файлом: окно создаётся раньше, чем
-- появляются конфиги WindUI, а тему надо применить уже на старте.
local THEME_PATH = "WindUI/Skeltx/theme.txt"

local function readSavedTheme()
    if not (isfile and readfile and isfile(THEME_PATH)) then
        return nil
    end
    local ok, value = pcall(function()
        local text = tostring(readfile(THEME_PATH) or ""):gsub("%s+$", "")
        if text ~= "" then
            return text
        end
        return nil
    end)
    return ok and value or nil
end

local function writeSavedTheme(name)
    pcall(function()
        if makefolder then
            pcall(makefolder, "WindUI")
            pcall(makefolder, "WindUI/Skeltx")
        end
        if writefile then
            writefile(THEME_PATH, tostring(name))
        end
    end)
end

-- Пресеты тем WindUI: тот же набор, что даёт сама библиотека.
local THEME_NAMES = {
    "Dark",
    "Light",
    "Rose",
    "Plant",
    "Red",
    "Indigo",
    "Sky",
    "Violet",
    "Amber",
    "Emerald",
    "Midnight",
    "Crimson",
    "Monokai Pro",
    "Cotton Candy",
    "Mellowsi",
    "Rainbow",
}

local function isKnownTheme(name)
    for _, candidate in ipairs(THEME_NAMES) do
        if candidate == name then
            return candidate
        end
    end
    return nil
end

local savedTheme = isKnownTheme(readSavedTheme()) or "Dark"

local UiWindow = WindUI:CreateWindow({
    Title = "Mine a Mountain",
    Author = "by Skeltx",
    Folder = "Skeltx",
    Icon = "mountain",
    Theme = savedTheme,
    Size = UDim2.fromOffset(660, 480),
    MinSize = Vector2.new(560, 360),
    MaxSize = Vector2.new(900, 640),
    ToggleKey = Enum.KeyCode[Config.KeybindMenu] or Enum.KeyCode.RightControl,
    Transparent = true,
    Resizable = true,
    HideSearchBar = false,
})

-- Ссылка для cleanupAll: при повторной инжекции старый экземпляр окна
-- нужно уничтожить, иначе WindUI откажется создавать второе окно.
getgenv().MaMWindow = UiWindow

local function keyCodeOf(name)
    if typeof(name) == "EnumItem" then
        return name
    end
    if type(name) ~= "string" or name == "" then
        return nil
    end
    local ok, code = pcall(function()
        return Enum.KeyCode[name]
    end)
    if ok then
        return code
    end
    return nil
end

-- Таблица-набор (map) -> массив значений, который понимает WindUI Dropdown.
local function toSelection(value)
    if type(value) ~= "table" then
        return value
    end

    local isArray = true
    for key in pairs(value) do
        if type(key) ~= "number" then
            isArray = false
            break
        end
    end

    local out = {}
    if isArray then
        for _, item in ipairs(value) do
            out[#out + 1] = item
        end
        return out
    end

    for key, flag in pairs(value) do
        if flag == true and type(key) == "string" then
            out[#out + 1] = key
        end
    end
    return out
end

-- Прокси над элементом WindUI: .Value всегда читается "живьём",
-- а SetValue/SetValues работают как в старом API.
local function bindOption(element, methods, getters)
    methods = methods or {}
    getters = getters or {}
    return setmetatable({}, {
        __index = function(_, key)
            if getters[key] then
                return getters[key]()
            end
            if methods[key] then
                return methods[key]
            end
            return element[key]
        end,
        __newindex = function(_, key, value)
            element[key] = value
        end,
    })
end

local Library = {
    Options = {},
    Toggles = {},
    ForceCheckbox = false,
    ShowToggleFrameInKeybinds = true,
    Window = UiWindow,
}

local unloadCallbacks = {}

function Library:Notify(text, duration)
    pcall(function()
        WindUI:Notify({
            Title = "Mine a Mountain",
            Content = tostring(text),
            Duration = tonumber(duration) or 3,
        })
    end)
end

function Library:OnUnload(callback)
    if type(callback) == "function" then
        unloadCallbacks[#unloadCallbacks + 1] = callback
    end
end

function Library:Toggle(value)
    if value == nil then
        UiWindow:Toggle()
    elseif value then
        UiWindow:Open()
    else
        UiWindow:Close()
    end
end

function Library:Unload()
    local callbacks = unloadCallbacks
    unloadCallbacks = {}
    for _, callback in ipairs(callbacks) do
        pcall(callback)
    end
    pcall(function()
        UiWindow:Destroy()
    end)
end

local libraryRaw = Library
Library = setmetatable({}, {
    __index = libraryRaw,
    __newindex = function(_, key, value)
        if key == "ToggleKeybind" then
            local code = value and keyCodeOf(value.Value)
            if code then
                pcall(function()
                    UiWindow:SetToggleKey(code)
                end)
            end
        end
        libraryRaw[key] = value
    end,
})

-- WindUI Keybind не вызывает Callback при смене бинда, поэтому следим
-- за значением MenuKeybind и обновляем клавишу открытия окна.
task.spawn(function()
    local last
    while not UiWindow.Destroyed do
        local option = Library.Options.MenuKeybind
        local name = option and option.Value
        if type(name) == "string" and name ~= last then
            last = name
            local code = keyCodeOf(name)
            if code then
                pcall(function()
                    UiWindow:SetToggleKey(code)
                end)
            end
        end
        task.wait(0.2)
    end
end)

-- Все элементы с Flag: нужны, чтобы конфиг WindUI сохранял и загружал их
-- независимо от того, какой конфиг был "текущим" в момент создания.
local flagRegistry = {}

local function createKeybind(section, id, config, fallbackTitle)
    config = config or {}
    local element = section:Keybind({
        Title = config.Text or fallbackTitle or id,
        Value = config.Default or "F",
        Flag = id,
        Callback = function(value)
            if id == "MenuKeybind" then
                local code = keyCodeOf(value)
                if code then
                    pcall(function()
                        UiWindow:SetToggleKey(code)
                    end)
                end
            end
        end,
    })

    local option = bindOption(element, {
        SetValue = function(_, value)
            element:Set(value)
        end,
    })
    Library.Options[id] = option
    flagRegistry[id] = element
    return option
end

-- AddLabel: обычный текст, который умеет SetText и AddKeyPicker.
local function createLabel(section, text)
    local state = {
        paragraph = section:Paragraph({ Title = tostring(text or "") }),
    }

    local label = {}

    function label:SetText(value)
        if state.paragraph then
            state.paragraph:SetTitle(tostring(value))
        end
    end

    function label:AddKeyPicker(id, config)
        if state.paragraph then
            pcall(function()
                state.paragraph:Destroy()
            end)
            state.paragraph = nil
        end
        return createKeybind(section, id, config, text)
    end

    return label
end

local function createGroupbox(tab, title, icon)
    local section = tab:Section({
        Title = tostring(title or "Group"),
        Icon = icon,
        Box = true,
        BoxBorder = true,
        -- Секции стартуют свёрнутыми: на вкладке виден только список групп.
        Opened = false,
    })

    local box = {}

    function box:AddToggle(id, config)
        config = config or {}
        local default = config.Default == true
        local element = section:Toggle({
            Title = config.Text or id,
            Desc = config.Desc,
            Value = default,
            Flag = id,
            Callback = function(value)
                if config.Callback then
                    config.Callback(value)
                end
            end,
        })

        local option = bindOption(element, {
            SetValue = function(_, value)
                element:Set(value)
            end,
        })
        Library.Options[id] = option
        Library.Toggles[id] = option
        flagRegistry[id] = element

        -- WindUI не вызывает Callback при создании — делаем как в Obsidian.
        if config.Callback then
            pcall(config.Callback, default)
        end
        return option
    end

    function box:AddSlider(id, config)
        config = config or {}
        local default = tonumber(config.Default) or tonumber(config.Min) or 0
        local element = section:Slider({
            Title = config.Text or id,
            Desc = config.Desc,
            Flag = id,
            Step = 1,
            Value = {
                Min = tonumber(config.Min) or 0,
                Max = tonumber(config.Max) or 100,
                Default = default,
            },
            Callback = function(value)
                if config.Callback then
                    config.Callback(value)
                end
            end,
        })

        local option = bindOption(element, {
            SetValue = function(_, value)
                element:Set(tonumber(value) or default)
            end,
        }, {
            Value = function()
                return element.Value and element.Value.Default or default
            end,
        })
        Library.Options[id] = option
        flagRegistry[id] = element

        if config.Callback then
            pcall(config.Callback, default)
        end
        return option
    end

    function box:AddDropdown(id, config)
        config = config or {}
        local multi = config.Multi == true
        local element

        -- WindUI показывает в поле все выбранные пункты подряд, из-за чего
        -- длинный список превращается в обрубок. Для мультивыбора пишем
        -- короткую сводку: "All (N)" или "N selected".
        local function refreshSummaryText()
            if not multi then
                return
            end
            pcall(function()
                local ui = element.UIElements
                local button = ui and ui.Dropdown
                local label = button and button.Frame and button.Frame.Frame and button.Frame.Frame.TextLabel
                if not label then
                    return
                end
                local selected = type(element.Value) == "table" and #element.Value or 0
                local total = type(element.Values) == "table" and #element.Values or 0
                if selected <= 0 then
                    label.Text = "--"
                elseif total > 0 and selected >= total then
                    label.Text = string.format("All (%d)", total)
                elseif total > 0 then
                    label.Text = string.format("%d/%d", selected, total)
                else
                    label.Text = string.format("%d selected", selected)
                end
            end)
        end

        element = section:Dropdown({
            Title = config.Text or id,
            Desc = config.Desc,
            Flag = id,
            Values = config.Values or {},
            Multi = multi,
            AllowNone = config.AllowNull == true,
            SearchBarEnabled = false,
            Callback = function(value)
                if config.Callback then
                    config.Callback(value)
                end
                refreshSummaryText()
            end,
        })

        local option = bindOption(element, {
            SetValues = function(_, values)
                element:Refresh(values or {})
                -- Refresh выставляет Dropdown.Values уже после вывода текста,
                -- поэтому перерисовываем подпись ещё раз.
                pcall(function()
                    element:Display()
                end)
                refreshSummaryText()
            end,
            SetValue = function(_, value)
                element:Select(toSelection(value))
                refreshSummaryText()
            end,
        })

        -- WindUI держит под значение фиксированные 150 px, поэтому в узкой
        -- колонке заголовок ломается по одной букве. Сужаем поле и отдаём
        -- освободившееся место заголовку.
        pcall(function()
            local buttonWidth = 104
            local button = element.UIElements and element.UIElements.Dropdown
            if button then
                button.Size = UDim2.new(0, buttonWidth, 0, 36)
            end
            local frame = element.DropdownFrame and element.DropdownFrame.UIElements
            local titleFrame = frame and frame.Container and frame.Container.TitleFrame
            if titleFrame then
                titleFrame.Size = UDim2.new(1, -buttonWidth, 0, 0)
            end
            local title = frame and frame.Title
            if title then
                title.TextWrapped = false
                title.TextTruncate = Enum.TextTruncate.AtEnd
            end
        end)
        Library.Options[id] = option
        flagRegistry[id] = element
        return option
    end

    function box:AddInput(id, config)
        config = config or {}
        local element = section:Input({
            Title = config.Text or id,
            Desc = config.Desc,
            Flag = id,
            Placeholder = config.Placeholder or "Enter text...",
            Value = tostring(config.Default or ""),
            Callback = function(value)
                if config.Callback then
                    config.Callback(value)
                end
            end,
        })

        local option = bindOption(element, {
            SetValue = function(_, value)
                element:Set(tostring(value or ""))
            end,
        }, {
            -- Input обновляет .Value только по FocusLost, поэтому читаем текст
            -- прямо из TextBox: иначе имя конфига может быть "старым".
            Value = function()
                local ok, text = pcall(function()
                    local box = element.InputFrame.UIElements.Main:FindFirstChild("TextBox", true)
                    return box and box.Text
                end)
                if ok and type(text) == "string" then
                    return text
                end
                return element.Value or ""
            end,
        })
        Library.Options[id] = option
        flagRegistry[id] = element
        return option
    end

    function box:AddButton(text, callback)
        return section:Button({
            Title = tostring(text or "Button"),
            Icon = "",
            Justify = "Between",
            Callback = function()
                if callback then
                    callback()
                end
            end,
        })
    end

    function box:AddDivider()
        return section:Divider()
    end

    function box:AddLabel(text)
        return createLabel(section, text)
    end

    return box
end

local function createTab(title, icon)
    local tab = UiWindow:Tab({
        Title = tostring(title or "Tab"),
        Icon = icon,
    })

    -- Две независимые колонки, как в Obsidian: левые и правые группы
    -- раскладываются своими стеками и друг на друга не влияют.
    local columns = tab:HStack({})
    local leftColumn = columns:VStack({})
    local rightColumn = columns:VStack({})

    -- HStack ставит детям Size.Y.Scale = 1; при AutomaticSize="Y" у самого
    -- HStack это даёт циклическую разметку, поэтому фиксируем высоту по контенту.
    local gap = tonumber(tab.Gap) or 6
    local halfOffset = -math.floor(gap / 2)
    for _, column in ipairs({ leftColumn, rightColumn }) do
        local columnFrame = column.ElementFrame
        if columnFrame then
            columnFrame.Size = UDim2.new(0.5, halfOffset, 0, 0)
        end
    end

    local wrapper = {}

    function wrapper:AddLeftGroupbox(groupTitle, groupIcon)
        return createGroupbox(leftColumn, groupTitle, groupIcon)
    end

    function wrapper:AddRightGroupbox(groupTitle, groupIcon)
        return createGroupbox(rightColumn, groupTitle, groupIcon)
    end

    return wrapper
end

local Window = {}

function Window:AddTab(title, icon)
    return createTab(title, icon)
end

local Tabs = {
    esp = Window:AddTab("ESP", "eye"),
    teleports = Window:AddTab("Teleports", "crosshair"),
    farming = Window:AddTab("Farming", "pickaxe"),
    movement = Window:AddTab("Movement", "zap"),
}

local EventsTab = Window:AddTab("Events", "calendar")
local SettingsTab = Window:AddTab("Settings", "sliders-horizontal")
local OtherTab = Window:AddTab("Other", "box")

-- ====================================================================
-- SaveManager / ThemeManager: обёртки над WindUI ConfigManager
-- ====================================================================
local SaveManager = {}
local ThemeManager = {}

local saveFolder = "Skeltx"
local autoloadPath = "WindUI/" .. saveFolder .. "/autoload.txt"

local function configManager()
    local manager = UiWindow.ConfigManager
    if type(manager) == "table" then
        return manager
    end
    return nil
end

function SaveManager:SetLibrary() end
function SaveManager:IgnoreThemeSettings() end
function SaveManager:SetIgnoreIndexes() end

function SaveManager:SetFolder(folder)
    if type(folder) == "string" and folder ~= "" then
        saveFolder = folder
        autoloadPath = "WindUI/" .. saveFolder .. "/autoload.txt"
    end
end

function SaveManager:RefreshConfigList()
    local manager = configManager()
    if not manager then
        return {}
    end
    local ok, list = pcall(function()
        return manager:AllConfigs()
    end)
    if ok and type(list) == "table" then
        return list
    end
    return {}
end

function SaveManager:Save(name)
    if type(name) ~= "string" or name:gsub("%s", "") == "" then
        return false, "empty config name"
    end
    local manager = configManager()
    if not manager then
        return false, "config manager is unavailable"
    end
    local ok, err = pcall(function()
        local config = manager:CreateConfig(name)
        if not config then
            error("failed to create config")
        end
        for flag, element in pairs(flagRegistry) do
            config:Register(flag, element)
        end
        config:Save()
    end)
    if not ok then
        return false, tostring(err)
    end
    return true
end

function SaveManager:Load(name)
    if type(name) ~= "string" or name == "" then
        return false, "no config selected"
    end
    local manager = configManager()
    if not manager then
        return false, "config manager is unavailable"
    end
    local ok, result, err = pcall(function()
        local config = manager:CreateConfig(name)
        if not config then
            error("failed to create config")
        end
        for flag, element in pairs(flagRegistry) do
            config:Register(flag, element)
        end
        return config:Load()
    end)
    if not ok then
        return false, tostring(result)
    end
    if result == false then
        return false, tostring(err or "failed to load config")
    end
    return true
end

function SaveManager:Delete(name)
    if type(name) ~= "string" or name == "" then
        return false, "no config selected"
    end
    local manager = configManager()
    if not manager then
        return false, "config manager is unavailable"
    end
    local ok, success, err = pcall(function()
        return manager:DeleteConfig(name)
    end)
    if not ok then
        return false, tostring(success)
    end
    if success then
        return true
    end
    return false, tostring(err or "failed to delete config")
end

local function readAutoload()
    local ok, name = pcall(function()
        if isfile and isfile(autoloadPath) then
            local value = tostring(readfile(autoloadPath) or "")
            value = value:gsub("%s+$", "")
            if value ~= "" then
                return value
            end
        end
        return nil
    end)
    if ok then
        return name
    end
    return nil
end

local function writeAutoload(name)
    pcall(function()
        if type(name) == "string" and name ~= "" then
            if makefolder then
                pcall(makefolder, "WindUI")
                pcall(makefolder, "WindUI/" .. saveFolder)
            end
            if writefile then
                writefile(autoloadPath, name)
            end
        elseif delfile and isfile and isfile(autoloadPath) then
            delfile(autoloadPath)
        end
    end)
end

function SaveManager:GetAutoloadConfig()
    return readAutoload() or "none"
end

function SaveManager:SaveAutoloadConfig(name)
    local saved, err = SaveManager:Save(name)
    if not saved then
        return false, err
    end
    writeAutoload(name)
    return true
end

function SaveManager:DeleteAutoLoadConfig()
    writeAutoload(nil)
    return true
end

function SaveManager:LoadAutoloadConfig()
    local name = readAutoload()
    if not name then
        return
    end
    task.spawn(function()
        task.wait(1)
        pcall(function()
            SaveManager:Load(name)
        end)
    end)
end

-- Пресеты берутся из THEME_NAMES, объявленного рядом с окном.
local currentTheme = savedTheme
local themePicker = nil

local function applyTheme(name)
    if type(name) ~= "string" or name == "" or name == currentTheme then
        return
    end
    local ok = pcall(function()
        WindUI:SetTheme(name)
    end)
    if ok then
        currentTheme = name
        writeSavedTheme(name)
    end
end

function ThemeManager:SetLibrary() end
function ThemeManager:SetFolder() end
function ThemeManager:IgnoreThemeSettings() end

function ThemeManager:ApplyToTab(tab)
    if themePicker or not tab then
        return
    end
    local box = tab:AddRightGroupbox("Themes", "palette")
    themePicker = box:AddDropdown("ThemePreset", {
        Text = "Theme preset",
        Values = THEME_NAMES,
        Multi = false,
        Callback = function(value)
            applyTheme(value)
        end,
    })
    themePicker:SetValue(currentTheme)
end

local EspHolder = Instance.new("Folder")
EspHolder.Name = "UniverseCrystalEsp"
EspHolder.Parent = GuiRoot

local function reportError(context, err)
    local now = os.clock()
    if now - State.lastReport < 5 then
        return
    end
    State.lastReport = now
    warn(string.format("[Skeltx] %s: %s", context, tostring(err)))
end

local function formatShort(n, prefix)
    n = tonumber(n) or 0
    prefix = prefix or ""
    local sign = n < 0 and "-" or ""
    n = math.abs(n)
    if n < 1000 then
        return string.format("%s%s%d", sign, prefix, math.floor(n + 0.5))
    end
    local index = 0
    while n >= 1000 and index < #SUFFIXES - 1 do
        n /= 1000
        index += 1
    end
    return string.format("%s%s%.2f%s", sign, prefix, n, SUFFIXES[index + 1])
end

local function formatWeight(kg)
    kg = tonumber(kg) or 0
    if kg >= 1000 then
        return formatShort(kg) .. "kg"
    end
    return string.format("%.1fkg", kg)
end

local function formatDistance(studs)
    studs = tonumber(studs) or 0
    if studs >= 1000 then
        return string.format("%.1fkm", studs / 1000)
    end
    return string.format("%dm", math.floor(studs + 0.5))
end

local function formatLuck(score)
    local pct = (tonumber(score) or 0) * 100
    if pct <= 0 then
        return "+0%"
    end
    if pct < 1 then
        return string.format("+%.2f%%", pct)
    end
    if pct < 10 then
        return string.format("+%.1f%%", pct)
    end
    return string.format("+%.0f%%", pct)
end

local function parseValue(text)
    if type(text) ~= "string" then
        return nil
    end
    local cleaned = text:lower():gsub("[%s,%$_]", "")
    if cleaned == "" then
        return 0
    end
    local number, suffix = cleaned:match("^(%d*%.?%d+)(%a*)$")
    if not number then
        return nil
    end
    local base = tonumber(number)
    if not base then
        return nil
    end
    if suffix == "" then
        return base
    end
    local multiplier = PARSE_MULTIPLIERS[suffix]
    if not multiplier then
        return nil
    end
    return base * multiplier
end

local function bindCharacter(character)
    if not character then
        State.rootPart = nil
        return
    end
    State.rootPart = character:FindFirstChild("HumanoidRootPart")
end

bindCharacter(LocalPlayer.Character)

Connections.characterConn = LocalPlayer.CharacterAdded:Connect(function(character)
    State.rootPart = nil
    State.tpState = nil
    local waiter
    waiter = character.ChildAdded:Connect(function(child)
        if child.Name == "HumanoidRootPart" then
            State.rootPart = child
            waiter:Disconnect()
        end
    end)
    bindCharacter(character)
    if State.rootPart then
        waiter:Disconnect()
    end
end)

local function getRoot()
    if State.rootPart and State.rootPart.Parent then
        return State.rootPart
    end
    bindCharacter(LocalPlayer.Character)
    return State.rootPart
end

local function getAttr(inst, name)
    if not inst then
        return nil
    end
    local ok, value = pcall(inst.GetAttribute, inst, name)
    if ok then
        return value
    end
    return nil
end

local function crystalValue(inst)
    return tonumber(getAttr(inst, "Value")) or 0
end

local function crystalWeight(inst)
    return tonumber(getAttr(inst, "WeightKg")) or 0
end

local function crystalTier(inst)
    return tonumber(getAttr(inst, "Tier")) or 0
end

local function crystalRarity(inst)
    local name = getAttr(inst, "TierName")
    if type(name) == "string" and name ~= "" then
        return name
    end
    return TIER_NAMES[crystalTier(inst)] or "Unknown"
end

local function crystalName(inst)
    local name = getAttr(inst, "CrystalName")
    if type(name) == "string" and name ~= "" then
        return name
    end
    return inst and inst.Name or "Crystal"
end

local function crystalColor(inst)
    local r = tonumber(getAttr(inst, "TierColorR"))
    local g = tonumber(getAttr(inst, "TierColorG"))
    local b = tonumber(getAttr(inst, "TierColorB"))
    if r and g and b then
        return Color3.fromRGB(r, g, b)
    end
    return COLORS.default
end

local function mutationLuck(name)
    if type(name) ~= "string" or name == "" then
        return 1
    end
    return MUTATION_LUCK[name] or 1
end

local function combinedLuckMult(inst)
    local mutation = getAttr(inst, "Mutation")
    local roll = tonumber(getAttr(inst, "MutationLuckRoll"))
    local multiplier = (roll and roll > 0) and roll or mutationLuck(mutation)

    local extra = getAttr(inst, "ExtraMutations")
    if type(extra) == "string" and extra ~= "" then
        for name in string.gmatch(extra, "[^,]+") do
            if name ~= "" then
                multiplier *= mutationLuck(name)
            end
        end
    end

    if getAttr(inst, "IsBloodCrystal") == true then
        multiplier *= LUCK.blood
    end

    if getAttr(inst, "AdminMutation") == "Radioactive" and mutation ~= "Radioactive" then
        local hasRadioactive = type(extra) == "string" and extra:find("Radioactive", 1, true) ~= nil
        if not hasRadioactive then
            multiplier *= mutationLuck("Radioactive")
        end
    end

    return multiplier
end

local function computeLuck(inst)
    local tier = crystalTier(inst)
    if tier <= 0 then
        return 0
    end

    local weight = math.max(0, crystalWeight(inst))
    local base = (LUCK.rarity[tier] or LUCK.rarity[1]) * math.min(weight, LUCK.cap) ^ LUCK.exponent * LUCK.base

    if getAttr(inst, "BombCrystal") == true then
        base *= LUCK.bomb
    end

    return base * combinedLuckMult(inst)
end

local function luckLabel(inst)
    local hover = inst:FindFirstChild("CrystalHover")
    if not hover then
        return nil
    end
    local label = hover:FindFirstChild("LuckBoost")
    if not label or not label:IsA("TextLabel") then
        return nil
    end
    return label
end

local function luckLabelText(inst)
    local label = luckLabel(inst)
    if not label then
        return nil
    end
    return label.Text
end

local function crystalLuck(inst)
    local text = luckLabelText(inst)
    if type(text) == "string" then
        local pct = tonumber(text:match("([%d%.]+)%s*%%"))
        if pct and pct > 0 then
            return pct / 100
        end
    end
    return computeLuck(inst)
end

local function meetsFilter(inst, value)
    if not State.valueFilter then
        return true
    end
    return (value or crystalValue(inst)) >= State.minValue
end

local function ownsGamepass(name)
    local folder = LocalPlayer:FindFirstChild("GamepassesOwned")
    if not folder then
        return false
    end
    local flag = folder:FindFirstChild(name)
    return flag ~= nil and flag:IsA("BoolValue") and flag.Value == true
end

local function realStat(name)
    local data = LocalPlayer:FindFirstChild("PlayerData")
    local stats = data and data:FindFirstChild("RealStats")
    local entry = stats and stats:FindFirstChild(name)
    if not entry then
        return nil
    end
    return tonumber(entry.Value)
end

local function hasActiveRune(keyword)
    local data = LocalPlayer:FindFirstChild("PlayerData")
    local plot = data and data:FindFirstChild("PlotData")
    local runes = plot and plot:FindFirstChild("Runes")
    if not runes then
        return false
    end

    for _, child in ipairs(runes:GetChildren()) do
        local runeName = child:GetAttribute("RuneName")
        if type(runeName) == "string" and runeName:find(keyword, 1, true) then
            if (tonumber(child:GetAttribute("Remaining")) or 0) > 0 then
                return true
            end
        end
    end
    return false
end

local function backpackCapacity()
    if LocalPlayer:GetAttribute("InfBackpack") == true then
        return math.huge
    end

    local base = realStat("CarryWeight") or 10
    if ownsGamepass("CarryKgPlus4") then
        base *= 4
    end

    local total = base + (realStat("CarryWeightBonus") or 0)
    if hasActiveRune("Weight") then
        return total * 2
    end

    return total
end

local function backpackWeight()
    local total = 0

    local function scan(container)
        if not container then
            return
        end
        for _, child in ipairs(container:GetChildren()) do
            if child:IsA("Tool") and getAttr(child, "Tier") ~= nil then
                local kg = tonumber(getAttr(child, "WeightKg"))
                if kg then
                    total += kg
                end
            end
        end
    end

    scan(LocalPlayer:FindFirstChildOfClass("Backpack"))
    scan(LocalPlayer.Character)

    return total
end

local function backpackFree()
    local capacity = backpackCapacity()
    if capacity == math.huge then
        return math.huge
    end
    return capacity - backpackWeight()
end

local function looksLikeCrystal(inst)
    if not inst:IsA("BasePart") then
        return false
    end
    return inst.Name:find("Crystal", 1, true) ~= nil
end

local crystalFlags = setmetatable({}, { __mode = "k" })

local function isCrystal(inst)
    local cached = crystalFlags[inst]
    if cached ~= nil then
        return cached
    end

    local result = false
    if inst:IsA("BasePart") and getAttr(inst, "Value") ~= nil then
        result = getAttr(inst, "CrystalName") ~= nil or inst.Name:find("Crystal", 1, true) ~= nil
    end

    crystalFlags[inst] = result
    return result
end

local function rebuildContainers()
    table.clear(Storage.containerList)
    local seen = {}

    local function push(container)
        if not container or seen[container] then
            return
        end
        seen[container] = true
        Storage.containerList[#Storage.containerList + 1] = container
    end

    push(Services.Workspace)
    for _, name in ipairs(CONTAINER_NAMES) do
        push(Services.Workspace:FindFirstChild(name))
    end

    local things = Services.Workspace:FindFirstChild("Things")
    if things then
        for _, name in ipairs(CONTAINER_NAMES) do
            push(things:FindFirstChild(name))
        end
    end
end

local function eachContainer(fn)
    local now = os.clock()
    local stale = #Storage.containerList == 0 or now - State.containerClock >= 1

    if not stale then
        for _, container in ipairs(Storage.containerList) do
            if not container.Parent and container ~= Services.Workspace then
                stale = true
                break
            end
        end
    end

    if stale then
        State.containerClock = now
        rebuildContainers()
    end

    for _, container in ipairs(Storage.containerList) do
        fn(container)
    end
end


local function requestStream(position)
    if typeof(position) ~= "Vector3" then
        return
    end

    local now = os.clock()
    if State.streamSpot and now - State.streamMark < 0.3 and (State.streamSpot - position).Magnitude < 32 then
        return
    end

    State.streamMark = now
    State.streamSpot = position

    task.spawn(function()
        pcall(function()
            LocalPlayer:RequestStreamAroundAsync(position, 1)
        end)
    end)
end

local function applyPivot(cframe)
    local character = LocalPlayer.Character
    if not character then
        return false
    end

    requestStream(cframe.Position)

    local root = getRoot()
    if not root then
        return false
    end

    local moved = pcall(function()
        character:PivotTo(cframe)
    end)

    if not moved then
        moved = pcall(function()
            root.CFrame = cframe
        end)
    end

    if not moved then
        return false
    end

    pcall(function()
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end)

    return true
end

local function findClearGoal(position, ignore)
    local params = OverlapParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignore
    params.MaxParts = 1

    for _, offset in ipairs(TP.clear) do
        local candidate = position + offset
        local ok, hits = pcall(function()
            return Services.Workspace:GetPartBoundsInRadius(candidate, 2.5, params)
        end)

        if ok and #hits == 0 then
            return candidate
        end
    end

    return position + TP.clear[#TP.clear]
end

local function finishTeleport()
    if not State.tpState then
        return
    end

    local root = getRoot()
    if root then
        pcall(function()
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end)
    end

    local character = LocalPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if humanoid then
        pcall(function()
            humanoid.PlatformStand = false
            humanoid:SetStateEnabled(Enum.HumanoidStateType.Freefall, true)
            humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
            humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
            humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
        end)
    end

    State.tpState = nil
end

local function teleportTo(target)
    local position
    if typeof(target) == "Vector3" then
        position = target
    elseif typeof(target) == "Instance" and target.Parent then
        position = target.Position
    end

    if not position then
        return false
    end

    local character = LocalPlayer.Character
    if not character then
        return false
    end

    local root = getRoot()
    if not root then
        return false
    end

    finishTeleport()

    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if humanoid then
        pcall(function()
            if humanoid.SeatPart or humanoid.Sit then
                humanoid.Sit = false
            end
            humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
            humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
        end)
    end

    local ignore = { character }
    if typeof(target) == "Instance" then
        ignore[#ignore + 1] = target
    end

    local goalFrame = CFrame.new(findClearGoal(position + TP.offset, ignore))
    if not applyPivot(goalFrame) then
        return false
    end

    State.tpState = {
        goal = goalFrame,
        holdUntil = os.clock() + TP.hold,
    }

    return true
end

local function schedule(delay, fn)
    Storage.pendingActions[#Storage.pendingActions + 1] = { at = os.clock() + delay, fn = fn }
end


-- === Центральный планировщик Heartbeat (перенесён из монолита) ===
-- Каждый модуль регистрирует свои тик-функции через E.* — см. футеры модулей.
Connections.schedulerConn = Services.RunService.Heartbeat:Connect(function(deltaTime)
    if State.tpState then
        local ok, err = pcall(function()
            local fnPivot, fnFinish = E.applyPivot, E.finishTeleport
            if not fnPivot or not fnFinish then
                error("teleport core module not loaded yet")
            end
            if not fnPivot(State.tpState.goal) then
                fnFinish()
                return
            end

            if os.clock() >= State.tpState.holdUntil then
                fnFinish()
            end
        end)

        if not ok then
            if E.finishTeleport then
                pcall(E.finishTeleport)
            end
            reportError("teleport", err)
        end
    end

    if State.autoPickupActive and E.PickupTick then
        local ok, err = pcall(E.PickupTick)
        if not ok then
            reportError("pickup", err)
        end
    end

    if State.instantPromptActive and E.InstantTick then
        State.instantAccumulator += deltaTime
        if State.instantAccumulator >= PICK.instantTick then
            State.instantAccumulator = 0
            local ok, err = pcall(E.InstantTick)
            if not ok then
                reportError("instant", err)
            end
        end
    end

    if State.speedActive and E.MovementTick then
        local ok, err = pcall(E.MovementTick)
        if not ok then
            reportError("speed", err)
        end
    end

    if State.playerEspActive and E.PlayerEspTick then
        local ok, err = pcall(E.PlayerEspTick)
        if not ok then
            reportError("playerEsp", err)
        end
    end

    if E.SlowTick then
        State.statsAccumulator += deltaTime
        if State.statsAccumulator >= PACE.stats then
            State.statsAccumulator = 0
            local ok, err = pcall(E.SlowTick)
            if not ok then
                reportError("backpack", err)
            end
        end
    end

    if #Storage.pendingActions == 0 then
        return
    end

    local now = os.clock()
    for index = #Storage.pendingActions, 1, -1 do
        local job = Storage.pendingActions[index]
        if now >= job.at then
            table.remove(Storage.pendingActions, index)
            local ok, err = pcall(job.fn)
            if not ok then
                reportError("action", err)
            end
        end
    end
end)

-- === Экспорт модуля ===
E.Services = Services
E.LocalPlayer = LocalPlayer
E.Mouse = Mouse
E.Config = Config
E.State = State
E.Storage = Storage
E.Connections = Connections
E.GuiRoot = GuiRoot
E.Remotes = Remotes
E.ESP = ESP
E.PLAYER = PLAYER
E.PACE = PACE
E.TP = TP
E.PICK = PICK
E.COLORS = COLORS
E.TIER_NAMES = TIER_NAMES
E.LUCK = LUCK
E.MUTATION_LUCK = MUTATION_LUCK
E.WATCHED_ATTRIBUTES = WATCHED_ATTRIBUTES
E.SUFFIXES = SUFFIXES
E.PARSE_MULTIPLIERS = PARSE_MULTIPLIERS
E.CONTAINER_NAMES = CONTAINER_NAMES
E.Library = Library
E.SaveManager = SaveManager
E.ThemeManager = ThemeManager
E.Window = Window
E.Tabs = Tabs
E.SettingsTab = SettingsTab
E.EventsTab = EventsTab
E.OtherTab = OtherTab
E.EspHolder = EspHolder
E.reportError = reportError
E.formatShort = formatShort
E.formatWeight = formatWeight
E.formatDistance = formatDistance
E.formatLuck = formatLuck
E.parseValue = parseValue
E.bindCharacter = bindCharacter
E.getRoot = getRoot
E.getAttr = getAttr
E.crystalValue = crystalValue
E.crystalWeight = crystalWeight
E.crystalTier = crystalTier
E.crystalRarity = crystalRarity
E.crystalName = crystalName
E.crystalColor = crystalColor
E.mutationLuck = mutationLuck
E.combinedLuckMult = combinedLuckMult
E.computeLuck = computeLuck
E.luckLabel = luckLabel
E.luckLabelText = luckLabelText
E.crystalLuck = crystalLuck
E.meetsFilter = meetsFilter
E.ownsGamepass = ownsGamepass
E.realStat = realStat
E.hasActiveRune = hasActiveRune
E.looksLikeCrystal = looksLikeCrystal
E.backpackCapacity = backpackCapacity
E.backpackWeight = backpackWeight
E.backpackFree = backpackFree
E.isCrystal = isCrystal
E.rebuildContainers = rebuildContainers
E.eachContainer = eachContainer
E.requestStream = requestStream
E.applyPivot = applyPivot
E.findClearGoal = findClearGoal
E.finishTeleport = finishTeleport
E.teleportTo = teleportTo
E.schedule = schedule
