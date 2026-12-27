# BTCUSDm M1 Scalping Expert Advisor for MetaTrader 5

[![MetaTrader 5](https://img.shields.io/badge/Platform-MetaTrader%205-blue)](https://www.metatrader5.com/)
[![Language](https://img.shields.io/badge/Language-MQL5-orange)](https://www.mql5.com/en/docs)
[![License](https://img.shields.io/badge/License-GPL--3.0-green.svg)](LICENSE)

Source code **MQL5** untuk Expert Advisor BTCUSDm yang menggunakan eksekusi pemicu **M1**, pembacaan struktur **M5**, dan konteks arah **M15/H1** pada **MetaTrader 5**. Project ini ditujukan untuk scalping BTCUSDm di chart M1.

**Instrument:** `BTCUSDm`

**Platform:** MetaTrader 5 / MQL5

**Primary timeframe:** M1

**Structural timeframe:** M5

**Context timeframes:** M15 dan H1

## 1. Ringkasan

Source ini mengubah alur entry dari evaluasi utama M5 menjadi **pemicu entry M1**, sambil mempertahankan M5 sebagai pembaca struktur dan M15/H1 sebagai konteks arah. Mesin risiko, proteksi posisi, kalender berita, spread, biaya transaksi, CML M5, SMC, ORB, Telegram, dan jurnal transaksi tetap menjadi bagian EA.

EA ditujukan untuk:

- Simbol: `BTCUSDm`
- Chart tempat EA dipasang: **M1**
- Akun: Standard USD
- Contract size yang diharapkan: 1.00 BTC per 1.00 lot (tetap divalidasi terhadap spesifikasi broker saat inisialisasi)

EA menolak inisialisasi bila simbol, timeframe chart, mata uang akun, atau contract size tidak sesuai.

## 2. Arsitektur timeframe

| Timeframe | Peran | Data yang dipakai |
|---|---|---|
| M1 | Pemicu dan penjadwalan entry utama | Candle M1 tertutup, ATR/EMA/RSI M1, micro-structure, tick-volume relatif, konfirmasi tick |
| M5 | Struktur dan fallback | EMA/ATR/ADX M5, arah struktural, pullback/breakout/sweep/retest M5, konteks stop |
| M15 | Konteks menengah | Skor arah, swing high/low, zona hambatan, ruang target |
| H1 | Konteks arah besar | Validasi countertrend dan hard-block konflik ekstrem |
| H4/D1 | Informasi/dashboard | Konteks laporan; bukan trigger utama entry |

Indikator MTF dibaca dari candle tertutup pada masing-masing timeframe. M1 menjadi pemicu; M5/M15/H1 tidak diganti menjadi M1.

### Siklus entry M1

1. Saat candle M1 baru terbuka, EA mengambil candle M1 terakhir yang sudah tertutup.
2. Model M1/M5/M15/H1 diperbarui.
3. EA memindai BUY dan SELL menggunakan M1 primary engine.
4. Entry dievaluasi pada jendela awal candle M1 yang baru. Default `InpEntryWindowSec = 50` detik; kode membatasi jendela ke maksimum 59 detik.
5. Penolakan sementara seperti spread, konfirmasi tick, cooldown, atau slot posisi dapat dicoba ulang sesuai `InpRetryIntervalSec` selama jendela masih aktif.
6. Setelah evaluasi final, keputusan ditulis ke jurnal M1.

### Fallback struktural M5

Setup M5 tetap dipertahankan. Fallback struktural hanya tersedia ketika candle M5 tertutup baru telah membentuk kesempatan baru. Satu pola M5 tidak dieksekusi ulang pada setiap satu-menit candle selama candle M5 yang sama. Bila pemicu M1 tersedia, pemicu M1 mendapat prioritas.

## 3. Kelonggaran sinyal M1

Kelonggaran diterapkan pada **kualitas sinyal**, bukan pada proteksi risiko atau pemeriksaan broker.

### M1 Primary Engine

Engine utama mengenali empat kelompok:

- `M1 PULLBACK`: harga kembali ke area EMA cepat M1 dan candle tertutup kembali searah.
- `M1 BREAKOUT`: close menembus micro-structure M1.
- `M1 SWEEP`: sweep dan reclaim wick di sekitar low/high beberapa candle M1.
- `M1 MOMENTUM`: candle searah dengan kemajuan harga relatif terhadap candle sebelumnya.

Setiap tipe tetap mengikuti tombol konfigurasi lama:

- `InpUsePullback`
- `InpUseBreakout`
- `InpUseSweep`
- `InpUseMomentum`

Pemicu M1 menggunakan penilaian kualitas gabungan dari body, lokasi close, kemajuan harga lokal, dan volume relatif. Tidak semua komponen lunak harus lolos sekaligus. Default skor minimal adalah dua komponen kualitas dari empat, dengan arah candle yang jelas dan pemeriksaan anti-chase tetap aktif.

Parameter utama:

| Input | Default | Fungsi |
|---|---:|---|
| `InpM1PrimaryEngineEnable` | `true` | Mengaktifkan M1 sebagai pemicu utama |
| `InpM1PrimaryMinBodyATR` | 0.14 | Ukuran body awal terhadap ATR M1 |
| `InpM1PrimaryMinCloseLocation` | 0.54 | Kualitas posisi close pada candle |
| `InpM1PrimaryMinRelativeVolume` | 0.80 | Nilai volume normal sebagai satu unsur skor |
| `InpM1PrimaryHardMinRelativeVolume` | 0.55 | Volume sangat rendah; masih perlu price action yang kuat |
| `InpM1PrimaryPullbackATR` | 0.30 | Toleransi sentuh EMA untuk pullback M1 |
| `InpM1PrimarySweepWickPct` | 0.32 | Proporsi wick untuk sweep M1 |
| `InpM1PrimaryStructureBars` | 3 | Lookback micro-structure, dibatasi 2–5 candle |

Jika data baseline tick-volume belum tersedia, `InpM1VolumeFallbackWhenUnavailable = true` memakai nilai netral untuk penilaian sementara dan menulis `m1_volume_available=0` ke CSV. Nilai netral ini **bukan** klaim volume aktual. Jika data tersedia tetapi sangat rendah, sinyal tetap memerlukan candle/price action yang lebih kuat.

### Konteks M5

- Bila skor M5 searah entry berada di atas `InpM1MinM5ContextScore` (default -0.15), setup M1 dapat lanjut ke konteks M15/H1.
- Konflik M5 yang lebih besar tidak otomatis diterima. EA memerlukan validasi `M1 TRANSITION`.
- M1 transition default membatasi konflik M5 hingga -0.70, meminta M15 sekurang-kurangnya -0.10, H1 sekurang-kurangnya -0.50, ADX M5 di atas hard floor, body M1 minimum 0.18 ATR, aktivitas M1 moderat bila tersedia, serta progres harga.
- Sedikitnya salah satu dari M15/H1 harus tidak negatif. Bila keduanya berlawanan, transisi ditolak.
- Transisi yang lolos menggunakan faktor risiko `InpM1TransitionRiskFactor = 0.60`.

### Konteks M15 dan H1

- M15 neutral band default: -0.07.
- Konflik M15 sampai batas keras -0.25 tetap ditolak.
- Konflik ringan dapat diterima oleh jalur M1 primary/transition atau melalui dukungan fast-bias dan M5; faktor risiko default 0.80.
- H1 bukan veto mutlak untuk konflik moderat. M1 structural trigger dapat mengambil kondisi countertrend terbatas dengan konteks M5/M15 yang memadai.
- H1 dengan skor kontra mencapai hard-block default 0.95 tetap ditolak.

### ADX dan konfirmasi tick

- ADX M5 di bawah 8 tetap hard block.
- ADX 8–12 dapat diterima untuk sinyal M1 yang memiliki kualitas candle/volume memadai; risiko dikurangi dengan `InpLowADXRiskFactor = 0.70`.
- ADX normal tetap 12.
- Tick confirmation default 2 detik dan gerak minimum 1 point. Penolakan tick bersifat sementara dan dapat diulang dalam jendela M1.

## 4. Proteksi yang tetap aktif

Kelonggaran sinyal tidak menghapus batas keselamatan berikut:

1. Izin Algo Trading terminal, izin EA, dan izin trading akun.
2. News filter USD berdampak tinggi beserta pre/post-news cooldown. Jika kalender tidak tersedia dan fail-closed aktif, entry ditahan (kecuali mode Strategy Tester sesuai logika sumber).
3. Spread maksimum absolut dan dynamic spread intelligence.
4. Batas biaya transaksi terhadap target dan spread terhadap jarak TP.
5. Minimum reward/risk bersih (`InpMinRR = 0.80`) serta batas TP bersih minimum/maksimum.
6. Pemeriksaan spesifikasi simbol, volume step, tick size, stop/freeze level, dan contract size.
7. Perhitungan risiko menggunakan `OrderCalcProfit()` sampai hard floor.
8. Pemeriksaan margin menggunakan `OrderCalcMargin()`.
9. Batas risiko per posisi: maksimum absolut USD dan persentase equity (default 2%, nilai lebih kecil yang berlaku).
10. Batas risiko gabungan posisi/pending BTCUSDm (default maksimum 3% equity atau USD 10, menggunakan nilai yang lebih kecil).
11. Virtual SL dan emergency broker hard floor tetap aktif. `InpHardFloorMultiplier` default 1.80.
12. Posisi asing tanpa SL yang dapat diukur tetap dapat menahan entry sesuai `InpBlockIfExistingPositionNoSL`.
13. Satu posisi per Magic tetap dijaga melalui `InpMaxPositions`.
14. Manajemen break-even, trailing, batas umur posisi, dan pemeriksaan progres tetap berjalan.

Diskon risiko antar-kondisi menggunakan faktor terendah (paling konservatif), bukan mengalikan semua diskon satu per satu. Batas risiko absolut, equity, hard floor, risiko akun, dan margin tetap menjadi pemeriksaan mandiri.

M1 menggunakan ATR M1 sebagai dasar virtual stop dengan floor volatilitas M5. Setup struktural fallback M5 menggunakan ATR/struktur M5. Broker hard floor tetap 1.80 kali jarak virtual stop.

## 5. Pengumpulan data dan pembelajaran

### M1 recorder

Default aktif (`InpM1RecorderEnable = true`). Dua file baru ditulis ke folder Files terminal:

- `..._M1_Hybrid_v553_<login>_<magic>_Market.csv`
- `..._M1_Hybrid_v553_<login>_<magic>_Decisions.csv`

`Market.csv` mencatat candle M1 tertutup, OHLC, tick-volume, bid/ask/spread, ATR/EMA/RSI M1, relative volume dan availability-nya, skor M1/M5/M15/H1, ADX M5, bias, dan status kesiapan model.

`Decisions.csv` mencatat hasil evaluasi, execution stage, arah/setup terpilih, evaluasi BUY/SELL, konteks entry, status/alasan penolakan, spread, bid/ask, lot, risk budget, ATR M1/M5, dan skor M15/H1.

Kegagalan M1 recorder hanya menghasilkan peringatan log; tidak mematikan trading.

### CML M5

CML asli tetap bekerja pada candle M5 untuk market bars, kandidat struktural, shadow outcomes, dan pembelajaran konservatif. Outcome shadow tetap dinilai dari OHLC M5; sampel ambigu (TP dan SL tersentuh pada candle yang sama) tidak dipaksa menjadi win/loss.

Statistik shadow M5 **tidak digunakan untuk mengubah risiko setup M1**, karena horizon sampel M5 bukan horizon hasil M1. M1 dicatat terpisah melalui Market/Decisions CSV dan Trade Journal aktual. Ini menjaga statistik dua timeframe tidak tercampur.

Prefix CML dan namespace terminal Global Variables dipisahkan ke `v553` agar tidak tercampur dengan v5.50/v5.51/v5.52 sebelumnya.

### Trade Journal

Trade Journal tetap mencatat deal yang benar-benar terjadi, termasuk setup `M1 PULLBACK`, `M1 BREAKOUT`, `M1 SWEEP`, `M1 MOMENTUM`, setup struktural M5, dan transaksi manual sesuai opsi jurnal.

## 6. File output dan lokasi data

Default lokasi:

`MT5 → File → Open Data Folder → MQL5 → Files`

Jika `InpM1RecorderUseCommonFiles = true`, M1 CSV disimpan pada Terminal Common Files. Lokasi CML M5 dikendalikan secara terpisah oleh `InpCML_UseCommonFiles`.

Jangan mengedit atau menghapus CSV saat EA sedang menulis. Hentikan EA terlebih dahulu sebelum mengarsipkan file.

## 7. Pemasangan

1. Buka MT5 dan pilih akun Standard USD yang sesuai.
2. Buka chart `BTCUSDm` dan ubah timeframe ke M1.
3. Salin file `.mq5` ke `MQL5/Experts`.
4. Buka MetaEditor, buka file, lalu tekan F7 untuk compile.
5. Pastikan tidak ada error compile. Periksa warning secara manual.
6. Kembali ke MT5, Navigator → Expert Advisors → Refresh, lalu pasang EA pada chart `BTCUSDm M1`.
7. Aktifkan Algo Trading. Periksa tab Experts dan Journal.
8. Untuk Telegram, masukkan token bot baru dan Chat ID pada Inputs. Token dibiarkan kosong di source; jangan memasukkan token lama yang pernah dibagikan.
9. Pastikan file M1 Market/Decisions dan CML M5 dibuat di folder Files.

## 8. Konfigurasi awal yang disarankan untuk pengujian

Gunakan default terlebih dahulu. Hindari menyesuaikan banyak input sekaligus.

| Input | Default awal |
|---|---:|
| `InpLot` | 0.01 |
| `InpEntryWindowSec` | 50 |
| `InpCooldownSec` | 15 |
| `InpRetryIntervalSec` | 2 |
| `InpHardMinADX` / `InpMinADX` | 8 / 12 |
| `InpM15NeutralBand` | 0.07 |
| `InpMaxM15CounterScore` | 0.25 |
| `InpM1MinM5ContextScore` | -0.15 |
| `InpM1TransitionMaxM5CounterScore` | 0.70 |
| `InpM1TransitionRiskFactor` | 0.60 |
| `InpHardFloorMultiplier` | 1.80 |
| `InpMaxRiskEquityPct` | 2.00% |
| `InpAccountMaxSymbolRiskEquityPct` | 3.00% |
| `InpAccountMaxSymbolRiskUSD` | 10.00 |

Nilai ini merupakan titik awal pengujian, bukan parameter yang sudah dioptimalkan atau jaminan profit.

## 9. Pengujian sebelum akun real

1. Compile di MetaEditor.
2. Strategy Tester: simbol BTCUSDm, timeframe M1, model **Every tick based on real ticks** bila data tersedia.
3. Masukkan spread, komisi, swap, dan kondisi akun yang sesuai broker.
4. Bandingkan periode data yang sama dengan versi full M5 sebelumnya. Ukur jumlah trade, win rate, profit factor, net setelah biaya, expectancy, drawdown, average win/loss, slippage, dan jumlah penolakan per alasan.
5. Periksa M1 Decisions CSV untuk memastikan entry tidak terlalu sering tertahan oleh MTF, volume, tick, spread, risk, atau margin.
6. Uji di akun demo/forward test sebelum dipertimbangkan untuk akun real.

## 10. Batasan yang harus dipahami

- Source belum dikompilasi oleh MetaEditor pada lingkungan pembuat file ini. Pemeriksaan yang dilakukan adalah pemeriksaan statis; hasil compile wajib diverifikasi di MetaEditor.
- Strategy Tester tidak selalu menyediakan kalender berita live, DOM/L2, atau semua feed microstructure yang tersedia pada akun real. Bagian yang tidak tersedia akan mengikuti fallback/status sumber.
- Tick-volume adalah aktivitas tick dari feed broker, bukan volume perdagangan spot BTC global.
- M1/M5/M15/H1 menggunakan candle tertutup sehingga sinyal baru diproses setelah close; ini mengurangi perubahan sinyal intrabar tetapi dapat menambah keterlambatan.
- M1 recorder mencatat kondisi pasar dan keputusan. Outcome aktual dibaca dari Trade Journal; CML shadow tetap memakai horizon M5 dan tidak dicampur dengan hasil M1.
- Tidak ada jaminan bahwa timeframe M1 akan lebih profit atau selalu menghasilkan lebih banyak entry. Frekuensi dan hasil harus dibuktikan dari pengujian.
- Hard floor broker adalah proteksi darurat. Virtual SL memerlukan terminal/VPS aktif agar manajemen utama tetap berjalan.

---

Symbol: BTCUSDm
Required chart timeframe: M1

---

## Hak cipta dan lisensi

Copyright (c) 2026 TjokoToekang

Project ini dilisensikan di bawah **GNU General Public License v3.0 (GPL-3.0)**.
Penggunaan, fork, dan modifikasi boleh dilakukan selama hasil turunan yang didistribusikan
tetap berada di bawah GPL-3.0 dan menyertakan source code serta pemberitahuan lisensi.

Project disediakan **sebagaimana adanya**, tanpa jaminan apa pun. Trading berisiko;
pengguna bertanggung jawab atas pengujian, konfigurasi, kepatuhan, dan kerugian yang dapat timbul.
