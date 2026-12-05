# Checkpoint 3DCM-P00.02

5 Desember 2026. Pemeriksaan yang dapat dikerjakan secara aman di Cloud selesai. Checkpoint masih **BLOCKED** pada verifikasi staging, pemulihan, dan konfigurasi rilis.

## Bukti Cloud

| Pemeriksaan | Hasil dan bukti |
| --- | --- |
| Branch dan isi yang diperiksa | **PASS**. `gh api` membaca ref `feature/3d-cash-manager` pada `6d2ed972b6dd11c62bc913067e2448b87dc10689`. `git write-tree` pada salinan kerja menghasilkan `34975d6f7369fd1395aeb35285db21dd66384e1a`, sama dengan tree commit di GitHub. |
| Isolasi HTTP dan akses database | **PASS** untuk konfigurasi Cloud dan pemeriksaan offline. `environment_status` melaporkan kebijakan aktif dan `restricted/enforced`, tanpa secret, variabel runtime, atau identitas keluar yang terpasang. Allowlist aktif dan `/etc/codex/network-policy.json` hanya memuat `esm.sh` dan `www.esm.sh`. Host aplikasi produksi dan Supabase berada di luar allowlist. Pemeriksaan proses dan direktori kerja tidak menemukan konfigurasi database yang dicari. Tidak ada request ke host produksi atau sesi login. |
| Kesiapan database di Cloud | **BLOCKED** untuk integrasi. `docker info` melaporkan daemon `29.9.2`. `docker image ls` tidak menemukan image PostgreSQL/Supabase yang siap digunakan dan CLI database tidak tersedia. Tidak ada instalasi, pull image, atau perubahan izin jaringan. |
| Bukti preflight PC yang lama | **BLOCKED**. Permintaan mengambil hasil call `a63f6dc3-4b84-434a-9714-63e820619aea` mengembalikan `not_found`, `retry_original: false`. Bukti clone dan `supabase init` di PC tetap berlaku. |
| Pengujian aplikasi yang sudah tercatat | Hasil smoke onboarding yang dilaporkan pengguna tetap dirujuk. Perbandingan basis `0698cd0` ke handoff hanya memuat tiga dokumen. Pengujian yang sama tidak dijalankan ulang. |
| Pengaturan rilis dan preview | **BLOCKED**. GitHub melaporkan 0 workflow. Daftar deployment dan webhook tidak dapat dibaca oleh integrasi GitHub. Identitas rilis dan isolasi preview Cloudflare perlu bukti dari proyek Pages. Publikasi checkpoint memakai satu commit dokumentasi berawalan `[ci skip]` untuk melewati build integrasi resmi Pages dan GitHub Actions. [Cloudflare Pages](https://developers.cloudflare.com/pages/configuration/git-integration/github-integration/#skipping-a-build-via-a-commit-message) · [GitHub Actions](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/skip-workflow-runs) |

## Verifikasi staging dan pemulihan yang tertunda

1. Gunakan proyek `kas3d-staging` yang sudah ada di PC. Pastikan identitas proyek dan ketersediaan port API `54321`, DB `54322`, dan Studio `54323` sebelum memulai runtime. Setelah startup, periksa alamat loopback dan label kontainer proyek ini. Simpan hasil tanpa kredensial. Biarkan kontainer proyek lain berjalan sebagaimana adanya.
2. Untuk baseline, gunakan ekspor DDL yang ditinjau dari operator yang berwenang. Isinya mencakup tabel, indeks, fungsi, trigger, grants, serta status dan kebijakan RLS. Pastikan berkas bebas dari baris data, identitas pengguna, nilai secret, dan data Storage. Cocokkan dengan dua versi migrasi yang sudah tercatat, lalu verifikasi penerapannya di PostgreSQL 17 pada staging. Status baseline **BLOCKED** sampai DDL tersedia dan dapat diverifikasi.
3. Jalankan Auth/API, batas baca/tulis RLS, serta audit transaksi memakai akun dan data sintetis pada staging tersebut. Sebelum menyalakan frontend staging, konfirmasi endpoint Supabase dan redirect Auth mengarah ke target lokal dan akses host produksi diblokir. Rekam hasil per skenario dan kode keluar. Status **BLOCKED** sampai staging dan baseline tersedia.
4. Untuk latihan backup/restore, ambil cadangan dari fixture staging, catat hash SHA-256 dan versi alat, lalu buat satu perubahan sintetis setelah cadangan. Pulihkan ke proyek Supabase lokal terpisah dengan PostgreSQL 17 dan hentikan restore pada kesalahan pertama. Verifikasi skema, grants, RLS, jumlah atau checksum fixture dan akses Auth/API yang diharapkan. Buktikan perubahan pascacadangan hilang setelah pemulihan. Uji Storage privat secara terpisah jika sudah ada. Status **BLOCKED** sampai latihan tersebut bisa dijalankan.
5. Untuk kesiapan pemulihan produksi, operator yang berwenang mendokumentasikan cakupan cadangan DB, Auth, dan Storage beserta lokasi terenkripsi di luar GitHub/Cloud. Catat metadata yang sudah disunting dan bukti pemulihan dari lingkungan yang terisolasi. Status **BLOCKED** selama akses yang diperlukan berada di luar izin tugas ini.
6. Untuk rilis Pages, cocokkan cabang produksi, aturan build preview dan konfigurasi endpoint serta OAuth. Preview yang kelak disetujui perlu target nonproduksi dan data sintetis sebelum diuji.

## Rancangan koreksi periode BDC yang sudah ditutup

- Owner BDC memilih transaksi dari periode `CLOSED`, melihat nilai awal, perubahan dan dampaknya pada total, mengisi alasan, lalu mengonfirmasi. Database memeriksa peran owner BDC. Admin BDC dapat membaca riwayat dan laporan sesuai akses yang disetujui.
- Simpan koreksi sebagai catatan baru dengan rujukan ke periode, transaksi asli dan versi koreksi sebelumnya. Simpan nilai sebelum dan sesudah, alasan, identitas owner, waktu server, dan ID permintaan. Laporan menyediakan angka saat periode ditutup serta angka efektif setelah koreksi. Riwayat asli, nominal serah terima yang dikonfirmasi, status `CLOSED`, dan saldo awal Rp0 pada periode berikutnya dipertahankan. Otorisasi lampiran privat tetap diperiksa.
- Satu transaksi database mengunci periode, memeriksa izin, versi dan rekonsiliasi, lalu menyimpan koreksi beserta audit. Pengulangan ID dengan permintaan identik mengembalikan koreksi yang sama. ID yang dipakai ulang dengan isi berbeda atau versi yang sudah kedaluwarsa ditolak.
- Aturan nominal yang diusulkan. Kelompokkan perubahan nominal yang didukung bukti dan hitung dalam rupiah bulat. Penerimaan efektif dikurangi pengeluaran efektif harus tetap sama dengan serah terima asli. Saldo efektif sepanjang periode harus tetap nol atau positif. Koreksi berlaku pada riwayat dan laporan BDC periode asal.
- Usulan yang menghasilkan selisih serah terima ditolak. Jika memang ada penerimaan atau pengeluaran fisik baru, owner mencatatnya lewat alur periode aktif dengan tanggal aktual sesuai aturan akses. Selisih historis yang belum dapat direkonsiliasi membutuhkan keputusan akuntansi sebelum implementasi.

### Skenario uji koreksi setelah implementasi

Semua skenario berikut berstatus **NOT RUN**.

| Skenario sintetis | Hasil yang diharapkan |
| --- | --- |
| Owner mengoreksi keterangan transaksi periode tertutup | Tepat satu catatan koreksi dan audit. Angka awal periode dan seluruh saldo dapat ditelusuri. |
| Owner menambah nominal penerimaan dan pengeluaran masing-masing Rp250.000, dengan bukti dan saldo efektif nonnegatif | Angka efektif laporan berubah, serah terima tetap Rp9.750.000 dan periode berikutnya tetap dimulai dari Rp0. |
| Perubahan menyebabkan selisih serah terima atau saldo efektif negatif | Seluruh kelompok ditolak secara atomik. |
| Admin BDC, akun tanpa akses BDC, atau sesi anonim mencoba koreksi | Database menolak permintaan. |
| Permintaan identik diulang, dua owner menggunakan versi awal yang sama, atau audit gagal | Pengulangan menghasilkan satu koreksi, versi kedaluwarsa ditolak, dan kegagalan audit membatalkan transaksi. |
