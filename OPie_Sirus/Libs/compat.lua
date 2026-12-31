local _, T = ...
local CA = {}
T.compat = CA

local function shim(ns, fill)
	local native = _G[ns]
	local t = setmetatable({}, {
		__index = native
	})
	for k, v in pairs(fill) do
		if not (native and native[k]) then
			t[k] = v
		end
	end
	CA[ns] = t
end

shim("C_Widget", {
	IsFrameWidget = function(v)
		return type(v) == "table" and type(v[0]) == "userdata"
	end
})

CA.AreDangerousScriptsAllowed = AreDangerousScriptsAllowed or function()
	return true
end

shim("C_QuestLog", {
	IsQuestFlaggedCompleted = IsQuestFlaggedCompleted or function(qid)
		qid = tonumber(qid)
		return qid ~= nil and IsQuestCompleted(qid) or false
	end
})

function CA.VisitCompanions(visit, context)
	local shown, owned = C_PetJournal.GetNumPets()
	local seen = {}
	for i = 1, math.min(shown, owned or shown) do
		local name, sid, icon, _, _, _, _, collected, pid = C_PetJournal.GetPetInfoByIndex(i)
		if collected and pid and sid and not seen[sid] then
			seen[sid] = true
			visit(context, pid, sid, name, icon)
		end
	end
	for i = 1, GetNumCompanions("CRITTER") do
		local _, name, sid, icon = GetCompanionInfo("CRITTER", i)
		if sid and sid > 0 and not seen[sid] then
			seen[sid] = true
			local _, _, _, _, _, _, _, collected, pid = C_PetJournal.GetPetInfoBySpellID(sid)
			visit(context, collected and pid or nil, sid, name, icon)
		end
	end
end

shim("C_ToyBox", {
	IsToyUsable = function()
		return true
	end
})

CA.SpellIcons, CA.MountIcons, CA.PetIcons, CA.ProfessionSpells = {}, {}, {}, {}

CA.FindSpellBookSlotBySpellID = FindSpellBookSlotBySpellID or function(spellID)
	if type(spellID) ~= "number" or spellID == 0 then
		return nil
	end
	for tab = 1, GetNumSpellTabs() do
		local _, _, offset, count = GetSpellTabInfo(tab)
		for i = offset + 1, offset + count do
			local link = GetSpellLink(i, "spell")
			local sid = link and tonumber(link:match("|Hspell:(%d+)"))
			if sid == spellID then
				return i
			end
		end
	end
end

do
	local function iterSets()
		return GetNumEquipmentSets and GetNumEquipmentSets() or 0
	end
	CA.C_EquipmentSet = C_EquipmentSet or {
		GetEquipmentSetIDs = function()
			local ids = {}
			for i = 1, iterSets() do
				local _, _, id = GetEquipmentSetInfo(i)
				ids[i] = id
			end
			return ids
		end,
		GetEquipmentSetInfo = function(id)
			for i = 1, iterSets() do
				local name, icon, sid = GetEquipmentSetInfo(i)
				if sid == id then
					return name, icon
				end
			end
		end,
		GetEquipmentSetID = function(name)
			for i = 1, iterSets() do
				local n, _, id = GetEquipmentSetInfo(i)
				if n == name then
					return id
				end
			end
		end,
		UseEquipmentSet = function(id)
			local use, name = UseEquipmentSet
			for i = 1, iterSets() do
				local n, _, sid = GetEquipmentSetInfo(i)
				if sid == id then
					name = n
					break
				end
			end
			if use and name then
				use(name)
				return true
			end
			return false
		end
	}
end

CA.C_Minimap = {
	GetNumTrackingTypes = GetNumTrackingTypes,
	GetTrackingInfo = function(id)
		local name, tex, active = GetTrackingInfo(id)
		if name then
			return {name = name, texture = tex, active = active and active ~= 0}
		end
	end,
	SetTracking = SetTracking
}

CA.C_KeyBindings = {GetBindingByKey = C_KeyBindings and C_KeyBindings.GetBindingByKey or GetBindingByKey}

CA.IsMetaKeyDown = IsMetaKeyDown or function()
	return false
end

function CA.UnitFullName(unit)
	local name, realm = UnitName(unit)
	return name, realm and realm ~= "" and realm or GetRealmName()
end

CA.strcmputf8i = strcmputf8i or function(a, b)
	local la, lb = (a or ""):lower(), (b or ""):lower()
	if la < lb then
		return -1
	elseif la > lb then
		return 1
	else
		return 0
	end
end

do
	local f = CreateFont("OPieFontNormalLargeOutline")
	local base = GameFontNormalLarge or GameFontNormal
	if base then
		local face, size = base:GetFont()
		f:SetFont(face, size or 12, "OUTLINE")
	end
end

CA.GetSpellBookItemName = GetSpellBookItemName
CA.GetSpellBookItemInfo = GetSpellBookItemInfo

CA.REVERT = REVERT or "Revert"

CA.IsSpecInfoReady = C_Talent.IsSpecInfoLoaded

local function collectProfessions(into, visit, context, ...)
	for i = 1, select("#", ...) do
		local index = select(i, ...)
		if index then
			local name, _, rank, _, count, offset = GetProfessionInfo(index)
			if name and into then into[name] = rank or 0 end
			if visit and offset and count then
				for slot = offset + 1, offset + count do
					visit(context, slot)
				end
			end
		end
	end
	return into
end

function CA.GetProfessionSkills(into, visit, context)
	return collectProfessions(into, visit, context, GetProfessions())
end
