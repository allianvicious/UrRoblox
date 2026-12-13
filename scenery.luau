-- Authored geometry, baked once into the place. No models, decals or asset IDs.
local r = require("@lune/roblox")
local W = require("./src/Worlds")
local Rules = require("./src/Rules")
local V, C, E = r.Vector3.new, r.CFrame.new, r.Enum
local rot = r.CFrame.Angles
local tau = 2 * math.pi
local gold, ivory, clay, dusk = 0xdfa84b, 0xffe9bf, 0xc98251, 0x241c32
local blue, glow = W[1][2], W[1][3]

local function make(parent, kind, name, props)
	local o = r.Instance.new(kind)
	o.Name = name
	for k, v in props or {} do o[k] = v end
	o.Parent = parent
	return o
end

local function part(parent, name, cf, size, color, material, solid, class)
	local p = make(parent, class or "Part", name, {
		CFrame = cf, Size = size, Color = r.Color3.fromHex(string.format("%06x", color)),
		Material = E.Material[material or "SmoothPlastic"],
		Anchored = true, CanCollide = solid == true, CanTouch = false,
		CastShadow = material ~= "Neon", TopSurface = E.SurfaceType.Smooth,
		BottomSurface = E.SurfaceType.Smooth,
	})
	if color == blue then p:SetAttribute("Dye", 2) end
	if color == glow then p:SetAttribute("Dye", 3) end
	return p
end

local function disc(parent, name, cf, d, h, color, mat, solid)
	local p = part(parent, name, cf * rot(0,0,math.pi/2), V(h,d,d), color, mat, solid)
	p.Shape = E.PartType.Cylinder
	return p
end

local function orb(parent, name, cf, d, color, mat)
	local p = part(parent, name, cf, V(d,d,d), color, mat)
	p.Shape = E.PartType.Ball
	p.CastShadow = false
	return p
end

local function ring(parent, center, radius, width, height, count, color, mat)
	local span = 2 * (radius + width/2) * math.tan(math.pi / count)
	for i = 1, count do
		local cf = center * rot(0,tau*i/count,0) * C(0,0,radius)
		local p = part(parent, "Fillet", cf, V(span,height,width), color, mat)
		p.CastShadow = false
	end
end

local function marker(parent, label, y, color)
	local gui = make(parent, "BillboardGui", "Marker", {
		Size = r.UDim2.fromOffset(170, 28), StudsOffsetWorldSpace = V(0,y,0),
		MaxDistance = 58, AlwaysOnTop = false, LightInfluence = 0,
	})
	local text = make(gui, "TextLabel", "Caption", {
		Size = r.UDim2.fromScale(1,1), Text = label, Font = E.Font.GothamBold,
		TextColor3 = r.Color3.fromHex(color), TextSize = 14, BorderSizePixel = 0,
		BackgroundColor3 = r.Color3.fromHex("141725"), BackgroundTransparency = 0.1,
	})
	make(text, "UICorner", "Round", {CornerRadius = r.UDim.new(1, 0)})
end

local function arcade(parent, radius, count, high)
	local hall = make(parent, "Model", "Glazed Arcade")
	for i = 1, count do
		local a = tau*i/count
		local base = rot(0,a,0)
		local span = 2 * radius * math.tan(math.pi/count)
		local cf = base * C(0,0,-radius)
		for step = 1, 4 do
			part(hall,"Terrace",cf*C(0,step*.52,-step*1.5+6),
				V(span,step*1.04,2), if step==4 then gold else clay,"Sandstone",true)
		end
		part(hall,"Rampart",cf*C(0,5,-2),V(span+1,10,4),blue,"Brick",true)
		part(hall,"Gold course",cf*C(0,9,0),V(span,.42,.4),gold,"Metal")
		local pier = cf*C(-span/2,0,0)
		part(hall,"Pier",pier*C(0,high/2,0),V(3,high,4),clay,"Brick",true)
		part(hall,"Flute",pier*C(0,high/2+2,2.05),V(1,high-6,.2),blue)
		for _, y in {5,high-1} do
			part(hall,"Capital",pier*C(0,y,0),V(4.1,1.2,4.4),gold,"Metal")
		end
		part(hall,"Beam",cf*C(0,high,0),V(span+1,2,4),clay,"Brick",true)
		part(hall,"Cornice",cf*C(0,high+1.1,0),V(span+1,.5,4.6),gold,"Metal")
		for _, j in {-1,1} do
			part(hall,"Corbel",cf*C(j*(span/2-2),high-2,0)*rot(0,0,-j*.7),
				V(span*.38,1.5,3.4),gold,"Sandstone")
			part(hall,"Merlon",cf*C(j*span/4,high+2.4,0),V(3,2.3,3),clay,"Brick")
		end
		if i%2 == 0 then
			part(hall,"Standard",cf*C(0,high-3,2.1),V(4,9,.18),blue,"Fabric")
			part(hall,"Fringe",cf*C(0,high-7.4,2.12),V(4,.5,.2),gold,"Fabric")
			for _, angle in {0,math.pi/4} do
				part(hall,"Star",cf*C(0,high-3,2.25)*rot(0,0,angle),V(2.1,2.1,.14),gold)
			end
			part(hall,"Jewel",cf*C(0,high-3,2.4)*rot(0,0,math.pi/4),V(1,1,.12),glow,"Neon")
		end
	end
end

local function torch(parent, cf)
	part(parent,"Brazier",cf*C(0,2,0),V(1.4,4,1.4),blue,"Brick",true)
	disc(parent,"Bowl",cf*C(0,4,0),2.4,.8,gold,"Metal")
	local spark = orb(parent,"Fire",cf*C(0,4.8,0),1.45,0xff9632,"Neon")
	make(spark,"Fire","Flame",{Size=5,Heat=6,Color=r.Color3.fromHex("ffb349")})
	make(spark,"PointLight","Lantern",{Range=14,Brightness=1.6,Color=r.Color3.fromHex("ffc878")})
end

local function board(parent, id, x, z, kind)
	local m = make(parent,"Model","Table"..id)
	m:SetAttribute("Kind",kind)
	local cf = C(x,0,z)
	part(m,"Carpet",cf*C(0,.04,0),V(13,.08,10),blue,"Fabric")
	for _, sign in {-1,1} do
		part(m,"Border",cf*C(0,.1,sign*4.7),V(13,.06,.22),gold)
		part(m,"Leg",cf*C(0,1.5,sign*2.5),V(3,3,1),clay,"Wood",true)
	end
	local top = part(m,"Top",cf*C(0,3,0),V(5,.5,9),dusk,"Wood",true)
	part(m,"Bezel",cf*C(0,3.28,0),V(4,.12,8.4),gold,"Metal")
	local slots = make(m,"Folder","Tiles")
	for row = 1, 3 do
		for col = 1, 8 do
			local pos = if row == 2 then col+4 else Rules.outer[col]
			if pos == 0 or pos == 15 then continue end
			local tile = cf*C((row-2)*1.17,3.38,col-4.5)
			local prefix = if row == 2 then "0" elseif row == 1 then "1" else "2"
			part(slots,prefix.."_"..pos,tile,V(1.1,.1,.93),
				if Rules.rosette(pos) then blue else ivory,"Marble")
			if Rules.rosette(pos) then
				for _, angle in {0,tau/8} do
					part(m,"Rosette",tile*C(0,.07,0)*rot(0,angle,0),V(.55,.05,.55),gold)
				end
				disc(m,"Heart",tile*C(0,.12,0),.25,.06,glow,"Neon")
			else
				disc(m,"Pip",tile*C(0,.07,0),.22,.04,dusk)
			end
		end
	end
	for side = 1, 2 do
		local sign = if side == 1 then -1 else 1
		local seat = cf*C(sign*4.4,1.7,0)*rot(0,sign*math.pi/2,0)
		local join = kind == "Duel" or (kind == "Practice" and side == 1)
		local cushion = part(m,"Side"..side,seat,V(2.8,.6,2.7),
			if side==1 then ivory else 0xe96946,"Fabric",true,if join then "Seat" else "Part")
		part(m,"Stool",seat*C(0,-.9,0),V(2.4,1.4,2.3),gold,"Wood",true)
		if join then
			make(cushion,"ProximityPrompt","Join",{
				ActionText=if kind=="Duel" then "Sit & play" else "Train with bot",
				ObjectText="Royal Ur  /  "..id, MaxActivationDistance=8,
				HoldDuration=.15, RequiresLineOfSight=false,
			})
		elseif kind=="Practice" then
			disc(m,"Oracle",seat*C(0,1,0),1.7,1.5,blue,"Metal")
			orb(m,"Oracle",seat*C(0,2,0),1.8,gold,"Metal")
			orb(m,"Eye",seat*C(0,2,-.8),.62,glow,"Neon")
		end
	end
	if kind ~= "Cup" then marker(top,kind.."  /  "..id,4,if kind=="Duel" then "ffe5a0" else "74f9df") end
end

local function horizon(storage)
	local skies = make(storage,"Folder","Horizons")
	for i, w in W do
		local sky = make(skies,"Model","Sky"..i)
		local center = C((i-4)*10,87,-212)*rot(.15,0,(i-4)*.12)
		orb(sky,"Planet",center,96,w[6],"SmoothPlastic")
		for k = -2, 2 do
			local d = 2*math.sqrt(48^2-(k*11)^2)
			local band = disc(sky,"Cloud belt",center*C(0,k*11,0),d+.7,2.5,w[5],"SmoothPlastic")
			band.CastShadow = false
		end
		if i%2 == 1 then ring(sky,center*rot(-.32,0,.26),68,7,1,42,w[3],"Neon") end
		for j = 1, i%3+1 do
			orb(sky,"Moon",C(-137+j*32,74+j*19,-183),j*6+8,w[3],"Neon")
		end
		for j = 1, 28 do
			local anchor = rot(0,tau*j/28,0)*C(0,0,-126-(j%3)*16)
			local height = 18 + (j*17+i*7)%35
			if i == 1 or i == 6 then
				local deck = anchor*C(0,height,0)
				disc(sky,"Island",deck,30,6,w[5],"Slate")
				disc(sky,"Island",deck*C(0,-5,0),18,5,clay,"Slate")
				for k = -1,1 do
					part(sky,"Trunk",deck*C(k*7,6,0),V(2,12,2),clay,"Wood")
					orb(sky,"Crown",deck*C(k*7,12,0),11,w[6],"Grass")
				end
			elseif i == 4 or i == 7 then
				for k = 1, 5 do
					local size = 48-k*7
					part(sky,"Ziggurat",anchor*C(0,height*k/5,0),V(size,height/5,size),
						if k == 5 then w[3] else w[5],if k == 5 then "Neon" else "Brick")
				end
			else
				local pillar = anchor*C(0,height/2,0)*rot(.1,0,math.sin(j)*.45)
				part(sky,"Spire",pillar,V(15,height,15),w[5],"Slate")
				part(sky,"Shard",pillar*C(0,height/2,0)*rot(.78,0,.78),V(12,12,12),w[3],"Neon")
			end
		end
	end
end

return function(ws, storage)
	local plaza = make(ws,"Model","Ishtar")
	disc(plaza,"Foundation",C(0,-2,0),116,4,0xddac75,"Sandstone",true)
	arcade(plaza,53,22,17)
	for _, radius in { 8, 9, 41 } do
		ring(plaza,C(0,.018,0),radius,.35,.03,48,if radius==8 then gold else blue)
	end
	for i=1,8 do
		local base = rot(0,i*tau/8,0)
		part(plaza,"Sunray",base*C(0,.04,-4.7)*rot(0,math.pi/4,0),V(3,.04,3),blue)
		part(plaza,"Inlay",base*C(0,.08,-4.7)*rot(0,math.pi/4,0),V(1.5,.04,1.5),gold)
		torch(plaza,base*C(0,0,-41))
	end
	disc(plaza,"Sun",C(0,.05,0),5,.09,gold,"Metal")
	disc(plaza,"Sun",C(0,.1,0),3.8,.06,blue)
	local spawn = part(ws,"Arrival",C(0,.05,32),V(8,.12,6),blue,"Marble",true,"SpawnLocation")
	spawn.Neutral, spawn.Duration, spawn.CanTouch = true, 0, true
	local tables = make(plaza,"Folder","Tables")
	local pads = make(plaza,"Folder","Platforms")
	for side=1,2 do
		local sign = if side==1 then -1 else 1
		board(tables,side,sign*13,18,"Practice")
		board(tables,side+2,sign*32,10,"Duel")
		board(tables,side+4,sign*16,-4,"Duel")
		board(tables,side+6,sign*30,-15,"Duel")
		local gate = C(sign*17,0,-32)
		for k=0,2 do
			part(plaza,"Gate",gate*C(0,4+k*8,0),V(10-k,8,10-k),blue,"Brick",true)
			part(plaza,"Course",gate*C(0,8+k*8,0),V(10.4-k,.55,10.4-k),gold,"Metal")
		end
		for k=1,3 do
			part(plaza,"Star",gate*C(0,8*k-4,5.1-(k-1)*.5)*rot(0,0,math.pi/4),V(3,3,.25),gold)
		end
		local pad = part(pads,"Queue"..side,C(sign*6,.26,-29),V(10,.52,10),gold,"Metal",true)
		part(plaza,"Enamel",pad.CFrame*C(0,.27,0),V(9.4,.06,9.4),blue)
		ring(plaza,pad.CFrame*C(0,.33,0),3.7,.24,.12,24,glow,"Neon")
		marker(pad,"Weekend Cup",7,"ffe5a0")
	end
	local court = make(storage,"Model","Court")
	disc(court,"Floor",C(0,-1,0),56,2,0xd5a572,"Marble",true)
	arcade(court,25,12,14)
	board(court,1,-9,0,"Cup")
	board(court,2,9,0,"Cup")
	torch(court,C(0,0,12))
	torch(court,C(0,0,-12))
	horizon(storage)
end
