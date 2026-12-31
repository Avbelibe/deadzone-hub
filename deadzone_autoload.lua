-- Deadzone Hub autoload
-- Taruh di folder autoexec executor. Membuka hub saat masuk Juragan Kost Simulator,
-- hanya kalau "Langsung jalan saat dibuka" menyala di Setelan. Game lain tidak disentuh.

local PLACE_ID = 80903798759215

if not game:IsLoaded() then
	game.Loaded:Wait()
end
if game.PlaceId ~= PLACE_ID or not isfile("deadzone_hub.lua") or not isfile("deadzone_hub.json") then
	return
end
local ok, config = pcall(function()
	return game:GetService("HttpService"):JSONDecode(readfile("deadzone_hub.json"))
end)
if not ok or type(config) ~= "table" or config.autoStart ~= true then
	return
end

-- Tunggu client game selesai menyiapkan layarnya. Save tetap dipilih oleh pemain.
local player = game:GetService("Players").LocalPlayer
while not player:GetAttribute("Plot") do
	player:GetAttributeChangedSignal("Plot"):Wait()
end
player:WaitForChild("PlayerGui"):WaitForChild("JuraganKost")
task.wait(3)
if not getgenv().DeadzoneHub then
	loadstring(readfile("deadzone_hub.lua"), "=deadzone_hub.lua")()
end
