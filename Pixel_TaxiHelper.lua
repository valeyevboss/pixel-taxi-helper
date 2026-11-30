script_name('Pixel Taxi Helper')
script_author('Nikita Valeyev')
script_version('1.0.1')

-- =========================
-- Подключаемые библиотеки
-- =========================
local imgui = require 'mimgui'
local encoding = require 'encoding'
local json = require 'dkjson'
local render = require 'lib.render'
local inicfg = require 'inicfg'
local lfs = require 'lfs'
local ffi = require "ffi"

-- Для воспроизведения звуков, аудио
ffi.cdef[[
    int PlaySoundA(const char *pszSound, void* hmod, unsigned int fdwSound);
]]

-- Для генерации картинки.
ffi.cdef[[
    void* ShellExecuteA(void* hwnd, const char* lpOperation, const char* lpFile, const char* lpParameters, const char* lpDirectory, int nShowCmd);
]]
local shell32 = ffi.load("shell32")

local winmm = ffi.load("winmm")
local SND_ASYNC = 0x0001
local SND_FILENAME = 0x00020000

require 'lib.moonloader'
require 'lib.sampfuncs'
require 'vkeys'
local sampev = require 'lib.samp.events'

encoding.default = 'CP1251'
u8 = encoding.UTF8

-- Переменные автора и даты
local authorName = "Nikita Valeyev"
local testersName = "Lir_Ika"
local lastdateUpdate = "30.11.2026"
local nickname = "Not found"

-- ==========================
-- Переменные
-- ==========================

-- Окна
local window = {
	mainMenu = imgui.new.bool(false),
	cratePrices = imgui.new.bool(false)
}

-- Навигация
local selectedTab = 1 -- 1: Статистика, 2: Настройки и т.д.
local isSelectionMode = false
local selectedSessions = {} -- [globalIndex] = true

-- Иконки
local Icons = {
	logo = nil,
	notfound = nil,
	reportTaxi = nil,
}

-- Статистика
local playerStats = {
    level = "0",
    exp = "0/0",
    crates = "0 шт."
}

-- Состояние авто-прохода по меню /mm для автоматического обновления статистики
local silentStatsStep = 0

-- Сессия и данные
local sessionData = {
    todayDate = os.date("%d.%m.%Y"),
    todayTotalTime = 0,
	todayOrders = 0,
    currentSession = nil,
    history = {}
}

-- Выполненные заказы
local currentOrders = {
    session = 0,
    today = 0
}

-- Финансы и заработок
local currentFinance = {
    earned = 0,
    crates = 0,
    cratesEarned = 0
}

-- Цены и стоимость ларцов
local crateData = {
	["item1030"] = { name = "Шашка такси (желтая) [деталь тюнинга]", price = 150000000 },
	["item1031"] = { name = "Шашка такси (белый) [деталь тюнинга]", price = 150000000 },
	["item1032"] = { name = "Шашка такси (черный-1) [деталь тюнинга]", price = 150000000 },
	["item1033"] = { name = "Шашка такси (черный-2) [деталь тюнинга]", price = 150000000 },
    ["item10251"] = { name = "Кейс Frame", price = 11500000 },
    ["item10269"] = { name = "GG Регистратор", price = 350000 },
    ["item3920"]  = { name = "Concept Car Luxury", price = 170000 },
    ["item1768"]  = { name = "Ящик Minecraft", price = 80000 },
    ["item1766"]  = { name = "Ящик Marvel", price = 200000 },
    ["item1767"]  = { name = "Ящик Джентельменов", price = 75000 },
    ["item1939"]  = { name = "Ностальгический ящик", price = 80000 },
    ["item1769"]  = { name = "Супер мото-ящик", price = 90000 },
	["item1770"]  = { name = "Супер авто-ящик", price = 230000 },
    ["item1638"]  = { name = "Rare Box Red", price = 40000 },
    ["item1639"]  = { name = "Rare Box Blue", price = 40000 },
    ["item1637"]  = { name = "Rare Box Yellow", price = 40000 },
    ["item4584"]  = { name = "Рандомный Ларец", price = 100000 },
    ["item7698"]  = { name = "Пасхальный ларец 2024", price = 100000 },
	["item7759"]  = { name = "Ларец Arizona", price = 250000 },
	["item3991"]  = { name = "Ларец Mortal Combat", price = 75000 },
	["item5323"]  = { name = "Ларец Vice City", price = 245000 },
    ["item2149"]  = { name = "Ларец олигарха", price = 100000 },
    ["item4793"]  = { name = "Ларец развозчика продуктов", price = 180000 },
    ["item6199"]  = { name = "Ларец семейных охранников", price = 200000 },
    ["item5810"]  = { name = "Ларец Хэллоуин 2022", price = 200000 },
    ["item3559"]  = { name = "Ларец организации", price = 50000 },
    ["item2187"]  = { name = "Ларец кастомных аксессуаров", price = 85000 },
    ["item3565"]  = { name = "Ларец крафтера", price = 150000 },
    ["item8552"]  = { name = "Ларец мусорщика", price = 225000 },
    ["item4242"]  = { name = "Ларец рыболова", price = 175000 },
    ["item6234"]  = { name = "Ларец петуха", price = 150000 },
    ["item7480"]  = { name = "Ларец Fortnite", price = 100000 },
    ["item1852"]  = { name = "Super Car Box", price = 400000 },
    ["item1853"]  = { name = "Ларец с премией", price = 160000 },
    ["item5479"]  = { name = "Ларец Tidex", price = 50000 },
    ["item4794"]  = { name = "Ларец кладоискателя", price = 140000 },
    ["item9904"]  = { name = "Ларец Death Match", price = 1300000 },
	["item9905"]  = { name = "Ларец Triple War", price = 900000 },
    ["item2002"]  = { name = "Одежда из секонд-хенда", price = 70000 },
}

-- Сохраняем эталонные цены для возможности сброса и миграций при обновлениях
local defaultCratePrices = {}
for id, info in pairs(crateData) do
    defaultCratePrices[id] = info.price
end

-- Состояние редактора цен ларцов
local crateSearchBuf = imgui.new.char[128]("")
local cratePriceInputs = {}
local sortedCrateKeys = {}

local function initCratePriceEditor()
    sortedCrateKeys = {}
    for id, info in pairs(crateData) do
        table.insert(sortedCrateKeys, id)
        if not cratePriceInputs[id] then
            cratePriceInputs[id] = imgui.new.int(info.price or 0)
        else
            cratePriceInputs[id][0] = info.price or 0
        end
    end
    -- Сортируем по названию (или можешь убрать sort, если нужен другой порядок)
    table.sort(sortedCrateKeys, function(a, b)
        return (crateData[a].name or "") < (crateData[b].name or "")
    end)
end

-- Переменные оверлея уведомлений
local ovlPushM = {
    -- Состояние и данные
    active = false,
    text = "",
    timer = 0,
    duration = 9999,
    alpha = 0,
	
	queue = {}, -- Очередь уведомлений
	
	-- Шрифты, размеры и цвета
    fontSize = 14,
    font = renderCreateFont('Arial', 14, 5),
    
    colors = {
        default = 0xFFFFFFFF,
        yellow  = 0xFFFFD200
    },
	
	-- Конфигурация типов (звуки, акцентные цвета и т.д.)
    types = {
        success = {
            sound = getWorkingDirectory() .. "\\config\\pixel_armyhelper\\sound\\success.wav",
            accentColor = 0xFF2ECC71 -- Зеленый
        },
        warning = {
            sound = getWorkingDirectory() .. "\\config\\pixel_armyhelper\\sound\\warning.wav",
            accentColor = 0xFFF1C40F -- Желтый
        },
        error = {
            sound = getWorkingDirectory() .. "\\config\\pixel_armyhelper\\sound\\error.wav",
            accentColor = 0xE74C3C -- Красный
        },
        info = {
            sound = nil,
            accentColor = 0xFF3498DB -- Синий
        }
    },
	
    -- Режим редактирования позиции
    editPos = false,
    isDragging = false,
    dragOffset = { x = 0, y = 0 },
	
	-- Расположение и размеры
    pos = { x = 20, y = 20 },
    padding = 10,
    radius = 12
}

-- Переменные оверлея такси
local ovlTaxi = {
    fontSizes = { "8pt", "9pt", "10pt", "11pt", "12pt", "13pt", "14pt" },
    fontSizeValues = { 8, 9, 10, 11, 12, 13, 14 },
    fontSizeIndex = imgui.new.int(2), -- По умолчанию 10pt (индекс 2 в Lua: 0-indexed в ImGui)

    font = renderCreateFont('Arial', 10, 5),
    lineSpacing = 18,

    -- Режим редактирования позиции
    editPos = false,
    isDragging = false,
    dragOffset = { x = 0, y = 0 },

    -- Цвета
    colors = {
		bgDefault  = 0xC2000000, -- Полупрозрачный темно-серый/черный фон
        bgEdit     = 0x66FF4444, -- Полупрозрачный красный фон для режима редактора
        editBorder = 0xAAFF4444, -- Красная рамка при перетаскивании
        text       = 0xFFFFFFFF, -- Белый цвет текста
		money      = 0xFF35FF35  -- Зеленый цвет для суммы
    }
}

-- Настройки
local settings = {
	hotkeys = {
		mainMenu       = 0x71, -- F2
		domkrat	       = 0x22, -- PageDown
    },
	push = {
		enabled        = true, -- Включение уведомлений
		sound          = true, -- звук
		pos            = { x = 20, y = 20 }, -- позиция
	},
	taxi = {
		enabled        = true, -- Включение оверлей такси
        background     = false, -- Фон оверлея
		pos            = { x = 31, y = 594 },
	}
}

-- Таблица ImGui-переменных
local ui = {
	push = {
		enabled        = imgui.new.bool(settings.push.enabled),
		sound          = imgui.new.bool(settings.push.sound)
	},
	taxi = {
		enabled        = imgui.new.bool(settings.taxi.enabled),
        background     = imgui.new.bool(settings.taxi.background)
	},
}

-- ===================================
-- Функция ввода и форматирования
-- ===================================

-- Клавиши, их коды и реальное название
local function keyToName(key)
    if not key or type(key) ~= "number" then return "Не выбрано" end
	
    local names = {
        [0x01] = "LMB", [0x02] = "RMB", [0x04] = "MMB",
        [0x08] = "Backspace", [0x09] = "Tab", [0x0D] = "Enter",
        [0x10] = "Shift", [0x11] = "Ctrl", [0x12] = "Alt",
        [0x13] = "Pause", [0x14] = "CapsLock", [0x1B] = "Esc", [0x20] = "Space",
        [0x21] = "PageUp", [0x22] = "PageDown", [0x23] = "End", [0x24] = "Home",
        [0x25] = "Left", [0x26] = "Up", [0x27] = "Right", [0x28] = "Down",
        [0x2C] = "PrintScreen", [0x2D] = "Insert", [0x2E] = "Delete", [0x91] = "ScrollLock",
        [0x70] = "F1", [0x71] = "F2", [0x72] = "F3", [0x73] = "F4", [0x74] = "F5", [0x75] = "F6",
        [0x76] = "F7", [0x77] = "F8", [0x78] = "F9", [0x79] = "F10", [0x7A] = "F11", [0x7B] = "F12",
    }

    if key >= 0x41 and key <= 0x5A then return string.char(key) end -- A-Z
    if key >= 0x30 and key <= 0x39 then return string.char(key) end -- 0-9
    if key >= 0x60 and key <= 0x69 then return "Num " .. tostring(key - 0x60) end -- NumPad

    if names[key] then return names[key] end
    return "VK_"..tostring(key)
end

-- Формирование названия комбинации клавиш (Модификатор + Клавиша)
local function getCombinationName(key, modifier)
    if not key or key == 0 then return "Не выбрано" end
    local modName = ""
    if modifier == 0x11 then modName = "Ctrl + "
    elseif modifier == 0x10 then modName = "Shift + "
    elseif modifier == 0x12 then modName = "Alt + "
    end
    return modName .. keyToName(key)
end

-- Имена хоткеев для всех действий
local HOTKEY_TITLES = {
    mainMenu = "Главное окно",
    domkrat  = "Авто-Домкрат",
}

-- Возвращает читаемое название хоткея по его ключу
local function getHotkeyTitle(keyId)
    return HOTKEY_TITLES[keyId] or tostring(keyId)
end

-- Форматирование времени
function formatTime(seconds, mode)
    seconds = tonumber(seconds) or 0
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    local sec = math.floor(seconds % 60)

    mode = mode or "HMS" -- По умолчанию: часы:минуты:секунды

    if mode == "S" then
        return string.format("%02d", sec)

    elseif mode == "MS" then
        local totalMinutes = math.floor(seconds / 60)
        return string.format("%02d:%02d", totalMinutes, sec)

    elseif mode == "HM" then
        return string.format("%02d:%02d", hours, minutes)

    elseif mode == "HMS" then
        return string.format("%02d:%02d:%02d", hours, minutes, sec)
    end

    return string.format("%02d:%02d:%02d", hours, minutes, sec)
end

-- Форматирование денег через запятую
function formatMoney(amount)
    local formatted = tostring(amount or 0)
    local k
    while true do  
        formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", '%1.%2')
        if k == 0 then break end
    end
    return formatted
end

-- =========================
-- UI стили
-- =========================
-- Перевод HEX-цветов в ImVec4
local function hexToImVec4(hex, alpha)
    local r = tonumber(hex:sub(1, 2), 16) / 255.0
    local g = tonumber(hex:sub(3, 4), 16) / 255.0
    local b = tonumber(hex:sub(5, 6), 16) / 255.0
    return imgui.ImVec4(r, g, b, alpha or 1.0)
end

-- Цветовая палитра из Figma
local bgWindow     = hexToImVec4("111111", 1.00) -- Цвет фона окна
local titleBg      = hexToImVec4("141414", 1.00) -- Цвет шапки окна
local cardBg       = hexToImVec4("161515", 1.00) -- Цвет фона плашек
local borderClr    = hexToImVec4("1C1C1C", 1.00) -- Цвет обводки плашек
local separatorClr = hexToImVec4("222222", 1.00) -- Цвет разделителей
local btnOrange    = hexToImVec4("E99D0F", 1.00) -- Цвет кнопок

imgui.OnInitialize(function()
    local style = imgui.GetStyle()

    style.WindowRounding    = 12.0
    style.FrameRounding     = 10.0
    style.ChildRounding     = 10.0
    style.GrabRounding      = 10.0
    style.PopupRounding     = 10.0
    style.ScrollbarRounding = 8.0
    style.WindowBorderSize  = 0.0
    style.ChildBorderSize   = 1.0
    style.WindowPadding     = imgui.ImVec2(16, 16)
    style.ItemSpacing       = imgui.ImVec2(10, 8)

    -- Применяем цвета к стилям окон
    style.Colors[imgui.Col.WindowBg]          = bgWindow
    style.Colors[imgui.Col.ChildBg]           = cardBg
    style.Colors[imgui.Col.Border]            = borderClr
    style.Colors[imgui.Col.Separator]         = separatorClr

    -- Цвет шапки
    style.Colors[imgui.Col.TitleBg]           = titleBg
    style.Colors[imgui.Col.TitleBgActive]     = titleBg
    style.Colors[imgui.Col.TitleBgCollapsed]  = titleBg

    -- Текстуры / Логотип
    Icons.logo = imgui.CreateTextureFromFile("moonloader\\config\\pixel_taxihelper\\img\\pth_logo.png")
	Icons.notfound = imgui.CreateTextureFromFile("moonloader\\config\\pixel_taxihelper\\img\\notfound.png")
	Icons.reportTaxi = imgui.CreateTextureFromFile("moonloader\\config\\pixel_taxihelper\\img\\report_taxi-earnings.png")
end)

-- Цветовые для UI
local textColor = imgui.ImVec4(1, 1, 1, 1)
local gray1 = imgui.ImVec4(0.75, 0.75, 0.75, 1.0)
local green1 = imgui.ImVec4(0.35, 1.0, 0.35, 1.0)
local red1 = imgui.ImVec4(1.0, 0.35, 0.35, 1.0)
local yellow1 = imgui.ImVec4(1.0, 0.85, 0.25, 1.0)

-- Карточки скругленные (например: Для окна настроек)
local cardHeights = {}

local function DrawCard(id, fillContent)
    local style = imgui.GetStyle()
    local padding = style.WindowPadding
    
    local h = cardHeights[id] or 0
    
    imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.12, 0.12, 0.14, 0.5))
    imgui.PushStyleColor(imgui.Col.Border, imgui.ImVec4(1.00, 0.75, 0.20, 0.80))
    
    imgui.PushStyleVarFloat(imgui.StyleVar.ChildRounding, 8.0)
    imgui.PushStyleVarFloat(imgui.StyleVar.ChildBorderSize, 1.0)
    imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, padding)

    local flags = imgui.WindowFlags.NoScrollbar + imgui.WindowFlags.NoScrollWithMouse
    
    if imgui.BeginChild(id, imgui.ImVec2(0, h), true, flags) then
        fillContent()
        
        local actualHeight = imgui.GetCursorPosY() + padding.y
        
        if not cardHeights[id] or math.abs(cardHeights[id] - actualHeight) > 1.0 then
            cardHeights[id] = actualHeight
        end
    end
    imgui.EndChild()

    imgui.PopStyleVar(3)
    imgui.PopStyleColor(2)
end

-- Кнопка (Кастомный стиль)
local function ButtonWithStyle(label, width, height, colorNormal, colorHovered, colorActive)
    imgui.PushStyleColor(imgui.Col.Button, colorNormal)
    imgui.PushStyleColor(imgui.Col.ButtonHovered, colorHovered)
    imgui.PushStyleColor(imgui.Col.ButtonActive, colorActive) 

    local clicked = imgui.Button(label, imgui.ImVec2(width, height))
    imgui.PopStyleColor(3)
	
    return clicked
end

-- Кнопка с изменением клавиши (Кастомный стиль)
local function drawKeyInput(target, tooltip)
    tooltip = tooltip or "Нажмите для смены клавиши"
    local BTN_WIDTH  = 100
    local BTN_HEIGHT = 26
    
    local currentKey = 0
    local currentMod = 0
    local imguiID = ""
    local displayName = ""

    -- Если передали таблицу бинда (кастомный биндер)
    if type(target) == "table" then
        currentKey = target.key or 0
        currentMod = target.modifier or 0
        imguiID = tostring(target.id)
        displayName = "бинда: " .. (target.name or "Без названия")
    elseif type(target) == "string" then
        currentKey = settings.hotkeys[target] or 0
        currentMod = 0
        imguiID = target
		displayName = getHotkeyTitle(target)
    end

    local keyName = getCombinationName(currentKey, currentMod)
	
    -- Стили кнопок
	imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(215/255, 140/255, 15/255, 0.90))
	imgui.PushStyleColor(imgui.Col.ButtonHovered, imgui.ImVec4(245/255, 175/255, 30/255, 1.0))
	imgui.PushStyleColor(imgui.Col.ButtonActive, imgui.ImVec4(175/255, 110/255, 10/255, 1.0))

    if imgui.Button(u8(keyName .. "##" .. imguiID), imgui.ImVec2(BTN_WIDTH, BTN_HEIGHT)) then
        waitingKeyInputType = target
        ovlPushM.show("Назначить клавишу для: " .. displayName, 60)
    end

    imgui.PopStyleColor(3)
    if imgui.IsItemHovered() then imgui.SetTooltip(u8(tooltip)) end
end

-- Переключатель / Тоггл / Чекбокс
local toggleAnimationProgress = {}
function ToggleSwitch(id, state, disabled)
    disabled = disabled or false

    local drawList = imgui.GetWindowDrawList()
    local pos = imgui.GetCursorScreenPos()

    local height = 20
    local width = height * 1.8
    local radius = height * 0.5
    local thickness = 1.5

    -- Инициализация и расчет анимации
    if toggleAnimationProgress[id] == nil then
        toggleAnimationProgress[id] = state[0] and 1 or 0
    end

    local target = state[0] and 1 or 0
    toggleAnimationProgress[id] = toggleAnimationProgress[id] + (target - toggleAnimationProgress[id]) * 0.2

    -- Определение неоновых цветов в зависимости от состояния
    local mainColor
    if disabled then
        mainColor = imgui.ColorConvertFloat4ToU32(imgui.ImVec4(0.4, 0.4, 0.4, 0.4))
	elseif state[0] then
        mainColor = imgui.ColorConvertFloat4ToU32(imgui.ImVec4(0.95, 0.70, 0.10, 1.0))
    else
        mainColor = imgui.ColorConvertFloat4ToU32(imgui.ImVec4(1.0, 0.2, 0.4, 0.8))
    end

    drawList:AddRect(pos, imgui.ImVec2(pos.x + width, pos.y + height), mainColor, radius, 15, thickness)

    local knobRadius = radius - 3.5
    local knobX = pos.x + radius + toggleAnimationProgress[id] * (width - 2 * radius)
    local knobCenter = imgui.ImVec2(knobX, pos.y + radius)

    drawList:AddCircleFilled(knobCenter, knobRadius, mainColor)

    imgui.InvisibleButton("##" .. id, imgui.ImVec2(width, height))

    if not disabled and imgui.IsItemClicked() then
        state[0] = not state[0]
        return true
    end

    return false
end

-- Круглый чекбокс (Универсальный кастомный виджет)
local circleCheckboxAnim = {}
function CircleCheckbox(id, label, state, disabled, indeterminate)
    disabled = disabled or false
    indeterminate = indeterminate or false

    local isCdata = (type(state) == "cdata")
    local checked = isCdata and state[0] or (state == true)

    local drawList = imgui.GetWindowDrawList()
    local pos = imgui.GetCursorScreenPos()

    local size = 18
    local radius = size * 0.5
    local thickness = 1.6

    local hasLabel = (label ~= nil and label ~= "")
    local labelSize = hasLabel and imgui.CalcTextSize(label) or imgui.ImVec2(0, 0)
    local spacing = hasLabel and 8 or 0
    local totalWidth = size + spacing + labelSize.x
    local totalHeight = math.max(size, labelSize.y)

    imgui.InvisibleButton("##circle_cb_" .. tostring(id), imgui.ImVec2(totalWidth, totalHeight))
    local hovered = not disabled and imgui.IsItemHovered()
    local clicked = not disabled and imgui.IsItemClicked()

    if clicked then
        checked = not checked
        if isCdata then
            state[0] = checked
        end
    end

    local animKey = tostring(id)
    if circleCheckboxAnim[animKey] == nil then
        circleCheckboxAnim[animKey] = checked and 1.0 or 0.0
    end
    local target = checked and 1.0 or 0.0
    circleCheckboxAnim[animKey] = circleCheckboxAnim[animKey] + (target - circleCheckboxAnim[animKey]) * 0.25
    local anim = circleCheckboxAnim[animKey]

    local center = imgui.ImVec2(pos.x + radius, pos.y + totalHeight * 0.5)

    local colYellow     = imgui.ImVec4(0.95, 0.70, 0.10, 1.0)
    local colGrayIdle   = imgui.ImVec4(0.55, 0.55, 0.58, 0.85)
    local colGrayHover  = imgui.ImVec4(0.80, 0.80, 0.85, 1.0)
    local colDisabled   = imgui.ImVec4(0.40, 0.40, 0.40, 0.40)
    local colCheckMark  = imgui.ImVec4(0.08, 0.08, 0.09, 1.0)

    local ringCol
    if disabled then
        ringCol = colDisabled
    elseif checked or anim > 0.05 then
        ringCol = colYellow
    elseif hovered then
        ringCol = colGrayHover
    else
        ringCol = colGrayIdle
    end
    drawList:AddCircle(center, radius - thickness * 0.5, imgui.ColorConvertFloat4ToU32(ringCol), 24, thickness)

    if anim > 0.02 then
        local fillCol = disabled and colDisabled or imgui.ImVec4(colYellow.x, colYellow.y, colYellow.z, anim)
        drawList:AddCircleFilled(center, (radius - 1.0) * anim, imgui.ColorConvertFloat4ToU32(fillCol), 24)

        if anim > 0.45 then
            local checkAlpha = (anim - 0.45) / 0.55
            local checkCol = imgui.ColorConvertFloat4ToU32(imgui.ImVec4(colCheckMark.x, colCheckMark.y, colCheckMark.z, checkAlpha))
            local r = radius * 0.48
            local p1 = imgui.ImVec2(center.x - r * 0.85, center.y + r * 0.05)
            local p2 = imgui.ImVec2(center.x - r * 0.15, center.y + r * 0.75)
            local p3 = imgui.ImVec2(center.x + r * 0.90, center.y - r * 0.65)
            drawList:AddLine(p1, p2, checkCol, 1.8)
            drawList:AddLine(p2, p3, checkCol, 1.8)
        end
    elseif indeterminate and not disabled then
        drawList:AddCircleFilled(center, radius * 0.35, imgui.ColorConvertFloat4ToU32(colYellow), 16)
    end

    if hasLabel then
        local textCol = disabled and colDisabled or (imgui.GetStyle().Colors[imgui.Col.Text])
        local textPos = imgui.ImVec2(pos.x + size + spacing, pos.y + (totalHeight - labelSize.y) * 0.5)
        drawList:AddText(textPos, imgui.ColorConvertFloat4ToU32(textCol), label)
    end

    return clicked, checked
end

-- Выпадающий список (DropDown Combo)
local dropdownState = {}
function StyledDropdown(id, label, items, currentIndex, width)
    if not items or #items == 0 then return false end
    
    width = width or 140
    dropdownState[id] = dropdownState[id] or false
    local opened = dropdownState[id]

    local changed = false
    local buttonHeight = 26
    local io = imgui.GetIO()
    local mouseX, mouseY = io.MousePos.x, io.MousePos.y

    if label ~= "" then
        imgui.TextColored(textColor, label)
        imgui.SameLine()
    end

    local min = imgui.GetCursorScreenPos()
    local max = imgui.ImVec2(min.x + width, min.y + buttonHeight)
    imgui.Dummy(imgui.ImVec2(width, buttonHeight))
    
    local hovered = mouseX >= min.x and mouseX <= max.x and mouseY >= min.y and mouseY <= max.y
    local draw = imgui.GetWindowDrawList()

    local bgColor = hovered and imgui.ImVec4(50/255, 42/255, 20/255, 1.0) or imgui.ImVec4(32/255, 30/255, 26/255, 1.0)
    local borderColor = imgui.ImVec4(255/255, 193/255, 7/255, hovered and 0.80 or 0.40)

    draw:AddRectFilled(min, max, imgui.ColorConvertFloat4ToU32(bgColor), 6)
    draw:AddRect(min, max, imgui.ColorConvertFloat4ToU32(borderColor), 6)
    
    -- Текст текущего значения
    local currentText = tostring(items[currentIndex[0] + 1] or u8"Выберите...") 
    local textPos = imgui.ImVec2(min.x + 8, min.y + (buttonHeight - imgui.GetTextLineHeight()) / 2)
    draw:AddText(textPos, imgui.ColorConvertFloat4ToU32(imgui.GetStyle().Colors[imgui.Col.Text]), currentText)

    -- Стрелка (жёлтого цвета)
    local arrowSize = 5
    local arrowCenterX = max.x - 14
    local arrowCenterY = min.y + buttonHeight / 2
    local arrowColor = imgui.ColorConvertFloat4ToU32(imgui.ImVec4(255/255, 193/255, 7/255, 0.90))

    if opened then
        draw:AddTriangleFilled(
            imgui.ImVec2(arrowCenterX - arrowSize, arrowCenterY + arrowSize/2),
            imgui.ImVec2(arrowCenterX + arrowSize, arrowCenterY + arrowSize/2),
            imgui.ImVec2(arrowCenterX, arrowCenterY - arrowSize/2),
            arrowColor
        )
    else
        draw:AddTriangleFilled(
            imgui.ImVec2(arrowCenterX - arrowSize, arrowCenterY - arrowSize/2),
            imgui.ImVec2(arrowCenterX + arrowSize, arrowCenterY - arrowSize/2),
            imgui.ImVec2(arrowCenterX, arrowCenterY + arrowSize/2),
            arrowColor
        )
    end

    if hovered and imgui.IsMouseClicked(0) then
        dropdownState[id] = not opened
    end

    -- Выпадающий список
    if opened then
        local foreDraw = imgui.GetForegroundDrawList()
        local listMin = imgui.ImVec2(min.x, max.y + 2)
        local listMax = imgui.ImVec2(min.x + width, max.y + 2 + #items * 24)
        
        foreDraw:AddRectFilled(listMin, listMax, imgui.ColorConvertFloat4ToU32(imgui.ImVec4(24/255, 22/255, 20/255, 0.98)), 6)
        foreDraw:AddRect(listMin, listMax, imgui.ColorConvertFloat4ToU32(imgui.ImVec4(255/255, 193/255, 7/255, 0.60)), 6)

        for i, value in ipairs(items) do
            local itemMin = imgui.ImVec2(listMin.x + 2, listMin.y + (i-1)*24 + 2)
            local itemMax = imgui.ImVec2(listMax.x - 2, listMin.y + i*24)
            local itemHovered = mouseX >= itemMin.x and mouseX <= itemMax.x and mouseY >= itemMin.y and mouseY <= itemMax.y
            
            local valText = tostring(value or "")

            if itemHovered then
                foreDraw:AddRectFilled(itemMin, itemMax, imgui.ColorConvertFloat4ToU32(imgui.ImVec4(180/255, 120/255, 10/255, 0.85)), 5)
                if imgui.IsMouseClicked(0) then
                    currentIndex[0] = i - 1
                    dropdownState[id] = false
                    changed = true
                end
            end
            foreDraw:AddText(imgui.ImVec2(itemMin.x + 6, itemMin.y + 4), imgui.ColorConvertFloat4ToU32(imgui.ImVec4(1, 1, 1, 1)), valText)
        end

        if imgui.IsMouseClicked(0) and not hovered and not (mouseX >= listMin.x and mouseX <= listMax.x and mouseY >= listMin.y and mouseY <= listMax.y) then
            dropdownState[id] = false
        end
    end

    return changed
end

-- Поле ввода (Input Field)
function InputCustom(width, drawFunc, isError)
	local col_normal  = imgui.ImVec4(62/255, 46/255, 12/255, 0.95)
    local col_hovered = imgui.ImVec4(88/255, 65/255, 16/255, 1.00)
    local col_active  = imgui.ImVec4(108/255, 79/255, 18/255, 1.00)
    local col_border  = imgui.ImVec4(215/255, 155/255, 25/255, 0.80)

    local err_bg     = imgui.ImVec4(70/255, 20/255, 20/255, 0.95)
    local err_hover  = imgui.ImVec4(100/255, 30/255, 30/255, 1.00)
    local err_active = imgui.ImVec4(115/255, 35/255, 35/255, 1.00)
    local err_border = imgui.ImVec4(190/255, 65/255, 65/255, 0.85)

    imgui.PushStyleVarFloat(imgui.StyleVar.FrameBorderSize, 1.0)
    imgui.PushStyleVarFloat(imgui.StyleVar.FrameRounding, 6.0)

    if isError then
        imgui.PushStyleColor(imgui.Col.FrameBg, err_bg)
        imgui.PushStyleColor(imgui.Col.FrameBgHovered, err_hover)
        imgui.PushStyleColor(imgui.Col.FrameBgActive, err_active)
        imgui.PushStyleColor(imgui.Col.Border, err_border)
    else
        imgui.PushStyleColor(imgui.Col.FrameBg, col_normal)
        imgui.PushStyleColor(imgui.Col.FrameBgHovered, col_hovered)
        imgui.PushStyleColor(imgui.Col.FrameBgActive, col_active)
        imgui.PushStyleColor(imgui.Col.Border, col_border)
    end

    if width then
        imgui.SetNextItemWidth(width)
    end

    drawFunc()

    imgui.PopStyleColor(4)
    imgui.PopStyleVar(2)
end

-- =========================
-- Функции работы с файлами
-- =========================
-- Создание папок
local function getFolderPTH()
    local folder = "moonloader/config/pixel_taxihelper"
    if not lfs.attributes(folder) then
        lfs.mkdir(folder)
    end
    return folder
end

local function getStatsPath()
    return getFolderPTH().."/"..nickname.."_stats.json"
end

local function getSessionPath()
    return getFolderPTH().."/"..nickname.."_session.json"
end

local function getSettingsPath()
    return getFolderPTH().."/"..nickname.."_settings.json"
end

local function getCratePricesPath()
    return getFolderPTH() .. "/" .. nickname .. "_crate_prices.json"
end

-- =========================
-- Загрузка и сохранение
-- =========================

-- Сохранение статистики
local function saveStats()
    local path = getStatsPath()
    local file = io.open(path, "w+")
    if file then
        file:write(encodeJson(playerStats))
        file:close()
    end
end

-- Загрузка статистики
local function loadStats()
    local path = getStatsPath()
    if doesFileExist(path) then
        local file = io.open(path, "r")
        if file then
            local content = file:read("*a")
            file:close()
            if content and #content > 0 then
                local decoded = decodeJson(content)
                if decoded then
                    playerStats.level = decoded.level or "0"
                    playerStats.exp = decoded.exp or "0/0"
                    playerStats.crates = decoded.crates or "0 шт."
                end
            end
        end
    end
end

-- Сохранение сессии
function saveSession()
    local path = getSessionPath()
    local file = io.open(path, "w+")
    if file then
        file:write(encodeJson(sessionData))
        file:close()
    end
end

-- Загрузка сессии
function loadSession()
    local path = getSessionPath()
    if doesFileExist(path) then
        local file = io.open(path, "r")
        if file then
            local content = file:read("*a")
            file:close()
            if content and #content > 0 then
                local decoded = decodeJson(content)
                if decoded then
                    sessionData = decoded
                    sessionData.history = sessionData.history or {}
                end
            end
        end
    end

    local currentDate = os.date("%d.%m.%Y")
    if sessionData.todayDate ~= currentDate then
        sessionData.todayDate = currentDate
        sessionData.todayTotalTime = 0
		sessionData.todayOrders = 0
        saveSession()
    else
        sessionData.todayOrders = sessionData.todayOrders or 0
    end
	
	currentOrders.today = sessionData.todayOrders or 0
	
    if sessionData.currentSession then
        currentSessionId = sessionData.currentSession.id
        sessionStartTime = sessionData.currentSession.startTime
        sessionActive = true
		
		sessionData.currentSession.completedOrders = sessionData.currentSession.completedOrders or 0

        currentFinance.earned = sessionData.currentSession.earned or 0
        currentFinance.crates = sessionData.currentSession.crates or 0
        currentFinance.cratesEarned = sessionData.currentSession.cratesEarned or 0
		currentOrders.session = sessionData.currentSession.completedOrders
    else
        currentOrders.session = 0
    end
end

-- Сохранение настроек
local function saveSettings()
    local path = getSettingsPath()
    local file = io.open(path, "w")

    if file then
        file:write(json.encode(settings, { indent = true }))
        file:close()
    end
end

-- Загрузка настроек
local function loadSettings()
    local path = getSettingsPath()
    local file = io.open(path, "r")

    if file then
        local content = file:read("*a")
        file:close()

        local data = json.decode(content)
        if data then
            settings = data
        end
    else
        saveSettings()
    end
	
	settings.hotkeys = settings.hotkeys or {}
	settings.hotkeys.mainMenu = settings.hotkeys.mainMenu or 0x71 -- F2
	settings.hotkeys.domkrat = settings.hotkeys.domkrat or 0x22 -- PageDown
	
	settings.push = settings.push or {}
    if settings.push.enabled == nil then settings.push.enabled = true end
    if settings.push.sound == nil then settings.push.sound = true end
    if settings.push.pos == nil then settings.push.pos = { x = 20, y = 20 } end
	
    -- синхронизируем UI и настройки
	local n = settings.push
	ui.push.enabled[0]           = (n.enabled ~= false)
	ui.push.sound[0]             = (n.sound ~= false)
	
	local t = settings.taxi
    ui.taxi.enabled[0]        = (t.enabled ~= false)
    ui.taxi.background[0]     = (t.background ~= false)
    t.pos                        = t.pos or { x = 31, y = 594 }
    t.fontSize                   = t.fontSize or 10
	
	-- Шрифт
    for i, v in ipairs(ovlTaxi.fontSizeValues) do
        if v == t.fontSize then
            ovlTaxi.fontSizeIndex[0] = i - 1
            break
        end
    end
    ovlTaxi.font = renderCreateFont('Arial', t.fontSize, 5)
end

-- Сброс настроек
local function resetSettings()
    local defaultSettings = {
		hotkeys = {
			mainMenu       = 0x71,
			domkrat	       = 0x22,
		},
        push = {
            enabled        = true,
            sound          = true,
            pos            = { x = 20, y = 20 },
        },
        taxi = {
            enabled        = true,
            background     = false,
            pos            = { x = 31, y = 594 },
        }
    }

    -- Перезаписываем значения в существующей таблице settings
    for category, fields in pairs(defaultSettings) do
        if type(fields) == "table" then
            settings[category] = settings[category] or {}
            for key, val in pairs(fields) do
                settings[category][key] = val
            end
        else
            settings[category] = fields
        end
    end
	
	saveSettings() -- Сохраняем сброс настроек
    loadSettings() -- Синхронизируем ImGui-переменные
	
    -- Cбросы и пересоздание
    if ovlPushM then
        ovlPushM.editPos = false
        ovlPushM.isDragging = false
    end
	
    if ovlTaxi then
        ovlTaxi.fontSizeIndex[0] = 2
        ovlTaxi.font = renderCreateFont('Arial', settings.taxi.fontSize, 5)
        ovlTaxi.editPos = false
        ovlTaxi.isDragging = false
    end
	
	showCursor(false)
    sampAddChatMessage("{FFFF00}[Pixel Taxi Helper]: {FFFFFF}Настройки сброшены к дефолтным значениям.", -1)
	ovlPushM.show("success", "Настройки были сброшены!", 2)
end

-- Сохранение стоимости кейсов, ларцов
local function saveCratePrices()
    local path = getCratePricesPath()
    local toSave = {}
    for id, info in pairs(crateData) do
        toSave[id] = tonumber(info.price) or defaultCratePrices[id] or 0
    end

    local file = io.open(path, "w+")
    if file then
        file:write(encodeJson(toSave))
        file:close()
    end
end

-- Загрузка стоимости кейсов, ларцов
local function loadCratePrices()
    -- Сначала выставляем стандартные значения
    for id, defPrice in pairs(defaultCratePrices) do
        if crateData[id] then
            crateData[id].price = defPrice
        end
    end

    local path = getCratePricesPath()
    if doesFileExist(path) then
        local file = io.open(path, "r")
        if file then
            local content = file:read("*a")
            file:close()
            if content and #content > 0 then
                local decoded = decodeJson(content)
                if type(decoded) == "table" then
                    for id, savedPrice in pairs(decoded) do
                        if crateData[id] and tonumber(savedPrice) then
                            crateData[id].price = math.max(0, math.floor(tonumber(savedPrice)))
                        end
                    end
                    return
                end
            end
        end
    end

    -- Если файла нет или он пустой — создаём с дефолтными ценами
    saveCratePrices()
end

-- =========================
-- Вспомогательные функции
-- =========================

-- Проигрывания звука, аудио
local function playNotificationSound(soundPath)
    if soundPath and soundPath ~= "" and doesFileExist(soundPath) then
        winmm.PlaySoundA(soundPath, nil, bit.bor(SND_ASYNC, SND_FILENAME))
    end
end

-- Анимированной рамки для режимов редактирования (оверлеев)
function drawAnimatedBorder(x, y, w, h, thickness)
    thickness = thickness or 2
    local speed = os.clock() * 4
    local alpha = math.floor((math.sin(speed) + 1) * 0.5 * 155 + 100)
    
    -- Неоновый красный цвет с пульсирующей альфой
    local animatedColor = (alpha * 0x1000000) + 0x00FF4444 

    renderDrawBox(x, y, w, thickness, animatedColor)
    renderDrawBox(x, y + h - thickness, w, thickness, animatedColor)
    renderDrawBox(x, y + thickness, thickness, h - (thickness * 2), animatedColor)
    renderDrawBox(x + w - thickness, y + thickness, thickness, h - (thickness * 2), animatedColor)
end

-- Генерация читаемого ID (принимает номер сессии)
local function generateSessionId(index)
    local num = index or (#sessionData.history + 1)
    return string.format("TAXI_#%d", num)
end

-- Вычисление суммарного времени за сегодня с учётом текущей сессии
local function getTodayTotalTime()
    local total = sessionData.todayTotalTime or 0
    if sessionActive and sessionStartTime > 0 then
        total = total + (os.time() - sessionStartTime)
    end
    return total
end

-- Парсинг строки для извлечения ларцов из чата
local function parseCrateMessage(text)
    local itemId = text:match(":(item%d+):") or text:match("(item%d+)")
    local countStr = text:match("%((%d+)%s*.-шт.-%)")
    local count = tonumber(countStr) or 1

    if itemId and crateData[itemId] then
        return crateData[itemId].name, crateData[itemId].price, count, itemId
    end
	
    return nil, 0, count, itemId or "неизвестный ID"
end

-- Экспорт сводки дня на шаблон report_taxi-earnings.png через PowerShell (System.Drawing)
local function exportSessionsToImage(data)
    local gameDir = getWorkingDirectory() -- путь к папке moonloader
    local templatePath = gameDir .. "\\config\\pixel_taxihelper\\img\\report_taxi-earnings.png"
    local exportDir    = gameDir .. "\\config\\pixel_taxihelper\\exports"
    local psScriptPath = gameDir .. "\\config\\pixel_taxihelper\\exports\\_render_report.ps1"

    if not doesDirectoryExist(exportDir) then
        createDirectory(exportDir)
    end

    if not doesFileExist(templatePath) then
        sampAddChatMessage("{FFFF00}[Pixel Taxi Helper]: {FF5555}Не найден шаблон: config\\pixel_taxihelper\\img\\report_taxi-earnings.png", -1)
        return
    end

    local safeDate = (data.dateStr or "report"):gsub("[^%d%.%-]", "_")
    local fileName = string.format("taxi_report_%s_%s.png", safeDate, os.date("%H%M%S"))
    local outputPath = exportDir .. "\\" .. fileName

    local function escPS(str)
        return tostring(str or ""):gsub("'", "''")
    end

    local psCode = table.concat({
        "Add-Type -AssemblyName System.Drawing",
        "Add-Type -AssemblyName System.Windows.Forms",
        string.format("$tplPath = '%s'", escPS(templatePath)),
        string.format("$outPath = '%s'", escPS(outputPath)),
        "$img = [System.Drawing.Image]::FromFile($tplPath)",
        "$bmp = New-Object System.Drawing.Bitmap($img.Width, $img.Height)",
        "$g = [System.Drawing.Graphics]::FromImage($bmp)",
        "$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias",
        "$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit",
        "$g.DrawImage($img, 0, 0, $img.Width, $img.Height)",
        "",
        "$sx = $img.Width / 1536.0",
        "$sy = $img.Height / 1024.0",
        "",
        "$sf = New-Object System.Drawing.StringFormat",
        "$sf.Alignment = [System.Drawing.StringAlignment]::Center",
        "$sf.LineAlignment = [System.Drawing.StringAlignment]::Center",
        "",
        "$fontMed   = New-Object System.Drawing.Font('Segoe UI', [float](28 * $sy), [System.Drawing.FontStyle]::Bold)",
        "$fontSmall = New-Object System.Drawing.Font('Segoe UI', [float](23 * $sy), [System.Drawing.FontStyle]::Bold)",
        "$fontBig   = New-Object System.Drawing.Font('Segoe UI', [float](40 * $sy), [System.Drawing.FontStyle]::Bold)",
        "",
        "$brushGreen = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 72, 235, 110))",
        "$brushAmber = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 255, 198, 40))",
        "$brushWhite = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 245, 245, 245))",
        "",
        -- 1. Заработано с рейсов (чуть выше)
        string.format("$g.DrawString('%s', $fontMed, $brushGreen, [float](855 * $sx), [float](462 * $sy), $sf)", escPS(data.racesText)),
        -- 2. Заработано ларцами (чуть выше)
        string.format("$g.DrawString('%s', $fontSmall, $brushAmber, [float](1295 * $sx), [float](462 * $sy), $sf)", escPS(data.cratesText)),
        -- 3. Потраченное время (чуть ниже и крупнее)
        string.format("$g.DrawString('%s', $fontMed, $brushWhite, [float](855 * $sx), [float](672 * $sy), $sf)", escPS(data.durationText)),
        -- 4. Дата и время старта первой сессии (чуть крупнее)
        string.format("$g.DrawString('%s', $fontSmall, $brushWhite, [float](1298 * $sx), [float](672 * $sy), $sf)", escPS(data.dateTimeText)),
        -- 5. Общий заработок составил (крупнее и левее)
        string.format("$g.DrawString('%s', $fontBig, $brushGreen, [float](1110 * $sx), [float](882 * $sy), $sf)", escPS(data.totalText)),
        "",
        "$bmp.Save($outPath, [System.Drawing.Imaging.ImageFormat]::Png)",
        "[System.Windows.Forms.Clipboard]::SetImage($bmp)",
        "$g.Dispose(); $bmp.Dispose(); $img.Dispose()"
    }, "\r\n")

    local f = io.open(psScriptPath, "wb")
    if f then
        f:write("\239\187\191" .. u8(psCode))
        f:close()
    else
        sampAddChatMessage("{FFFF00}[Pixel Taxi Helper]: {FF5555}Ошибка создания временного скрипта рендера.", -1)
        return
    end

    local params = string.format('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%s"', psScriptPath)
    shell32.ShellExecuteA(nil, "open", "powershell.exe", params, nil, 0)

    sampAddChatMessage(string.format("{FFFF00}[Pixel Taxi Helper]: {35FF35}Отчёт сохранён в exports\\%s и скопирован в буфер!", fileName), -1)
end

-- Расчёта размеров текста (Оверлея уведомлений)
function ovlPushM.calcSize(text, lineHeight)
    local maxWidth, lines = 0, 0
    for line in text:gmatch("[^\n]+") do
        local w = renderGetFontDrawTextLength(ovlPushM.font, line)
        if w > maxWidth then maxWidth = w end
        lines = lines + 1
    end
    return maxWidth, lines * lineHeight
end

-- Функция отрисовки цвета строки с тегами (Оверлея уведомлений)
function ovlPushM.drawRichLine(x, y, line, alpha)
    local ax = x
    local a = bit.lshift(math.floor(alpha * 255), 24)
    local color = ovlPushM.colors.default

    for chunk, tag in line:gmatch("([^%[]*)(%b[])") do
        if chunk ~= "" then
            renderFontDrawText(ovlPushM.font, chunk, ax, y, color + a)
            ax = ax + renderGetFontDrawTextLength(ovlPushM.font, chunk)
        end

        if tag == "[y]" then
            color = ovlPushM.colors.yellow
        elseif tag == "[/]" then
            color = ovlPushM.colors.default
        end
    end

    local tail = line:gsub(".*%]", "")
    if tail ~= "" then
        renderFontDrawText(ovlPushM.font, tail, ax, y, color + a)
    end
end

-- Управление отображением (Оверлея уведомлений)
function ovlPushM.show(typeOrText, textOrDuration, duration)
    local nType, nText, nDuration

    -- Автоопределение формата вызова для гибридной совместимости
    if ovlPushM.types[typeOrText] then
        nType = typeOrText
        nText = tostring(textOrDuration or "")
        nDuration = duration or 2.5
    else
        nType = "info"
        nText = tostring(typeOrText or "")
        nDuration = textOrDuration or 2.5
    end

    table.insert(ovlPushM.queue, {
        type = nType,
        text = nText,
        duration = nDuration
    })
end

-- Принудительная очистка оверлея и очереди
function ovlPushM.hide()
    ovlPushM.active = false
    ovlPushM.queue = {}
end

-- =======================================
-- Функции извлечения диалогов, сообщений.
-- =======================================

-- Из диалогового окна
function sampev.onShowDialog(dialogId, style, title, button1, button2, text)
    if not title or not text then return end

    -- Очищаем текст от цветов и спецсимволов/неразрывных пробелов (\160)
    local cleanText = text:gsub("{%x%x%x%x%x%x}", ""):gsub("\160", " ")
    local cleanTitle = title:gsub("{%x%x%x%x%x%x}", ""):gsub("\160", " ")
    local lowerTitle = cleanTitle:lower()

    -----------------------------------------------------
    -- [A] Автоматический проход по цепочке диалогов /mm
    -----------------------------------------------------
    if silentStatsStep > 0 then
        -- Шаг 1: [Игровое меню] -> кликаем [2] Навыки персонажа (listitem = 1)
        if silentStatsStep == 1 and (lowerTitle:find("игровое меню") or lowerTitle:find("mm")) then
            silentStatsStep = 2
            lua_thread.create(function()
                wait(120)
                sampSendDialogResponse(dialogId, 1, 1, "")
            end)
            return false
        end

        -- Шаг 2: [Навыки] -> кликаем [4] Навык работ (listitem = 3)
        if silentStatsStep == 2 and lowerTitle:find("навыки") then
            silentStatsStep = 3
            lua_thread.create(function()
                wait(120)
                sampSendDialogResponse(dialogId, 1, 3, "")
            end)
            return false
        end

        -- Шаг 3: [Навыки работ] -> кликаем [3] Навык таксиста (listitem = 2)
        if silentStatsStep == 3 and lowerTitle:find("навыки работ") then
            silentStatsStep = 4
            lua_thread.create(function()
                wait(120)
                sampSendDialogResponse(dialogId, 1, 2, "")
            end)
            return false
        end
    end

    if lowerTitle:find("навык таксиста") or cleanText:find("Ваш текущий уровень работы на Такси") then
        local lvl = cleanText:match("Ваш текущий уровень работы на Такси:%s*(%d+)")
        local exp = cleanText:match("Опыта до следующего уровня:%s*(%d+/%d+)")
        local crates = cleanText:match("Ларцов за успешный заказ[^:]*:%s*(%d+)%s*шт")

        local updated = false

        if lvl then playerStats.level = lvl; updated = true end
        if exp then playerStats.exp = exp; updated = true end
        if crates then playerStats.crates = crates .. " шт."; updated = true end

        if updated then
            saveStats()
            sampAddChatMessage("{FFFF00}[Pixel Taxi Helper]:{00FF00} Статистика успешно обновлена!")
        end

        if silentStatsStep == 4 then
            silentStatsStep = 0
            sampSendDialogResponse(dialogId, 0, -1, "")
            return false
        end
    end
end

-- Тихий вызов обновления статистики
function requestSilentStats()
    silentStatsStep = 1
    sampSendChat("/mm")
    
    lua_thread.create(function()
        wait(4000)
        if silentStatsStep > 0 then
            silentStatsStep = 0
        end
    end)
end

-- Из чата
function sampev.onServerMessage(color, text)
    local cleanText = text:gsub("{.-}", "")
	
	----------------------------------------
    -- [0] Авто-управление сессией (Старт / Стоп)
    ----------------------------------------
    if cleanText:find("Вы начали работу таксистом", 1, true) then
        if not sessionActive then
            startSession()
        end
        return
    end

    if cleanText:find("Вы закончили работу таксистом", 1, true) then
        if sessionActive then
            endSession()
        end
        return
    end
	
	----------------------------------------
    -- [DOMKRAT] Ответ сервера на использование домкрата
    ----------------------------------------
    if waitingDomkratResult then
        if cleanText:find("Домкрат успешно использован", 1, true) then
            waitingDomkratResult = false
            ovlPushM.show("success", "Домкрат успешно использован!", 1)
            return
        elseif cleanText:find("Вы должны быть на водительском месте", 1, true) then
            waitingDomkratResult = false
            ovlPushM.show("warning", "Нужно быть на водительском месте!", 2)
            return
        end
    end

    -- Дальнейшие проверки выполняем, только если сессия активна
    if not sessionActive or not sessionData or not sessionData.currentSession then return end

	----------------------------------------
    -- [1] Парсинг выпавшего ларца/посылки
    ----------------------------------------
    if cleanText:find("В пункт выдачи пришла посылка", 1, true) then
        
        -- ТОЧЕЧНАЯ ЗАЩИТА: Если сообщение пришло из чата игрока/админа (содержит (( или ):)
        if cleanText:find("%(%(.-В пункт выдачи") or cleanText:find("%):%s*.-В пункт выдачи") then
            return
        end

        local crateName, singlePrice, count, itemId = parseCrateMessage(cleanText)

        -- Если предмет не распознан — пропускаем
        if not crateName then
            lua_thread.create(function()
                wait(200)
                sampAddChatMessage(string.format("{FFFF00}[Pixel Taxi Helper]: {FF6666}Неизвестный ларец/предмет (%s)! Не добавлен в статистику.", tostring(itemId)), -1)
            end)
            return
        end

        local totalPrice = singlePrice * count

        -- Обновляем сессию и финансы
        sessionData.currentSession.crates = (sessionData.currentSession.crates or 0) + count
        sessionData.currentSession.cratesEarned = (sessionData.currentSession.cratesEarned or 0) + totalPrice
        
        currentFinance.crates = sessionData.currentSession.crates
        currentFinance.cratesEarned = sessionData.currentSession.cratesEarned

        saveSession()

        -- Вывод в чат при успешном распознавании
        lua_thread.create(function()
            wait(200)
            sampAddChatMessage(string.format("{FFFF00}[Pixel Taxi Helper]: {FFFFFF}Получен ларец: {FFE55C}%s (%d шт.){FFFFFF} (~$%s)", 
                crateName, count, formatMoney(totalPrice)), -1)
        end)
        return
    end
	
	----------------------------------------
    -- [2] Успешная доставка клиента (Заказы)
    ----------------------------------------
    if cleanText:find("[Информация] Вы доставили клиента по имени", 1, true) then
        -- Защита от случайных сообщений игроков/чатов с похожим текстом
        if cleanText:find("%(%(.-%[Информация%] Вы доставили клиента") or cleanText:find("%):%s*%[Информация%] Вы доставили клиента") then
            return
        end

        local clientName = cleanText:match("%[Информация%] Вы доставили клиента по имени%s+(.+)$")
        if clientName then
            clientName = clientName:gsub("^%s+", ""):gsub("%s+$", "")
        end

        local currentDate = os.date("%d.%m.%Y")
        if sessionData.todayDate ~= currentDate then
            sessionData.todayDate = currentDate
            sessionData.todayTotalTime = 0
            sessionData.todayOrders = 0
        end

        sessionData.currentSession.completedOrders = (sessionData.currentSession.completedOrders or 0) + 1
        sessionData.todayOrders = (sessionData.todayOrders or 0) + 1

        currentOrders.session = sessionData.currentSession.completedOrders
        currentOrders.today = sessionData.todayOrders

        saveSession()

        lua_thread.create(function()
            wait(200)
            if clientName and #clientName > 0 then
                sampAddChatMessage(string.format("{FFFF00}[Pixel Taxi Helper]: {FFFFFF}Клиент {FFE55C}%s{FFFFFF} доставлен! Заказов за сессию: {35FF35}%d",
                    clientName, currentOrders.session), -1)
            else
                sampAddChatMessage(string.format("{FFFF00}[Pixel Taxi Helper]: {FFFFFF}Заказ выполнен! Заказов за сессию: {35FF35}%d",
                    currentOrders.session), -1)
            end
        end)
        return
    end

    ----------------------------------------
    -- [3] Оплата за поездку (Такси)
    ----------------------------------------
    if cleanText:match("%[Такси%] Клиент оплатил:") then
        local rawMoney = cleanText:match("%[Такси%] Клиент оплатил:%s*.-([%d%.,]+)")
        if rawMoney then
            local cleanMoneyStr = rawMoney:gsub("[%.,]", "")
            local paidMoney = tonumber(cleanMoneyStr) or 0

            if paidMoney > 0 then
                sessionData.currentSession.earned = (sessionData.currentSession.earned or 0) + paidMoney
                currentFinance.earned = sessionData.currentSession.earned

                saveSession()

                lua_thread.create(function()
                    wait(200)
                    sampAddChatMessage(string.format("{FFFF00}[Pixel Taxi Helper]: {FFFFFF}Заказ завершён! Получено: {35FF35}$%s{FFFFFF}", formatMoney(paidMoney)), -1)
                end)
            end
        end
        return
    end
	
	----------------------------------------
    -- [3] Повышение уровня таксиста
    ----------------------------------------
    if cleanText:find("Поздравляем! Вы повысили уровень таксиста до", 1, true) then
        local newLvl = cleanText:match("повысили уровень таксиста до%s*(%d+)")
        local newCrates = cleanText:match("ларцов:%s*%+(%d+)")

        local updated = false

        if newLvl then
            playerStats.level = newLvl
            -- Мгновенно визуально сбрасываем опыт
            playerStats.exp = "0/..." 
            updated = true
        end

        if newCrates then
            playerStats.crates = newCrates .. " шт."
            playerStats.cratesCount = tonumber(newCrates) or 1
            updated = true
        end

        if updated then
            if saveStats then saveStats() end

            -- Даем серверу 800мс обнулить базы, затем проходим по диалогу /mm
            lua_thread.create(function()
                wait(800)
                requestSilentStats()
            end)

            lua_thread.create(function()
                wait(200)
                sampAddChatMessage(string.format("{FFFF00}[Pixel Taxi Helper]: {35FF35}Уровень таксиста повышен до %s! Статистика обновлена.", tostring(newLvl or playerStats.level)), -1)
            end)
        end
        return
    end
end


-- =========================
-- Сессии
-- =========================

-- Начало сессии
function startSession()
    if sessionActive then return end

	local currentDate = os.date("%d.%m.%Y")
    if sessionData.todayDate ~= currentDate then
        sessionData.todayDate = currentDate
        sessionData.todayTotalTime = 0
        sessionData.todayOrders = 0
    end
	
    local now = os.time()
    local nextNum = (#sessionData.history) + 1
    currentSessionId = generateSessionId(nextNum)
    sessionStartTime = now
    sessionActive = true

    sessionData.currentSession = {
        id = currentSessionId,
        startDate = currentDate,
        startTimeStr = os.date("%H:%M:%S"),
        startTime = now,
        duration = 0,
        
        earned = 0,
        crates = 0,
        cratesEarned = 0,
        completedOrders = 0
    }

    -- Сброс текущих финансов в UI
    currentFinance.earned = 0
    currentFinance.crates = 0
    currentFinance.cratesEarned = 0
	currentOrders.session = 0
    currentOrders.today = sessionData.todayOrders or 0

    saveSession()
    sampAddChatMessage("{FFFF00}[Pixel Taxi Helper]: {35FF35}Сессия успешно запущена!", -1)
	ovlPushM.show("success", "Сессия была успешно начата, зарабатывай и не грусти!", 2)
end

-- Завершение сессии
function endSession()
    if not sessionActive or not sessionData.currentSession then return end

    local now = os.time()
    local duration = now - sessionStartTime

    -- Записываем итоговые данные сессии
    sessionData.currentSession.endTime = now
    sessionData.currentSession.endTimeStr = os.date("%H:%M:%S")
    sessionData.currentSession.duration = duration
	sessionData.currentSession.completedOrders = sessionData.currentSession.completedOrders or 0

    -- Добавляем в общий счетчик за день
    sessionData.todayTotalTime = (sessionData.todayTotalTime or 0) + duration
	sessionData.todayOrders = sessionData.todayOrders or 0

    -- Переносим из текущей в историю
    table.insert(sessionData.history, sessionData.currentSession)
    sessionData.currentSession = nil

    sessionActive = false
    sessionStartTime = 0
    currentSessionId = nil

    -- Сбрасываем отображение финансов текущей сессии в UI
    if currentFinance then
        currentFinance.earned = 0
        currentFinance.crates = 0
        currentFinance.cratesEarned = 0
    end
	currentOrders.session = 0
    currentOrders.today = sessionData.todayOrders or 0

    saveSession()
    sampAddChatMessage("{FFFF00}[Pixel Taxi Helper]: {FF3535}Сессия завершена и сохранена!", -1)
	ovlPushM.show("success", "Сессия завершена, спасибо за работу на такси!", 2)
end

-- =========================
-- Регистрация команд
-- =========================

-- Команда /tmenu
function cmd_tmenu()
    window.mainMenu[0] = not window.mainMenu[0]
end

-- Команда /tstart
function cmd_tstart()
    if sessionActive then
        sampAddChatMessage("{FFFF00}[Pixel Taxi Helper]: {FF6666}Сессия уже запущена! Для завершения используйте {FFFFFF}/tend", -1)
        return
    end

    startSession()
end

-- Команда /tend
function cmd_tend()
    if not sessionActive or not sessionData or not sessionData.currentSession then
        sampAddChatMessage("{FFFF00}[Pixel Taxi Helper]: {FF6666}У вас нет активной сессии! Запустите её командой {FFFFFF}/tstart", -1)
        return
    end

    endSession()
end

-- Команда /tcprice
function cmd_tcprice()
    window.cratePrices[0] = not window.cratePrices[0]
end

-- =========================
-- Все окна
-- =========================

-- Главное окно
imgui.OnFrame(function() return window.mainMenu[0] end, function(player)
    local sw, sh = getScreenResolution()

    imgui.SetNextWindowSize(imgui.ImVec2(700, 420), imgui.Cond.Always)
    imgui.SetNextWindowPos(imgui.ImVec2(sw/2, sh/2), imgui.Cond.FirstUseEver, imgui.ImVec2(0.5, 0.5))

    imgui.Begin(u8"Pixel Taxi Helper", window.mainMenu, imgui.WindowFlags.NoResize + imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoScrollbar + imgui.WindowFlags.NoScrollWithMouse)

        local defaultCardBg = cardBg or imgui.ImVec4(25/255, 26/255, 30/255, 1.0)
        local sessionBg = sessionActive and defaultCardBg or hexToImVec4("16171A", 1.0)
        local sessionHeaderClr = sessionActive and (yellow1 or imgui.ImVec4(1.0, 0.8, 0.0, 1.0)) or (gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0))

        -- Левая часть: Меню навигации / Брендинг
        imgui.BeginChild("left_branding", imgui.ImVec2(235, 370), true, imgui.WindowFlags.NoScrollbar)
            
            -- Логотип
            local logoSize = 90
            imgui.SetCursorPosX((235 - logoSize) / 2)
            if Icons and Icons.logo then
                imgui.Image(Icons.logo, imgui.ImVec2(logoSize, logoSize))
            else
                imgui.Dummy(imgui.ImVec2(logoSize, logoSize))
            end

            -- Название
            local titleText = u8"Pixel Taxi Helper"
            imgui.SetCursorPosX((235 - imgui.CalcTextSize(titleText).x) / 2)
            imgui.TextColored(textColor or imgui.ImVec4(1, 1, 1, 1), titleText)

            -- Автор
            local authorStr = u8"Author: "
            local authorVal = u8(authorName or "ValeyevStudio")
            local totalAuthorW = imgui.CalcTextSize(authorStr).x + imgui.CalcTextSize(authorVal).x
            imgui.SetCursorPosX((235 - totalAuthorW) / 2)
            imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), authorStr)
            imgui.SameLine(0, 0)
            imgui.TextColored(yellow1 or imgui.ImVec4(1, 0.8, 0, 1), authorVal)

            imgui.Dummy(imgui.ImVec2(0, 2))
            
            imgui.PushStyleColor(imgui.Col.Separator, separatorClr or imgui.ImVec4(0.2, 0.2, 0.2, 1.0))
            imgui.Separator()
            imgui.PopStyleColor()

            imgui.Dummy(imgui.ImVec2(0, 1))

            local activeBtnNormal  = imgui.ImVec4(50/255, 52/255, 60/255, 1.0)
            local activeBtnHovered = imgui.ImVec4(65/255, 68/255, 78/255, 1.0)
            local activeBtnActive  = imgui.ImVec4(40/255, 42/255, 50/255, 1.0)

            local idleBtnNormal    = imgui.ImVec4(233/255, 157/255, 15/255, 1.0)
            local idleBtnHovered   = imgui.ImVec4(245/255, 172/255, 35/255, 1.0)
            local idleBtnActive    = imgui.ImVec4(210/255, 140/255, 10/255, 1.0)

            local btnW, btnH = 200, 36
            imgui.PushStyleVarVec2(imgui.StyleVar.ItemSpacing, imgui.ImVec2(0, 8))

            -- 1. Кнопка "Главная"
            local isTab1 = (selectedTab == 1)
            if ButtonWithStyle(u8"Главная", btnW, btnH,
                isTab1 and activeBtnNormal or idleBtnNormal,
                isTab1 and activeBtnHovered or idleBtnHovered,
                isTab1 and activeBtnActive or idleBtnActive
            ) then
                selectedTab = 1
            end

            -- 2. Кнопка "История сессий"
            local isTab2 = (selectedTab == 2)
            if ButtonWithStyle(u8"История сессий", btnW, btnH, 
                isTab2 and activeBtnNormal or idleBtnNormal,
                isTab2 and activeBtnHovered or idleBtnHovered,
                isTab2 and activeBtnActive or idleBtnActive
            ) then
                selectedTab = 2
            end

            -- 3. Кнопка "Настройки"
            local isTab3 = (selectedTab == 3)
            if ButtonWithStyle(u8"Настройки", btnW, btnH,
                isTab3 and activeBtnNormal or idleBtnNormal,
                isTab3 and activeBtnHovered or idleBtnHovered,
                isTab3 and activeBtnActive or idleBtnActive
            ) then
                selectedTab = 3
            end

            -- 4. Кнопка "Помощь"
            local isTab4 = (selectedTab == 4)
            if ButtonWithStyle(u8"Помощь", btnW, btnH,
                isTab4 and activeBtnNormal or idleBtnNormal,
                isTab4 and activeBtnHovered or idleBtnHovered,
                isTab4 and activeBtnActive or idleBtnActive
            ) then
                selectedTab = 4
            end

            imgui.PopStyleVar()

        imgui.EndChild()

        imgui.SameLine()

        -- Вкладка 1: Главная (Дашборд)
        if selectedTab == 1 then
            imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0, 0, 0, 0))
            imgui.BeginChild("right_dashboard", imgui.ImVec2(430, 370), false, imgui.WindowFlags.NoScrollbar)
            imgui.PopStyleColor()

                -- 1. Карточка «Статистика»
                imgui.PushStyleColor(imgui.Col.ChildBg, defaultCardBg)
                imgui.BeginChild("card_stats", imgui.ImVec2(430, 100), true, imgui.WindowFlags.NoScrollbar)
                imgui.PopStyleColor()

                    imgui.TextColored(yellow1 or imgui.ImVec4(1, 0.8, 0, 1), u8"СТАТИСТИКА")
                    imgui.Dummy(imgui.ImVec2(0, 2))

                    imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1), u8"Текущий уровень:") 
                    imgui.SameLine(0, 5) 
                    imgui.TextColored(textColor or imgui.ImVec4(1, 1, 1, 1), u8(tostring(playerStats and playerStats.level or "0")))

                    imgui.SameLine(230)
                    imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1), u8"Ларцов за заказ:") 
                    imgui.SameLine(0, 5) 
                    imgui.TextColored(textColor or imgui.ImVec4(1, 1, 1, 1), u8(tostring(playerStats and playerStats.crates or "0 шт.")))

                    imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1), u8"Опыт:") 
                    imgui.SameLine(0, 5) 
                    imgui.TextColored(textColor or imgui.ImVec4(1, 1, 1, 1), u8(tostring(playerStats and playerStats.exp or "0/0")))
                imgui.EndChild()

                -- 2. Карточка «Сессия»
                imgui.PushStyleColor(imgui.Col.ChildBg, sessionBg)
                imgui.BeginChild("card_session", imgui.ImVec2(430, 100), true, imgui.WindowFlags.NoScrollbar)
                imgui.PopStyleColor()

                    imgui.TextColored(sessionHeaderClr, u8"СЕССИЯ")
                    imgui.Dummy(imgui.ImVec2(0, 2))

                    local activeTextColor = sessionActive and (textColor or imgui.ImVec4(1, 1, 1, 1)) or (gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1))
                    local sessionDuration = sessionActive and (os.time() - sessionStartTime) or 0

                    imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1), u8"Время сессии:")
                    imgui.SameLine(0, 5)
                    imgui.TextColored(activeTextColor, u8(formatTime(sessionDuration, "HMS")))

                    imgui.SameLine(230)
                    imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1), u8"Дата начала:")
                    imgui.SameLine(0, 5)
                    imgui.TextColored(sessionActive and (yellow1 or imgui.ImVec4(1, 0.8, 0, 1)) or (gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1)), sessionActive and u8(sessionData and sessionData.currentSession and sessionData.currentSession.startDate or "—") or u8"—")

                    imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1), u8"Время за сегодня:")
                    imgui.SameLine(0, 5)
                    imgui.TextColored(textColor or imgui.ImVec4(1, 1, 1, 1), u8(formatTime(getTodayTotalTime and getTodayTotalTime() or 0, "HMS")))
                imgui.EndChild()

                -- 3. Карточка «Финансы и заработок»
                imgui.PushStyleColor(imgui.Col.ChildBg, sessionBg)
                imgui.BeginChild("card_finance", imgui.ImVec2(430, 150), true, imgui.WindowFlags.NoScrollbar)
                imgui.PopStyleColor()

                    imgui.TextColored(sessionHeaderClr, u8"ФИНАНСЫ И ЗАРАБОТОК")
                    imgui.Dummy(imgui.ImVec2(0, 2))

                    local valGreen = sessionActive and (green1 or imgui.ImVec4(0.2, 1.0, 0.2, 1.0)) or (gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0))
					local valYellow = yellow1 or imgui.ImVec4(1.0, 0.8, 0.0, 1.0)

                    local curEarned = sessionActive and (sessionData and sessionData.currentSession and sessionData.currentSession.earned or 0) or 0
                    local curCratesEarned = sessionActive and (sessionData and sessionData.currentSession and sessionData.currentSession.cratesEarned or 0) or 0
                    local curTotalSession = curEarned + curCratesEarned
					
					local ordersSession = sessionActive and (sessionData and sessionData.currentSession and sessionData.currentSession.completedOrders or currentOrders.session or 0) or 0
                    local ordersToday = (sessionData and sessionData.todayOrders) or currentOrders.today or 0

                    local avgPerHourVal = 0
                    if sessionDuration > 60 then
                        avgPerHourVal = math.floor((curTotalSession / sessionDuration) * 3600)
                    end

                    local earnedMain = sessionActive and (formatMoney(curEarned) .. " $") or "0 $"
                    local avgPerHour = sessionActive and (formatMoney(avgPerHourVal) .. " $/ч") or "0 $/ч"
                    local totalSession = sessionActive and (formatMoney(curTotalSession) .. " $") or "0 $"

                    imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1), u8"Заработано виртов:")
                    imgui.SameLine(0, 5)
                    imgui.TextColored(valGreen, u8(earnedMain))

                    imgui.SameLine(230)
                    imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1), u8"С/д в час:")
                    imgui.SameLine(0, 5)
                    imgui.TextColored(valGreen, u8(avgPerHour))

                    imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1), u8"Заработано (ларцы):")
                    imgui.SameLine(0, 5)

                    local cratesCount = sessionActive and (sessionData and sessionData.currentSession and sessionData.currentSession.crates or 0) or 0
                    local cratesSum = sessionActive and (sessionData and sessionData.currentSession and sessionData.currentSession.cratesEarned or 0) or 0

                    local earnedCratesStr = string.format("%d шт. (%s$)", cratesCount, formatMoney(cratesSum))
                    imgui.TextColored(valGreen, u8(earnedCratesStr))

                    imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Заказы (за сессию):")
                    imgui.SameLine(0, 5)
                    imgui.TextColored(sessionActive and valYellow or (gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0)), tostring(ordersSession))

                    imgui.SameLine(230)
                    imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Заказы (за день):")
                    imgui.SameLine(0, 5)
                    imgui.TextColored(textColor, tostring(ordersToday))

                    imgui.Dummy(imgui.ImVec2(0, 1))

                    imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1), u8"Итого за сессию:")
                    imgui.SameLine(0, 5)
                    imgui.TextColored(valGreen, u8(totalSession))

                imgui.EndChild()

            imgui.EndChild()

		-- Вкладка 2: История сессий
        elseif selectedTab == 2 then
            imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0, 0, 0, 0))
            imgui.BeginChild("right_history", imgui.ImVec2(430, 370), false, imgui.WindowFlags.NoScrollbar)
            imgui.PopStyleColor()

                local history = (sessionData and sessionData.history) or {}
                local totalSessions = #history

                local periodFilterOptions = {
                    { label = u8"Все", days = nil },
                    { label = u8"1 день", days = 1 },
                    { label = u8"3 дня", days = 3 },
                    { label = u8"7 дней", days = 7 },
                    { label = u8"30 дней", days = 30 },
                    { label = u8"90 дней", days = 90 },
                    { label = u8"180 дней", days = 180 },
                    { label = u8"360 дней", days = 360 },
                }
                local periodLabels = {}
                for _, opt in ipairs(periodFilterOptions) do
                    table.insert(periodLabels, opt.label)
                end

                historyPeriodIndex = historyPeriodIndex or imgui.new.int(0)
                if historyPeriodIndex[0] < 0 or historyPeriodIndex[0] >= #periodFilterOptions then
                    historyPeriodIndex[0] = 0
                end

                local function getSessionTimestamp(sess)
                    if type(sess.startTime) == "number" then
                        return sess.startTime
                    end
                    if type(sess.endTime) == "number" then
                        return sess.endTime
                    end
                    if type(sess.startDate) == "string" then
                        local day, month, year = sess.startDate:match("^(%d%d)%.(%d%d)%.(%d%d%d%d)$")
                        if day and month and year then
                            local hour, min, sec = 0, 0, 0
                            if type(sess.startTimeStr) == "string" then
                                local h, m, s = sess.startTimeStr:match("^(%d+):(%d+):?(%d*)$")
                                hour = tonumber(h) or 0
                                min = tonumber(m) or 0
                                sec = tonumber(s) or 0
                            end
                            return os.time({
                                year = tonumber(year),
                                month = tonumber(month),
                                day = tonumber(day),
                                hour = hour,
                                min = min,
                                sec = sec
                            })
                        end
                    end
                    return nil
                end

                local selectedOption = periodFilterOptions[historyPeriodIndex[0] + 1]
                local filteredSessions = {}

                if selectedOption and selectedOption.days then
                    local cutoffTime = os.time() - (selectedOption.days * 86400)
                    for i = 1, totalSessions do
                        local sess = history[i]
                        local ts = getSessionTimestamp(sess)
                        if ts and ts >= cutoffTime then
                            table.insert(filteredSessions, { data = sess, globalIndex = i })
                        end
                    end
                else
                    for i = 1, totalSessions do
                        table.insert(filteredSessions, { data = history[i], globalIndex = i })
                    end
                end

                local visibleSessionsCount = #filteredSessions

                if visibleSessionsCount == 0 and isSelectionMode then
                    isSelectionMode = false
                    selectedSessions = {}
                end

                -- Подсчёт количества выбранных сессий
                local selectedCount = 0
                for idx, isSel in pairs(selectedSessions) do
                    if isSel and history[idx] then
                        selectedCount = selectedCount + 1
                    else
                        selectedSessions[idx] = nil
                    end
                end

                -- Шапка
                local headerY = imgui.GetCursorPosY()
                imgui.SetCursorPosY(headerY + 4)
                imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Всего сессий загружено: ")
                imgui.SameLine(0, 0)
                imgui.TextColored(yellow1 or imgui.ImVec4(1.0, 0.8, 0.0, 1.0), tostring(visibleSessionsCount))

                if visibleSessionsCount ~= totalSessions then
                    imgui.SameLine(0, 0)
                    imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), string.format(" / %d", totalSessions))
                end

                if isSelectionMode then
                    local selInfo = string.format("Выбрано: %d", selectedCount)
                    local selInfoW = imgui.CalcTextSize(u8(selInfo)).x
                    imgui.SameLine(430 - selInfoW - 10)
                    imgui.TextColored(yellow1 or imgui.ImVec4(1.0, 0.8, 0.0, 1.0), u8(selInfo))
                else
                    local dropdownW = 105
                    imgui.SetCursorPos(imgui.ImVec2(430 - dropdownW - 6, headerY))
                    local prevTextColor = textColor
                    textColor = gray1 or imgui.ImVec4(0.7, 0.7, 0.7, 1.0)
                    local periodChanged = StyledDropdown("history_period_filter", "", periodLabels, historyPeriodIndex, dropdownW)
                    textColor = prevTextColor

                    if periodChanged then
                        selectedSessions = {}
                    end
                end

                imgui.SetCursorPosY(headerY + 30)
                imgui.Separator()
                imgui.Dummy(imgui.ImVec2(0, 2))

                imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0, 0, 0, 0))
                imgui.BeginChild("history_scroll_area", imgui.ImVec2(0, 265), false)
                imgui.PopStyleColor()

                if visibleSessionsCount == 0 then
                    local iconSize = imgui.ImVec2(120, 120)
                    local emptyMsg = (totalSessions > 0 and selectedOption and selectedOption.days)
                        and u8"Нет сессий за выбранный период"
                        or u8"История сессий пуста"
                    local textSize = imgui.CalcTextSize(emptyMsg)
                    local spacing = 8

                    local totalHeight = iconSize.y + spacing + textSize.y
                    local startY = (285 - totalHeight) / 2

                    if Icons and Icons.notfound then
                        imgui.SetCursorPosY(math.max(0, startY))
                        imgui.SetCursorPosX((imgui.GetWindowWidth() - iconSize.x) / 2)
                        imgui.Image(Icons.notfound, iconSize)
                    else
                        imgui.SetCursorPosY(math.max(0, startY + iconSize.y / 2))
                    end

                    imgui.SetCursorPosX((imgui.GetWindowWidth() - textSize.x) / 2)
                    imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), emptyMsg)
                else
                    local groupedByDate = {}
                    local datesOrder = {}

                    for idx = visibleSessionsCount, 1, -1 do
                        local entry = filteredSessions[idx]
                        local sess = entry.data
                        local i = entry.globalIndex
                        local dateKey = sess.startDate or "Неизвестно"

                        if not groupedByDate[dateKey] then
                            groupedByDate[dateKey] = {
                                sessions = {},
                                totalEarned = 0,
                                totalCrates = 0
                            }
                            table.insert(datesOrder, dateKey)
                        end

                        table.insert(groupedByDate[dateKey].sessions, { data = sess, globalIndex = i })
                        groupedByDate[dateKey].totalEarned = groupedByDate[dateKey].totalEarned + (sess.earned or 0)
                        groupedByDate[dateKey].totalCrates = groupedByDate[dateKey].totalCrates + (sess.crates or 0)
                    end

                    imgui.PushStyleVarFloat(imgui.StyleVar.FrameRounding, 6.0)
                    imgui.PushStyleVarVec2(imgui.StyleVar.FramePadding, imgui.ImVec2(8, 6))

                    local availWidth = imgui.GetContentRegionAvail().x
                    local cbSize = 18
                    local cbSpacing = 8
                    local rowWidth = isSelectionMode and (availWidth - cbSize - cbSpacing) or availWidth

                    local greenMoneyClr = imgui.ImVec4(0.35, 0.85, 0.45, 1.0)
                    local mainTextClr = imgui.ImVec4(0.92, 0.92, 0.92, 1.0)
                    local amberAccent = imgui.ImVec4(0.95, 0.68, 0.18, 1.0)

                    -- Отрисовка дней
                    for dateIdx, dateKey in ipairs(datesOrder) do
                        local group = groupedByDate[dateKey]

                        local allDaySelected = (#group.sessions > 0)
                        for _, item in ipairs(group.sessions) do
                            if not selectedSessions[item.globalIndex] then
                                allDaySelected = false
                                break
                            end
                        end

                        if isSelectionMode then
                            imgui.SetCursorPosY(imgui.GetCursorPosY() + 4)
                            local dayClicked, newDayState = CircleCheckbox("day_" .. dateIdx, nil, allDaySelected)
                            if dayClicked then
                                for _, item in ipairs(group.sessions) do
                                    selectedSessions[item.globalIndex] = newDayState and true or nil
                                end
                            end
                            imgui.SameLine(0, cbSpacing)
                            imgui.SetCursorPosY(imgui.GetCursorPosY() - 4)
                        end

                        local leftText = string.format("%s (%d)", dateKey, #group.sessions)
                        local rightText = string.format("+$%s", formatMoney and formatMoney(group.totalEarned) or tostring(group.totalEarned))

                        imgui.PushStyleColor(imgui.Col.Header,        imgui.ImVec4(0.24, 0.16, 0.04, 0.90))
                        imgui.PushStyleColor(imgui.Col.HeaderHovered, imgui.ImVec4(0.35, 0.23, 0.05, 0.95))
                        imgui.PushStyleColor(imgui.Col.HeaderActive,  imgui.ImVec4(0.20, 0.13, 0.03, 1.00))

                        imgui.PushItemWidth(rowWidth)
                        local openDay = imgui.CollapsingHeader("##dateHeader_" .. dateIdx)
                        imgui.PopItemWidth()

                        imgui.PopStyleColor(3)

                        local drawList = imgui.GetWindowDrawList()
                        local headerMin = imgui.GetItemRectMin()
                        local headerSize = imgui.GetItemRectSize()
                        local rightTextWidth = imgui.CalcTextSize(u8(rightText)).x

                        local colAmber = imgui.ColorConvertFloat4ToU32(amberAccent)
                        local colGreen = imgui.ColorConvertFloat4ToU32(greenMoneyClr)

                        drawList:AddText(imgui.ImVec2(headerMin.x + 25, headerMin.y + 6), colAmber, u8(leftText))
                        drawList:AddText(imgui.ImVec2(headerMin.x + headerSize.x - rightTextWidth - 10, headerMin.y + 6), colGreen, u8(rightText))

                        -- Раскрытие конкретного дня
                        if openDay then
                            imgui.Dummy(imgui.ImVec2(0, 2))

                            imgui.PushStyleColor(imgui.Col.Header,        imgui.ImVec4(0.22, 0.18, 0.04, 0.90))
                            imgui.PushStyleColor(imgui.Col.HeaderHovered, imgui.ImVec4(0.32, 0.26, 0.06, 0.95))
                            imgui.PushStyleColor(imgui.Col.HeaderActive,  imgui.ImVec4(0.18, 0.14, 0.03, 1.00))

                            for _, item in ipairs(group.sessions) do
                                local sess = item.data
                                local i = item.globalIndex
                                local sessId = (sess.id and not sess.id:find("^tax_")) and sess.id or string.format("TAXI_#%d", i)
                                local startDate = sess.startDate or "Неизвестно"

                                if isSelectionMode then
                                    imgui.SetCursorPosY(imgui.GetCursorPosY() + 4)
                                    local sessClicked, newSessState = CircleCheckbox("sess_" .. i, nil, selectedSessions[i] == true)
                                    if sessClicked then
                                        selectedSessions[i] = newSessState and true or nil
                                    end
                                    imgui.SameLine(0, cbSpacing)
                                    imgui.SetCursorPosY(imgui.GetCursorPosY() - 4)
                                end

                                imgui.PushStyleColor(imgui.Col.Text, mainTextClr)
                                imgui.PushItemWidth(rowWidth)
                                local openSess = imgui.CollapsingHeader("##sess_" .. i)
                                imgui.PopItemWidth()
                                imgui.PopStyleColor()

                                local sHeaderMin = imgui.GetItemRectMin()
                                local sHeaderSize = imgui.GetItemRectSize()
                                local sRightW = imgui.CalcTextSize(u8(startDate)).x
                                local colMainU32 = imgui.ColorConvertFloat4ToU32(mainTextClr)

                                drawList:AddText(imgui.ImVec2(sHeaderMin.x + 25, sHeaderMin.y + 6), colMainU32, u8(sessId))
                                drawList:AddText(imgui.ImVec2(sHeaderMin.x + sHeaderSize.x - sRightW - 10, sHeaderMin.y + 6), colMainU32, u8(startDate))

                                if openSess then
                                    imgui.Dummy(imgui.ImVec2(0, 2))

                                    if isSelectionMode then
                                        imgui.SetCursorPosX(imgui.GetCursorPosX() + cbSize + cbSpacing)
                                    end

                                    imgui.PushStyleColor(imgui.Col.ChildBg, cardBg or imgui.ImVec4(0.08, 0.08, 0.10, 0.95))
                                    imgui.PushStyleColor(imgui.Col.Border, borderClr or imgui.ImVec4(0.20, 0.20, 0.22, 0.50))
                                    imgui.PushStyleVarFloat(imgui.StyleVar.ChildBorderSize, 1.0)

                                    imgui.BeginChild(string.format("sess_card_%d", i), imgui.ImVec2(rowWidth, 140), true, imgui.WindowFlags.NoScrollbar)

                                    imgui.PopStyleVar()
                                    imgui.PopStyleColor(2)

                                        imgui.Columns(2, string.format("sess_cols_%d", i), false)
                                        imgui.SetColumnWidth(0, rowWidth * 0.52)

                                        -- Левая колонка
                                        local timeRange = string.format("%s - %s", sess.startTimeStr or "--:--", sess.endTimeStr or "--:--")
                                        imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Время:")
                                        imgui.SameLine(60)
                                        imgui.TextColored(mainTextClr, u8(timeRange))

                                        imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Заработано:")
                                        imgui.SameLine(90)
                                        imgui.TextColored(greenMoneyClr, u8(string.format("$%s", formatMoney and formatMoney(sess.earned or 0) or tostring(sess.earned or 0))))
										
										imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Заказы:")
                                        imgui.SameLine(65)
                                        imgui.TextColored(textColor, u8(string.format("%d шт.", sess.completedOrders or 0)))

                                        imgui.NextColumn()

                                        -- Правая колонка
                                        imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Длительность:")
                                        imgui.SameLine(105)
                                        imgui.TextColored(mainTextClr, u8(formatTime(sess.duration or 0, "HMS")))

                                        imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Ларцы:")
                                        imgui.SameLine(60)
                                        imgui.TextColored(amberAccent, u8(string.format("%d шт. ($%s)", sess.crates or 0, formatMoney and formatMoney(sess.cratesEarned or 0) or tostring(sess.cratesEarned or 0))))

                                        imgui.Columns(1)

                                        imgui.Dummy(imgui.ImVec2(0, 1))
                                        imgui.Separator()
                                        imgui.Dummy(imgui.ImVec2(0, 2))

                                        -- Итого за сессию
                                        local totalSessionSum = (sess.earned or 0) + (sess.cratesEarned or 0)
                                        imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Итого за сессию:")
                                        imgui.SameLine(118)
                                        imgui.TextColored(greenMoneyClr, u8(string.format("+$%s", formatMoney and formatMoney(totalSessionSum) or tostring(totalSessionSum))))

                                    imgui.EndChild()
                                    imgui.Dummy(imgui.ImVec2(0, 4))
                                end
                            end

                            imgui.PopStyleColor(3)
                            imgui.Separator()
                        end
                    end

                    imgui.PopStyleVar(2)
                end

                imgui.EndChild()
                
                imgui.Dummy(imgui.ImVec2(0, 2))

                -- Нижняя панель выбора действий
                local btnHeight = 28

                if not isSelectionMode and totalSessions > 0 then
                    local btnWidth = 180
                    imgui.SetCursorPosX((430 - btnWidth) / 2)

                    local isEmpty = (totalSessions == 0)
                    local nCol = isEmpty and imgui.ImVec4(0.22, 0.22, 0.24, 0.6) or imgui.ImVec4(215/255, 140/255, 15/255, 0.90)
                    local hCol = isEmpty and nCol or imgui.ImVec4(245/255, 175/255, 30/255, 1.0)
                    local aCol = isEmpty and nCol or imgui.ImVec4(175/255, 110/255, 10/255, 1.0)

                    if ButtonWithStyle(u8"Действия", btnWidth, btnHeight, nCol, hCol, aCol) and not isEmpty then
                        isSelectionMode = true
                        selectedSessions = {}
                    end
                elseif isSelectionMode and totalSessions > 0 then
                    local fullDaysCount = 0
                    local selectedDayKey = nil
                    local totalInSelectedDay = 0

                    if totalSessions > 0 then
                        local byDateCheck = {}
                        for i = 1, totalSessions do
                            local dKey = history[i].startDate or "Неизвестно"
                            byDateCheck[dKey] = byDateCheck[dKey] or { total = 0, sel = 0 }
                            byDateCheck[dKey].total = byDateCheck[dKey].total + 1
                            if selectedSessions[i] then
                                byDateCheck[dKey].sel = byDateCheck[dKey].sel + 1
                            end
                        end

                        for dKey, info in pairs(byDateCheck) do
                            if info.sel > 0 and info.sel == info.total then
                                fullDaysCount = fullDaysCount + 1
                                selectedDayKey = dKey
                                totalInSelectedDay = info.total
                            end
                        end
                    end

                    local canExportImage = (fullDaysCount == 1 and selectedCount == totalInSelectedDay)
                    local hasSelection = (selectedCount > 0)
                    local wDel = 135
                    local wExp = 135
                    local wCan = 110
                    local spacing = 10
                    local totalRowW = wDel + wExp + wCan + spacing * 2

                    imgui.SetCursorPosX((430 - totalRowW) / 2)

                    -- Кнопка: Удалить
                    local delN = hasSelection and imgui.ImVec4(165/255, 28/255, 28/255, 1.0) or imgui.ImVec4(0.22, 0.22, 0.24, 0.6)
                    local delH = hasSelection and imgui.ImVec4(200/255, 42/255, 42/255, 1.0) or delN
                    local delA = hasSelection and imgui.ImVec4(125/255, 18/255, 18/255, 1.0) or delN
                    local delLabel = hasSelection and string.format("Удалить (%d)", selectedCount) or "Удалить"

                    if ButtonWithStyle(u8(delLabel .. "##bulk_del"), wDel, btnHeight, delN, delH, delA) and hasSelection then
                        for idx = totalSessions, 1, -1 do
                            if selectedSessions[idx] then
                                table.remove(sessionData.history, idx)
                            end
                        end
                        saveSession()
                        sampAddChatMessage(string.format("{FFFF00}[Pixel Taxi Helper]: {35FF35}Удалено сессий: %d", selectedCount), -1)
                        selectedSessions = {}
                        isSelectionMode = false
                    end

                    imgui.SameLine(0, spacing)

                    -- Кнопка: Экспорт
                    local expN = hasSelection and imgui.ImVec4(215/255, 140/255, 15/255, 0.90) or imgui.ImVec4(0.22, 0.22, 0.24, 0.6)
                    local expH = hasSelection and imgui.ImVec4(245/255, 175/255, 30/255, 1.0) or expN
                    local expA = hasSelection and imgui.ImVec4(175/255, 110/255, 10/255, 1.0) or expN
                    local expLabel = hasSelection and string.format("Экспорт (%d)", selectedCount) or "Экспорт"

                    if ButtonWithStyle(u8(expLabel .. "##bulk_exp"), wExp, btnHeight, expN, expH, expA) and hasSelection then
                        imgui.OpenPopup("export_choice_modal")
                    end
                    if imgui.IsItemHovered() and hasSelection then
                        imgui.SetTooltip(u8"Выбрать формат экспорта")
                    end

                    -- Модальное окно: Выбора экспорта
					local dispSize = imgui.GetIO().DisplaySize
                    imgui.SetNextWindowSize(imgui.ImVec2(390, 100), imgui.Cond.Always)
                    imgui.SetNextWindowPos(imgui.ImVec2(dispSize.x * 0.5, dispSize.y * 0.5), imgui.Cond.Appearing, imgui.ImVec2(0.5, 0.5))

                    imgui.PushStyleColor(imgui.Col.PopupBg, bgWindow or imgui.ImVec4(0.07, 0.07, 0.07, 1.0))
                    imgui.PushStyleColor(imgui.Col.Border, imgui.ImVec4(0.95, 0.70, 0.10, 0.80))
                    imgui.PushStyleVarFloat(imgui.StyleVar.PopupBorderSize, 1.0)

                    local modalFlags = imgui.WindowFlags.NoResize + imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoScrollbar + imgui.WindowFlags.NoScrollWithMouse

                    if imgui.BeginPopupModal("export_choice_modal", nil, modalFlags) then
						local modalW = imgui.GetWindowWidth()
                        local titleTxt = u8"Выберите формат экспорта"
                        local topPadding = 12
                        local titleH = imgui.GetTextLineHeight()

                        -- Заголовок по центру сверху
                        imgui.SetCursorPos(imgui.ImVec2((modalW - imgui.CalcTextSize(titleTxt).x) * 0.5, topPadding))
                        imgui.TextColored(yellow1 or imgui.ImVec4(1.0, 0.85, 0.25, 1.0), titleTxt)

                        -- Кнопка: Крестик
                        local closeSize = 18
						local closeX = modalW - closeSize - 6
                        local closeY = topPadding - 10

                        imgui.SetCursorPos(imgui.ImVec2(closeX, closeY))
                        imgui.InvisibleButton("##exp_modal_x", imgui.ImVec2(closeSize, closeSize))
                        local xHovered = imgui.IsItemHovered()
                        local xClicked = imgui.IsItemClicked()

						local xMin = imgui.GetItemRectMin()
                        local xMax = imgui.GetItemRectMax()
                        local xDrawList = imgui.GetWindowDrawList()

                        if xHovered then
                            imgui.SetTooltip(u8"Закрыть окно")
                        end

                        local pad = 5
                        local center = imgui.ImVec2((xMin.x + xMax.x) * 0.5, (xMin.y + xMax.y) * 0.5)
                        local lineCol = imgui.ColorConvertFloat4ToU32(
                            xHovered and imgui.ImVec4(1.0, 1.0, 1.0, 1.0) or imgui.ImVec4(0.55, 0.55, 0.58, 0.70)
                        )
                        local lineThick = xHovered and 2.1 or 1.5

                        xDrawList:AddLine(imgui.ImVec2(xMin.x + pad, xMin.y + pad), imgui.ImVec2(xMax.x - pad, xMax.y - pad), lineCol, lineThick)
                        xDrawList:AddLine(imgui.ImVec2(xMax.x - pad, xMin.y + pad), imgui.ImVec2(xMin.x + pad, xMax.y - pad), lineCol, lineThick)

                        if xClicked then
                            imgui.CloseCurrentPopup()
                        end

                        -- Фиксируем позицию под шапкой, чтобы разделитель и кнопки стояли ровно
                        imgui.SetCursorPos(imgui.ImVec2(8, topPadding + titleH + 8))
                        imgui.Separator()
                        imgui.Dummy(imgui.ImVec2(0, 3))

                        local sidePad = 16
                        local btnGap = 12
                        local mBtnW = (modalW - sidePad * 2 - btnGap) * 0.5
                        local mBtnH = 32

-- Кнопка: Скопировать в буфер обмена
                        imgui.SetCursorPosX(sidePad)
                        if ButtonWithStyle(u8"В буфер обмена##exp_text", mBtnW, mBtnH,
                            imgui.ImVec4(215/255, 140/255, 15/255, 0.90),
                            imgui.ImVec4(245/255, 175/255, 30/255, 1.0),
                            imgui.ImVec4(175/255, 110/255, 10/255, 1.0))
                        then
                            local lines = {}
                            local sumTotal = 0
                            local sumOrders = 0

                            table.insert(lines, string.format("=== Отчёт по сессиям Pixel Taxi Helper (%d шт.) ===", selectedCount))

                            for idx = 1, totalSessions do
                                if selectedSessions[idx] and history[idx] then
                                    local s = history[idx]
                                    local sId = (s.id and not s.id:find("^tax_")) and s.id or string.format("TAXI_#%d", idx)
                                    local sOrders = s.completedOrders or 0
                                    local sEarned = s.earned or 0
                                    local sCrates = s.crates or 0
                                    local sCratesEarned = s.cratesEarned or 0
                                    local sTotal = sEarned + sCratesEarned

                                    sumOrders = sumOrders + sOrders
                                    sumTotal = sumTotal + sTotal

                                    table.insert(lines, "")
                                    table.insert(lines, string.format("[%s] %s | %s - %s",
                                        sId,
                                        s.startDate or "—",
                                        s.startTimeStr or "--:--",
                                        s.endTimeStr or "--:--"
                                    ))
                                    table.insert(lines, string.format("• Заказов: %d шт.", sOrders))
                                    table.insert(lines, string.format("• Рейс: $%s", formatMoney and formatMoney(sEarned) or tostring(sEarned)))
                                    table.insert(lines, string.format("• Ларцы: %d шт. ($%s)", sCrates, formatMoney and formatMoney(sCratesEarned) or tostring(sCratesEarned)))
                                    table.insert(lines, string.format("• Итого за сессию: +$%s", formatMoney and formatMoney(sTotal) or tostring(sTotal)))
                                end
                            end

                            table.insert(lines, "")
                            table.insert(lines, "================================================")
                            table.insert(lines, string.format("Всего заказов: %d шт.", sumOrders))
                            table.insert(lines, string.format("Общий итог за выбранные сессии: +$%s", formatMoney and formatMoney(sumTotal) or tostring(sumTotal)))

                            local exportStr = table.concat(lines, "\n")

                            if setClipboardText then
                                setClipboardText(exportStr)
                            elseif imgui.SetClipboardText then
                                imgui.SetClipboardText(u8(exportStr))
                            end

                            sampAddChatMessage(string.format("{FFFF00}[Pixel Taxi Helper]: {35FF35}Сводка по %d сессиям скопирована в буфер обмена!", selectedCount), -1)
                            imgui.CloseCurrentPopup()
                            isSelectionMode = false
                            selectedSessions = {}
                        end
                        if imgui.IsItemHovered() then
                            imgui.SetTooltip(u8"Скопировать текстовый отчёт в буфер обмена")
                        end

                        imgui.SameLine(0, btnGap)

                        -- Кнопка: Сохранить картинкой
						local imgBtnN = canExportImage and imgui.ImVec4(7/255, 102/255, 211/255, 0.95) or imgui.ImVec4(0.22, 0.22, 0.24, 0.65)
                        local imgBtnH = canExportImage and imgui.ImVec4(24/255, 126/255, 242/255, 1.0) or imgBtnN
                        local imgBtnA = canExportImage and imgui.ImVec4(5/255, 78/255, 165/255, 1.0) or imgBtnN

                        if ButtonWithStyle(u8"Картинкой (PNG)##exp_img", mBtnW, mBtnH, imgBtnN, imgBtnH, imgBtnA) and canExportImage then
                            local sumEarned = 0
                            local sumCrates = 0
                            local sumCratesEarned = 0
                            local sumDuration = 0
                            local firstStartTime = nil

                            for idx = 1, totalSessions do
                                if selectedSessions[idx] and history[idx] then
                                    local s = history[idx]
                                    if not firstStartTime then
                                        firstStartTime = s.startTimeStr or "--:--:--"
                                    end
                                    sumEarned = sumEarned + (s.earned or 0)
                                    sumCrates = sumCrates + (s.crates or 0)
                                    sumCratesEarned = sumCratesEarned + (s.cratesEarned or 0)
                                    sumDuration = sumDuration + (s.duration or 0)
                                end
                            end

                            local grandTotal = sumEarned + sumCratesEarned
                            local fEarned = formatMoney and formatMoney(sumEarned) or tostring(sumEarned)
                            local fCrates = formatMoney and formatMoney(sumCratesEarned) or tostring(sumCratesEarned)
                            local fTotal  = formatMoney and formatMoney(grandTotal) or tostring(grandTotal)

                            exportSessionsToImage({
                                dateStr      = selectedDayKey or "—",
                                racesText    = string.format("+$%s", fEarned),
                                cratesText   = string.format("+$%s (%d шт.)", fCrates, sumCrates),
                                durationText = formatTime and formatTime(sumDuration, "HMS") or tostring(sumDuration),
                                dateTimeText = string.format("%s | %s", selectedDayKey or "—", firstStartTime or "--:--"),
                                totalText    = string.format("+$%s", fTotal)
                            })

                            imgui.CloseCurrentPopup()
							isSelectionMode = false
							selectedSessions = {}
                        end
                        if imgui.IsItemHovered() then
                            if canExportImage then
                                imgui.SetTooltip(u8"Сгенерировать графический отчёт за день в папку exports и скопировать в буфер")
                            else
                                imgui.SetTooltip(u8"Недоступно: для графического отчёта выберите полный день (отметьте кружок рядом с датой)")
                            end
                        end

                        imgui.EndPopup()
                    end

                    imgui.PopStyleVar()
                    imgui.PopStyleColor(2)

                    imgui.SameLine(0, spacing)

                    -- Кнопка: Отмена
                    if ButtonWithStyle(u8"Отмена##bulk_cancel", wCan, btnHeight,
                        imgui.ImVec4(50/255, 52/255, 60/255, 1.0),
                        imgui.ImVec4(65/255, 68/255, 78/255, 1.0),
                        imgui.ImVec4(40/255, 42/255, 50/255, 1.0))
                    then
                        isSelectionMode = false
                        selectedSessions = {}
                    end
                end

            imgui.EndChild()

        -- Вкладка 3: Настройки
		elseif selectedTab == 3 then
            imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0, 0, 0, 0))
            imgui.BeginChild("right_settings", imgui.ImVec2(430, 370), false, imgui.WindowFlags.NoScrollbar)
            imgui.PopStyleColor()

                local headerFlags = imgui.TreeNodeFlags.Framed + imgui.TreeNodeFlags.NoAutoOpenOnLog

                imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0, 0, 0, 0))
                imgui.BeginChild("SettingsScrollArea", imgui.ImVec2(0, 320), false)
                imgui.PopStyleColor()

                local availWidth = imgui.GetContentRegionAvail().x - 10
                local rightBtnX = availWidth - 110
                local rightToggleX = availWidth - 45

                imgui.PushStyleColor(imgui.Col.Header, hexToImVec4("D78C0F", 0.90))
                imgui.PushStyleColor(imgui.Col.HeaderHovered, hexToImVec4("D78C0F", 0.95))
                imgui.PushStyleColor(imgui.Col.HeaderActive, hexToImVec4("AF6E0A", 1.00))

                imgui.PushStyleVarFloat(imgui.StyleVar.FrameRounding, 6.0)
                imgui.PushStyleVarVec2(imgui.StyleVar.FramePadding, imgui.ImVec2(8, 6))

                -- РАЗДЕЛ 1: ГОРЯЧИЕ КЛАВИШИ
                imgui.PushStyleColor(imgui.Col.Text, textColor or imgui.ImVec4(1, 1, 1, 1))
                local openHotkeys = imgui.CollapsingHeader(u8"ГОРЯЧИЕ КЛАВИШИ", headerFlags)
                imgui.PopStyleColor()

                if openHotkeys then
                    imgui.Dummy(imgui.ImVec2(0, 3))

                    DrawCard("Card_Hotkeys", function()
                        imgui.TextColored(yellow1 or imgui.ImVec4(1, 0.8, 0, 1), u8"Клавиши управления")
                        imgui.Dummy(imgui.ImVec2(0, 4))

                        -- Главное меню
                        imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Открытие меню:")
                        imgui.SameLine(rightBtnX)
                        drawKeyInput("mainMenu")
                        
                        -- Авто-Домкрат
                        imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Авто-домкрат:")
                        imgui.SameLine(rightBtnX)
                        drawKeyInput("domkrat")
                    end)

                    imgui.Dummy(imgui.ImVec2(0, 5))
                end

                imgui.Dummy(imgui.ImVec2(0, 2))

                -- РАЗДЕЛ 2: ОВЕРЛЕИ И УВЕДОМЛЕНИЯ
                imgui.PushStyleColor(imgui.Col.Text, textColor or imgui.ImVec4(1, 1, 1, 1))
                local openOverlays = imgui.CollapsingHeader(u8"ОВЕРЛЕИ И УВЕДОМЛЕНИЯ", headerFlags)
                imgui.PopStyleColor()

                if openOverlays then
                    imgui.Dummy(imgui.ImVec2(0, 3))

                    -- Карточка 1: Уведомления
                    DrawCard("Card_PushM", function()
                        imgui.TextColored(yellow1 or imgui.ImVec4(1, 0.8, 0, 1), u8"Уведомления")
                        imgui.Dummy(imgui.ImVec2(0, 4))

                        imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Видимость уведомлений")
                        imgui.SameLine(rightToggleX)
                        if ToggleSwitch("overlay_push_m", ui.push.enabled) then
                            settings.push.enabled = ui.push.enabled[0]
                            saveSettings()
                        end
                        if imgui.IsItemHovered() then
                            imgui.SetTooltip(u8"Включает/Отключает отображение оверлея уведомлений на экране")
                        end

                        imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Звуки уведомлений")
                        imgui.SameLine(rightToggleX)
                        if ToggleSwitch("overlay_push_m_sound", ui.push.sound) then
                            settings.push.sound = ui.push.sound[0]
                            saveSettings()
                        end
                        if imgui.IsItemHovered() then
                            imgui.SetTooltip(u8"Включает/Отключает воспроизведение звуков оверлея уведомлений")
                        end

                        imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Позиция уведомлений")
                        imgui.SameLine(rightBtnX)
                        if ButtonWithStyle(u8"Изменить##pushm", 100, 24, 
                            imgui.ImVec4(215/255, 140/255, 15/255, 0.90),
                            imgui.ImVec4(245/255, 175/255, 30/255, 1.0),
                            imgui.ImVec4(175/255, 110/255, 10/255, 1.0))
                        then
                            ovlPushM.editPos = true
                            showCursor(true)
                            if ovlPushM.show then
                                ovlPushM.show("Режим редактирования: Перетащите оверлей\n[y]ESC - сохранить[/]", 9999)
                            end
                        end
                        if imgui.IsItemHovered() then
                            imgui.SetTooltip(u8"Переходит в режим интерактивного перемещения оверлея по экрану мышью")
                        end
                    end)

                    imgui.Dummy(imgui.ImVec2(0, 5))

                    -- Карточка 2: Оверлей сессионной статистики
                    DrawCard("Card_OvlTaxi", function()
                        imgui.TextColored(yellow1 or imgui.ImVec4(1, 0.8, 0, 1), u8"Оверлей сессионной статистики")
                        imgui.Dummy(imgui.ImVec2(0, 4))

                        imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Отображать оверлей")
                        imgui.SameLine(rightToggleX)
                        if ToggleSwitch("overlay_taxi_enabled", ui.taxi.enabled) then
                            settings.taxi.enabled = ui.taxi.enabled[0]
                            saveSettings()
                        end
                        if imgui.IsItemHovered() then
                            imgui.SetTooltip(u8"Включает/Отключает отображение статистики такси во время активной сессии")
                        end

                        imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Темный фон (подложка)")
                        imgui.SameLine(rightToggleX)
                        if ToggleSwitch("overlay_taxi_background", ui.taxi.background) then
                            settings.taxi.background = ui.taxi.background[0]
                            saveSettings()
                        end
                        if imgui.IsItemHovered() then
                            imgui.SetTooltip(u8"Отображать полупрозрачный темный фон под текстом оверлея")
                        end

                        imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Позиция оверлея")
                        imgui.SameLine(rightBtnX)
                        if ButtonWithStyle(u8"Изменить##taxi", 100, 24, 
                            imgui.ImVec4(215/255, 140/255, 15/255, 0.90),
                            imgui.ImVec4(245/255, 175/255, 30/255, 1.0),
                            imgui.ImVec4(175/255, 110/255, 10/255, 1.0))
                        then
                            ovlTaxi.editPos = true
                            showCursor(true)
                            if ovlPushM and ovlPushM.show then
                                ovlPushM.show("Режим редактирования: Перетащите оверлей мышью\n[y]ESC - сохранить[/]", 9999)
                            end
                        end
                        if imgui.IsItemHovered() then
                            imgui.SetTooltip(u8"Интерактивное перемещение оверлея статистики по экрану")
                        end
                        
                        imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Размер текста")
                        imgui.SameLine(rightBtnX)
                        if StyledDropdown("overlay_taxi_fontsize", "", ovlTaxi.fontSizes, ovlTaxi.fontSizeIndex, 100) then
                            local newSize = ovlTaxi.fontSizeValues[ovlTaxi.fontSizeIndex[0] + 1]
                            settings.taxi.fontSize = newSize
                            ovlTaxi.font = renderCreateFont('Arial', newSize, 5)
                            ovlTaxi.lineSpacing = math.floor(newSize * 1.8)
                            saveSettings()
                        end
                        if imgui.IsItemHovered() then
                            imgui.SetTooltip(u8"Выберите размер шрифта для отображения оверлея")
                        end
                    end)

                    imgui.Dummy(imgui.ImVec2(0, 5))
                end
				
				imgui.Dummy(imgui.ImVec2(0, 2))
				
				-- РАЗДЕЛ 3: ОСТАЛЬНОЕ
                imgui.PushStyleColor(imgui.Col.Text, textColor or imgui.ImVec4(1, 1, 1, 1))
                local openOther = imgui.CollapsingHeader(u8"ОСТАЛЬНОЕ", headerFlags)
                imgui.PopStyleColor()

                if openOther then
                    imgui.Dummy(imgui.ImVec2(0, 3))

                    -- Карточка 1: Экономика / Цены ларцов
                    DrawCard("Card_Other_Crates", function()
                        imgui.TextColored(yellow1 or imgui.ImVec4(1, 0.8, 0, 1), u8"Экономика предметов")
                        imgui.Dummy(imgui.ImVec2(0, 4))

                        imgui.TextColored(gray1 or imgui.ImVec4(0.6, 0.6, 0.6, 1.0), u8"Стоимость ларцов/кейсов:")
                        imgui.SameLine(rightBtnX)
                        if ButtonWithStyle(u8"Настроить##crate_prices", 100, 24,
                            imgui.ImVec4(215/255, 140/255, 15/255, 0.90),
                            imgui.ImVec4(245/255, 175/255, 30/255, 1.0),
                            imgui.ImVec4(175/255, 110/255, 10/255, 1.0))
                        then
							initCratePriceEditor()
                            window.cratePrices[0] = true
                        end
                        if imgui.IsItemHovered() then
                            imgui.SetTooltip(u8"Открыть окно редактирования средних цен на ларцы, кейсы и предметы")
                        end
                    end)

                    imgui.Dummy(imgui.ImVec2(0, 5))
                end

                imgui.PopStyleVar(2)
                imgui.PopStyleColor(3)

                imgui.EndChild()
                
                imgui.Dummy(imgui.ImVec2(0, 5))
                local btnWidth = 200
                local btnHeight = 28

                imgui.SetCursorPosX((430 - btnWidth) / 2)

                if ButtonWithStyle(u8"Сбросить настройки", btnWidth, btnHeight, 
                    imgui.ImVec4(139/255, 0/255, 0/255, 1.0), 
                    imgui.ImVec4(165/255, 42/255, 42/255, 1.0), 
                    imgui.ImVec4(102/255, 0/255, 0/255, 1.0)) 
                then
                    if resetSettings then
                        resetSettings()
                    end
                end
                if imgui.IsItemHovered() then
                    imgui.SetTooltip(u8"Вернёт все настройки скрипта к значениям по умолчанию")
                end

            imgui.EndChild()
			
		-- Вкладка 4: Помощь
        elseif selectedTab == 4 then
            imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0, 0, 0, 0))
            imgui.BeginChild("right_help", imgui.ImVec2(430, 370), false, imgui.WindowFlags.NoScrollbar)
            imgui.PopStyleColor()

                local headerFlags = imgui.TreeNodeFlags.Framed + imgui.TreeNodeFlags.NoAutoOpenOnLog

                imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0, 0, 0, 0))
                imgui.BeginChild("HelpScrollArea", imgui.ImVec2(0, 370), false)
                imgui.PopStyleColor()

                imgui.PushStyleColor(imgui.Col.Header, hexToImVec4("D78C0F", 0.90))
                imgui.PushStyleColor(imgui.Col.HeaderHovered, hexToImVec4("D78C0F", 0.95))
                imgui.PushStyleColor(imgui.Col.HeaderActive, hexToImVec4("AF6E0A", 1.00))

                imgui.PushStyleVarFloat(imgui.StyleVar.FrameRounding, 6.0)
                imgui.PushStyleVarVec2(imgui.StyleVar.FramePadding, imgui.ImVec2(8, 6))
				
				-- РАЗДЕЛ 1: АКТУАЛЬНЫЕ КОМАНДЫ
                imgui.PushStyleColor(imgui.Col.Text, textColor or imgui.ImVec4(1, 1, 1, 1))
                local openCommandsHelp = imgui.CollapsingHeader(u8"АКТУАЛЬНЫЕ КОМАНДЫ", headerFlags)
                imgui.PopStyleColor()

                if openCommandsHelp then
                    imgui.Dummy(imgui.ImVec2(0, 3))

                    local function DrawColoredText(color, str)
                        imgui.PushStyleColor(imgui.Col.Text, color)
                        imgui.TextUnformatted(str)
                        imgui.PopStyleColor()
                    end

                    local function DrawCommandLine(cmd, desc)
                        local cYellow = yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1)
                        local cGray   = gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0)

                        DrawColoredText(cYellow, cmd)
                        imgui.SameLine(0, 4)
                        DrawColoredText(cGray, u8"- " .. desc)
                    end

                    DrawCard("Card_Help_ActualCommands", function()
                        local cYellow = yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1)
                        local cGray   = gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0)

                        DrawColoredText(cYellow, u8"Все команды доступные вам:")
                        imgui.Dummy(imgui.ImVec2(0, 4))

                        DrawCommandLine("/tmenu", u8"открывает главное меню.")
                        DrawCommandLine("/tstart", u8"начинает сессию.")
                        DrawCommandLine("/tend", u8"завершает сессию.")
						DrawCommandLine("/tcprice", u8"открывает средние цены ларцов/кейсов.")
                    end)

                    imgui.Dummy(imgui.ImVec2(0, 5))
                end
				
				imgui.Dummy(imgui.ImVec2(0, 2))

                -- РАЗДЕЛ 2: КАК РАБОТАЕТ СЕССИЯ
                imgui.PushStyleColor(imgui.Col.Text, textColor or imgui.ImVec4(1, 1, 1, 1))
                local openSessionHelp = imgui.CollapsingHeader(u8"КАК РАБОТАЕТ СЕССИЯ", headerFlags)
                imgui.PopStyleColor()

                if openSessionHelp then
                    imgui.Dummy(imgui.ImVec2(0, 3))

                    -- Карточка 1: Как начать сессию?
                    DrawCard("Card_Help_StartSession", function()
                        imgui.TextColored(yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1), u8"Как начать сессию?")
                        imgui.Dummy(imgui.ImVec2(0, 4))

                        imgui.PushStyleColor(imgui.Col.Text, gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0))
                        imgui.TextWrapped(u8"Садитесь в любой из транспортов, предназначенных для работы на такси, нажмите клавишу 2 — откроется меню транспорта, после чего выберите пункт «Работать такси». У вас откроется телефон с приложением Driver: нажмите на кнопку «Начать работу», в открывшемся окне введите название такси и нажмите «Далее» — сессия успешно началась.")
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        imgui.TextColored(gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0), u8"Альтернативный способ — ввести в чат:")
                        imgui.SameLine(0, 5)
                        imgui.TextColored(yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1), "/tstart")
                    end)

                    imgui.Dummy(imgui.ImVec2(0, 5))

                    -- Карточка 2: Как завершить сессию?
                    DrawCard("Card_Help_EndSession", function()
                        imgui.TextColored(yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1), u8"Как завершить сессию?")
                        imgui.Dummy(imgui.ImVec2(0, 4))

                        imgui.PushStyleColor(imgui.Col.Text, gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0))
                        imgui.TextWrapped(u8"Если вы хотите завершить сессию, откройте телефон на букву P и нажмите «Закончить работу» в приложении Driver.")
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        imgui.TextColored(gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0), u8"Альтернативный способ — ввести в чат:")
                        imgui.SameLine(0, 5)
                        imgui.TextColored(yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1), "/tend")
                    end)
					
					imgui.Dummy(imgui.ImVec2(0, 5))
					
					-- Карточка 3: Фактический заработок
                    DrawCard("Card_Help_RealEarnings", function()
                        imgui.TextColored(yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1), u8"Фактический заработок")
                        imgui.Dummy(imgui.ImVec2(0, 4))

                        imgui.PushStyleColor(imgui.Col.Text, gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0))
                        imgui.TextWrapped(u8"Фактический заработок складывается из выплат клиентов, а также выпавших вам ларцов по их средней стоимости продажи.")
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        -- Схема расчёта в зелёном цвете
                        imgui.TextColored(textColor, u8"Схема расчёта:")
                        imgui.PushStyleColor(imgui.Col.Text, green1 or imgui.ImVec4(0.35, 1.0, 0.35, 1.0))
                        imgui.TextWrapped(u8"Оплата клиента + выпавшие ларцы = итоговый заработок за сессию")
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        imgui.PushStyleColor(imgui.Col.Text, gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0))
                        imgui.TextWrapped(u8"Если за день у вас было несколько сессий (например: 5 с разным заработком), все они объединяются в единую сводку за день, где отображаются дата, количество сессий и общий доход за сутки.")
                        imgui.PopStyleColor()
                    end)
					
					imgui.Dummy(imgui.ImVec2(0, 5))

					-- Карточка 4: Редактирование цен ларцов
                    DrawCard("Card_Help_CratePrices", function()
                        imgui.TextColored(yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1), u8"Редактирование цен ларцов")
                        imgui.Dummy(imgui.ImVec2(0, 4))

                        imgui.PushStyleColor(imgui.Col.Text, gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0))
                        imgui.TextWrapped(u8"Если средние цены на ларцы, кейсы или предметы изменились, вы можете задать актуальную стоимость вручную в отдельном окне редактора.")
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        imgui.TextColored(textColor or imgui.ImVec4(1, 1, 1, 1), u8"Как открыть и настроить:")
                        imgui.PushStyleColor(imgui.Col.Text, gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0))
                        imgui.TextWrapped(u8"Откройте настройки скрипта, перейдите в раздел «Остальное», найдите карточку «Экономика предметов» и нажмите «Настроить». В открывшемся окне доступен быстрый поиск по названию и ввод новой стоимости напротив нужного предмета.")
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        imgui.TextColored(gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0), u8"Альтернативный способ открытия — команда в чате:")
                        imgui.SameLine(0, 5)
                        imgui.TextColored(yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1), "/tcprice")

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        imgui.PushStyleColor(imgui.Col.Text, green1 or imgui.ImVec4(0.35, 1.0, 0.35, 1.0))
                        imgui.TextWrapped(u8"После нажатия «Сохранить цены» значения сохраняются в ваш файл конфигурации и сразу учитываются при подсчёте заработка с выпавших ларцов.")
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        imgui.TextColored(gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0), u8"Чтобы вернуть стандартные цены, нажмите кнопку:")
                        imgui.TextColored(yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1), u8"«Сбросить по умолчанию».")
                    end)
					
                    imgui.Dummy(imgui.ImVec2(0, 5))
					
                end
				
				imgui.Dummy(imgui.ImVec2(0, 2))
				
				-- РАЗДЕЛ 3: ЭКСПОРТ СЕССИИ
                imgui.PushStyleColor(imgui.Col.Text, textColor or imgui.ImVec4(1, 1, 1, 1))
                local openExportHelp = imgui.CollapsingHeader(u8"ЭКСПОРТ СЕССИИ", headerFlags)
                imgui.PopStyleColor()

                if openExportHelp then
                    imgui.Dummy(imgui.ImVec2(0, 3))

                    DrawCard("Card_Help_ExportSession", function()
                        local cYellow = yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1)
                        local cGray   = gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0)
                        local cGreen  = green1 or imgui.ImVec4(0.35, 1.0, 0.35, 1.0)

                        imgui.TextColored(cYellow, u8"Экспорт сессии и как он работает")
                        imgui.Dummy(imgui.ImVec2(0, 4))

                        imgui.PushStyleColor(imgui.Col.Text, cGray)
                        imgui.TextWrapped(u8"Экспорт сессии имеет всего 2 способа.")
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        imgui.TextColored(cYellow, u8"1-й способ")
                        imgui.Dummy(imgui.ImVec2(0, 2))
                        imgui.PushStyleColor(imgui.Col.Text, cGray)
                        imgui.TextWrapped(u8"Можно выбрать несколько сессий, сразу пару дней и скопировать данные в буфер обмена.")
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        imgui.TextColored(cYellow, u8"2-й способ — графическая картинка PNG")
                        imgui.Dummy(imgui.ImVec2(0, 2))
                        imgui.PushStyleColor(imgui.Col.Text, cGray)
                        imgui.TextWrapped(u8"Экспортирует ваши данные на картинку «Отчёт по заработку», подставляя все данные верно. Работает только за день — нельзя выбрать просто сессию или несколько дней, только сутки. Из преимуществ: не нужно идти искать картинку в папке, она также автоматически копируется в буфер обмена (картинкой).")
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        imgui.TextColored(cGray, u8"Путь сохранения:")
                        imgui.TextColored(cGreen, u8"Ваш путь:\\moonloader\\config\\pixel_taxihelper\\exports")
                    end)

                    imgui.Dummy(imgui.ImVec2(0, 5))
                end

				imgui.Dummy(imgui.ImVec2(0, 2))
				
				-- РАЗДЕЛ 4: КАК РАБОТАЕТ СТАТИСТИКА
                imgui.PushStyleColor(imgui.Col.Text, textColor or imgui.ImVec4(1, 1, 1, 1))
                local openStatsHelp = imgui.CollapsingHeader(u8"КАК РАБОТАЕТ СТАТИСТИКА", headerFlags)
                imgui.PopStyleColor()

                if openStatsHelp then
                    imgui.Dummy(imgui.ImVec2(0, 3))

                    local function DrawColoredText(color, str)
                        imgui.PushStyleColor(imgui.Col.Text, color)
                        imgui.TextUnformatted(str)
                        imgui.PopStyleColor()
                    end

                    local function DrawWrappedColoredText(color, str)
                        imgui.PushStyleColor(imgui.Col.Text, color)
                        imgui.TextWrapped(str)
                        imgui.PopStyleColor()
                    end

                    -- Карточка 1: Навык таксиста и его работа в статистике
                    DrawCard("Card_Help_StatsWork", function()
                        local cYellow = yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1)
                        local cGray   = gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0)
                        local cGreen  = green1 or imgui.ImVec4(0.35, 1.0, 0.35, 1.0)

                        DrawColoredText(cYellow, u8"Навык таксиста и его работа в статистике")
                        imgui.Dummy(imgui.ImVec2(0, 4))

                        DrawWrappedColoredText(cGray, u8"Статистика в хелпере формируется за счёт вашего навыка таксиста. Навык таксиста можно повышать, делая успешные заказы и отвозя NPC-пассажиров. Чем выше уровень таксиста, тем выше ваш тариф. Максимальный уровень таксиста — 50, и разработчики сделали такую систему, что тариф на одном и том же уровне может быть у каждого больше или меньше, чем у других.")
                        imgui.Dummy(imgui.ImVec2(0, 6))

                        DrawColoredText(cYellow, u8"Как быстрее прокачать этот уровень?")
                        imgui.Dummy(imgui.ImVec2(0, 3))

                        DrawWrappedColoredText(cGray, u8"Выбор очевиден: C5 CEO единственная в своём роде — даёт x3 опыт к навыку таксиста, а остальные по 1 опыту за выполненный заказ.")
                        imgui.Dummy(imgui.ImVec2(0, 6))

						DrawWrappedColoredText(cGray, u8"Также можно купить с 1 по 12 уровень в /donate магазине игры.")
						imgui.Dummy(imgui.ImVec2(0, 3))

						DrawColoredText(cGray, u8"Стоимость 1 уровня:")
						imgui.SameLine(0, 4)
						DrawColoredText(cGreen, u8"1500 AZ")
                    end)

                    -- Карточка 2: Почему не обновляется статистика в хелпере?
                    DrawCard("Card_Help_StatsUpdate", function()
                        local cYellow = yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1)
                        local cGray   = gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0)

                        DrawColoredText(cYellow, u8"Почему не обновляется статистика в хелпере?")
                        imgui.Dummy(imgui.ImVec2(0, 4))

                        DrawWrappedColoredText(cGray, u8"Увы, к сожалению, из-за особенностей CEF достаточно тяжело автоматизировать обновление уровня, даже извлекая строчку из чата.")
                        imgui.Dummy(imgui.ImVec2(0, 6))

                        DrawWrappedColoredText(cGray, u8"Чтобы подтянуть новые данные о вашем навыке таксиста (уровень, сколько осталось опыта до повышения, ларцов за заказ), вам надо перейти по пути:")
                        imgui.Dummy(imgui.ImVec2(0, 3))

                        DrawColoredText(cYellow, u8"/mm -> Навыки персонажа -> Навыки работ -> Навык таксиста")
                    end)

                    imgui.Dummy(imgui.ImVec2(0, 5))
                end
				
				imgui.Dummy(imgui.ImVec2(0, 2))

                -- РАЗДЕЛ 5: ФИШКИ И СОВЕТЫ
				imgui.PushStyleColor(imgui.Col.Text, textColor or imgui.ImVec4(1, 1, 1, 1))
                local openTipsHelp = imgui.CollapsingHeader(u8"ФИШКИ И СОВЕТЫ", headerFlags)
                imgui.PopStyleColor()

                if openTipsHelp then
                    imgui.Dummy(imgui.ImVec2(0, 3))

                    local function DrawColoredText(color, str)
                        imgui.PushStyleColor(imgui.Col.Text, color)
                        imgui.TextUnformatted(str)
                        imgui.PopStyleColor()
                    end

                    local function DrawBonusLine(label, bonusText, extraText)
                        local cGray = gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0)
                        local cGreen = green1 or imgui.ImVec4(0.35, 1.0, 0.35, 1.0)

                        DrawColoredText(cGray, u8"- " .. label)
                        if bonusText then
                            imgui.SameLine(0, 4)
                            DrawColoredText(cGreen, bonusText)
                        end
                        if extraText then
                            imgui.SameLine(0, 4)
                            DrawColoredText(cGray, extraText)
                        end
                    end
					
					-- Карточка 1: Быстрая прокачка навыка
                    DrawCard("Card_Help_FastSkill", function()
                        local cYellow = yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1)
                        local cGray   = gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0)

                        DrawColoredText(cYellow, u8"Быстрая прокачка навыка таксиста")
                        imgui.Dummy(imgui.ImVec2(0, 4))

                        imgui.PushStyleColor(imgui.Col.Text, cGray)
                        imgui.TextWrapped(u8"Для быстрого повышения уровня таксиста и увеличения тарифа советуем использовать C5 CEO — за каждый рейс он даёт по 3 EXP к навыку.")
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        DrawColoredText(cGray, u8"Проверить свой уровень можно по пути:")
                        DrawColoredText(cYellow, u8"/mm -> Навыки персонажа -> Навыки работ -> Навык таксиста")
                    end)
					
					imgui.Dummy(imgui.ImVec2(0, 5))
					
					-- Карточка 2: Выбор транспорта
                    DrawCard("Card_Help_CarChoice", function()
                        local cYellow = yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1)
                        local cWhite  = textColor or imgui.ImVec4(1, 1, 1, 1)
                        local cGray   = gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0)
                        local cGreen  = green1 or imgui.ImVec4(0.35, 1.0, 0.35, 1.0)

                        DrawColoredText(cYellow, u8"Выбор транспорта")
                        imgui.Dummy(imgui.ImVec2(0, 4))

                        imgui.PushStyleColor(imgui.Col.Text, cGray)
                        imgui.TextWrapped(u8"Если ваш навык не менее 25-30 уровня, выбирайте GTD Prototype (Limit-3) или 12 CILINDRI качеством от 1700 (а лучше 2000). При наличии красного нитро и набора лимитки за счёт высокой скорости таксометр будет накручивать заработок намного быстрее.")
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        imgui.PushStyleColor(imgui.Col.Text, cGray)
                        imgui.TextWrapped(u8"Дополнительно на личном или арендованном авто можно установить номерную рамку с бонусом к накрутке таксометра — это ещё сильнее ускорит рост суммы в таксометре:")
                        imgui.PopStyleColor()
                        DrawColoredText(cWhite, u8"Бонус номерной рамки:")
                        imgui.SameLine(0, 4)
                        DrawColoredText(cGreen, u8"+31 к накрутке таксометра")

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        DrawColoredText(cGray, u8"Оптимальная средняя скорость:")
                        imgui.SameLine(0, 4)
                        DrawColoredText(cGreen, u8"620 км/ч")

                        DrawColoredText(cGray, u8"Ограничить скорость можно командой:")
                        imgui.SameLine(0, 5)
                        DrawColoredText(cYellow, "/limit 620")
                    end)

                    imgui.Dummy(imgui.ImVec2(0, 5))

                    -- Карточка 3: Как зарабатывать больше?
                    DrawCard("Card_Help_EarnMore", function()
                        local cYellow = yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1)
                        local cWhite  = textColor or imgui.ImVec4(1, 1, 1, 1)
                        local cGray   = gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0)
                        local cGreen  = green1 or imgui.ImVec4(0.35, 1.0, 0.35, 1.0)

                        DrawColoredText(cYellow, u8"Как зарабатывать больше?")
                        imgui.Dummy(imgui.ImVec2(0, 4))

                        imgui.PushStyleColor(imgui.Col.Text, cGray)
                        imgui.TextWrapped(u8"Для получения максимального процента к заработку соберите следующие бонусы:")
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        -- Документы и жильё
                        DrawColoredText(cWhite, u8"Документы и проживание:")
                        DrawBonusLine(u8"Грамота ветерана (на все работы):", "+5%")
                        DrawBonusLine(u8"Arizona Springs (квартира и дом):", "+30%")
                        DrawBonusLine(u8"Доп. проживание в Cosmo Village:", "+10%")

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        -- Сет
                        DrawColoredText(cWhite, u8"Сет персонажа:")
                        imgui.PushStyleColor(imgui.Col.Text, cGray)
                        imgui.TextWrapped(u8"- Скин: Влад Дракула, аксессуары: Жабка рыбак и Коса Кубостраба")
                        imgui.PopStyleColor()
                        DrawColoredText(cGray, u8"Бонус сета:")
                        imgui.SameLine(0, 4)
                        DrawColoredText(cGreen, "+75%")

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        -- Транспорт
                        DrawColoredText(cWhite, u8"Транспорт (личный или в аренду):")
                        imgui.PushStyleColor(imgui.Col.Text, cGray)
                        imgui.TextWrapped(u8"Чем выше качество транспорта, тем больше бонус. Примеры:")
                        imgui.PopStyleColor()
                        DrawBonusLine(u8"1. GTD Prototype (Limit-3):", "+537%")
                        imgui.PushStyleColor(imgui.Col.Text, cGray)
                        DrawColoredText(cGray, u8"- 2. 12 CILINDRI:")
                        imgui.SameLine(0, 4)
                        DrawColoredText(cGreen, "+425%")
                        imgui.SameLine(0, 4)
                        DrawColoredText(cGray, u8"к заработку")

                        DrawColoredText(cGray, u8"  и")
                        imgui.SameLine(0, 4)
                        DrawColoredText(cGreen, "+300%")
                        imgui.SameLine(0, 4)
                        DrawColoredText(cGray, u8"за каждого NPC-пассажира.")
                        imgui.PopStyleColor()
                        DrawBonusLine(u8"3. C5 CEO:", "+450%", u8"(и x3 опыт навыка)")

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        -- Оружие
                        DrawColoredText(cWhite, u8"Оружие в слотах:")
                        DrawBonusLine(u8"4-й слот (M4 Arctic Pulse):", "+6.5%")
                        DrawBonusLine(u8"5-й слот (SOFF Demon Core):", "+6%")
                        DrawBonusLine(u8"6-й слот (Tec-9 Golden Fleur):", "+6.5%")

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        -- Spirit Pack
                        DrawColoredText(cWhite, u8"Spirit Pack:")
                        DrawBonusLine(u8"1. Белый:", "+1%")
                        DrawBonusLine(u8"2. Жёлтый:", "+2%")
                        DrawBonusLine(u8"3. Синий:", "+3%")
                        DrawBonusLine(u8"4. Фиолетовый:", "+4%")
                        DrawBonusLine(u8"5. Розовый:", "+5%")
                        DrawBonusLine(u8"6. Красный:", "+7%")

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        -- Прочие бонусы
                        DrawColoredText(cWhite, u8"Дополнительные множители:")
                        DrawBonusLine(u8"Бонус 300 тракториста:", "+300%")
                        DrawBonusLine(u8"Личная группа (от кол-ва участников):", "+20-45%")
                        imgui.PushStyleColor(imgui.Col.Text, cGray)
                        imgui.TextWrapped(u8"- Бонус от центра занятости — случайный процент.")
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 6))

                        -- Итог
                        DrawColoredText(cWhite, u8"Итоговый бонус к заработку:")
                        imgui.SameLine(0, 5)
                        DrawColoredText(cGreen, u8"может превышать 1000%!")
                    end)

                    imgui.Dummy(imgui.ImVec2(0, 5))
                end
				
				imgui.Dummy(imgui.ImVec2(0, 2))

                -- РАЗДЕЛ 6: ОБ АВТОРЕ
                imgui.PushStyleColor(imgui.Col.Text, textColor or imgui.ImVec4(1, 1, 1, 1))
                local openAboutHelp = imgui.CollapsingHeader(u8"ОБ АВТОРЕ", headerFlags)
                imgui.PopStyleColor()

                if openAboutHelp then
                    imgui.Dummy(imgui.ImVec2(0, 3))

                    DrawCard("Card_Help_AboutAuthor", function()
                        local cYellow = yellow1 or imgui.ImVec4(1, 0.85, 0.25, 1)
                        local cWhite  = textColor or imgui.ImVec4(1, 1, 1, 1)
                        local cGray   = gray1 or imgui.ImVec4(0.75, 0.75, 0.75, 1.0)

                        imgui.PushStyleColor(imgui.Col.Text, cWhite)
                        imgui.TextUnformatted(u8"Доброго времени суток!")
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 2))

                        imgui.PushStyleColor(imgui.Col.Text, cGray)
                        imgui.TextWrapped(u8"Если вы желаете оказать поддержку автору, это можно сделать следующим образом:")
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 8))

                        local cardInnerW = imgui.GetContentRegionAvail().x
                        local btnW, btnH = 120, 26
                        local btnSpacing = 10
                        local totalBtnsW = (btnW * 2) + btnSpacing

                        imgui.SetCursorPosX(imgui.GetCursorPosX() + math.max(0, (cardInnerW - totalBtnsW) / 2))

                        if ButtonWithStyle(u8"Сайт##author_site", btnW, btnH,
                            imgui.ImVec4(215/255, 140/255, 15/255, 0.90),
                            imgui.ImVec4(245/255, 175/255, 30/255, 1.0),
                            imgui.ImVec4(175/255, 110/255, 10/255, 1.0))
                        then
                            os.execute('start "" "https://valeyevboss.github.io/nikitavaleyev.github.io/"')
                        end
                        if imgui.IsItemHovered() then
                            imgui.SetTooltip(u8"Открыть официальный сайт в браузере")
                        end

                        imgui.SameLine(0, btnSpacing)

                        if ButtonWithStyle(u8"GitHub##author_github", btnW, btnH,
                            imgui.ImVec4(50/255, 52/255, 60/255, 1.0),
                            imgui.ImVec4(65/255, 68/255, 78/255, 1.0),
                            imgui.ImVec4(40/255, 42/255, 50/255, 1.0))
                        then
                            os.execute('start "" "https://github.com/valeyevboss"')
                        end
                        if imgui.IsItemHovered() then
                            imgui.SetTooltip(u8"Открыть профиль GitHub в браузере")
                        end

                        imgui.Dummy(imgui.ImVec2(0, 8))

                        imgui.PushStyleColor(imgui.Col.Separator, separatorClr or imgui.ImVec4(0.2, 0.2, 0.2, 1.0))
                        imgui.Separator()
                        imgui.PopStyleColor()

                        imgui.Dummy(imgui.ImVec2(0, 6))

						-- Мета-информация о скрипте
                        local cPurple = imgui.ImVec4(0.68, 0.45, 1.0, 1.0)

                        local function DrawMetaRow(label, value, valColor)
                            imgui.PushStyleColor(imgui.Col.Text, cGray)
                            imgui.TextUnformatted(label)
                            imgui.PopStyleColor()
                            imgui.SameLine(0, 5)
                            imgui.PushStyleColor(imgui.Col.Text, valColor or cYellow)
                            imgui.TextUnformatted(u8(tostring(value)))
                            imgui.PopStyleColor()
                        end

                        DrawMetaRow(u8"Последнее обновление скрипта:", lastdateUpdate or "—")
                        DrawMetaRow(u8"Автор скрипта:", authorName or "ValeyevStudio")
                        DrawMetaRow(u8"Тестеры скрипта:", testersName or "—", cPurple)
                    end)

                    imgui.Dummy(imgui.ImVec2(0, 5))
                end

                imgui.PopStyleVar(2)
                imgui.PopStyleColor(3)

                imgui.EndChild()

            imgui.EndChild()
        end
		
    imgui.End()
end)

-- Окно: Редактирования цен ларцов/кейсов
imgui.OnFrame(function() return window.cratePrices[0] end, function(self)
    local resX, resY = getScreenResolution()
    imgui.SetNextWindowPos(imgui.ImVec2(resX / 2, resY / 2), imgui.Cond.FirstUseEver, imgui.ImVec2(0.5, 0.5))
    imgui.SetNextWindowSize(imgui.ImVec2(575, 530), imgui.Cond.FirstUseEver)

    local winFlags = imgui.WindowFlags.NoCollapse
        + imgui.WindowFlags.NoResize
        + imgui.WindowFlags.NoScrollbar
        + imgui.WindowFlags.NoScrollWithMouse

    if imgui.Begin(u8"Средние цены ларцов и кейсов##crate_prices_win", window.cratePrices, winFlags) then
        if #sortedCrateKeys == 0 then
            initCratePriceEditor()
        end

		-- Поиск
        local searchInputW = 245
        local hasQuery = (ffi.string(crateSearchBuf) ~= "")
        local labelText = u8"Поиск:"
        local labelGap = 10
        local labelW = imgui.CalcTextSize(labelText).x + labelGap

        local totalSearchW = labelW + searchInputW
        local winWidth = imgui.GetWindowWidth()
        local searchStartX = math.floor((winWidth - totalSearchW) * 0.5)
        local searchRowY = imgui.GetCursorPosY()
        searchResetSeq = searchResetSeq or 0

        imgui.SetCursorPos(imgui.ImVec2(searchStartX, searchRowY + 4))
        imgui.TextColored(gray1, labelText)

        imgui.SameLine(0, labelGap)
        imgui.SetCursorPosY(searchRowY)
        imgui.PushStyleVarVec2(imgui.StyleVar.FramePadding, imgui.ImVec2(10, 6))
        InputCustom(searchInputW, function()
            imgui.InputTextWithHint(u8"##crate_search_" .. searchResetSeq, u8"Введите название...", crateSearchBuf, ffi.sizeof(crateSearchBuf))
        end)
        imgui.PopStyleVar()

        if hasQuery then
            local rectMin = imgui.GetItemRectMin()
            local rectMax = imgui.GetItemRectMax()
            local clearHitW = 22
            local rightMargin = 8
            local hitMin = imgui.ImVec2(rectMax.x - rightMargin - clearHitW, rectMin.y)
            local hitMax = imgui.ImVec2(rectMax.x - rightMargin, rectMax.y)

            local clearHovered = imgui.IsMouseHoveringRect(hitMin, hitMax)
            if clearHovered and imgui.IsMouseClicked(0) then
                ffi.fill(crateSearchBuf, ffi.sizeof(crateSearchBuf), 0)
                crateSearchBuf[0] = 0
                searchResetSeq = searchResetSeq + 1
            end

            local cx = (hitMin.x + hitMax.x) * 0.5
            local cy = (hitMin.y + hitMax.y) * 0.5
            local r = 4.5
            local drawList = imgui.GetWindowDrawList()
            local xCol = clearHovered
                and imgui.ColorConvertFloat4ToU32(yellow1)
                or imgui.ColorConvertFloat4ToU32(gray1)

            drawList:AddLine(imgui.ImVec2(cx - r, cy - r), imgui.ImVec2(cx + r, cy + r), xCol, 1.6)
            drawList:AddLine(imgui.ImVec2(cx + r, cy - r), imgui.ImVec2(cx - r, cy + r), xCol, 1.6)
        end

        imgui.Dummy(imgui.ImVec2(0, 4))
        imgui.Separator()
        imgui.Dummy(imgui.ImVec2(0, 4))

        local btnH = 30
        local gapAboveBtns = 12
        local bottomPad = 16
        local winHeight = imgui.GetWindowHeight()
        local btnsY = winHeight - bottomPad - btnH
        local listStartY = imgui.GetCursorPosY()
        local listHeight = math.max(180, btnsY - gapAboveBtns - listStartY)

        -- Предварительно отбираем подходящие предметы под запрос
        local searchQuery = u8:decode(ffi.string(crateSearchBuf)):lower()
        local matchedKeys = {}
        for _, id in ipairs(sortedCrateKeys) do
            local info = crateData[id]
            if info then
                local itemNameLower = (info.name or ""):lower()
                if searchQuery == "" or itemNameLower:find(searchQuery, 1, true) then
                    table.insert(matchedKeys, id)
                end
            end
        end

        -- Список предметов
        imgui.PushStyleColor(imgui.Col.ChildBg, cardBg)
        imgui.PushStyleColor(imgui.Col.Border, borderClr)
        imgui.BeginChild("crate_prices_list", imgui.ImVec2(0, listHeight), true)
            if #matchedKeys > 0 then
                imgui.Dummy(imgui.ImVec2(0, 4))
                imgui.SameLine(20)
                imgui.TextColored(gray1, u8"Название")
                imgui.SameLine(340)
                imgui.TextColored(gray1, u8"Стоимость")

                imgui.Dummy(imgui.ImVec2(0, 4))

                for displayNum, id in ipairs(matchedKeys) do
                    local info = crateData[id]
                    local inputVal = cratePriceInputs[id]

                    imgui.PushStyleVarVec2(imgui.StyleVar.ItemSpacing, imgui.ImVec2(6, 7))

                    imgui.TextColored(gray1, string.format("%2d.", displayNum))
                    imgui.SameLine(38)
                    imgui.TextColored(textColor, u8(info.name))

                    imgui.SameLine(340)
                    InputCustom(155, function()
                        if imgui.InputInt("##price_" .. id, inputVal, 0, 0) then
                            if inputVal[0] < 0 then
                                inputVal[0] = 0
                            end
                        end
                    end)

                    imgui.PopStyleVar()
                end
            else
                local iconSize = imgui.ImVec2(124, 124)
                local notFoundText = u8"Предметы не найдены по запросу"
                local textSize = imgui.CalcTextSize(notFoundText)
                local textGap = 8
                local childW = imgui.GetWindowWidth()
                local childH = imgui.GetWindowHeight()

                local blockH = (Icons and Icons.notfound and (iconSize.y + textGap) or 0) + textSize.y
                local startY = math.floor((childH - blockH) * 0.5)

                if Icons and Icons.notfound then
                    imgui.SetCursorPosY(math.max(0, startY))
                    imgui.SetCursorPosX(math.floor((childW - iconSize.x) * 0.5))
                    imgui.Image(Icons.notfound, iconSize)
                    imgui.Dummy(imgui.ImVec2(0, textGap))
                else
                    imgui.SetCursorPosY(math.max(0, startY))
                end

                imgui.SetCursorPosX(math.floor((childW - textSize.x) * 0.5))
                imgui.TextColored(gray1, notFoundText)
            end
        imgui.EndChild()
        imgui.PopStyleColor(2)

        -- Нижняя панель кнопок взаимодействия
        local btnResetW, btnSaveW = 155, 130
        local btnSpacing = 8
        local totalBtnsW = btnResetW + btnSaveW + btnSpacing
        local startX = math.floor((winWidth - totalBtnsW) * 0.5)

        imgui.SetCursorPos(imgui.ImVec2(startX, btnsY))

        if ButtonWithStyle(u8"Сбросить по умолчанию##reset_crates", btnResetW, btnH,
            imgui.ImVec4(139/255, 0/255, 0/255, 1.0),
            imgui.ImVec4(165/255, 42/255, 42/255, 1.0),
            imgui.ImVec4(102/255, 0/255, 0/255, 1.0))
        then
            for id, defPrice in pairs(defaultCratePrices) do
                if crateData[id] then
                    crateData[id].price = defPrice
                end
                if cratePriceInputs[id] then
                    cratePriceInputs[id][0] = defPrice
                end
            end
            saveCratePrices()
            sampAddChatMessage("{FFFF00}[Pixel Taxi Helper]: {FFE55C}Цены на ларцы сброшены к стандартным значениям.", -1)
            if ovlPushM then
                ovlPushM.show("success", "Цены сброшены к стандартным!", 2)
            end
        end

        imgui.SameLine(0, btnSpacing)
		
        if ButtonWithStyle(u8"Сохранить цены##save_crates", btnSaveW, btnH,
            imgui.ImVec4(215/255, 140/255, 15/255, 0.90),
            imgui.ImVec4(245/255, 175/255, 30/255, 1.0),
            imgui.ImVec4(175/255, 110/255, 10/255, 1.0))
        then
            for id, inputVal in pairs(cratePriceInputs) do
                if crateData[id] then
                    crateData[id].price = math.max(0, math.floor(tonumber(inputVal[0]) or 0))
                end
            end
            saveCratePrices()
            sampAddChatMessage("{FFFF00}[Pixel Taxi Helper]: {35FF35}Средние цены на ларцы и кейсы сохранены!", -1)
            if ovlPushM then
                ovlPushM.show("success", "Цены на ларцы успешно сохранены!", 2)
            end
            window.cratePrices[0] = false
        end

        imgui.End()
    end
end)

-- =========================
-- Оверлеи
-- =========================

-- Оверлей уведомлений
lua_thread.create(function()
    while true do
        local dt = wait(0) or 0.016
		
        if ui.push.enabled[0] and not ovlPushM.active and #ovlPushM.queue > 0 and ovlPushM.alpha <= 0 then
            local nextMsg = table.remove(ovlPushM.queue, 1)
            ovlPushM.text = nextMsg.text
            ovlPushM.type = nextMsg.type or "info"
            ovlPushM.duration = nextMsg.duration
            ovlPushM.timer = 0
            ovlPushM.active = true

            local typeConfig = ovlPushM.types[ovlPushM.type]
            if typeConfig and typeConfig.sound and (settings.push.sound ~= false) then
                playNotificationSound(typeConfig.sound)
            end
        end

        if not ovlPushM.active or not ui.push.enabled[0] then
            ovlPushM.alpha = math.max(ovlPushM.alpha - dt * 5, 0)
        else
            ovlPushM.timer = ovlPushM.timer + dt
            ovlPushM.alpha = math.min(ovlPushM.alpha + dt * 5, 1)

            if ovlPushM.timer >= ovlPushM.duration then
                ovlPushM.active = false
            end
        end

        local posX = settings.push.pos and settings.push.pos.x or 20
        local posY = settings.push.pos and settings.push.pos.y or 20

        local renderText = ovlPushM.text
        local currentAlpha = ovlPushM.alpha

        if ovlPushM.editPos then
            currentAlpha = 1.0
            if renderText == "" then
                renderText = "Тестовое уведомление\n[y]Вы в режиме редактирования[/]"
            end
        end

        if currentAlpha > 0 and (ui.push.enabled[0] or ovlPushM.editPos) then
            local lineHeight = ovlPushM.fontSize + 8
            local textWidth, textHeight = ovlPushM.calcSize(renderText, lineHeight)
            
            local bgWidth  = textWidth + ovlPushM.padding * 2 + 6
            local bgHeight = textHeight + ovlPushM.padding * 2

            local alphaByte = math.floor(currentAlpha * 0xCC)
            local bgColor = bit.lshift(alphaByte, 24) + 0x000000

            if ovlPushM.editPos then
                local mx, my = getCursorPos()
                local mouseDown = isKeyDown(VK_LBUTTON)

                if renderDrawBoxRounded then
                    renderDrawBoxRounded(posX - 2, posY - 2, bgWidth + 4, bgHeight + 4, ovlPushM.radius, 0xFFE01C47)
                else
                    renderDrawBox(posX - 2, posY - 2, bgWidth + 4, bgHeight + 4, 0xFFE01C47)
                end

                if not ovlPushM.isDragging and mouseDown then
                    if mx >= posX and mx <= posX + bgWidth and my >= posY and my <= posY + bgHeight then
                        ovlPushM.isDragging = true
                        ovlPushM.dragOffset.x = mx - posX
                        ovlPushM.dragOffset.y = my - posY
                    end
                end

                if ovlPushM.isDragging then
                    if mouseDown then
                        settings.push.pos.x = mx - ovlPushM.dragOffset.x
                        settings.push.pos.y = my - ovlPushM.dragOffset.y
                    else
                        ovlPushM.isDragging = false
                        saveSettings()
                    end
                end

                if isKeyJustPressed(VK_ESCAPE) then
                    ovlPushM.editPos = false
                    ovlPushM.isDragging = false
                    showCursor(false)
                    if ovlPushM.hide then ovlPushM.hide() end
                    saveSettings()
                end
            end

            if renderDrawBoxRounded then
                renderDrawBoxRounded(posX, posY, bgWidth, bgHeight, ovlPushM.radius, bgColor)
            else
                renderDrawBox(posX, posY, bgWidth, bgHeight, bgColor)
            end

            local currentTypeConfig = ovlPushM.types[ovlPushM.type] or ovlPushM.types.info
            local accentAlpha = bit.lshift(math.floor(currentAlpha * 255), 24)
            local accentColor = currentTypeConfig.accentColor + accentAlpha

            if renderDrawBoxRounded then
                renderDrawBoxRounded(posX + 4, posY + 6, 3, bgHeight - 12, 2, accentColor)
            else
                renderDrawBox(posX + 4, posY + 6, 3, bgHeight - 12, accentColor)
            end

            local ty = posY + ovlPushM.padding
            for line in renderText:gmatch("[^\n]+") do
                ovlPushM.drawRichLine(posX + ovlPushM.padding + 6, ty, line, currentAlpha)
                ty = ty + lineHeight
            end
        end
    end
end)

-- Оверлей сессионной статистики заработка на такси
lua_thread.create(function()
    while true do
        if settings.taxi and settings.taxi.enabled and ((sessionActive and sessionData) or ovlTaxi.editPos) then

            local screenX, screenY = getScreenResolution()
            local posX = settings.taxi.pos and settings.taxi.pos.x or 31

            local posY
            if settings.taxi.pos and settings.taxi.pos.y and settings.taxi.pos.y ~= 0 then
                posY = settings.taxi.pos.y
            else
                posY = math.floor(screenY / 2 - 25)
            end

            -- Расчет времени
            local elapsed = (sessionStartTime and sessionStartTime > 0) and (os.time() - sessionStartTime) or (sessionDuration or 0)
            local timeText = formatTime(elapsed, "HMS")

            -- Подсчет заработка текущей сессии
            local curEarned = (sessionActive and sessionData and sessionData.currentSession) and (sessionData.currentSession.earned or 0) or 0
            local curCratesEarned = (sessionActive and sessionData and sessionData.currentSession) and (sessionData.currentSession.cratesEarned or 0) or 0
            local curTotalSession = curEarned + curCratesEarned

            local totalText = "$" .. (type(formatMoney) == "function" and formatMoney(curTotalSession) or tostring(curTotalSession))

            -- Формирование строк
            local headerText = "TAXI SESSION"
            local line1Label = "Время:"
            local line2Label = "Заработок:"

            -- Расчет ширины блока
            local w1 = renderGetFontDrawTextLength(ovlTaxi.font, line1Label) + renderGetFontDrawTextLength(ovlTaxi.font, " " .. timeText)
            local w2 = renderGetFontDrawTextLength(ovlTaxi.font, line2Label) + renderGetFontDrawTextLength(ovlTaxi.font, " " .. totalText)
            local wHeader = renderGetFontDrawTextLength(ovlTaxi.font, headerText)

            local contentWidth = math.max(w1, w2, wHeader)
            local width = contentWidth + 32 -- Запас под отступы и акцентную полосу
            local height = (ovlTaxi.lineSpacing * 2) + 22

            -- =========================================================
            -- Отрисовка фона и рамок
            -- =========================================================
            if settings.taxi.background then
                -- 1. Основной темный полупрозрачный фон (Dark Charcoal)
                renderDrawBox(posX, posY, width, height, 0xDD121215)
                
                -- 2. Тонкая внешняя золотистая рамка (Golden Amber Border)
                renderDrawBox(posX, posY, width, 1, 0x80FFC107)                     -- Верх
                renderDrawBox(posX, posY + height - 1, width, 1, 0x80FFC107)        -- Низ
                renderDrawBox(posX + width - 1, posY, 1, height, 0x80FFC107)        -- Право
                
                -- 3. Левая яркая янтарная полоса-акцент (Accent Bar)
                renderDrawBox(posX, posY, 4, height, 0xFFFFB300)
            end

            -- =========================================================
            -- Отрисовка текста
            -- =========================================================
            local startX = posX + 12
            local curY = posY + 6

            -- Заголовок блока (маленький золотистый текст)
            local goldHeaderClr = 0xFFFFA000
            renderFontDrawText(ovlTaxi.font, headerText, startX, curY, goldHeaderClr)

            curY = curY + math.floor(ovlTaxi.lineSpacing * 0.85)

            -- Строка 1: Время сессии
            renderFontDrawText(ovlTaxi.font, line1Label, startX, curY, 0xFFA0A0A0)
            local label1W = renderGetFontDrawTextLength(ovlTaxi.font, line1Label .. " ")
            renderFontDrawText(ovlTaxi.font, timeText, startX + label1W, curY, 0xFFFFFFFF)

            curY = curY + ovlTaxi.lineSpacing

            -- Строка 2: Заработок
            renderFontDrawText(ovlTaxi.font, line2Label, startX, curY, 0xFFA0A0A0)
            local label2W = renderGetFontDrawTextLength(ovlTaxi.font, line2Label .. " ")
            local greenColor = (ovlTaxi.colors and ovlTaxi.colors.money) or 0xFF35FF35
            renderFontDrawText(ovlTaxi.font, totalText, startX + label2W, curY, greenColor)

            -- =========================================================
            -- Режим редактирования позиции (ESC для выхода)
            -- =========================================================
            if ovlTaxi.editPos then
                local mx, my = getCursorPos()
                local mouseDown = isKeyDown(VK_LBUTTON)

                -- Полупрозрачная подсветка режима перемещения
                renderDrawBox(posX, posY, width, height, 0x60FF9800)
                if type(drawAnimatedBorder) == "function" then
                    drawAnimatedBorder(posX, posY, width, height, 2)
                end

                if not ovlTaxi.isDragging and mouseDown then
                    if mx >= posX and mx <= posX + width and my >= posY and my <= posY + height then
                        ovlTaxi.isDragging = true
                        ovlTaxi.dragOffset.x = mx - posX
                        ovlTaxi.dragOffset.y = my - posY
                    end
                end

                if ovlTaxi.isDragging then
                    if mouseDown then
                        settings.taxi.pos.x = mx - ovlTaxi.dragOffset.x
                        settings.taxi.pos.y = my - ovlTaxi.dragOffset.y
                    else
                        ovlTaxi.isDragging = false
                    end
                end

                if isKeyJustPressed(VK_ESCAPE) then
                    ovlTaxi.editPos = false
                    ovlTaxi.isDragging = false
                    showCursor(false)
                    if ovlPushM and ovlPushM.hide then 
                        ovlPushM.hide() 
                    end
                    saveSettings()
                end
            end
        end
        wait(0)
    end
end)

-- =========================
-- Основной цикл и доп
-- =========================

-- Основной цикл
function main()
    repeat wait(0) until isSampAvailable()
	local result, id = sampGetPlayerIdByCharHandle(PLAYER_PED)
	-- Получаем никнейм
	if result then
		nickname = sampGetPlayerNickname(id)
	end
	
	-- Регистрируем команду
	sampRegisterChatCommand("tmenu", cmd_tmenu)
	sampRegisterChatCommand("tcprice", cmd_tcprice)
	sampRegisterChatCommand("tstart", cmd_tstart)
    sampRegisterChatCommand("tend", cmd_tend)
	
	-- Загрузка данных из файлов конфигурации
	loadStats()
	loadSession()
	loadSettings()
	loadCratePrices()

    while true do
        wait(0)
		
		-- Быстрое использование домкрата
		local domkratKey = settings.hotkeys.domkrat
		if domkratKey and domkratKey ~= 0 and wasKeyPressed(domkratKey) and not sampIsChatInputActive() and not sampIsDialogActive() then
			if not isCharInAnyCar(PLAYER_PED) then
				ovlPushM.show("error", "Домкрат можно использовать только в транспорте!", 2)
			else
				waitingDomkratResult = true
				sampSendChat("/domkrat")

				-- Сбрасываем ожидание через 2 сек, если ответ от сервера не пришёл
				lua_thread.create(function()
					wait(2000)
					if waitingDomkratResult then
						ovlPushM.show("warning", "Похоже у вас отсутствует домкрат!", 2)
						waitingDomkratResult = false
					end
				end)
			end
		end
		
        -- Если скрипт ожидает нажатия клавиши для её смены
        if waitingKeyInputType then
            for k = 0, 255 do
                if k ~= 0x10 and k ~= 0x11 and k ~= 0x12 and 
                   k ~= 0xA0 and k ~= 0xA1 and k ~= 0xA2 and k ~= 0xA3 and k ~= 0xA4 and k ~= 0xA5 then
                    
                    if wasKeyPressed(k) then
                        local newKey = (k == 0x1B) and 0 or k -- Esc снимает клавишу (ставит 0)

                        if type(waitingKeyInputType) == "string" and settings.hotkeys[waitingKeyInputType] ~= nil then
                            settings.hotkeys[waitingKeyInputType] = newKey
                            saveSettings()
                            sampAddChatMessage("{FFFF00}[Pixel Taxi Helper]: {35FF35}Клавиша успешно обновлена!", -1)
                            waitingKeyInputType = nil
                            ovlPushM.hide()
                        end
                        break
                    end
                end
            end
        else
            -- Автоматическая проверка открытия окон по горячим клавишам
            for windowName, targetKey in pairs(settings.hotkeys) do
                if targetKey and targetKey ~= 0 and wasKeyPressed(targetKey) then
                    if window[windowName] then
                        window[windowName][0] = not window[windowName][0]
                    end
                end
            end
        end
    end
end

-- =========================
-- Сообщение при запуске
-- =========================
lua_thread.create(function()
    wait(5000)
    sampAddChatMessage("{FFFF00}[Pixel Taxi Helper]: {FFFFFF}Автор скрипта: {FFD700} KKimchosu", -1)
    sampAddChatMessage(string.format("{FFFF00}[Pixel Taxi Helper]: {FFFFFF}Скрипт загружен! %s - меню.", keyToName(settings.hotkeys.mainMenu)), -1)
	sampAddChatMessage("{FFFF00}[Pixel Taxi Helper]: {FFFFFF}Альтернативный способ открытия меню доступен по команде /tmenu.", -1)
end)