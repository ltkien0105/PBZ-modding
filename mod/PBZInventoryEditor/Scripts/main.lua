local Inventory = require("inventory")
local Config = require("config")
local View = require("catalog-view")
local State = { ui = nil, rows = {}, filtered = {}, page = 1, selected = nil, showReadOnly = false,
    unownedOnly = false, advanced = false, owned = {}, locks = {}, tab = "items", quantityMode = "add", itemCategory = "upgrade" }
local VERSION = "1.7.0"
local GRID_INSET = 2
local gearIconFrames = require("accessory-frames")
local gearIconSamplingFailed = false
local Color = {
    background = { R = 0.025, G = 0.03, B = 0.027, A = 0.99 },
    surface = { R = 0.13, G = 0.15, B = 0.13, A = 1 },
    selected = { R = 0.48, G = 0.34, B = 0.13, A = 1 },
    modeSelected = { R = 0.34, G = 0.22, B = 0.07, A = 1 },
    modeOutline = { R = 0.93, G = 0.70, B = 0.32, A = 1 },
    text = { R = 0.94, G = 0.93, B = 0.86, A = 1 },
    muted = { R = 0.70, G = 0.72, B = 0.66, A = 1 },
    tabAccent = { R = 0.36, G = 0.83, B = 0.92, A = 1 },
    locked = { R = 0.86, G = 0.36, B = 0.26, A = 1 },
    input = { R = 0.012, G = 0.017, B = 0.014, A = 1 },
    inputText = { R = 1, G = 1, B = 0.96, A = 1 },
    placeholder = { R = 0.58, G = 0.63, B = 0.59, A = 1 },
}
local Words = {
    en = {
        help = "Hover to see a name. Click an icon to enter the quantity.",
        detailHelp = "Enter a positive amount to add, then press Enter once.",
        search = "Search in your game language, or by item ID",
        showReadOnly = "Show read-only items",
        unownedOnly = "Only unowned", progress = "Owned %d/%d",
        settings = "Advanced Settings", advanced = "Fix extra copies",
        advancedHelp = "Shows Reset to 1 on books, pages, letters and Memory Flowers you own more than once.",
        fixCount = "Reset to 1", saveReminder = "Save the game to keep the change.",
        fixAll = "Reset all", confirm = "Confirm", cancel = "Cancel", fixAllTitle = "Items to reset to 1 (%d)", fixAllCount = "%d items have extra copies.",
        fixAllNone = "No item has extra copies.", fixAllDone = "Reset %d items.", fixAllFailed = "Stopped at %s after %d items. Check the log.",
        fixCountHelp = "This item normally exists once. Reset to 1 removes the extra copies; it does not take back stats that already stacked.",
        choose = "Select an item", owned = "Owned", quantity = "Quantity to add",
        modeAdd = "Add", modeSet = "Set quantity", target = "Final quantity (0 or more)", setAction = "Set · Enter",
        unlock = "Unlock · Enter", outfitHelp = "Save the game after unlocking, or the outfit is lost when you load a save. Once saved, every save slot on this account has it.",
        claim = "Claim · Enter", alreadyOwned = "Already owned", unowned = "Not owned",
        level = "Weapon level", levelFailed = "Weapon claimed. Could not confirm the requested level.",
        duplicate = "Claim duplicate · Enter", duplicateHelp = "Each duplicate raises the level limit by 5, regardless of NG+ cycle.",
        duplicateStatus = "+%d · Level limit %d → %d", duplicateLimit = "Duplicate level limit reached.",
        accessoryDuplicateHelp = "Each duplicate raises the refine limit by 1, regardless of NG+ cycle (up to +6, game data permitting).",
        accessoryDuplicateLimit = "Refine limit from duplicates reached.",
        accessoryLevel = "Polish Lv.%d",
        revert = "Revert · Enter",
        revertConfirm = "Confirm revert · Enter",
        revertConfirmHelp = "Click Confirm revert again to apply; selecting another item cancels. If the accessory is equipped, re-equip it afterwards to refresh its effect.",
        revertHelp = "Reverts this accessory to polish level 0 and refunds the Dust and materials it consumed.",
        revertInitial = "This accessory is already at polish level 0.",
        revertUnavailable = "The polish cost data for this accessory is unavailable; nothing was changed.",
        revertPrompt = "Revert %s from polish Lv.%d to 0 and refund %s. Click Confirm revert again to apply.",
        revertPending = "Checking the refund…",
        revertDone = "Reverted · polish Lv.%d → 0 · %s",
        revertMismatch = "Revert applied, but the refund check did not match: %s. Do not revert again.",
        starterWeapon = "This weapon is available from the start.",
        soulPreview = "Soul Temper %s (requires owning the base weapon).",
        temper = "Soul Temper · Enter", tempered = "Soul Temper confirmed",
        tabs = { items = "Items", weapon = "Main Weapon", shaqi = "Phantom", accessory = "Accessories", medicine = "Medicine", outfit = "Outfits" },
        itemTabs = { upgrade = "Upgrade Materials", soul = "Soul Materials", book = "Books",
            flower = "Memory Flowers", other = "Other Items" },
        add = "Add · Enter", close = "Close", previous = "Previous", next = "Next", back = "Back to items",
        none = "No items match this search and visibility filter.",
        readOnly = "Read-only mode: adding is disabled.", added = "Added", pending = "Checking the new quantity…",
        special = "This item type is currently read-only.", language = "Game language",
        unsafe = "Quest/progression items can affect story state.",
        storyHelp = "Claims one copy through the game's pickup screen. Close that screen normally so the game applies the story tag.",
        storyBusy = "Wait until the previous story item finishes.",
        story = {
            unsupported = "This item type is currently read-only.", owned = "Already owned.",
            world = "This item starts a quest where it is found. Pick it up in the world.",
            flow = "This item carries its own story sequence. Pick it up in the world.",
            book = "Obtain the book first.",
            petals = "Claim its petals instead; the game composes the flower and applies its effect.",
        },
    },
    vi = {
        help = "Rê chuột để xem tên. Nhấp icon để nhập số lượng.",
        detailHelp = "Nhập số lượng muốn cộng, rồi nhấn Enter một lần.",
        search = "Tìm bằng ngôn ngữ game hoặc ID vật phẩm",
        showReadOnly = "Hiện vật phẩm chỉ xem",
        unownedOnly = "Chỉ hiện chưa sở hữu", progress = "Đã có %d/%d",
        settings = "Cài đặt nâng cao", advanced = "Sửa số lượng dư",
        advancedHelp = "Hiện nút Sửa về 1 ở sách, trang, thư và Hoa Ký Ức đang có nhiều hơn 1.",
        fixCount = "Sửa về 1", saveReminder = "Hãy lưu game để giữ thay đổi.",
        fixAll = "Sửa tất cả", confirm = "Xác nhận", cancel = "Hủy", fixAllTitle = "Các món sẽ được sửa về 1 (%d)", fixAllCount = "Đang có %d món bị dư.",
        fixAllNone = "Không có món nào bị dư.", fixAllDone = "Đã sửa %d món.", fixAllFailed = "Dừng ở %s sau khi sửa %d món. Hãy xem log.",
        fixCountHelp = "Vật phẩm này bình thường chỉ có 1. Sửa về 1 sẽ bỏ các bản dư, nhưng không trừ lại chỉ số đã bị cộng dồn.",
        choose = "Chọn một vật phẩm", owned = "Đang có", quantity = "Số lượng muốn thêm",
        modeAdd = "Thêm", modeSet = "Đặt số lượng", target = "Số lượng sau khi đặt (từ 0)", setAction = "Đặt · Enter",
        unlock = "Mở khoá · Enter", outfitHelp = "Hãy lưu game sau khi mở khoá, nếu không sẽ mất khi tải save. Sau khi lưu, mọi slot save của tài khoản đều có.",
        claim = "Nhận · Enter", alreadyOwned = "Đã sở hữu", unowned = "Chưa sở hữu",
        level = "Cấp vũ khí", levelFailed = "Đã nhận vũ khí. Chưa xác nhận được cấp yêu cầu.",
        duplicate = "Nhận bản sao · Enter", duplicateHelp = "Mỗi bản sao tăng trần 5 cấp, không cần thêm lượt luân hồi.",
        duplicateStatus = "+%d · Trần cấp %d → %d", duplicateLimit = "Đã đạt trần cấp từ bản sao.",
        accessoryDuplicateHelp = "Mỗi bản sao tăng trần cấp phụ kiện thêm 1, không cần thêm lượt luân hồi (tối đa +6, tùy dữ liệu game).",
        accessoryDuplicateLimit = "Đã đạt trần cấp từ bản sao.",
        accessoryLevel = "Cấp mài %d",
        revert = "Hoàn tác · Enter",
        revertConfirm = "Xác nhận hoàn tác · Enter",
        revertConfirmHelp = "Nhấn Xác nhận hoàn tác lần nữa để thực hiện; đổi vật phẩm sẽ hủy. Nếu đang trang bị, hãy trang bị lại để làm mới hiệu ứng.",
        revertHelp = "Đưa phụ kiện về cấp mài 0 và hoàn lại Bụi cùng nguyên liệu đã dùng.",
        revertInitial = "Phụ kiện này đã ở cấp mài 0.",
        revertUnavailable = "Không đọc được chi phí mài của phụ kiện; chưa thay đổi gì.",
        revertPrompt = "Hoàn tác %s từ cấp mài %d về 0 và hoàn lại %s. Nhấn Xác nhận hoàn tác lần nữa.",
        revertPending = "Đang kiểm tra hoàn trả…",
        revertDone = "Đã hoàn tác · cấp mài %d → 0 · %s",
        revertMismatch = "Đã hoàn tác nhưng kiểm tra hoàn trả không khớp: %s. Không hoàn tác lại.",
        starterWeapon = "Vũ khí có sẵn từ đầu game.",
        soulPreview = "Luyện Hồn cho %s. Cần sở hữu vũ khí gốc.",
        temper = "Luyện Hồn · Enter", tempered = "Đã Luyện Hồn",
        tabs = { items = "Vật phẩm", weapon = "Vũ khí chính", shaqi = "Phantom", accessory = "Phụ kiện", medicine = "Bí dược", outfit = "Trang phục" },
        itemTabs = { upgrade = "Nguyên liệu nâng cấp", soul = "Nguyên liệu Luyện Hồn", book = "Sách",
            flower = "Hoa Ký Ức", other = "Vật phẩm khác" },
        add = "Thêm · Enter", close = "Đóng", previous = "Trước", next = "Sau", back = "Quay lại vật phẩm",
        none = "Không có vật phẩm khớp tìm kiếm và bộ lọc hiển thị.",
        readOnly = "Chế độ chỉ đọc: chưa thể thêm vật phẩm.", added = "Đã thêm", pending = "Đang kiểm tra số lượng mới…",
        special = "Loại vật phẩm này hiện chỉ xem được.", language = "Ngôn ngữ game",
        unsafe = "Vật phẩm nhiệm vụ/tiến trình có thể ảnh hưởng cốt truyện.",
        storyHelp = "Nhận một bản qua màn nhặt đồ của game. Đóng màn đó như bình thường để game ghi nhận tag cốt truyện.",
        storyBusy = "Chờ vật phẩm cốt truyện trước xử lý xong.",
        story = {
            unsupported = "Loại vật phẩm này hiện chỉ xem được.", owned = "Đã sở hữu.",
            world = "Vật phẩm này mở nhiệm vụ tại nơi nhặt. Hãy nhặt trong game.",
            flow = "Vật phẩm này có diễn biến cốt truyện riêng. Hãy nhặt trong game.",
            book = "Cần có sách trước.",
            petals = "Hãy nhận các cánh hoa; game sẽ tự ghép hoa và áp hiệu ứng.",
        },
    },
    zh = {
        help = "悬停查看名称，点击图标输入数量。",
        detailHelp = "输入要增加的正整数数量，然后按一次 Enter。",
        search = "按游戏语言搜索名称，或输入物品 ID",
        showReadOnly = "显示只读物品",
        unownedOnly = "仅显示未拥有", progress = "已拥有 %d/%d",
        settings = "高级设置", advanced = "修正多余数量",
        advancedHelp = "书籍、书页、信件和记忆之花多于 1 个时，显示「修正为 1」。",
        fixCount = "修正为 1", saveReminder = "请保存游戏以保留更改。",
        fixAll = "全部修正", confirm = "确认", cancel = "取消", fixAllTitle = "将修正为 1 的物品（%d）", fixAllCount = "有 %d 件物品数量多余。",
        fixAllNone = "没有数量多余的物品。", fixAllDone = "已修正 %d 件物品。", fixAllFailed = "在「%s」处停止，已修正 %d 件。请查看日志。",
        fixCountHelp = "此物品通常只有 1 个。修正为 1 会移除多余数量，但不会扣回已叠加的属性。",
        choose = "选择物品", owned = "已拥有", quantity = "增加数量",
        modeAdd = "增加", modeSet = "设置数量", target = "最终数量（可为 0）", setAction = "设置 · Enter",
        unlock = "解锁 · Enter", outfitHelp = "解锁后请保存游戏，否则读取存档时会丢失。保存后，账号的所有存档位都会拥有该外观。",
        claim = "领取 · Enter", alreadyOwned = "已拥有", unowned = "未拥有",
        level = "武器等级", levelFailed = "已领取武器，但无法确认目标等级。",
        duplicate = "领取副本 · Enter", duplicateHelp = "每份副本提升等级上限 5 级，不受轮回次数限制。",
        duplicateStatus = "+%d · 等级上限 %d → %d", duplicateLimit = "已达副本等级上限。",
        accessoryDuplicateHelp = "每份副本提升打磨上限 1 级，不受轮回次数限制（最多 +6，视游戏数据）。",
        accessoryDuplicateLimit = "已达副本打磨上限。",
        accessoryLevel = "打磨等级 %d",
        revert = "回退 · Enter",
        revertConfirm = "确认回退 · Enter",
        revertConfirmHelp = "再次点击「确认回退」才会执行；切换物品即取消。如已装备，回退后请重新装备以刷新效果。",
        revertHelp = "把该饰品回退到打磨 0 级，并按游戏消耗返还意识尘埃与打磨材料。",
        revertInitial = "该饰品已是打磨 0 级。",
        revertUnavailable = "无法读取该饰品的打磨消耗，未做任何修改。",
        revertPrompt = "将「%s」从打磨 Lv.%d 回退到 0 级，返还 %s。再次点击「确认回退」执行。",
        revertPending = "正在核对返还…",
        revertDone = "回退完成 · 打磨 Lv.%d → 0 · %s",
        revertMismatch = "回退已执行，但返还核对不一致：%s。请勿重复回退。",
        starterWeapon = "此武器在游戏开始时已提供。",
        soulPreview = "铸魂 %s。需要拥有原武器。",
        temper = "铸魂 · Enter", tempered = "已确认铸魂",
        tabs = { items = "物品", weapon = "主武器", shaqi = "煞气武器", accessory = "饰品", medicine = "秘药", outfit = "外观" },
        itemTabs = { upgrade = "强化材料", soul = "铸魂素材", book = "书籍",
            flower = "记忆之花", other = "其他物品" },
        add = "添加 · Enter", close = "关闭", previous = "上一页", next = "下一页", back = "返回物品列表",
        none = "没有符合搜索和显示条件的物品。",
        readOnly = "只读模式：无法添加物品。", added = "已添加", pending = "正在核对新数量…",
        special = "此物品类型目前仅支持查看。", language = "游戏语言",
        unsafe = "任务或成长物品可能影响剧情进度。",
        storyHelp = "通过游戏的拾取界面领取一份。请正常关闭该界面，游戏会记录剧情标签。",
        storyBusy = "请等待上一个剧情物品处理完成。",
        story = {
            unsupported = "此物品类型目前仅支持查看。", owned = "已拥有。",
            world = "此物品会在拾取地点开启任务，请在游戏中拾取。",
            flow = "此物品带有独立剧情流程，请在游戏中拾取。",
            book = "请先获得该书。",
            petals = "请领取花瓣，游戏会自动合成记忆之花并生效。",
        },
    },
}
local render, filterRows, selectItem, addSelected, closeMenu, backToSearch, refreshLabels, revertSelected, fixSelected, showSettings, refreshFixAll, previewFixAll, fixAll
local function log(value) print("[PBZInventoryEditor] " .. tostring(value) .. "\n") end
local function words() return Words[View.editorLanguage(State.language)] end
local function object(path)
    local result = StaticFindObject(path)
    assert(Inventory.valid(result), "Required object is unavailable: " .. path)
    return result
end
local function text(widget, value) widget:SetText(FText(value)) end
local function message(value)
    if value ~= "" then log(value) end
    if State.ui and Inventory.valid(State.ui.status) then
        text(State.ui.status, value)
        State.ui.status:SetVisibility(value == "" and 1 or 3)
    end
end
local function fail(reason) log("ERROR: " .. tostring(reason)); closeMenu() end
local function catalogName(id)
    for _, row in ipairs(State.rows) do
        if row.id == id then return row.name end
    end
    return id
end
local function dustName()
    for _, row in ipairs(State.rows) do
        if row.kind == "dust" then return row.name end
    end
    return "Remnant Dust"
end
local function refundText(plan)
    local parts = {}
    if plan.dust > 0 then parts[#parts + 1] = string.format("%s ×%d", dustName(), plan.dust) end
    local materials = {}
    for id, count in pairs(plan.items) do
        materials[#materials + 1] = string.format("%s ×%d", catalogName(id), count)
    end
    table.sort(materials)
    for _, entry in ipairs(materials) do parts[#parts + 1] = entry end
    return table.concat(parts, ", ")
end

closeMenu = function()
    local ui = State.ui
    State.ui, State.context, State.selected = nil, nil, nil
    State.rows, State.filtered = {}, {}
    if not ui then return end
    if ui.timer then
        local ok, cancelled = pcall(CancelDelayedAction, ui.timer)
        if not ok or not cancelled then log("Refresh cancellation: " .. tostring(cancelled)) end
    end
    local removed, removeError = pcall(function()
        if Inventory.valid(ui.widget) then ui.widget:RemoveFromParent() end
    end)
    local restored, inputError = pcall(function()
        if Inventory.valid(ui.controller) then
            object("/Script/UMG.Default__WidgetBlueprintLibrary"):SetInputMode_GameOnly(ui.controller, true)
        end
    end)
    local cursor, cursorError = pcall(function()
        if Inventory.valid(ui.controller) then ui.controller.bShowMouseCursor = ui.oldCursor end
    end)
    if not removed then log(removeError) end
    if not restored then log(inputError) end
    if not cursor then log(cursorError) end
    log("Menu closed; refresh timer cancelled.")
end

local function construct(outer, name)
    local result = StaticConstructObject(object("/Script/UMG." .. name), outer)
    assert(Inventory.valid(result), "Cannot construct " .. name)
    return result
end

local function makeUI(context)
    local library = object("/Script/UMG.Default__WidgetBlueprintLibrary")
    local widget = library:Create(context.controller, object("/Script/ProjectPBZ.PBZCommonUserWidget"), context.controller)
    assert(Inventory.valid(widget), "Cannot create the native menu host.")
    local ui = { widget = widget, controller = context.controller, oldCursor = context.controller.bShowMouseCursor,
        fixedActions = {}, rowActions = {}, cards = {},
        hints = {}, busy = false, screen = "browse" }
    State.ui = ui
    local tree = widget.WidgetTree
    if not Inventory.valid(tree) then tree = construct(widget, "WidgetTree"); widget.WidgetTree = tree end
    ui.tree = tree
    local layout = object("/Script/UMG.Default__WidgetLayoutLibrary")
    local viewport = layout:GetViewportSize(context.controller)
    local scale = layout:GetViewportScale(context.controller)
    assert(scale > 0, "Invalid viewport scale.")
    local width = math.max(580, math.min(1160, viewport.X / scale - 32))
    local height = math.max(420, math.min(790, viewport.Y / scale - 32))
    local cellSize, iconSize = 80, 76
    local columns = math.max(1, math.floor((width - 48) / cellSize))
    local rows = math.max(1, math.floor((height - 300) / cellSize))
    ui.pageSize = columns * rows
    local gearWidth, gearHeight = 144, 144
    local gearColumns = math.max(1, math.floor((width - 48) / gearWidth))
    ui.standardGrid = { width = cellSize, height = cellSize, icon = iconSize, columns = columns, pageSize = ui.pageSize }
    ui.gearGrid = { width = gearWidth, height = gearHeight, icon = 140, columns = gearColumns,
        pageSize = gearColumns * math.max(1, math.floor((height - 300) / gearHeight)) }
    local function sized(child, w, h, center)
        local box = construct(tree, "SizeBox")
        if w then box:SetWidthOverride(w) end
        if h then box:SetHeightOverride(h) end
        local slot = box:AddChild(child)
        if center then slot:SetVerticalAlignment(2) end
        return box
    end
    local function attach(parent, child, fill)
        local slot = parent:AddChild(child)
        assert(Inventory.valid(slot), "Cannot attach a control.")
        slot:SetPadding({ Left = 4, Top = 4, Right = 4, Bottom = 4 })
        if fill then slot:SetSize({ Value = 1, SizeRule = 1 }) end
        return slot
    end
    local function label(parent, value, size, muted)
        local item = construct(tree, "TextBlock")
        text(item, value); item:SetAutoWrapText(true); item:SetVisibility(3)
        item:SetColorAndOpacity({ SpecifiedColor = muted and Color.muted or Color.text, ColorUseRule = 0 })
        local font = item.Font; font.Size = size or 17; item:SetFont(font)
        if parent then attach(parent, item) end
        return item
    end
    local function button(parent, title, action, w, h, fontSize, outlined)
        local control = construct(tree, "Button")
        control:SetBackgroundColor(Color.surface)
        local caption = label(nil, title, fontSize or 17)
        caption:SetAutoWrapText(false); caption:SetJustification(1)
        local contentSlot = control:AddChild(caption)
        contentSlot:SetHorizontalAlignment(0); contentSlot:SetVerticalAlignment(2)
        local border
        if outlined then
            border = construct(tree, "Border")
            border:SetPadding({ Left = 2, Top = 2, Right = 2, Bottom = 2 })
            border:AddChild(control)
        end
        local box = sized(border or control, w, h or 42)
        attach(parent, box)
        ui.fixedActions[#ui.fixedActions + 1] = { button = control, action = action, screen = ui.buildScreen }
        return control, caption, box, border
    end
    local function clearButtonStyle(control)
        local style = control.WidgetStyle
        for _, state in ipairs({ "Normal", "Hovered", "Pressed", "Disabled" }) do style[state].DrawAs = 0 end
        style.NormalPadding = { Left = 0, Top = 0, Right = 0, Bottom = 0 }
        style.PressedPadding = { Left = 0, Top = 0, Right = 0, Bottom = 0 }
        control:SetStyle(style)
    end
    -- UMG has no switch control: a rounded track and a knob that moves right when on. The whole row is clickable.
    local function switchRow(parent, title, on, action)
        local control = construct(tree, "Button")
        clearButtonStyle(control)
        local row = construct(tree, "HorizontalBox")
        local caption = label(nil, title, 17)
        local captionSlot = attach(row, caption, true); captionSlot:SetVerticalAlignment(2)
        local function pill()
            local image = construct(tree, "Image"); image:SetVisibility(3)
            local brush = image.Brush
            brush.DrawAs = 4 -- RoundedBox
            brush.OutlineSettings.RoundingType = 1 -- HalfHeightRadius
            return image
        end
        local layers = construct(tree, "Overlay")
        local track, knob = pill(), pill()
        local trackSlot = layers:AddChild(track)
        trackSlot:SetHorizontalAlignment(0); trackSlot:SetVerticalAlignment(0)
        local knobSlot = layers:AddChild(sized(knob, 18, 18))
        knobSlot:SetPadding({ Left = 4, Top = 0, Right = 4, Bottom = 0 }); knobSlot:SetVerticalAlignment(2)
        local switchSlot = attach(row, sized(layers, 48, 26)); switchSlot:SetVerticalAlignment(2)
        local contentSlot = control:AddChild(row)
        contentSlot:SetHorizontalAlignment(0); contentSlot:SetVerticalAlignment(2)
        attach(parent, sized(control, nil, 44))
        ui.fixedActions[#ui.fixedActions + 1] = { button = control, action = action, screen = "settings" }
        local function show(value)
            track:SetColorAndOpacity(value and Color.tabAccent or Color.surface)
            knob:SetColorAndOpacity(value and Color.background or Color.muted)
            knobSlot:SetHorizontalAlignment(value and 3 or 1)
        end
        show(on)
        return caption, show
    end
    local function pagerArrow(parent, direction, action)
        local control = construct(tree, "Button")
        clearButtonStyle(control)
        local canvas = construct(tree, "CanvasPanel")
        canvas:SetVisibility(3)
        -- Two strokes form a 20-unit chevron, independent of font baselines.
        for index, y in ipairs({ 6, 14 }) do
            local stroke = construct(tree, "Image")
            stroke:SetColorAndOpacity(Color.text); stroke:SetVisibility(3)
            stroke:SetRenderTransformPivot({ X = 0.5, Y = 0.5 })
            stroke:SetRenderTransformAngle((index == 1 and 45 or -45) * direction)
            local slot = canvas:AddChildToCanvas(stroke)
            slot:SetSize({ X = math.sqrt(128), Y = 2.5 })
            slot:SetPosition({ X = 10 - math.sqrt(128) / 2, Y = y - 1.25 })
        end
        local slot = control:AddChild(sized(canvas, 20, 20))
        slot:SetHorizontalAlignment(2); slot:SetVerticalAlignment(2)
        local outer = attach(parent, sized(control, 44, 36))
        outer:SetVerticalAlignment(2)
        ui.fixedActions[#ui.fixedActions + 1] = { button = control, action = action, screen = "browse" }
        return control
    end
    local function input(parent, hint, initial)
        local field = construct(tree, "EditableTextBox")
        field.ClearKeyboardFocusOnCommit = false
        field.SelectAllTextWhenFocused = true
        -- Set every foreground state before Slate construction, including focused text.
        local style = field.WidgetStyle
        for _, key in ipairs({ "ForegroundColor", "FocusedForegroundColor", "ReadOnlyForegroundColor" }) do
            style[key] = { SpecifiedColor = Color.inputText, ColorUseRule = 0 }
        end
        style.BackgroundColor = { SpecifiedColor = Color.input, ColorUseRule = 0 }
        style.Textstyle.ColorAndOpacity = { SpecifiedColor = Color.inputText, ColorUseRule = 0 }
        style.Textstyle.Font.Size = 20
        for _, key in ipairs({ "BackgroundImageNormal", "BackgroundImageHovered", "BackgroundImageFocused", "BackgroundImageReadOnly" }) do
            style[key].TintColor = { SpecifiedColor = Color.input, ColorUseRule = 0 }
        end
        field:SetForegroundColor(Color.inputText)
        field:SetHintText(FText("")); text(field, initial or "")
        -- A separate hit-test-invisible label gives the hint its own readable color.
        local overlay = construct(tree, "Overlay")
        local fieldSlot = overlay:AddChild(field)
        fieldSlot:SetHorizontalAlignment(0); fieldSlot:SetVerticalAlignment(0)
        local placeholder = label(nil, hint, 18)
        placeholder:SetAutoWrapText(false)
        placeholder:SetColorAndOpacity({ SpecifiedColor = Color.placeholder, ColorUseRule = 0 })
        local slot = overlay:AddChild(placeholder)
        slot:SetPadding({ Left = 12, Top = 0, Right = 12, Bottom = 0 })
        slot:SetHorizontalAlignment(0); slot:SetVerticalAlignment(2)
        placeholder:SetVisibility(initial and initial ~= "" and 1 or 3)
        local box = sized(overlay, nil, 48)
        attach(parent, box)
        ui.hints[#ui.hints + 1] = { field = field, label = placeholder }
        return field, placeholder, box
    end
    local border = construct(tree, "Border")
    border:SetPadding({ Left = 0, Top = 0, Right = 0, Bottom = 0 }); border:SetBrushColor(Color.background)
    tree.RootWidget = border
    -- The settings dialog is a second layer above the menu.
    local rootLayers = construct(tree, "Overlay"); border:AddChild(rootLayers)
    local column = construct(tree, "VerticalBox")
    local columnSlot = rootLayers:AddChild(column)
    columnSlot:SetPadding({ Left = 12, Top = 12, Right = 12, Bottom = 12 })
    columnSlot:SetHorizontalAlignment(0); columnSlot:SetVerticalAlignment(0)
    local header = construct(tree, "HorizontalBox"); attach(column, header)
    attach(header, label(nil, "PBZ Inventory Editor · " .. VERSION, 22), true)
    ui.settings, ui.settingsLabel = button(header, words().settings, function() showSettings("settings") end, 200)
    ui.close, ui.closeLabel = button(header, words().close .. " · " .. Config.open_key, closeMenu, 160)
    ui.help = label(column, words().help, 16, true)
    ui.browse = construct(tree, "VerticalBox"); attach(column, ui.browse, true)
    ui.buildScreen = "browse"
    local tabBar = construct(tree, "HorizontalBox")
    attach(ui.browse, tabBar)
    ui.tabs = {}
    for _, tab in ipairs({ "items", "weapon", "shaqi", "accessory", "medicine", "outfit" }) do
        local control = construct(tree, "Button")
        clearButtonStyle(control)
        local content = construct(tree, "VerticalBox")
        local caption = label(nil, words().tabs[tab], 17)
        caption:SetAutoWrapText(false); caption:SetJustification(1)
        content:AddChild(caption)
        local underline = construct(tree, "Image")
        underline:SetColorAndOpacity(Color.tabAccent)
        content:AddChild(sized(underline, 62, 2)):SetHorizontalAlignment(2)
        local slot = control:AddChild(content)
        slot:SetHorizontalAlignment(0); slot:SetVerticalAlignment(2)
        local tabSlot = attach(tabBar, sized(control, nil, 36))
        tabSlot:SetPadding({ Left = 8, Top = 4, Right = 12, Bottom = 4 })
        ui.tabs[tab] = { caption = caption, underline = underline }
        ui.fixedActions[#ui.fixedActions + 1] = { button = control, screen = "browse", action = function()
            if State.tab == tab then return end
            State.tab = tab
            text(ui.search, "")
            filterRows(); render()
        end }
    end
    ui.itemTabBar = construct(tree, "HorizontalBox")
    local itemBarSlot = attach(ui.browse, ui.itemTabBar)
    itemBarSlot:SetPadding({ Left = 8, Top = 0, Right = 12, Bottom = 4 })
    ui.itemTabs = {}
    for _, category in ipairs({ "upgrade", "soul", "book", "flower", "other" }) do
        local control = construct(tree, "Button")
        clearButtonStyle(control)
        local content = construct(tree, "VerticalBox")
        local caption = label(nil, words().itemTabs[category], 15)
        caption:SetAutoWrapText(false); caption:SetJustification(1)
        content:AddChild(caption)
        local underline = construct(tree, "Image")
        underline:SetColorAndOpacity(Color.tabAccent)
        content:AddChild(sized(underline, 56, 2)):SetHorizontalAlignment(2)
        local slot = control:AddChild(content)
        slot:SetHorizontalAlignment(0); slot:SetVerticalAlignment(2)
        local categorySlot = attach(ui.itemTabBar, sized(control, nil, 30))
        categorySlot:SetPadding({ Left = 6, Top = 2, Right = 10, Bottom = 2 })
        ui.itemTabs[category] = { caption = caption, underline = underline }
        ui.fixedActions[#ui.fixedActions + 1] = { button = control, screen = "browse", action = function()
            if State.itemCategory == category then return end
            State.itemCategory = category
            filterRows(); render()
        end }
    end
    local function toggle(parent, caption, checked, w)
        local control = construct(tree, "CheckBox")
        local checkStyle = control.WidgetStyle
        for _, brush in ipairs({ "UncheckedImage", "UncheckedHoveredImage", "UncheckedPressedImage",
            "CheckedImage", "CheckedHoveredImage", "CheckedPressedImage",
            "UndeterminedImage", "UndeterminedHoveredImage", "UndeterminedPressedImage" }) do
            checkStyle[brush].ImageSize = { X = 22, Y = 22 }
        end
        control:SetIsChecked(checked)
        local title = label(nil, caption, 16)
        title:SetAutoWrapText(false)
        control:AddChild(title)
        local box = sized(control, w, 36)
        attach(parent, box)
        return control, title, box
    end
    local toggleRow = construct(tree, "HorizontalBox")
    attach(ui.browse, toggleRow)
    ui.readOnlyToggle, ui.readOnlyLabel, ui.readOnlyBox = toggle(toggleRow, words().showReadOnly, State.showReadOnly, 300)
    ui.unownedToggle, ui.unownedLabel = toggle(toggleRow, words().unownedOnly, State.unownedOnly, 300)
    ui.progress = label(nil, "", 16, true)
    ui.progress:SetAutoWrapText(false); ui.progress:SetJustification(2)
    -- Fill the rest of the row and align right, matching the Close button's edge.
    local progressSlot = attach(toggleRow, ui.progress, true)
    progressSlot:SetHorizontalAlignment(3); progressSlot:SetVerticalAlignment(2)
    ui.search, ui.searchHint = input(ui.browse, words().search)
    local gridScroll = construct(tree, "ScrollBox"); attach(ui.browse, gridScroll, true)
    ui.grid = construct(tree, "UniformGridPanel"); gridScroll:AddChild(ui.grid)
    ui.grid:SetMinDesiredSlotWidth(cellSize); ui.grid:SetMinDesiredSlotHeight(cellSize)
    ui.grid:SetSlotPadding({ Left = GRID_INSET, Top = GRID_INSET, Right = GRID_INSET, Bottom = GRID_INSET })
    local pager = construct(tree, "HorizontalBox")
    local pagerSlot = attach(ui.browse, pager); pagerSlot:SetHorizontalAlignment(2)
    ui.previous = pagerArrow(pager, -1, function() State.page = State.page - 1; render() end)
    ui.previous:SetToolTipText(FText(words().previous))
    ui.pageLabel = label(nil, "", 16, true)
    ui.pageLabel:SetAutoWrapText(false); ui.pageLabel:SetJustification(1)
    local counter = attach(pager, sized(ui.pageLabel, 160, 36, true))
    counter:SetVerticalAlignment(2)
    ui.next = pagerArrow(pager, 1, function() State.page = State.page + 1; render() end)
    ui.next:SetToolTipText(FText(words().next))
    ui.detail = construct(tree, "ScrollBox"); attach(column, ui.detail, true); ui.detail:SetVisibility(1)
    ui.buildScreen = "detail"
    local right = construct(tree, "VerticalBox"); ui.detail:AddChild(right)
    ui.detailIcon = construct(tree, "Image"); ui.detailIcon:SetVisibility(3)
    local iconFit = construct(tree, "ScaleBox")
    iconFit:SetStretch(2) -- ScaleToFit preserves the texture's native proportions.
    iconFit:AddChild(ui.detailIcon)
    local iconSlot = attach(right, sized(iconFit, 128, 128))
    iconSlot:SetHorizontalAlignment(1)
    ui.name = label(right, words().choose, 22); ui.id = label(right, "", 14, true); ui.owned = label(right, "", 18)
    ui.quantityModes = construct(tree, "HorizontalBox"); attach(right, ui.quantityModes)
    local _
    ui.modeAdd, ui.modeAddLabel, _, ui.modeAddBorder = button(ui.quantityModes, words().modeAdd, function()
        State.quantityMode = "add"; render(); ui.amount:SetKeyboardFocus()
    end, 120, 36, nil, true)
    ui.modeSet, ui.modeSetLabel, _, ui.modeSetBorder = button(ui.quantityModes, words().modeSet, function()
        State.quantityMode = "set"; render(); ui.amount:SetKeyboardFocus()
    end, 150, 36, nil, true)
    ui.quantityLabel = label(right, words().quantity, 16, true)
    ui.amount, ui.amountHint, ui.amountBox = input(right, words().quantity, "1")
    ui.revertRow = construct(tree, "HorizontalBox")
    local revertSlot = attach(right, ui.revertRow); revertSlot:SetHorizontalAlignment(1)
    ui.revert, ui.revertLabel, ui.revertBox = button(ui.revertRow, words().revert, function() revertSelected() end, 300, 42)
    ui.revert:SetToolTipText(FText(words().revertHelp))
    ui.revertRow:SetVisibility(1)
    ui.fixRow = construct(tree, "HorizontalBox")
    local fixSlot = attach(right, ui.fixRow); fixSlot:SetHorizontalAlignment(1)
    ui.fix, ui.fixLabel = button(ui.fixRow, words().fixCount, function() fixSelected() end, 220, 42)
    ui.fixRow:SetVisibility(1)
    local actions = construct(tree, "HorizontalBox")
    local actionsSlot = attach(right, actions); actionsSlot:SetHorizontalAlignment(1)
    ui.back, ui.backLabel = button(actions, words().back, function() backToSearch() end, 220, 44)
    ui.add, ui.addLabel, ui.addBox = button(actions, words().add, function() addSelected() end, 160, 44)
    ui.warning = label(right, words().unsafe, 14, true)
    ui.language = label(right, words().language .. ": " .. State.language, 14, true)
    ui.buildScreen = "settings"
    ui.dialog = construct(tree, "Border")
    ui.dialog:SetBrushColor({ R = 0, G = 0, B = 0, A = 0.65 })
    ui.dialog:SetHorizontalAlignment(2); ui.dialog:SetVerticalAlignment(2)
    ui.dialog:SetVisibility(1)
    local dialogSlot = rootLayers:AddChild(ui.dialog)
    dialogSlot:SetHorizontalAlignment(0); dialogSlot:SetVerticalAlignment(0)
    local panelEdge = construct(tree, "Border")
    panelEdge:SetPadding({ Left = 2, Top = 2, Right = 2, Bottom = 2 }); panelEdge:SetBrushColor(Color.surface)
    ui.dialog:AddChild(sized(panelEdge, 520))
    local panel = construct(tree, "Border")
    panel:SetPadding({ Left = 16, Top = 12, Right = 16, Bottom = 12 }); panel:SetBrushColor(Color.background)
    panelEdge:AddChild(panel)
    local dialogViews = construct(tree, "VerticalBox"); panel:AddChild(dialogViews)
    local dialogColumn = construct(tree, "VerticalBox"); dialogViews:AddChild(dialogColumn)
    ui.settingsView = dialogColumn
    ui.settingsTitle = label(dialogColumn, words().settings, 22)
    ui.advancedLabel, ui.advancedSwitch = switchRow(dialogColumn, words().advanced, State.advanced, function()
        State.advanced = not State.advanced
        ui.advancedSwitch(State.advanced)
        log("Advanced=" .. tostring(State.advanced))
        render()
        refreshFixAll()
    end)
    ui.advancedHelp = label(dialogColumn, words().advancedHelp, 14, true)
    ui.fixAllRow = construct(tree, "HorizontalBox"); attach(dialogColumn, ui.fixAllRow)
    ui.fixAllText = label(nil, "", 16)
    attach(ui.fixAllRow, ui.fixAllText, true):SetVerticalAlignment(2)
    ui.fixAll, ui.fixAllLabel = button(ui.fixAllRow, words().fixAll, function() previewFixAll() end, 110, 32, 14)
    ui.fixAllRow:SetVisibility(1)
    local dialogActions = construct(tree, "HorizontalBox")
    attach(dialogColumn, dialogActions):SetHorizontalAlignment(3)
    ui.settingsClose, ui.settingsCloseLabel = button(dialogActions, words().close, function() showSettings(nil) end, 140, 42)
    -- Second dialog view: every item that will change, shown before anything is written.
    ui.buildScreen = "fixAll"
    ui.fixAllView = construct(tree, "VerticalBox"); dialogViews:AddChild(ui.fixAllView)
    ui.fixAllView:SetVisibility(1)
    ui.fixAllTitle = label(ui.fixAllView, "", 20)
    local listScroll = construct(tree, "ScrollBox")
    ui.fixAllItems = construct(tree, "VerticalBox"); listScroll:AddChild(ui.fixAllItems)
    local listBox = sized(listScroll); listBox:SetMaxDesiredHeight(math.min(340, height - 220))
    attach(ui.fixAllView, listBox)
    ui.addFixAllItem = function(name, count)
        local row = construct(tree, "HorizontalBox")
        ui.fixAllItems:AddChild(row)
        attach(row, label(nil, name, 15), true)
        local change = label(nil, count .. " → 1", 15, true); change:SetAutoWrapText(false)
        attach(row, change):SetPadding({ Left = 12, Top = 4, Right = 16, Bottom = 4 })
    end
    local confirmActions = construct(tree, "HorizontalBox")
    attach(ui.fixAllView, confirmActions):SetHorizontalAlignment(3)
    ui.fixAllCancel, ui.fixAllCancelLabel = button(confirmActions, words().cancel, function() showSettings("settings") end, 120, 38, 15)
    ui.fixAllConfirm, ui.fixAllConfirmLabel = button(confirmActions, words().confirm, function() fixAll() end, 120, 38, 15)
    ui.buildScreen = nil
    ui.status = label(column, "", 16); ui.status:SetVisibility(1)
    for index = 1, ui.pageSize do
        local rowButton = construct(tree, "Button")
        local noPadding = { Left = 0, Top = 0, Right = 0, Bottom = 0 }
        local style = rowButton.WidgetStyle
        style.NormalPadding = noPadding
        style.PressedPadding = noPadding
        rowButton:SetStyle(style)
        local drawModes = {}
        for _, state in ipairs({ "Normal", "Hovered", "Pressed", "Disabled" }) do
            drawModes[state] = rowButton.WidgetStyle[state].DrawAs
        end
        local image = construct(tree, "Image"); image:SetVisibility(3)
        image:SetColorAndOpacity({ R = 1, G = 1, B = 1, A = 1 })
        local imageBox = sized(image, iconSize, iconSize)
        -- A corner dot marks unowned entries; its color turns red when a story item is locked.
        local layers = construct(tree, "Overlay"); layers:SetVisibility(3)
        local imageSlot = layers:AddChild(imageBox)
        imageSlot:SetHorizontalAlignment(2); imageSlot:SetVerticalAlignment(2)
        local marker = construct(tree, "Image"); marker:SetVisibility(2)
        local markerSlot = layers:AddChild(sized(marker, 10, 10))
        -- UMG alignment: horizontal 3 = Right, vertical 1 = Top (0 would stretch the dot into a bar).
        markerSlot:SetHorizontalAlignment(3); markerSlot:SetVerticalAlignment(1)
        markerSlot:SetPadding({ Left = 0, Top = 4, Right = 4, Bottom = 0 })
        local layersSlot = rowButton:AddChild(layers)
        layersSlot:SetPadding(noPadding)
        layersSlot:SetHorizontalAlignment(0); layersSlot:SetVerticalAlignment(0)
        local box = sized(rowButton, cellSize - 2 * GRID_INSET, cellSize - 2 * GRID_INSET)
        local slot = ui.grid:AddChildToUniformGrid(box,
            math.floor((index - 1) / columns), (index - 1) % columns)
        slot:SetHorizontalAlignment(2); slot:SetVerticalAlignment(2)
        local tooltip = construct(tree, "Border")
        tooltip:SetPadding({ Left = 12, Top = 8, Right = 12, Bottom = 8 }); tooltip:SetBrushColor(Color.background)
        local tooltipText = label(nil, "", 16)
        tooltipText.WrapTextAt = 400; tooltip:AddChild(tooltipText)
        rowButton:SetToolTip(tooltip)
        local card = { button = rowButton, image = image, marker = marker, tooltipText = tooltipText, item = nil,
            box = box, imageBox = imageBox, slot = slot, drawModes = drawModes }
        ui.cards[index] = card
        ui.rowActions[index] = { button = rowButton, screen = "browse", action = function() if card.item then selectItem(card.item) end end }
    end
    ui.amount:SetIsEnabled(false); ui.add:SetIsEnabled(false); ui.detailIcon:SetVisibility(2)
    widget:SetDesiredSizeInViewport({ X = width, Y = height })
    local left = math.max(0, (viewport.X / scale - width) / 2)
    local top = math.max(0, (viewport.Y / scale - height) / 2)
    widget:SetAlignmentInViewport({ X = 0, Y = 0 })
    widget:SetPositionInViewport({ X = left, Y = top }, false)
    widget:SetAnchorsInViewport({ Minimum = { X = 0, Y = 0 }, Maximum = { X = 0, Y = 0 } })
    log(string.format("Placement viewport=%.1fx%.1f dpi=%.3f menu=%.1fx%.1f top-left=%.1f,%.1f",
        viewport.X, viewport.Y, scale, width, height, left, top))
    widget:AddToViewport(10000); context.controller.bShowMouseCursor = true
    library:SetInputMode_UIOnlyEx(context.controller, ui.search, 0, true)
    ui.languageClock = 0
    log(string.format("Icon grid: %d columns x %d rows; editor=%s", columns, rows, View.editorLanguage(State.language)))
    return ui
end

local function icon(image, item, detail)
    image:SetOpacity(0)
    local ok, reason = pcall(Inventory.setIcon, State.context, image, item, detail)
    image:SetVisibility(ok and 3 or 2)
    if not ok then log("Icon unavailable id=" .. item.id .. ": " .. tostring(reason)) end
end
-- true/false when ownership reads back; nil when the game cannot report it for this entry.
local function ownedState(item)
    local ok, current = pcall(Inventory.count, State.context, item)
    if ok and type(current) == "number" then return current > 0 end
    return nil
end
-- Only unowned story items can be locked; nil means claimable or not a story item.
local function lockReason(item)
    if not View.isStory(item) or State.owned[item.id] ~= false then return nil end
    if State.locks[item.id] == nil then
        local ok, plan, reason = pcall(Inventory.storyPlan, State.context, item, true)
        State.locks[item.id] = (ok and not plan and reason and reason ~= "owned") and reason or false
    end
    return State.locks[item.id] or nil
end
filterRows = function()
    State.query = State.ui.search:GetText():ToString()
    -- Ownership is read for the whole tab or sub-tab so the unowned filter and progress cover every page.
    State.owned, State.locks = {}, {}
    local clock = os and os.clock or function() return 0 end
    local started, read = clock(), 0
    for _, item in ipairs(State.rows) do
        if View.inScope(item, State.tab, State.itemCategory) then State.owned[item.id] = ownedState(item); read = read + 1 end
    end
    local elapsed = (clock() - started) * 1000
    if elapsed >= 20 then log(string.format("Ownership read %d entries in %.0f ms", read, elapsed)) end
    State.filtered = View.filter(State.rows, Inventory.fold(State.query), State.showReadOnly, State.tab, State.itemCategory,
        State.unownedOnly and State.owned or nil)
    State.page, State.selected, State.revert = 1, nil, nil
end
local function cardStatus(item)
    local owned = State.owned[item.id]
    if owned == nil then return nil end
    if not owned then
        local reason = lockReason(item)
        if reason then return words().unowned .. " · " .. (words().story[reason] or words().special), Color.locked end
        return words().unowned, Color.tabAccent
    end
    if item.equipment then return words().alreadyOwned end
    local ok, current = pcall(Inventory.count, State.context, item)
    return ok and (words().owned .. ": " .. tostring(current)) or nil
end
local function detail(item)
    local ui = State.ui
    ui.screen = item and "detail" or "browse"
    ui.browse:SetVisibility(item and 1 or 0); ui.detail:SetVisibility(item and 0 or 1)
    text(ui.help, item and (item.equipment and words().claim or words().detailHelp) or words().help)
    if not item then
        ui.inspectGearIcon = nil
        text(ui.name, words().choose); text(ui.id, ""); text(ui.owned, "")
        ui.detailIcon:SetVisibility(2); ui.amount:SetIsEnabled(false); ui.add:SetIsEnabled(false)
        ui.revertRow:SetVisibility(1); ui.fixRow:SetVisibility(1)
        return
    end
    local canTemper = false
    if item.soulPreview then
        text(ui.help, string.format(words().soulPreview, item.baseName))
        local checked, owned = pcall(Inventory.canTemperPreview, State.context, item)
        canTemper = checked and owned == true
    end
    local ok, current = pcall(Inventory.count, State.context, item)
    if not ok and not item.equipment then error(current) end
    local refineLevel
    if item.equipment == "accessory" and ok and current == 1 then
        local checked, level = pcall(Inventory.accessoryLevel, State.context, item)
        if checked then refineLevel = level else log("Accessory level unavailable: " .. tostring(level)) end
    end
    text(ui.name, item.name); text(ui.id, item.gameId or item.id)
    local ownedText
    if item.starterWeapon then ownedText = words().starterWeapon
    elseif not ok then ownedText = words().special
    elseif item.equipment then ownedText = current == 1 and words().alreadyOwned or words().unowned
    else ownedText = words().owned .. ": " .. current end
    if refineLevel then ownedText = ownedText .. " · " .. string.format(words().accessoryLevel, refineLevel) end
    text(ui.owned, ownedText)
    local canSetQuantity = item.itemType == 0 and not item.equipment
    local setQuantity = canSetQuantity and State.quantityMode == "set"
    ui.quantityModes:SetVisibility(canSetQuantity and 0 or 1)
    local modesEnabled = canSetQuantity and not State.pending and not Config.read_only
    ui.modeAdd:SetIsEnabled(modesEnabled)
    ui.modeSet:SetIsEnabled(modesEnabled)
    ui.modeAdd:SetBackgroundColor(setQuantity and Color.surface or Color.modeSelected)
    ui.modeSet:SetBackgroundColor(setQuantity and Color.modeSelected or Color.surface)
    ui.modeAddBorder:SetBrushColor(setQuantity and Color.surface or Color.modeOutline)
    ui.modeSetBorder:SetBrushColor(setQuantity and Color.modeOutline or Color.surface)
    text(ui.addLabel, item.soulPreview and words().temper or (item.equipment and words().claim
        or (setQuantity and words().setAction or words().add)))
    ui.addBox:SetWidthOverride(item.soulPreview and 210 or 160)
    local weapon = item.equipment == "weapon" or item.equipment == "shaqi"
    local duplicate
    if weapon and not item.soulPreview and not item.starterWeapon and ok and current == 1 then
        local checked, value, reason = pcall(Inventory.weaponDuplicate, State.context, item)
        if checked then duplicate = value else log("Duplicate state unavailable: " .. tostring(value)) end
        text(ui.help, checked and reason and words().duplicateLimit or words().duplicateHelp)
        text(ui.addLabel, words().duplicate)
        ui.addBox:SetWidthOverride(280)
        if duplicate then
            text(ui.owned, words().alreadyOwned .. " · " .. string.format(words().duplicateStatus,
                duplicate.target, duplicate.maximumBefore, duplicate.maximumTarget))
        end
    end
    if item.equipment == "accessory" and ok and current == 1 then
        local checked, value, reason = pcall(Inventory.accessoryDuplicate, State.context, item)
        if checked then duplicate = value else log("Accessory duplicate state unavailable: " .. tostring(value)) end
        text(ui.help, checked and reason and words().accessoryDuplicateLimit or words().accessoryDuplicateHelp)
        text(ui.addLabel, words().duplicate)
        ui.addBox:SetWidthOverride(280)
        local parts = { words().alreadyOwned }
        if refineLevel then parts[#parts + 1] = string.format(words().accessoryLevel, refineLevel) end
        if duplicate then
            parts[#parts + 1] = string.format(words().duplicateStatus,
                duplicate.target, duplicate.maximumBefore, duplicate.maximumTarget)
        end
        text(ui.owned, table.concat(parts, " · "))
    end
    if item.equipment == "outfit" then
        text(ui.help, words().outfitHelp); text(ui.addLabel, words().unlock)
        ui.addBox:SetWidthOverride(210)
    end
    local maxLevel
    if weapon and not item.soulPreview and not item.starterWeapon and ok and current == 0 then
        local checked, value = pcall(Inventory.weaponMaxLevel, State.context, item)
        if checked then maxLevel = value else log("Weapon level limit unavailable: " .. tostring(value)) end
    end
    local isStory = View.isStory(item)
    local story
    if isStory then
        local checked, value, reason = pcall(Inventory.storyPlan, State.context, item)
        if checked then story = value else log("Story state unavailable id=" .. item.id .. ": " .. tostring(value)) end
        text(ui.help, State.storyWatch and words().storyBusy
            or story and words().storyHelp or words().story[checked and reason or "unsupported"] or words().special)
        text(ui.addLabel, words().claim)
    end
    local canFix = isStory and State.advanced and current > 1
    ui.fixRow:SetVisibility(canFix and 0 or 1)
    if canFix then
        text(ui.help, words().fixCountHelp)
        ui.fix:SetIsEnabled(not Config.read_only and not State.pending and not State.storyWatch)
    end
    local showAmount = (not item.equipment and not isStory) or maxLevel ~= nil
    local amountLabel = maxLevel and string.format("%s (1–%d)", words().level, maxLevel)
        or (setQuantity and words().target or words().quantity)
    text(ui.quantityLabel, amountLabel); text(ui.amountHint, amountLabel)
    ui.quantityLabel:SetVisibility(showAmount and 3 or 1)
    ui.amountBox:SetVisibility(showAmount and 0 or 1)
    ui.amount:SetIsEnabled(showAmount and View.isEditable(item) and not State.pending)
    ui.add:SetIsEnabled(ok and not item.starterWeapon and View.isEditable(item) and not Config.read_only and not State.pending
        and (not item.equipment or current == 0 or duplicate ~= nil) and (not weapon or maxLevel ~= nil or canTemper or duplicate ~= nil)
        and (not isStory or (story ~= nil and not State.storyWatch)))
    local confirming = State.revert ~= nil and State.revert.id == item.id
    local canRevert = refineLevel ~= nil and refineLevel > 0
    ui.revertRow:SetVisibility(canRevert and 0 or 1)
    if canRevert then
        text(ui.revertLabel, confirming and words().revertConfirm or words().revert)
        ui.revert:SetIsEnabled(not Config.read_only and not State.pending and not ui.busy)
        if confirming then text(ui.help, words().revertConfirmHelp) end
    end
    icon(ui.detailIcon, item, true)
    ui.detailOpacity = nil
    ui.inspectGearIcon = item.equipment and item.id or nil
    log(string.format("Selected id=%s name=%s current=%s language=%s", item.id, item.name, tostring(current), State.language))
end
render = function()
    Inventory.assertCurrent(State.context)
    local ui = State.ui
    for tab, control in pairs(ui.tabs) do
        local active = State.tab == tab
        control.caption:SetColorAndOpacity({ SpecifiedColor = active and Color.tabAccent or Color.text, ColorUseRule = 0 })
        control.underline:SetVisibility(active and 3 or 2)
    end
    ui.itemTabBar:SetVisibility(State.tab == "items" and 0 or 1)
    for category, control in pairs(ui.itemTabs) do
        local active = State.itemCategory == category
        control.caption:SetColorAndOpacity({ SpecifiedColor = active and Color.tabAccent or Color.text, ColorUseRule = 0 })
        control.underline:SetVisibility(active and 3 or 2)
    end
    ui.readOnlyBox:SetVisibility(State.tab == "items" and 0 or 1)
    local gear = State.tab ~= "items"
    local layout = gear and ui.gearGrid or ui.standardGrid
    if ui.activeGrid ~= layout then
        ui.activeGrid = layout
        ui.pageSize = layout.pageSize
        ui.grid:SetMinDesiredSlotWidth(layout.width); ui.grid:SetMinDesiredSlotHeight(layout.height)
        for index, card in ipairs(ui.cards) do
            card.box:SetWidthOverride(layout.width - 2 * GRID_INSET)
            card.box:SetHeightOverride(layout.height - 2 * GRID_INSET)
            card.imageBox:SetWidthOverride(layout.icon); card.imageBox:SetHeightOverride(layout.icon)
            card.imageBox:SetClipping(gear and 1 or 0)
            local style = card.button.WidgetStyle
            for state, original in pairs(card.drawModes) do style[state].DrawAs = gear and 0 or original end
            card.button:SetStyle(style)
            card.slot:SetRow(math.floor((index - 1) / layout.columns))
            card.slot:SetColumn((index - 1) % layout.columns)
        end
    end
    local page, pages, first, last = View.page(#State.filtered, State.page, ui.pageSize)
    State.page = page
    for index, card in ipairs(ui.cards) do
        local rowIndex = first + index - 1
        local item = rowIndex <= last and State.filtered[rowIndex] or nil
        card.item = item
        -- Hidden first-row slots preserve the column count on short pages.
        local reserveColumn = last >= first and index <= layout.columns
        card.box:SetVisibility(item and 0 or (reserveColumn and 2 or 1))
        card.button:SetVisibility(item and 0 or 1)
        if item then
            -- Re-read visible cards so a claim made from this menu updates its marker and the progress.
            local owned = ownedState(item)
            if owned ~= State.owned[item.id] then State.owned[item.id] = owned; State.locks = {} end
            local status, markerColor = cardStatus(item)
            local tooltip = status and (item.name .. "\n" .. status) or item.name
            if card.tooltipName ~= tooltip then
                card.tooltipName = tooltip
                text(card.tooltipText, tooltip)
            end
            if markerColor then card.marker:SetColorAndOpacity(markerColor) end
            card.marker:SetVisibility(markerColor and 3 or 2)
            card.button:SetBackgroundColor(State.selected == item.id and Color.selected or Color.surface)
            if card.iconId ~= item.id or card.iconLanguage ~= State.language then
                -- Soul Temper variants keep the full-size icon while the plain weapon icons shrink,
                -- so tempered entries stand out as the large icons in the weapon/shaqi tabs.
                local scale = 1
                if item.equipment == "weapon" or item.equipment == "shaqi" then
                    scale = item.soulPreview and (item.equipment == "shaqi" and 0.9 or 1) or 0.8
                end
                card.image:SetRenderTransformPivot({ X = 0.5, Y = 0.5 })
                card.image:SetRenderScale({ X = scale, Y = scale })
                card.image:SetRenderTranslation({ X = 0, Y = 0 })
                card.framed, card.settled, card.opacity = false, false, nil
                icon(card.image, item); card.iconId, card.iconLanguage = item.id, State.language
            end
        end
    end
    text(ui.pageLabel, string.format("%d/%d · %d", page, pages, #State.filtered))
    local have, total = View.progress(State.rows, State.tab, State.itemCategory, State.owned)
    text(ui.progress, have and string.format(words().progress, have, total) or "")
    ui.previous:SetIsEnabled(page > 1); ui.next:SetIsEnabled(page < pages)
    message(last < first and words().none or "")
    local selected
    for _, item in ipairs(State.filtered) do if item.id == State.selected then selected = item; break end end
    detail(selected)
end
selectItem = function(item)
    text(State.ui.amount, "1")
    State.ui.amountHint:SetVisibility(1)
    State.revert = nil
    State.selected = item.id; render()
    message(View.isEditable(item) and (Config.read_only and words().readOnly or "") or words().special)
    if item.equipment or View.isStory(item) then
        if State.ui.add:GetIsEnabled() then
            if State.ui.amount:GetIsEnabled() then State.ui.amount:SetKeyboardFocus()
            else State.ui.add:SetKeyboardFocus() end
        end
    elseif View.isEditable(item) then State.ui.amount:SetKeyboardFocus() end
end
refreshLabels = function()
    local ui = State.ui
    for tab, control in pairs(ui.tabs) do text(control.caption, words().tabs[tab]) end
    for category, control in pairs(ui.itemTabs) do text(control.caption, words().itemTabs[category]) end
    text(ui.readOnlyLabel, words().showReadOnly); text(ui.unownedLabel, words().unownedOnly)
    text(ui.settingsLabel, words().settings); text(ui.settingsTitle, words().settings)
    text(ui.settingsCloseLabel, words().close); text(ui.advancedHelp, words().advancedHelp)
    text(ui.fixAllLabel, words().fixAll)
    text(ui.fixAllCancelLabel, words().cancel); text(ui.fixAllConfirmLabel, words().confirm)
    -- The list holds names in the old language, so return to the settings view.
    if ui.dialogOpen then showSettings("settings") end
    text(ui.advancedLabel, words().advanced); text(ui.fixLabel, words().fixCount)
    text(ui.searchHint, words().search); text(ui.amountHint, words().quantity)
    text(ui.modeAddLabel, words().modeAdd); text(ui.modeSetLabel, words().modeSet)
    text(ui.backLabel, words().back); text(ui.closeLabel, words().close .. " · " .. Config.open_key)
    ui.previous:SetToolTipText(FText(words().previous)); ui.next:SetToolTipText(FText(words().next))
    text(ui.quantityLabel, words().quantity); text(ui.addLabel, words().add)
    text(ui.revertLabel, words().revert)
    text(ui.warning, words().unsafe); text(ui.language, words().language .. ": " .. State.language)
end
-- view is "settings", "fixAll" or nil to close; it doubles as the active screen for click routing.
showSettings = function(view)
    local ui = State.ui
    ui.dialogOpen = view
    ui.dialog:SetVisibility(view and 0 or 1)
    ui.settingsView:SetVisibility(view == "fixAll" and 1 or 0)
    ui.fixAllView:SetVisibility(view == "fixAll" and 0 or 1)
    if view ~= "fixAll" then ui.fixAllList = nil end
    if view == "settings" then refreshFixAll() end
    -- Move focus off the amount box so typing behind the dialog does not change it.
    local focus = view == "fixAll" and ui.fixAllCancel or view and ui.settingsClose
        or (ui.screen == "detail" and ui.back or ui.search)
    focus:SetKeyboardFocus()
end
backToSearch = function()
    State.selected, State.revert = nil, nil
    render()
    State.ui.search:SetKeyboardFocus()
end
local STORY_GRACE_MS, STORY_LIMIT_MS = 3000, 30 * 60 * 1000
-- The item already reads back as owned. Hand over to the native pickup screen, which applies the queued
-- AddTagWhenHas when the player closes it; add the tag once only if it is still missing afterwards.
local function watchStoryPickup(context, item, plan)
    local watch = { elapsed = 0, seenOpen = false }
    State.storyWatch = watch
    log(string.format("Story item granted id=%s type=%d tag=%s nativeTag=%s; opening the native pickup screen",
        item.id, plan.itemType, plan.tag or "None", tostring(plan.nativeTag)))
    local function finish(note)
        if State.storyWatch == watch then State.storyWatch = nil end
        log(note)
    end
    local poll
    poll = function()
        if State.storyWatch ~= watch then return end
        local ok, step = pcall(function()
            local pickup = Inventory.pickupState(context, plan.tag)
            local signature = string.format("show=%s active=%s display=%s queued=%s", tostring(pickup.show),
                tostring(pickup.active), tostring(pickup.display), tostring(pickup.queued))
            if signature ~= watch.signature then
                watch.signature = signature
                log(string.format("Story pickup state id=%s t=%dms %s", item.id, watch.elapsed, signature))
            end
            if pickup.open or pickup.queued then watch.seenOpen = true end
            -- While the tag is still queued, only the game's close handler may apply it.
            local settled = not pickup.open and pickup.queued ~= true
                and (watch.seenOpen or watch.elapsed >= STORY_GRACE_MS)
            return Inventory.storyTagStep(context, plan, settled)
        end)
        if not ok then
            finish("Story tag check stopped id=" .. item.id .. "; do not repeat the grant: " .. tostring(step))
            return
        end
        if step ~= "wait" then
            finish(string.format("Story item complete id=%s tag=%s result=%s pickupScreenSeen=%s",
                item.id, plan.tag or "None", step, tostring(watch.seenOpen)))
            return
        end
        watch.elapsed = watch.elapsed + Config.refresh_ms
        if watch.elapsed >= STORY_LIMIT_MS then
            finish("Story pickup screen still open id=" .. item.id .. "; the game keeps the queued tag until it closes.")
            return
        end
        ExecuteInGameThreadWithDelay(Config.refresh_ms, poll)
    end
    ExecuteInGameThreadWithDelay(Config.refresh_ms, function()
        if State.storyWatch ~= watch then return end
        local ok, reason = pcall(function()
            Inventory.assertCurrent(context)
            context.backpack:TryToPushPickupUI()
        end)
        if not ok then log("Story pickup screen failed; do not repeat the grant: " .. tostring(reason)) end
        ExecuteInGameThreadWithDelay(Config.refresh_ms, poll)
    end)
end
-- Accessory polish rollback: the first activation computes and shows the refund, the second
-- applies it. The level resets before the refund is issued, and the refunded totals are read
-- back before the editor allows any further action.
local function watchRefund(item, plan, pending)
    local context = State.context
    message(words().revertPending)
    local function poll()
        if State.pending ~= pending then return end
        pending.attempts = pending.attempts + 1
        local ok, missing = pcall(function()
            local missing = {}
            local dust = Inventory.count(context, { kind = "dust" })
            if dust < plan.dustBefore + plan.dust then
                missing[#missing + 1] = string.format("dust %d/%d", dust - plan.dustBefore, plan.dust)
            end
            for id, count in pairs(plan.items) do
                local now = Inventory.count(context, { id = id })
                if now < plan.itemsBefore[id] + count then
                    missing[#missing + 1] = string.format("%s %d/%d", id, now - plan.itemsBefore[id], count)
                end
            end
            return missing
        end)
        if not ok then State.pending = nil; fail(missing); return end
        if #missing > 0 and pending.attempts < 20 then
            ExecuteInGameThreadWithDelay(Config.refresh_ms, poll)
            return
        end
        State.pending = nil
        if State.ui then render() end
        if #missing > 0 then
            message(string.format(words().revertMismatch, table.concat(missing, ", ")))
            log("Refund readback mismatch id=" .. item.id .. ": " .. table.concat(missing, ", "))
            return
        end
        message(string.format(words().revertDone, plan.level, refundText(plan)))
        log(string.format("Accessory revert complete id=%s level=%d dust=%d", item.id, plan.level, plan.dust))
    end
    ExecuteInGameThreadWithDelay(Config.refresh_ms, poll)
end
revertSelected = function()
    local ui = State.ui
    if not ui or ui.busy or State.pending then return end
    -- Slate may activate the focused button as well; ignore that duplicate dispatch.
    local now = os and os.clock and os.clock()
    if now then
        if now - (State.revertStamp or 0) < 0.25 then return end
        State.revertStamp = now
    end
    local item
    for _, row in ipairs(State.filtered) do if row.id == State.selected then item = row; break end end
    if not item or item.equipment ~= "accessory" then return end
    if Config.read_only then message(words().readOnly); return end
    if State.revert and State.revert.id == item.id then
        local plan = State.revert.plan
        State.revert = nil
        local pending = { attempts = 0 }
        State.pending = pending
        ui.busy = true
        local applied, result, failed = pcall(Inventory.applyAccessoryRefund, State.context, item, plan)
        ui.busy = false
        if not applied then State.pending = nil; fail(result); return end
        if failed and failed > 0 then log("Refund calls failed: " .. tostring(failed)) end
        render()
        watchRefund(item, plan, pending)
        return
    end
    local ready, plan = pcall(Inventory.accessoryRefundPlan, State.context, item)
    if not ready then
        log("Refund plan unavailable id=" .. item.id .. ": " .. tostring(plan))
        message(words().revertUnavailable)
        return
    end
    if plan.level == 0 then message(words().revertInitial); return end
    State.revert = { id = item.id, plan = plan }
    render()
    message(string.format(words().revertPrompt, item.name, plan.level, refundText(plan)))
end
-- Books, pages, letters, flowers and petals that another tool duplicated: keep one copy.
fixSelected = function()
    local ui = State.ui
    if not ui or ui.busy or State.pending or State.storyWatch or not State.advanced then return end
    local item
    for _, row in ipairs(State.filtered) do if row.id == State.selected then item = row; break end end
    if not item or not View.isStory(item) then return end
    if Config.read_only then message(words().readOnly); return end
    local plan = Inventory.singleCopyPlan(State.context, item)
    -- Slate may dispatch the same click twice; the second one finds nothing left to remove.
    if not plan then return end
    ui.busy = true
    local applied, result = pcall(Inventory.keepSingleCopy, State.context, item, plan)
    ui.busy = false
    if not applied then fail(result); return end
    render()
    message(string.format("%s · %s: %d → %d. %s", words().fixCount, item.name, plan.before, result, words().saveReminder))
end
-- note replaces the count line after a run, because the dialog covers the menu's own status line.
refreshFixAll = function(note)
    local ui = State.ui
    ui.fixAllRow:SetVisibility(State.advanced and 0 or 1)
    if not State.advanced then return end
    local count = #Inventory.extraCopies(State.context, State.rows)
    text(ui.fixAllText, note or (count > 0 and string.format(words().fixAllCount, count) or words().fixAllNone))
    ui.fixAll:SetIsEnabled(count > 0 and not Config.read_only and not State.pending and not State.storyWatch)
end
local function canFixAll(ui)
    return ui and not ui.busy and not State.pending and not State.storyWatch and State.advanced and not Config.read_only
end
previewFixAll = function()
    local ui = State.ui
    if not canFixAll(ui) then return end
    local extras = Inventory.extraCopies(State.context, State.rows)
    if #extras == 0 then refreshFixAll(); return end
    ui.fixAllItems:ClearChildren()
    for _, entry in ipairs(extras) do ui.addFixAllItem(entry.item.name, entry.plan.before) end
    text(ui.fixAllTitle, string.format(words().fixAllTitle, #extras))
    showSettings("fixAll")
    ui.fixAllList = extras
    ui.fixAllStamp = os and os.clock and os.clock()
    log("Reset all preview: " .. #extras .. " items")
end
-- Changes only the items that were listed; keepSingleCopy rejects any whose count changed since.
fixAll = function()
    local ui = State.ui
    local extras = ui and ui.fixAllList
    if not extras or not canFixAll(ui) then return end
    -- A double click on the first button must not confirm the list.
    if ui.fixAllStamp and os.clock() - ui.fixAllStamp < 0.5 then return end
    ui.fixAllList = nil
    local done, stopped = 0, nil
    ui.busy = true
    for _, entry in ipairs(extras) do
        local applied, reason = pcall(Inventory.keepSingleCopy, State.context, entry.item, entry.plan)
        if not applied then
            stopped = entry.item
            log("Reset all stopped id=" .. entry.item.id .. ": " .. tostring(reason))
            break
        end
        done = done + 1
    end
    ui.busy = false
    log(string.format("Reset all finished %d/%d", done, #extras))
    render()
    showSettings("settings")
    refreshFixAll(stopped and string.format(words().fixAllFailed, stopped.name, done)
        or string.format(words().fixAllDone, done) .. " " .. words().saveReminder)
end
addSelected = function()
    local ui = State.ui
    if not ui or ui.busy or State.pending or not ui.add:GetIsEnabled() then return end
    State.revert = nil
    local item
    for _, row in ipairs(State.filtered) do if row.id == State.selected then item = row; break end end
    if not item then message(words().choose); return end
    if Config.read_only then message(words().readOnly); return end
    if View.isStory(item) and State.storyWatch then message(words().storyBusy); return end
    local mode = item.itemType == 0 and not item.equipment and State.quantityMode or "add"
    local ready, plan = pcall(Inventory.prepare, State.context, item, ui.amount:GetText():ToString(), mode)
    if not ready then message(tostring(plan):gsub("^.-:%d+:%s*", "")); return end
    ui.busy = true; ui.add:SetIsEnabled(false)
    local applied, result = pcall(Inventory.apply, State.context, item, plan)
    ui.busy = false
    if not applied then fail(result); return end
    if plan.story then
        watchStoryPickup(State.context, item, plan)
        closeMenu()
        return
    end
    if plan.duplicate then
        detail(item)
        message(item.name .. " · " .. string.format(words().duplicateStatus,
            plan.duplicate.target, plan.duplicate.maximumBefore, result))
        return
    end
    if plan.pickup then
        local context = State.context
        log(string.format("Attribute pickup submitted once id=%s before=%d delta=%d actual=%d; handing over to native pickup UI",
            item.id, plan.before, plan.delta, result))
        closeMenu()
        ExecuteInGameThreadWithDelay(Config.refresh_ms, function()
            local ok, reason = pcall(function()
                Inventory.assertCurrent(context)
                context.backpack:TryToPushPickupUI()
            end)
            if not ok then log("Attribute pickup UI failed; do not repeat the grant: " .. tostring(reason)) end
        end)
        return
    end
    if item.kind == "dust" or item.equipment then
        local pending = { context = State.context, item = item, plan = plan, attempts = 0 }
        State.pending = pending
        ui.amount:SetIsEnabled(false); ui.add:SetIsEnabled(false)
        message(words().pending)
        log(string.format("Addition submitted once id=%s: before=%d delta=%d target=%d", item.id, plan.before, plan.delta, plan.target))
        local verify
        local function poll()
            if State.pending ~= pending then return end
            pending.attempts = pending.attempts + 1
            local ok, actual = pcall(Inventory.count, pending.context, item)
            if not ok then State.pending = nil; fail(actual); return end
            if actual == plan.before and pending.attempts < 20 then
                ExecuteInGameThreadWithDelay(Config.refresh_ms, verify)
                return
            end
            State.pending = nil
            if actual ~= plan.target then
                fail(string.format("Readback mismatch: before=%d added=%d expected=%d actual=%d. Stop; do not retry blindly.",
                    plan.before, plan.delta, plan.target, actual))
                return
            end
            local status = string.format("%s +%d · %s: %d → %d", words().added, plan.delta, item.name, plan.before, actual)
            if item.soulPreview then status = words().tempered .. " · " .. item.name end
            if item.equipment == "outfit" then status = status .. " · " .. words().saveReminder end
            if plan.weaponLevel then
                local upgraded, level = pcall(Inventory.finishWeaponClaim, pending.context, item, plan.weaponLevel)
                if upgraded then
                    status = string.format("%s · %s · %s %d", words().added, item.name, words().level, level)
                    log(string.format("Weapon claim confirmed id=%s level=%d", item.id, level))
                else
                    status = words().levelFailed
                    log("Weapon claimed; level verification failed id=" .. item.id .. ": " .. tostring(level))
                end
            end
            if State.ui then render() end
            message(status)
        end
        verify = function()
            local ok, reason = xpcall(poll, debug.traceback)
            if not ok then State.pending = nil; fail(reason) end
        end
        ExecuteInGameThreadWithDelay(Config.refresh_ms, verify)
        return
    end
    detail(item); ui.add:SetIsEnabled(View.isEditable(item) and not Config.read_only)
    if plan.mode == "set" then
        message(string.format("%s · %s: %d → %d", words().modeSet, item.name, plan.before, result))
    else
        message(string.format("%s +%d · %s: %d → %d", words().added, plan.delta, item.name, plan.before, result))
    end
end
-- The catalog holds only static table data (names, icons, labels), never counts, so it is reused
-- across F6 opens and rebuilt only when the game language or the world changes.
local catalogCache
local function catalogRows()
    local world = State.context.world:GetAddress()
    if catalogCache and catalogCache.language == State.language and catalogCache.world == world then
        return catalogCache.rows
    end
    local rows = Inventory.catalog(State.context)
    catalogCache = { language = State.language, world = world, rows = rows }
    return rows
end
local function tick(ui)
    if State.ui ~= ui then return end
    -- When the game removes the host widget, every child reference turns stale; stop the
    -- chain cleanly instead of raising an index error mid-frame.
    local checked, widgetsAlive = pcall(function()
        return Inventory.valid(ui.widget) and Inventory.valid(ui.grid) and Inventory.valid(ui.detailIcon)
    end)
    if not checked or not widgetsAlive then
        log("Editor widgets became invalid; closing.")
        closeMenu()
        return
    end
    local inViewport = true
    pcall(function() inViewport = ui.widget:IsInViewport() end)
    ui.away = inViewport and 0 or (ui.away or 0) + 1
    if ui.away >= 3 then
        log("Editor widget left the viewport; closing.")
        closeMenu()
        return
    end
    Inventory.assertCurrent(State.context)
    -- The game can hide the cursor when its window regains focus after Alt+Tab.
    -- Repair only a lost cursor; repeatedly setting focus interrupts text input.
    if not ui.controller.bShowMouseCursor then
        local focus = ui.screen == "detail" and ui.amount:GetIsEnabled() and ui.amount or ui.search
        if ui.screen == "detail" and not ui.amount:GetIsEnabled() then focus = ui.back end
        if ui.dialogOpen then focus = ui.dialogOpen == "fixAll" and ui.fixAllCancel or ui.settingsClose end
        object("/Script/UMG.Default__WidgetBlueprintLibrary"):SetInputMode_UIOnlyEx(ui.controller, focus, 0, false)
        ui.controller.bShowMouseCursor = true
        log("Restored editor cursor and UI input mode after cursor visibility was reset.")
    end
    for _, hint in ipairs(ui.hints) do
        local visibility = hint.field:GetText():ToString() == "" and 3 or 1
        if hint.visibility ~= visibility then
            hint.visibility = visibility
            hint.label:SetVisibility(visibility)
        end
    end
    -- A successful async request is not proof a texture exists yet. Once a card is fully
    -- shown it is skipped, so steady-state ticks only touch cards that are still loading.
    local sampled = false
    for _, card in ipairs(ui.cards) do
        if card.item and not card.settled and Inventory.valid(card.image) then
            local ready = Inventory.iconReady(card.image)
            local group = card.item.equipment
            local needsFraming = group == "accessory" or group == "medicine"
            if ready and needsFraming and not card.framed then
                local texture = card.image.Brush.ResourceObject
                local key = texture:GetFullName()
                local frame = gearIconFrames[key]
                if frame == nil and not sampled and not gearIconSamplingFailed then
                    sampled = true
                    local ok, result = pcall(Inventory.measureIcon, State.context, texture)
                    if ok then
                        frame = result or false
                        gearIconFrames[key] = frame
                        log(string.format("Gear icon framing id=%s frame=%s texture=%s", card.item.id,
                            frame and string.format("%.8f,%.8f,%.8f", frame.scale, frame.x, frame.y)
                                or "unchanged", key))
                    else
                        gearIconSamplingFailed = true
                        log("Gear icon framing unavailable: " .. tostring(result))
                    end
                end
                if frame then
                    local size = ui.activeGrid.icon
                    card.image:SetRenderTransformPivot({ X = 0.5, Y = 0.5 })
                    card.image:SetRenderScale({ X = frame.scale, Y = frame.scale })
                    card.image:SetRenderTranslation({ X = frame.x * size, Y = frame.y * size })
                end
                card.framed = frame ~= nil or gearIconSamplingFailed
            end
            local visible = ready and (not needsFraming or card.framed)
            local opacity = visible and 1 or 0
            if card.opacity ~= opacity then
                card.opacity = opacity
                card.image:SetOpacity(opacity)
            end
            if visible then card.settled = true end
        end
    end
    if State.selected then
        local ready = Inventory.iconReady(ui.detailIcon)
        if ui.detailOpacity ~= ready then
            ui.detailOpacity = ready
            ui.detailIcon:SetOpacity(ready and 1 or 0)
        end
        if ready and ui.inspectGearIcon then
            local brush = ui.detailIcon.Brush
            log(string.format("Equipment icon id=%s brush=%.0fx%.0f texture=%s",
                ui.inspectGearIcon, brush.ImageSize.X, brush.ImageSize.Y, brush.ResourceObject:GetFullName()))
            ui.inspectGearIcon = nil
        end
    end
    ui.languageClock = ui.languageClock + Config.refresh_ms
    if ui.languageClock >= 900 then
        ui.languageClock = 0
        local language = Inventory.language(State.context)
        if language ~= State.language then
            State.language = language; State.rows = catalogRows()
            refreshLabels()
            filterRows(); render(); log(words().language .. ": " .. language)
            ui.search:SetKeyboardFocus()
        end
    end
    if ui.screen == "browse" then
        local showReadOnly = ui.readOnlyToggle:IsChecked()
        if showReadOnly ~= State.showReadOnly then
            State.showReadOnly = showReadOnly
            filterRows(); render()
            log("Show read-only=" .. tostring(showReadOnly) .. "; matches=" .. #State.filtered)
        end
        local unownedOnly = ui.unownedToggle:IsChecked()
        if unownedOnly ~= State.unownedOnly then
            State.unownedOnly = unownedOnly
            filterRows(); render()
            log("Unowned only=" .. tostring(unownedOnly) .. "; matches=" .. #State.filtered)
        end
        if ui.search:GetText():ToString() ~= State.query then filterRows(); render() end
    end
end
local function toggleMenu()
    if State.ui then closeMenu(); return end
    local startedAt = os.time and os.time()
    State.context = Inventory.context()
    assert(not State.context.controller.bShowMouseCursor, "Close other game menus first.")
    -- Read-only mode never writes save data, including this automatic repair.
    if not Config.read_only then
        local repaired = Inventory.repairWeaponReincarnation(State.context.backpack)
        if repaired > 0 then log("Repaired " .. repaired .. " weapon reincarnation counters on open.") end
    end
    State.language = Inventory.language(State.context); State.rows = catalogRows()
    State.page, State.selected, State.revert = 1, nil, nil
    local ui = makeUI(State.context); filterRows(); render()
    -- A one-shot chain stops naturally on close even if cancellation fails.
    local refresh
    refresh = function()
        ui.timer = nil
        if State.ui ~= ui then return end
        local ok, reason = xpcall(function() tick(ui) end, debug.traceback)
        if not ok then fail(reason) end
        if ok and State.ui == ui then ui.timer = ExecuteInGameThreadWithDelay(Config.refresh_ms, refresh) end
    end
    ui.timer = ExecuteInGameThreadWithDelay(Config.refresh_ms, refresh)
    if Config.read_only then message(words().readOnly) end
    log(string.format("Opened · game language=%s editor=%s · %d catalog items · %s",
        State.language, View.editorLanguage(State.language), #State.rows,
        startedAt and string.format("%ds", os.time() - startedAt) or "n/a"))
end
local function routeClick()
    if not State.ui then return end
    -- Route native key-down clicks by Slate hover; no fake Lua multicast binding.
    local screen = State.ui.dialogOpen or State.ui.screen
    for _, actions in ipairs({ State.ui.fixedActions, State.ui.rowActions }) do
        for _, entry in ipairs(actions) do
            if (entry.screen == screen or (not entry.screen and not State.ui.dialogOpen))
                and entry.button:GetVisibility() == 0 and entry.button:GetIsEnabled() and entry.button:IsHovered() then
                entry.action(); return
            end
        end
    end
end
local function routeEnter()
    local ui = State.ui
    if not ui or ui.dialogOpen then return end
    if ui.screen == "browse" then
        if ui.search:HasKeyboardFocus() or ui.search:HasFocusedDescendants() then filterRows(); render() end
        return
    end
    if ui.screen == "detail" then
        if ui.revert:GetVisibility() == 0 and ui.revert:GetIsEnabled() and ui.revert:IsHovered() then
            revertSelected()
            return
        end
        if ui.amount:HasKeyboardFocus() or ui.amount:HasFocusedDescendants()
            or (ui.add:GetIsEnabled() and ui.add:HasKeyboardFocus()) then addSelected() end
    end
end
local function schedule(action, openOnly)
    ExecuteInGameThread(function()
        if openOnly and not State.ui then return end
        local ok, reason = xpcall(action, debug.traceback)
        if not ok then fail(reason) end
    end)
end
assert(type(Config.refresh_ms) == "number" and Config.refresh_ms >= 100 and Config.refresh_ms <= 1000,
    "refresh_ms must be between 100 and 1000.")
local bindings = { { Key[Config.open_key], toggleMenu, false },
    { Key.LEFT_MOUSE_BUTTON, routeClick, true }, { Key.RETURN, routeEnter, true } }
local seen = {}
for _, entry in ipairs(bindings) do
    assert(entry[1] and not seen[entry[1]] and not IsKeyBindRegistered(entry[1], {}), "Invalid or occupied editor binding.")
    seen[entry[1]] = true
end
for _, entry in ipairs(bindings) do
    local key, action, openOnly = entry[1], entry[2], entry[3]
    RegisterKeyBindAsync(key, {}, function() schedule(action, openOnly) end)
end
RegisterLoadMapPreHook(function()
    catalogCache = nil
    closeMenu()
end)

-- In NG+, re-acquiring an owned weapon (AddWeaponItem) resets its duplicate counter to the current
-- cycle, e.g. a level-37 weapon drops from +2 to +1. Restore the counter that the level requires after
-- the game's own reincarnation updates and weapon grants.
local lastReincarnationRepair = 0
local function hookObject(value)
    if value == nil then return nil end
    local ok, inner = pcall(function() return value:get() end)
    if ok and inner ~= nil then return inner end
    return value
end
local function repairReincarnationHook(name, self)
    local now = os and os.clock and os.clock()
    if now then
        if now - lastReincarnationRepair < 0.25 then
            log("Reincarnation hook " .. name .. " fired; skipped (ran under 0.25s ago).")
            return
        end
        lastReincarnationRepair = now
    end
    local repaired = 0
    local ok, reason = pcall(function()
        local backpack = hookObject(self)
        if Inventory.valid(backpack) then repaired = Inventory.repairWeaponReincarnation(backpack) end
    end)
    if not ok then log("Reincarnation repair failed via " .. name .. ": " .. tostring(reason)) return end
    if repaired > 0 then log(string.format("Reincarnation hook %s repaired %d weapon(s).", name, repaired)) end
end
local function noopHook() end
-- PushWeaponToInventory is a delegate, not a UFunction, so it cannot be hooked; AddWeaponItem
-- covers weapon grants. Read-only mode installs no hooks, so it never writes save data.
if Config.read_only then
    log("Reincarnation hooks skipped: read-only mode.")
else
    for _, name in ipairs({ "UpdateItemsReincarnationToCurrentCycle", "UpdateAllOwnedItemsReincarnationToCurrentCycle",
        "AddWeaponItem" }) do
        local path = "/Script/ProjectPBZ.PBZBackPackSubsystem:" .. name
        local ok, reason = pcall(RegisterHook, path, noopHook, function(self) repairReincarnationHook(name, self) end)
        log(string.format("Reincarnation hook %s: %s", name, tostring(ok and "ok" or reason)))
    end
end

log("Loaded " .. VERSION .. ". Open=" .. Config.open_key .. " read_only=" .. tostring(Config.read_only)
    .. "; mouse selection, Enter adds once, accessory polish revert, localized catalog.")
