local ROOT = "nalathan_stadtsuche/content/stadtsuche/"
local logic = dofile(ROOT .. "stadtsuche_logic.lua")
local fails, count = 0, 0
local function check(name, cond)
	count = count + 1
	if not cond then fails = fails + 1 print("FAIL " .. name) end
end

local towns = {
	{ entity = 1, name = "Berlin", population = 5000 },
	{ entity = 2, name = "Bergheim", population = 800 },
	{ entity = 3, name = "Neu-Berlin (umbenannt)", population = 1200 },
	{ entity = 4, name = "Aachen", population = 300 },
	{ entity = 5, name = "Ärgernis", population = 10 },
}

local hits, total = logic.search(towns, "ber", 15)
check("teilstring zaehlt", total == 3 and #hits == 3)
check("sortiert nach einwohnern", hits[1].name == "Berlin" and hits[2].name == "Neu-Berlin (umbenannt)" and hits[3].name == "Bergheim")
hits, total = logic.search(towns, "BERLIN", 15)
check("gross klein egal", total == 2)
hits, total = logic.search(towns, "umbenannt", 15)
check("umbenannte gefunden", total == 1 and hits[1].entity == 3)
hits, total = logic.search(towns, "", 15)
check("leer keine treffer", total == 0 and #hits == 0)
hits, total = logic.search(towns, "xyz", 15)
check("kein treffer", total == 0)
hits, total = logic.search(towns, "e", 2)
check("maximal begrenzt", #hits == 2 and total == 5)
hits, total = logic.search({ { entity = 1, name = "Hamburg Hbf", kind = "station", order = 3 }, { entity = 2, name = "Hamburg", population = 10, order = 1 }, { entity = 3, name = "Hamburger Werk", kind = "industry", order = 2 } }, "hamburg", 15)
check("staedte vor industrien vor haltestellen", total == 3 and hits[1].entity == 2 and hits[2].entity == 3 and hits[3].entity == 1)
hits, total = logic.search(towns, "(", 15)
check("sonderzeichen wörtlich", total == 1)
hits, total = logic.search(towns, "%", 15)
check("prozent wörtlich", total == 0)
hits, total = logic.search({ { entity = 9, name = "Gleich A", population = 5 }, { entity = 8, name = "Gleich B", population = 5 } }, "gleich", 15)
check("gleichstand alphabetisch", hits[1].name == "Gleich A")
check("nil query", logic.matches("Berlin", nil) == false)
check("nil name", logic.matches(nil, "a") == false)

local logs = {}
log = { warning = function(m) logs[#logs + 1] = m end }
local DATA = {
	TOWN = { 101, 102, 103 },
	INDUSTRY = { 201 },
	STATION_GROUP = { 301, 302 },
	VEHICLE_DEPOT = { 501 },
	WAREHOUSE = {},
}
local names = { [101] = "Hamburg", [102] = "Hannover", [103] = "", [201] = "Hanf Fabrik", [301] = "Hamburg Hbf", [302] = "Bremen", [401] = "Linie Hamburg Bremen", [501] = "Depot Ha" }
local usage = { [101] = { { used = 4000, capacity = 5000 } }, [102] = { { used = 0, capacity = 700 } }, [103] = {} }
local focused = {}
local ct = setmetatable({}, { __index = function(_, k) return k end })
api = {
	type = { ComponentType = ct },
	engine = {
		system = { lineSystem = { getLines = function() return { 401 } end } },
		getEntitiesWithComponent = function(c) if c == "LINE" then error("Cannot loop over this component type") end return DATA[c] end,
		getComponent = function(e, c) if c == "LINE" and e == 401 then return { stops = { { stationGroup = 301 } } } end end,
		util = { getEntityName = function(e) return names[e] end, town = { getTownCapacityUsage = function(e) return usage[e] end } },
	},
	gui = { camera = { focusEntity = function(e) focused[#focused + 1] = e end } },
}
local windowFn
ug_require = function(p)
	if p:find("react.lua") then return { RegisterWrapperRecipe = function(_, _, f) windowFn = f return f end, RegisterPluginRecipe = function(_, _, f) return f end, useStateLazy = function() return { old = function() return "ha" end, set = function() end } end } end
	if p:find("game_react_globals") then return { getDefaultWindowApi = function() return nil end } end
	if p:find("main_mod_button_area") then return { MainModButtonAreaExtension = {} } end
	return setmetatable({ type = { Orientation = { Vertical = "V", Horizontal = "H" }, ImageViewScaling = { AutoFit = "A" } } }, { __index = function(_, k) return function(t) t.kind = k return t end end })
end
local STR = { STADTSUCHE_ART_INDUSTRY = "Industrie", STADTSUCHE_ART_STATION = "Haltestelle", STADTSUCHE_ART_LINE = "Linie", STADTSUCHE_ART_DEPOT = "Depot" }
_ = function(k) return STR[k] or k end
local realRequire = require
require = function(p)
	if p == "nalathan_stadtsuche::/stadtsuche/stadtsuche_logic.lua" then return logic end
	return realRequire(p)
end
dofile(ROOT .. "stadtsuche_gui.script.lua")
local plugin = data().StadtsuchePlugin
local root = plugin()
check("plugin liefert layout", root.kind == "BoxLayout" and root.children[1].kind == "Button" and root.children[1].onClick ~= nil and root.children[1].content.path:find("search_icon.tga", 1, true) ~= nil)

local win = windowFn({})
local rows = win.content.children
check("fenster: spacer, feld, 6 treffer", #rows == 8)
local texts = {}
for i = 3, #rows do texts[#texts + 1] = rows[i].content.text end
check("reihenfolge und texte", texts[1] == "Hamburg (5000)" and texts[2] == "Hannover (700)" and texts[3] == "Hanf Fabrik  [Industrie]" and texts[4] == "Hamburg Hbf  [Haltestelle]" and texts[5] == "Linie Hamburg Bremen  [Linie]" and texts[6] == "Depot Ha  [Depot]")
rows[3].onClick()
check("kamera stadt", focused[1] == 101)
rows[7].onClick()
check("kamera linie springt zur ersten haltestelle", focused[2] == 301)
rows[5].onClick()
check("kamera industrie", focused[3] == 201)
local joined = table.concat(logs, "\n")
check("kein fehler im log", not joined:find("fehlgeschlagen") and not joined:find("nicht geladen"))
check("log suche", joined:find("Suche 'ha': 6 von 7", 1, true) ~= nil)
check("log belegung", joined:find("Einwohner 5000 (belegt 4000)", 1, true) ~= nil)
check("log namenlos", joined:find("town ohne Namen 103", 1, true) ~= nil)
check("log kamera linie", joined:find("Ziel 301", 1, true) ~= nil)

print(string.format("%d Pruefungen, %d Fehler", count, fails))
os.exit(fails == 0 and 0 or 1)
