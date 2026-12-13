-- Headless integration smoke test. Run the actual embedded scripts with a
-- deterministic clock and lightweight doubles for Studio signals/physics/UI.
local r = require("@lune/roblox")
local luau = require("@lune/luau")
local fs = require("@lune/fs")
local place = r.deserializePlace(fs.readFile("RoyalUr.rbxlx"))
local C,V = r.CFrame.new,r.Vector3.new
local clock = os.time({year=2026,month=12,day=12,hour=7,min=59,sec=30})
local size = r.Vector2.new(1366,720)
local function signal()
	local s = {}
	function s:Connect(fn) self.fn = fn end
	function s:emit(...) if self.fn then self.fn(...) end end
	return s
end
local function node(kind,name,ref)
	local t = {
		Name=name or kind, ClassName=kind, children={}, props={}, ref=ref,
		AbsoluteSize=size, Activated=signal(), Triggered=signal(), Enabled=true,
	}
	function t:GetPropertyChangedSignal(key)
		self.props[key] = self.props[key] or signal()
		return self.props[key]
	end
	function t:GetAttribute(key)
		if self[key] ~= nil then return self[key] end
		if self.ref then return self.ref:GetAttribute(key) end
		return nil
	end
	function t:SetAttribute(key,v) self[key] = v end
	function t:GetChildren() return self.children end
	function t:GetDescendants()
		local all = {}
		for _,c in self.children do
			table.insert(all,c)
			for _,d in c:GetDescendants() do table.insert(all,d) end
		end
		return all
	end
	function t:ClearAllChildren() self.children={} end
	function t:FindFirstChild(k) return self[k] end
	function t:FindFirstChildOfClass(k) return self[k] end
	function t:WaitForChild(k) return assert(self[k]) end
	function t:Destroy()
		if self.Parent then
			local i = table.find(self.Parent.children,self)
			if i then table.remove(self.Parent.children,i) end
			self.Parent[self.Name] = nil
		end
	end
	function t:GetPivot() return C() end
	function t:PivotTo(cf)
		for _,c in self:GetDescendants() do if c.CFrame then c.CFrame=cf*c.CFrame end end
	end
	function t:Sit(h)
		self.Occupant,h.Sit = h,true
		self.props.Occupant:emit()
	end
	setmetatable(t,{__newindex=function(self,k,v)
		if k=="Parent" and v then
			table.insert(v.children,self)
			v[self.Name] = self
		end
		rawset(self,k,v)
	end})
	if ref and ref:IsA("BasePart") then t.CFrame,t.Position=ref.CFrame,ref.CFrame.Position end
	if ref then
		for _,c in ref:GetChildren() do node(c.ClassName,c.Name,c).Parent=t end
	end
	function t:Clone() return node(kind,name,ref) end
	return t
end
local game = node("DataModel","game",place)
function game:GetService(k) return assert(self[k]) end
local ws,shared = game.Workspace,game.ReplicatedStorage
function ws:GetServerTimeNow() return clock end
local players = node("Players")
game.Players,game.GuiService,game.ProximityPromptService = players,{},{}
local studio = false
game.RunService = { IsStudio = function() return studio end, RenderStepped=signal() }
ws.PreviewCup,ws.PreviewWorld = true,1 -- ignored outside Studio
players.PlayerAdded,players.PlayerRemoving = signal(),signal()
local people = {}
for i=1,5 do
	local p = node("Player","Guest"..i)
	p.Parent,p.CharacterRemoving = players,signal()
	p.Character,p.PlayerGui = node("Model"),node("PlayerGui")
	p.Character.Humanoid = { Health=100,Parent=p.Character }
	p.Character.HumanoidRootPart = {Position=V(0,4,30)}
	people[i] = p
end
function players:GetPlayers() return people end
function players:GetPlayerFromCharacter(char)
	for _,p in people do if char==p.Character then return p end end
end
local me = people[1]
players.LocalPlayer = me
local msg = shared.UrEvent
msg.OnClientEvent,msg.OnServerEvent = signal(),signal()
local function deep(t)
	if type(t)~="table" then return t end
	local copy={}
	for k,v in t do copy[k]=deep(v) end
	return copy
end
function msg:FireClient(p,payload)
	p.data = deep(payload)
	if p==me then self.OnClientEvent:emit(p.data) end
end
function msg:FireServer(...) self.OnServerEvent:emit(me,...) end
local modules = {}
local function start(script)
	local env = {
		script=script, game=game, workspace=ws, task={wait=coroutine.yield},
		Random={new=function() return {NextInteger=function(_,a,b) return math.random(a,b) end} end},
		Instance={new=node}, os={time=function() return math.floor(clock) end,clock=function() return clock end},
		require=function(obj)
			if not modules[obj] then modules[obj]=luau.load(obj.ref.Source)() end
			return modules[obj]
		end,
	}
	for _,k in {"Enum","UDim","UDim2","Vector2","Vector3","Color3","CFrame"} do env[k]=r[k] end
	local run = coroutine.wrap(luau.load(script.ref.Source,{environment=env,debugName=script.Name}))
	run()
	return run
end
math.randomseed(718)
local host = start(game.ServerScriptService.Host)
local hud = start(game.StarterPlayer.StarterPlayerScripts.Interface)
local function frame(dt)
	clock += dt
	game.RunService.RenderStepped:emit(dt)
end
local function tick(dt)
	clock += dt
	host(true)
	hud(true)
	frame(0)
end
local function press(label)
	local screen = me.PlayerGui.RoyalUr
	for _,o in screen:GetDescendants() do
		if o.Text==label then
			local target = if o.ClassName=="TextButton" then o else o.Parent
			if target.ClassName=="TextButton" then
				clock += .12
				target.Activated:emit()
				return
			end
		end
	end
	error("Control unavailable: "..label)
end
local function sit(p,seat)
	p.Character.HumanoidRootPart.Position=seat.Position
	seat.Join.Triggered:emit(p)
end
local function stand(seat)
	seat.Occupant=nil
	seat.props.Occupant:emit()
end
local tables = ws.Ishtar.Tables
press("?")
press("×")
assert(not ws.UrOpen)
local world = ws.UrWorld
tables.Table1.Side1.Join.Triggered:emit(me)
assert(not me.data.session) -- too far
sit(me,tables.Table1.Side1)
assert(me.data.match and not game.ProximityPromptService.Enabled)
local function resize(w,h)
	local root=me.PlayerGui.RoyalUr.children[1]
	root.AbsoluteSize=r.Vector2.new(w,h)
	root.props.AbsoluteSize:emit()
end
local function find(name,str)
	for _,o in me.PlayerGui.RoyalUr:GetDescendants() do
		if (not name or o.Name==name) and (not str or (o.Text and o.Text:find(str,1,true))) then return o end
	end
end

-- Replay actual rule transitions in isolation on the embedded client. Do not
-- send any actions to the live bot game below while testing the view.
do
	local rules = modules[shared.Rules]
	local function scene(side,turn,from,occupied,sum)
		local pieces = {table.create(16,0),table.create(16,0)}
		for i=1,2 do pieces[i][1]=7 end
		if from~=0 then pieces[turn][1],pieces[turn][from+1]=6,1 end
		if occupied then pieces[3-turn][1],pieces[3-turn][occupied+1]=6,1 end
		local g = {turn=turn,pieces=pieces,roll=sum,dice={},last={side=turn,sum=sum}}
		local payload = {
			side=side,session=100,label="Duel 1",names={"West","East"},
			match={id=100,revision=1,deadline=clock+45,state=g},
		}
		local function show(rev)
			payload.match.revision=rev
			msg.OnClientEvent:emit(deep(payload))
		end
		msg.OnClientEvent:emit({})
		show(1)
		return g,show
	end
	local function centre(label,own)
		local matches = {}
		for _,o in me.PlayerGui.RoyalUr:GetDescendants() do
			if o.Text==label and (not tonumber(label) or o.Position.X.Offset==0) then
				table.insert(matches,o.Parent)
			end
		end
		local tile = matches[if own then #matches else 1]
		assert(tile and tile.Size.X.Offset>=40)
		return tile.Position.X.Offset+tile.Size.X.Offset/2,tile.Position.Y.Offset+tile.Size.Y.Offset/2
	end
	local function at(piece,x,y)
		assert(math.abs(piece.Position.X.Offset-x)<=2 and math.abs(piece.Position.Y.Offset-y)<=2)
	end
	local function moving(side)
		for _,piece in find("Journey"):GetChildren() do
			if piece.Name=="Piece"..side then return piece end
		end
		error("Missing moving piece")
	end
	local function clickable(str)
		for _,o in me.PlayerGui.RoyalUr:GetDescendants() do
			if o.Text==str and o.Parent.ClassName=="TextButton"
				and (not tonumber(str) or o.Position.X.Offset==0) then return true end
		end
		return false
	end
	for _,mine in {true,false} do
		resize(1366,720)
		local mover = if mine then 2 else 1
		local g,show = scene(2,mover,3,6,3)
		if mine then
			press("3")
			assert(clickable("TAKE") and find(nil,"Tap TAKE on 6") and not clickable("GO"))
		else
			assert(not clickable("3") and not clickable("IN"))
		end
		assert(rules.act(g,"move",3))
		show(2)
		assert(find(nil,if mine then "Captured their piece" else "Captured your piece"))
		at(moving(mover),centre("3",mine))
		at(moving(3-mover),centre("6"))
		frame(.16)
		at(moving(mover),centre("4",mine))
		resize(375,720)
		show(2) -- duplicate broadcast at a corner, now portrait
		at(moving(mover),centre("4",mine))
		frame(.16)
		at(moving(mover),centre("5"))
		-- A roll must be actionable during travel, without restarting it.
		local n = 0
		assert(rules.act(g,"roll",nil,function() n+=1 return if n==1 then 1 else 0 end))
		show(3)
		assert(clickable("IN")==not mine and find(nil,"Captured"))
		show(2) -- stale revision
		frame(.17)
		assert(not moving(mover).Visible and moving(3-mover).Visible)
		if not mine then
			press("IN")
			assert(clickable("GO") and find("Journey").Active==false)
			frame(.09)
		else
			frame(.21)
		end
		local back = moving(3-mover)
		local x0 = centre("6")
		local x1 = centre("IN",not mine)
		assert((back.Position.X.Offset-x0)*(back.Position.X.Offset-x1)<0)
		frame(.22)
		at(moving(3-mover),centre("IN",not mine))
		frame(.25)
		assert(not find("Journey"))
		show(3)
		assert(not find("Journey"))
	end
	resize(667,295)
	scene(1,1,6,8,2)
	assert(not clickable("6") and clickable("IN") and find(nil,"Tap IN to enter on 2"))
	press("IN")
	assert(clickable("GO") and not clickable("TAKE"))
	press("IN")
	assert(not clickable("GO"))
	local blocked,broadcast = scene(1,1,6,8,2)
	blocked.pieces[1][1],blocked.pieces[1][16],blocked.roll=0,6,nil
	local bits = 0
	assert(rules.act(blocked,"roll",nil,function() bits+=1 return if bits<=2 then 1 else 0 end))
	broadcast(2)
	assert(find(nil,"blocked") and not find("Journey") and not clickable("6"))
	scene(1,1,14,nil,2)
	assert(not clickable("14") and not clickable("OUT"))
	local g,show = scene(1,1,12,nil,3)
	g.pieces[1][1],g.pieces[1][16]=0,6
	show(1)
	assert(not clickable("IN") and not clickable("OUT") and find(nil,"Tap 12 to reach OUT"))
	press("12")
	assert(clickable("OUT") and find(nil,"Tap OUT") and find(nil,"Move  +3"))
	assert(rules.act(g,"move",12))
	show(2)
	msg.OnClientEvent:emit({notice="Win"})
	assert(find(nil,"7 / 7  OUT") and not find("TextButton","ROLL"))
	frame(.16)
	at(moving(1),centre("13",true))
	frame(.319)
	at(moving(1),centre("OUT",true))
	frame(.4)
	assert(not find("Journey") and find(nil,"Win"))
	g,show = scene(1,2,0,nil,4)
	assert(rules.act(g,"move",0))
	show(2)
	at(moving(2),centre("IN",false))
	assert(rules.act(g,"roll",nil,function() return 1 end))
	show(3)
	assert(rules.act(g,"move",4))
	show(4)
	at(moving(2),centre("4",false))
	msg.OnClientEvent:emit({})
	frame(1)
	assert(not find("Journey") and game.ProximityPromptService.Enabled)
	msg.OnClientEvent:emit(me.data)
	resize(1366,720)
	print("UI: both capture directions, route corners, rotation, legal hints, rapid updates, final exit and leave passed")
end
local function playBot()
	for n=1,1000 do
		local m = me.data.match
		if not m then return n end
		local g = m.state
		if g.turn==1 then
			if not g.roll then
				press("ROLL")
			else
				local root = me.PlayerGui.RoyalUr
				local tapped = false
				for _,o in root:GetDescendants() do
					if o.ClassName=="TextButton" and o.Text=="" then
						o.Activated:emit()
						tapped=true
						break
					end
				end
				assert(tapped)
				local label="Move  +"..g.roll
				for _,o in root:GetDescendants() do
					if o.Text=="TAKE" or o.Text=="GO" or (o.Text=="OUT" and o.Parent.ClassName=="TextButton") then
						label=o.Text
						break
					end
				end
				press(label)
			end
			assert(not me.data.match or me.data.match.revision==m.revision+1)
		else
			tick(2)
		end
		if n==3 then resize(375,720) end
		if n==80 then resize(667,295) end
	end
	error("Bot match did not finish")
end
print("UI: played",playBot(),"bot steps with desktop and phone layouts")
assert(me.data.notice and game.ProximityPromptService.Enabled)
assert(find("Journey") and find(nil,"7 / 7  OUT"))
frame(1)
assert(not find("Journey"))
stand(tables.Table1.Side1)
assert(ws.UrOpen and ws.UrWorld~=world)
sit(me,tables.Table3.Side2)
assert(me.data.session and not me.data.match)
sit(people[2],tables.Table3.Side1)
assert(me.data.match and me.data.side==2)
press("Leave")
press("Leave")
assert(not me.data.session and people[2].data.notice:match("Win"))
stand(tables.Table3.Side1)
stand(tables.Table3.Side2)
for i,p in people do
	p.Character.Humanoid.Sit=false
	p.Character.HumanoidRootPart.Position=V(if i%2==0 then 6 else -6,3,-29)
end
tick(1)
assert(ws.UrCount==5 and me.data.queued)
people[5].Character.HumanoidRootPart.Position=V(0,3,32)
tick(1)
assert(ws.UrCount==4 and not people[5].data.queued)
tick(ws.UrNext-clock)
assert(ws.Cup1 and me.data.cup and not me.data.match)
tick(7)
assert(me.data.match and people[2].data.match.id~=me.data.match.id)
press("Leave")
press("Leave")
assert(not me.data.session and not me.Character.HumanoidRootPart.Anchored)
for _,p in people do p.Character.HumanoidRootPart.Position=V(0,3,32) end
for _=1,3 do
	tick(46)
	tick(9)
end
assert(people[2].data.cup.done)
tick(16)
assert(not ws.Cup1 and not people[2].data.session)
studio=true
local seen = {}
for i=1,7 do
	ws.PreviewWorld=i
	tick(1)
	assert(not seen[ws.UrWorld])
	seen[ws.UrWorld]=true
	assert(ws.UrNext-clock<=20)
end
print("Host: sunrise, prompts, duel forfeits, platform entry/exit, simultaneous boards, Cup withdrawal, timeouts and returns passed")
