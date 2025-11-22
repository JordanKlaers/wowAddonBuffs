-- Key Detector Addon
-- Detects last key pressed and checks if mouse is over a party frame

local KeyDetector = CreateFrame("Frame")
local keyPressData = {
    lastKey = nil,
    lastKeyPressTime = 0
}

local mouseOverFrame = nil
local mouseOverUnit = nil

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
    keyText:SetText("Last Key: " .. (keyPressData.lastKey or "None"))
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
        local result = {
            palcements = {}
        }
        if buffs and #buffs > 0 then
            DevTool:AddData(buffs, "calculating shift for existing buffs")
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
            -- if partyNum == 2 then
            --     DevTool:AddData(buffPositions, "buff positions for " .. partyUnit)
            -- end
            -- Track which slots are taken
            local slotAssignments = {}  -- Maps buff index to target slot
            local slotsOccupied = {}    -- Tracks which slots are already assigned

            -- First pass: Assign buffs with keyPressed to their target slots
            for i, buffData in ipairs(buffs) do
                local targetSlot = nil

                if buffData.frame.keyPressed == "R" then
                    result['palcements'][#result['palcements'] + 1] = {
                        buff = buffData,
                        frame = buffData.frame,
                        slot = 1,
                        immutableData = "index: " .. i .. " | Buff auraInstanceID: " .. buffData.auraInstanceID .. " | Buff Key: " .. buffData.keyPressed .. " | Frame auraInstanceID: " .. buffData.frame.auraInstanceID .. " | Frame Key: " .. buffData.frame.keyPressed
                    }
                    targetSlot = 1
                elseif buffData.frame.keyPressed == "F" then
                    targetSlot = 2
                    result['palcements'][#result['palcements'] + 1] = {
                        buff = buffData,
                        frame = buffData.frame,
                        slot = 2,
                        immutableData = "index: " .. i .. " | Buff auraInstanceID: " .. buffData.auraInstanceID .. " | Buff Key: " .. buffData.keyPressed .. " | Frame auraInstanceID: " .. buffData.frame.auraInstanceID .. " | Frame Key: " .. buffData.frame.keyPressed
                    }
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
                            result['palcements'][#result['palcements'] + 1] = {
                                buff = buffData,
                                frame = buffData.frame,
                                slot = slot,
                                immutableData = "index: " .. i .. " | Buff auraInstanceID: " .. buffData.auraInstanceID .. " | Buff Key: " .. buffData.keyPressed .. " | Frame auraInstanceID: " .. buffData.frame.auraInstanceID .. " | Frame Key: " .. buffData.frame.keyPressed
                            }
                            slotAssignments[i] = slot
                            slotsOccupied[slot] = true
                            break
                        end
                    end
                end
            end

            DevTool:AddData({
                result = result,
                slotAssignments = slotAssignments,
                slotsOccupied = slotsOccupied,
                buffs = buffs
            }, "Slot assignments for " .. partyUnit)

            -- Third pass: Move buffs to their assigned slots
            for i, buffData in ipairs(buffs) do
                local targetSlot = slotAssignments[i]
                -- TODO: Maybe dont use buff positions, instead use the slot number to calculate the position
                if targetSlot then
                    local currentFrame = buffData.frame
                    DevTool:AddData({
                        targetSlot = targetSlot,
                        buffPositions = buffPositions,
                        buffData = buffData,
                    }, 'repositioning buff')
                    -- DevTool:AddData({
                    --     partyUnit = partyUnit,
                    --     buffName = buffData.name,
                    --     keyPressed = buffData.keyPressed or "none",
                    --     currentIndex = buffData.index,
                    --     targetSlot = targetSlot
                    -- }, "Repositioning buff")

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

    -- DevTool:AddData({
    --     event = event,
    --     unit = unit,
    --     isUserAction = isUserAction,
    --     keyPressed = keyPressData.lastKey,
    --     hasAddedAuras = data and data.addedAuras ~= nil,
    --     hasUpdatedAuras = data and data.updatedAuraInstanceIDs ~= nil
    -- }, "Event Info: " .. (unit or "unknown"))

    -- Build a map of auraInstanceID to keyPressed from data.addedAuras
    local newAuraKeys = {}
    if isUserAction and data.addedAuras then
        for _, auraInfo in ipairs(data.addedAuras) do
            if auraInfo.auraInstanceID then
                newAuraKeys[auraInfo.auraInstanceID] = keyPressData.lastKey
            end
        end
    end

    -- Store previous state before scanning (map by auraInstanceID)
    local previousBuffMap = {}
    for partyUnit, buffs in pairs(buffFramesByParty) do
        for _, buffData in ipairs(buffs) do
            if buffData.auraInstanceID then
                previousBuffMap[buffData.auraInstanceID] = buffData
            end
        end
    end

    -- Collect current state of all buffs on all party frames
    for partyNum = 1, 5 do
        local partyUnit = "party" .. partyNum

        -- Clear and rebuild the buff list for this party member
        buffFramesByParty[partyUnit] = {}

        -- Scan all buff frames for this party member
        for buffIndex = 1, 32 do
            local buffFrameName = "CompactPartyFrameMember" .. partyNum .. "Buff" .. buffIndex
            local buffFrame = _G[buffFrameName]

            if buffFrame and buffFrame:IsShown() then
                -- Get auraInstanceID from the buff frame
                local auraInstanceID = buffFrame.auraInstanceID

                -- Create buff data
                local buffData = {
                    frame = buffFrame,
                    frameName = buffFrameName,
                    index = buffIndex,
                    auraInstanceID = auraInstanceID
                }

                -- Check if this auraInstanceID existed before
                local previousBuff = previousBuffMap[auraInstanceID]
                if previousBuff then
                    -- Preserve keyPressed and addedAt from previous state
                    buffData.keyPressed = previousBuff.keyPressed
                    buffData.addedAt = previousBuff.addedAt
                    buffFrame.keyPressed = previousBuff.keyPressed
                elseif newAuraKeys[auraInstanceID] then
                    -- This is a newly added aura - assign the key
                    buffFrame.keyPressed = newAuraKeys[auraInstanceID]
                    buffData.keyPressed = newAuraKeys[auraInstanceID]
                    buffData.addedAt = GetTime()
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

    -- Build sets of current and previous auraInstanceIDs
    local currentAuraIDs = {}
    local previousAuraIDs = {}

    for partyUnit, buffs in pairs(buffFramesByParty) do
        for _, buffData in ipairs(buffs) do
            if buffData.auraInstanceID then
                currentAuraIDs[buffData.auraInstanceID] = {
                    partyUnit = partyUnit,
                    buff = buffData
                }
            end
        end
    end

    for auraInstanceID, buffData in pairs(previousBuffMap) do
        previousAuraIDs[auraInstanceID] = true
    end

    -- Detect added buffs (by auraInstanceID)
    for auraInstanceID, data in pairs(currentAuraIDs) do
        if not previousAuraIDs[auraInstanceID] then
            hasChanges = true
            table.insert(changes, {
                type = "added",
                partyUnit = data.partyUnit,
                buff = data.buff
            })
        end
    end

    -- Detect removed buffs (by auraInstanceID)
    for auraInstanceID, _ in pairs(previousAuraIDs) do
        if not currentAuraIDs[auraInstanceID] then
            hasChanges = true
            local buffData = previousBuffMap[auraInstanceID]
            table.insert(changes, {
                type = "removed",
                auraInstanceID = auraInstanceID,
                buff = buffData
            })
        end
    end

    -- Log the changes
    if hasChanges then
        local result = ""
        for index, changes in ipairs(changes) do
            result = "index: " .. index .. " | Buff auraInstanceID: " .. changes.buff.auraInstanceID .. " | Buff Key: " .. changes.buff.keyPressed .. " | Frame auraInstanceID: " .. changes.buff.frame.auraInstanceID .. " | Frame Key: " .. changes.buff.frame.keyPressed
        end
        --DevTool:AddData(result, "Buff Changes Detected")
        DevTool:AddData({
            originalValues = result,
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
    keyPressData.lastKey = key
    keyPressData.lastKeyPressTime = GetTime()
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
KeyDetector:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")

local function doop(event, unit, cast, spellId)
    if (unit == "player") then
        DevTool:AddData({
            unit = unit,
            cast = cast,
            spellId = spellId
        }, "SPELLCAST_SUCCEEDED") 
    end
end

local function donk(_, event, unit, data)
    if (data and data.addedAuras) then
        for _, auraInfo in ipairs(data.addedAuras) do
            DevTool:AddData({
                auraInfo = auraInfo,
            }, "AURA INFO")
        end
    end
end

KeyDetector:SetScript("OnEvent", function(self, event, ...)
    if (event == "UNIT_AURA") then
        handleAuraUpdates(self, event,...)
    end
    if (event == "UNIT_SPELLCAST_SUCCEEDED") then
        doop(event, ...)
    end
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

--[[
    Buff Changes Detected
        previousBuffMap[auraInstanceID][1] shows:
            - auraInstanceID == 8734
            - keyPressed == "F"
            - frame.auraInstanceID == 8734
            - frame.keyPressed == "F"
    Calculating shift for existing buffs show the same information
    When I press "R" to apply rejuvination, the buff changes detected
        previousBuffMap[auraInstanceID][1] shows:
            - auraInstanceID == 11777
            - keyPressed == "R"
            - frame.auraInstanceID == 11777
            - frame.keyPressed == "R"
    


]]