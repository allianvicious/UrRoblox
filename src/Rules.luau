-- Modern seven-counter route. Index p + 1 stores the count at position p,
-- including reserve (0) and home (15); dense arrays travel intact over remotes.
local Rules = {}
Rules.outer = { 4, 3, 2, 1, 0, 15, 14, 13 }

function Rules.rosette(p)
	return p == 4 or p == 8 or p == 14
end

function Rules.shared(p)
	return p >= 5 and p <= 12
end

function Rules.roll(bit)
	local dice = { bit(), bit(), bit(), bit() }
	return dice[1] + dice[2] + dice[3] + dice[4], dice
end

function Rules.new(bit)
	local a, b, ties = 0, 0, -1
	repeat
		a, b = Rules.roll(bit), Rules.roll(bit)
		ties += 1
	until a ~= b
	local pieces = table.create(16, 0)
	pieces[1] = 7
	return {
		pieces = { pieces, table.clone(pieces) },
		opening = { a, b, ties },
		turn = if a > b then 1 else 2,
		dice = {},
	}
end

function Rules.legal(g)
	local choices = {}
	if g.winner or not g.roll or g.roll == 0 then
		return choices
	end
	local own, other = g.pieces[g.turn], g.pieces[3 - g.turn]
	for from = 0, 15 - g.roll do
		local to = from + g.roll
		if own[from + 1] > 0 and (to == 15 or own[to + 1] == 0)
			and not (to == 8 and other[9] > 0) then
			table.insert(choices, from)
		end
	end
	return choices
end

-- Nothing comes from the client except roll/move and a proposed source.
function Rules.act(g, action, from, bit)
	if g.winner then return false end
	local side = g.turn
	if action == "roll" and not g.roll then
		g.roll, g.dice = Rules.roll(bit)
		g.last = { side = side, sum = g.roll }
		if #Rules.legal(g) == 0 then
			g.turn, g.roll = 3 - side, nil
			g.last.pass = true
		end
		return true
	end
	if action ~= "move" or type(from) ~= "number" or not table.find(Rules.legal(g), from) then
		return false
	end
	local to = from + g.roll
	local own, other = g.pieces[side], g.pieces[3 - side]
	own[from + 1] -= 1
	own[to + 1] += 1
	g.last = { side = side, from = from, to = to, sum = g.roll }
	g.roll = nil
	if Rules.shared(to) and other[to + 1] == 1 then
		other[to + 1] = 0
		other[1] += 1
		g.last.capture = true
	end
	if own[16] == 7 then
		g.winner = side
	elseif not Rules.rosette(to) then
		g.turn = 3 - side
	end
	return true
end

return Rules
