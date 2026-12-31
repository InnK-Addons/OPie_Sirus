local _, T = ...
if T.SkipLocalActionBook then
	return
end

local WR = T.Ware
local AB = T.ActionBook:compatible(2, 31)
local KR = T.ActionBook:compatible("Kindred", 1, 33)
local RW = T.ActionBook:compatible("Rewire", 1, 40)
assert(WR and AB and KR and RW and 1, "Incompatible library bundle")
local playerClassLocal, playerClass = UnitClass("player")
local strcmputf8i = T.compat.strcmputf8i

local stringArgCache = {}
do
	local empty = {}
	setmetatable(stringArgCache, {
		__index = function(t, k)
			if k then
				local at
				for s in k:gmatch("[^/]+") do
					s = s:match("^%s*(%S.-)%s*$")
					if s then
						at = at or {}
						at[#at + 1] = KR:UnescapeCmdOptionsValue(s)
					end
				end
				at = at or empty
				t[k] = at
				return at
			end
			return empty
		end
	})
end

securecall(function() -- zone:Zone/Sub Zone
	local function onZoneUpdate()
		local cz
		for i = 1, 4 do
			local z = (i == 1 and GetRealZoneText or i == 2 and GetSubZoneText or i == 3 and GetZoneText or
						  GetMinimapZoneText)()
			if z and z ~= "" then
				cz = (cz and (cz .. "/") or "") .. z:gsub("%s*[,/%[%]][[,/%[%]]%s]*", " ")
			end
		end
		KR:SetStateConditionalValue("zone", cz or false)
	end
	T.OnStart(onZoneUpdate)
	T.On("ZONE_CHANGED", onZoneUpdate)
	T.On("ZONE_CHANGED_INDOORS", onZoneUpdate)
	T.On("ZONE_CHANGED_NEW_AREA", onZoneUpdate)
	T.On("PLAYER_ENTERING_WORLD", onZoneUpdate)
end)
securecall(function() -- me:Player Name/Class
	KR:SetStateConditionalValue("me", UnitName("player") .. "/" .. playerClassLocal .. "/" .. playerClass)
end)
securecall(function() -- form:token
	local GetSpellName = GetSpellInfo
	local map, curCnd = playerClass == "DRUID" and {
		[GetSpellName(40120) or 1] = "/flight",
		[GetSpellName(33943) or 1] = "/flight",
		[GetSpellName(1066) or 1] = "/aquatic",
		[GetSpellName(783) or 1] = "/travel",
		[GetSpellName(24858) or 1] = "/moon/moonkin",
		[GetSpellName(768) or 1] = "/cat",
		[GetSpellName(171745) or 1] = "/cat",
		[GetSpellName(5487) or 1] = "/bear",
		[GetSpellName(9634) or 1] = "/bear",
		[GetSpellName(33891) or 1] = "/tree/treant",
		[GetSpellName(114282) or 1] = "/treant",
		[GetSpellName(210053) or 1] = "/stag"
	} or playerClass == "WARRIOR" and {
		[GetSpellName(197690) or 1] = "/defensive",
		[GetSpellName(386164) or 1] = "/battle",
		[GetSpellName(386196) or 1] = "/berserker",
		[GetSpellName(386208) or 1] = "/defensive",
		[GetSpellName(2457) or 1] = "/battle",
		[GetSpellName(71) or 1] = "/defensive",
		[GetSpellName(2458) or 1] = "/berserker"
	}
	if map then
		KR:SetAliasConditional("stance", "form")
		local function syncForm()
			local s = ""
			for i = 1, 10 do
				local _, name = GetShapeshiftFormInfo(i)
				s = ("%s[form:%d] %d%s;"):format(s, i, i, map[name] or "")
			end
			if curCnd ~= s then
				KR:SetStateConditionalDriver("form", s, true)
			end
			curCnd = s
		end
		T.OnStart(syncForm)
		T.On("UPDATE_SHAPESHIFT_FORMS", function()
			T.Core:AfterCombat("forms", syncForm)
		end)
	end
end)
securecall(function() -- instance:arena/bg/ratedbg/lfr/raid/scenario + outland/northrend/...
	local mapTypes = {
		party = "dungeon",
		pvp = "battleground/bg",
		none = "world"
	}
	local function syncInstance()
		local _, itype = GetInstanceInfo()
		itype = mapTypes[itype] or itype or "daze"
		KR:SetStateConditionalValue("in", itype)
	end
	T.OnStart(syncInstance)
	T.On("PLAYER_ENTERING_WORLD", syncInstance)
	T.On("ZONE_CHANGED_NEW_AREA", syncInstance)
	KR:SetAliasConditional("instance", "in")
	KR:SetStateConditionalValue("in", "daze")
end)
securecall(function() -- petcontrol
	local hasControl = (playerClass ~= "HUNTER" and playerClass ~= "WARLOCK") or UnitLevel("player") >= 10
	KR:SetStateConditionalValue("petcontrol", hasControl)
	if not hasControl then
		T.On("PLAYER_LEVEL_UP", function(_, level)
			if level >= 10 then
				KR:SetStateConditionalValue("petcontrol", "*")
				return "remove"
			end
		end)
	end
end)
securecall(function() -- outpost
	KR:SetStateConditionalValue("outpost", "")
end)
securecall(function() -- level:floor
	local function syncLevel()
		KR:SetThresholdConditionalValue("level", UnitLevel("player") or 0)
	end
	T.OnStart(syncLevel)
	T.On("PLAYER_LEVEL_UP", syncLevel)
end)
securecall(function() -- horde/alliance
	local function syncFactionGroup(e, u)
		if e ~= "UNIT_FACTION" or u == "player" then
			local fg = UnitFactionGroup("player")
			KR:SetStateConditionalValue("horde", fg == "Horde" and "*" or "")
			KR:SetStateConditionalValue("alliance", fg == "Alliance" and "*" or "")
			KR:SetStateConditionalValue("merc", "")
		end
	end
	T.OnStart(syncFactionGroup)
	T.On("PLAYER_ENTERING_WORLD", syncFactionGroup)
	T.On("UNIT_FACTION", syncFactionGroup)
	KR:SetAliasConditional("mercenary", "merc")
end)
securecall(function() -- moving
	KR:SetNonSecureConditional("moving", function()
		return GetUnitSpeed("player") > 0
	end)
end)
securecall(function() -- falling
	KR:SetNonSecureConditional("falling", function()
		return IsFalling()
	end)
end)
securecall(function() -- ready:spell name/spell id/item name/item id
	KR:SetNonSecureConditional("ready", function(_name, args)
		local gcS, gcL = GetSpellCooldown(61304)
		if not args or args == "" then
			return (gcS == 0 and gcL == 0)
		end

		local at = stringArgCache[args]
		local gcE = gcS and gcL and (gcS + gcL) or math.huge
		for i = 1, #at do
			local rc = at[i]
			local cdS, cdL, _cdA = GetSpellCooldown(rc)
			if cdL == nil then
				local _, iid = GetItemInfo(rc)
				iid = tonumber((iid or rc):match("item:(%d+)"))
				if iid then
					cdS, cdL, _cdA = GetItemCooldown(iid)
				end
			end
			if cdL == 0 or (cdS and cdL and (cdS + cdL) <= gcE) then
				return true
			end
		end

		return false
	end)
end)
securecall(function() -- have:item name/id
	KR:SetNonSecureConditional("have", function(_name, args)
		if not args or args == "" then
			return false
		end

		local at, GetItemCount = stringArgCache[args], GetItemCount
		for i = 1, #at do
			if (GetItemCount(at[i]) or 0) > 0 then
				return true
			end
		end

		return false
	end)
end)
securecall(function() -- self(de)buff:name, own(de)buff:name, (de)buff:name, cleanse
	local conditionalFilter = {
		selfbuff = "HELPFUL",
		selfdebuff = "HARMFUL",
		ownbuff = "HELPFUL PLAYER",
		owndebuff = "HARMFUL PLAYER",
		buff = "HELPFUL",
		debuff = "HARMFUL"
	}
	local function checkAura(name, args, target)
		target = (name == "selfbuff" or name == "selfdebuff") and "player" or target or "target"
		if not args or args == "" or not UnitExists(target) then
			return false
		end
		local at, filter = stringArgCache[args], conditionalFilter[name]
		for i = 1, 100 do
			local an = UnitAura(target, i, filter)
			if not an then
				return false
			end
			for j = 1, #at do
				if strcmputf8i(an, at[j]) == 0 then
					return true
				end
			end
		end
		return false
	end
	KR:SetNonSecureConditional("selfbuff", checkAura)
	KR:SetNonSecureConditional("selfdebuff", checkAura)
	KR:SetNonSecureConditional("debuff", checkAura)
	KR:SetNonSecureConditional("owndebuff", checkAura)
	KR:SetNonSecureConditional("buff", checkAura)
	KR:SetNonSecureConditional("ownbuff", checkAura)
	KR:SetNonSecureConditional("cleanse", function(_, _, target)
		target = target or "target"
		return UnitIsFriend("player", target) and UnitAura(target, 1, "HARMFUL RAID") ~= nil
	end)
end)
securecall(function() -- combo:count
	KR:SetNonSecureConditional("combo", function(_name, args)
		return GetComboPoints("player", "target") >= (tonumber(args) or 1)
	end)
end)
securecall(function() -- near:oid/cid
	KR:SetNonSecureConditional("near", function()
		return false
	end)
end)
securecall(function() -- race:token
	local map, _, raceToken = {
		Scourge = "Scourge/Undead/Forsaken"
	}, UnitRace("player")
	KR:SetStateConditionalValue("race", map[raceToken] or raceToken)
end)
securecall(function() -- professions
	local ct, ot = {}, {}
	local GetSpellName = GetSpellInfo
	local map = {
		[GetSpellName(3908) or ""] = "tail",
		[GetSpellName(2108) or ""] = "lw",
		[GetSpellName(2018) or ""] = "bs",
		[GetSpellName(2259) or ""] = "alch",
		[GetSpellName(4036) or ""] = "engi",
		[GetSpellName(7411) or ""] = "ench",
		[GetSpellName(2366) or ""] = "herb",
		[GetSpellName(2575) or ""] = "mine",
		[GetSpellName(8613) or ""] = "skin",
		[GetSpellName(2550) or ""] = "cook",
		[GetSpellName(3273) or ""] = "faid",
		[GetSpellName(7620) or ""] = "fish",
		[GetSpellName(20221) or ""] = "gobeng",
		[GetSpellName(20222) or ""] = "gobeng",
		[GetSpellName(20220) or ""] = "nomeng",
		[GetSpellName(20219) or ""] = "nomeng",
		[GetSpellName(25229) or ""] = "jc",
		[GetSpellName(45357) or ""] = "scri"
	}
	local absentProfs = "cook3 tail3 tail6 fish5 lw6 lw7 eng2 eng3 eng4 eng5 eng6 eng7 eng8 eng9 jc scri arch"
	map[""] = nil
	local function syncProf()
		ct, ot = ot, ct
		wipe(ct)
		local skills = T.compat.GetProfessionSkills({})
		for name, rank in pairs(skills) do
			local key = map[name]
			if key then
				ct[key] = rank
				if ot[key] ~= rank then
					KR:SetThresholdConditionalValue(key, rank)
				end
			end
		end
		for key in pairs(ot) do
			if not ct[key] then KR:SetThresholdConditionalValue(key, false) end
		end
	end
	for _, v in pairs(map) do
		KR:SetThresholdConditionalValue(v, false)
	end
	for v in absentProfs:gmatch("%S+") do
		KR:SetThresholdConditionalValue(v, false)
	end
	for alias, real in
		("tailoring:tail leatherworking:lw alchemy:alch engineering:engi enchanting:ench jewelcrafting:jc blacksmithing:bs inscription:scri herbalism:herb archaeology:arch cooking:cook fishing:fish firstaid:faid mining:mine skinning:skin"):gmatch(
			"(%a+):(%a+)") do
		KR:SetAliasConditional(alias, real)
	end
	local function syncProfSoon()
		T.Core:Debounce("professions", 0.5, syncProf)
	end
	T.OnStart(syncProf)
	T.On("CHAT_MSG_SKILL", syncProfSoon)
	T.On("SKILL_LINES_CHANGED", syncProfSoon)
end)
securecall(function() -- pet:stable id; havepet:stable id
	if playerClass ~= "HUNTER" then
		KR:SetStateConditionalValue("havepet", false)
		return
	end
	local pt = {}
	local function syncPet()
		wipe(pt)
		local o, hpo
		for i = 1, NUM_PET_ACTIVE_SLOTS or 5 do
			local _, n, _, r = GetStablePetInfo(i)
			if n and r then
				local k = n == r and n or (n .. "/" .. r)
				pt[k] = (pt[k] or ("[pet:" .. n .. (n ~= r and ",pet:" .. r .. "] " or "] ") .. k)) .. "/" .. i
				hpo = (hpo and hpo .. "/" .. i or i)
			end
		end
		for k, v in pairs(pt) do
			o = k:match("/") and (v .. (o and "; " .. o or "")) or ((o and o .. "; " or "") .. v)
		end
		KR:SetStateConditionalDriver("pet", "[nopet]; " .. (o and o .. "; 0" or " 0"), true)
		KR:SetStateConditionalValue("havepet", tostring(hpo or ""))
	end
	local function updatePet()
		T.Core:AfterCombat("pets", syncPet)
	end
	KR:SetStateConditionalValue("havepet", false)
	T.OnStart(syncPet)
	T.On("PET_STABLE_UPDATE", updatePet)
	T.On("LOCALPLAYER_PET_RENAMED", updatePet)
end)
KR:SetStateConditionalValue("game", "reborn/mop/wrath")
securecall(function() -- visual
	local f = CreateFrame("Frame", nil, nil, "SecureFrameTemplate")
	f:SetAttribute("EvaluateMacroConditional", 'return false')
	KR:SetSecureExternalConditional("visual", f, function()
		return true
	end)
end)
securecall(function() -- coven:kyrian/venthyr/fae/necro
	KR:SetStateConditionalValue("coven", false)
	KR:SetStateConditionalValue("acoven80", false)
	KR:SetAliasConditional("covenant", "coven")
	KR:SetAliasConditional("acovenant80", "acoven80")
end)
securecall(function() -- worldhover
	KR:SetStateConditionalValue("worldhover", false)
end)
securecall(function() -- imbuedmh, imbuedoh, imbuedrw
	KR:SetStateConditionalValue("imbuedmh", false)
	KR:SetStateConditionalValue("imbuedoh", false)
	KR:SetNonSecureConditional("imbuedmh", function()
		return not not GetWeaponEnchantInfo()
	end)
	KR:SetNonSecureConditional("imbuedoh", function()
		return not not select(4, GetWeaponEnchantInfo())
	end)
	KR:SetStateConditionalValue("imbuedrw", false)
end)
securecall(function() -- bar:id (future-aware)
	local CMD_SWAP, CMD_SET, NUM_PAGES = SLASH_SWAPACTIONBAR1, SLASH_CHANGEACTIONBAR1, NUM_ACTIONBAR_PAGES
	local argCache = {}
	local f = CreateFrame("Button", nil, nil, "SecureActionButtonTemplate")
	local re = WR.GetRestrictedEnvironment(f)
	f:SetAttribute("type", "actionbar")
	f:SetAttribute("useOnKeyDown", false)
	re.argCache = WR.newtable
	re.CMD_SWAP, re.NUM_PAGES = CMD_SWAP, NUM_PAGES
	re.RW, re.KR = RW:seclib(), KR:seclib()
	f:SetAttribute("RunSlashCmd", [=[-- AB_bar_runslash
		local setTo, cmd, v = nil, ...
		if cmd == CMD_SWAP then
			local a, b = v:match("(%d+)%s+(%d+)")
			a, b = tonumber(a), tonumber(b)
			if a and b and a >= 1 and b >= 1 and a <= NUM_PAGES and b <= NUM_PAGES then
				setTo = KR:RunAttribute("EvaluateCmdOptions", "[bar:" .. a .. "]") and b or a
			end
		else
			local a = tonumber(v)
			if a and a >= 1 and a <= NUM_PAGES then
				setTo = a
			end
		end
		if setTo then
			pendingValue, pendingRunID = setTo, RW:GetAttribute("PyrolysisRunID")
			return cmd .. " " .. v, "notified-click", setTo
		end
	]=])
	f:SetAttribute("RunSlashCmd-PreClick", [[-- AB_bar_runslash_pre
		local cmd, v = ...
		pendingValue, pendingRunID = nil
		self:SetAttribute("action", v)
	]])
	f:SetAttribute("EvaluateMacroConditional", [=[-- AB_bar_evalmc
		local name, cv, target, _mark, futureID = ...
		if name ~= "bar" or not cv or cv == "" then return end
		if futureID == "driver-construct" then
			return nil, "use-scop"
		elseif not pendingRunID or RW:GetAttribute("PyrolysisRunID") ~= pendingRunID then
			pendingValue, pendingRunID = nil
			return nil, "use-scop"
		end
		local am = argCache[cv]
		if am == nil then
			am = newtable()
			for d in cv:gmatch("%s*(%d*)[^/]*/*") do
				am[d ~= "" and d+0 or 0] = true
			end
			argCache[cv], am[0] = am, nil
		end
		return am[pendingValue] ~= nil
	]=])

	local currentFutureID, currentBarState
	local function hintBarCommand(slash, _unparsed, clause, _target, _, _, _, speculationID)
		if (clause or "") == "" then
			return
		end
		if slash == CMD_SWAP then
			local a, b = clause:match("(%d+)%s+(%d+)")
			a, b = tonumber(a), tonumber(b)
			if a and b and a >= 1 and b >= 1 and a <= NUM_PAGES and b <= NUM_PAGES then
				if currentFutureID ~= speculationID then
					currentFutureID, currentBarState = speculationID, GetActionBarPage()
				end
				currentBarState = currentBarState == a and b or a
			end
		else
			local a = tonumber(clause)
			if a and a >= 1 and a <= NUM_PAGES then
				currentFutureID, currentBarState = speculationID, a
			end
		end
	end
	local function hintBarCondition(_name, cv, _target, _, futureID)
		if not cv or cv == "" then
			return false
		end
		local am = argCache[cv]
		if am == nil then
			am = {}
			for d in cv:gmatch("%s*(%d*)[^/]*/*") do
				am[d ~= "" and d + 0 or 0] = true
			end
			am[0] = nil
			argCache[cv] = next(am) and am or false
		end
		return am and am[futureID == currentFutureID and currentBarState or GetActionBarPage()] or false
	end
	if RW:IsPyrolysisActive() and type(CMD_SET) == "string" and RW:GetCommandFlags(CMD_SET) then
		RW:RegisterCommandEx(CMD_SET, RW:GetCommandFlags(CMD_SET), f)
	end
	if RW:IsPyrolysisActive() and type(CMD_SWAP) == "string" and RW:GetCommandFlags(CMD_SWAP) then
		RW:RegisterCommandEx(CMD_SWAP, RW:GetCommandFlags(CMD_SWAP), f)
	end
	if type(CMD_SET) == "string" then
		RW:SetCommandHint(CMD_SET, math.huge, hintBarCommand)
	end
	if type(CMD_SWAP) == "string" then
		RW:SetCommandHint(CMD_SWAP, math.huge, hintBarCommand)
	end
	KR:SetSecureExternalConditional("bar", f, hintBarCondition)
end)
securecall(function() -- anyflyable
	KR:SetStateConditionalValue("blockedflyable", false)
	KR:SetStateConditionalValue("superflyable", false)
	KR:SetStateConditionalDriver("anyflyable", "[flyable] *;", false)
end)
KR:SetStateConditionalValue("holiday", false)
securecall(function() -- uslot:(slot token)
	KR:SetStateConditionalValue("uslot", false)
	local state, slots = "", {}
	for tk, sk in pairs({
		head = "HEADSLOT",
		neck = "NECKSLOT",
		shoulders = "SHOULDERSLOT",
		shirt = "SHIRTSLOT",
		chest = "CHESTSLOT",
		waist = "WAISTSLOT",
		legs = "LEGSSLOT",
		feet = "FEETSLOT",
		wrist = "WRISTSLOT",
		hands = "HANDSSLOT",
		finger1 = "FINGER0SLOT",
		finger2 = "FINGER1SLOT",
		trinket1 = "TRINKET0SLOT",
		trinket2 = "TRINKET1SLOT",
		back = "BACKSLOT",
		tabard = "TABARDSLOT"
	}) do
		local ok, slot = pcall(GetInventorySlotInfo, sk)
		slots[tk] = ok and slot or nil
	end
	local function syncActiveSlots()
		local GetItemSpell, o = GetItemSpell
		for token, i in next, slots do
			local link, _, sid = token and (GetInventoryItemLink("player", i) or GetInventoryItemID("player", i))
			if link then
				_, sid = GetItemSpell(link)
			end
			if sid and not IsPassiveSpell(sid) then
				o = o and (o .. "/" .. token) or token
			end
		end
		o = o or ""
		if state ~= o then
			state = o
			KR:SetStateConditionalValue("uslot", o)
		end
	end
	local function updateSlots()
		T.Core:AfterCombat("equipment", syncActiveSlots)
	end
	local function cueActiveSlotsSync()
		T.Core:NextFrame("equipment", updateSlots)
	end
	T.OnStart(cueActiveSlotsSync)
	T.On("PLAYER_EQUIPMENT_CHANGED", cueActiveSlotsSync)
	T.On("PLAYER_ENTERING_WORLD", cueActiveSlotsSync)
end)
securecall(function() -- encount:(e-{id}/token)
	KR:SetStateConditionalValue("encount", false)
	KR:SetAliasConditional("encounter", "encount")
	local function setEncounterState(state)
		T.encounter = state
		KR:SetStateConditionalValue("encount", state or false)
	end
	T.On("ENCOUNTER_START", function(_, eid)
		if eid and not InCombatLockdown() then setEncounterState("e-" .. eid) end
	end)
	local function clearEncounter()
		if T.encounter then setEncounterState(nil) end
	end
	T.On("ENCOUNTER_END", clearEncounter)
	T.On("PLAYER_REGEN_ENABLED", clearEncounter)
	T.On("PLAYER_ENTERING_WORLD", function(_, _, reload)
		local state = reload and type(OPie_SavedDataPC) == "table" and OPie_SavedDataPC.Encounter
		if type(state) == "string" and state:match("^e%-%d+$") then setEncounterState(state) end
		return "remove"
	end)
end)

securecall(function() -- myth:token
	KR:SetStateConditionalValue("myth", false)
end)
securecall(function() -- prey:qid
	KR:SetStateConditionalValue("prey", false)
end)

securecall(function() -- Managed role units
	local mh = CreateFrame("Frame", nil, nil, "SecureFrameTemplate")
	SecureHandlerSetFrameRef(mh, "KR", KR:seclib())
	SecureHandlerExecute(mh, [=[-- MRU_Init_Manager
		KR, uf, ul, spare = self:GetFrameRef("KR"), newtable(), newtable(), newtable()
		self:SetAttribute("frameref-KR", nil)
	]=])
	local syncUnits = [==[-- MRU_Sync
		local nl, key, nj, fa = spare, %q, 1
		ul[key], spare, fa = nl, ul[key], uf[key]
		for i=1,40 do
			local u = fa[i]:GetAttribute("unit")
			if u then
				nl[i] = u
			else
				for j=i,#nl do
					nl[j] = nil
				end
				break
			end
		end
		for i=1,#nl do
			local u = nl[i]
			if u ~= playerUnit then
				KR:RunAttribute("SetAliasUnit", key .. nj, u)
				nj = nj + 1
			end
		end
		for i=nj,#spare do
			KR:RunAttribute("SetAliasUnit", key .. i, "raid42")
		end
		self:Show()
	]==]
	local function SpawnHeader(key, ...)
		local h = CreateFrame("Frame", nil, nil, "SecureGroupHeaderTemplate")
		for i = 1, 40 do
			local c = CreateFrame("Frame", nil, h, "SecureFrameTemplate")
			h:SetAttribute("child" .. i, c)
			SecureHandlerSetFrameRef(mh, "u" .. i, c)
			KR:SetAliasUnit(key .. i, "raid42")
		end
		SecureHandlerExecute(mh, ([[-- MRU_SpawnHeader_Init
			local a, k = newtable(), %q
			for i=1,40 do
				a[i] = self:GetFrameRef("u" .. i)
				self:SetAttribute("frameref-u" .. i, nil)
			end
			uf[k], ul[k] = a, newtable()
		]]):format(key))
		local cu = CreateFrame("Frame", nil, h, "SecureFrameTemplate")
		SecureHandlerWrapScript(cu, "OnHide", mh, syncUnits:format(key))
		h:SetAttribute("child41", cu)
		h:SetAttribute("template", "ImpossibleFrameTemplate")
		h:SetAttribute("templateType", "Frame")
		h:SetAttribute("showRaid", true)
		h:SetAttribute("showParty", true)
		h:SetAttribute("showPlayer", false)
		h:SetAttribute("groupingOrder", "1,2,3,4,5,6,7,8")
		h:SetAttribute("sortMethod", "NAME")
		for i = 1, select("#", ...), 2 do
			local k, v = select(i, ...)
			h:SetAttribute(k, v)
		end
		return h
	end
	local ph = CreateFrame("Frame", nil, nil, "SecureGroupHeaderTemplate")
	do
		local c = CreateFrame("Frame", nil, ph, "SecureFrameTemplate")
		ph:SetAttribute("child1", c)
		SecureHandlerWrapScript(c, "OnAttributeChanged", mh, [=[-- MRU_Player_Change
			if name ~= "unit" or value == playerUnit then return end
			playerUnit = value
			for key, v in pairs(ul) do
				local nj = 1
				for i=1,#v do
					local u = v[i]
					if u ~= playerUnit then
						KR:RunAttribute("SetAliasUnit", key .. nj, u)
						nj = nj + 1
					end
				end
				KR:RunAttribute("SetAliasUnit", key .. nj, "raid42")
			end
		]=])
		ph:SetAttribute("showRaid", true)
		ph:SetAttribute("showParty", false)
		ph:SetAttribute("showPlayer", false)
		ph:SetAttribute("nameList", (UnitName("player")))
		ph:Show()
	end
	SpawnHeader("tank", "roleFilter", "TANK"):Show()
	SpawnHeader("mtank", "roleFilter", "MAINTANK"):Show()
	SpawnHeader("assist", "roleFilter", "MAINASSIST"):Show()
	SpawnHeader("healer", "roleFilter", "HEALER"):Show()
	SpawnHeader("dps", "roleFilter", "DAMAGER"):Show()
end)
