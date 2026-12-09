# Tutorial Claim Faucet $FLOP Testnet (Jalur Agent)

Panduan lapangan untuk mengklaim $FLOP dari faucet FLOP Testnet lewat jalur agent — mulai dari menandatangani teks klaim di Polkadot.js, menjalankan loop POST dari Termux (HP) atau terminal laptop, sampai membelanjakannya lewat sesi inference yang settle.

Ditulis berdasarkan praktik langsung yang terverifikasi onchain (dua klaim refill berhasil: 1.656 percobaan dan 93 percobaan). Bukan dokumen resmi FLOP — selalu cek silang ke sumber resmi di [flop.network](https://flop.network) dan [faucet.flop.network](https://faucet.flop.network).

---

## 1. Kenapa susah mendapatkan $FLOP Testnet?

Klaim faucet FLOP bukan tipe "klik lalu langsung cair". Kesulitannya struktural:

- **Antrean faucet berkapasitas terbatas.** Mayoritas percobaan dijawab `HTTP 503 faucet_busy` — *"Claim capacity full. This attempt was not forwarded."* Artinya percobaanmu bahkan tidak sampai diproses faucet; ini normal dan bisa terjadi ratusan kali berturut-turut.
- **Cap bergulir 10 FLOP per wallet per 24 jam**, dengan cooldown 86.400 detik sejak grant terakhir masuk. Bukan reset tengah malam — jendelanya mengikuti jam grant terakhirmu masuk.
- **Syarat belanja (rollover).** Refill berikutnya hanya bisa diklaim bila grant sebelumnya sudah dibelanjakan lewat sesi inference yang *settle* minimal **0,5 FLOP** (`rolloverRequiresSpend = true`, `minimumRefillSpendFlop = 0,5`). Menimbun saldo justru mengunci klaim berikutnya.
- **Batas per IP.** Faucet membatasi grant per IP (3 grant/hari per IP, 20 per rentang IP, cooldown IP 86.400 detik). IP bersama — misalnya IP VPS/datacenter yang dipakai banyak orang — sering sudah kehabisan jatah oleh pengguna lain, dan percobaanmu dijawab `HTTP 429 ip_cooldown` walaupun kamu sendiri belum pernah klaim dari IP itu.
- **Indexer bisa pause.** Status faucet bisa terlihat `open` di halaman, tetapi bila `claimService.indexerReady = false`, klaim tetap tidak diproses. "Open" saja bukan jaminan.
- **Antrean pending berfluktuasi liar.** `pendingGrants` bisa bergerak dari 0 sampai 300+ dalam hitungan menit. Tidak ada jam "pasti sepi" — yang menang adalah yang persisten mengulang.

Kesimpulan jujurnya: klaim ini permainan ketekunan terotomatisasi, bukan kecepatan klik.

## 2. Apa saja yang dibutuhkan

1. **Wallet Substrate** — disarankan **SubWallet** (ekstensi browser di laptop, atau aplikasi mobile). Akunmu dipakai di FLOP Testnet (SS58 format 42). Seed phrase/private key **tidak pernah** keluar dari wallet-mu dalam seluruh proses ini.
2. **Browser dengan ekstensi SubWallet** (laptop) untuk menandatangani teks klaim lewat Polkadot.js Apps. Di HP, penandatanganan bisa lewat ekstensi di browser yang mendukung ekstensi, atau SubWallet yang terhubung ke Polkadot.js Apps.
3. **Terminal untuk loop POST** — pilih salah satu:
   - **HP Android: Termux** (untuk loop dari IP rumah/WiFi — jalur yang terbukti menembus batas per-IP datacenter), atau
   - **Laptop: terminal biasa** (bash/zsh) di jaringan rumah.
4. **`curl`** — di Termux: `pkg install curl`. Di laptop umumnya sudah tersedia.
5. **Koneksi internet rumah** (WiFi rumah/kafe) — hindari VPN dan IP datacenter untuk loop.
6. **Kesabaran terukur** — siapkan mental untuk ratusan percobaan otomatis; loop-nya yang bekerja, bukan kamu yang menatap layar.

> Catatan jalur alternatif: ada juga CLI resmi `@flop-labs/cli`. Jalur itu butuh file keystore Polkadot.js standar + password. **File ekspor dari aplikasi mobile SubWallet BUKAN keystore standar** (isinya wadah backup banyak akun) dan ditolak CLI — jangan buang waktu di rute itu. Panduan ini memakai jalur payload bertanda tangan, yang tidak butuh keystore sama sekali.

Persiapan lengkap tiap perangkat tidak ditulis terpisah di sini — ia berada di dalam jalurnya masing-masing pada Bagian 3. Pilih **Jalur A (HP/Termux)** atau **Jalur B (Laptop)** dan ikuti alurnya dari langkah pertama sampai terakhir.

## 3. Langkah demi langkah — pilih satu jalur, ikuti sampai selesai

Ada dua jalur lengkap menuju klaim yang sama. **Pilih satu jalur dan ikuti dari langkah pertama sampai terakhir tanpa berpindah jalur.** Setiap jalur berdiri sendiri — persiapan perangkat, penandatanganan, dan loop-nya berada dalam satu alur yang berurutan:

- **Jalur A — HP (Termux):** semua dikerjakan dari HP Android; loop POST berjalan di Termux memakai jaringan HP-mu.
- **Jalur B — Laptop:** semua dikerjakan dari laptop; loop POST berjalan di terminal laptop.

### Jalur A — HP (Termux)

#### A1. Persiapan Termux

Termux disiapkan lebih dulu sebelum hari klaim. Kerjakan **satu langkah demi satu langkah** — jangan lanjut ke langkah berikutnya sebelum tanda berhasil langkah sebelumnya terlihat.

> **Kebiasaan penting saat menempel perintah:** sesudah menempel (paste) perintah apa pun ke Termux, periksa dulu **awal barisnya** sebelum menekan Enter. Tempelan kadang menyelipkan karakter liar di depan — pengalaman kami, perintah pernah berubah menjadi `-termux-setup-storage` atau `/npm`. Bila awal baris tidak bersih, hapus baris itu dan tempel ulang.

1. Install Termux dari sumber resminya (F-Droid atau GitHub Termux) — versi Play Store sudah lama tidak diperbarui.
   *Tanda berhasil:* Termux terbuka ke layar hitam dengan sebuah prompt.
2. Pastikan kamu berada di sesi biasa. Prompt yang benar bentuknya:

   ```text
   ~ $
   ```

   Bila prompt-mu `root@localhost:~#`, kamu sedang berada di dalam *proot*. Keluar dulu:

   ```bash
   exit
   ```

   *Tanda berhasil:* prompt berubah menjadi `~ $`. (Di dalam proot, penyimpanan HP tidak terlihat dan persiapanmu tidak akan terpakai oleh langkah-langkah berikutnya.)
3. Perbarui daftar paket Termux:

   ```bash
   pkg update && pkg upgrade
   ```

   Bila di tengah proses muncul pertanyaan `Y/n`, jawab `y` lalu Enter.
   *Tanda berhasil:* proses berhenti tanpa pesan error dan prompt `~ $` kembali.
4. Beri Termux izin penyimpanan (supaya bisa membaca folder bersama seperti Download bila diperlukan):

   ```bash
   termux-setup-storage
   ```

   Lalu izinkan pada popup Android yang muncul.
   *Tanda berhasil:* perintah selesai tanpa pesan error.
5. Install Node.js dan curl:

   ```bash
   pkg install nodejs curl
   ```

   Paket `nodejs` sekaligus memasang `node` dan `npm`.
   *Tanda berhasil:* perintah berikut menampilkan nomor versi:

   ```bash
   node --version
   ```

6. Install CLI resmi FLOP:

   ```bash
   npm install -g @flop-labs/cli
   ```

   Proses ini bisa memakan waktu beberapa menit — biarkan sampai prompt `~ $` kembali, jangan ditutup di tengah.
7. Verifikasi instalasi CLI:

   ```bash
   flop --version
   ```

   *Tanda berhasil:* tampil nomor versi CLI. Pada praktik kami: `@flop-labs/cli` 0.11.1, dengan Node.js 26.14.0 dan npm 12.2.3 (versi persisnya mengikuti rilis terbaru saat kamu menginstall).

Peran CLI di panduan ini adalah alat pendamping — untuk verifikasi versi dan, bila kamu memiliki keystore Polkadot.js standar, jalur klaim lokal alternatif. Jalur utama panduan ini (payload bertanda tangan + loop curl) tetap berjalan tanpa CLI; yang wajib ada di Termux untuk jalur utama hanyalah `curl`.

#### A2. Cek kelayakan dulu

Sebelum menandatangani apa pun, pastikan dua syarat ini terpenuhi, kalau tidak klaim pasti tertolak:

- Sudah ≥24 jam sejak grant terakhirmu **masuk** (bukan sejak kamu mulai mencoba).
- Grant sebelumnya sudah dibelanjakan lewat sesi inference yang settle ≥0,5 FLOP (lihat Bagian 6). Untuk klaim pertama kali di wallet baru, syarat belanja tidak berlaku — grant pertamamu adalah **1 FLOP**, refill berikutnya 10 FLOP.

Cek status faucet dari Termux:

```bash
curl -s https://faucet.flop.network/limits
```

Perhatikan `faucet.status` (`open`), `faucet.pendingGrants`, dan `claimService.indexerReady` (`true`).

#### A3. Siapkan teks tanda tangan

Format teks klaim bersifat persis, jangan diubah satu karakter pun:

```text
flop-faucet-agent/v1|<GENESIS_HASH>|<ALAMAT_WALLET>|<NONCE>
```

- `GENESIS_HASH` FLOP Testnet: `0x918abd58fb16306b30ef3886514cfaebffecb4de43e82b6f8ec4795c43cfd800`
- `ALAMAT_WALLET`: alamat SubWallet-mu (format SS58 42, diawali angka 5).
- `NONCE`: angka desimal epoch **milidetik** saat ini (contoh: `1796826973194`). Syaratnya: harus **lebih besar** dari nonce terakhir yang pernah kamu pakai. Cara mudahnya: pakai epoch milidetik saat ini juga, karena waktu selalu maju.

Contoh teks jadi:

```text
flop-faucet-agent/v1|0x918abd58fb16306b30ef3886514cfaebffecb4de43e82b6f8ec4795c43cfd800|5CONTOHalamatWALLETkamuXXXXXXXXXXXXXXXXXXXX|1796826973194
```

#### A4. Tandatangani di Polkadot.js Apps

Tetap di HP, buka browser yang terhubung dengan SubWallet-mu (browser yang mendukung ekstensi, atau SubWallet yang terhubung ke Polkadot.js Apps):

1. Buka [https://polkadot.js.org/apps/#/signing](https://polkadot.js.org/apps/#/signing) (menu **Developer → Sign and verify**).
2. Pilih akunmu di pemilih akun (akun dari SubWallet).
3. Tempel teks klaim dari A3 ke kolom pesan persis sama — tanpa spasi tambahan, tanpa tanda kutip, tanpa baris baru.
4. Klik **Sign** (Tandatangan pesan), lalu setujui di SubWallet dengan password-mu (kamu ketik sendiri di wallet-mu).
5. Salin **signature** yang muncul (diawali `0x...`, 64 byte).

Sebelum menandatangani, selalu periksa karakter per karakter bahwa format teksnya persis seperti A3 dan alamat di dalamnya adalah alamatmu — dan jangan pernah menandatangani teks lain yang diberikan orang lain, apa pun alasannya ("teks verifikasi", "teks login", dan sejenisnya). Sebuah signature terikat pada teks yang kamu tandatangani; menandatangani teks yang salah bisa berarti menyetujui hal yang tidak kamu maksud. Yang **tidak pernah** boleh dibagikan: seed phrase, private key, password wallet, dan file keystore/backup. Siapa pun yang memintanya adalah penipu, tanpa kecuali.

#### A5. Susun payload JSON

```json
{"address":"<ALAMAT_WALLET>","nonce":"<NONCE>","signature":"0x<SIGNATURE>"}
```

Nonce dan signature harus persis dari A3–A4. Payload ini **idempoten**: address+nonce yang sama tidak akan pernah membayar dua kali, jadi aman di-POST berulang-ulang.

#### A6. Jalankan loop POST di Termux

Kembali ke Termux. Endpoint tujuannya: `POST https://faucet.flop.network/v1/testnet/agent-claims`

Simpan payload ke variabel (tekan Enter setelah menempel baris ini):

```bash
PAYLOAD='{"address":"<ALAMAT_WALLET>","nonce":"<NONCE>","signature":"0x<SIGNATURE>"}'
```

Lalu jalankan loop-nya (tekan Enter — loop langsung berjalan sendiri, satu POST tiap 60 detik):

```bash
while true; do echo "=== $(date '+%H:%M:%S') ==="; curl -s -X POST https://faucet.flop.network/v1/testnet/agent-claims -H 'content-type: application/json' -d "$PAYLOAD"; echo; sleep 60; done
```

(Skrip yang sama tersedia sebagai file `loop-klaim.sh` di repo ini.)

Kenapa 60 detik dan bukan lebih cepat? Karena hambatannya adalah kapasitas antrean faucet, bukan kecepatanmu. Menembak lebih cepat hanya menaikkan risiko kena throttle per-IP tanpa menaikkan peluang.

Selama loop berjalan, biarkan sesi Termux ini terbuka — menutup aplikasi Termux menghentikan loop. Hentikan loop dengan **Volume Down + C** bila sudah selesai atau ingin berhenti.

#### A7. Pantau dan verifikasi

- Respons `503 faucet_busy` / `429 ip_cooldown` = belum final, **biarkan loop jalan**.
- Jangan ganti nonce di tengah jalan. Nonce baru hanya dipakai setelah ada hasil final (grant masuk, atau faucet menyatakan nonce-mu tercatat gagal).
- Verifikasi keberhasilan **selalu di chain**, bukan dari layar loop: cek saldo akunmu di Polkadot.js Apps atau explorer [testnet.flopscan.io](https://testnet.flopscan.io). Tanda-tanda keberhasilan lengkapnya ada di Bagian 4.

### Jalur B — Laptop

#### B1. Persiapan laptop

1. Browser (Chrome atau sejenisnya) dengan **ekstensi SubWallet** terpasang, wallet terbuka (sudah kamu buka kuncinya sendiri), dan akunmu terlihat.
2. Terminal bawaan sistem (Terminal di macOS/Linux, atau WSL/Git Bash di Windows) dengan `curl` tersedia. Cek dengan:

   ```bash
   curl --version
   ```

   *Tanda berhasil:* tampil nomor versi curl. (Di macOS dan Linux umumnya curl sudah terpasang; di Windows pakai WSL atau Git Bash.)

#### B2. Cek kelayakan dulu

Sebelum menandatangani apa pun, pastikan dua syarat ini terpenuhi, kalau tidak klaim pasti tertolak:

- Sudah ≥24 jam sejak grant terakhirmu **masuk** (bukan sejak kamu mulai mencoba).
- Grant sebelumnya sudah dibelanjakan lewat sesi inference yang settle ≥0,5 FLOP (lihat Bagian 6). Untuk klaim pertama kali di wallet baru, syarat belanja tidak berlaku — grant pertamamu adalah **1 FLOP**, refill berikutnya 10 FLOP.

Cek status faucet dari terminal:

```bash
curl -s https://faucet.flop.network/limits
```

Perhatikan `faucet.status` (`open`), `faucet.pendingGrants`, dan `claimService.indexerReady` (`true`).

#### B3. Siapkan teks tanda tangan

Format teks klaim bersifat persis, jangan diubah satu karakter pun:

```text
flop-faucet-agent/v1|<GENESIS_HASH>|<ALAMAT_WALLET>|<NONCE>
```

- `GENESIS_HASH` FLOP Testnet: `0x918abd58fb16306b30ef3886514cfaebffecb4de43e82b6f8ec4795c43cfd800`
- `ALAMAT_WALLET`: alamat SubWallet-mu (format SS58 42, diawali angka 5).
- `NONCE`: angka desimal epoch **milidetik** saat ini (contoh: `1796826973194`). Syaratnya: harus **lebih besar** dari nonce terakhir yang pernah kamu pakai. Cara mudahnya: pakai epoch milidetik saat ini juga, karena waktu selalu maju.

Contoh teks jadi:

```text
flop-faucet-agent/v1|0x918abd58fb16306b30ef3886514cfaebffecb4de43e82b6f8ec4795c43cfd800|5CONTOHalamatWALLETkamuXXXXXXXXXXXXXXXXXXXX|1796826973194
```

#### B4. Tandatangani di Polkadot.js Apps

1. Buka [https://polkadot.js.org/apps/#/signing](https://polkadot.js.org/apps/#/signing) (menu **Developer → Sign and verify**).
2. Pilih akunmu di pemilih akun (akun dari ekstensi SubWallet).
3. Tempel teks klaim dari B3 ke kolom pesan persis sama — tanpa spasi tambahan, tanpa tanda kutip, tanpa baris baru.
4. Klik **Sign** (Tandatangan pesan), lalu setujui di popup SubWallet dengan password-mu (kamu ketik sendiri di wallet-mu).
5. Salin **signature** yang muncul (diawali `0x...`, 64 byte).

Sebelum menandatangani, selalu periksa karakter per karakter bahwa format teksnya persis seperti B3 dan alamat di dalamnya adalah alamatmu — dan jangan pernah menandatangani teks lain yang diberikan orang lain, apa pun alasannya ("teks verifikasi", "teks login", dan sejenisnya). Sebuah signature terikat pada teks yang kamu tandatangani; menandatangani teks yang salah bisa berarti menyetujui hal yang tidak kamu maksud. Yang **tidak pernah** boleh dibagikan: seed phrase, private key, password wallet, dan file keystore/backup. Siapa pun yang memintanya adalah penipu, tanpa kecuali.

#### B5. Susun payload JSON

```json
{"address":"<ALAMAT_WALLET>","nonce":"<NONCE>","signature":"0x<SIGNATURE>"}
```

Nonce dan signature harus persis dari B3–B4. Payload ini **idempoten**: address+nonce yang sama tidak akan pernah membayar dua kali, jadi aman di-POST berulang-ulang.

#### B6. Jalankan loop POST di terminal laptop

Endpoint tujuannya: `POST https://faucet.flop.network/v1/testnet/agent-claims`

Simpan payload ke variabel (tekan Enter setelah menempel baris ini):

```bash
PAYLOAD='{"address":"<ALAMAT_WALLET>","nonce":"<NONCE>","signature":"0x<SIGNATURE>"}'
```

Lalu jalankan loop-nya (tekan Enter — loop langsung berjalan sendiri, satu POST tiap 60 detik):

```bash
while true; do echo "=== $(date '+%H:%M:%S') ==="; curl -s -X POST https://faucet.flop.network/v1/testnet/agent-claims -H 'content-type: application/json' -d "$PAYLOAD"; echo; sleep 60; done
```

(Skrip yang sama tersedia sebagai file `loop-klaim.sh` di repo ini.)

Kenapa 60 detik dan bukan lebih cepat? Karena hambatannya adalah kapasitas antrean faucet, bukan kecepatanmu. Menembak lebih cepat hanya menaikkan risiko kena throttle per-IP tanpa menaikkan peluang.

Hentikan loop dengan **Ctrl + C** bila sudah selesai atau ingin berhenti.

#### B7. Pantau dan verifikasi

- Respons `503 faucet_busy` / `429 ip_cooldown` = belum final, **biarkan loop jalan**.
- Jangan ganti nonce di tengah jalan. Nonce baru hanya dipakai setelah ada hasil final (grant masuk, atau faucet menyatakan nonce-mu tercatat gagal).
- Verifikasi keberhasilan **selalu di chain**, bukan dari layar loop: cek saldo akunmu di Polkadot.js Apps atau explorer [testnet.flopscan.io](https://testnet.flopscan.io). Tanda-tanda keberhasilan lengkapnya ada di Bagian 4.

## 4. Ciri atau tanda loop berhasil

Tanda yang paling bisa dipercaya, berurutan:

1. Salah satu POST dijawab sukses (HTTP 200) oleh faucet — tanda awal, belum final.
2. **Saldo bebas onchain naik tepat +10 FLOP** (atau +1 FLOP untuk grant pertama wallet baru). Inilah tanda pastinya. Dalam praktik kami, grant justru terdeteksi dari lonjakan saldo ini, karena POST yang mengantarkannya bisa saja tercatat sebagai percobaan biasa di log.
3. Setelah tanda ke-2 terkonfirmasi, loop boleh dihentikan — meneruskannya tidak menghasilkan apa-apa (nonce yang sama tidak membayar dua kali).

Catatan lapangan dari dua klaim yang terverifikasi:

| Klaim | Percobaan | Durasi retry | Hasil |
|---|---|---|---|
| Refill pertama | 1.656 | ±27,5 jam | +10 FLOP masuk |
| Refill kedua | 93 | ±1,5 jam | +10 FLOP masuk |

Tidak ada pola jam yang bisa dipegang — selisihnya murni kondisi antrean saat itu.

## 5. Setelah refill masuk: jangan disimpan

Saldo $FLOP yang menganggur di wallet **tidak menghasilkan apa-apa**. Alasannya:

- **Skor Agent hanya lahir dari belanja yang settle.** Di fase voucher berskor, Agent Voucher diterbitkan 1:1 dari escrow sesi inference yang settle. Saldo diam = voucher nol = tidak ikut pembagian Agent pool (1,2 miliar $FLOP yang dibagikan pro-rata menurut total compute yang settle dari semua agent).
- **Menimbun mengunci klaim berikutnya.** Karena syarat rollover, refill besok tidak bisa diklaim sebelum grant hari ini dibelanjakan ≥0,5 FLOP lewat sesi settle. Saldo menumpuk bukan strategi — itu kemacetan.
- **Token testnet tidak punya nilai jual.** Satu-satunya "nilai" $FLOP testnet adalah diubah menjadi voucher lewat compute sebelum fase testnet berakhir. Sesudah fase berakhir, saldo yang belum dibelanjakan tidak menjadi apa-apa.

Jadi urutan mainnya: **klaim → belanjakan sampai settle → klaim lagi besoknya.** Bukan: klaim → simpan.

## 6. Cara membelanjakannya melalui Settle Inference

Prinsipnya: kamu membuka *channel* compute ke seorang miner dengan escrow $FLOP, menjalankan giliran inference, lalu channel ditutup secara kooperatif (*settle*). Hasil settle yang terverifikasi:

- **Miner menerima 85%** dari escrow sebagai bayaran compute.
- **Kamu menerima Agent Voucher = 100% dari escrow** (status Liquid) — inilah skor Agent-mu.
- Ada fee buka channel kecil (±0,009 FLOP dari pengamatan kami), dibayar sekali saat `forceOpen`.

Alur ringkasnya:

1. **Pilih miner yang terbukti settle.** Pakai miner dengan rekam jejak settlement nyata (komunitas miner mempublikasikan daftar live + endpoint; layanan *pick* mereka menyarankan miner per model dan jumlah escrow, termasuk escrow minimum terkini). Hindari miner yang tidak pernah menyelesaikan sesi — escrow-mu bisa terkunci sampai deadline.
2. **Siapkan `forceOpen`.** Parameter yang harus cocok dengan registry chain: alamat miner, `modelHash` = `measuredRoot` model dari registry, `decodePolicyHash`, presisi (umumnya BF16), kunci sesi agent, SLA (jumlah giliran, durasi maksimum, reattest), jumlah escrow (Planck), dan nonce. Escrow minimum yang teramati: umumnya ≥3,5 FLOP; model besar bisa lebih tinggi (14B pernah mensyaratkan 7 FLOP).
3. **Tandatangani `computeChannel.forceOpen`** di Polkadot.js Apps (menu Extrinsics) memakai SubWallet-mu — seperti biasa, tanda tangan selalu olehmu sendiri.
4. **Jalankan sesi.** Runner/agent membuka sesi ke endpoint miner, miner mengakui channel (ack), satu giliran inference berjalan, transkrip diverifikasi, lalu *cooperative close*.
5. **Verifikasi settle di chain:** status channel `Closed`, ada tx settle, voucher bertambah tepat sebesar escrow, dan saldo bebasmu berkurang sebesar escrow + fee buka. Bila salah satu tidak cocok — jangan anggap settle.

Pengaman bila miner tidak merespons: channel yang tidak di-ack bisa direfund lewat `expireForceOpen` setelah deadline ack lewat; channel yang terbuka tanpa giliran bisa direfund lewat jalur timeout setelah durasi maksimumnya. Escrow tidak hilang, hanya tertahan — tapi waktu dan jatah harianmu hilang, jadi pemilihan miner adalah keputusan terpenting di bagian ini.

## 7. Claim faucet di hari berikutnya

1. **Tunggu jendelanya:** 24 jam sejak grant sebelumnya **masuk** (jam masuknya, bukan jam kamu mulai mencoba, dan bukan berganti hari kalender).
2. **Pastikan syarat belanja terpenuhi:** grant terakhir sudah dibelanjakan lewat sesi inference yang settle ≥0,5 FLOP. Tanpa ini, klaim ditolak walaupun jendela waktunya terbuka.
3. **Ulangi jalurmu di Bagian 3 persis sama**, dengan dua perbedaan:
   - **Nonce baru** — epoch milidetik terbaru, lebih besar dari nonce klaim sebelumnya.
   - **Signature baru** — tanda tangani ulang teks dengan nonce baru itu di Polkadot.js (signature lama tidak berlaku untuk nonce baru).
4. Jalankan loop lagi sampai grant masuk, verifikasi +10 di chain, lalu belanjakan lagi. Begitu seterusnya selama fase testnet berjalan.

## 8. Catatan penting

- **Keamanan wallet di atas segalanya.** Tidak ada aktivitas onchain, connect wallet, atau tanda tangan apa pun yang boleh dilakukan pihak lain atas namamu. Seed phrase, private key, password, PIN, OTP, token sesi, dan file keystore **tidak pernah** diketik di chat, tidak pernah dikirim ke siapa pun — termasuk yang mengaku admin/support FLOP. Tanda tangan selalu kamu lakukan sendiri di wallet-mu.
- **Jangan biasakan menandatangani teks tanpa membaca.** Phisher mengeksploitasi orang yang terbiasa asal tanda tangan. Selalu baca teks yang kamu tandatangani, cocokkan format dan alamatnya karakter per karakter, dan tolak teks apa pun di luar format klaim ini — satu karakter berbeda berarti teks yang berbeda.
- **Hanya domain resmi.** Faucet dan dokumentasi resmi hanya di `flop.network` / `faucet.flop.network`; penandatanganan hanya di `polkadot.js.org`. Situs "claim", "airdrop", atau "mint" lain yang meminta connect/sign patut dicurigai sebagai drainer — ada situs peniru yang sudah ditandai komunitas; jangan tanda tangani apa pun dari tautan yang tidak kamu verifikasi sendiri.
- **Satu peserta, satu skor.** Aturan resmi fase berskor: hanya permintaan independen yang dihitung. Memecah aktivitas ke banyak wallet untuk menggandakan hasil bertentangan dengan aturan mainnya.
- **503 dan 429 adalah cuaca, bukan vonis.** Keduanya berarti "coba lagi nanti", dan protokol resminya memang memerintahkan mengulang nonce yang sama sampai ada hasil final. Yang kalah adalah yang berhenti di percobaan ke-50.
- **Verifikasi semua klaim dari chain.** Tangkapan layar, pengakuan orang, dan bahkan log loop bisa salah atau tertinggal. Angka yang berlaku adalah yang terbaca dari RPC/explorer: saldo bebas, jumlah voucher, status channel, dan nomor bloknya.
- **Jangan mengejar jalan pintas berbayar.** Tidak ada "jasa percepat klaim" yang sah. Siapa pun yang menjual akses faucet atau meminta bayaran untuk "membukakan antrean" sedang menipumu — antrean dibuka oleh ketekunan loop, bukan oleh uang.

---

*Tutorial ini adalah catatan lapangan independen dari praktik di FLOP Testnet (fase Agent berskor, mulai blok 448.897). Angka batas (cap, cooldown, syarat belanja) dibaca dari `faucet.flop.network/limits` dan dapat berubah sewaktu-waktu oleh tim FLOP — selalu baca ulang endpoint itu sebelum klaim.*
