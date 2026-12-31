local _, T = ...
if T.SkipLocalActionBook then
	return
end

local AB = T.ActionBook:compatible(2, 21)
local RW = T.ActionBook:compatible("Rewire", 1, 27)
local IM = T.ActionBook:compatible("Imp", 1, 8)

assert(AB and RW and IM and 1, "Incompatible library bundle")
local L = T.ActionBook.L
local CA = T.compat
local strcmputf8i, GetSpellBookItemName, GetSpellBookItemInfo = CA.strcmputf8i, CA.GetSpellBookItemName, CA.GetSpellBookItemInfo
local C_EquipmentSet = CA.C_EquipmentSet
local mark = {}
local spellRankFilter = {
	maxOnly = true
}
T.SpellRankFilter = spellRankFilter

local function icmp(a, b)
	return strcmputf8i(a, b) < 0
end
do
	local GENERAL_TAB = 1
	local WRATH_SKIP_TABS = {
		["Спутники"] = true,
		["Транспортные средства"] = true,
		["Транспорт"] = true,
		["Питомец"] = true,
		["Питомцы"] = true,
		["Companions"] = true,
		["Mounts"] = true,
		["Pet"] = true,
		["Pets"] = true
	}
	local function isSkippedTab(index, name, icon)
		if index == GENERAL_TAB or icon == nil or WRATH_SKIP_TABS[name] then
			return true
		end
		return type(icon) == "string" and icon:lower():find("achievement_guild", 1, true) ~= nil
	end
	local isSpecHeaderName
	do
		local prefixes, seen = {}, {}
		local localized, cls = UnitClass("player")
		local function addPrefix(n)
			if type(n) == "string" and n ~= "" and not seen[n] then
				seen[n], prefixes[#prefixes + 1] = true, n .. " - "
			end
		end
		addPrefix(localized)
		addPrefix(LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cls])
		addPrefix(LOCALIZED_CLASS_NAMES_FEMALE and LOCALIZED_CLASS_NAMES_FEMALE[cls])
		function isSpecHeaderName(...)
			for i = 1, select("#", ...) do
				local name = select(i, ...)
				if type(name) == "string" then
					for j = 1, #prefixes do
						local p = prefixes[j]
						if name:sub(1, #p) == p then
							return true
						end
					end
				end
			end
			return false
		end
	end
	local function spellBookRank(slot)
		local bookName, rank = GetSpellBookItemName(slot, "spell")
		return bookName, type(rank) == "string" and tonumber(rank:match("(%d+)%s*$")) or nil
	end
	local function collectTopRanks()
		local top = {}
		for i = 1, GetNumSpellTabs() do
			local tabName, ico, ofs, count = GetSpellTabInfo(i)
			if ofs and count and not isSkippedTab(i, tabName, ico) then
				for slot = ofs + 1, ofs + count do
					local name, rank = spellBookRank(slot)
					if name and rank and rank > (top[name] or 0) then top[name] = rank end
				end
			end
		end
		return top
	end
	local function addAbility(add, slot, top, general)
		local kind, sid = GetSpellBookItemInfo(slot, "spell")
		if not sid or sid <= 0 or mark[sid] then return end
		if kind == "FLYOUT" then
			if GetFlyoutInfo(sid) then
				mark[sid] = true
				add("opie.flyout", sid)
			end
			return
		end
		if kind ~= "SPELL" or IsPassiveSpell(slot, "spell") then return end
		if general and C_SpellBook and C_SpellBook.IsSpellHiddenForUI and C_SpellBook.IsSpellHiddenForUI(sid) then return end
		local name, rank = spellBookRank(slot)
		if isSpecHeaderName(GetSpellInfo(sid), name) or (top and rank and top[name] and rank < top[name]) then return end
		mark[sid] = true
		add("spell", sid)
	end
	local function addSpells(add)
		local top = spellRankFilter.maxOnly and collectTopRanks()
		for i = 1, GetNumSpellTabs() do
			local tabName, ico, ofs, count = GetSpellTabInfo(i)
			if ofs and count and not isSkippedTab(i, tabName, ico) then
				for slot = ofs + 1, ofs + count do addAbility(add, slot, top) end
			end
		end
	end
	local flyoutRing, flyoutOwner, staleRing = {}, {}, {}
	do
		local function syncFlyout(fid, aid)
			local col, ni = {}, 1
			local _, _, slots = GetFlyoutInfo(fid)
			for i = 1, slots or 0 do
				local sid, _osid, known = GetFlyoutSlotInfo(fid, i)
				if sid and known then
					local said = AB:GetActionSlot("spell", sid)
					if said then
						local tok = "OPbFO" .. fid .. "s" .. sid
						col[ni], col[tok], ni = tok, said, ni + 1
					end
				end
			end
			if aid then
				AB:UpdateActionSlot(aid, col)
				return aid
			end
			return AB:CreateActionSlot(nil, nil, "collection", col)
		end
		local function createFlyout(fid)
			fid = tonumber(fid)
			if not (fid and GetFlyoutInfo(fid)) then
				return
			end
			local aid = flyoutRing[fid]
			if not aid then
				aid = syncFlyout(fid)
				flyoutRing[fid], flyoutOwner[aid] = aid, fid
			end
			return aid
		end
		local function describeFlyout(fid)
			fid = tonumber(fid)
			local name = fid and GetFlyoutInfo(fid)
			local icon = fid and select(3, GetSpellInfo(fid)) or nil
			return L "Spell flyout", name or tostring(fid), icon, nil, nil, nil, "collection"
		end
		AB:RegisterActionType("opie.flyout", createFlyout, describeFlyout, 1)
		AB:AddObserver("internal.collection.preopen", function(_, _, aid)
			local fid = flyoutOwner[aid]
			if fid and staleRing[fid] and not InCombatLockdown() then
				staleRing[fid] = nil
				syncFlyout(fid, aid)
			end
		end)
		T.On("SPELLS_CHANGED", function()
			for fid in pairs(flyoutRing) do
				staleRing[fid] = true
			end
		end)
	end
	AB:AugmentCategory(L "General abilities", function(_, add)
		wipe(mark)
		local _, _, ofs, count = GetSpellTabInfo(GENERAL_TAB)
		if ofs and count then
			for slot = ofs + 1, ofs + count do addAbility(add, slot, nil, true) end
		end
		wipe(mark)
	end)
	AB:AugmentCategory(L "Abilities", function(_, add)
		wipe(mark)
		local saved = GetCVar("showAllSpellRanks")
		local change = not spellRankFilter.maxOnly and saved and saved ~= "1"
		if change then SetCVar("showAllSpellRanks", "1") end
		local ok, err = pcall(addSpells, add)
		if change then SetCVar("showAllSpellRanks", saved) end
		wipe(mark)
		if not ok then error(err, 0) end
	end)
	local _, cl = UnitClass("player")
	if cl == "HUNTER" or cl == "WARLOCK" then
		AB:AugmentCategory(L "Pet abilities", function(_, add)
			wipe(mark)
			for i = 1, HasPetSpells() or 0 do
				local kind, id = GetSpellBookItemInfo(i, "pet")
				if kind == "SPELL" and id and id > 0 and not mark[id] and not IsPassiveSpell(i, "pet") and GetSpellInfo(id) then
					mark[id] = true
					add("petspell", id)
				end
			end
			for i = 1, #CA.PetCommands do
				add("petspell", CA.PetCommands[i])
			end
			wipe(mark)
		end)
	end
end
do
	local equipment, readable = {}, {}
	local function collectItem(add, iid, bag, slot)
		if not iid or mark[iid] then return end
		if GetItemSpell(iid) then
			add("item", iid)
		elseif IsEquippableItem(iid) then
			equipment[#equipment + 1] = iid
		elseif bag then
			local icon, _, _, _, canRead, canLoot = GetContainerItemInfo(bag, slot)
			if not icon or not (canRead or canLoot) then return end
			readable[#readable + 1] = iid
		else
			return
		end
		mark[iid] = true
	end
	AB:AugmentCategory(L "Items", function(_, add)
		wipe(mark)
		wipe(equipment)
		wipe(readable)
		for bag = 0, 4 do
			for slot = 1, GetContainerNumSlots(bag) or 0 do
				collectItem(add, GetContainerItemID(bag, slot), bag, slot)
			end
		end
		for slot = INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED do
			collectItem(add, GetInventoryItemID("player", slot))
		end
		for i = 1, #equipment do add("item", equipment[i]) end
		for i = 1, #readable do add("item", readable[i]) end
		wipe(mark)
	end)
end
AB:AugmentCategory(L "Equipped", function(_, add)
	for w in
		("head neck shoulders back chest tabard shirt wrist hands waist legs feet finger1 finger2 trinket1 trinket2"):gmatch(
			"%S+") do
		add("peq", w)
	end
end)
local function registerMountIcons()
	local icons = wipe(CA.MountIcons)
	for i = 1, GetNumCompanions("MOUNT") do
		local _, _, sid, icon = GetCompanionInfo("MOUNT", i)
		if sid and sid > 0 then icons[sid] = icon or false end
	end
end
T.OnStart(registerMountIcons)
T.On("COMPANION_UPDATE", function(_, kind)
	if not kind or kind == "MOUNT" then T.Core:NextFrame("mounts", registerMountIcons) end
end)

do
	local function addCompanion(add, pid, sid, _, icon)
		if pid then
			add("battlepet", pid)
		else
			if icon then AB:SetSpellIconOverride(sid, function() return icon end) end
			add("spell", sid)
		end
	end
	AB:AugmentCategory(COMPANIONS, function(_, add)
		CA.VisitCompanions(addCompanion, add)
	end)
end
do
	AB:AugmentCategory(L "Mounts", function(_, add)
		local names, sids = {}, {}
		for i = 1, GetNumCompanions("MOUNT") do
			local _, name, sid = GetCompanionInfo("MOUNT", i)
			if sid and sid > 0 and not names[sid] then
				names[sid] = name or ""
				sids[#sids + 1] = sid
			end
		end
		table.sort(sids, function(a, b) return icmp(names[a], names[b]) end)
		for i = 1, #sids do add("spell", sids[i]) end
	end)
end
AB:AugmentCategory(L "Macros", function(_, add)
	add("imptext", "")
	local n, ni = {}, 1
	for name in RW:GetNamedMacros() do
		n[ni], ni = name, ni + 1
	end
	table.sort(n, icmp)
	for i = 1, #n do
		add("macro", n[i])
	end
end)
do
	local function addProfession(add, slot)
		local kind, sid = GetSpellBookItemInfo(slot, "spell")
		if kind == "SPELL" and sid and sid > 0 and not mark[sid] then
			mark[sid], CA.ProfessionSpells[sid] = true, true
			add("spell", sid)
		end
	end
	AB:AugmentCategory(TRADE_SKILLS or "Professions", function(_, add)
		wipe(mark)
		CA.GetProfessionSkills(nil, addProfession, add)
		wipe(mark)
	end)
end
do
	AB:AugmentCategory(L "Equipment sets", function(_, add)
		for _, id in pairs(C_EquipmentSet.GetEquipmentSetIDs()) do
			add("equipmentset", (C_EquipmentSet.GetEquipmentSetInfo(id)))
		end
	end)
end
AB:AugmentCategory(L "Raid markers", function(_, add)
	for i = 0, 8 do
		add("raidmark", i)
	end
end)
if WORLD_RAID_MARKER_ORDER then
	AB:AugmentCategory(L "Raid world markers", function(_, add)
		for i = 0, #WORLD_RAID_MARKER_ORDER do
			add("worldmark", i)
		end
	end)
end
AB:AugmentCategory(L "Toys", function(_, add)
	if not (C_ToyBox and C_ToyBox.GetNumFilteredToys and C_ToyBox.GetToyFromIndex) then
		return
	end
	wipe(mark)
	for i = 1, C_ToyBox.GetNumFilteredToys() do
		local itemID, spellID = C_ToyBox.GetToyFromIndex(i)
		if spellID and spellID > 0 and not mark[spellID] and PlayerHasToy(itemID) then
			mark[spellID] = 1
			add("spell", spellID)
		end
	end
	wipe(mark)
end)
do
	AB:AddActionToCategory(L "Miscellaneous", "imptext", "")
end
do
	AB:AddCategoryAlias("Miscellaneous", L "Miscellaneous")
end
do
	local function rememberSpell(slot, book, target)
		local kind, sid = GetSpellBookItemInfo(slot, book)
		if kind == "PETACTION" and book == "pet" then
			local name = GetSpellBookItemName(slot, book)
			if name then CA.PetBook[name] = slot end
			return
		end
		if kind ~= "SPELL" or not sid or sid <= 0 then return end
		local name = GetSpellBookItemName(slot, book)
		local texture = GetSpellBookItemTexture(slot, book)
		target[sid] = texture or false
		if name and texture then target[name:lower()] = texture end
		return sid
	end
	local function rememberProfession(_, slot)
		local sid = rememberSpell(slot, "spell", CA.SpellIcons)
		if sid then CA.ProfessionSpells[sid] = true end
	end
	local function registerSpellIcons()
		wipe(CA.SpellIcons)
		wipe(CA.ProfessionSpells)
		for i = 1, GetNumSpellTabs() do
			local _, _, ofs, count = GetSpellTabInfo(i)
			if ofs and count then
				for slot = ofs + 1, ofs + count do rememberSpell(slot, "spell", CA.SpellIcons) end
			end
		end
		CA.GetProfessionSkills(nil, rememberProfession)
	end
	local function registerPetIcons()
		wipe(CA.PetIcons)
		wipe(CA.PetBook)
		wipe(CA.PetBar)
		for i = 1, HasPetSpells() or 0 do rememberSpell(i, "pet", CA.PetIcons) end
		if UnitExists("pet") then
			for i = 1, NUM_PET_ACTION_SLOTS do
				local token, _, _, isToken = GetPetActionInfo(i)
				if token and isToken then CA.PetBar[token] = i end
			end
		end
	end
	T.OnStart(registerSpellIcons)
	T.OnStart(registerPetIcons)
	local function onSpellUpdate()
		T.Core:NextFrame("spellbook", registerSpellIcons)
	end
	T.On("SPELLS_CHANGED", onSpellUpdate)
	local function onPetUpdate(event, unit)
		if event ~= "UNIT_PET" or unit == "player" then T.Core:NextFrame("petbook", registerPetIcons) end
	end
	T.On("PET_BAR_UPDATE", onPetUpdate)
	T.On("PET_UI_UPDATE", onPetUpdate)
	T.On("SPELLS_CHANGED", onPetUpdate)
	T.On("UNIT_PET", onPetUpdate)
	T.On("SKILL_LINES_CHANGED", onSpellUpdate)
end
do
	local panels = {"character", "reputation", "currency", "spellbook", "talents", "achievements", "quests",
					"groupfinder", "collections", "adventureguide", "store", "guild", "map", "social", "calendar",
					"macro", "options", "gamemenu"}
	AB:AugmentCategory(L "UI panels", function(_, add)
		for i = 1, #panels do
			i = panels[i]
			if select(2, AB:GetActionListDescription("uipanel", i)) then
				add("uipanel", i)
			end
		end
	end)
end
