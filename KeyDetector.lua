-- Key Detector Addon
-- Detects last key pressed and checks if mouse is over a party frame
local saveNextAura = false
local KeyDetector = CreateFrame("Frame")
local keyPressData = {
    lastKey = nil,
    lastKeyPressTime = 0,
    lastSuccessfulSpellId = nil,
    successfulSpellIds = {},  -- List of spellIds for queued spells
    keysAwaitingBuffPairing = {},
    pendingKey = nil,  -- Key waiting for spell validation
    pendingKeyData = nil  -- Data associated with pending key
}
local lastAura = nil
local batchFrame = CreateFrame("Frame")
local pendingUpdates = {}
local batchScheduled = false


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
    DevTool:AddData(buffFramesByParty, "Repositioning all buffs")
    for partyNum = 1, 5 do
        local partyUnit = "party" .. partyNum
        local buffs = buffFramesByParty[partyUnit]
        local result = {
            palcements = {}
        }
        if buffs and #buffs > 0 then
            --DevTool:AddData(buffs, "calculating shift for existing buffs")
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

            -- Track which slots are taken
            local slotAssignments = {}  -- Maps buff index to target slot
            local slotsOccupied = {}    -- Tracks which slots are already assigned

            -- First pass: Assign buffs with keyPressed to their target slots
            for i, buffData in ipairs(buffs) do
                local targetSlot = nil
                local keyData = buffData.frame.keyData
                if keyData and keyData.spellId == 774 then
                    result['palcements'][#result['palcements'] + 1] = {
                        buff = buffData,
                        frame = buffData.frame,
                        slot = 1,
                        immutableData = "index: " .. i .. " | Buff auraInstanceID: " .. buffData.auraInstanceID .. " | Buff Key: " .. (buffData.keyPressed or "none") .. " | Frame auraInstanceID: " .. buffData.frame.auraInstanceID .. " | Frame Key: " .. (buffData.frame.keyPressed or "none")
                    }
                    targetSlot = 1
                elseif keyData and keyData.spellId == 8936 then
                    targetSlot = 2
                    result['palcements'][#result['palcements'] + 1] = {
                        buff = buffData,
                        frame = buffData.frame,
                        slot = 2,
                        immutableData = "index: " .. i .. " | Buff auraInstanceID: " .. buffData.auraInstanceID .. " | Buff Key: " .. (buffData.keyPressed or "none") .. " | Frame auraInstanceID: " .. buffData.frame.auraInstanceID .. " | Frame Key: " .. (buffData.frame.keyPressed or "none")
                    }
                elseif keyData and keyData.spellId == 33763 then
                    targetSlot = 3
                    result['palcements'][#result['palcements'] + 1] = {
                        buff = buffData,
                        frame = buffData.frame,
                        slot = 2,
                        immutableData = "index: " .. i .. " | Buff auraInstanceID: " .. buffData.auraInstanceID .. " | Buff Key: " .. (buffData.keyPressed or "none") .. " | Frame auraInstanceID: " .. buffData.frame.auraInstanceID .. " | Frame Key: " .. (buffData.frame.keyPressed or "none")
                    }
                elseif keyData and keyData.spellId == 48438 then
                    targetSlot = 4
                    result['palcements'][#result['palcements'] + 1] = {
                        buff = buffData,
                        frame = buffData.frame,
                        slot = 2,
                        immutableData = "index: " .. i .. " | Buff auraInstanceID: " .. buffData.auraInstanceID .. " | Buff Key: " .. (buffData.keyPressed or "none") .. " | Frame auraInstanceID: " .. buffData.frame.auraInstanceID .. " | Frame Key: " .. (buffData.frame.keyPressed or "none")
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
                                immutableData = "index: " .. i .. " | Buff auraInstanceID: " .. buffData.auraInstanceID .. " | Buff Key: " .. (buffData.keyPressed or "none") .. " | Frame auraInstanceID: " .. buffData.frame.auraInstanceID .. " | Frame Key: " .. (buffData.frame.keyPressed or "none")
                            }
                            slotAssignments[i] = slot
                            slotsOccupied[slot] = true
                            break
                        end
                    end
                end
            end


            -- Third pass: Move buffs to their assigned slots
            for i, buffData in ipairs(buffs) do
                local targetSlot = slotAssignments[i]
                -- TODO: Maybe dont use buff positions, instead use the slot number to calculate the position
                if targetSlot then
                    local currentFrame = buffData.frame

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

-- Main logic to handle new buffs (immediate processing)
local function handleAuraUpdatesImmediate(event, unit, data, sharedSpellId)
    -- Check if this event has added or updated auras (regardless of timing)
    if not unit:find("party") and not unit:find("player") then return end
    local isUserAction = false

    if data and (data.addedAuras or data.updatedAuraInstanceIDs) then
        isUserAction = true
    end

    -- Build a map of auraInstanceID to spellId from data.addedAuras
    -- local newAuraSpells = {}
    -- if isUserAction and data.addedAuras then
    --     --by pulling the spell id here, its assumed all added auras of this event are from the same spell (like wild growth)
    --     for _, auraInfo in ipairs(data.addedAuras) do
    --         if auraInfo.auraInstanceID then
    --             -- Use the shared spellId from the batch
    --             if sharedSpellId then
    --                 newAuraSpells[auraInfo.auraInstanceID] = sharedSpellId
    --                 DevTool:AddData({
    --                     auraInfo = auraInfo,
    --                     assignedSpellId = sharedSpellId,
    --                     remainingInQueue = #keyPressData.successfulSpellIds
    --                 }, "AURA added - Assigned spellId from queue")
    --             end
    --         end
    --     end
    -- end
    -- -- Store previous state before scanning (map by auraInstanceID)
    -- local previousBuffMap = {}
    -- for partyUnit, buffs in pairs(buffFramesByParty) do
    --     for _, buffData in ipairs(buffs) do
    --         if buffData.auraInstanceID then
    --             previousBuffMap[buffData.auraInstanceID] = buffData
    --         end
    --     end
    -- end

    -- -- Collect current state of all buffs on all party frames
    -- for partyNum = 1, 5 do
    --     local partyUnit = "party" .. partyNum

    --     -- Clear and rebuild the buff list for this party member
    --     buffFramesByParty[partyUnit] = {}

    --     -- Scan all buff frames for this party member
    --     for buffIndex = 1, 32 do
    --         local buffFrameName = "CompactPartyFrameMember" .. partyNum .. "Buff" .. buffIndex
    --         local buffFrame = _G[buffFrameName]

    --         if buffFrame and buffFrame:IsShown() then
    --             -- Get auraInstanceID from the buff frame
    --             local auraInstanceID = buffFrame.auraInstanceID

    --             -- Create buff data
    --             local buffData = {
    --                 frame = buffFrame,
    --                 frameName = buffFrameName,
    --                 index = buffIndex,
    --                 auraInstanceID = auraInstanceID
    --             }

    --             -- Check if this auraInstanceID existed before
    --             local previousBuff = previousBuffMap[auraInstanceID]
    --             if previousBuff then
    --                 -- Preserve spellId and addedAt from previous state
    --                 buffData.spellId = previousBuff.spellId
    --                 buffData.addedAt = previousBuff.addedAt
    --                 buffFrame.spellId = previousBuff.spellId
    --             elseif newAuraSpells[auraInstanceID] then
    --                 -- This is a newly added aura - assign the spellId
    --                 buffFrame.spellId = newAuraSpells[auraInstanceID]
    --                 buffData.spellId = newAuraSpells[auraInstanceID]
    --                 buffData.addedAt = GetTime()
    --             elseif sharedSpellId then
    --                 -- This might be a new buff from the same spell batch
    --                 buffFrame.spellId = sharedSpellId
    --                 buffData.spellId = sharedSpellId
    --                 buffData.addedAt = GetTime()
    --             end

    --             table.insert(buffFramesByParty[partyUnit], buffData)
    --         else
    --             -- Buffs are sequential, stop when we hit a hidden one
    --             break
    --         end
    --     end
    -- end

    -- -- Compare current state vs previous state to detect changes
    -- local changes = {}
    -- local hasChanges = false

    -- -- Build sets of current and previous auraInstanceIDs
    -- local currentAuraIDs = {}
    -- local previousAuraIDs = {}

    -- for partyUnit, buffs in pairs(buffFramesByParty) do
    --     for _, buffData in ipairs(buffs) do
    --         if buffData.auraInstanceID then
    --             currentAuraIDs[buffData.auraInstanceID] = {
    --                 partyUnit = partyUnit,
    --                 buff = buffData
    --             }
    --         end
    --     end
    -- end

    -- for auraInstanceID, buffData in pairs(previousBuffMap) do
    --     previousAuraIDs[auraInstanceID] = true
    -- end

    -- -- Detect added buffs (by auraInstanceID)
    -- for auraInstanceID, data in pairs(currentAuraIDs) do
    --     if not previousAuraIDs[auraInstanceID] then
    --         hasChanges = true
    --         table.insert(changes, {
    --             type = "added",
    --             partyUnit = data.partyUnit,
    --             buff = data.buff
    --         })
    --     end
    -- end

    -- -- Detect removed buffs (by auraInstanceID)
    -- for auraInstanceID, _ in pairs(previousAuraIDs) do
    --     if not currentAuraIDs[auraInstanceID] then
    --         hasChanges = true
    --         local buffData = previousBuffMap[auraInstanceID]
    --         table.insert(changes, {
    --             type = "removed",
    --             auraInstanceID = auraInstanceID,
    --             buff = buffData
    --         })
    --     end
    -- end

    -- -- Log the changes
    -- if hasChanges then
    --     local result = ""
    --     for index, changes in ipairs(changes) do
    --         result = "index: " .. index .. " | Buff auraInstanceID: " .. changes.buff.auraInstanceID .. " | Buff Key: " .. (changes.buff.keyPressed or "none") .. " | Frame auraInstanceID: " .. changes.buff.frame.auraInstanceID .. " | Frame Key: " .. (changes.buff.frame.keyPressed or "none")
    --     end
    --     --DevTool:AddData(result, "Buff Changes Detected")
    --     -- DevTool:AddData({
    --     --     originalValues = result,
    --     --     changes = changes,
    --     --     currentState = buffFramesByParty
    --     -- }, "Buff Changes Detected")
    --     -- Reposition buffs after changes detected
    --     -- RepositionAllBuffs()

    -- end
    -- return hasChanges
end

local function processBatchedUpdates()
    -- Pull ONE spellId for entire batch
    local spellId = table.remove(keyPressData.successfulSpellIds)
    
    -- Process all pending updates with the same spellId

    if spellId then
        DevTool:AddData({
            spellId = spellId,
            pendingUpdates = pendingUpdates
        }, "Processing batched updates")
        local hasChanges = false
        for _, updateData in ipairs(pendingUpdates) do
            local auraUpdateProducedChange = handleAuraUpdatesImmediate(updateData.event, updateData.unit, updateData.data, spellId)
            if auraUpdateProducedChange then
                hasChanges = true
            end
        end
        if hasChanges then
            RepositionAllBuffs()
        end
    end
    
    -- Clear batch
    pendingUpdates = {}
    batchScheduled = false
end

local function handleAuraUpdates(_, event, unit, data)
    -- Add this call to the batch instead of processing immediately
    if (unit:find("party") or unit:find("player")) and (data.addedAuras or data.updatedAuraInstanceIDs) then
        table.insert(pendingUpdates, {
            event = event,
            unit = unit,
            data = data
        })
        DevTool:AddData({
            event = event,
            unit = unit,
            data = data
        }, "    -- added to pending updates table")
        -- Schedule processing on the NEXT frame (only once per batch)
        if not batchScheduled then
            batchScheduled = true
            DevTool:AddData("", "    -- creating the schedule on update")
            batchFrame:SetScript("OnUpdate", function(self)
                self:SetScript("OnUpdate", nil)  -- Remove the handler after one run
                DevTool:AddData(pendingUpdates, "    -- schedul update callback - going to procesBatchedUdates()")
                processBatchedUpdates()
            end)
        end
    end
end

-- Register for key events
KeyDetector:SetPropagateKeyboardInput(true)
KeyDetector:SetScript("OnKeyDown", function(self, key)
    keyPressData.lastKey = key
    keyPressData.lastKeyPressTime = GetTime()
    
    -- Check if this is one of our tracked keys
    if key == "R" or key == "F" or key == "3" or key == "5" then
        keyPressData.pendingKey = key
        keyPressData.pendingKeyData = {
            key = key,
            pressTime = GetTime(),
            status = "raw_key_press"
        }
        DevTool:AddData({
            key = key,
            pressTime = keyPressData.pendingKeyData.pressTime
        }, "KEY PRESSED")
    end
    
    CheckMouseOverFrame()
end)
local function deepClone(original)
    local copy
    if type(original) == 'table' then
        copy = {}
        for key, value in next, original, nil do
            copy[deepClone(key)] = deepClone(value)
        end
        setmetatable(copy, deepClone(getmetatable(original)))
    else -- number, string, boolean, etc
        copy = original
    end
    return copy
end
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
KeyDetector:RegisterEvent("UNIT_SPELLCAST_START")

KeyDetector:RegisterEvent("UNIT_SPELLCAST_FAILED")
KeyDetector:RegisterEvent("UNIT_SPELLCAST_STOP")

local function donk(_, event, unit, data)
    if not unit:find("party") and not unit:find("player") then return end
    local isUserAction = false

    if data and (data.addedAuras or data.updatedAuraInstanceIDs) then
        isUserAction = true
    end

    local previousBuffFrames = {}
    for partyUnit, buffs in pairs(buffFramesByParty) do
        previousBuffFrames[partyUnit] = #buffs  -- Store the count of buffs for each party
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
                    buffData.keyData = previousBuff.keyData
                    buffData.addedAt = previousBuff.addedAt                
                    buffFrame.keyData = previousBuff.keyData
                end

                table.insert(buffFramesByParty[partyUnit], buffData)
            else
                -- Buffs are sequential, stop when we hit a hidden one
                break
            end
        end
    end
    DevTool:AddData({
        event = event,
        unit = unit,
        data = data,
        keyPressData = keyPressData,
        previousBuffFrames = previousBuffFrames,
        newBuffFrames = buffFramesByParty,
        previousBuffMap  = previousBuffMap
    }, "* aura added - what are we working with")
    local newFrameHasBeenCreated = 
        (
            previousBuffFrames["party1"]
            + previousBuffFrames["party2"]
            + previousBuffFrames["party3"]
            + previousBuffFrames["party4"]
            + previousBuffFrames["party5"]
        )
        < (
            #buffFramesByParty["party1"]
            + #buffFramesByParty["party2"]
            + #buffFramesByParty["party3"]
            + #buffFramesByParty["party4"]
            + #buffFramesByParty["party5"]
        )
    -- Detect which auras actually created new frames
    local newFrameAuras = {}
    if isUserAction and data.addedAuras then
        for _, auraInfo in ipairs(data.addedAuras) do
            -- Check if this auraInstanceID is new (wasn't in previousBuffMap)
            if newFrameHasBeenCreated then
                table.insert(newFrameAuras, auraInfo)
                DevTool:AddData({
                    auraInfo = auraInfo,
                    action = "NEW FRAME DETECTED"
                }, "    - AURA created new frame")
            end
        end
    end

    -- Only assign keys to auras that created new frames
    local keyAssignments = {}
    if #newFrameAuras > 0 then
        for _, auraInfo in ipairs(newFrameAuras) do
            local differentThanLastAura = lastAura ~= nil and lastAura.spellId ~= auraInfo.spellId
            
            if differentThanLastAura then
                -- Different spell - pull and remove key from the list
                if #keyPressData.keysAwaitingBuffPairing > 0 then
                    table.remove(keyPressData.keysAwaitingBuffPairing, 1)
                    local keyData = deepClone(keyPressData.keysAwaitingBuffPairing[1])
                    keyAssignments[auraInfo.auraInstanceID] = keyData
                    DevTool:AddData({
                        auraInfo = auraInfo,
                        keyPressData = deepClone(keyPressData),
                        keyData,
                        action = "PULLED and REMOVED key for new spell"
                    }, "        - arua frame from NEW SPELL - Key assigned and removed")
                end
            else
                -- Same spell as previous - just read the key (don't remove)
                if #keyPressData.keysAwaitingBuffPairing > 0 then
                    local keyData = deepClone(keyPressData.keysAwaitingBuffPairing[1])
                    keyAssignments[auraInfo.auraInstanceID] = keyData
                    DevTool:AddData({
                        auraInfo = auraInfo,
                        keyPressData = deepClone(keyPressData),
                        keyData,
                        action = "READ key for same spell (not removed)"
                    }, "        - aura frame from SAME SPELL - Key read only")
                end
            end
            
            lastAura = auraInfo
        end

        -- Apply key assignments to the actual buff frames
        for partyUnit, buffs in pairs(buffFramesByParty) do
            for _, buffData in ipairs(buffs) do
                if keyAssignments[buffData.auraInstanceID] then
                    buffData.keyData = keyAssignments[buffData.auraInstanceID]
                    buffData.addedAt = GetTime()
                    buffData.frame.keyData = keyAssignments[buffData.auraInstanceID]
                end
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
    DevTool:AddData({
        aurasFromEvent = data.addedAuras,
        previousTotalFrames = (previousBuffFrames["party1"] or 0) + (previousBuffFrames["party2"] or 0) + (previousBuffFrames["party3"] or 0) + (previousBuffFrames["party4"] or 0) + (previousBuffFrames["party5"] or 0),
        newTotalFrames = #buffFramesByParty["party1"] + #buffFramesByParty["party2"] + #buffFramesByParty["party3"] + #buffFramesByParty["party4"] + #buffFramesByParty["party5"],
        previousByParty = previousBuffFrames,
        newByParty = {
            party1 = #buffFramesByParty["party1"],
            party2 = #buffFramesByParty["party2"], 
            party3 = #buffFramesByParty["party3"],
            party4 = #buffFramesByParty["party4"],
            party5 = #buffFramesByParty["party5"]
        },
        changes = changes
    }, "  - end of the aura event")
    -- Log the changes
    if hasChanges then
        local result = ""
        for index, changes in ipairs(changes) do
            result = "index: " .. index .. " | Buff auraInstanceID: " .. changes.buff.auraInstanceID .. " | Buff Key: " .. (changes.buff.keyPressed or "none") .. " | Frame auraInstanceID: " .. changes.buff.frame.auraInstanceID .. " | Frame Key: " .. (changes.buff.frame.keyPressed or "none")
        end
        --DevTool:AddData(result, "Buff Changes Detected")
        -- DevTool:AddData({
        --     originalValues = result,
        --     changes = changes,
        --     currentState = buffFramesByParty
        -- }, "Buff Changes Detected")
        -- Reposition buffs after changes detected
        RepositionAllBuffs()

    end
    return hasChanges
end




local function spellCastSucceedHandler(event, unit, cast, spellId)
    -- DevTool:AddData({
    --     unit = unit,
    --     cast = cast,
    --     spellId = spellId,
    --     keyPressData = deepClone(keyPressData)
    -- }, "SPELLCAST_SUCCEEDED")
    if (unit == "player") then
        -- Add spellId to the queue
        table.insert(keyPressData.successfulSpellIds, spellId)
        
        -- Check if this matches our pending key
        if keyPressData.pendingKey then
            if keyPressData.pendingKeyData.status == "cast_started"
                or keyPressData.pendingKeyData.status == "activly_casting"
                or keyPressData.pendingKeyData.status == "raw_key_press"
            then
                keyPressData.pendingKeyData.status = "spell_cast_succeeded"
                
                -- Only add if it's different from the last key added
                local lastKeyAdded = keyPressData.keysAwaitingBuffPairing[#keyPressData.keysAwaitingBuffPairing]
                local isDifferentKey = not lastKeyAdded or lastKeyAdded.key ~= keyPressData.pendingKeyData.key
                
                if isDifferentKey then
                    table.insert(keyPressData.keysAwaitingBuffPairing, keyPressData.pendingKeyData)
                    -- DevTool:AddData({
                    --     key = keyPressData.pendingKey,
                    --     spellId = spellId,
                    --     status = "Added to queue - different key"
                    -- }, "SPELLCAST_SUCCEEDED - Key added to queue")
                else
                    -- DevTool:AddData({
                    --     key = keyPressData.pendingKey,
                    --     spellId = spellId,
                    --     status = "Skipped - same as last key"
                    -- }, "SPELLCAST_SUCCEEDED - Key skipped (duplicate)")
                end
            end
        else    
            -- DevTool:AddData({
            --     key = keyPressData.pendingKey,
            --     spellId = spellId,
            --     status = "Skipped - no pending key"
            -- }, "SPELLCAST_SUCCEEDED - Key skipped (no pending key)")
        end
    end
end

local function spellCastStartHandler(event, unit, cast, spellId)
    if (unit == "player") then
        if keyPressData.pendingKey then
            keyPressData.pendingKeyData.status = "activly_casting"
            keyPressData.pendingKeyData.spellId = spellId
        end
    end
end


local function spellCastFailedHandler(event, unit, cast, spellId)
    if (unit == "player") then
        if keyPressData.pendingKey then
            -- Clear the pending key since it failed
            keyPressData.pendingKey = nil
            keyPressData.pendingKeyData = nil
        end
    end
end

local function spellCastStopHandler(event, unit, cast, spellId)
    if (unit == "player") then
        if keyPressData.pendingKey then
            -- Clear the pending key since it was interrupted
            keyPressData.pendingKey = nil
            keyPressData.pendingKeyData = nil
        end
    end
end

KeyDetector:SetScript("OnEvent", function(self, event, ...)
    if (event == "UNIT_AURA") then
        --handleAuraUpdates(self, event,...)
        donk(self, event, ...)
    end
    if (event == "UNIT_SPELLCAST_SUCCEEDED") then
        spellCastSucceedHandler(event, ...)
    end
    if (event == "UNIT_SPELLCAST_START") then
        spellCastStartHandler(event, ...)
    end
    if (event == "UNIT_SPELLCAST_FAILED") then
        spellCastFailedHandler(event, ...)
    end
    if (event == "UNIT_SPELLCAST_STOP") then
        spellCastStopHandler(event, ...)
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





























