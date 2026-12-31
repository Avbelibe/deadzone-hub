-- Deadzone Hub - Juragan Kost Simulator
-- by Avbelibe, keyless
--
-- Pakai: loadstring(game:HttpGet("https://raw.githubusercontent.com/Avbelibe/deadzone-hub/main/deadzone_hub.lua"))()
-- Atau kalau file ada di folder workspace: loadstring(readfile("deadzone_hub.lua"))()
-- Otomasi baru jalan setelah Mulai ditekan. Menutup hub menghentikan semuanya.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

local CORE_FILE = "juragan_kost_auto.lua"
local CORE_URL = "https://raw.githubusercontent.com/Avbelibe/deadzone-hub/main/juragan_kost_auto.lua"
local CONFIG_FILE = "deadzone_hub.json"
local SAVED_KEYS = {
	"tenants", "collect", "remind", "evict",
	"repair", "clean", "bins", "packages", "tour", "catch", "chase", "party",
	"upgrade", "maxPayback", "estate", "staff", "salaryLimit", "build", "buildShare", "savings", "maxVacant", "upgradeReserve", "spendLimit",
	"antiAfk", "autoStart", "loopDelay", "language",
}

local env = getgenv()
for _, name in { "DeadzoneHub", "KostHub" } do -- KostHub: nama versi lama
	if env[name] then
		env[name].close()
	end
end
if env.KostAuto then
	env.KostAuto.stop()
end

local function loadCore()
	local src
	if isfile and isfile(CORE_FILE) then
		local ok, res = pcall(readfile, CORE_FILE)
		if ok and type(res) == "string" and #res > 0 then
			src = res
		end
	end
	if not src then
		src = game:HttpGet(CORE_URL)
	end
	return assert(loadstring(src, "=" .. CORE_FILE))()
end
local auto = loadCore()
env.KostAuto = auto
auto.CFG.debug = false -- log tampil di halaman Catatan

---------------------------------------------------------------- setelan

local menuKey = Enum.KeyCode.RightShift

local function loadConfig()
	if not isfile or not isfile(CONFIG_FILE) then
		return
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(CONFIG_FILE))
	end)
	if not ok or type(data) ~= "table" then
		warn("[DEADZONE] setelan rusak, memakai nilai awal")
		return
	end
	for _, name in SAVED_KEYS do
		if type(data[name]) == type(auto.CFG[name]) then
			auto.CFG[name] = data[name]
		end
	end
	local keyOk, key = pcall(function()
		return Enum.KeyCode[data.toggleKey]
	end)
	if keyOk and key then
		menuKey = key
	end
end

local function saveConfig()
	local data = { toggleKey = menuKey.Name }
	for _, name in SAVED_KEYS do
		data[name] = auto.CFG[name]
	end
	local ok, err = pcall(writefile, CONFIG_FILE, HttpService:JSONEncode(data))
	if not ok then
		warn("[DEADZONE] gagal menyimpan setelan:", err)
	end
end

loadConfig()

---------------------------------------------------------------- bahasa

local ENGLISH = {
	["Penghuni"] = "Tenants", ["Kost"] = "House", ["Belanja"] = "Spending", ["Catatan"] = "Log", ["Setelan"] = "Settings",
	["Periksa calon penghuni"] = "Check applicants", ["%d diterima, %d ditolak"] = "%d accepted, %d rejected",
	["Tagih sewa"] = "Collect rent", ["lunas"] = "paid", ["menunggu"] = "waiting",
	["Ingatkan yang beralasan"] = "Remind stallers", ["terkirim"] = "sent",
	["Usir penolak bayar"] = "Evict refusers", ["keluar"] = "evicted",
	["Kamar"] = "Rooms", ["%d dari %d terisi, maksimal 216"] = "%d of %d filled, max 216",
	["Perbaiki kamar"] = "Repair rooms", ["beres"] = "fixed", ["rusak"] = "broken",
	["Ambil sampah"] = "Pick up trash", ["terambil"] = "picked up",
	["Buang sampah kamar"] = "Empty room bins", ["kantong"] = "bags",
	["Antar paket"] = "Deliver packages", ["diantar"] = "delivered",
	["Ajak tamu keliling"] = "Show guests around", ["tamu"] = "guests",
	["Rekrut karyawan"] = "Hire staff", ["direkrut"] = "hired",
	["Batas gaji per bulan"] = "Monthly salary limit",
	["Pemasukan per jam"] = "Income per hour", ["menghitung"] = "measuring",
	["Kosong paling lama"] = "Vacant the longest", ["kamar %d, %s"] = "room %d, %s", ["penuh"] = "all full",
	["Kamar berikutnya"] = "Next room", ["sekitar %s"] = "about %s",
	["%d detik"] = "%d s", ["%d menit"] = "%d min", ["%d jam %d menit"] = "%d h %d min",
	["Langsung jalan saat dibuka"] = "Start when opened",
	["Tangkap maling"] = "Catch thieves", ["tertangkap"] = "caught",
	["Jalan sendiri ke maling"] = "Walk to thieves",
	["Gelar pesta di taman"] = "Host garden parties", ["pesta"] = "hosted",
	["Uang sekarang"] = "Cash now", ["tekan Mulai dulu"] = "press Start first",
	["Upgrade kamar terisi"] = "Upgrade filled rooms", ["dibeli"] = "bought",
	["Upgrade fasilitas kost"] = "Upgrade facilities",
	["Tambah kamar dan petak"] = "Add rooms and lots", ["dibangun"] = "built",
	["Tabungan kamar"] = "Room savings", ["%s dari %s"] = "%s of %s", ["tidak menabung"] = "not saving",
	["Pemasukan untuk tabungan kamar"] = "Income saved for rooms",
	["Sisakan uang"] = "Keep at least", ["Batas belanja per sesi"] = "Session spending limit", ["Tanpa batas"] = "No limit",
	["Balik modal paling lama"] = "Longest payback", ["%d kali sewa"] = "%d rents",
	["Bangun jika kamar kosong maks."] = "Build if vacant rooms max.", ["%d kamar"] = "%d rooms",
	["Belum ada catatan."] = "Nothing logged yet.",
	["Anti AFK"] = "Anti AFK", ["kali dicegah"] = "times prevented",
	["Jeda antar putaran"] = "Delay between rounds", ["%.1f detik"] = "%.1f s",
	["Bahasa"] = "Language", ["Tombol buka tutup"] = "Show or hide key", ["Tekan tombol"] = "Press a key",
	["Mulai"] = "Start", ["Stop"] = "Stop", ["Belum jalan"] = "Not running",
	["Jalan %02d:%02d, %s masuk"] = "Running %02d:%02d, %s earned", ["Berhenti, %s masuk"] = "Stopped, %s earned",
	["Pilih yang mau dijalankan, lalu tekan Mulai"] = "Pick what to run, then press Start",
}
local function T(source)
	return auto.CFG.language == "en" and ENGLISH[source] or source
end

local redraws = {} -- dipanggil saat bahasa diganti
local function localize(object, source)
	local function draw()
		object.Text = T(source)
	end
	table.insert(redraws, draw)
	draw()
	return object
end

---------------------------------------------------------------- gaya

local C = {
	Base = Color3.fromHex("21231E"),
	Dark = Color3.fromHex("181A16"),
	Line = Color3.fromHex("34372F"),
	Off = Color3.fromHex("44483D"),
	Bone = Color3.fromHex("EAE5D6"),
	Dim = Color3.fromHex("A3A08D"),
	Mustard = Color3.fromHex("E3AC33"),
	Rust = Color3.fromHex("E07A5A"),
}
local DISPLAY = Font.fromName("Oswald", Enum.FontWeight.SemiBold)
local BODY = Font.fromName("BuilderSans", Enum.FontWeight.Medium)
local STRONG = Font.fromName("BuilderSans", Enum.FontWeight.Bold)
local MONO = Font.fromName("RobotoMono")

local TITLE_HEIGHT = 42
local STATUS_HEIGHT = 54
local NAV_WIDTH = 118
local BASE = Vector2.new(580, 404)
local MIN_SIZE = Vector2.new(480, 300)
local MAX_SIZE = Vector2.new(940, 680)
local TOUCH = UserInputService.TouchEnabled
local KEYBOARD = UserInputService.KeyboardEnabled

local connections = {}
local function connect(signal, callback)
	table.insert(connections, signal:Connect(callback))
end

local function new(class, props, children)
	local object = Instance.new(class)
	if object:IsA("GuiObject") then
		object.BorderSizePixel = 0
	end
	if object:IsA("GuiButton") then
		object.AutoButtonColor = false
	end
	for key, value in props do
		if key ~= "Parent" then
			object[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = object
	end
	object.Parent = props.Parent
	return object
end

local function corner(radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function text(props)
	local merged = {
		BackgroundTransparency = 1,
		FontFace = BODY,
		TextColor3 = C.Bone,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}
	for key, value in props do
		merged[key] = value
	end
	return new("TextLabel", merged)
end

-- Pemain yang mematikan animasi di setelan Roblox mendapat perpindahan langsung.
local MOTION = GuiService.ReducedMotionEnabled and 0 or 1
local function tween(object, props, seconds, direction)
	local info = TweenInfo.new(
		(seconds or 0.18) * MOTION,
		Enum.EasingStyle.Quint,
		direction or Enum.EasingDirection.Out
	)
	local animation = TweenService:Create(object, info, props)
	animation:Play()
	return animation
end

local function hover(button, target, from, to)
	if TOUCH then
		return -- di layar sentuh warnanya tertinggal setelah jari diangkat
	end
	connect(button.MouseEnter, function()
		tween(target, { BackgroundColor3 = to })
	end)
	connect(button.MouseLeave, function()
		tween(target, { BackgroundColor3 = from })
	end)
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

-- Panggil onMove(posisi) selama tekanan pada object ditahan.
local function track(object, onStart, onMove, onEnd)
	local active
	connect(object.InputBegan, function(input)
		if isPress(input) and not active then
			active = input
			onStart(input.Position, input.UserInputType == Enum.UserInputType.Touch)
		end
	end)
	connect(UserInputService.InputChanged, function(input)
		if not active then
			return
		end
		local mouse = active.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement
		if mouse or input == active then
			onMove(input.Position)
		end
	end)
	connect(UserInputService.InputEnded, function(input)
		-- Jari lain (misalnya di analog) tidak boleh mengakhiri geseran ini.
		local mouse = active and active.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseButton1
		if active and (input == active or mouse) then
			active = nil
			if onEnd then
				onEnd()
			end
		end
	end)
end

local rupiah = auto.rupiah

---------------------------------------------------------------- jendela

local gui = new("ScreenGui", {
	Name = "DeadzoneHub",
	ResetOnSpawn = false,
	DisplayOrder = 100,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
})
local window = new("Frame", {
	Name = "Window",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(BASE.X, BASE.Y),
	BackgroundColor3 = C.Base,
	Active = true,
	ClipsDescendants = true,
	Parent = gui,
}, { corner(6) })
local scale = new("UIScale", { Parent = window })

local function fitScreen()
	local screen = gui.AbsoluteSize
	if screen.X > 0 then
		scale.Scale = math.min(1, screen.X * 0.94 / window.Size.X.Offset, screen.Y * 0.9 / window.Size.Y.Offset)
	end
end
connect(gui:GetPropertyChangedSignal("AbsoluteSize"), fitScreen)
if TOUCH then
	-- Layar kecil: kecilkan jendelanya dulu, bukan tulisannya. Isinya bisa digulir.
	local screen = gui.AbsoluteSize
	window.Size = UDim2.fromOffset(
		math.clamp(screen.X * 0.94, MIN_SIZE.X, BASE.X),
		math.clamp(screen.Y * 0.9, MIN_SIZE.Y, BASE.Y)
	)
end
fitScreen()

-- Bilah judul
local header = new("Frame", {
	Name = "Header",
	Size = UDim2.new(1, 0, 0, TITLE_HEIGHT),
	BackgroundTransparency = 1,
	Active = true,
	Parent = window,
})
-- Lambang: stik analog yang berada di dalam zona matinya.
new("Frame", {
	Position = UDim2.fromOffset(15, 12),
	Size = UDim2.fromOffset(18, 18),
	BackgroundTransparency = 1,
	Parent = header,
}, {
	corner(9),
	new("UIStroke", { Color = C.Bone, Thickness = 2 }),
	new("Frame", {
		Position = UDim2.fromOffset(8, 4),
		Size = UDim2.fromOffset(6, 6),
		BackgroundColor3 = C.Mustard,
	}, { corner(3) }),
})
text({
	Position = UDim2.fromOffset(44, 0),
	Size = UDim2.new(0, 96, 1, 0),
	FontFace = DISPLAY,
	Text = "DEADZONE HUB",
	TextSize = 20,
	Parent = header,
})
text({
	Position = UDim2.fromOffset(146, 1),
	Size = UDim2.new(1, TOUCH and -246 or -234, 1, 0),
	Text = "by Avbelibe, keyless",
	TextColor3 = C.Dim,
	TextSize = 14,
	Parent = header,
})

local function bar(rotation, parent)
	return new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(13, 2),
		Rotation = rotation,
		BackgroundColor3 = C.Bone,
		Parent = parent,
	})
end
local function titleButton(name, offset)
	local button = new("TextButton", {
		Name = name,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -offset, 0.5, 0),
		Size = TOUCH and UDim2.fromOffset(42, 38) or UDim2.fromOffset(30, 28),
		BackgroundColor3 = C.Base,
		Text = "",
		Parent = header,
	}, { corner(4) })
	hover(button, button, C.Base, C.Line)
	return button
end
local closeButton = titleButton("Close", 8)
bar(45, closeButton)
bar(-45, closeButton)
local minimizeButton = titleButton("Minimize", TOUCH and 52 or 40)
bar(0, minimizeButton)
local restoreBar = bar(90, minimizeButton)
restoreBar.Visible = false

-- Isi: navigasi di kiri, halaman di kanan
local body = new("Frame", {
	Name = "Body",
	Position = UDim2.fromOffset(0, TITLE_HEIGHT),
	Size = UDim2.new(1, 0, 1, -TITLE_HEIGHT - STATUS_HEIGHT),
	BackgroundTransparency = 1,
	Parent = window,
})
local nav = new("Frame", {
	Name = "Nav",
	Size = UDim2.new(0, NAV_WIDTH, 1, 0),
	BackgroundTransparency = 1,
	Parent = body,
}, {
	new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }),
	new("UIPadding", { PaddingTop = UDim.new(0, 6) }),
})
local pages = new("Frame", {
	Name = "Pages",
	Position = UDim2.fromOffset(NAV_WIDTH, 0),
	Size = UDim2.new(1, -NAV_WIDTH, 1, 0),
	BackgroundTransparency = 1,
	Parent = body,
})

-- Bilah status: selalu terlihat, juga saat jendela diperkecil
local status = new("Frame", {
	Name = "Status",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, 0, STATUS_HEIGHT),
	BackgroundColor3 = C.Dark,
	Parent = window,
}, { corner(6) })
new("Frame", { -- meratakan sudut atas
	Size = UDim2.new(1, 0, 0, 6),
	BackgroundColor3 = C.Dark,
	Parent = status,
})
local statusLine = text({
	Name = "Summary",
	Position = UDim2.fromOffset(16, 8),
	Size = UDim2.new(1, -160, 0, 20),
	FontFace = STRONG,
	Text = "",
	TextSize = 16,
	Parent = status,
})
local activityLine = text({
	Name = "Activity",
	Position = UDim2.fromOffset(16, 28),
	Size = UDim2.new(1, -160, 0, 17),
	Text = "",
	TextColor3 = C.Dim,
	TextSize = 14,
	Parent = status,
})
local masterButton = new("TextButton", {
	Name = "Master",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, TOUCH and -36 or -24, 0.5, 0),
	Size = UDim2.fromOffset(96, TOUCH and 40 or 34),
	FontFace = STRONG,
	TextSize = 16,
	Parent = status,
}, { corner(4) })

---------------------------------------------------------------- halaman & baris

local tabs = {} -- nama -> { button, page }

local NAV_ROW = TOUCH and 42 or 34
local marker = new("Frame", {
	Name = "Marker",
	Size = UDim2.fromOffset(3, 16),
	BackgroundColor3 = C.Mustard,
	Parent = body,
})
local opened -- nama halaman yang terlihat
local onTabOpened = {} -- nama -> fungsi yang dipanggil saat halamannya dibuka

local function openTab(name)
	if name == opened then
		return
	end
	local first = opened == nil
	opened = name
	for other, tab in tabs do
		local selected = other == name
		tab.page.Visible = selected
		tab.button.FontFace = selected and STRONG or BODY
		tween(tab.button, { TextColor3 = selected and C.Bone or C.Dim })
	end
	local tab = tabs[name]
	local spot = UDim2.fromOffset(0, 6 + (tab.index - 1) * NAV_ROW + (NAV_ROW - 16) / 2)
	if first then
		marker.Position = spot
	else
		tween(marker, { Position = spot }, 0.25)
		tab.page.Position = UDim2.fromOffset(0, 12)
		tween(tab.page, { Position = UDim2.new() }, 0.25)
	end
	if onTabOpened[name] then
		onTabOpened[name]()
	end
end

local tabCount = 0
local function addTab(name)
	local button = new("TextButton", {
		Name = name,
		Size = UDim2.new(1, 0, 0, NAV_ROW),
		BackgroundTransparency = 1,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = #nav:GetChildren(),
		Parent = nav,
	}, {
		new("UIPadding", { PaddingLeft = UDim.new(0, 16) }),
	})
	localize(button, name)
	local page = new("ScrollingFrame", {
		Name = name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = C.Off,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = pages,
	}, {
		new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }),
		new("UIPadding", {
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 24),
			PaddingBottom = UDim.new(0, 10),
		}),
	})
	tabCount += 1
	tabs[name] = { button = button, page = page, index = tabCount }
	connect(button.Activated, function()
		openTab(name)
	end)
	return page
end

local function addRow(page, title, height, isLast)
	local row = new("Frame", {
		Name = title,
		Size = UDim2.new(1, 0, 0, height),
		BackgroundTransparency = 1,
		LayoutOrder = #page:GetChildren(),
		Parent = page,
	})
	localize(text({
		Size = UDim2.new(0.55, 0, 0, 42),
		TextSize = 16,
		Parent = row,
	}), title)
	if not isLast then
		new("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = C.Line,
			Parent = row,
		})
	end
	return row
end

local readers = {} -- dipanggil tiap setengah detik dengan auto.status()

local function addReading(row, offset, read)
	local value = text({
		Name = "Reading",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -offset, 0, 0),
		Size = UDim2.new(0.45, -offset, 0, 42),
		Text = "",
		TextColor3 = C.Dim,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = row,
	})
	table.insert(readers, function(current)
		value.Text = read(current)
	end)
	return value
end

local function addToggle(page, title, key, read, isLast)
	local row = addRow(page, title, 42, isLast)
	local switch = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(34, 18),
		Parent = row,
	}, { corner(4) })
	local knob = new("Frame", {
		Size = UDim2.fromOffset(12, 12),
		Parent = switch,
	}, { corner(2) })
	-- Seluruh baris bisa ditekan, bukan hanya sakelarnya.
	local hit = new("TextButton", {
		Name = "Switch",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 2,
		Parent = row,
	})
	local function draw()
		local on = auto.CFG[key]
		tween(switch, { BackgroundColor3 = on and C.Mustard or C.Off })
		tween(knob, {
			Position = UDim2.fromOffset(on and 19 or 3, 3),
			BackgroundColor3 = on and C.Dark or C.Dim,
		})
	end
	connect(hit.Activated, function()
		auto.set(key, not auto.CFG[key])
		draw()
		saveConfig()
	end)
	if read then
		addReading(row, 48, read)
	end
	draw()
end

local function addSlider(page, title, key, min, max, step, format, isLast)
	local row = addRow(page, title, 66, isLast)
	local value = new("TextBox", {
		Name = "Value",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 8),
		Size = UDim2.fromOffset(132, 26),
		BackgroundColor3 = C.Dark,
		ClearTextOnFocus = true,
		FontFace = STRONG,
		TextColor3 = C.Bone,
		TextSize = 15,
		Parent = row,
	}, { corner(4) })
	-- Area tekan lebih tinggi dari garisnya supaya mudah di layar sentuh.
	local hit = new("TextButton", {
		Name = "Slider",
		Position = UDim2.fromOffset(0, 39),
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		Text = "",
		Parent = row,
	})
	local rail = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 4),
		BackgroundColor3 = C.Off,
		Parent = hit,
	}, { corner(2) })
	local fill = new("Frame", { BackgroundColor3 = C.Mustard, Parent = rail }, { corner(2) })
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(8, 16),
		BackgroundColor3 = C.Bone,
		Parent = rail,
	}, { corner(2) })

	local function draw()
		local alpha = math.clamp((auto.CFG[key] - min) / (max - min), 0, 1)
		tween(fill, { Size = UDim2.fromScale(alpha, 1) }, 0.12)
		tween(knob, { Position = UDim2.fromScale(alpha, 0.5) }, 0.12)
		value.Text = format(auto.CFG[key])
	end
	local function set(number)
		local snapped = min + math.floor((number - min) / step + 0.5) * step
		auto.CFG[key] = math.clamp(snapped, min, max)
		draw()
	end
	local function drag(position)
		set(min + (max - min) * math.clamp((position.X - rail.AbsolutePosition.X) / rail.AbsoluteSize.X, 0, 1))
	end
	-- Di layar sentuh, geseran ke atas atau bawah berarti menggulir halaman, bukan mengubah nilai.
	local startPosition, sliding, scrolling
	track(hit, function(position, isTouch)
		startPosition, sliding, scrolling = position, not isTouch, false
		if sliding then
			drag(position)
		end
	end, function(position)
		if not sliding and not scrolling then
			local delta = position - startPosition
			sliding = math.abs(delta.X) > 8 and math.abs(delta.X) > math.abs(delta.Y)
			scrolling = not sliding and math.abs(delta.Y) > 8
			page.ScrollingEnabled = not sliding
		end
		if sliding then
			drag(position)
		end
	end, function()
		page.ScrollingEnabled = true
		if scrolling then
			return
		end
		if not sliding then
			drag(startPosition) -- ketukan biasa
		end
		saveConfig()
	end)
	connect(value.FocusLost, function()
		-- "Rp3.000.000" -> 3000000; desimal hanya dipakai slider ber-step pecahan.
		local typed
		if step >= 1 then
			typed = value.Text:gsub("%D", "")
		else
			typed = value.Text:gsub(",", "."):match("[%d%.]+")
		end
		local number = tonumber(typed)
		if number then
			set(number)
			saveConfig()
		else
			draw()
		end
	end)
	table.insert(redraws, draw)
	draw()
end

---------------------------------------------------------------- isi halaman

local function done(name, word)
	return function(current)
		local total = current.stats[name] or 0
		return total > 0 and ("%d %s"):format(total, T(word)) or ""
	end
end

local function waiting(field)
	return function(current)
		local total = 0
		for _, room in current.state and current.state.Rooms or {} do
			if room.Tenant and room.Tenant[field] then
				total += 1
			end
		end
		return total
	end
end
local dueRooms, brokenRooms = waiting("Due"), waiting("Broken")

-- "24 lunas, 2 menunggu"
local function progress(name, word, pending, pendingWord)
	return function(current)
		local parts = {}
		local total, left = current.stats[name] or 0, pending(current)
		if total > 0 then
			table.insert(parts, ("%d %s"):format(total, T(word)))
		end
		if left > 0 then
			table.insert(parts, ("%d %s"):format(left, T(pendingWord)))
		end
		return table.concat(parts, ", ")
	end
end

local function duration(seconds)
	local minutes = math.floor(seconds / 60 + 0.5)
	if seconds < 60 then
		return T("%d detik"):format(seconds)
	elseif minutes < 60 then
		return T("%d menit"):format(minutes)
	end
	return T("%d jam %d menit"):format(minutes // 60, minutes % 60)
end

-- "35 dari 74 terisi, maksimal 216"
local function occupancy(current)
	local total, filled = 0, 0
	for _, room in current.state and current.state.Rooms or {} do
		total += 1
		if room.Tenant then
			filled += 1
		end
	end
	return total > 0 and T("%d dari %d terisi, maksimal 216"):format(filled, total) or T("tekan Mulai dulu")
end

local tenants = addTab("Penghuni")
addToggle(tenants, "Periksa calon penghuni", "tenants", function(current)
	local accepted, rejected = current.stats.accepted or 0, current.stats.rejected or 0
	return accepted + rejected > 0 and T("%d diterima, %d ditolak"):format(accepted, rejected) or ""
end)
addToggle(tenants, "Tagih sewa", "collect", progress("paid", "lunas", dueRooms, "menunggu"))
addToggle(tenants, "Ingatkan yang beralasan", "remind", done("reminded", "terkirim"))
addToggle(tenants, "Usir penolak bayar", "evict", done("evicted", "keluar"))
addReading(addRow(tenants, "Kamar", 42), 0, occupancy).TextColor3 = C.Bone
addReading(addRow(tenants, "Kosong paling lama", 42), 0, function(current)
	if not current.state then
		return T("tekan Mulai dulu")
	end
	local vacant = current.vacant
	return vacant and T("kamar %d, %s"):format(vacant.room, duration(vacant.seconds)) or T("penuh")
end).TextColor3 = C.Bone
addReading(addRow(tenants, "Pemasukan per jam", 42, true), 0, function(current)
	if current.rate then
		return rupiah(current.rate)
	end
	return T(current.running and "menghitung" or "tekan Mulai dulu")
end).TextColor3 = C.Bone

local kost = addTab("Kost")
addToggle(kost, "Perbaiki kamar", "repair", progress("repaired", "beres", brokenRooms, "rusak"))
addToggle(kost, "Ambil sampah", "clean", done("cleaned", "terambil"))
addToggle(kost, "Buang sampah kamar", "bins", done("bags", "kantong"))
addToggle(kost, "Antar paket", "packages", done("delivered", "diantar"))
addToggle(kost, "Ajak tamu keliling", "tour", done("toured", "tamu"))
addToggle(kost, "Tangkap maling", "catch", done("caught", "tertangkap"))
addToggle(kost, "Jalan sendiri ke maling", "chase")
addToggle(kost, "Gelar pesta di taman", "party", done("parties", "pesta"), true)

local shop = addTab("Belanja")
addReading(addRow(shop, "Uang sekarang", 42), 0, function(current)
	return current.state and rupiah(current.state.Cash) or T("tekan Mulai dulu")
end).TextColor3 = C.Bone
addReading(addRow(shop, "Tabungan kamar", 42), 0, function(current)
	if not current.goal then
		return T("tidak menabung")
	end
	return T("%s dari %s"):format(rupiah(auto.CFG.savings), rupiah(current.goal))
end).TextColor3 = C.Bone
addReading(addRow(shop, "Kamar berikutnya", 42), 0, function(current)
	if not current.goal then
		return T("tidak menabung")
	end
	return current.goalSeconds and T("sekitar %s"):format(duration(current.goalSeconds)) or T("menghitung")
end).TextColor3 = C.Bone
addToggle(shop, "Upgrade kamar terisi", "upgrade", done("upgraded", "dibeli"))
addToggle(shop, "Upgrade fasilitas kost", "estate", done("estate", "dibeli"))
addToggle(shop, "Rekrut karyawan", "staff", done("hired", "direkrut"))
addToggle(shop, "Tambah kamar dan petak", "build", done("built", "dibangun"))
addSlider(shop, "Pemasukan untuk tabungan kamar", "buildShare", 0, 100, 5, function(value)
	return ("%d%%"):format(value)
end)
addSlider(shop, "Sisakan uang", "upgradeReserve", 0, 500000000, 1000000, rupiah)
addSlider(shop, "Batas belanja per sesi", "spendLimit", 0, 1000000000, 5000000, function(value)
	return value > 0 and rupiah(value) or T("Tanpa batas")
end)
addSlider(shop, "Batas gaji per bulan", "salaryLimit", 0, 10000000, 100000, rupiah)
addSlider(shop, "Balik modal paling lama", "maxPayback", 1, 60, 1, function(value)
	return T("%d kali sewa"):format(value)
end)
addSlider(shop, "Bangun jika kamar kosong maks.", "maxVacant", 0, 50, 1, function(value)
	return T("%d kamar"):format(value)
end, true)

local notes = addTab("Catatan")
local logText = text({
	Name = "Log",
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	FontFace = MONO,
	LineHeight = 1.25,
	RichText = true,
	TextColor3 = C.Bone,
	TextSize = 13,
	TextTruncate = Enum.TextTruncate.None,
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Top,
	Parent = notes,
})
localize(logText, "Belum ada catatan.")
new("UIPadding", { PaddingTop = UDim.new(0, 12), Parent = logText })

local settings = addTab("Setelan")
addToggle(settings, "Anti AFK", "antiAfk", done("awake", "kali dicegah"))
addToggle(settings, "Langsung jalan saat dibuka", "autoStart")
addSlider(settings, "Jeda antar putaran", "loopDelay", 0.5, 10, 0.5, function(value)
	return T("%.1f detik"):format(value)
end)

local languageRow = addRow(settings, "Bahasa", 42, not KEYBOARD)
local setLanguage -- diisi setelah semua halaman ada
local languageButtons = {}
for i, choice in { { "id", "Indonesia" }, { "en", "English" } } do
	local button = new("TextButton", {
		Name = choice[2],
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, (i - 2) * 94, 0.5, 0),
		Size = UDim2.fromOffset(90, TOUCH and 34 or 26),
		FontFace = STRONG,
		Text = choice[2],
		TextSize = 15,
		Parent = languageRow,
	}, { corner(4) })
	languageButtons[choice[1]] = button
	connect(button.Activated, function()
		setLanguage(choice[1])
	end)
end
table.insert(redraws, function()
	for code, button in languageButtons do
		local selected = auto.CFG.language == code
		tween(button, {
			BackgroundColor3 = selected and C.Mustard or C.Dark,
			TextColor3 = selected and C.Dark or C.Bone,
		})
	end
end)
redraws[#redraws]()

local keyRow = addRow(settings, "Tombol buka tutup", 42, true)
keyRow.Visible = KEYBOARD
local rebinding = false
local keyButton = new("TextButton", {
	Name = "Button",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.fromScale(1, 0.5),
	Size = UDim2.fromOffset(132, 26),
	BackgroundColor3 = C.Dark,
	FontFace = STRONG,
	Text = menuKey.Name,
	TextColor3 = C.Bone,
	TextSize = 15,
	Parent = keyRow,
}, { corner(4) })
hover(keyButton, keyButton, C.Dark, C.Line)
connect(keyButton.Activated, function()
	rebinding = true
	keyButton.Text = T("Tekan tombol")
end)

openTab("Penghuni")

---------------------------------------------------------------- perilaku jendela

local hub = {}
local closed = false
local minimized = false
local fullHeight = window.Size.Y.Offset
local startedAt = 0

local shownRunning -- keadaan yang sedang ditampilkan tombol utama
local function drawStatus(current)
	local running = current.running
	masterButton.Text = T(running and "Stop" or "Mulai")
	if running ~= shownRunning then
		shownRunning = running
		tween(masterButton, {
			BackgroundColor3 = running and C.Off or C.Mustard,
			TextColor3 = running and C.Bone or C.Dark,
		})
	end
	local income = current.stats.income or 0
	if running then
		local seconds = math.floor(os.clock() - startedAt)
		statusLine.Text = T("Jalan %02d:%02d, %s masuk"):format(seconds // 60, seconds % 60, rupiah(income))
	else
		statusLine.Text = income > 0 and T("Berhenti, %s masuk"):format(rupiah(income)) or T("Belum jalan")
	end
end

-- Tombol utama sedikit mengecil selama ditekan.
local masterScale = new("UIScale", { Parent = masterButton })
track(masterButton, function()
	tween(masterScale, { Scale = 0.95 }, 0.1)
end, function() end, function()
	tween(masterScale, { Scale = 1 }, 0.2)
end)

local function begin()
	startedAt = os.clock()
	auto.start()
end
connect(masterButton.Activated, function()
	if auto.status().running then
		auto.stop()
	else
		begin()
	end
	drawStatus(auto.status())
end)

local grip = new("TextButton", {
	Name = "Resize",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.fromScale(1, 1),
	Size = TOUCH and UDim2.fromOffset(34, 34) or UDim2.fromOffset(20, 20),
	BackgroundTransparency = 1,
	Text = "",
	ZIndex = 5,
	Parent = window,
})
for _, spot in { { 12, 4 }, { 12, 12 }, { 4, 12 } } do
	new("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, spot[1] - 17, 1, spot[2] - 17),
		Size = UDim2.fromOffset(3, 3),
		BackgroundColor3 = C.Dim,
		Parent = grip,
	})
end

-- home: tempat jendela seharusnya berada. Animasi dan geseran selalu menuju ke sini.
local home = window.Position
local shown = true
local moving -- tween posisi yang sedang berjalan
local dragging, following = false, false

local function moveTo(position, seconds, direction)
	if moving then
		moving:Cancel()
	end
	following = false
	moving = tween(window, { Position = position }, seconds, direction)
	return moving
end

local function belowScreen()
	return UDim2.new(home.X.Scale, home.X.Offset, 0, gui.AbsoluteSize.Y + window.AbsoluteSize.Y / 2 + 12)
end

local function setShown(value)
	shown = value
	if shown then
		window.Visible = true
		moveTo(home, 0.4)
		return
	end
	moveTo(belowScreen(), 0.25, Enum.EasingDirection.In).Completed:Once(function()
		if not shown then
			window.Visible = false
		end
	end)
end

connect(minimizeButton.Activated, function()
	minimized = not minimized
	local small = TITLE_HEIGHT + STATUS_HEIGHT
	local change = minimized and small - fullHeight or fullHeight - small
	-- Jendela berjangkar di tengah; geser supaya bilah judul tetap di tempatnya.
	home += UDim2.fromOffset(0, change * scale.Scale / 2)
	body.Visible = true
	grip.Visible = not minimized
	restoreBar.Visible = minimized
	moveTo(home, 0.3)
	tween(window, { Size = UDim2.fromOffset(window.Size.X.Offset, minimized and small or fullHeight) }, 0.3).Completed:Once(function()
		body.Visible = not minimized
	end)
end)

local dragStart, dragOrigin
track(header, function(position)
	if moving then
		moving:Cancel()
	end
	dragStart, dragOrigin = position, window.AbsolutePosition + window.AbsoluteSize / 2
	home = UDim2.fromOffset(dragOrigin.X, dragOrigin.Y)
	window.Position = home
	dragging, following = true, true
end, function(position)
	local screen = gui.AbsoluteSize
	local delta = position - dragStart
	home = UDim2.fromOffset(
		math.clamp(dragOrigin.X + delta.X, 0, screen.X),
		math.clamp(dragOrigin.Y + delta.Y, 20, screen.Y)
	)
end, function()
	dragging = false
end)
connect(RunService.RenderStepped, function(delta)
	if not following then
		return
	end
	local gap = Vector2.new(home.X.Offset - window.Position.X.Offset, home.Y.Offset - window.Position.Y.Offset)
	if MOTION == 0 or gap.Magnitude < 1 then
		window.Position = home
		following = dragging
	else
		window.Position = window.Position:Lerp(home, 1 - math.exp(-delta * 30))
	end
end)

local sizeStart, sizeOrigin, centerOrigin
track(grip, function(position)
	if moving then
		moving:Cancel()
	end
	following = false
	sizeStart = position
	sizeOrigin = Vector2.new(window.Size.X.Offset, window.Size.Y.Offset)
	centerOrigin = window.AbsolutePosition + window.AbsoluteSize / 2
end, function(position)
	local delta = position - sizeStart
	local width = math.clamp(sizeOrigin.X + delta.X / scale.Scale, MIN_SIZE.X, MAX_SIZE.X)
	local height = math.clamp(sizeOrigin.Y + delta.Y / scale.Scale, MIN_SIZE.Y, MAX_SIZE.Y)
	fullHeight = height
	window.Size = UDim2.fromOffset(width, height)
	home = UDim2.fromOffset(
		centerOrigin.X + (width - sizeOrigin.X) * scale.Scale / 2,
		centerOrigin.Y + (height - sizeOrigin.Y) * scale.Scale / 2
	)
	window.Position = home
end, fitScreen)

-- Tanpa keyboard, tombol bulat ini satu-satunya cara membuka lagi hub yang disembunyikan.
local function toggleWindow()
	setShown(not shown)
end
if TOUCH then
	local opener = new("TextButton", {
		Name = "Opener",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 36, 0.32, 0),
		Size = UDim2.fromOffset(46, 46),
		BackgroundColor3 = C.Base,
		Text = "",
		ZIndex = 10,
		Parent = gui,
	}, {
		corner(23),
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(24, 24),
			BackgroundTransparency = 1,
		}, {
			corner(12),
			new("UIStroke", { Color = C.Bone, Thickness = 2 }),
			new("Frame", {
				Position = UDim2.fromOffset(11, 5),
				Size = UDim2.fromOffset(8, 8),
				BackgroundColor3 = C.Mustard,
			}, { corner(4) }),
		}),
	})
	local from, origin, moved
	track(opener, function(position)
		from, origin, moved = position, opener.AbsolutePosition + opener.AbsoluteSize / 2 - gui.AbsolutePosition, false
	end, function(position)
		local delta = position - from
		moved = moved or math.abs(delta.X) + math.abs(delta.Y) > 10
		if moved then
			opener.Position = UDim2.fromOffset(
				math.clamp(origin.X + delta.X, 24, gui.AbsoluteSize.X - 24),
				math.clamp(origin.Y + delta.Y, 24, gui.AbsoluteSize.Y - 24)
			)
		end
	end, function()
		if not moved then
			toggleWindow()
		end
	end)
end

connect(UserInputService.InputBegan, function(input, processed)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	if rebinding then
		rebinding = false
		if input.KeyCode ~= Enum.KeyCode.Escape and input.KeyCode ~= Enum.KeyCode.Unknown then
			menuKey = input.KeyCode
			saveConfig()
		end
		keyButton.Text = menuKey.Name
	elseif input.KeyCode == menuKey and not processed then
		toggleWindow()
	end
end)

function hub.close()
	if closed then
		return
	end
	closed = true
	auto.stop()
	saveConfig()
	for _, connection in connections do
		connection:Disconnect()
	end
	if env.DeadzoneHub == hub then
		env.DeadzoneHub = nil
	end
	gui.Name = "DeadzoneHubClosing" -- hub baru boleh dibuka selagi yang lama meluncur keluar
	setShown(false)
	task.delay(0.3, gui.Destroy, gui)
end
connect(closeButton.Activated, hub.close)

local function drawLog()
	local lines = auto.logs()
	if #lines == 0 then
		activityLine.Text = T("Pilih yang mau dijalankan, lalu tekan Mulai")
		return
	end
	activityLine.Text = lines[#lines]:sub(10) -- tanpa jam "HH:MM:SS "
	if opened ~= "Catatan" then
		return -- 60 baris teks kaya terlalu berat untuk digambar ulang saat tidak terlihat
	end
	local shown = {}
	for i = #lines, math.max(1, #lines - 59), -1 do
		local clock, message = lines[i]:sub(1, 8), lines[i]:sub(10)
		message = message:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
		if message:find("^gagal") or message:find("^failed") or message:find("^ERROR") then
			message = ('<font color="#%s">%s</font>'):format(C.Rust:ToHex(), message)
		end
		table.insert(shown, ('<font color="#%s">%s</font>  %s'):format(C.Dim:ToHex(), clock, message))
	end
	logText.Text = table.concat(shown, "\n")
end

onTabOpened.Catatan = drawLog

function setLanguage(code)
	auto.CFG.language = code
	saveConfig()
	for _, draw in redraws do
		draw()
	end
	local current = auto.status()
	drawStatus(current)
	drawLog()
	for _, read in readers do
		read(current)
	end
end

task.spawn(function()
	local seen = -1
	local savedSavings, savedAt = auto.CFG.savings, os.clock()
	while not closed do
		local current = auto.status()
		drawStatus(current)
		for _, read in readers do
			read(current)
		end
		if current.logCount ~= seen then
			seen = current.logCount
			drawLog()
		end
		-- Tabungan ikut disimpan supaya tidak hilang saat keluar dari game.
		if auto.CFG.savings ~= savedSavings and os.clock() - savedAt > 15 then
			savedSavings, savedAt = auto.CFG.savings, os.clock()
			saveConfig()
		end
		task.wait(0.5)
	end
end)

env.DeadzoneHub = hub
window.Position = belowScreen()
setShown(true)
if auto.CFG.autoStart then
	begin()
end
return hub
