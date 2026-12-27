# BTCUSDm M1 Scalping Expert Advisor for MetaTrader 5

[![MetaTrader 5](https://img.shields.io/badge/Platform-MetaTrader%205-blue)](https://www.metatrader5.com/)
[![Language](https://img.shields.io/badge/Language-MQL5-orange)](https://www.mql5.com/en/docs)
[![License](https://img.shields.io/badge/License-GPL--3.0-green.svg)](LICENSE)

Source code **MQL5** untuk Expert Advisor BTCUSDm dengan eksekusi pemicu **M1**, konteks struktur **M5**, dan konteks arah **M15/H1** pada **MetaTrader 5**. Build ini difokuskan pada kompatibilitas akun mikro dengan pengamanan risiko tetap aktif.

## Ringkasan build

v5.56 melanjutkan cabang **Hybrid M1 Execution + M5 Structure + M15/H1 Context** dari v5.53. Build ini ditujukan untuk memperbaiki kompatibilitas eksekusi akun mikro tanpa menonaktifkan pengamanan utama.

**File EA:** `BTCUSDmM1.mq5`

**Simbol sasaran:** `BTCUSDm`

**Chart yang digunakan:** M1

**Arsitektur sinyal:** M1 entry trigger, M5 structural context, M15/H1 directional context.

> Catatan: angka default v5.56 merupakan profil uji yang lebih longgar untuk equity kecil. Angka tersebut bukan jaminan profit atau jaminan setiap sinyal dapat dieksekusi.

## Perbaikan inti pada v5.56

### 1. Tidak menghitung spread dua kali dalam risiko

Pada v5.53, nilai spread ekuivalen uang ditambahkan ke hasil `OrderCalcProfit(entry → stop)` untuk:

- estimasi risiko posisi baru;
- pemeriksaan minimum lot broker;
- risiko posisi terbuka;
- risiko pending order;
- estimasi risiko pada jalur order manual;
- biaya target bersih pada sebagian pemeriksaan kandidat.

Untuk BUY, kalkulasi memakai harga entry Ask dan stop di bawah pasar. Untuk SELL, kalkulasi memakai harga entry Bid dan stop di atas pasar. Pergerakan dari harga eksekusi ke stop sudah merepresentasikan kerugian harga pada sisi quote tersebut. Karena itu, menambahkan ekuivalen spread sekali lagi pada risiko tunai dapat membebani estimasi secara ganda.

v5.56 menggunakan:

`Risk to hard floor = max(0, -OrderCalcProfit(entry, hardFloor)) + commission + slippage reserve`

Spread **tidak dihapus sebagai proteksi**. Spread masih diperiksa melalui:

- batas spread absolut;
- dynamic spread limit;
- rasio spread terhadap jarak TP;
- jarak minimum SL/TP sesuai spesifikasi broker.

Nilai ekuivalen spread tetap dapat ditampilkan sebagai diagnostik, tetapi tidak ditambahkan lagi ke nominal kerugian yang telah dihitung dari entry sampai stop.

### 2. Risiko posisi terbuka dan pending order

`AccountSymbolOpenRisk()` tetap memeriksa posisi/pending order pada simbol yang sama lintas Magic Number. Untuk setiap eksposur dengan SL yang terukur, v5.56 menggunakan kerugian dari harga entry ke stop ditambah komisi serta cadangan slippage. Tidak ada tambahan spread kedua.

Posisi atau pending order tanpa SL masih dapat memblokir entry jika `InpBlockIfExistingPositionNoSL=true`. Ini merupakan pengaman yang disengaja.

### 3. Profil default akun mikro

| Input | Default v5.56 | Makna |
|---|---:|---|
| `InpLot` | 0.01 | Volume awal yang diminta |
| `InpMaxPositions` | 4 | Maksimum posisi milik EA ini |
| `InpTPMinUSD` | 0.40 | Target bersih minimum |
| `InpMaxRiskUSD` | 5.00 | Plafon risiko nominal per posisi |
| `InpMaxRiskEquityPct` | 5.00% | Batas risiko per posisi berdasarkan equity |
| `InpM1TransitionRiskFactor` | 0.85 | Faktor risiko untuk M1 transition |
| `InpAccountMaxSymbolRiskUSD` | 10.00 | Plafon risiko gabungan simbol |
| `InpAccountMaxSymbolRiskEquityPct` | 15.00% | Batas risiko gabungan berdasarkan equity |
| `InpHardFloorMultiplier` | 1.80 | Hard Floor broker terhadap virtual SL |
| `InpMinRR` | 0.80 | Minimum reward/risk |

Rumus batas risiko per posisi:

`position budget = min(InpMaxRiskUSD, equity × InpMaxRiskEquityPct / 100)`

Rumus batas risiko gabungan simbol:

`account symbol budget = min(InpAccountMaxSymbolRiskUSD, equity × InpAccountMaxSymbolRiskEquityPct / 100)`

Setiap posisi baru harus lolos kedua pagar tersebut. Empat posisi merupakan batas jumlah, bukan jaminan empat posisi akan selalu dibuka. Jika risiko gabungan tidak mencukupi, entry berikutnya tetap ditolak.

**Contoh equity $5:** batas posisi 5% = $0.25 dan batas gabungan 15% = $0.75. Jika risiko aktual satu lot minimum sampai hard floor melebihi $0.25 setelah komisi/slippage, EA tetap menolak. Margin $0.25 hanya menunjukkan kebutuhan margin broker, bukan potensi rugi hingga SL.

### 4. Biaya target dan spread

Komponen biaya tunai yang dimasukkan ke perhitungan target bersih adalah:

- komisi round-turn sesuai input;
- cadangan slippage per posisi.

Spread tetap menjadi filter pasar terpisah. Dengan cara ini spread tidak dibebankan lagi sebagai biaya tunai kedua setelah entry menggunakan Ask/Bid. `InpMaxCostToTPPct` tetap membatasi biaya tunai eksplisit terhadap target bersih.

## Sistem kerja

1. **M1 signal engine** mencari pullback, breakout, sweep dan momentum dari candle M1 tertutup.
2. **M5 structural context** menilai arah, volatilitas, struktur dan kondisi breakout/pullback.
3. **M15/H1 context** menilai arah lebih besar dan membatasi countertrend ekstrem.
4. **Market filters** memeriksa spread absolut/dinamis, biaya, berita, volume dan zona struktur sesuai setup.
5. **Risk sizing** menghitung virtual SL dan broker hard floor 1.8×, kemudian meminta `OrderCalcProfit()` menghitung estimasi kerugian pada volume yang akan dikirim.
6. **Account exposure** menjumlahkan risiko posisi dan pending order BTCUSDm lintas Magic Number.
7. **Margin check** memeriksa `OrderCalcMargin()` secara terpisah dari risiko SL.
8. **Order execution** mengirim order setelah semua pemeriksaan lulus.
9. **Position management** menjalankan virtual SL, broker hard floor, break-even dan trailing sesuai konfigurasi.
10. **CML/diagnostics** mencatat kandidat, keputusan, transaksi dan status server.

## Perbedaan margin dan risiko

- **Margin** adalah dana jaminan yang diminta broker agar posisi dapat dibuka.
- **Risiko posisi** adalah estimasi kerugian dari harga entry hingga level stop yang digunakan EA.
- **Biaya transaksi** meliputi komisi dan kemungkinan slippage; spread juga dipantau sebagai kondisi pasar.

Karena itu, margin 0.25 USD untuk 0.01 lot tidak berarti risiko sampai hard floor juga 0.25 USD. EA hanya boleh menerima entry jika perhitungan kerugian sampai hard floor masih berada di bawah anggaran risiko.

## Instalasi

1. Buka MetaTrader 5 → `File` → `Open Data Folder`.
2. Salin file `.mq5` ke `MQL5/Experts/`.
3. Buka MetaEditor dan compile.
4. Pasang EA pada chart `BTCUSDm`, timeframe M1.
5. Pastikan Algo Trading aktif.
6. Isi token Telegram baru melalui Inputs jika Telegram digunakan. Jangan menaruh token aktif langsung di source.
7. Jalankan Strategy Tester pada real ticks dan lanjutkan ke akun demo sebelum real.

## Pemeriksaan sebelum live

- Simbol benar-benar `BTCUSDm` dan contract size/volume min/step sesuai spesifikasi akun.
- Mata uang akun sesuai asumsi konfigurasi (USD). Jika bukan USD, tinjau konversi dan tampilan nilai.
- `InpMaxRiskEquityPct`, `InpAccountMaxSymbolRiskEquityPct`, `InpMaxRiskUSD`, serta batas nominal gabungan dipahami.
- Posisi lain pada BTCUSDm memiliki SL terukur jika `InpBlockIfExistingPositionNoSL=true`.
- Spread berada di bawah absolute/dynamic cap dan spread-to-TP limit.
- CML/CSV dapat ditulis atau opsi fail-closed disetel sesuai kebutuhan.
- Hard Floor broker dan virtual SL benar-benar terpasang/terpulihkan setelah order.

## Catatan risiko akun mikro

Profil default 5% per posisi dan 15% risiko gabungan tergolong agresif. Pada equity $5, anggaran nominalnya kecil; bila jarak hard floor, biaya dan slippage membutuhkan risiko lebih tinggi, EA akan tetap menolak. Jangan menaikkan persentase atau menonaktifkan hard floor semata-mata untuk memaksa order.

Saya bukan penasihat keuangan. Selalu uji di Strategy Tester dan demo, terutama untuk memastikan estimasi `OrderCalcProfit()` cocok dengan kontrak BTCUSDm pada server broker yang digunakan.

## Batas verifikasi build

Source telah diperiksa secara statis setelah perubahan. File belum dikompilasi dengan MetaEditor dan belum menjalani Strategy Tester pada terminal broker. Karena itu, belum ada klaim bahwa build bebas error kompilasi atau telah terbukti profitable.

---

## Hak cipta dan lisensi

Copyright (c) 2026 TjokoToekang

Project ini dilisensikan di bawah **GNU General Public License v3.0 (GPL-3.0)**.
Penggunaan, fork, dan modifikasi boleh dilakukan selama hasil turunan yang didistribusikan
tetap berada di bawah GPL-3.0 dan menyertakan source code serta pemberitahuan lisensi.

Project disediakan **sebagaimana adanya**, tanpa jaminan apa pun. Trading berisiko;
pengguna bertanggung jawab atas pengujian, konfigurasi, kepatuhan, dan kerugian yang dapat timbul.
