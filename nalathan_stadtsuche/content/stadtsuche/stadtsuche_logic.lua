local M = {}

M.MAX_HITS = 20

function M.lower(text)
	return string.lower(tostring(text or ""))
end

function M.matches(name, query)
	if query == nil or query == "" then return false end
	return string.find(M.lower(name), M.lower(query), 1, true) ~= nil
end

function M.search(items, query, maxHits)
	local hits = {}
	for __, t in ipairs(items) do
		if M.matches(t.name, query) then hits[#hits + 1] = t end
	end
	table.sort(hits, function(a, b)
		local oa, ob = a.order or 1, b.order or 1
		if oa ~= ob then return oa < ob end
		local pa, pb = a.population or 0, b.population or 0
		if pa ~= pb then return pa > pb end
		return M.lower(a.name) < M.lower(b.name)
	end)
	local total = #hits
	local out = {}
	for i = 1, math.min(total, maxHits or M.MAX_HITS) do out[i] = hits[i] end
	return out, total
end

return M
