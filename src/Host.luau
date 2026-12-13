-- One authority per server. Clients propose actions; no client timestamps,
-- dice, pairings, destinations, scores or table ownership are accepted.
local Players = game:GetService("Players")
local Storage = game:GetService("ServerStorage")
local Shared = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Rules = require(Shared.Rules)
local Match = require(script.Parent.Match)(Rules)
local Cup = require(script.Parent.Cup)
local Clock = require(script.Parent.Clock)
local Worlds = require(script.Parent.Worlds)
local remote = Shared.UrEvent
local plaza = workspace.Ishtar
local rng = Random.new()
local function bit() return rng:NextInteger(0,1) end
local function now() return workspace:GetServerTimeNow() end
local function color(hex) return Color3.fromHex(string.format("%06x", hex)) end
local sessions, matches, courts, waiting, lastCall = {}, {}, {}, {}, {}
local queue = {}
local serial, currentWorld, slot = 0, nil, nil
local function uid()
	serial += 1
	return serial
end

local function paint(model, world)
	for _, obj in model:GetDescendants() do
		local dye = obj:GetAttribute("Dye")
		if dye then obj.Color = color(world[dye]) end
	end
end

local function sunrise(index)
	currentWorld = index
	local w = Worlds[index]
	Lighting.ClockTime, Lighting.FogColor = w[7], color(w[4])
	Lighting.ColorShift_Top = color(w[6]):Lerp(Color3.new(0,0,0), .75)
	workspace:SetAttribute("UrWorld",w[1])
	workspace.Skyline:Destroy()
	local sky = Storage.Horizons["Sky"..index]:Clone()
	sky.Name, sky.Parent = "Skyline", workspace
	paint(plaza,w)
	for _, event in courts do paint(event.model,w) end
end

local function avatar(p)
	local character = p.Character
	local h = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if h and h.Health > 0 and root then return h, root end
	return nil, nil
end

local function queueRemove(p)
	local i = table.find(queue,p)
	if i then table.remove(queue,i) end
end

local function send(p, notice)
	if p.Parent ~= Players then return end
	local s = sessions[p]
	local data = { notice = notice, queued = table.find(queue,p) ~= nil }
	if s then
		data.session = s.id
		data.label = s.label
		data.side = s.side
		if s.game then
			data.match = s.game.match
			data.names = s.game.names
		end
		if s.event then
			local c = s.event.cup
			data.cup = {
				rows = Cup.ranking(c), index = s.index, round = c.round, count = #c.rounds,
				ends = s.event.nextRound, done = c.done, status = c.rows[s.index].status,
			}
		end
	end
	remote:FireClient(p,data)
end

local function broadcast(event)
	for i,p in event.people do
		if not event.cup.rows[i].out then send(p) end
	end
end

local function tableInfo(t)
	local filled = (if t.players[1] then 1 else 0) + (if t.players[2] then 1 else 0)
	local text = if t.bot then "BOT  •  Training" else "DUEL  •  "..filled.."/2"
	if t.game then text = "In play" end
	t.model.Top.Marker.Caption.Text = text
	for side=1,2 do
		local seat = t.model["Side"..side]
		local prompt = seat:FindFirstChild("Join")
		if prompt then prompt.Enabled = t.players[side] == nil and not seat.Occupant end
	end
end

local function restore(p, warp)
	local h,root = avatar(p)
	if root then
		h.Sit = false
		if warp then
			root.CFrame = workspace.Arrival.CFrame * CFrame.new(rng:NextInteger(-3,3),4,0)
			root.Anchored = false
		end
	end
end

local function counter(g, side, pos, add)
	if pos == 0 or pos == 15 then return end
	local name = (if Rules.shared(pos) then 0 else side).."_"..pos
	local tile = g.model.Tiles[name]
	local old = tile:FindFirstChild("Counter")
	if old then old:Destroy() end
	if not add then return end
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanTouch = "Counter", true, false, false
	p.Material, p.Shape = Enum.Material.SmoothPlastic, Enum.PartType.Cylinder
	p.Size = Vector3.new(.21,.75,.75)
	p.Color = color(if side == 1 then 0xffefc4 else 0xe25d3e)
	p.CFrame = tile.CFrame * CFrame.new(0,.23,0) * CFrame.Angles(0,0,math.pi/2)
	p.Parent = tile
end

local function startGame(model, players, t, event, pair)
	local g = {
		model = model, players = players, tab = t, event = event, pair = pair,
		match = Match.new(uid(),now(),event ~= nil,bit),
		names = { players[1].Name, if players[2] then players[2].Name else "Oracle • Bot" },
		botAt = now()+1.7,
	}
	matches[g] = true
	if t then t.game = g end
	for side,p in players do
		local s = sessions[p]
		s.game, s.side = g, side
		if event then
			local h,root = avatar(p)
			if root then
				root.CFrame = model["Side"..side].CFrame * CFrame.new(0,2,0)
				h.Sit = true
			end
		end
		send(p)
	end
end

local function finish(g,winner,reason)
	if not matches[g] then return end
	matches[g] = nil
	for _, tile in g.model.Tiles:GetChildren() do
		local p = tile:FindFirstChild("Counter")
		if p then p:Destroy() end
	end
	if g.tab then
		g.tab.game = nil
		table.clear(g.tab.players)
	end
	if g.event then
		Cup.score(g.event.cup,g.pair,g.pair[winner] or 0)
	end
	for side,p in g.players do
		local s = sessions[p]
		local result = if winner == 0 then "Draw" elseif winner == side then "Win" else "Loss"
		if g.event then
			s.game = nil
			local row = g.event.cup.rows[s.index]
			row.status = if row.out then "Out" else result.." • "..reason
		else
			sessions[p] = nil
			restore(p,false)
			send(p,result.."  •  "..reason)
		end
	end
	if g.tab then
		tableInfo(g.tab)
	else
		if g.event.cup.pending == 0 then g.event.nextRound = now()+8 end
		broadcast(g.event)
	end
end

local function leave(p)
	queueRemove(p)
	waiting[p] = nil
	local s = sessions[p]
	if not s then return end
	if s.event and not s.event.cup.done then
		local row = s.event.cup.rows[s.index]
		row.out, row.status = true, "Out"
	elseif s.event then
		s.event.returned[p] = true
	end
	if s.game then
		finish(s.game,3-s.side,"forfeit")
	elseif s.tab then
		s.tab.players[s.side] = nil
		tableInfo(s.tab)
	end
	if sessions[p] then
		sessions[p] = nil
		restore(p,s.event ~= nil)
		send(p)
	end
	if s.event then broadcast(s.event) end
end

local function act(g,side,id,rev,action,source)
	if not Match.act(g.match,side,id,rev,action,source,now(),bit) then return end
	local state = g.match.state
	if action == "move" then
		counter(g,side,source,false)
		counter(g,side,state.last.to,true)
	end
	if not state.winner then
		g.botAt = now() + (if action == "roll" then 1.15 else .9)
	end
	-- Show the exact winning exit too. Settle immediately; clients never
	-- acknowledge animations and cannot hold up the table or the Cup.
	for _, p in g.players do send(p) end
	if state.winner then finish(g,state.winner,"seven home") end
end

-- A prompt requests seating, but only a replicated server Seat.Occupant
-- transition actually reserves the table. Jumping releases the seat.
local function bindSeat(t,side)
	local seat = t.model["Side"..side]
	local prompt = seat.Join
	prompt.Triggered:Connect(function(p)
		local h,root = avatar(p)
		if not root or h.Sit or sessions[p] or seat.Occupant or not prompt.Enabled then return end
		if (root.Position-seat.Position).Magnitude > 10 then return end
		seat:Sit(h)
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local h = seat.Occupant
		local p = h and Players:GetPlayerFromCharacter(h.Parent)
		local old = t.players[side]
		if old and old ~= p then leave(old) end
		if p and not sessions[p] and h.Health > 0 then
			queueRemove(p)
			t.players[side] = p
			sessions[p] = {
				id = uid(), tab = t, side = side,
				label = if t.bot then "Training" else "Duel "..t.model.Name:sub(6),
			}
			if t.bot or (t.players[1] and t.players[2]) then
				for _,player in t.players do waiting[player] = nil end
				startGame(t.model,table.clone(t.players),t)
			else
				waiting[p] = now()+120
				send(p)
			end
		elseif h and old ~= p then
			h.Sit = false
		end
		tableInfo(t)
	end)
end

for _, model in plaza.Tables:GetChildren() do
	local t = {model = model, players = {}, bot = model:GetAttribute("Kind") == "Practice"}
	bindSeat(t,1)
	if not t.bot then bindSeat(t,2) end
	tableInfo(t)
end

local function nextRound(event)
	local cup = event.cup
	if cup.done then
		for i,p in event.people do
			if not cup.rows[i].out and not event.returned[p] then
				sessions[p] = nil
				restore(p,true)
				send(p,"Cup complete  •  Rank "..cup.rows[i].rank)
			end
		end
		courts[event.id] = nil
		event.model:Destroy()
		return
	end
	event.nextRound = nil
	local pairs = Cup.advance(cup)
	for i,p in event.people do
		if cup.rows[i].out then continue end
		local h,root = avatar(p)
		if root then
			h.Sit = false
			root.CFrame = event.offset*CFrame.new(i*4-10,4,10)
		end
	end
	for index,pair in pairs do
		local players = {event.people[pair[1]],event.people[pair[2]]}
		startGame(event.model["Table"..index],players,nil,event,pair)
	end
	if cup.pending == 0 then event.nextRound = now() + (if cup.done then 15 else 8) end
	broadcast(event)
end

local function dispatch()
	local free = {}
	for i=1,8 do
		if not courts[i] then table.insert(free,i) end
	end
	for k, size in Cup.groups(#queue,#free) do
		local people,names = {},{}
		for i=1,size do
			people[i] = table.remove(queue,1)
			names[i] = people[i].Name
		end
		local id = free[k]
		local model = Storage.Court:Clone()
		model.Name = "Cup"..id
		local offset = CFrame.new(500+id*300,0,0)
		model:PivotTo(offset * model:GetPivot())
		paint(model,Worlds[currentWorld])
		model.Parent = workspace
		local event = {
			id=id, model=model, people=people, cup=Cup.new(names), nextRound=now()+6,
			offset=offset, returned={},
		}
		courts[id] = event
		for i,p in people do
			sessions[p] = {id=uid(),event=event,index=i,label="Cup "..id}
			local _,root = avatar(p)
			root.Anchored = true
			root.CFrame = offset*CFrame.new(i*4-10,4,10)
			event.cup.rows[i].status = "Ready"
			send(p)
		end
	end
end

local function onPad(p)
	local h,root = avatar(p)
	if not root or h.Sit or sessions[p] then return false end
	for _, pad in plaza.Platforms:GetChildren() do
		local d = pad.CFrame:PointToObjectSpace(root.Position)
		if math.abs(d.X) <= 5 and math.abs(d.Z) <= 5 and d.Y > 0 and d.Y < 6 then return true end
	end
	return false
end

local function schedule()
	local unix = os.time()
	local clock = Clock.at(unix)
	if game:GetService("RunService"):IsStudio() then
		local preview = workspace:GetAttribute("PreviewWorld")
		if type(preview) == "number" and Worlds[preview] then clock.world = preview end
		if workspace:GetAttribute("PreviewCup") then
			clock.open,clock.slot,clock.untilNext = true,math.floor(unix/20),20-unix%20
		end
	end
	if currentWorld ~= clock.world then sunrise(clock.world) end
	for _,p in Players:GetPlayers() do
		local here = clock.open and onPad(p)
		if here and not table.find(queue,p) then
			table.insert(queue,p)
			send(p)
		elseif not here and table.find(queue,p) then
			queueRemove(p)
			send(p)
		end
	end
	if slot and slot ~= clock.slot and clock.open then dispatch() end
	slot = clock.slot
	workspace:SetAttribute("UrOpen",clock.open)
	workspace:SetAttribute("UrNext",unix+clock.untilNext)
	workspace:SetAttribute("UrCount",#queue)
	for _,pad in plaza.Platforms:GetChildren() do
		pad.Marker.Caption.Text = if not clock.open then "CUP  •  Sat / Sun PT"
			else string.format("CUP  •  %d  •  %d:%02d",#queue,math.floor(clock.untilNext/60),clock.untilNext%60)
	end
end

local function watch(p)
	p.CharacterRemoving:Connect(function() leave(p) end)
end
Players.PlayerAdded:Connect(watch)
for _,p in Players:GetPlayers() do watch(p) end
Players.PlayerRemoving:Connect(function(p)
	leave(p)
	lastCall[p] = nil
end)
remote.OnServerEvent:Connect(function(p, action, id, rev, source)
	local stamp = now()
	if lastCall[p] and stamp - lastCall[p] < .08 then return end
	lastCall[p] = stamp
	if action == "sync" then
		send(p)
		return
	end
	local s = sessions[p]
	if not s then return end
	if action == "leave" and id == s.id then
		leave(p)
	elseif s.game and (action == "roll" or action == "move") then
		act(s.game,s.side,id,rev,action,source)
	end
end)

schedule()
local nextTick = 0
while task.wait(.15) do
	local stamp = now()
	if stamp >= nextTick then
		nextTick = stamp + .5
		schedule()
		for p,expiry in waiting do if stamp >= expiry then leave(p) end end
	end
	for g in matches do
		local timeout = Match.timeout(g.match,stamp)
		if timeout then
			finish(g,timeout,if timeout == 0 then "round limit" else "clock")
		elseif not g.players[2] and g.match.state.turn == 2 and stamp >= g.botAt then
			local action,source = Match.bot(g.match.state)
			act(g,2,g.match.id,g.match.revision,action,source)
		end
	end
	for _,event in courts do
		if event.nextRound and stamp >= event.nextRound then nextRound(event) end
	end
end
