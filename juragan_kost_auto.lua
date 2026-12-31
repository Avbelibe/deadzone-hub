-- Juragan Kost Simulator - Auto Core (client-side)
-- Daftar action & payload: JURAGAN_KOST_API.md
--
-- Pakai:
--   local auto = loadstring(readfile("juragan_kost_auto.lua"))()
--   auto.start()
--   auto.set("evict", true)   -- ubah toggle saat jalan
--   auto.status()             -- statistik + state terakhir
--   auto.stop()
--
-- Versi dengan menu: deadzone_hub.lua

local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local Workspace = game:GetService("Workspace")
local VirtualUser = game:GetService("VirtualUser")
local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Config = Shared:WaitForChild("Config")
local RoomsCfg = require(Config:WaitForChild("Rooms"))
local Balance = require(Config:WaitForChild("Balance"))
local Applicants = require(Config:WaitForChild("Applicants"))
local Checks = require(Config:WaitForChild("Checks"))
local StaffCfg = require(Config:WaitForChild("Staff"))
local KostLayout = require(Shared:WaitForChild("KostLayout"))
local RoomRules = require(Shared:WaitForChild("RoomRules"))

local M = {}

M.CFG = {
	tenants = true, -- periksa KTP calon penghuni, terima yang jujur, tolak penipu
	collect = true, -- tagih + terima pembayaran kamar yang Due
	repair = true, -- RepairStart -> tunggu -> Repair
	remind = true, -- Remind kalau Collect ditolak (atau kalau collect dimatikan)
	catch = true, -- Catch saat ada maling; server menolak kalau posisi kurang dekat
	chase = true, -- jalan kaki mendekati maling (karakter bergerak sendiri)
	evict = false, -- usir penghuni yang menolak bayar (permanen, jadi default mati)
	clean = true, -- ambil sampah halaman; tidak perlu dekat
	bins = true, -- kosongkan tempat sampah kamar dan buang ke bak besar
	packages = true, -- antar paket dari rak ke kamar
	tour = true, -- ajak tamu keliling dan jelaskan kamarnya
	party = true, -- gelar pesta di petak yang punya Taman Festival
	antiAfk = true, -- cegah Roblox mengeluarkan pemain yang diam
	upgrade = true, -- upgrade kamar terisi, yang paling cepat balik modal dulu
	maxPayback = 45, -- lewati upgrade yang butuh lebih dari sekian kali bayar sewa
	estate = false, -- fasilitas, parkiran, taman, dan area cuci
	staff = false, -- rekrut sampai satu orang per petak untuk tiap jenis karyawan
	salaryLimit = 2500000, -- total gaji paling banyak per bulan game
	build = false, -- tambah kamar, lantai, lalu petak baru, hanya kalau kamar hampir penuh
	buildShare = 50, -- persen pemasukan yang ditabung untuk kamar, sisanya untuk upgrade
	savings = 0, -- isi tabungan kamar, diatur otomatis
	maxVacant = 3, -- "hampir penuh": paling banyak sekian kamar kosong
	upgradeReserve = 3000000, -- sisa uang minimum untuk semua belanja
	spendLimit = 0, -- total belanja per sesi, 0 = tanpa batas
	language = "id", -- bahasa catatan: "id" atau "en"
	autoStart = false, -- hub langsung jalan saat dibuka (dibaca hub dan autoload)
	loopDelay = 1,
	requestGap = 0.15, -- jeda minimum antar request
	timeMargin = 0.3, -- tambahan di atas Balance.MinTime
	remindWait = 15, -- detik menunggu setelah Remind sebelum menagih lagi
	retryBase = 5, -- backoff per kamar/aksi setelah gagal: 5, 10, 20 ... detik
	retryMax = 60,
	debug = true,
}

local LOG_MAX = 200
local BUSY_RETRIES = 25 -- x 0.1 detik
local CATCH_RANGE = 15 -- jangkauan prompt "Tangkap!" di Client.World
local CHASE_TIMEOUT = 90
local BUSY_SCREENS = { "CheckScreen", "PayScreen", "RepairScreen", "Receipt", "Cutscene" }

local generation = 0 -- naik tiap start/stop, supaya loop lama pasti berhenti
local running = false
local state = nil
local changedConnection = nil
local idledConnection = nil
local lastRequest = 0
local retries = {} -- key -> { at, delay }
local remindedAt = {} -- id kamar -> os.clock() saat Remind diterima
local logs = {}
local logCount = 0 -- total baris sejak dimuat, supaya GUI tahu ada log baru
local stats = {}
local spent = 0 -- sejak start() terakhir
local limitLogged = false
local startedAt = nil -- os.clock() saat start(), nil kalau berhenti
local earnings = {} -- { at, amount } dalam RATE_WINDOW terakhir
local vacantSince = {} -- [kamar] = os.clock() saat pertama terlihat kosong
local brokenSince = {} -- [kamar] = kapan mulai rusak
local held = 0 -- uang tabungan kamar yang tidak boleh dipakai upgrade
local goal = nil -- harga bangunan yang sedang ditabung

---------------------------------------------------------------- logging

-- Catatan disimpan sebagai pesan { templat, ... } dan baru diterjemahkan saat dibaca,
-- jadi mengganti bahasa juga mengubah catatan lama. Nama barang tetap seperti di game.
local ENGLISH = {
	["snapshot pertama bukan Full; kamar terisi bertahap dari update server"] = "first snapshot was partial; rooms fill in from server updates",
	["gagal %s: %s (coba lagi %s dtk)"] = "failed (%s): %s (retry in %s s)",
	["ditolak server"] = "refused by server",
	["respons tanpa Payment"] = "reply had no Payment",
	["pembayaran %s ditolak"] = "%s payment refused",
	["kartu tidak dikenal (%s)"] = "unknown card (%s)",
	["ingatkan kamar %s"] = "remind room %s",
	["tagih kamar %s"] = "collect from room %s",
	["perbaiki kamar %s"] = "repair room %s",
	["usir kamar %s"] = "evict room %s",
	["periksa %s"] = "check %s",
	["kamar %s diingatkan"] = "room %s reminded",
	['kamar %s menunda, %s: "%s"'] = 'room %s stalled, %s: "%s"',
	["kamar %s bayar %s lewat %s"] = "room %s paid %s by %s",
	["kamar %s bayar %s lewat %s, termasuk titipan dan denda %s"] = "room %s paid %s by %s, including parcels and fines %s",
	["Tunai"] = "cash",
	["Kartu"] = "card",
	["kamar %s diperbaiki (%s), tip %s"] = "room %s repaired (%s), tip %s",
	["kamar %s diusir: %s"] = "room %s evicted: %s",
	["maling tertangkap, hadiah %s"] = "thief caught, reward %s",
	["mengejar maling"] = "chasing the thief",
	["maling lolos atau sudah ditangkap satpam"] = "thief escaped or the guard got them",
	["maling lolos atau sudah ditangkap satpam (terdekat %s stud)"] = "thief escaped or the guard got them (closest %s studs)",
	["%s diterima, kamar %s"] = "%s accepted, room %s",
	["%s diterima, tapi tidak ada kamar yang cocok"] = "%s accepted, but no room fits",
	["%s ditolak: %s"] = "%s rejected: %s",
	["gagal menilai %s: %s"] = "failed to judge %s: %s",
	["batas belanja sesi hampir tercapai: %s dari %s"] = "session spending limit almost reached: %s of %s",
	["kamar %s dapat %s"] = "room %s got %s",
	["pasang %s"] = "install %s",
	["parkiran petak %s naik tingkat"] = "upgrade parking, lot %s",
	["taman petak %s naik tingkat"] = "upgrade garden, lot %s",
	["area cuci petak %s naik tingkat"] = "upgrade laundry, lot %s",
	["bangun kamar di petak %s"] = "build a room in lot %s",
	["bangun lantai %s petak %s"] = "build floor %s of lot %s",
	["beli petak %s"] = "buy lot %s",
	["pesta di petak %s, %s orang, %s"] = "party in lot %s, %s guests, %s",
	["%s kantong sampah kamar dibuang: %s"] = "%s bags of room trash dumped: %s",
	["buang sampah kamar"] = "dump room trash",
	["paket kamar %s diantar: %s"] = "package for room %s delivered: %s",
	["antar paket kamar %s"] = "deliver package to room %s",
	["tamu %s diajak keliling: %s"] = "%s shown around: %s",
	["ajak %s keliling"] = "show %s around",
	["rekrut %s"] = "hire %s",
	["menunggu kamu memilih save"] = "waiting for you to pick a save",
	["mulai"] = "started",
	["berhenti"] = "stopped",
	-- daftar tanda KTP
	["foto"] = "photo",
	["masa berlaku"] = "expiry date",
	["lambang"] = "emblem",
	["judul kartu"] = "card title",
	["kode nomor"] = "number code",
	["sinar uv"] = "UV light",
	["cerita"] = "story",
}

local function render(message)
	if type(message) ~= "table" then
		return tostring(message)
	end
	local parts = {}
	for i = 2, #message do
		parts[i - 1] = render(message[i])
	end
	if message.list then
		return table.concat(parts, ", ")
	end
	local template = message[1]
	if M.CFG.language == "en" then
		template = ENGLISH[template] or template
	end
	return #parts > 0 and template:format(table.unpack(parts)) or template
end

local function log(template, ...)
	local message = { template, ... }
	table.insert(logs, { clock = os.date("%H:%M:%S"), message = message })
	logCount += 1
	if #logs > LOG_MAX then
		table.remove(logs, 1)
	end
	if M.CFG.debug then
		print("[KOST-AUTO]", render(message))
	end
end

local function rupiah(value)
	local digits = tostring(math.floor(math.abs(value)))
	local grouped = digits:reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", "")
	return (value < 0 and "-Rp" or "Rp") .. grouped
end
M.rupiah = rupiah

local function count(key, amount)
	stats[key] = (stats[key] or 0) + (amount or 1)
end

local RATE_WINDOW = 600

local function earn(amount)
	count("income", amount)
	table.insert(earnings, { at = os.clock(), amount = amount })
	if M.CFG.build then
		M.CFG.savings += math.floor(amount * M.CFG.buildShare / 100)
	end
end

---------------------------------------------------------------- state

-- Server mengirim Rooms/Lots sebagai array ber-Id. Snapshot tanpa Full hanya
-- berisi kamar yang berubah, jadi harus digabung (sama seperti Client.Main.apply).
local function applySnapshot(snap)
	if type(snap) ~= "table" then
		return
	end
	if not state and not snap.Full then
		log("snapshot pertama bukan Full; kamar terisi bertahap dari update server")
	end
	local rooms = {}
	if state and not snap.Full then
		rooms = state.Rooms
	end
	for _, room in snap.Rooms or {} do
		rooms[room.Id] = room
	end
	-- Salin: tabel dari Changed tidak boleh diubah di tempat.
	local merged = table.clone(snap)
	merged.Rooms = rooms
	local now = os.clock()
	for id, room in rooms do
		vacantSince[id] = not room.Tenant and (vacantSince[id] or now) or nil
		brokenSince[id] = room.Tenant and room.Tenant.Broken and (brokenSince[id] or now) or nil
	end
	merged.Lots = {}
	for _, lot in snap.Lots or {} do
		merged.Lots[lot.Id] = lot
	end
	state = merged
end

---------------------------------------------------------------- request

-- Server memproses satu request per pemain. Request yang datang saat server sibuk
-- (misalnya game sendiri sedang mengirim) dijawab nil TANPA snapshot dan tidak
-- diproses, jadi aman diulang. Penolakan sungguhan selalu disertai snapshot.
local inFlight = false

-- return: result (nil kalau ditolak server)
local function req(action, payload)
	while inFlight do
		task.wait()
	end
	inFlight = true
	local ok, result, snap
	for _ = 1, BUSY_RETRIES do
		local gap = M.CFG.requestGap - (os.clock() - lastRequest)
		if gap > 0 then
			task.wait(gap)
		end
		ok, result, snap = pcall(function()
			return Remotes.Request:InvokeServer(action, payload)
		end)
		lastRequest = os.clock()
		if not ok or result ~= nil or snap ~= nil then
			break
		end
		count("busy")
		task.wait(0.1)
	end
	inFlight = false
	if not ok then
		count("errors")
		log("ERROR %s: %s", action, tostring(result))
		return nil
	end
	applySnapshot(snap)
	return result
end

local function ready(key)
	local entry = retries[key]
	return not entry or os.clock() >= entry.at
end

-- subject: pesan { templat, ... } tentang apa yang gagal. nil = tidak dicatat (penolakan yang wajar).
local function failed(key, subject, reason)
	local entry = retries[key]
	local delay = entry and math.min(entry.delay * 2, M.CFG.retryMax) or M.CFG.retryBase
	retries[key] = { at = os.clock() + delay, delay = delay }
	count("refused")
	if subject then
		log("gagal %s: %s (coba lagi %s dtk)", subject, reason or { "ditolak server" }, delay)
	end
end

local function succeeded(key)
	retries[key] = nil
end

local function minTime(kind)
	return (Balance.MinTime[kind] or 2) + M.CFG.timeMargin
end

-- Server menyimpan satu sesi bayar/repair per pemain. Jangan menyela kalau
-- pemain sedang membuka layar itu sendiri.
local function playerBusy()
	local gui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local kost = gui and gui:FindFirstChild("JuraganKost")
	local canvas = kost and kost:FindFirstChild("Canvas")
	if not canvas then
		return false
	end
	for _, name in BUSY_SCREENS do
		if canvas:FindFirstChild(name) then
			return true
		end
	end
	return false
end

-- Layar judul: save dipilih oleh pemain, tidak pernah oleh script.
local waitingLogged = false
local function choosingSave()
	local gui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local kost = gui and gui:FindFirstChild("JuraganKost")
	local canvas = kost and kost:FindFirstChild("Canvas")
	local title = kost and kost:FindFirstChild("Title") or canvas and canvas:FindFirstChild("Title")
	if title and not waitingLogged then
		log("menunggu kamu memilih save")
	end
	waitingLogged = title ~= nil
	return title ~= nil
end

---------------------------------------------------------------- aksi

local function paymentPayload(payment)
	if payment.Method ~= "Tunai" then
		return { Neat = true }
	end
	local rejected = {}
	local genuine = 0
	for i, note in payment.Notes do
		rejected[i] = note.Fake == true
		if not rejected[i] then
			genuine += note.Value
		end
	end
	return { Rejected = rejected, Short = genuine < payment.Amount }
end

local function remindRoom(id)
	local key = "Remind:" .. id
	if not ready(key) then
		return
	end
	if req("Remind", { Room = id }) then
		succeeded(key)
		remindedAt[id] = os.clock()
		count("reminded")
		log("kamar %s diingatkan", id)
	else
		failed(key, { "ingatkan kamar %s", id })
	end
end

local chore -- satu pekerjaan kecil (sampah, paket, tamu); diisi di bagian "pekerjaan kecil"

-- Server menolak Pay yang terlalu cepat. Permintaan lain tidak membatalkan pembayaran,
-- jadi jeda ini dipakai untuk pekerjaan kecil.
local function workUntil(deadline)
	while deadline - os.clock() > 0.5 and chore() do
	end
	task.wait(math.max(0, deadline - os.clock()))
end

-- Lebih mepet dari jeda pembayaran: 1,05 detik sudah terbukti selalu diterima server.
local REPAIR_TIME = Balance.MinTime.Repair + 0.1

local function repairRoom(id)
	local key = "Repair:" .. id
	if not ready(key) then
		return
	end
	local started = req("RepairStart", { Room = id })
	local startedAt = os.clock()
	if not started then
		failed(key, { "perbaiki kamar %s", id })
		return
	end
	workUntil(startedAt + REPAIR_TIME)
	local result = req("Repair")
	if result then
		succeeded(key)
		count("repaired")
		log("kamar %s diperbaiki (%s), tip %s", id, tostring(started.Key), rupiah(result.Tip or 0))
	else
		failed(key, { "perbaiki kamar %s", id })
	end
end

-- Kamar yang paling lama rusak.
local function longestBroken(handled)
	local longest
	for id, since in brokenSince do
		if not (handled and handled[id]) and ready("Repair:" .. id) then
			local best = longest and brokenSince[longest]
			if not longest or since < best or since == best and id < longest then
				longest = id
			end
		end
	end
	return longest
end

-- Untuk jeda wajib pembayaran dan pemeriksaan calon: sekalian perbaiki satu kamar.
-- Perbaikan boleh sedikit melewati jeda; tetap lebih cepat daripada dikerjakan terpisah.
local function repairUntil(deadline)
	local broken = M.CFG.repair and deadline - os.clock() > REPAIR_TIME / 2 and longestBroken()
	if broken then
		repairRoom(broken)
	end
	workUntil(deadline)
end

local function collectRoom(id)
	local key = "Collect:" .. id
	local subject = { "tagih kamar %s", id }
	if not ready(key) then
		return false
	end
	local result = req("Collect", { Room = id })
	local startedAt = os.clock()
	if not result then
		failed(key, subject)
		return false
	end
	if result.Refused then
		failed(key) -- alasan penghuni: bagian dari permainan, bukan kegagalan
		log('kamar %s menunda, %s: "%s"', id, tostring(result.Name), tostring(result.Refused))
		return false
	end
	local payment = result.Payment
	if not payment then
		failed(key, subject, { "respons tanpa Payment" })
		return false
	end

	local payload = paymentPayload(payment)
	repairUntil(startedAt + minTime(payment.Method))
	local receipt
	for _ = 1, 10 do -- sama dengan retry di Client.Main.collect
		receipt = req("Pay", payload)
		if receipt then
			break
		end
		task.wait(0.5)
	end
	if not receipt then
		failed(key, subject, { "pembayaran %s ditolak", { tostring(payment.Method) } })
		return false
	end

	succeeded(key)
	count("paid")
	local detail = type(receipt) == "table" and receipt or {}
	local received = tonumber(detail.Received) or 0
	local extra = tonumber(detail.Debt) or 0 -- "Titipan COD dan denda" di struk: ikut diterima
	earn(received)
	if extra > 0 then
		log("kamar %s bayar %s lewat %s, termasuk titipan dan denda %s", id, rupiah(received), { payment.Method }, rupiah(extra))
	else
		log("kamar %s bayar %s lewat %s", id, rupiah(received), { payment.Method })
	end
	if detail.Month == 1 then
		req("MoveIn", { Room = id }) -- penghuni baru: client asli juga memanggil ini
	end
	return true
end

local function evictRoom(id, tenant)
	local key = "Evict:" .. id
	if not ready(key) then
		return
	end
	local result = req("Evict", { Room = id })
	if result then
		succeeded(key)
		count("evicted")
		log("kamar %s diusir: %s", id, tostring(tenant.Name))
	else
		failed(key, { "usir kamar %s", id })
	end
end

-- Urutan prioritas mengikuti Client.Main.useRoom: Refuse -> Broken -> Due.
-- Selama Reminded, Collect hanya menghasilkan alasan lagi. Tunggu dulu.
local function stalling(id, tenant)
	return tenant.Reminded and not tenant.Refuse and os.clock() - (remindedAt[id] or 0) < M.CFG.remindWait
end

local function handleRoom(id, tenant)
	if tenant.Refuse and tenant.Due then
		if M.CFG.evict then
			evictRoom(id, tenant)
		end
	elseif tenant.Broken then
		if M.CFG.repair then
			repairRoom(id)
		end
	elseif tenant.Due then
		if stalling(id, tenant) then
			return
		end
		local paid = M.CFG.collect and collectRoom(id)
		if not paid and M.CFG.remind then
			-- Collect bisa mengubah status penghuni, jadi baca ulang.
			local room = state.Rooms[id]
			local now = room and room.Tenant
			if now and now.Due and not now.New and not now.Reminded and not now.Refuse then
				remindRoom(id)
			end
		end
	end
end

local function catchThief()
	local result = req("Catch")
	if result then
		count("caught")
		log("maling tertangkap, hadiah %s", rupiah(result.Reward or 0))
	end
	return result ~= nil
end

-- Client.World menaruh prompt "Tangkap!" tepat di posisi maling.
local function thiefPosition()
	local prompts = Workspace:FindFirstChild("KostPrompts")
	if not prompts then
		return nil
	end
	for _, object in prompts:GetDescendants() do
		if object:IsA("ProximityPrompt") and object.ActionText == "Tangkap!" then
			local part = object:FindFirstAncestorWhichIsA("BasePart")
			if part and part.Position.Y > -20 then -- y = -50: posisinya belum diketahui
				return part.Position
			end
		end
	end
	return nil
end

local function walkTowards(humanoid, root, target, seconds)
	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
	local deadline = os.clock() + seconds
	local ok = pcall(path.ComputeAsync, path, root.Position, target)
	local points = ok and path.Status == Enum.PathStatus.Success and path:GetWaypoints() or {}
	if #points < 2 then
		humanoid:MoveTo(target)
		task.wait(seconds)
		return
	end
	for i = 2, #points do
		if points[i].Action == Enum.PathWaypointAction.Jump then
			humanoid.Jump = true
		end
		humanoid:MoveTo(points[i].Position)
		repeat
			task.wait()
			if os.clock() >= deadline then
				return
			end
		until ((root.Position - points[i].Position) * Vector3.new(1, 0, 1)).Magnitude < 2.5
	end
end

local chasing = false
local function chaseThief(isCurrent)
	chasing = true
	log("mengejar maling")
	local deadline = os.clock() + CHASE_TIMEOUT
	local closest = math.huge
	local caught = false
	while isCurrent() and M.CFG.catch and M.CFG.chase and state.Thief and os.clock() < deadline do
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local target = thiefPosition()
		if humanoid and root and target and not playerBusy() then
			local distance = (target - root.Position).Magnitude
			closest = math.min(closest, distance)
			if distance <= CATCH_RANGE and catchThief() then
				caught = true
				break
			end
			walkTowards(humanoid, root, target, 0.7)
		else
			task.wait(0.3)
		end
	end
	if not caught then
		if closest < math.huge then
			log("maling lolos atau sudah ditangkap satpam (terdekat %s stud)", math.floor(closest))
		else
			log("maling lolos atau sudah ditangkap satpam")
		end
	end
	chasing = false
end

-- Dipanggil di sela tiap kamar supaya maling tidak menunggu satu putaran penuh.
local function handleThief(isCurrent)
	if not M.CFG.catch or not state.Thief or chasing then
		return
	end
	if M.CFG.chase and thiefPosition() then
		task.spawn(function()
			local ok, err = pcall(chaseThief, isCurrent)
			if not ok then
				chasing = false
				count("errors")
				log("ERROR kejar maling: %s", tostring(err))
			end
		end)
	else
		catchThief()
	end
end

---------------------------------------------------------------- pekerjaan kecil

-- Server menerima Errand dari jarak berapa pun, jadi karakter tidak perlu berjalan.
-- Tiap fungsi melakukan paling banyak satu langkah dan return true kalau ada yang dikerjakan.
local MAX_BAGS = 3

local function carrying()
	return state.Errands and state.Errands.Carry
end

local function dumpBags(carry)
	KostLayout.use(KostLayout.planOf(state.Lots, state.Facilities.Lift))
	for id, lot in state.Lots do
		if not lot.Sport and KostLayout.gateLot(id) == id then
			local result = req("Errand", { Do = "Dump", Id = id })
			if result then
				succeeded("Dump")
				count("bags", carry.Count)
				log("%s kantong sampah kamar dibuang: %s", carry.Count, tostring(result.Text))
				return
			end
		end
	end
	failed("Dump", { "buang sampah kamar" })
end

local function binChore()
	local carry = carrying()
	if carry and carry.Kind ~= "Trash" then
		return false
	end
	if not carry or carry.Count < MAX_BAGS then
		for _, id in state.Errands and state.Errands.Bins or {} do
			local key = "Bin:" .. id
			if ready(key) then
				if req("Errand", { Do = "Bin", Id = id }) then
					succeeded(key)
				else
					failed(key) -- biasanya sudah diambil petugas
				end
				return true
			end
		end
	end
	if carry and ready("Dump") then
		dumpBags(carry)
		return true
	end
	return false
end

local function packageChore()
	local carry = carrying()
	if carry then
		local key = "Package:" .. tostring(carry.Id)
		if carry.Kind ~= "Package" or not ready(key) then
			return false
		end
		local result = req("Errand", { Do = "Deliver" })
		if result then
			succeeded(key)
			count("delivered")
			log("paket kamar %s diantar: %s", carry.Room, tostring(result.Text))
		else
			failed(key, { "antar paket kamar %s", carry.Room })
		end
		return true
	end
	for _, package in state.Errands and state.Errands.Packages or {} do
		local key = "Package:" .. package.Id
		if package.Free and ready(key) then
			if req("Errand", { Do = "Take", Id = package.Id }) then
				succeeded(key)
			else
				failed(key) -- biasanya sudah diambil resepsionis
			end
			return true
		end
	end
	return false
end

-- Tahap "Wait": jemput di gerbang. Tahap berikutnya: jelaskan kamar yang ditunjuk.
local function tourChore()
	local tour = state.Errands and state.Errands.Tour
	if not tour or carrying() or not ready("Tour") then
		return false
	end
	local result = req("Errand", { Do = "Tour" })
	if not result then
		failed("Tour", tour.Stage ~= "Wait" and { "ajak %s keliling", tostring(tour.Name) } or nil)
	else
		succeeded("Tour")
		-- Satu tamu melihat beberapa kamar; Tour sempat kosong selama ia berjalan ke kamar berikutnya.
		local finished = tour.Stage ~= "Wait" and not tostring(result.Text):find("^Lanjut")
		if finished then
			count("toured")
			log("tamu %s diajak keliling: %s", tostring(tour.Name), tostring(result.Text))
		end
	end
	return true
end

local function yardChore()
	for _, slot in state.Trash or {} do
		local key = "Clean:" .. slot
		if ready(key) then
			if req("Clean", { Slot = slot }) then
				succeeded(key)
				count("cleaned")
			else
				failed(key) -- biasanya sudah diambil petugas
			end
			return true
		end
	end
	return false
end

function chore()
	return M.CFG.tour and tourChore()
		or M.CFG.packages and packageChore()
		or M.CFG.bins and binChore()
		or M.CFG.clean and yardChore()
		or false
end

---------------------------------------------------------------- calon penghuni

local MONTHS = {}
for i, name in {
	"Januari", "Februari", "Maret", "April", "Mei", "Juni",
	"Juli", "Agustus", "September", "Oktober", "November", "Desember",
} do
	MONTHS[name] = i
end

-- "20 Maret 2027" -> 20270320, supaya bisa dibandingkan
local function dateNumber(text)
	local day, month, year = tostring(text):match("^(%d+) (%a+) (%d+)$")
	return day and MONTHS[month] and tonumber(year) * 10000 + MONTHS[month] * 100 + tonumber(day)
end

local function find(list, field, value)
	for _, entry in list do
		if entry[field] == value then
			return entry
		end
	end
	return nil
end

-- Portrait.fill hanya memakai User kalau ada; ciri lain tidak terlihat pemain.
local function samePerson(look, photo)
	if look.User or photo.User then
		return look.User == photo.User
	end
	for _, field in { "Skin", "Hair", "HairColor", "Shirt", "Face", "Glasses" } do
		if look[field] ~= photo[field] then
			return false
		end
	end
	return true
end

local function oddAnswer(job, question, answer)
	if question == "Move" then
		return table.find(Applicants.Move.Odd, answer) ~= nil
	end
	return answer == job[question][2]
end

-- return: tanda yang janggal { [Key] = true }, atau nil + alasan kalau kartu tidak terbaca
local function inspect(applicant, questionsLeft)
	local card = applicant.Card
	local job = find(Applicants.Jobs, "Name", card.Job)
	local city = find(Applicants.Cities, 1, card.City)
	local expiry, today = dateNumber(card.Expiry), dateNumber(applicant.Today)
	if not (job and city and expiry and today) then
		return nil, ("%s, %s, %s"):format(tostring(card.Job), tostring(card.City), tostring(card.Expiry))
	end

	local odd = {
		Foto = not samePerson(applicant.Look, card.Photo),
		Berlaku = expiry < today,
		Lambang = card.Emblem ~= "lambang_asli",
		Judul = card.Title ~= "ktp_dasar",
		Kode = card.Number:sub(1, 3) ~= city[2],
		UV = card.UV ~= "ktp_uv_asli",
		Cerita = false,
	}
	local level = state.Level or 1
	if level >= find(Checks, "Key", "Cerita").Level then
		for i = 1, math.min(questionsLeft or 0, #Applicants.Questions) do
			local question = Applicants.Questions[i].Key
			local reply = req("Ask", { Key = question })
			if reply and oddAnswer(job, question, reply.Answer) then
				odd.Cerita = true
			end
		end
	end

	-- Hanya tanda yang sudah terbuka di level pemain, sama seperti layar aslinya.
	local marks = {}
	for _, check in Checks do
		if check.Level <= level and odd[check.Key] then
			marks[check.Key] = true
		end
	end
	return marks
end

local function meetApplicant()
	local key = "Applicant"
	if not state.Waiting or not ready(key) then
		return
	end
	local meeting = req("Next")
	local startedAt = os.clock()
	if not meeting then
		failed(key) -- biasanya sudah dilayani resepsionis
		return
	end
	local name = tostring(meeting.Applicant.Card.Name)
	local marks, unreadable = inspect(meeting.Applicant, meeting.QuestionsLeft)
	if not marks then
		failed(key, { "periksa %s", name }, { "kartu tidak dikenal (%s)", unreadable })
		return
	end
	repairUntil(startedAt + minTime("Check"))

	local accept = next(marks) == nil
	local result = req("Decide", { Accept = accept, Marks = marks })
	if not result then
		failed(key) -- calon pergi atau diambil resepsionis saat diperiksa
		count("missed")
		return
	end
	succeeded(key)
	if accept then
		count(result.Room and "accepted" or "unplaced")
		if result.Room then
			log("%s diterima, kamar %s", name, result.Room)
		else
			log("%s diterima, tapi tidak ada kamar yang cocok", name)
		end
	else
		count("rejected")
		local reasons = { "", list = true }
		for _, check in Checks do
			if marks[check.Key] then
				table.insert(reasons, { check.Label:lower() })
			end
		end
		log("%s ditolak: %s", name, reasons)
	end
	for _, row in result.Rows or {} do
		if not row.Good then
			count("misjudged")
			log("gagal menilai %s: %s", name, tostring(row.Text))
		end
	end
	if accept and result.Room and M.CFG.collect then
		collectRoom(result.Room)
	end
end

---------------------------------------------------------------- belanja

local function withinLimit(cost)
	if M.CFG.spendLimit == 0 or spent + cost <= M.CFG.spendLimit then
		return true
	end
	if not limitLogged then
		limitLogged = true
		log("batas belanja sesi hampir tercapai: %s dari %s", rupiah(spent), rupiah(M.CFG.spendLimit))
	end
	return false
end

local function affordable(cost)
	return state.Cash - held - cost >= M.CFG.upgradeReserve and withinLimit(cost)
end

-- offer: { key, action, payload, cost, text, stat }
local function buy(offer)
	if req(offer.action, offer.payload) then
		succeeded(offer.key)
		spent += offer.cost
		count(offer.stat)
		log("%s, %s", offer.text, rupiah(offer.cost))
		return true
	end
	failed(offer.key, offer.text)
	return false
end

-- Sewa di atas anggaran calon terkaya membuat kamar tidak bisa terisi lagi.
local rentCeiling = 0
for _, job in Applicants.Jobs do
	rentCeiling = math.max(rentCeiling, job.Budget)
end

local function roomOffer()
	local working = {}
	for _, id in state.Works or {} do
		working[id] = true
	end
	local best
	for id, room in state.Rooms do
		if room.Tenant and room.Items and not working[id] then
			local rent = RoomRules.rent(room.Items)
			for _, item in RoomsCfg.Items do
				local owned = room.Items[item.Key] or 0
				local level = item.Levels[owned + 1]
				local gain = level and level.Rent - (owned > 0 and item.Levels[owned].Rent or 0)
				local key = ("Upgrade:%d:%s"):format(id, item.Key)
				if level and gain > 0 and rent + gain <= rentCeiling and ready(key) then
					local payback = level.Cost / gain
					local better = not best or payback < best.payback
						or (payback == best.payback and level.Cost < best.cost)
					if better and payback <= M.CFG.maxPayback and affordable(level.Cost) then
						best = {
							key = key,
							action = "Upgrade",
							payload = { Room = id, Item = item.Key },
							cost = level.Cost,
							payback = payback,
							text = { "kamar %s dapat %s", id, level.Name },
							stat = "upgraded",
						}
					end
				end
			end
		end
	end
	return best
end

local function kostLots()
	local lots = {}
	for id, lot in state.Lots do
		if not lot.Sport then
			table.insert(lots, id)
		end
	end
	table.sort(lots)
	return lots
end

-- Game menyarankan satu orang tiap petak. Jenis yang sedang diliburkan tidak disentuh.
local function staffOffer()
	local lots = #kostLots()
	local best
	for _, job in StaffCfg do
		local hired = state.Staff and state.Staff[job.Key]
		local total = hired and hired.Count or 0
		local key = "Staff:" .. job.Key
		local cost = math.floor(job.Cost * 1.5 ^ total / 100000 + 0.5) * 100000 -- sama dengan KostPanel.drawStaff
		if (not hired or hired.On)
			and total < lots
			and (state.Salary or 0) + job.Salary <= M.CFG.salaryLimit
			and ready(key)
			and (not best or cost < best.cost)
			and affordable(cost)
		then
			best = {
				key = key,
				action = "Staff",
				payload = { Key = job.Key, Hire = true },
				cost = cost,
				text = { "rekrut %s", job.Label },
				stat = "hired",
			}
		end
	end
	return best
end

local function estateOffer()
	local best
	local function consider(offer)
		if ready(offer.key) and (not best or offer.cost < best.cost) and affordable(offer.cost) then
			offer.stat = "estate"
			best = offer
		end
	end
	local lots = kostLots()
	local tallest = 0
	for _, id in lots do
		tallest = math.max(tallest, state.Lots[id].Floors)
	end
	for _, facility in RoomsCfg.Facilities do
		if not state.Facilities[facility.Key] and (facility.Key ~= "Lift" or tallest >= 2) then
			consider({
				key = "Facility:" .. facility.Key,
				action = "Facility",
				payload = { Key = facility.Key },
				cost = facility.Cost,
				text = { "pasang %s", facility.Label },
			})
		end
	end
	-- Parkiran dan area cuci dipakai bersama petak yang menyatu (lihat KostPanel.drawLots).
	KostLayout.use(KostLayout.planOf(state.Lots, state.Facilities.Lift))
	for _, id in lots do
		for action, info in {
			Parking = { "parkiran petak %s naik tingkat", RoomsCfg.Parking, state.Lots[KostLayout.frontLot(id)].Parking },
			Garden = { "taman petak %s naik tingkat", RoomsCfg.Garden, state.Lots[id].Garden },
			Laundry = { "area cuci petak %s naik tingkat", RoomsCfg.Laundry, state.Lots[KostLayout.serviceLot(id)].Laundry },
		} do
			local nextLevel = info[2][(info[3] or 0) + 1]
			if nextLevel then
				consider({
					key = action .. ":" .. id,
					action = action,
					payload = { Lot = id },
					cost = nextLevel.Cost,
					text = { info[1], KostLayout.LotNames[id] },
				})
			end
		end
	end
	return best
end

local function vacantRooms()
	local total = 0
	for _, room in state.Rooms do
		if not room.Tenant then
			total += 1
		end
	end
	return total
end

-- Bangunan termurah berikutnya, walau uangnya belum cukup.
local function buildTarget()
	if vacantRooms() > M.CFG.maxVacant then
		return nil
	end
	KostLayout.use(KostLayout.planOf(state.Lots, state.Facilities.Lift))
	local growing = false -- masih ada kamar atau lantai yang bisa dibangun
	local best
	local function consider(offer)
		if ready(offer.key) and (not best or offer.cost < best.cost) and withinLimit(offer.cost) then
			offer.stat = "built"
			best = offer
		end
	end
	for _, id in kostLots() do
		local floors = state.Lots[id].Floors
		if RoomRules.nextRoom(state.Rooms, state.Lots, id) then
			consider({
				key = "Open:" .. id,
				action = "Open",
				payload = { Lot = id },
				cost = RoomRules.roomCost(RoomRules.count(state.Rooms) + 1),
				text = { "bangun kamar di petak %s", KostLayout.LotNames[id] },
			})
			growing = true
		elseif floors < 3 then
			consider({
				key = "Floor:" .. id,
				action = "Floor",
				payload = { Lot = id },
				cost = RoomRules.floorCost(id, floors + 1),
				text = { "bangun lantai %s petak %s", floors + 1, KostLayout.LotNames[id] },
			})
			growing = true
		end
	end
	-- Petak baru hanya setelah semua petak penuh (maksimal 9 petak x 24 kamar = 216).
	-- Server mensyaratkan tiap petak selesai 90% dan petak baru bersebelahan.
	if growing or RoomRules.unfinished(state.Rooms, state.Lots, state.Facilities) then
		return best
	end
	local lotCost = RoomRules.lotCost(RoomRules.count(state.Lots))
	for id = 1, KostLayout.LotCount do
		if lotCost and not state.Lots[id] then
			for owned, lot in state.Lots do
				if not lot.Sport and KostLayout.adjacent(owned, id) then
					consider({
						key = "BuyLot:" .. id,
						action = "BuyLot",
						payload = { Lot = id }, -- tanpa Use = kamar kost
						cost = lotCost,
						text = { "beli petak %s", KostLayout.LotNames[id] },
					})
					break
				end
			end
		end
	end
	return best
end

local function build(target)
	local bought = buy(target)
	if bought then
		M.CFG.savings = math.max(0, M.CFG.savings - target.cost)
	end
	return bought
end

-- Satu pembelian tiap kali dipanggil; return true kalau ada yang dibeli. Kamar dibeli begitu tabungannya cukup;
-- uang di luar tabungan dipakai upgrade, mulai dari yang paling cepat balik modal.
local function shop()
	local target = M.CFG.build and buildTarget()
	goal, held = nil, 0
	if target then
		goal = target.cost
		held = math.clamp(M.CFG.savings, 0, math.max(0, math.min(target.cost, state.Cash - M.CFG.upgradeReserve)))
		M.CFG.savings = held
		if held >= target.cost then
			return build(target)
		end
	end
	local offer = M.CFG.staff and staffOffer() or M.CFG.upgrade and roomOffer() or M.CFG.estate and estateOffer()
	if offer then
		return buy(offer)
	elseif target and state.Cash - target.cost >= M.CFG.upgradeReserve then
		return build(target) -- tidak ada upgrade lagi: seluruh uang boleh untuk kamar
	end
	return false
end

local function throwParty()
	for _, id in kostLots() do
		local key = "Party:" .. id
		if state.Lots[id].Garden >= #RoomsCfg.Garden and ready(key) then
			local result = req("Party", { Lot = id })
			if result then
				succeeded(key)
				count("parties")
				earn(result.Money or 0)
				log("pesta di petak %s, %s orang, %s", KostLayout.LotNames[id], result.Guests or 0, rupiah(result.Money or 0))
			else
				failed(key) -- masih cooldown
			end
		end
	end
end

---------------------------------------------------------------- loop

local JOBS_PER_ROUND = 12 -- putaran pendek: kamar yang gagal ditagih cepat dicoba lagi

-- Kamar berikutnya: tagihan bernilai terbesar dulu, lalu kamar rusak.
-- Kamar rusak tetap dapat giliran saat tagihan menumpuk, lewat repairUntil.
local function nextJob(handled)
	local due, dueValue
	for id, room in state.Rooms do
		local tenant = room.Tenant
		if tenant and not handled[id] then
			if tenant.Due and not stalling(id, tenant) then
				local value = room.Bill or 0 -- sewa x jumlah bulan, sudah termasuk potongan
				if not due or value > dueValue or value == dueValue and id < due then
					due, dueValue = id, value
				end
			end
		end
	end
	return due or M.CFG.repair and longestBroken(handled) or nil
end

local function step(isCurrent)
	if choosingSave() or playerBusy() then
		return
	end
	req("State")
	if not state then
		return
	end

	local handled = {} -- tiap kamar paling banyak satu kali per putaran
	for _ = 1, JOBS_PER_ROUND do
		if not isCurrent() or playerBusy() then
			return
		end
		handleThief(isCurrent)
		if M.CFG.tenants then
			meetApplicant()
		end
		-- Dipilih ulang tiap kali, karena tagihan baru bisa muncul saat menunggu server.
		local id = nextJob(handled)
		if not id then
			break
		end
		local tenant = state.Rooms[id].Tenant
		handleRoom(id, tenant)
		local now = state.Rooms[id] and state.Rooms[id].Tenant
		-- Baru selesai diperbaiki dan masih menunggak: tagih di putaran ini juga.
		handled[id] = not (tenant.Broken and now and now.Due and not now.Broken)
		chore() -- supaya tetap jalan walau tidak ada pembayaran yang ditunggu
		shop()
	end
	for _ = 1, 20 do
		if not isCurrent() or not chore() then
			break
		end
	end
	for _ = 1, 10 do
		if not isCurrent() or not shop() then
			break
		end
	end

	if not isCurrent() then
		return
	end
	if M.CFG.party then
		throwParty()
	end
end

function M.start()
	if running then
		return
	end
	running = true
	generation += 1
	local mine = generation
	local function isCurrent()
		return running and generation == mine
	end

	spent = 0
	limitLogged = false
	startedAt = os.clock()
	table.clear(earnings)
	table.clear(vacantSince)
	table.clear(brokenSince)
	changedConnection = Remotes.Changed.OnClientEvent:Connect(applySnapshot)
	-- Roblox memicu Idled setelah 2 menit tanpa input dan mengeluarkan pemain di menit ke-20.
	idledConnection = Players.LocalPlayer.Idled:Connect(function()
		if M.CFG.antiAfk then
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.zero)
			count("awake")
		end
	end)
	task.spawn(function()
		log("mulai")
		while isCurrent() do
			local ok, err = pcall(step, isCurrent)
			if not ok then
				count("errors")
				log("ERROR step: %s", tostring(err))
			end
			task.wait(M.CFG.loopDelay)
		end
		log("berhenti")
	end)
end

function M.stop()
	running = false
	startedAt = nil
	if changedConnection then
		changedConnection:Disconnect()
		changedConnection = nil
	end
	if idledConnection then
		idledConnection:Disconnect()
		idledConnection = nil
	end
end

function M.set(name, value)
	assert(M.CFG[name] ~= nil, "toggle tidak dikenal: " .. tostring(name))
	assert(type(value) == type(M.CFG[name]), "tipe nilai salah untuk " .. name)
	M.CFG[name] = value
	log("set %s %s", name, tostring(value))
end

-- Pemasukan per jam dari 10 menit terakhir; nil di menit pertama karena belum mewakili.
local function hourlyRate()
	local now = os.clock()
	local elapsed = startedAt and now - startedAt or 0
	if elapsed < 60 then
		return nil
	end
	while earnings[1] and now - earnings[1].at > RATE_WINDOW do
		table.remove(earnings, 1)
	end
	local total = 0
	for _, entry in earnings do
		total += entry.amount
	end
	return total / math.min(elapsed, RATE_WINDOW) * 3600
end

-- Detik sampai tabungan kamar cukup, kalau hanya dari tabungan.
local function secondsToGoal(rate)
	local saving = rate and rate * M.CFG.buildShare / 100 / 3600 or 0
	return goal and saving > 0 and math.max(0, goal - M.CFG.savings) / saving or nil
end

local function longestVacant()
	local worst
	for id, since in vacantSince do
		if not worst or since < vacantSince[worst] then
			worst = id
		end
	end
	return worst and { room = worst, seconds = os.clock() - vacantSince[worst] } or nil
end

function M.status()
	local rate = hourlyRate()
	return { running = running, stats = table.clone(stats), state = state, logCount = logCount, spent = spent, goal = goal,
		rate = rate, goalSeconds = secondsToGoal(rate), vacant = longestVacant() }
end

function M.logs()
	local lines = {}
	for i, entry in logs do
		lines[i] = entry.clock .. " " .. render(entry.message)
	end
	return lines
end

return M
