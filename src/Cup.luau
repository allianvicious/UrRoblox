-- A court holds two simultaneous matches. Participant indices stay stable
-- after departures; no replacements, rematches or mid-round reseeding.
local Cup = {}

function Cup.groups(count, courts)
	local sizes = {}
	while count >= 2 and #sizes < courts do
		local size = if count == 5 and courts - #sizes >= 2 then 3 else math.min(4, count)
		table.insert(sizes, size)
		count -= size
	end
	return sizes
end

function Cup.new(names)
	assert(#names >= 2 and #names <= 4)
	local ring, rows, rounds = {}, {}, {}
	for i, name in names do
		ring[i] = i
		rows[i] = { index = i, name = name, wins = 0, draws = 0, losses = 0, points = 0 }
	end
	if #ring % 2 == 1 then table.insert(ring, 0) end
	for r = 1, #ring - 1 do
		local pairs = {}
		for i = 1, #ring / 2 do
			local a, b = ring[i], ring[#ring + 1 - i]
			if a ~= 0 and b ~= 0 then
				table.insert(pairs, { a, b })
			end
		end
		rounds[r] = pairs
		table.insert(ring, 2, table.remove(ring))
	end
	return { rows = rows, rounds = rounds, round = 0, pending = 0 }
end

function Cup.score(cup, pair, winner)
	if pair.result or pair.round ~= cup.round then return false end
	assert(winner == 0 or winner == pair[1] or winner == pair[2])
	local a, b = cup.rows[pair[1]], cup.rows[pair[2]]
	pair.result = winner
	cup.pending -= 1
	if a.out and b.out then return true end
	if winner == 0 then
		a.draws += 1
		b.draws += 1
		a.points += 1
		b.points += 1
	else
		if winner == b.index then a, b = b, a end
		a.wins += 1
		b.losses += 1
		a.points += 3
	end
	return true
end

function Cup.advance(cup)
	assert(cup.pending == 0 and not cup.done)
	local live = 0
	for _, row in cup.rows do
		if not row.out then live += 1 end
	end
	if live < 2 or cup.round == #cup.rounds then
		cup.done = true
		return {}
	end
	cup.round += 1
	local active = {}
	for _, row in cup.rows do row.status = if row.out then "Out" else "Bye" end
	local pairs = cup.rounds[cup.round]
	cup.pending = #pairs
	for _, pair in pairs do
		pair.round = cup.round
		local a, b = cup.rows[pair[1]], cup.rows[pair[2]]
		if a.out or b.out then
			local remaining = if a.out then b else a
			if not remaining.out then remaining.status = "Walkover" end
			Cup.score(cup, pair, remaining.index)
		else
			a.status, b.status = "Playing", "Playing"
			table.insert(active, pair)
		end
	end
	return active
end

function Cup.ranking(cup)
	local rows = table.clone(cup.rows)
	table.sort(rows, function(a, b)
		if a.out ~= b.out then return not a.out end
		if a.points ~= b.points then return a.points > b.points end
		return a.index < b.index
	end)
	for i, row in rows do
		local above = rows[i - 1]
		row.rank = if above and above.points == row.points then above.rank else i
	end
	return rows
end

return Cup
