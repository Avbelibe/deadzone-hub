# Juragan Kost — Remote API (client-side notes)

Remote: `ReplicatedStorage.Remotes.Request` (`RemoteFunction` "KostRequest")
Format: `Remotes.Request:InvokeServer(action, payload)` -> `result, snapshot`.

Action yang diketahui (dari save instance client-side):

| Action | Payload | Catatan |
| --- | --- | --- |
| `State` | - | Ambil snapshot state |
| `Collect` | `{ Room = id }` | Mulai tagih; balik `Payment` |
| `Pay` | Tunai: `{ Rejected = {bool...}, Short = bool }`; QR/Kartu: `{ Neat = true }` | Bayar sewa |
| `Remind` | `{ Room = id }` / nil | Ingatkan penghuni |
| `Evict` | `{ Room = id }` | Usir penghuni menolak bayar |
| `RepairStart` | `{ Room = id }` | Mulai perbaikan -> `{ Key }` |
| `Repair` | - | Selesaikan perbaikan |
| `Catch` | - | Tangkap maling |
| `Clean` | `{ Slot = n }` | Bersihkan sampah |
| `Errand` | `{ Do = "Bin"/"Dump"/"Take"/"Deliver"/"Tour", Id = ... }` | Tugas sampah/paket/tour |
| `Upgrade` | `{ Room = id, Item = key }` | Item: Kasur, Lemari, Meja, Pendingin, Mandi, Interior, Eksterior |
| `Facility` | `{ Key = key }` | CCTV, Dapur, Dump, Jemuran, KamarMandi, Laundry, Lift, LiftShaft, Mes, Parkir, Pos, Taman, Wifi |
| `Staff` | `{ Key = key, Hire = true }` / toggle | Kebersihan, Satpam, Penjaga, Tukang, Resepsionis |
| `Theme` | `{ Theme = n }` | Ganti tema |
| `Convert` | `{ Lot = id, Use = "Kost"/sport }` | Ubah petak |
| `BuyLot` | `{ Lot = id, Use = "Kost"/sport }` | Beli petak |
| `Open` / `Floor` / `Balcony` | `{ Lot = id }` | Bangun/expand |
| `Sport` / `SportUp` | `{ Lot = id, ... }` | Lapangan olahraga |
| `Party` | `{ Lot = id }` | Pesta |
| `Announce` | `{ Key = key }` | Kirim pengumuman |
| `Fix` | `{ Room = id }` | Perbaikan instan (gamepass HP) |
| `Next` / `Ask` / `Decide` / `MoveIn` / `Join` | - | Alur calon penghuni / hangout |

Catatan: ini hasil decompile dari save instance client-side; validasi akhir tetap di server.
