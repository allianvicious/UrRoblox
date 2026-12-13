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
game.RunService = { IsStudio = function() return studio end }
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
local function tick(dt)
	clock += dt
	host(true)
	hud(true)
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
