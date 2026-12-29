# Mizan

Aplikasi pendamping keseimbangan kerja, kesehatan, dan ibadah harian untuk macOS — menempel di **Notch (Dynamic Island)** sekaligus dapat diakses dari **Menu Bar**.

## Fitur Utama

- **Notch Island + Menu Bar**
  - Otomatis mendeteksi MacBook dengan notch fisik (melebar mulus di kiri & kanan notch) maupun layar tanpa notch (tampil sebagai pil Dynamic Island di bagian atas tengah layar).
  - Hover atau klik pil notch untuk membuka panel; bisa di-**Pin** agar tetap terbuka saat bekerja.
  - Ikon di **Menu Bar** menampilkan jumlah tugas aktif dan timer Pomodoro saat berjalan. Klik kiri untuk toggle, klik kanan untuk pengaturan cepat (termasuk mode *Menu Bar / Taskbar Saja*).
- **Tasks (Ala Google Tasks)**
  - **Multi-list** dengan pilihan warna (default: *My Tasks*, *Work*, *Personal*) + tab **Starred (★)**.
  - **Quick Add** inline (`⌘N` saat panel terbuka) dengan catatan, tanggal jatuh tempo (*Today*, *Tomorrow*, *Date Picker*), dan bintang.
  - **Inline Task Editor**: klik tugas untuk edit judul, tambah catatan, ubah tanggal, kelola **Subtask**, pindah list, atau hapus.
  - **Sorting** (*My order*, *Date*, *Starred first*) dan bagian **Selesai (N)** yang bisa dilipat/dibersihkan.
- **Pomodoro, Minum Air, Berdiri & Pengingat Sholat**
  - **Pomodoro Timer** (tab *Fokus*): siklus Fokus & Istirahat dengan cincin progres, preset `25/5`, `50/10`, `15/3`, tautan ke tugas aktif, proteksi anti-reset saat sesi berjalan, serta hitung mundur langsung di Menu Bar & Notch.
  - **Pengingat Minum Air**: interval berkala (30/45/60/90 mnt), pelacak target gelas harian, dan tombol cepat `+1 Gelas`.
  - **Pengingat Berdiri & Peregangan**: pengingat berkala agar tidak duduk terlalu lama dengan tombol `Sudah Berdiri`.
  - **Jadwal & Pengingat Sholat (Offline Kemenag RI)**: perhitungan astronomi 100% offline untuk 26 kota Indonesia (WIB/WITA/WIT), hitung mundur sholat berikutnya, pengingat sebelum adzan (`Tepat / -5m / -10m / -15m`), serta koreksi manual `-5` s/d `+5` menit.
  - **Notifikasi Banner Mengambang + macOS Notification + Suara Lembut** (bisa diaktifkan/dimatikan di Pengaturan).
- **100% Lokal, Tema & Uninstall Bersih**
  - Pilihan **Tema Gelap, Terang, atau Ikuti Sistem** (tombol cepat di header, Pengaturan, dan Menu Bar).
  - **Mode Tampilan** fleksibel: *Notch + Menu Bar* atau *Menu Bar / Taskbar Saja* (+ opsi ikon di Dock).
  - Data tersimpan otomatis secara offline di `~/Library/Application Support/Mizan/` (dengan migrasi otomatis dari versi sebelumnya).
  - Dilengkapi menu **Reset Data Lokal** dan **Uninstall Mizan** (menghapus aplikasi beserta seluruh data, cache, dan preferensi lokal di Mac).

## Cara Instalasi (Installer `.dmg`)

1. Buka file installer `dist/Mizan-1.0.0.dmg` (klik dua kali di Finder atau jalankan `open dist/Mizan-1.0.0.dmg`).
2. Tarik (**drag & drop**) ikon **Mizan** ke folder **Applications**.
3. Buka **Mizan** dari Applications atau Spotlight.

## Build Ulang dari Source

```bash
# Build .app bundle (termasuk generate AppIcon.icns)
./scripts/build_app.sh

# Build installer .dmg
./scripts/build_dmg.sh
```

## Shortcut Keyboard

- `⌘N`: Fokus langsung ke kolom tambah tugas (*Tambah tugas...*)
- `Esc`: Tutup / lipat kembali Notch Island atau Popover Menu Bar
- `⌘A` / `⌘C` / `⌘V` / `⌘X` / `⌘Z` / `⇧⌘Z`: Select All, Copy, Paste, Cut, Undo, Redo pada semua kolom teks
- `⌘Q`: Keluar aplikasi Mizan
