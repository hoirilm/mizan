<div align="center">

<img src="docs/logo.png" alt="Mizan Logo" width="112" height="112" />

# Mizan

**Pendamping keseimbangan tugas, fokus, kesehatan, dan ibadah harian — langsung di Notch & Menu Bar macOS.**

[![macOS](https://img.shields.io/badge/macOS-14.0%2B-000000?style=flat-square&logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white)](https://swift.org/)
[![Architecture](https://img.shields.io/badge/Apple_Silicon-arm64-0F766E?style=flat-square)](https://github.com/hoirilm/mizan)
[![Offline](https://img.shields.io/badge/100%25_Offline-Privasi_Lokal-1A73E8?style=flat-square)](#-privasi--penyimpanan-lokal)
[![License](https://img.shields.io/badge/Lisensi-MIT-F59E0B?style=flat-square)](LICENSE)

[Fitur Utama](#-fitur-utama) · [Tangkapan Layar](#-tangkapan-layar) · [Instalasi](#-instalasi) · [Shortcut](#-shortcut-keyboard) · [Build dari Source](#-build-dari-source)

<br />

<img src="docs/screenshots/hero.png" alt="Mizan Hero Showcase" width="100%" />

</div>

---

## Kenapa Mizan?

Ketika terlalu larut bekerja di depan Mac, tiga hal sederhana sering terlupa: **prioritas tugas yang jelas**, **menjaga tubuh** (minum air & berhenti duduk terlalu lama), serta **menjaga waktu sholat tepat waktu**.

**Mizan** *(berarti: keseimbangan)* hadir sebagai utilitas macOS native yang ringan — dibangun murni dengan **SwiftUI & AppKit tanpa dependensi pihak ketiga** — sehingga selalu berada satu klik atau satu *hover* di **Notch** dan **Menu Bar** Mac Anda tanpa membebani RAM maupun baterai.

| Ringan & Native | 100% Offline | Tanpa Akun |
| :--- | :--- | :--- |
| Dibangun murni dengan **Swift 6 + SwiftUI + AppKit** (installer `.dmg` hanya **~2,3 MB**). | Seluruh tugas, timer, dan jadwal sholat Kemenag RI bekerja penuh tanpa koneksi internet. | Tidak perlu login, tidak ada pelacakan, tidak ada telemetri. Data sepenuhnya milik Anda. |

---

## Fitur Utama

### 1. Manajemen Tugas ala Google Tasks
- **Multi-List & Berbintang (`★`)**: pisahkan daftar tugas (*Kerja*, *Personal*, *Ide Produk*, dll.) dengan warna pembeda. Klik kanan tab list untuk **ubah nama** atau **hapus** dengan cepat.
- **Quick Add (`⌘N`) & Editor Inline**: tambah tugas beserta catatan, tanggal jatuh tempo (*Today*, *Tomorrow*, *Next Week*, *Date Picker*), dan tanda bintang. Klik tugas mana saja untuk mengelola **Subtask** dan memindahkan list.
- **Urutan & Arsip Selesai**: urutkan berdasarkan urutan sendiri, tanggal jatuh tempo, atau berbintang, lengkap dengan lipatan **Selesai (N)**.

### 2. Fokus (Pomodoro) & Pengingat Kesehatan
- **Pomodoro Timer Bebas Distraksi**: siklus simpel **Fokus ↔ Istirahat** dengan preset cepat (`25/5`, `50/10`, `15/3`), tautan ke tugas aktif, serta proteksi anti-reset otomatis saat sesi sedang berjalan. Hitung mundur tampil langsung di **Menu Bar** & **Notch**.
- **Pengingat Minum Air**: interval berkala (`30 / 45 / 60 / 90` menit), pelacak target gelas harian, tombol cepat `+1 Gelas`, dan reset otomatis tiap pergantian hari.
- **Pengingat Berdiri & Peregangan**: mengingatkan Anda untuk berdiri sejenak secara berkala agar tidak duduk terus-menerus.

### 3. Jadwal & Pengingat Sholat Offline (Kemenag RI)
- **Perhitungan Astronomi Akurat**: menggunakan parameter resmi **Kemenag RI** (Subuh `20°`, Isya `18°`, Ashar Syafi'i, + ikhtiyat `2` menit) untuk **26 kota besar di Indonesia** (WIB, WITA, WIT) tanpa membutuhkan internet.
- **Pengingat Fleksibel**: tampilkan hitung mundur menuju sholat berikutnya, pilih pengingat **Tepat waktu / -5m / -10m / -15m** sebelum adzan, plus **koreksi manual `-5` s/d `+5` menit** agar pas dengan jadwal masjid sekitar.

### 4. Notch Island, Menu Bar & Notifikasi Cerdas
- **Notch Island Interaktif**: otomatis menyesuaikan MacBook ber-notch fisik maupun layar biasa. Pil notch menampilkan *live ticker* bergantian (*Tugas → Sholat → Air → Berdiri*) dan otomatis menyorot hitung mundur Pomodoro atau waktu sholat yang mendekat.
- **Mode Akses Fleksibel**: pilih **Notch + Menu Bar** atau **Menu Bar Saja** (sembunyikan notch sepenuhnya), plus opsi menampilkan ikon di Dock.
- **Tema Gelap, Terang & Sistem**: berubah mulus secara *real-time* mengikuti tampilan macOS.
- **Banner Mengambang + Suara Lembut**: dilengkapi tombol aksi 1-klik (*Sudah Minum (+1)*, *Sudah Berdiri*, *Mulai Istirahat*) serta tombol **Tes Notifikasi** langsung di Pengaturan.

---

## Tangkapan Layar

### Tugas — Tema Gelap & Terang
<p align="center">
  <img src="docs/screenshots/tasks-themes.png" alt="Mizan Tugas Mode Gelap dan Terang" width="100%" />
</p>

### Fokus (Pomodoro, Minum Air, Berdiri) & Jadwal Sholat Kemenag RI
<p align="center">
  <img src="docs/screenshots/focus-prayer.png" alt="Mizan Fokus dan Jadwal Sholat" width="100%" />
</p>

### Notch Island Live Ticker & Pengaturan Ringkas
<p align="center">
  <img src="docs/screenshots/notch-settings.png" alt="Mizan Notch Island dan Pengaturan" width="100%" />
</p>

---

## Instalasi

### Persyaratan Sistem
- **macOS 14.0 (Sonoma)** atau lebih baru
- Apple Silicon (`arm64`) — atau kompilasi lokal untuk Intel Mac melalui Swift

### Opsi 1: Installer `.dmg` (Disarankan)
1. Unduh file **`Mizan-1.0.0.dmg`** dari halaman [Releases](https://github.com/hoirilm/mizan/releases) (atau build lokal via `./scripts/build_dmg.sh`).
2. Klik dua kali `Mizan-1.0.0.dmg`, lalu tarik (**drag & drop**) **Mizan.app** ke folder **Applications**.
3. Buka **Mizan** melalui Spotlight (`⌘Space`) atau folder Applications.

> [!TIP]
> Karena aplikasi ini ditandatangani secara lokal (*ad-hoc signed* tanpa sertifikat Apple Developer berbayar), jika macOS menampilkan peringatan saat pertama kali membuka hasil unduhan dari internet, jalankan perintah berikut sekali di Terminal:
> ```bash
> xattr -cr /Applications/Mizan.app
> ```

---

## Shortcut Keyboard

| Shortcut | Fungsi |
| :--- | :--- |
| `⌘ N` | Fokus langsung ke kolom tambah tugas (*Tambah tugas...*) |
| `Esc` | Tutup / lipat kembali Notch Island atau Popover Menu Bar |
| `⌘ A` / `⌘ C` / `⌘ V` / `⌘ X` | Select All, Copy, Paste, Cut pada semua kolom input teks |
| `⌘ Z` / `⇧ ⌘ Z` | Undo & Redo pada kolom teks |
| `⌘ Q` | Keluar dari aplikasi Mizan |

---

## Privasi & Penyimpanan Lokal

Mizan dirancang dengan prinsip **local-first**:
- Seluruh data tersimpan dalam format JSON yang mudah dibaca di:
  ```text
  ~/Library/Application Support/Mizan/
  ├── tasks.json
  └── wellness.json
  ```
- **Uninstall Bersih 1-Klik**: melalui **Pengaturan → Data → Uninstall Mizan & Hapus Semua Data**, aplikasi akan menghapus seluruh tugas, cache, preferensi, serta bundle `Mizan.app` secara tuntas tanpa meninggalkan file sampah.

---

## Build dari Source

Pastikan **Xcode Command Line Tools** (`swift` 6.0+) sudah terpasang di Mac Anda:

```bash
git clone https://github.com/hoirilm/mizan.git
cd mizan

# Build bundle Mizan.app (sekaligus menghasilkan AppIcon.icns)
./scripts/build_app.sh

# Kemas menjadi installer dist/Mizan-1.0.0.dmg
./scripts/build_dmg.sh
```

<details>
<summary><strong>Struktur Proyek</strong></summary>

```text
.
├── Package.swift
├── Resources/
│   └── AppIcon.icns                 # Ikon Monogram M (16px – 1024px)
├── Sources/Mizan/
│   ├── App/
│   │   ├── AppDelegate.swift        # Lifecycle, Main Menu (Cmd+A/C/V/X/Z)
│   │   ├── AppUninstaller.swift     # Reset data & clean uninstall
│   │   └── ScreenshotGenerator.swift
│   ├── Models/
│   │   ├── TodoModels.swift         # Daftar, tugas, subtask, preferensi
│   │   └── WellnessModels.swift     # Pomodoro, air, berdiri, kota sholat
│   ├── Store/
│   │   ├── TodoStore.swift          # State & penyimpanan tasks.json
│   │   ├── WellnessStore.swift      # Heartbeat 1 detik & wellness.json
│   │   └── PrayerTimeCalculator.swift # Kalkulator astronomi Kemenag RI
│   ├── Views/
│   │   ├── AppPalette.swift         # Sistem warna adaptif Gelap/Terang
│   │   ├── NotchShape.swift         # Siluet Dynamic Island & concave ears
│   │   ├── NotchContainerView.swift # Pil notch interaktif & live ticker
│   │   ├── TodoPanelContentView.swift
│   │   ├── TaskRowView.swift
│   │   ├── FocusWellnessView.swift
│   │   ├── PrayerScheduleView.swift
│   │   └── SettingsView.swift
│   └── Window/
│       ├── MenuBarController.swift  # NSStatusItem, ikon vektor & popover
│       ├── NotchMetrics.swift       # Deteksi notch fisik & multi-layar
│       ├── NotchWindowController.swift
│       └── ReminderBannerController.swift
└── scripts/
    ├── generate_icon.swift
    ├── build_app.sh
    └── build_dmg.sh
```

</details>

---

## Kontribusi & Lisensi

Masukan, laporan bug, maupun *Pull Request* sangat terbuka melalui tab [Issues](https://github.com/hoirilm/mizan/issues).

Dirilis di bawah lisensi **MIT** — lihat berkas [LICENSE](LICENSE) untuk detail lengkap.

<div align="center">
<sub>Dibuat dengan ketenangan dan keseimbangan untuk pengguna macOS di Indonesia.</sub>
</div>
