local react = ug_require "::/gui/main/react.lua"
local builtin = ug_require "::/gui/main/builtin.lua"
local game_react_globals = ug_require "::/gui/main/game_react_globals.tl"
local main_mod_button_area = ug_require "::/gui/main/main_mod_button_area.tl"
local styleutil = ug_require "::/gui/main/styleutil.tl"

local okLogic, logic = pcall(require, "nalathan_stadtsuche::/stadtsuche/stadtsuche_logic.lua")

local DEBUG = false
local function guiLog(text)
	if DEBUG then pcall(function() log.warning("[Stadtsuche] " .. text) end) end
end
local function guiErr(text)
	pcall(function() (log.error or log.warning)("[Stadtsuche] " .. text) end)
end

if not okLogic then guiErr("Logikmodul nicht geladen: " .. tostring(logic)) end

local loggedItems = {}
local loggedUsageError = false
local cache = { at = -1e9, items = nil }

local KINDS = {
	{ key = "town", component = "TOWN", label = nil },
	{ key = "industry", component = "INDUSTRY", label = "STADTSUCHE_ART_INDUSTRY" },
	{ key = "station", component = "STATION_GROUP", label = "STADTSUCHE_ART_STATION" },
	{ key = "line", component = "LINE", label = "STADTSUCHE_ART_LINE", list = function() return api.engine.system.lineSystem.getLines() end },
	{ key = "depot", component = "VEHICLE_DEPOT", label = "STADTSUCHE_ART_DEPOT" },
	{ key = "warehouse", component = "WAREHOUSE", label = "STADTSUCHE_ART_WAREHOUSE" },
}

local function entityName(entity)
	local okName, name = pcall(api.engine.util.getEntityName, entity)
	if okName and type(name) == "string" and name ~= "" then return name end
	local okC, comp = pcall(api.engine.getComponent, entity, api.type.ComponentType.NAME)
	if okC and comp and type(comp.name) == "string" and comp.name ~= "" then return comp.name end
	return nil
end

local function townPopulation(entity)
	local population, used = 0, 0
	local okUse, use = pcall(api.engine.util.town.getTownCapacityUsage, entity)
	if okUse and type(use) == "table" and use[1] then
		used = tonumber(use[1].used) or 0
		population = tonumber(use[1].capacity) or 0
	elseif not loggedUsageError then
		loggedUsageError = true
		guiErr("Einwohner lesen fehlgeschlagen: " .. tostring(use))
	end
	return population, used
end

local function readItems()
	local now = os.clock()
	if cache.items and now - cache.at < 1 then return cache.items end
	local items = {}
	for order, kind in ipairs(KINDS) do
		local okAll, entities = false, nil
		if kind.list then
			okAll, entities = pcall(kind.list)
		else
			local okType, componentType = pcall(function() return api.type.ComponentType[kind.component] end)
			if okType and componentType then
				okAll, entities = pcall(api.engine.getEntitiesWithComponent, componentType)
			end
		end
		if okAll and type(entities) ~= "table" then okAll, entities = false, "keine Liste: " .. type(entities) end
		if not okAll then
			guiErr(kind.key .. " lesen fehlgeschlagen: " .. tostring(entities))
		else
			for __, entity in ipairs(entities) do
				local name = entityName(entity)
				if name then
					local item = { entity = entity, name = name, kind = kind.key, label = kind.label, order = order, population = 0 }
					local detail = ""
					if kind.key == "town" then
						local population, used = townPopulation(entity)
						item.population = population
						detail = string.format(" Einwohner %d (belegt %d)", population, used)
					end
					items[#items + 1] = item
					local id = kind.key .. tostring(entity)
					if not loggedItems[id] then
						loggedItems[id] = true
						guiLog(string.format("%s %s '%s'%s", kind.key, tostring(entity), name, detail))
					end
				else
					local id = "noname" .. kind.key .. tostring(entity)
					if not loggedItems[id] then
						loggedItems[id] = true
						guiLog(kind.key .. " ohne Namen " .. tostring(entity))
					end
				end
			end
		end
	end
	cache.at, cache.items = now, items
	return items
end

local function focusTarget(item)
	if item.kind ~= "line" then return item.entity end
	local target = nil
	pcall(function()
		local comp = api.engine.getComponent(item.entity, api.type.ComponentType.LINE)
		if comp and comp.stops and comp.stops[1] then target = comp.stops[1].stationGroup end
	end)
	return target or item.entity
end

local function rowText(item)
	if item.kind == "town" then return string.format("%s (%d)", item.name, item.population) end
	return string.format("%s  [%s]", item.name, _(item.label))
end

local SearchWindow

local function closeWindow()
	local windowApi = game_react_globals.getDefaultWindowApi()
	if windowApi then windowApi.removeAllWindows(SearchWindow) end
end

local lastLogged = nil

SearchWindow = react.RegisterWrapperRecipe("NalathanStadtsucheWindow", builtin.Window, function(_params)
	local query = react.useStateLazy(function() return "" end)
	local text = query:old() or ""
	local rows = {
		builtin.Component{ meta = { styleSheet = styleutil.makeStyle{ size = { 320, 1 } } } },
		builtin.TextInputField{
			meta = { class = "no-clear-button" },
			value = text,
			placeholderText = _("STADTSUCHE_PLATZHALTER"),
			acceptOnFocusLoss = true,
			maxLength = 40,
			onTyping = function(v) query:set(v) end,
			onValueChange = function(v) query:set(v) end,
			virtualKeyboardTitle = _("STADTSUCHE_TITEL"),
			virtualKeyboardDescription = _("STADTSUCHE_PLATZHALTER"),
		},
	}
	if okLogic and text ~= "" then
		local items = readItems()
		local hits, total = logic.search(items, text, logic.MAX_HITS)
		if lastLogged ~= text then
			lastLogged = text
			guiLog(string.format("Suche '%s': %d von %d Eintraegen", text, total, #items))
		end
		for __, t in ipairs(hits) do
			rows[#rows + 1] = builtin.Button{
				content = builtin.TextView{ meta = { class = "font-scale-body" }, text = rowText(t) },
				onClick = function()
					local target = focusTarget(t)
					local ok, err = pcall(api.gui.camera.focusEntity, target)
					guiLog(string.format("Kamera zu %s %s (%s, Ziel %s): %s", t.kind, t.name, tostring(t.entity), tostring(target), ok and "ok" or tostring(err)))
				end,
			}
		end
		if total == 0 then
			rows[#rows + 1] = builtin.TextView{ meta = { class = "font-scale-body" }, text = _("STADTSUCHE_KEINE") }
		elseif total > #hits then
			rows[#rows + 1] = builtin.TextView{ meta = { class = "font-scale-body" }, text = string.format(_("STADTSUCHE_MEHR"), total - #hits) }
		end
	end
	return builtin.Window{
		title = _("STADTSUCHE_TITEL"),
		closable = true,
		movable = true,
		initialX = 0.5,
		initialY = 0.2,
		alwaysOnTop = true,
		id = "nalathanStadtsucheWindow",
		onClose = function()
			guiLog("Fenster geschlossen")
			lastLogged = nil
			closeWindow()
		end,
		content = builtin.BoxLayout{
			orientation = builtin.type.Orientation.Vertical,
			children = rows,
		},
	}
end)

local function openWindow()
	local windowApi = game_react_globals.getDefaultWindowApi()
	if not windowApi then
		guiErr("Kein Fenster-API")
		return
	end
	guiLog("Fenster geoeffnet")
	windowApi.removeAllWindows(SearchWindow)
	windowApi.addSingletonWindow(SearchWindow, {})
end

local StadtsuchePlugin = react.RegisterPluginRecipe(main_mod_button_area.MainModButtonAreaExtension, "NalathanStadtsuchePlugin", function()
	return builtin.BoxLayout{
		orientation = builtin.type.Orientation.Vertical,
		children = {
			builtin.Button{
				meta = { tooltip = _("STADTSUCHE_TITEL") },
				content = builtin.ImageView{
					meta = { tooltip = _("STADTSUCHE_TITEL"), styleSheet = styleutil.makeStyle{ size = { 32, 32 } } },
					path = "nalathan_stadtsuche::/stadtsuche/search_icon.tga",
					scaling = builtin.type.ImageViewScaling.AutoFit,
				},
				onClick = function() pcall(openWindow) end,
			},
		},
	}
end)

function data()
	return {
		StadtsuchePlugin = StadtsuchePlugin,
	}
end
