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
local windowFn
local ENT = { 101, 102, 103 }
local names = { [101] = "Hamburg", [102] = "Hannover", [103] = "" }
local usage = { [101] = { { used = 4000, capacity = 5000 } }, [102] = { { used = 0, capacity = 700 } }, [103] = {} }
local focused = {}
api = {
	type = { ComponentType = { TOWN = "TOWN" } },
	engine = {
		getEntitiesWithComponent = function() return ENT end,
		util = { getEntityName = function(e) return names[e] end, town = { getTownCapacityUsage = function(e) return usage[e] end } },
	},
	gui = { camera = { focusEntity = function(e) focused[#focused + 1] = e end } },
}
ug_require = function(p)
	if p:find("react.lua") then return { RegisterWrapperRecipe = function(_, _, f) windowFn = f return f end, RegisterPluginRecipe = function(_, _, f) return f end, useStateLazy = function() return { old = function() return "ha" end, set = function() end } end } end
	if p:find("game_react_globals") then return { getDefaultWindowApi = function() return nil end } end
	if p:find("main_mod_button_area") then return { MainModButtonAreaExtension = {} } end
	return setmetatable({ type = { Orientation = { Vertical = "V", Horizontal = "H" }, ImageViewScaling = { AutoFit = "A" } } }, { __index = function(_, k) return function(t) t.kind = k return t end end })
end
_ = function(k) return k end
local realRequire = require
require = function(p)
	if p == "nalathan_stadtsuche::/stadtsuche/stadtsuche_logic.lua" then return logic end
	return realRequire(p)
end
dofile(ROOT .. "stadtsuche_gui.script.lua")
local plugin = data().StadtsuchePlugin
check("plugin baut button", type(plugin) == "function" and type(plugin()) == "table")
local root = plugin()
check("plugin liefert layout", root.kind == "BoxLayout" and root.children[1].kind == "Button" and type(root.children) == "table" and #root.children == 1 and root.children[1].onClick ~= nil and root.children[1].content.path:find("search_icon.tga", 1, true) ~= nil)
local joined = table.concat(logs, "\n")
check("kein fehler im log", not joined:find("fehlgeschlagen") and not joined:find("nicht geladen"))

local win = windowFn({})
local rows = win.content.children
check("fenster hat feld und 2 treffer", #rows == 4)
check("treffer mit einwohnern", rows[3].content.text == "Hamburg (5000)" and rows[4].content.text == "Hannover (700)")
rows[3].onClick()
check("kamera springt", focused[1] == 101)
joined = table.concat(logs, "\n")
check("log enthaelt suche", joined:find("Suche 'ha': 2 von 2", 1, true) ~= nil)
check("log enthaelt belegung", joined:find("Einwohner 5000 (belegt 4000)", 1, true) ~= nil)
check("namenlose gemeldet", joined:find("Stadt ohne Namen 103", 1, true) ~= nil)
print(string.format("%d Pruefungen, %d Fehler", count, fails))
os.exit(fails == 0 and 0 or 1)
