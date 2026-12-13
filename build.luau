local fs = require("@lune/fs")
local r = require("@lune/roblox")
local luau = require("@lune/luau")
local worlds = require("./src/Worlds")
local game = r.Instance.new("DataModel")
local ws = game:GetService("Workspace")
local storage = game:GetService("ServerStorage")
local shared = game:GetService("ReplicatedStorage")
local server = game:GetService("ServerScriptService")
local starter = game:GetService("StarterPlayer")
local light = game:GetService("Lighting")
local function add(parent, class, name)
	local obj = r.Instance.new(class)
	obj.Name, obj.Parent = name, parent
	return obj
end

ws.StreamingEnabled = false
ws.FallenPartsDestroyHeight = -200
local camera = add(ws,"Camera","Overview")
camera.CFrame = r.CFrame.lookAt(r.Vector3.new(0,34,67),r.Vector3.new(0,6,0))
camera.Focus = r.CFrame.new(0,6,0)
ws.CurrentCamera = camera
starter.CameraMaxZoomDistance = 40
starter.CameraMinZoomDistance = 4
light.Brightness = 2.3
light.Ambient = r.Color3.fromHex("887781")
light.OutdoorAmbient = r.Color3.fromHex("aaa8ac")
light.GlobalShadows = true
light.ClockTime = worlds[1][7]
light.FogStart, light.FogEnd = 110, 540
light.FogColor = r.Color3.fromHex("96ccd8")
local bloom = add(light,"BloomEffect","Starlight")
bloom.Intensity, bloom.Size, bloom.Threshold = .18, 18, 1.2
require("./scenery")(ws, storage)
storage.Horizons.Sky1:Clone().Parent = ws
ws.Sky1.Name = "Skyline"
add(shared,"RemoteEvent","UrEvent")
local scripts = add(starter,"StarterPlayerScripts","StarterPlayerScripts")
local sources = {
	{shared, "ModuleScript", "Rules"}, {server, "ModuleScript", "Match"},
	{server, "ModuleScript", "Cup"}, {server, "ModuleScript", "Clock"},
	{server, "ModuleScript", "Worlds"}, {server, "Script", "Host"},
	{scripts, "LocalScript", "Interface"},
}
for _, spec in sources do
	local obj = add(spec[1],spec[2],spec[3])
	obj.Source = fs.readFile("src/"..obj.Name..".luau")
	luau.load(obj.Source, {debugName = obj.Name})
end
local xml = r.serializePlace(game, true)
fs.writeFile("RoyalUr.rbxlx", xml)
local check = r.deserializePlace(fs.readFile("RoyalUr.rbxlx"))
for _, spec in sources do
	local parent = if spec[1] == scripts then check.StarterPlayer.StarterPlayerScripts else check[spec[1].Name]
	local obj = parent[spec[3]]
	assert(obj.ClassName == spec[2] and obj.Source == fs.readFile("src/"..obj.Name..".luau"))
end
assert(check.ReplicatedStorage.UrEvent.ClassName == "RemoteEvent")
assert(#check.ServerStorage.Horizons:GetChildren() == 7)
local plaza = check.Workspace.Ishtar
assert(#plaza.Platforms:GetChildren() == 2 and #plaza.Tables:GetChildren() == 8)
local prompts = 0
for _, tab in plaza.Tables:GetChildren() do
	assert(#tab.Tiles:GetChildren() == 20)
	for _, side in {tab.Side1,tab.Side2} do
		if side.ClassName == "Seat" then
			assert(side.Join.ClassName == "ProximityPrompt" and side.Anchored)
			prompts += 1
		end
	end
end
assert(prompts == 14 and check.Workspace.Arrival.ClassName == "SpawnLocation")
for i=1,2 do assert(#check.ServerStorage.Court["Table"..i].Tiles:GetChildren()==20) end
print("Verified place round-trip:", #xml, "bytes,", #check:GetDescendants(), "instances,", prompts, "playable seats")
