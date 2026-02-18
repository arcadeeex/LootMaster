--[[
	LootMaster History UI Window
	Displays loot distribution history with filtering capabilities
]]--

local LootMaster = LibStub("AceAddon-3.0"):GetAddon("LootMaster")
local isRu = (GetLocale and GetLocale() == "ruRU")

-- Column definitions for history table
local historyScrollCols = {
    { ["name"] = isRu and "Дата" or "Date",        ["width"] = 150, ["align"] = "LEFT",   ["defaultsort"] = "desc", ["sort"] = "desc" },
    { ["name"] = isRu and "Предмет" or "Item",     ["width"] = 200, ["align"] = "LEFT" },
    { ["name"] = isRu and "Ур.пр." or "iLvl",      ["width"] = 50,  ["align"] = "CENTER" },
    { ["name"] = isRu and "Получил" or "Recipient",["width"] = 120, ["align"] = "LEFT" },
    { ["name"] = isRu and "Ранг" or "Rank",        ["width"] = 100, ["align"] = "LEFT" },
    { ["name"] = isRu and "Рейд" or "Raid",        ["width"] = 150, ["align"] = "LEFT" },
    { ["name"] = isRu and "Выдал" or "ML",         ["width"] = 100, ["align"] = "LEFT" },
}

function LootMaster:ShowHistoryFrame()
    local frame = self.historyFrame
    
    if not frame then
        -- Create main frame
        frame = CreateFrame("Frame", "LootMasterHistoryFrame", UIParent)
        frame:Hide()
        frame:SetWidth(920) -- Increased to fit all 5 filter fields
        frame:SetHeight(530) -- Slightly taller so list and count text don't overlap
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        frame:EnableMouse()
        frame:SetMovable(true)
        frame:SetFrameStrata("DIALOG")
        frame:SetToplevel(true)
        frame:SetBackdrop({
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 64, edgeSize = 12,
            insets = { left = 2, right = 1, top = 2, bottom = 2 }
        })
        frame:SetBackdropColor(0.12, 0.12, 0.14, 1)
        frame:SetBackdropBorderColor(0.35, 0.35, 0.4, 0.8)
        
        frame:SetScript("OnMouseDown", function() frame:StartMoving() end)
        frame:SetScript("OnMouseUp", function() frame:StopMovingOrSizing() end)
        
        -- Title frame
        local titleFrame = CreateFrame("Frame", nil, frame)
        titleFrame:SetBackdrop({
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 64, edgeSize = 12,
            insets = { left = 2, right = 1, top = 2, bottom = 2 }
        })
        titleFrame:SetBackdropColor(0.08, 0.08, 0.1, 1)
        titleFrame:SetHeight(22)
        titleFrame:EnableMouse()
        titleFrame:SetMovable(true)
        titleFrame:SetPoint("LEFT", frame, "TOPLEFT", 20, 0)
        titleFrame:SetPoint("RIGHT", frame, "TOPRIGHT", -20, 0)
        
        titleFrame:SetScript("OnMouseDown", function() frame:StartMoving() end)
        titleFrame:SetScript("OnMouseUp", function() frame:StopMovingOrSizing() end)
        
        local titletext = titleFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        titletext:SetPoint("CENTER", titleFrame, "CENTER", 0, 1)
        titletext:SetText(isRu and "История раздачи лута" or "Loot Distribution History")
        frame.titleFrame = titleFrame
        
        -- Filter frame
        local filterFrame = CreateFrame("Frame", nil, frame)
        filterFrame:SetHeight(80)
        filterFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -30)
        filterFrame:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -30)
        
        -- Filter labels and editboxes
        local filterLabels = {}
        local filterBoxes = {}
        local filterNames = {
            {key = "recipient", label = isRu and "Игрок:" or "Recipient:", width = 120},
            {key = "item", label = isRu and "Предмет:" or "Item:", width = 200},
            {key = "zone", label = isRu and "Рейд:" or "Raid:", width = 150},
            {key = "date", label = isRu and "Дата:" or "Date:", width = 120},
            {key = "looter", label = isRu and "Выдал:" or "Looter:", width = 120}
        }
        
        local xOffset = 0
        for i, filterData in ipairs(filterNames) do
            -- Label
            local label = filterFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            label:SetPoint("TOPLEFT", filterFrame, "TOPLEFT", xOffset, 0)
            label:SetText(filterData.label)
            filterLabels[filterData.key] = label
            
            -- EditBox
            local ebFrame = CreateFrame("Frame", nil, filterFrame)
            ebFrame:SetHeight(20)
            ebFrame:SetWidth(filterData.width)
            ebFrame:SetBackdrop({
                bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true, tileSize = 64, edgeSize = 8,
                insets = { left = 2, right = 1, top = 2, bottom = 2 }
            })
            ebFrame:SetBackdropColor(0.18, 0.18, 0.2, 1)
            ebFrame:SetBackdropBorderColor(0.4, 0.4, 0.45, 1)
            ebFrame:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -2)
            
            local editBox = CreateFrame("EditBox", nil, ebFrame)
            editBox:SetHistoryLines(1)
            editBox:SetMaxLetters(100)
            editBox:SetAutoFocus(false)
            editBox:SetPoint("TOPLEFT", ebFrame, "TOPLEFT", 6, -1)
            editBox:SetPoint("BOTTOMRIGHT", ebFrame, "BOTTOMRIGHT", -6, 1)
            editBox:SetFontObject('GameFontHighlightSmall')
            editBox:SetScript("OnEscapePressed", function() editBox:ClearFocus() end)
            editBox:SetScript("OnEnterPressed", function() 
                editBox:ClearFocus()
                self:UpdateHistoryDisplay()
            end)
            editBox:SetScript("OnTextChanged", function() 
                self:UpdateHistoryDisplay()
            end)
            
            filterBoxes[filterData.key] = editBox
            xOffset = xOffset + filterData.width + 20
        end
        
        frame.filterBoxes = filterBoxes
        
        -- ScrollingTable for history
        if not ScrollingTable then
            self:Print(isRu and "Ошибка: ScrollingTable не загружен!" or "Error: ScrollingTable not loaded!")
            frame:Hide()
            return
        end
        
        local ROW_H = 20
        local TABLE_TOP_OFFSET = 30 + 80 + 10   -- title + filter + gap
        local TABLE_BOTTOM_MARGIN = 88         -- space for count text + buttons (avoid overlap)
        local availableH = frame:GetHeight() - TABLE_TOP_OFFSET - TABLE_BOTTOM_MARGIN
        local displayRows = math.max(1, math.min(20, math.floor(availableH / ROW_H)))
        
        local sstScroll = ScrollingTable:CreateST(historyScrollCols, displayRows, ROW_H, nil, frame)
        sstScroll.frame:SetPoint("TOPLEFT", filterFrame, "BOTTOMLEFT", 0, -10)
        sstScroll.frame:SetPoint("RIGHT", frame, "RIGHT", -30, 0)
        sstScroll.frame:SetHeight(displayRows * ROW_H + 10)
        frame.sstScroll = sstScroll
        
        -- Buttons
        local btnClearFilters = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        btnClearFilters:SetScript("OnClick", function()
            for key, box in pairs(frame.filterBoxes) do
                box:SetText("")
            end
            self:UpdateHistoryDisplay()
        end)
        btnClearFilters:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 15) -- More space from bottom
        btnClearFilters:SetHeight(25)
        btnClearFilters:SetWidth(isRu and 200 or 120)
        btnClearFilters:SetText(isRu and "Очистить фильтры" or "Clear Filters")
        LootMaster:StyleDarkButton(btnClearFilters)
        frame.btnClearFilters = btnClearFilters
        
        local btnDeleteSelected = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        btnDeleteSelected:SetScript("OnClick", function()
            local selected = frame.selectedHistoryRow
            if selected and selected > 0 then
                local filtered = self:GetFilteredHistory(
                    frame.filterBoxes.recipient:GetText(),
                    frame.filterBoxes.item:GetText(),
                    frame.filterBoxes.zone:GetText(),
                    frame.filterBoxes.date:GetText(),
                    frame.filterBoxes.looter:GetText()
                )
                if filtered[selected] then
                    local history = self.db.profile.lootHistory or {}
                    for i, entry in ipairs(history) do
                        if entry == filtered[selected] then
                            self:DeleteHistoryEntry(i)
                            frame.selectedHistoryRow = nil
                            self:UpdateHistoryDisplay()
                            break
                        end
                    end
                end
            end
        end)
        btnDeleteSelected:SetPoint("LEFT", btnClearFilters, "RIGHT", isRu and 20 or 10, 0)
        btnDeleteSelected:SetHeight(25)
        btnDeleteSelected:SetWidth(isRu and 200 or 120)
        btnDeleteSelected:SetText(isRu and "Удалить выбранное" or "Delete Selected")
        LootMaster:StyleDarkButton(btnDeleteSelected)
        frame.btnDeleteSelected = btnDeleteSelected
        
        local btnClearAll = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        btnClearAll:SetScript("OnClick", function()
            StaticPopup_Show("EPGPLM_CLEAR_HISTORY")
        end)
        btnClearAll:SetPoint("LEFT", btnDeleteSelected, "RIGHT", isRu and 20 or 10, 0)
        btnClearAll:SetHeight(25)
        btnClearAll:SetWidth(isRu and 150 or 120)
        btnClearAll:SetText(isRu and "Очистить всё" or "Clear All")
        LootMaster:StyleDarkButton(btnClearAll)
        frame.btnClearAll = btnClearAll
        
        local btnClose = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        btnClose:SetScript("OnClick", function()
            frame:Hide()
        end)
        btnClose:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 10)
        btnClose:SetHeight(25)
        btnClose:SetWidth(100)
        btnClose:SetText(isRu and "Закрыть" or "Close")
        LootMaster:StyleDarkButton(btnClose)
        frame.btnClose = btnClose
        
        -- Count label: just below the list frame with a small gap so it doesn't overlap
        local lblCount = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        lblCount:SetPoint("TOP", sstScroll.frame, "BOTTOM", 0, -8)
        lblCount:SetPoint("LEFT", frame, "LEFT", 10, 0)
        lblCount:SetPoint("RIGHT", frame, "RIGHT", -30, 0)
        lblCount:SetTextColor(1, 1, 1)
        frame.lblCount = lblCount
        
        -- Re-apply flat buttons every time window is shown (prevents revert to default style)
        frame:SetScript("OnShow", function()
            if frame.btnClearFilters then LootMaster:StyleDarkButton(frame.btnClearFilters) end
            if frame.btnDeleteSelected then LootMaster:StyleDarkButton(frame.btnDeleteSelected) end
            if frame.btnClearAll then LootMaster:StyleDarkButton(frame.btnClearAll) end
            if frame.btnClose then LootMaster:StyleDarkButton(frame.btnClose) end
        end)
        
        self.historyFrame = frame
    end
    
    -- Re-apply flat style so buttons stay flat (avoid old style reappearing)
    LootMaster:StyleDarkButton(frame.btnClearFilters)
    LootMaster:StyleDarkButton(frame.btnDeleteSelected)
    LootMaster:StyleDarkButton(frame.btnClearAll)
    LootMaster:StyleDarkButton(frame.btnClose)
    
    self:UpdateHistoryDisplay()
    frame:Show()
end

function LootMaster:ReapplyHistoryButtonStyles()
    if not self.historyFrame or not self.historyFrame:IsVisible() then return end
    local f = self.historyFrame
    if f.btnClearFilters then LootMaster:StyleDarkButton(f.btnClearFilters) end
    if f.btnDeleteSelected then LootMaster:StyleDarkButton(f.btnDeleteSelected) end
    if f.btnClearAll then LootMaster:StyleDarkButton(f.btnClearAll) end
    if f.btnClose then LootMaster:StyleDarkButton(f.btnClose) end
end

function LootMaster:UpdateHistoryDisplay()
    if not self.historyFrame then return end
    
    local frame = self.historyFrame
    -- Re-apply flat style every update so history buttons stay flat
    LootMaster:StyleDarkButton(frame.btnClearFilters)
    LootMaster:StyleDarkButton(frame.btnDeleteSelected)
    LootMaster:StyleDarkButton(frame.btnClearAll)
    LootMaster:StyleDarkButton(frame.btnClose)
    
    -- Delayed re-apply so buttons stay flat after any UI refresh that might reset them
    self:ScheduleTimer("ReapplyHistoryButtonStyles", 0.1)
    
    local filtered = self:GetFilteredHistory(
        frame.filterBoxes.recipient:GetText(),
        frame.filterBoxes.item:GetText(),
        frame.filterBoxes.zone:GetText(),
        frame.filterBoxes.date:GetText(),
        frame.filterBoxes.looter:GetText()
    )
    
    -- Convert to ScrollingTable format (lib-st passes rowFrame, button to onclick)
    local tableData = {}
    for i, entry in ipairs(filtered) do
        local rowIndex = i
        local row = {
            ["cols"] = {
                {["value"] = entry.dateStr or ""},
                {["value"] = entry.itemLink or entry.itemName or ""},
                {["value"] = entry.itemLevel or 0},
                {["value"] = entry.recipient or ""},
                {["value"] = entry.recipientRank or ""},
                {["value"] = entry.zoneName or ""},
                {["value"] = entry.mlName or ""}
            },
            ["onclick"] = function(rowFrame, button)
                if button == "RightButton" then
                    local history = self.db.profile.lootHistory or {}
                    for j, origEntry in ipairs(history) do
                        if origEntry == filtered[rowIndex] then
                            self:DeleteHistoryEntry(j)
                            if frame.selectedHistoryRow == rowIndex then frame.selectedHistoryRow = nil end
                            self:UpdateHistoryDisplay()
                            break
                        end
                    end
                else
                    -- Left click: toggle selection
                    if frame.selectedHistoryRow == rowIndex then
                        -- Already selected, deselect
                        frame.selectedHistoryRow = nil
                    else
                        -- Select this row
                        frame.selectedHistoryRow = rowIndex
                    end
                    self:UpdateHistoryDisplay()
                end
            end,
            ["onenter"] = function()
                if filtered[rowIndex] and filtered[rowIndex].itemLink then
                    GameTooltip:SetOwner(frame, "ANCHOR_CURSOR")
                    GameTooltip:SetHyperlink(filtered[rowIndex].itemLink)
                    GameTooltip:Show()
                end
            end,
            ["onleave"] = function()
                GameTooltip:Hide()
            end
        }
        if frame.selectedHistoryRow == rowIndex then
            row.color = { ["r"] = 0.3, ["g"] = 0.5, ["b"] = 0.9, ["a"] = 0.5 }
        end
        table.insert(tableData, row)
    end
    
    frame.sstScroll:SetData(tableData)
    frame.sstScroll:SortData()
    frame.sstScroll:DoFilter()
    
    -- Update count display
    local totalCount = #(self.db.profile.lootHistory or {})
    local filteredCount = #filtered
    if filteredCount == totalCount then
        frame.lblCount:SetText(format(isRu and "Всего записей: %d" or "Total entries: %d", totalCount))
    else
        frame.lblCount:SetText(format(isRu and "Показано: %d из %d" or "Showing: %d of %d", filteredCount, totalCount))
    end
end

-- Static popup for clearing all history
StaticPopupDialogs["EPGPLM_CLEAR_HISTORY"] = {
    text = isRu and "Вы уверены, что хотите очистить всю историю раздачи лута? Это действие нельзя отменить." or "Are you sure you want to clear all loot history? This cannot be undone.",
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        LootMaster:ClearHistory()
        if LootMaster.historyFrame then
            LootMaster.historyFrame.selectedHistoryRow = nil
            LootMaster:UpdateHistoryDisplay()
        end
    end,
    timeout = 0,
    hideOnEscape = 1,
    whileDead = 1
}
