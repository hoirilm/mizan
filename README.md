# Todo

Aplikasi to-do list ringan ala **Google Tasks** untuk macOS yang menempel di **Notch (Dynamic Island)** sekaligus dapat diakses dari **Menu Bar**.

## Fitur Utama

- **Notch Island + Menu Bar**
  - Otomatis mendeteksi MacBook dengan notch fisik (melebar mulus di kiri & kanan notch) maupun layar tanpa notch (tampil sebagai pil Dynamic Island di bagian atas tengah layar).
  - Hover atau klik pil notch untuk membuka daftar tugas; bisa di-**Pin** agar tetap terbuka saat bekerja.
  - Ikon di **Menu Bar** menampilkan jumlah tugas yang belum selesai. Klik kiri untuk toggle, klik kanan untuk pengaturan cepat (termasuk mode *Menu Bar / Taskbar Saja*).
- **Fitur Ala Google Tasks**
  - **Multi-list** dengan pilihan warna (default: *My Tasks*, *Work*, *Personal*) + tab **Starred (★)**.
  - **Quick Add** inline (`⌘N` saat panel terbuka) dengan catatan, tanggal jatuh tempo (*Today*, *Tomorrow*, *Date Picker*), dan bintang.
  - **Inline Task Editor**: klik tugas untuk edit judul, tambah catatan, ubah tanggal, kelola **Subtask**, pindah list, atau hapus.
  - **Sorting** (*My order*, *Date*, *Starred first*) dan bagian **Selesai (N)** yang bisa dilipat/dibersihkan.
- **100% Lokal, Tema & Uninstall Bersih**
  - Pilihan **Tema Gelap, Terang, atau Ikuti Sistem** (tombol cepat di header, Pengaturan, dan Menu Bar).
  - **Mode Tampilan** fleksibel: *Notch + Menu Bar* atau *Menu Bar / Taskbar Saja* (+ opsi ikon di Dock).
  - Data tersimpan otomatis secara offline di `~/Library/Application Support/Todo/tasks.json`.
  - Dilengkapi menu **Reset Data Lokal** dan **Uninstall Todo** (menghapus aplikasi beserta seluruh data, cache, dan preferensi lokal di Mac).

## Cara Instalasi (Installer `.dmg`)

1. Buka file installer `dist/Todo-1.0.0.dmg` (klik dua kali di Finder atau jalankan `open dist/Todo-1.0.0.dmg`).
2. Tarik (**drag & drop**) ikon **Todo** ke folder **Applications**.
3. Buka **Todo** dari Applications atau Spotlight.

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
- `⌘Q`: Keluar aplikasi Todo
