local _, T = ...
local frame = StanceBar
if not frame then return end

local keeper, parent, hide = CreateFrame("Frame")
keeper:Hide()

local function apply()
	if hide then
		if frame:GetParent() ~= keeper then
			parent = frame:GetParent()
			frame:SetParent(keeper)
		end
	elseif frame:GetParent() == keeper then
		frame:SetParent(parent)
	end
end

T.OPieCore:RegisterOption("HideStanceBar", false, function(_, hidden, ringID)
	if ringID ~= nil then return false end
	hide = hidden == true
	if T.Core.active then T.Core:AfterCombat("stance", apply) end
end)
T.OnStart(function(m)
	m:OnRelease(function()
		hide = false
		apply()
	end)
end)
