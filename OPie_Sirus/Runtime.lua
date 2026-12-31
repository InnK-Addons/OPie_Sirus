local folder, T = ...
local FW = InnKFW
local Core = { active = false }
local setup, events = {}, {}

function T.OnStart(fn)
	setup[#setup + 1] = fn
end

local function find(list, fn)
	for i = 1, #list do
		if list[i] == fn then return i end
	end
end

function T.Off(event, fn)
	local list = events[event]
	local i = list and find(list, fn)
	if not i then return end
	table.remove(list, i)
	if Core.active then Core:OffFor(fn, event) end
end

local function deliver(fn, event, ...)
	if fn(event, ...) == "remove" then
		T.Off(event, fn)
	end
end

function T.On(event, fn)
	local list = events[event]
	if not list then
		list = {}
		events[event] = list
	elseif find(list, fn) then
		return
	end
	list[#list + 1] = fn
	if Core.active then
		Core:OnFor(fn, event, deliver)
	end
end

function T.OnProfileChanged(fn)
	T.OnStart(function(m)
		m:ListenFor(fn, "OPie.ProfileChanged", deliver)
	end)
end

function T.Hook(target, method, fn)
	T.OnStart(function(m)
		m:Hook(target, method, fn)
	end)
	if Core.active then
		Core:Hook(target, method, fn)
	end
end

local function ready()
	if type(FW) ~= "table" or type(FW.Addon) ~= "function" or type(FW.Module) ~= "function" then return false end
	local methods = FW.Modules
	if type(methods) ~= "table" or type(methods.HasMethod) ~= "function" then return false end
	local required = "OnFor OffFor ListenFor OnRelease Hook HookScript NextFrame Slash After AfterCombat UI Timer Debounce Emit"
	for name in required:gmatch("%S+") do
		if not methods:HasMethod(name) then return false end
	end
	return true
end
if not ready() then
	T.Core = Core
	print(GetLocale() == "ruRU" and "|cffff6600OPie|r Обновите !InnK-Libs и отключите отдельный InnK-FW."
		or "|cffff6600OPie|r Update !InnK-Libs and disable the standalone InnK-FW.")
	return
end

T.framework = FW:Addon("OPie", {
	title = "OPie", api = "0.1", sv = "OPieFWDB", version = GetAddOnMetadata(folder, "Version")
})
Core = FW:Module("OPie.Core", {
	title = "OPie", secure = true, namespace = false, requires = {"InnKFW.UI"}
})
T.Core = Core

function Core:OnEnable()
	for event, list in pairs(events) do
		for i = 1, #list do
			self:OnFor(list[i], event, deliver)
		end
	end
	self:OnRelease(T.ReleaseBindings)
	T.LoadProfile()
	for i = 1, #setup do
		setup[i](self)
	end
	T.StartRings()
end

function Core:OnDisable()
	T.StopRings()
end
