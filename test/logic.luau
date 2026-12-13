local Rules = require("../src/Rules")
local Match = require("../src/Match")(Rules)
local Cup = require("../src/Cup")
local Clock = require("../src/Clock")

local function bits(s)
	local i = 0
	return function()
		i += 1
		return assert(tonumber(s:sub(i, i)))
	end
end
local hist = table.create(5, 0)
for i = 0, 15 do
	local n = Rules.roll(function()
		local b = i % 2
		i = math.floor(i / 2)
		return b
	end)
	hist[n + 1] += 1
end
assert(table.concat(hist, ",") == "1,4,6,4,1")

local g = Rules.new(bits("1100101000001000"))
assert(g.turn == 2 and not g.roll and g.opening[3] == 1)
local function roll(s)
	assert(Rules.act(g, "roll", nil, bits(s)))
end
local function move(from)
	assert(Rules.act(g, "move", from))
end
roll("1111")
assert(not Rules.act(g, "roll") and not Rules.act(g, "move", 1))
move(0)
assert(g.turn == 2)
roll("0000")
assert(g.turn == 1 and g.last.pass)
roll("1111")
move(0)
assert(g.pieces[1][5] == 1 and g.pieces[2][5] == 1)
roll("1111")
assert(not Rules.act(g, "move", 0))
move(4)
assert(g.turn == 1)
roll("1000")
move(0)
assert(g.turn == 2)
roll("1100")
move(4)
roll("1000")
move(1)
roll("1100")
assert(not Rules.act(g, "move", 6)) -- protected 8
move(0)
assert(not g.last.capture) -- private 2
roll("0000")
g.pieces[1][10], g.pieces[1][1] = 1, 4
roll("1110")
assert(#Rules.legal(g) > 1)
move(6)
assert(g.last.capture and g.pieces[1][1] == 5 and g.pieces[1][9] == 1 and g.turn == 1)

local function lastPiece(p)
	g = Rules.new(bits("11110000"))
	g.pieces[1][1], g.pieces[1][16], g.pieces[1][p + 1] = 0, 6, 1
end
lastPiece(12)
roll("1111")
assert(g.last.pass and g.turn == 2)
lastPiece(12)
roll("1100")
move(12)
assert(g.turn == 1 and g.pieces[1][15] == 1)
roll("1100")
assert(g.last.pass)
lastPiece(12)
roll("1110")
move(12)
assert(g.winner == 1 and not Rules.act(g, "roll"))

local m = Match.new(7, 0, true, bits("01000000"))
assert(not Match.act(m, 2, 7, 1, "roll", nil, 1))
assert(not Match.act(m, 1, 8, 1, "roll", nil, 1))
assert(not Match.act(m, 1, 7, 1, "move", 0, 1))
assert(Match.act(m, 1, 7, 1, "roll", nil, 1, bits("1100")))
for _, invalid in { -1, 1, 1.5, math.huge, 0/0, "0", {}, false } do
	assert(not Match.act(m, 1, 7, 2, "move", invalid, 2))
end
assert(not Match.act(m, 1, 7, 1, "move", 0, 2))
assert(Match.timeout(m, 46) == 2 and Match.timeout(m, 480) == 0)
assert(not Match.act(m, 1, 7, 2, "move", 0, 46))

math.randomseed(278)
local function bit() return math.random(0, 1) end
local turns = 0
for i = 1, 1000 do
	local match = Match.new(i, 0, false, bit)
	local state = match.state
	while not state.winner do
		local action, source = Match.bot(state)
		if i % 2 == 0 and state.turn == 1 and state.roll then
			local moves = Rules.legal(state)
			source = moves[math.random(#moves)]
		end
		local rev = match.revision
		assert(rev < 5000 and Match.act(match, state.turn, i, rev, action, source, rev, bit))
		turns += 1
		for side = 1, 2 do
			local total = 0
			for k, count in state.pieces[side] do
				assert(count >= 0 and (k == 1 or k == 16 or count <= 1))
				assert(not Rules.shared(k - 1) or count + state.pieces[3 - side][k] <= 1)
				total += count
			end
			assert(total == 7)
		end
	end
	assert(state.pieces[state.winner][16] == 7)
end
print("Rules and bot: 1,000 finished games,", turns, "validated actions")

for n = 2, 32 do
	local group = Cup.groups(n, 16)
	for _, size in group do
		assert(size >= 2 and size <= 4)
		n -= size
	end
	assert(n == 0)
end
assert(#Cup.groups(1, 3) == 0 and #Cup.groups(9, 1) == 1)
for size = 2, 4 do
	local cup = Cup.new(table.create(size, "Guest"))
	local seen, count = {}, 0
	while not cup.done do
		local busy = {}
		for _, pair in Cup.advance(cup) do
			local a, b = pair[1], pair[2]
			assert(not busy[a] and not busy[b] and a ~= b)
			busy[a], busy[b] = true, true
			local key = math.min(a, b) * 10 + math.max(a, b)
			assert(not seen[key])
			seen[key], count = true, count + 1
			assert(Cup.score(cup, pair, 0) and not Cup.score(cup, pair, 0))
		end
	end
	assert(count == size * (size - 1) / 2)
	for _, row in Cup.ranking(cup) do assert(row.rank == 1 and row.points == size - 1) end
end
local cup = Cup.new({"A", "B", "C"})
local pair = Cup.advance(cup)[1]
assert(cup.rows[1].status == "Bye")
cup.rows[2].out = true
assert(Cup.score(cup, pair, 3))
while not cup.done do
	for _, p in Cup.advance(cup) do
		assert(not table.find(p, 2))
		Cup.score(cup, p, 1)
	end
end
assert(Cup.ranking(cup)[1].name == "A" and cup.rows[1].points == 6)
print("Cup: groups, complete round robins, byes, draws, withdrawals and walkovers passed")

local function utc(month, day, hour)
	return os.time({year=2026, month=month, day=day, hour=hour})
end
for _, t in {utc(12, 12, 8), utc(7, 4, 7), utc(3, 7, 8), utc(10, 31, 7)} do
	assert(Clock.at(t).open and not Clock.at(t-1).open)
	assert(Clock.at(t).world ~= Clock.at(t-1).world)
	assert(Clock.at(t).slot ~= Clock.at(t-1).slot and Clock.at(t-1).untilNext == 1)
end
for _, t in {utc(12, 14, 8), utc(7, 6, 7), utc(3, 9, 7), utc(11, 2, 8)} do
	assert(not Clock.at(t).open and Clock.at(t-1).open)
end
for _, t in {utc(3, 8, 10), utc(11, 1, 9)} do
	assert(Clock.at(t).open and Clock.at(t).world == Clock.at(t-1).world)
end
print("Pacific clock: winter, summer, weekend endpoints, both 2026 DST changes passed")
