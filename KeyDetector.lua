-- Key Detector Addon
-- Detects last key pressed and checks if mouse is over a party frame

local KeyDetector = CreateFrame("Frame")
local lastKey = "None"
local mouseOverFrame = nil
local mouseOverUnit = nil
local lastKeyPressTime = 0

-- Record keeping for buff slots on each party member
local recordKeeping = {
    party1 = { slot1 = "empty", slot2 = "empty", slot3 = "empty", slot4 = "empty", slot5 = "empty" },
    party2 = { slot1 = "empty", slot2 = "empty", slot3 = "empty", slot4 = "empty", slot5 = "empty" },
    party3 = { slot1 = "empty", slot2 = "empty", slot3 = "empty", slot4 = "empty", slot5 = "empty" },
    party4 = { slot1 = "empty", slot2 = "empty", slot3 = "empty", slot4 = "empty", slot5 = "empty" },
    party5 = { slot1 = "empty", slot2 = "empty", slot3 = "empty", slot4 = "empty", slot5 = "empty" },
}

-- Store buff icon frames organized by party member
local buffFramesByParty = {
    party1 = {},
    party2 = {},
    party3 = {},
    party4 = {},
    party5 = {},
}

-- Create a display frame to show the information
local displayFrame = CreateFrame("Frame", "KeyDetectorDisplay", UIParent, "BackdropTemplate")
displayFrame:SetSize(300, 100)
displayFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
displayFrame:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 32,
    edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 }
})
displayFrame:SetMovable(true)
displayFrame:EnableMouse(true)
displayFrame:RegisterForDrag("LeftButton")
displayFrame:SetScript("OnDragStart", displayFrame.StartMoving)
displayFrame:SetScript("OnDragStop", displayFrame.StopMovingOrSizing)

-- Title text
local titleText = displayFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
titleText:SetPoint("TOP", displayFrame, "TOP", 0, -15)
titleText:SetText("Key Detector")

-- Last key text
local keyText = displayFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
keyText:SetPoint("TOP", titleText, "BOTTOM", 0, -10)
keyText:SetText("Last Key: None")

-- Mouse over text
local mouseText = displayFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
mouseText:SetPoint("TOP", keyText, "BOTTOM", 0, -5)
mouseText:SetText("Mouse Over: None")

-- Unit text
local unitText = displayFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
unitText:SetPoint("TOP", mouseText, "BOTTOM", 0, -5)
unitText:SetText("Unit: None")

-- Function to update the display
local function UpdateDisplay()
    keyText:SetText("Last Key: " .. (lastKey or "None"))
    mouseText:SetText("Mouse Over: " .. (mouseOverFrame and mouseOverFrame:GetName() or "None"))
    unitText:SetText("Unit: " .. (mouseOverUnit or "None"))
end

-- Function to check if mouse is over a party frame
local function CheckMouseOverFrame()
    mouseOverFrame = nil
    mouseOverUnit = nil

    -- Check party frames (party1-4)
    for i = 1, 5 do
        local partyFrame = _G["CompactPartyFrameMember" .. i]
        if partyFrame and partyFrame:IsMouseMotionFocus() then
            mouseOverFrame = partyFrame
            mouseOverUnit = "party" .. i
            UpdateDisplay()
            return
        end
    end

    -- Check raid frames (raid1-40)
    for i = 1, 40 do
        local raidFrame = _G["CompactRaidFrame" .. i]
        if raidFrame and raidFrame:IsMouseMotionFocus() then
            mouseOverFrame = raidFrame
            mouseOverUnit = raidFrame.unit or ("raid" .. i)
            UpdateDisplay()
            return
        end
    end
end

-- Function to reposition all buffs based on their associated key
local function RepositionAllBuffs()
    for partyNum = 1, 5 do
        local partyUnit = "party" .. partyNum
        local buffs = buffFramesByParty[partyUnit]
        -- DevTool:AddData(buffs, "repositioning all buffs")

        if buffs and #buffs > 0 then
            -- Store all buff positions first
            local buffPositions = {}
            for i = 1, #buffs do
                local buffFrameName = "CompactPartyFrameMember" .. partyNum .. "Buff1"
                local buffFrame = _G[buffFrameName]
                if buffFrame then
                    local point, relativeTo, relativePoint, x, y = buffFrame:GetPoint(1)
                    buffPositions[i] = {
                        point = point,
                        relativeTo = relativeTo,
                        relativePoint = relativePoint,
                        x = x,
                        y = y
                    }
                end
            end
            if partyNum == 2 then
                DevTool:AddData(buffPositions, "buff positions for " .. partyUnit)
            end
            -- Track which slots are taken
            local slotAssignments = {}  -- Maps buff index to target slot
            local slotsOccupied = {}    -- Tracks which slots are already assigned

            -- First pass: Assign buffs with keyPressed to their target slots
            for i, buffData in ipairs(buffs) do
                local targetSlot = nil

                if buffData.keyPressed == "R" then
                    targetSlot = 1
                elseif buffData.keyPressed then
                    -- Any other key - find next available slot starting from 2
                    for slot = 2, #buffs do
                        if not slotsOccupied[slot] then
                            targetSlot = slot
                            break
                        end
                    end
                end

                if targetSlot then
                    slotAssignments[i] = targetSlot
                    slotsOccupied[targetSlot] = true
                end
            end

            -- Second pass: Assign remaining buffs (without keyPressed) to available slots
            for i, buffData in ipairs(buffs) do
                if not slotAssignments[i] then
                    -- Find next available slot
                    for slot = 1, #buffs do
                        if not slotsOccupied[slot] then
                            slotAssignments[i] = slot
                            slotsOccupied[slot] = true
                            break
                        end
                    end
                end
            end

            DevTool:AddData({
                buffs = buffs,
                slotAssignments = slotAssignments
            }, "Slot assignments for " .. partyUnit)

            -- Third pass: Move buffs to their assigned slots
            for i, buffData in ipairs(buffs) do
                local targetSlot = slotAssignments[i]

                if targetSlot and buffData.index ~= targetSlot and buffPositions[targetSlot] then
                    local currentFrame = buffData.frame
                    local targetPos = buffPositions[targetSlot]

                    DevTool:AddData({
                        partyUnit = partyUnit,
                        buffName = buffData.name,
                        keyPressed = buffData.keyPressed or "none",
                        currentIndex = buffData.index,
                        targetSlot = targetSlot
                    }, "Repositioning buff")

                    -- Move the buff to the target slot position
                    -- currentFrame:ClearAllPoints()
                    -- currentFrame:SetPoint(targetPos.point, targetPos.relativeTo, targetPos.relativePoint, -20 * targetSlot - 1, targetPos.y)
                    local buffWidth = currentFrame:GetWidth()
                    local spacing = 2  -- pixels between buffs
                    local xOffset = (buffWidth + spacing) * (targetSlot - 1) * -1
                    local partyFrame = _G["CompactPartyFrameMember" .. partyNum]

                    currentFrame:ClearAllPoints()
                    currentFrame:SetPoint("BOTTOMRIGHT", partyFrame, "BOTTOMRIGHT", xOffset, 0)
                end
            end
        end
    end
end

-- Main logic to handle new buffs
local function handleAuraUpdates(_, event, unit, data)
    -- Check if this event has added or updated auras (regardless of timing)
    if not unit:find("party") and not unit:find("player") then return end
    local isUserAction = false

    if data and (data.addedAuras or data.updatedAuraInstanceIDs) then
        isUserAction = true
    end

    DevTool:AddData({
        event = event,
        unit = unit,
        isUserAction = isUserAction,
        keyPressed = lastKey,
        hasAddedAuras = data and data.addedAuras ~= nil,
        hasUpdatedAuras = data and data.updatedAuraInstanceIDs ~= nil
    }, "Event Info: " .. (unit or "unknown"))

    -- Store previous state before scanning
    local previousBuffFrames = {}
    for partyUnit, buffs in pairs(buffFramesByParty) do
        previousBuffFrames[partyUnit] = {}
        for i, buffData in ipairs(buffs) do
            previousBuffFrames[partyUnit][i] = buffData
        end
    end


    -- Collect current state of all buffs on all party frames
    for partyNum = 1, 5 do
        local partyUnit = "party" .. partyNum
        local previousBuffs = previousBuffFrames[partyUnit] or {}

        -- Build a map of previous buffs by frameName for quick lookup
        local previousBuffMap = {}
        for _, prevBuff in ipairs(previousBuffs) do
            if prevBuff.frameName then
                previousBuffMap[prevBuff.frameName] = prevBuff
            end
        end

        -- Clear and rebuild the buff list for this party member
        buffFramesByParty[partyUnit] = {}

        -- Scan all buff frames for this party member
        for buffIndex = 1, 32 do
            local buffFrameName = "CompactPartyFrameMember" .. partyNum .. "Buff" .. buffIndex
            local buffFrame = _G[buffFrameName]

            if buffFrame and buffFrame:IsShown() then
                -- Create buff data
                local buffData = {
                    frame = buffFrame,
                    frameName = buffFrameName,
                    index = buffIndex
                }

                -- Check if this buff existed before (by frameName)
                local previousBuff = previousBuffMap[buffFrameName]
                if previousBuff then
                    -- Preserve keyPressed and addedAt from previous state
                    buffData.keyPressed = previousBuff.keyPressed
                    buffData.addedAt = previousBuff.addedAt
                else
                    -- This is a new buff - associate key if it's a user action
                    if isUserAction then
                        buffData.keyPressed = lastKey
                        buffData.addedAt = GetTime()
                    end
                end

                table.insert(buffFramesByParty[partyUnit], buffData)
            else
                -- Buffs are sequential, stop when we hit a hidden one
                break
            end
        end
    end

    -- Compare current state vs previous state to detect changes
    local changes = {}
    local hasChanges = false

    for partyNum = 1, 5 do
        local partyUnit = "party" .. partyNum
        local currentBuffs = buffFramesByParty[partyUnit]
        local previousBuffs = previousBuffFrames[partyUnit] or {}

        -- Detect added buffs (by frameName)
        for _, currentBuff in ipairs(currentBuffs) do
            local foundInPrevious = false
            for _, prevBuff in ipairs(previousBuffs) do
                if currentBuff.frameName == prevBuff.frameName then
                    foundInPrevious = true
                    break
                end
            end

            if not foundInPrevious then
                hasChanges = true
                table.insert(changes, {
                    type = "added",
                    partyUnit = partyUnit,
                    buff = currentBuff
                })
            end
        end

        -- Detect removed buffs (by frameName)
        for _, prevBuff in ipairs(previousBuffs) do
            local foundInCurrent = false
            for _, currentBuff in ipairs(currentBuffs) do
                if prevBuff.frameName == currentBuff.frameName then
                    foundInCurrent = true
                    break
                end
            end

            if not foundInCurrent then
                hasChanges = true
                table.insert(changes, {
                    type = "removed",
                    partyUnit = partyUnit,
                    buff = prevBuff
                })
            end
        end
    end

    -- Log the changes
    if hasChanges then
        DevTool:AddData({
            event = event,
            unit = unit,
            changes = changes,
            currentState = buffFramesByParty
        }, "Buff Changes Detected")

        -- Reposition buffs after changes detected
        RepositionAllBuffs()
    end
end



-- Register for key events
KeyDetector:SetPropagateKeyboardInput(true)
KeyDetector:SetScript("OnKeyDown", function(self, key)
    lastKey = key
    lastKeyPressTime = GetTime()
    CheckMouseOverFrame()
end)

-- Update mouse position periodically
local elapsed = 0
KeyDetector:SetScript("OnUpdate", function(self, delta)
    elapsed = elapsed + delta
    if elapsed >= 0.1 then  -- Update every 0.1 seconds
        CheckMouseOverFrame()
        elapsed = 0
    end
end)


KeyDetector:RegisterEvent("UNIT_AURA")

KeyDetector:SetScript("OnEvent", function(...)
    handleAuraUpdates(...)
end)

-- Slash commands
SLASH_KEYDETECTOR1 = "/keydetector"
SLASH_KEYDETECTOR2 = "/kd"
SlashCmdList["KEYDETECTOR"] = function(msg)
    if msg == "show" then
        displayFrame:Show()
        print("|cFF00FF00[KeyDetector]|r Display shown")
    elseif msg == "hide" then
        displayFrame:Hide()
        print("|cFF00FF00[KeyDetector]|r Display hidden")
    elseif msg == "toggle" then
        if displayFrame:IsShown() then
            displayFrame:Hide()
            print("|cFF00FF00[KeyDetector]|r Display hidden")
        else
            displayFrame:Show()
            print("|cFF00FF00[KeyDetector]|r Display shown")
        end
    else
        print("|cFF00FF00[KeyDetector]|r Commands:")
        print("  /keydetector show - Show the display")
        print("  /keydetector hide - Hide the display")
        print("  /keydetector toggle - Toggle the display")
    end
end

print("|cFF00FF00[KeyDetector]|r Loaded! Use /keydetector or /kd for commands")

