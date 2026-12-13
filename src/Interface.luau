-- All input uses Activated (mouse, touch, gamepad). The board rotates its
-- layout in portrait, without rotating text or shrinking touch targets.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local Prompts = game:GetService("ProximityPromptService")
local player = Players.LocalPlayer
local remote = Shared:WaitForChild("UrEvent")
local Rules = require(Shared:WaitForChild("Rules"))
local rgb, px, scale = Color3.fromHex, UDim2.fromOffset, UDim2.fromScale
local ink, panel, navy = rgb("101827"),rgb("18283c"),rgb("233b51")
local gold, ivory, coral = rgb("f8be57"),rgb("ffebbf"),rgb("f77555")
local jade, pale, muted = rgb("52ebc1"),rgb("fff7e6"),rgb("b8cbdb")
local colors = {ivory,coral}
local state, selected, help, confirm, noticeUntil = {},nil,false,false,0
local timer, banner, bottom
local render
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "RoyalUr",false,8
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.Parent = player:WaitForChild("PlayerGui")

local function round(o,radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0,radius)
	corner.Parent = o
end

local function border(o,c,thick)
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.ApplyStrokeMode = c,thick,Enum.ApplyStrokeMode.Border
	stroke.Parent = o
end

local function box(parent,x,y,w,h,bg,button)
	local o = Instance.new(if button then "TextButton" else "Frame")
	o.Position,o.Size = px(x,y),px(w,h)
	o.BackgroundColor3, o.BorderSizePixel = bg or ink,0
	if not bg then o.BackgroundTransparency = 1 end
	if button then
		o.Activated:Connect(button)
		o.Text = ""
	end
	o.Parent = parent
	return o
end

local function text(parent,x,y,w,h,str,c,size,bg,click)
	local o = if click then box(parent,x,y,w,h,bg,click) else Instance.new("TextLabel")
	o.Position,o.Size = px(x,y),px(w,h)
	o.Text, o.TextColor3, o.Font = str,c,Enum.Font.GothamBold
	o.TextScaled, o.TextWrapped, o.BorderSizePixel = true,true,0
	o.BackgroundColor3, o.BackgroundTransparency = bg or ink, if bg then 0 else 1
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize, cap.MinTextSize, cap.Parent = size,7,o
	if bg then round(o,8) end
	o.Parent = parent
	return o
end

local root = box(gui,0,0,1,1)
root.Size = scale(1,1)
local function center(w,h,bg)
	local o = box(root,0,0,w,h,bg)
	o.AnchorPoint,o.Position = Vector2.new(.5,.5),scale(.5,.5)
	round(o,14)
	border(o,navy,2)
	return o
end

local function shade()
	local o = box(root,0,0,1,1,ink)
	o.Size, o.BackgroundTransparency, o.Active = scale(1,1),.25,true
end

local function countdown(t)
	local s = math.max(0,math.ceil(t-workspace:GetServerTimeNow()))
	return string.format("%d:%02d",math.floor(s/60),s%60)
end

local function update()
	if timer then
		local m,cup = state.match,state.cup
		if m then
			timer.Text = countdown(math.min(m.deadline,m.stop or math.huge))
		elseif cup and cup.ends then
			timer.Text = (if cup.done then "Return in " else "Next in ")..countdown(cup.ends)
		end
	end
	if banner then
		banner.Text = "UR   /   "..(workspace:GetAttribute("UrWorld") or "Ishtar")
		local open = workspace:GetAttribute("UrOpen")
		local count = workspace:GetAttribute("UrCount") or 0
		local nextTime = countdown(workspace:GetAttribute("UrNext") or 0)
		local cupText = if open then "Cup  •  "..count.." queued  •  "..nextTime else "Cup  •  Sat + Sun PT"
		bottom.Text = if state.notice and os.clock()<noticeUntil then state.notice
			elseif state.queued then "Queued  /  "..count.." players  •  "..nextTime.."  /  Step off to leave"
			else "Sit at a table   /   "..cupText
	end
end

local function leave()
	if (state.match or (state.cup and not state.cup.done)) and not confirm then
		confirm = true
		render()
	else
		remote:FireServer("leave",state.session)
	end
end

local function action(kind,source)
	local m = state.match
	if m then remote:FireServer(kind,m.id,m.revision,source) end
end

local function lobby(w,h)
	local width = math.min(w-12,344)
	local x = (w-width)/2
	banner = text(root,x,5,width-48,38,"",gold,17,ink)
	text(root,x+width-42,5,42,38,"?",ink,21,gold,function()
		help = true
		render()
	end)
	bottom = text(root,x,h-47,width,38,"",if state.queued then jade else pale,14,ink)
end

local function guide(w,h)
	shade()
	local width,height = math.min(w-16,475),math.min(h-12,435)
	local frame = center(width,height,ink)
	text(frame,8,6,width-62,36,"ROYAL UR   /   FIELD GUIDE",gold,19)
	text(frame,width-46,6,38,36,"×",pale,24,navy,function()
		help = false
		render()
	end)
	local lines = {
		"Walk to a seat. Tap the prompt at Training to meet the Oracle, or Duel to play a friend.",
		"Both sides roll for first turn. High starts, ties repeat. Roll four dice, then tap a glowing piece and its target.",
		"Start at IN. Follow the numbers 1–14. Jump freely; never stack. Land on a star to roll again.",
		"On 5–12, land on a rival to send it back. Star 8 is safe. Zero or no move passes automatically.",
		"Reach OUT (15) exactly with all seven to win. You have 45 seconds per action. Leaving forfeits.",
		"Cup: stand on a gate platform Sat–Sun Pacific. Groups depart every 3 min with at least 2 players.",
	}
	local dy = (height-48)/#lines
	for i,line in lines do
		text(frame,15,41+(i-1)*dy,width-30,dy-3,line,if i%2==1 then pale else muted,15)
	end
end

local function standings(w,h)
	local c = state.cup
	local width, height = math.min(w-14,490),math.min(h-10,365)
	local f = center(width,height,ink)
	local title = if c.done then "Final standings" elseif c.round==0 then "Cup draw" else "Round "..c.round.." / "..c.count
	text(f,8,6,width-104,33,title,gold,21)
	text(f,width-90,6,82,33,if c.done then "Return" else "Leave",pale,14,navy,leave)
	text(f,8,43,width*.57,26,c.status or "",jade,16)
	timer = text(f,width*.6,43,width*.38,26,if c.ends then "" else "Other game in play",muted,14)
	local dy = (height-107)/4
	for i,row in c.rows do
		local y = 72+(i-1)*dy
		local line = box(f,9,y,width-18,dy-4,if c.index==row.index then navy else panel)
		round(line,7)
		local span = width-18
		local name = if row.out then "Out" else "#"..row.rank
		text(line,4,1,span*.52,dy-6,name.."   "..row.name,if row.out then muted else pale,15)
		text(line,span*.54,1,span*.24,dy-6,row.wins.." / "..row.draws.." / "..row.losses,muted,14)
		text(line,span*.79,1,span*.2,dy-6,row.points.." pt",gold,15)
	end
	text(f,9,height-35,width-18,31,"W / D / L   •   3 / 1 / 0 pts   •   8 min limit",muted,13)
end

local function info(g)
	local last = g.last
	if not last then
		local a,b,ties = table.unpack(g.opening)
		return "Opening  "..a.." : "..b..(if ties>0 then "  •  "..ties.." tied" else "")
	end
	if last.pass then return if last.sum==0 then "Zero  •  pass" else "Blocked  •  pass" end
	if last.capture then return "Capture!" end
	if last.to == 15 then return "Home!" end
	if last.to and Rules.rosette(last.to) then return "Star  •  roll again" end
	return if g.roll then "Roll  "..g.roll else last.from.."  →  "..last.to
end

local function tile(frame,x,y,d,side,pos,legal)
	local me,g = state.side,state.match.state
	local home = pos==0 or pos==15
	local count = g.pieces[side][pos+1]
	local owner = if count>0 then side elseif Rules.shared(pos) and g.pieces[3-side][pos+1]>0 then 3-side else nil
	local active = side==me or Rules.shared(pos)
	local source = active and table.find(legal,pos)
	local dest = active and selected and pos==selected+g.roll
	local star = Rules.rosette(pos)
	local bg = if dest then jade elseif star then rgb("23556a") elseif home then ink
		elseif Rules.shared(pos) then rgb("c59762") else rgb("ead3a9")
	local click
	if dest then
		click = function() action("move",selected) end
	elseif source then
		click = function()
			selected = if selected==pos then nil else pos
			render()
		end
	end
	local button = box(frame,x+2,y+2,d-4,d-4,bg,click)
	local s = d-4
	round(button,math.floor(s*.14))
	if dest or source then border(button,if selected==pos then gold else jade,2) end
	if home then
		local label = if pos==0 then "IN" else "OUT"
		text(button,1,1,s-2,s*.35,label,if dest then ink else muted,14)
		text(button,1,s*.33,s-2,s*.62,tostring(count),if dest then ink else colors[side],25)
	else
		if star then
			for i=0,1 do
				local jewel = box(button,s*.22,s*.22,s*.56,s*.56,gold)
				jewel.Rotation = 45*i
			end
			local jewel = box(button,s*.35,s*.35,s*.3,s*.3,navy)
			jewel.Rotation = 45
		end
		if owner then
			local disk = box(button,s*.16,s*.16,s*.68,s*.68,colors[owner])
			round(disk,100)
			border(disk,ink,math.max(1,s*.045))
			local mark = box(disk,s*.23,s*.23,s*.22,s*.22,ink)
			if owner==1 then round(mark,100) else mark.Rotation=45 end
		end
		if not owner and not star then
			text(button,0,0,s,s,tostring(pos),ink,17)
		else
			text(button,0,0,s*.34,s*.31,tostring(pos),if star then pale else ink,12)
		end
		if source then
			local pip = box(button,s*.69,s*.69,s*.27,s*.27,if selected==pos then gold else jade)
			round(pip,100)
			border(pip,ink,1.5)
		end
		if dest then
			local target = text(button,s*.12,s*.28,s*.76,s*.44,if owner then "TAKE" else "GO",ink,14,jade)
			border(target,ink,1)
		end
	end
end

local function board(w,h)
	local me, m = state.side,state.match
	local g = m.state
	local turn = g.turn==me
	local legal = if turn then Rules.legal(g) else {}
	local portrait = h > w*1.4
	local cols,rows = if portrait then 3 else 8, if portrait then 8 else 3
	local d = math.floor(math.min((w-22)/cols,(h-126)/rows,92))
	d = math.max(20,d)
	local bw,bh = cols*d,rows*d
	local width = math.min(w-8,math.max(bw+14,if portrait then 390 else 460))
	local f = center(width,bh+116,panel)
	local nameWidth = (width-128)/2
	for side=1,2 do
		local x = if side==1 then 7 else 69+nameWidth
		local name = if side==me then "YOU" else state.names[side]
		text(f,x,6,nameWidth,31,name.."   "..g.pieces[side][16].."/7",colors[side],17,if g.turn==side then navy else nil)
	end
	timer = text(f,9+nameWidth,6,56,31,"",muted,16)
	text(f,width-57,6,50,31,"Leave",pale,13,ink,leave)
	local x0 = (width-bw)/2
	for row=1,3 do
		local side = if row==1 then 3-me else me
		for col=1,8 do
			local pos = if row==2 then col+4 else Rules.outer[col]
			local x = if portrait then 3-row else col-1
			local y = if portrait then col-1 else row-1
			tile(f,x0+x*d,41+y*d,d,side,pos,legal)
		end
	end
	local y = 44+bh
	local hint = if not turn then "Their turn" elseif not g.roll then "Your turn"
		elseif selected then "Tap target "..(if selected+g.roll==15 then "OUT" else tostring(selected+g.roll))
		else "Tap a glowing piece or IN"
	local label = if state.cup then "R"..state.cup.round.."/"..state.cup.count else state.label
	text(f,6,y,width*.58,22,label.."  •  "..hint,if turn then jade else muted,15)
	text(f,width*.6,y,width*.38,22,info(g),gold,15)
	local pitch = math.min(49,width*.115)
	local offset = (width*.52-pitch*4)/2
	for k=1,4 do
		local die = box(f,offset+(k-1)*pitch+pitch*.21,y+44-pitch*.29,pitch*.58,pitch*.58,if g.dice[k]==1 then gold else ink)
		die.Rotation = 45
		round(die,4)
		border(die,if g.dice[k]==1 then ivory else muted,1)
		local dot = box(die,pitch*.18,pitch*.18,pitch*.22,pitch*.22,if g.dice[k]==1 then ink else navy)
		round(dot,20)
	end
	if turn and not g.roll then
		text(f,width*.53,y+24,width*.45,41,"ROLL",ink,20,gold,function() action("roll") end)
	elseif selected then
		text(f,width*.53,y+24,width*.45,41,"Move  +"..g.roll,ink,19,jade,function() action("move",selected) end)
	else
		text(f,width*.53,y+24,width*.45,41,if turn then "Choose  +"..g.roll else "Waiting…",muted,17,navy)
	end
end

render = function()
	root:ClearAllChildren()
	timer,banner,bottom = nil,nil,nil
	local w,h = root.AbsoluteSize.X,root.AbsoluteSize.Y
	if w < 100 or h < 100 then return end
	GuiService.TouchControlsEnabled = not state.session
	Prompts.Enabled = not state.session
	if state.session then
		shade()
		if state.match then
			board(w,h)
		elseif state.cup then
			standings(w,h)
		else
			local width = math.min(345,w-16)
			local f = center(width,161,ink)
			text(f,5,10,width-10,34,state.label.."  /  1 of 2",gold,21)
			text(f,10,48,width-20,41,"Waiting for someone to sit opposite…",pale,16)
			text(f,15,102,width-30,44,"Leave seat",pale,16,navy,leave)
		end
	else
		lobby(w,h)
		if help then guide(w,h) end
	end
	if confirm then
		shade()
		local width = math.min(340,w-12)
		local f = center(width,130,ink)
		text(f,8,7,width-16,52,if state.cup then "Withdraw from the whole Cup?" else "Forfeit this game?",pale,18)
		text(f,10,71,width*.45,45,"Stay",pale,17,navy,function()
			confirm = false
			render()
		end)
		text(f,width*.52,71,width*.45,45,"Leave",ink,17,coral,leave)
	end
	update()
end

root:GetPropertyChangedSignal("AbsoluteSize"):Connect(render)
remote.OnClientEvent:Connect(function(payload)
	if payload.notice then noticeUntil = os.clock()+6 end
	if payload.session ~= state.session or (payload.cup and payload.cup.done) then
		confirm,help = false,false
	end
	local old = state.match
	if not old or not payload.match or old.id~=payload.match.id or old.revision~=payload.match.revision then
		selected = nil
	end
	state = payload
	render()
end)
render()
remote:FireServer("sync")
while task.wait(.22) do update() end
