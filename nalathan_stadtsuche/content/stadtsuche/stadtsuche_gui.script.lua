local react = ug_require "::/gui/main/react.lua"
local builtin = ug_require "::/gui/main/builtin.lua"
local game_react_globals = ug_require "::/gui/main/game_react_globals.tl"
local main_mod_button_area = ug_require "::/gui/main/main_mod_button_area.tl"
local styleutil = ug_require "::/gui/main/styleutil.tl"

local okLogic, logic = pcall(require, "nalathan_stadtsuche::/stadtsuche/stadtsuche_logic.lua")

local function guiLog(text)
	pcall(function() log.warning("[Stadtsuche] " .. text) end)
end

if not okLogic then guiLog("Logikmodul nicht geladen: " .. tostring(logic)) end

local loggedTowns = {}
local loggedUsageError = false

local function readTowns()
	local towns = {}
	local okAll, entities = pcall(api.engine.getEntitiesWithComponent, api.type.ComponentType.TOWN)
	if not okAll then
		guiLog("Staedte lesen fehlgeschlagen: " .. tostring(entities))
		return towns
	end
	for __, entity in ipairs(entities) do
		local okName, name = pcall(api.engine.util.getEntityName, entity)
		local population, used = 0, 0
		local okUse, use = pcall(api.engine.util.town.getTownCapacityUsage, entity)
		if okUse and type(use) == "table" and use[1] then
			used = tonumber(use[1].used) or 0
			population = tonumber(use[1].capacity) or 0
		elseif not loggedUsageError then
			loggedUsageError = true
			guiLog("Einwohner lesen fehlgeschlagen: " .. tostring(use))
		end
		if okName and type(name) == "string" and name ~= "" then
			towns[#towns + 1] = { entity = entity, name = name, population = population }
			if not loggedTowns[entity] then
				loggedTowns[entity] = true
				guiLog(string.format("Stadt %s '%s' Einwohner %d (belegt %d)", tostring(entity), name, population, used))
			end
		else
			guiLog("Stadt ohne Namen " .. tostring(entity))
		end
	end
	return towns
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
		local towns = readTowns()
		local hits, total = logic.search(towns, text, logic.MAX_HITS)
		if lastLogged ~= text then
			lastLogged = text
			guiLog(string.format("Suche '%s': %d von %d Staedten", text, total, #towns))
		end
		for __, t in ipairs(hits) do
			rows[#rows + 1] = builtin.Button{
				content = builtin.TextView{ meta = { class = "font-scale-body" }, text = string.format("%s (%d)", t.name, t.population) },
				onClick = function()
					local ok, err = pcall(api.gui.camera.focusEntity, t.entity)
					guiLog(string.format("Kamera zu %s (%s): %s", t.name, tostring(t.entity), ok and "ok" or tostring(err)))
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
		guiLog("Kein Fenster-API")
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
