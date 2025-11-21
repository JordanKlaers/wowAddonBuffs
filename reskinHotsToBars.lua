--[[
local SCALE = 1.5   -- ← adjust to your liking

local donk = {}
donk.bars = {}
donk.partyFrames = {}
donk.playerPosition = 1  -- Player's position in group (0 = not set, 1-5 = position)

local function ScalePartyBuffs(_, event, unit, data)
    if not unit or (not unit:find("party") and not unit:find("player")) then return end
    if not data then return end
    -- ==========================
        Party frames are referenced by their index, so CompactPartyFrameMember1 is the first member, CompactPartyFrameMember2 is the second, etc.
        When the unit of the aura event is player, we must use the player's position in the group to determine the correct party frame index
        else, use the number pulled from the unit string of the event.
    ========================== 
    local partyIndex = (unit:find("player") and donk.playerPosition) or tonumber(unit:match("%d+") or 0)    

    -- ==========================
    -- units that are after the player in the group need to have their index increased by 1 to correctly associate them to the correct party frame
    -- ==========================
    if donk.playerPosition > 0 and partyIndex > 0 then
        local rawIndex = tonumber(partyIndex)
        if rawIndex >= donk.playerPosition and not unit:find("player") then
            partyIndex = rawIndex + 1
        end
    end

    local partyFrame = _G["CompactPartyFrameMember" .. partyIndex]
    if not partyFrame then return end
    DevTool:AddData({
        eventType = event,
        unitTarget = unit,
        eventData = data,
        currentTrackedData = donk,
        playerPosition = donk.playerPosition,
        partyIndex = partyIndex
    }, 'event base: (target: ' .. unit .. ')')
    --==========================
    -- Ensure unit tables exist
    --==========================
    donk.bars[unit] = donk.bars[unit] or {}

    --==========================
    -- Create container associated to the unit/party frame(once)
    --==========================
    if not donk.partyFrames[unit] then
        local c = CreateFrame("Frame", nil, partyFrame)
        c:SetSize(200, 60)
        c:SetPoint("LEFT", partyFrame, "LEFT", 0, 0)
        donk.partyFrames[unit] = c
    end

    local container = donk.partyFrames[unit]

    --==========================
    -- HANDLE REMOVED AURAS
    --==========================
    if data.removedAuraInstanceIDs then
        for _, auraInstanceID in ipairs(data.removedAuraInstanceIDs) do
            if auraInstanceID then
                DevTool:AddData({
                    action = "removing " .. auraInstanceID .. " from " .. unit,
                    auraInstanceID = auraInstanceID,
                }, "    - attemping to remove UID: " .. auraInstanceID .. " from " .. unit)
                local bar = donk.bars[unit][auraInstanceID]
                if bar then
                    bar:SetScript("OnUpdate", nil)
                    bar:Hide()
                    -- Clean up the reference
                    donk.bars[unit][auraInstanceID] = nil
                    DevTool:AddData("removed bar", "        - removed: " .. unit .. " - UID: " .. auraInstanceID)
                else
                    DevTool:AddData("no bar to remove", "        - removed")
                end
            end
        end
    end

    --==========================
    -- HANDLE UPDATED AURAS
    --==========================
    if data.updatedAuraInstanceIDs then
        for _, auraInstanceID in ipairs(data.updatedAuraInstanceIDs) do
            if auraInstanceID then
                local bar = donk.bars[unit][auraInstanceID]
                if bar then
                    -- Get fresh aura data from the API
                    local auraData = C_UnitAuras.GetAuraDataByAuraInstanceID(unit, auraInstanceID)
                    DevTool:AddData({
                        auraData = auraData,
                    }, "    found a match to attempt to update")
                    if auraData and auraData.duration then
                        DevTool:AddData({
                            auraData = auraData,
                            storedDuration = bar.baseDuration
                        }, "        ~ updated: " .. unit .. " - UID: " .. auraInstanceID)

                        bar.startTime = GetTime()
                        bar.endTime = bar.startTime + auraData.duration
                        bar:Show()
                    end
                end
            end
        end
    end

    --==========================
    -- HANDLE ADDED AURAS
    --==========================
    if data.addedAuras then
        for _, auraInfo in ipairs(data.addedAuras) do
            DevTool:AddData({
                auraInfo = auraInfo,
            }, "AURA INFO")
            local auraInstanceID = auraInfo.auraInstanceID
            local spellId = auraInfo.spellId
            local duration = auraInfo.duration
            local isOwn = auraInfo.sourceUnit == "player"

            -- Skip if not our own buff
            if isOwn then

                if auraInstanceID and spellId and duration and duration > 0 then

                    local bar = donk.bars[unit][auraInstanceID]
                    DevTool:AddData({
                        spellId = spellId,
                    }, "    + added: " .. unit .. " - UID: " .. auraInstanceID)

                    --==========================
                    -- UPDATE EXISTING BAR
                    --==========================
                    if bar then
                        bar.startTime = GetTime()
                        bar.endTime = bar.startTime + duration
                        bar:Show()
                        DevTool:AddData("added aura but a bar already exists", "        + added")
                    else
                    --==========================
                    -- CREATE NEW BAR
                    --==========================
                        -- Calculate offset based on existing visible bars
                        local xOffset = 0
                        for _, existingBar in pairs(donk.bars[unit]) do
                            if existingBar:IsShown() then
                                xOffset = xOffset + 20
                            end
                        end

                        bar = CreateFrame("Frame", nil, container, "BackdropTemplate")
                        bar:SetSize(15, 60)

                        bar:SetPoint("LEFT", container, "LEFT", xOffset, 0)

                        bar.bg = bar:CreateTexture(nil, "BACKGROUND")
                        bar.bg:SetAllPoints()
                        bar.bg:SetColorTexture(0.05, 0.05, 0.05, 0.7)

                        bar.fg = bar:CreateTexture(nil, "ARTWORK")
                        bar.fg:ClearAllPoints()
                        bar.fg:SetPoint("BOTTOM", bar, "BOTTOM")
                        bar.fg:SetSize(15, 60)
                        bar.fg:SetColorTexture(0.3, 0.7, 1.0, 1)

                        bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        bar.text:SetPoint("CENTER")
                        --bar.text:SetText(spellId)

                        bar.fullHeight = 60
                        bar.baseDuration = duration  -- Store the base duration for reference

                        bar:SetScript("OnUpdate", function(self)
                            local now = GetTime()
                            local remaining = self.endTime - now

                            if remaining <= 0 then
                                self.fg:SetHeight(1)
                                self:SetScript("OnUpdate", nil)
                                self:Hide()
                                return
                            end

                            local pct = remaining / (self.endTime - self.startTime)
                            self.fg:SetHeight(self.fullHeight * pct)
                        end)

                        donk.bars[unit][auraInstanceID] = bar
                    end

                    -- Set timers for both new + updated bars
                    bar.startTime = GetTime()
                    bar.endTime = bar.startTime + duration
                end
            end
        end
    end
end


-- Function to clear all bars
local function ClearAllBars()
    for unit, bars in pairs(donk.bars) do
        for auraInstanceID, bar in pairs(bars) do
            bar:SetScript("OnUpdate", nil)
            bar:Hide()
        end
        wipe(donk.bars[unit])
    end
    print("|cFF00FF00[MyEverythingAddon]|r All buff bars cleared!")
end

-- Slash command to clear bars
SLASH_CLEARBARS1 = "/clearbars"
SlashCmdList["CLEARBARS"] = function(msg)
    ClearAllBars()
end

-- Slash command to set player position in group
SLASH_SETPOSITION1 = "/setposition"
SLASH_SETPOSITION2 = "/setpos"
SlashCmdList["SETPOSITION"] = function(msg)
    local position = tonumber(msg)

    if not position then
        print("|cFF00FF00[MyEverythingAddon]|r Current player position: " .. (donk.playerPosition == 0 and "Not set" or donk.playerPosition))
        print("|cFF00FF00[MyEverythingAddon]|r Usage: /setposition <1-5> or /setpos <1-5>")
        return
    end

    if position < 1 or position > 5 then
        print("|cFFFF0000[MyEverythingAddon]|r Position must be between 1 and 5!")
        return
    end

    donk.playerPosition = position
    print("|cFF00FF00[MyEverythingAddon]|r Player position set to: " .. position)
    print("|cFF00FF00[MyEverythingAddon]|r Party members at position " .. position .. " and above will be shifted +1")
end

-- Fires when the party updates, buffs update, UI loads, etc.
local f = CreateFrame("Frame")
-- f:RegisterEvent("GROUP_ROSTER_UPDATE")
f:RegisterEvent("UNIT_AURA")
-- f:RegisterEvent("PLAYER_ENTERING_WORLD")

f:SetScript("OnEvent", function(...)
    ScalePartyBuffs(...)
end)

]]