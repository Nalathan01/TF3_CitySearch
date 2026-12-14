local M = {}

M.MAX_HITS = 15

function M.lower(text)
	return string.lower(tostring(text or ""))
end

function M.matches(name, query)
	if query == nil or query == "" then return false end
	return string.find(M.lower(name), M.lower(query), 1, true) ~= nil
end

function M.search(towns, query, maxHits)
	local hits = {}
	for __, t in ipairs(towns) do
		if M.matches(t.name, query) then hits[#hits + 1] = t end
	end
	table.sort(hits, function(a, b)
		if a.population ~= b.population then return a.population > b.population end
		return M.lower(a.name) < M.lower(b.name)
	end)
	local total = #hits
	local out = {}
	for i = 1, math.min(total, maxHits or M.MAX_HITS) do out[i] = hits[i] end
	return out, total
end

return M
