-- Clock and turn checks live here so bot, human and tournament play use one gate.
return function(Rules)
	local Match = {}
	Match.actionTime = 45
	Match.roundTime = 480

	function Match.new(id, now, cup, bit)
		return {
			id = id, revision = 1, state = Rules.new(bit),
			deadline = now + Match.actionTime,
			stop = if cup then now + Match.roundTime else nil,
		}
	end

	function Match.timeout(match, now)
		if match.stop and now >= match.stop then return 0 end -- draw
		if now >= match.deadline then return 3 - match.state.turn end
		return nil
	end

	function Match.act(match, side, id, rev, action, source, now, bit)
		if match.id ~= id or match.revision ~= rev or match.state.turn ~= side
			or Match.timeout(match, now) or not Rules.act(match.state, action, source, bit) then
			return false
		end
		match.revision += 1
		match.deadline = now + Match.actionTime
		return true
	end

	-- One-ply training partner. Prefer extra turns, captures and safe exits;
	-- approximate the risk of leaving a piece within a likely throw.
	function Match.bot(g)
		if not g.roll then return "roll" end
		local other = g.pieces[3 - g.turn]
		local best, worth = nil, -math.huge
		for _, from in Rules.legal(g) do
			local to = from + g.roll
			local value = to * 0.1
			if Rules.rosette(to) then value += 12 end
			if to == 15 then value += 10 end
			if Rules.shared(to) and to ~= 8 then
				if other[to + 1] == 1 then value += 4 + to end
				for distance, odds in {4, 6, 4, 1} do
					if other[to - distance + 1] == 1 then value -= odds * 0.4 end
				end
			end
			if value > worth then best, worth = from, value end
		end
		return "move", best
	end

	return Match
end
