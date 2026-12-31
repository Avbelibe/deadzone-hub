# Deadzone Hub — Juragan Kost Simulator

Keyless auto-farm hub untuk **Juragan Kost Simulator** (Roblox, place `80903798759215`).
Dibuat oleh **Avbelibe**. Bahasa Indonesia & English.

> ⚠️ Script ini menggunakan executor (client-side). Pakai akun alt kalau ragu.
> Semua risiko (termasuk risiko ToS Roblox / banned) ditanggung pemakai.

## Fitur

- **Penghuni**: auto tagih sewa (`Collect` + bayar), auto ingatkan, auto usir penolak bayar, periksa calon penghuni
- **Kost**: auto perbaiki kamar rusak, ambil sampah, antar paket, tangkap maling
- **Toko/Upgrade**: auto upgrade kamar (dengan batas modal & tabungan), fasilitas, rekrut karyawan, beli petak
- **Lain-lain**: Anti-AFK, pilih bahasa (ID/EN), tombol buka-tutup (default `RightShift`), setelan tersimpan
- **GUI**: Deadzone Hub (tab Penghuni, Kost, Toko, Setelan, Catatan)

## Cara pakai (loadstring)

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Avbelibe/deadzone-hub/main/deadzone_hub.lua"))()
```

Hub akan otomatis mengambil `juragan_kost_auto.lua` dari GitHub kalau belum ada di folder workspace.

## Autoexec (opsional)

Taruh `deadzone_autoload.lua` di folder autoexec executor, lalu salin juga
`deadzone_hub.lua` dan `juragan_kost_auto.lua` ke folder workspace executor.
Hub akan terbuka otomatis saat masuk game (kalau setelan "Langsung jalan saat dibuka" menyala).

## File

| File | Keterangan |
| --- | --- |
| `deadzone_hub.lua` | GUI hub (menu, setelan, bahasa) |
| `juragan_kost_auto.lua` | Core otomasi (semua action `KostRequest`) |
| `deadzone_autoload.lua` | Autoexec loader untuk masuk game |

## Disclaimer

Bukan produk resmi Roblox atau developer Juragan Kost Simulator. Gunakan dengan bijak.
