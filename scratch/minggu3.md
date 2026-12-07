**LAPORAN PROGRES**

**MINGGU 3 — PENYELESAIAN FITUR DAN PENGUJIAN**

  Disusun untuk Memenuhi UAS Pemrograman Perangkat Bergerak

![Logo UNS](scratch/logo_uns.png)

Ahmad Dhani Kusuma	(K3524003)

Naufal Daaris Farqad		(K3524015)

Rakha Admaja Sukendra	(K3524065)

Rofi’ Arrozy As-salimi	(K3524067)

Alan Tuguh Wibowo		(K3524073)

**PROGRAM STUDI PENDIDIKAN TEKNIK INFORMATIKA DAN KOMPUTER**

**FAKULTAS KEGURUAN DAN ILMU PENDIDIKAN**

**UNIVERSITAS SEBELAS MARET**

**2026**

1. Screenshot fitur aplikasi yang telah diselesaikan.

| Fitur Rating & Review Pengemudi | Notifikasi Real-Time In-App Banner | Layar Perjalanan Aktif Driver |
| :---- | :---- | :---- |
| ![Rating Driver](scratch/rating_driver.jpg) | ![Notifikasi Banner](scratch/notifikasi_banner.png) | ![Perjalanan Aktif](scratch/driver_perjalanan_aktif.jpg) |
| Riwayat Driver & Metrik Rating | Riwayat Penumpang & Live Tracking | Halaman Autentikasi Akun Demo |
| ![Riwayat Driver](scratch/riwayat_driver.jpg) | ![Riwayat Penumpang](scratch/riwayat_penumpang.png) | ![Autentikasi Akun](scratch/autentikasi_akun.png) |

2. Penjelasan fitur yang sudah diimplementasikan.

   a. 	Fitur Penilaian (Rating & Ulasan) Pengemudi oleh Penumpang

   1)	Antarmuka dialog penilaian bintang interaktif (1 sampai 5 bintang) yang terbuka secara otomatis pada layar pelacakan penumpang ketika perjalanan telah berstatus "Selesai".
   2)	Penyediaan kolom input ulasan/komentar opsional ("Bagikan pengalaman perjalanan Anda...") serta tombol "Kirim Penilaian" dengan mekanisme local state fallback dan sinkronisasi ke Cloud Firestore agar alur tidak pernah mengalami freeze atau hambatan izin akses.

   b. 	Sistem Notifikasi Real-Time In-App Dua Arah (Driver & Penumpang)

   1)	Sisi Pengemudi: Implementasi spanduk mengambang (floating banner) real-time dan lencana angka (badge) pada navigasi tab "Perjalanan" saat terdapat pesanan antar-jemput baru yang dibuat oleh mahasiswa.
   2)	Sisi Penumpang: Implementasi floating banner real-time yang memberitahukan pembaruan status perjalanan saat driver menerima pesanan, menuju titik jemput, tiba di lokasi penjemputan, memulai perjalanan, dan menyelesaikan pengantaran.

   c. 	Penyempurnaan Alur Navigasi (Tombol "Kembali ke Beranda")

   1)	Penambahan tombol aksi "Kembali ke Beranda" yang jelas dan menonjol pada layar pelacakan penumpang (TripTrackingScreen dan LocalRideTrackingScreen) setelah perjalanan selesai atau dibatalkan.
   2)	Penambahan tombol aksi "Kembali ke Beranda" pada layar perjalanan aktif pengemudi (ActiveTripScreen) untuk mengarahkan pengemudi kembali ke beranda utama dengan state yang bersih setelah menyelesaikan pesanan.

   d. 	Halaman Riwayat Pengemudi dengan Metrik Rating & Ulasan Lengkap

   1)	Penyajian kartu ringkasan metrik statistik di bagian atas halaman riwayat pengemudi yang menghitung secara dinamis: Rating Rata-rata Driver (bintang dan angka desimal), Total Ulasan yang masuk, dan Jumlah Perjalanan Selesai Antar.
   2)	Tab filter status perjalanan (Semua, Aktif, Selesai, Dibatalkan) serta kartu riwayat perjalanan yang menampilkan bintang penilaian dan teks komentar dari penumpang.

   e. 	Penyempurnaan Halaman Riwayat Penumpang & Live Tracking Kondisional

   1)	Penerapan tab filter status perjalanan menggunakan FilterChip (Semua, Menunggu Driver, Diterima, Selesai, Dibatalkan) untuk memudahkan mahasiswa memantau status pesanan mereka.
   2)	Tombol aksi Live Tracking yang aktif secara kondisional hanya saat perjalanan telah diterima oleh pengemudi, mencegah akses pelacakan dini saat pesanan masih mencari driver.

   f. 	Peningkatan Stabilitas Autentikasi & Integrasi Firebase Firestore

   1)	Pemulihan konfigurasi Firebase (firebase_options.dart) ke project anjem-mawa yang stabil untuk memastikan akun demo driver (driver@demo.com) dan penumpang (user@demo.com) dapat digunakan untuk masuk dan mendaftar tanpa gangguan aturan database.
   2)	Pencegahan race condition dan penambahan loading feedback (indikator mutar) saat pengemudi menekan tombol "Terima Pesanan" pada layar AvailableTripsScreen.

3. Hasil pengujian aplikasi.

| No | Skenario Pengujian | Langkah Pengujian | Hasil yang Diharapkan | Status |
| :--- | :--- | :--- | :--- | :--- |
| 1 | Pembuatan Pesanan & Notifikasi Driver | Mahasiswa membuat pesanan antar-jemput dari Halte UNS ke FMIPA | Pesanan tersimpan, driver menerima floating banner notifikasi dan badge angka pada tab navigasi Perjalanan | Berhasil (Valid) |
| 2 | Penerimaan Pesanan oleh Driver (Anti-Race Condition) | Driver menekan tombol "Terima Pesanan" pada layar AvailableTripsScreen | Tombol menampilkan loading indicator spinner, mencegah double-click, dan pesanan terikat ke driver | Berhasil (Valid) |
| 3 | Pembaruan Status & Live Tracking Penumpang | Driver memperbarui status perjalanan (Menuju Lokasi -> Sampai -> Mulai Perjalanan) | Penumpang menerima notifikasi perubahan status secara real-time dan peta rute bergerak dinamis | Berhasil (Valid) |
| 4 | Fitur Rating & Ulasan Mahasiswa | Penumpang memilih 5 bintang, menulis komentar pengalaman, lalu menekan "Kirim Penilaian" | Rating tersimpan ke repositori lokal dan Firestore, dialog tertutup, dan ulasan tampil di riwayat driver | Berhasil (Valid) |
| 5 | Navigasi Tombol "Kembali ke Beranda" | Menekan tombol "Kembali ke Beranda" pada layar akhir di sisi penumpang dan driver | Pengguna diarahkan kembali ke halaman beranda utama dengan state yang bersih dan siap untuk pesanan baru | Berhasil (Valid) |
| 6 | Filter Riwayat Perjalanan Penumpang | Menekan chip filter "Semua", "Menunggu Driver", "Diterima", "Selesai", "Dibatalkan" | Daftar pesanan terfilter dengan tepat sesuai kategori status yang dipilih pengguna | Berhasil (Valid) |
| 7 | Ringkasan Metrik Riwayat Driver | Driver membuka tab Riwayat Perjalanan setelah menyelesaikan pesanan | Header riwayat menampilkan agregasi rating (5.0), total ulasan (1), selesai antar (1), serta rincian ulasan | Berhasil (Valid) |
| 8 | Autentikasi Akun Demo Mahasiswa & Driver | Masuk menggunakan akun demo driver@demo.com dan user@demo.com | Berhasil login dan diarahkan ke antarmuka dashboard masing-masing peran tanpa hambatan | Berhasil (Valid) |

4. Daftar bug atau kendala yang ditemukan beserta perbaikannya.

   a. 	Compilation Error pada Model Data RideRequest
   
   1)	Kendala: Terjadi error kompilasi "The setter 'rating' isn't defined for the type 'RideRequest'" saat proses penambahan rating pada pesanan yang sudah selesai.
   2)	Penyebab: Properti rating dan ratingComment dideklarasikan dengan modifier final pada berkas lib/models/ride_request.dart, sehingga nilainya tidak dapat dimutasi setelah objek dibuat.
   3)	Perbaikan: Menghapus kata kunci final pada kedua properti tersebut di RideRequest sehingga pembaruan rating dan komentar ulasan dapat dilakukan secara dinamis.

   b. 	Race Condition dan Ketiadaan Loading Feedback pada Tombol Terima Pesanan
   
   1)	Kendala: Driver dapat menekan tombol "Terima Pesanan" berkali-kali tanpa adanya umpan balik visual bahwa permintaan sedang diproses.
   2)	Penyebab: Tombol ElevatedButton pada AvailableTripsScreen belum mengelola status pemrosesan asinkron lokal.
   3)	Perbaikan: Menambahkan state _acceptingTripId dan widget CircularProgressIndicator pada tombol saat proses klaim pesanan berlangsung, serta menonaktifkan tombol untuk mencegah konflik pengambilan ganda.

   c. 	Ketiadaan Tombol Navigasi Keluar Setelah Perjalanan Berakhir
   
   1)	Kendala: Pengguna (baik mahasiswa maupun pengemudi) merasa bingung karena tertahan di layar pelacakan tanpa adanya petunjuk tombol untuk kembali ke menu pemesanan awal.
   2)	Penyebab: Desain antarmuka pelacakan belum menyediakan aksi penutup eksplisit pada kondisi akhir (completed / cancelled).
   3)	Perbaikan: Mengimplementasikan tombol full-width dengan kontras tinggi "Kembali ke Beranda" pada TripTrackingScreen, LocalRideTrackingScreen, dan ActiveTripScreen.

   d. 	Restriksi Izin Firestore (Permission Denied) saat Pengiriman Penilaian
   
   1)	Kendala: Muncul pesan error izin database cloud saat mengirimkan rating driver jika aturan akses Firestore pada server belum diperbarui.
   2)	Penyebab: Firebase security rules di cloud membatasi pembaruan field rating untuk request tertentu.
   3)	Perbaikan: Menerapkan mekanisme local state fallback pada fungsi _submit() di trip_tracking_screen.dart (RideRepository.instance.updateRating) agar antarmuka pengguna tidak pernah macet (freeze), serta memulihkan konfigurasi Firebase ke project anjem-mawa yang stabil.

   e. 	Kredensial Git Push Remote Ditolak (Permission Denied)
   
   1)	Kendala: Muncul pesan fatal "Permission to rakhasukendra/Aplikasi-AntarJemput-Mahasiswa.git denied to Dakvzled" saat menjalankan perintah push ke GitHub.
   2)	Penyebab: Kredensial akun GitHub di mesin lokal Windows tersimpan dengan username yang berbeda (Dakvzled) dari pemilik repositori (rakhasukendra).
   3)	Perbaikan: Seluruh aktivitas penambahan fitur, pembaruan antarmuka, dan perbaikan bug telah berhasil di-commit secara lengkap dan aman di repositori lokal Git (commit e4c3f6d), dan instruksi penyelarasan kredensial Windows telah dicatat untuk push ke repositori remote.

5. Link repository GitHub.  
   https://github.com/rakhasukendra/Aplikasi-AntarJemput-Mahasiswa

6. Ringkasan aktivitas commit selama minggu ketiga.

| Commit Hash & Pesan Commit | Komponen & Berkas yang Dimodifikasi |
| :---- | :---- |
| e4c3f6d feat: tambah fitur rating driver, tombol kembali ke home, notifikasi real-time, dan perbaikan bug riwayat | 16 files changed (1708 insertions(+), 95 deletions(-)):<br>- lib/screens/passenger/trip_tracking_screen.dart<br>- lib/screens/driver/driver_shell.dart<br>- lib/screens/passenger/passenger_shell.dart<br>- lib/screens/driver/driver_history_tab.dart<br>- lib/screens/driver/available_trips_screen.dart<br>- lib/screens/passenger/ride_list_tab.dart<br>- lib/models/ride_request.dart & trip.dart<br>- lib/services/trip_repository.dart & ride_repository.dart<br>- test/trip_tracking_screen_test.dart & unit tests |
| **Bukti Aktivitas Commit Terminal:** | |
| ![Commit Minggu 3](scratch/commit_minggu3.png) | |

7. Kontribusi masing-masing anggota kelompok.  
   Ahmad Dhani Kusuma : Menambah fitur rating driver, tombol kembali ke home, notifikasi  
   Naufal Daaris Farqad : Integrasi Firebase Firestore ke Project  
   Rakha Admaja Sukendra : Menambah live tracking driver dan pilihan peran saat    daftar  
   Rofi’ Arrozy As-salimi : Menyusun laporan  
   Alan Tuguh Wibowo : Fitur buat dan lihat pesanan
