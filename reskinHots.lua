

-- local function modifyBuffIcon(_, event, unit, data)
-- 	local buffIcon = _G["CompactPartyFrameMember1Buff1"]
-- 	DevTool:AddData({
-- 		buffIconName = buffIcon.icon:GetName(),
-- 		texture = buffIcon.icon:GetTexture(),
-- 		textureFileID = buffIcon.icon:GetTextureFileID(),
-- 		textureFilePath = buffIcon.icon:GetTextureFilePath(),
-- 		-- buffIcon = buffIcon,
-- 	}, "buffIcon")

-- end

-- local f = CreateFrame("Frame")
-- f:RegisterEvent("UNIT_AURA")

-- f:SetScript("OnEvent", function(...)
--     modifyBuffIcon(...)
-- end)