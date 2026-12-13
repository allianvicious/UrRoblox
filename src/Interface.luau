-- All input uses Activated (mouse, touch, gamepad). The board rotates its
-- layout in portrait, without rotating text or shrinking touch targets.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local Prompts = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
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
local flight, drawFlight, recent, finale
local pulses = {}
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
	return stroke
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
		"High roll starts. Tap ROLL, then a mint-marked piece or IN. Tap GO, TAKE or OUT to move.",
		"Follow 1–14. Jump freely; never stack. Stars give another roll. Tap your choice again to cancel.",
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

local function spot(pos)
	return if pos==0 then "IN" elseif pos==15 then "OUT" else tostring(pos)
end

local function takes(g,from)
	local to = from + g.roll
	return Rules.shared(to) and g.pieces[3-g.turn][to+1]>0
end

local function info(g,me,rival)
	local last = g.last
	if not last then
		local a,b,ties = table.unpack(g.opening)
		return "Opening  "..a.." : "..b..(if ties>0 then "  •  "..ties.." tied" else "")
	end
	local actor = if last.side==me then "You" else rival
	if last.pass then return actor..(if last.sum==0 then " rolled 0" else " blocked").."  •  Pass" end
	-- Keep the previous move readable through the next roll.
	if not recent then return actor.." rolled "..last.sum end
	local mine = recent.side==me
	local route = (if mine then "You" else rival).."   "..spot(recent.from).." → "..spot(recent.to)
	if recent.capture then
		return route.."   •   "..(if mine then "Captured their piece" else "Captured your piece").." → IN"
	end
	if recent.to==15 then return route.."   •   "..g.pieces[recent.side][16].."/7 home" end
	if Rules.rosette(recent.to) then return route.."   •   Star! Extra roll" end
	return route
end

local function hint(g,me,rival,legal)
	if g.winner then return if g.winner==me then "You win!" else rival.." wins!" end
	if g.turn~=me then
		return rival..(if g.roll then " choosing a move  +"..g.roll else " to roll").."   •   Get 7 OUT on exact 15"
	end
	if not g.roll then return "Tap ROLL   •   Get 7 OUT on exact 15" end
	if selected then
		local to = selected + g.roll
		if to==15 then return "Tap OUT   •   Exact 15!" end
		if takes(g,selected) then return "Tap TAKE on "..to.."   •   Send them back to IN" end
		return "Tap GO on "..to..(if Rules.rosette(to) then "   •   Roll again on a star" else "")
	end
	if table.find(legal,15-g.roll) then return "Tap "..(15-g.roll).." to reach OUT   •   Exact 15" end
	if #legal==1 then
		local from = legal[1]
		if from==0 then return "Tap IN to enter on "..g.roll end
		return "Tap "..from..(if takes(g,from) then " to capture on " else " to move to ")..(from+g.roll)
	end
	return if table.find(legal,0) then "Tap a marked piece or IN" else "Tap a marked piece"
end

local function disk(parent,side,x,y,size)
	local piece = box(parent,x,y,size,size,colors[side])
	piece.Name, piece.AnchorPoint = "Piece"..side, Vector2.new(.5,.5)
	round(piece,100)
	border(piece,ink,math.max(1,size*.066))
	local mark = box(piece,0,0,1,1,ink)
	mark.AnchorPoint,mark.Position,mark.Size = Vector2.new(.5,.5),scale(.5,.5),scale(.31,.31)
	if side==1 then round(mark,100) else mark.Rotation=45 end
	return piece
end

local function tile(frame,x,y,d,side,pos,legal,me,g)
	local home = pos==0 or pos==15
	local count = g.pieces[side][pos+1]
	local owner = if count>0 then side elseif Rules.shared(pos) and g.pieces[3-side][pos+1]>0 then 3-side else nil
	local active = side==me or Rules.shared(pos)
	local source = active and table.find(legal,pos)~=nil
	local dest = active and selected and pos==selected+g.roll
	local star = Rules.rosette(pos)
	local bg = if dest then jade elseif star then rgb("23556a") elseif home then ink
		elseif Rules.shared(pos) then rgb("c59762") else rgb("ead3a9")
	local click
	if dest then
		local from = selected
		click = function() action("move",from) end
	elseif source then
		click = function()
			-- On fast input, reveal the settled board under the next target.
			-- A captured counter can still finish its trip back to IN.
			if flight and flight.move.capture then
				flight.started = math.min(flight.started,os.clock()-flight.travel)
			else
				flight = nil
			end
			selected = if selected==pos then nil else pos
			render()
		end
	end
	local button = box(frame,x+2,y+2,d-4,d-4,bg,click)
	local s = d-4
	round(button,math.floor(s*.14))
	if dest or source then
		local stroke = border(button,if selected==pos then gold else jade,if dest then 3 else 2)
		if dest or not selected then table.insert(pulses,stroke) end
	end
	local occupant
	if home then
		local goal = pos==15 and side==me
		local title = if dest then ink elseif source then jade elseif goal then gold else muted
		text(button,1,1,s-2,s*.43,spot(pos),title,if dest or source then 20 else 15)
		local detail = if dest then "+1" elseif pos==15 then count.."/7" else tostring(count)
		text(button,1,s*.43,s-2,s*.51,detail,if dest then ink else colors[side],22)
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
			occupant = disk(button,owner,s*.5,s*.5,s*.68)
		end
		if not owner and not star and not dest then
			text(button,0,0,s,s,tostring(pos),ink,17)
		else
			text(button,0,0,s*.34,s*.31,tostring(pos),if star then pale else ink,12)
		end
		if dest then
			local target = text(button,s*.08,if owner then s*.56 else s*.3,s*.84,s*.4,if owner then "TAKE" else "GO",jade,16,ink)
			border(target,jade,1)
		end
	end
	if source then
		local pip = box(button,s*.72,s*.72,s*.24,s*.24,if selected==pos then gold else jade)
		round(pip,100)
		border(pip,ink,1.5)
	end
	return {x=x+d/2,y=y+d/2,piece=occupant,source=source}
end

-- Travel is an input-transparent illustration over the live board. Use the
-- rendered tile centres so turns, private lanes and rotation share one map.
local function illustrate(frame,d,lanes)
	local move,travel = flight.move,flight.travel
	local route,other = lanes[move.side],3-move.side
	local hit,home = route[move.to],lanes[other][0]
	local layer = box(frame,0,0,1,1)
	layer.Name,layer.Size,layer.ZIndex,layer.Active = "Journey",scale(1,1),2,false
	local size = (d-4)*.68
	local victim = if move.capture then disk(layer,other,hit.x,hit.y,size) else nil
	local mover = disk(layer,move.side,0,0,size)
	local ring = box(layer,0,0,1,1)
	ring.AnchorPoint = Vector2.new(.5,.5)
	round(ring,100)
	local flash = border(ring,gold,3)
	local function ripple(tile,t,color)
		local span = d*(.62+.34*t)
		ring.Position,ring.Size = px(tile.x,tile.y),px(span,span)
		flash.Transparency,flash.Color = t,color
	end
	drawFlight = function(elapsed)
		local landed = elapsed>=travel
		-- Never hide a playable source, even on an immediate extra roll.
		if hit.piece then hit.piece.Visible = landed or hit.source end
		mover.Visible = not landed
		if not landed then
			local step = elapsed/travel*move.sum
			local pos = move.from+math.floor(step)
			local a,b = route[pos],route[pos+1]
			local t = step%1
			local lift = math.sin(math.pi*t)
			local span = size*(1+.14*lift)
			mover.Position = px(a.x+(b.x-a.x)*t,a.y+(b.y-a.y)*t-.09*d*lift)
			mover.Size = px(span,span)
			ripple(route[move.from],math.min(1,elapsed/.2),colors[move.side])
		else
			local since = elapsed-travel
			ripple(hit,math.min(1,since/.23),gold)
			if victim then
				local t = math.clamp(since/.43,0,1)
				local ease = t*t*(3-2*t)
				local arc = math.sin(math.pi*t)
				local span = size*(1+.18*arc-.52*ease)
				victim.Position = px(hit.x+(home.x-hit.x)*ease,hit.y+(home.y-hit.y)*ease-d*.48*arc)
				victim.Size, victim.Rotation = px(span,span),-30*arc
				victim.Visible = t<1
				if since>=.38 then ripple(home,math.min(1,(since-.38)/.21),colors[other]) end
			end
		end
		if elapsed>=travel+(if victim then .59 else .23) then
			layer:Destroy()
			flight,drawFlight = nil,nil
		end
	end
end

local function board(w,h,view)
	local me, m = view.side,view.match
	local g = m.state
	local turn = g.turn==me and not g.winner
	local legal = if turn then Rules.legal(g) else {}
	if selected and not table.find(legal,selected) then selected=nil end
	local portrait = h > w*1.4
	local cols,rows = if portrait then 3 else 8, if portrait then 8 else 3
	local line = if h<290 then 14 elseif h<360 then 17 else 23
	local margin = 98+line*2
	local d = math.floor(math.min((w-22)/cols,(h-margin-10)/rows,92))
	d = math.max(20,d)
	local bw,bh = cols*d,rows*d
	local width = math.min(w-8,math.max(bw+14,if portrait then 390 else 460))
	local f = center(width,bh+margin,panel)
	local nameWidth = (width-128)/2
	for side=1,2 do
		local x = if side==1 then 7 else 69+nameWidth
		local name = if side==me then "YOU" else view.names[side]
		local score = g.pieces[side][16]
		text(f,x,4,nameWidth,26,name.."   "..score.."/7",colors[side],17,if g.turn==side then navy else nil)
		local step = nameWidth/7
		for i=1,7 do
			local mark = box(f,x+(i-1)*step+1,32,step-2,4,if i<=score then colors[side] else ink)
			round(mark,2)
		end
	end
	if not g.winner then
		timer = text(f,9+nameWidth,6,56,31,"",muted,16)
		text(f,width-57,6,50,31,"Leave",pale,13,ink,leave)
	end
	local x0 = (width-bw)/2
	local lanes = {{},{}}
	for row=1,3 do
		local side = if row==1 then 3-me else me
		for col=1,8 do
			local pos = if row==2 then col+4 else Rules.outer[col]
			local x = if portrait then 3-row else col-1
			local y = if portrait then col-1 else row-1
			local cell = tile(f,x0+x*d,41+y*d,d,side,pos,legal,me,g)
			lanes[side][pos]=cell
			if row==2 then lanes[3-side][pos]=cell end
		end
	end
	if flight then illustrate(f,d,lanes) end
	local y = 44+bh
	local label = if view.cup then "R"..view.cup.round.."/"..view.cup.count else view.label
	local rival = if view.label=="Training" then "Oracle" else "Rival"
	text(f,6,y,width-12,line,label.."   /   "..info(g,me,rival),gold,15)
	text(f,6,y+line,width-12,line,hint(g,me,rival,legal),if turn then jade else pale,16)
	y += line*2-22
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
	if g.winner then
		text(f,width*.53,y+24,width*.45,41,"7 / 7  OUT",ink,20,gold)
	elseif turn and not g.roll then
		text(f,width*.53,y+24,width*.45,41,"ROLL",ink,20,gold,function() action("roll") end)
	elseif selected then
		text(f,width*.53,y+24,width*.45,41,"Move  +"..g.roll,ink,19,jade,function() action("move",selected) end)
	else
		text(f,width*.53,y+24,width*.45,41,if turn then "Choose  +"..g.roll else "Waiting…",muted,17,navy)
	end
end

render = function()
	table.clear(pulses)
	drawFlight = nil
	root:ClearAllChildren()
	timer,banner,bottom = nil,nil,nil
	local w,h = root.AbsoluteSize.X,root.AbsoluteSize.Y
	if w < 100 or h < 100 then return end
	GuiService.TouchControlsEnabled = not state.session
	Prompts.Enabled = not state.session
	if finale then
		board(w,h,finale)
	elseif state.session then
		shade()
		if state.match then
			board(w,h,state)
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
	if drawFlight then drawFlight(os.clock()-flight.started) end
	update()
end

RunService.RenderStepped:Connect(function()
	if drawFlight then drawFlight(os.clock()-flight.started) end
	if finale and not flight then
		finale = nil
		render()
	end
	if #pulses>0 then
		local alpha = .16+.16*math.sin(os.clock()*5)
		for _,stroke in pulses do stroke.Transparency = alpha end
	end
end)

root:GetPropertyChangedSignal("AbsoluteSize"):Connect(render)
remote.OnClientEvent:Connect(function(payload)
	if payload.notice then noticeUntil = os.clock()+6 end
	if payload.session ~= state.session or (payload.cup and payload.cup.done) then
		confirm,help = false,false
	end
	local old, nextMatch = state.match,payload.match
	local same = old and nextMatch and old.id==nextMatch.id and state.session==payload.session
	if same and nextMatch.revision<old.revision then return end
	if not same or old.revision~=nextMatch.revision then selected=nil end

	-- A finished game immediately sends the lobby/standings too. Preserve just
	-- the passive winning exit. Joining, leaving or changing games cancels it.
	if not nextMatch and flight and ((old and old.state.winner) or finale)
		and (payload.session==state.session or (not state.cup and not payload.session)) then
		finale = finale or state
		confirm = false
	elseif not same then
		flight,recent,finale = nil,nil,nil
		local last = nextMatch and nextMatch.state.last
		if last and last.to then recent = last end
	elseif nextMatch.revision>old.revision then
		local last = nextMatch.state.last
		-- Duplicate broadcasts, resizes and rolls must not restart travel.
		-- A newer move takes priority; never queue input behind effects.
		if last.to then
			recent = last
			flight = {move=last,started=os.clock(),travel=.09+.13*last.sum}
		elseif last.pass then
			recent = nil
		end
		if nextMatch.state.winner then confirm=false end
	end
	state = payload
	render()
end)
render()
remote:FireServer("sync")
while task.wait(.22) do update() end
