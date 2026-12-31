local _, T = ...
if T.SkipLocalActionBook then
	return
end

local KR = T.ActionBook:compatible("Kindred", 1, 26)
assert(KR and 1, "Incompatible library bundle")

local function syncSpec()
	if not T.compat.IsSpecInfoReady() then return end
	local group = C_Talent.GetActiveTalentGroup() or 1
	local tab = C_Talent.GetCurrentSpecTabIndex()
	local name = tab and tab > 0 and GetTalentTabInfo(tab, false, false, 1)
	KR:SetStateConditionalValue("spec", group .. (name and "/" .. name .. "/p" or "/s"))
end

T.OnStart(syncSpec)
T.On("PLAYER_TALENT_UPDATE", syncSpec)
T.On("ACTIVE_TALENT_GROUP_CHANGED", syncSpec)
T.On("PLAYER_TALENT_UPDATE_EX", syncSpec)
