# BTCUSDm M1 Scalping Expert Advisor for MetaTrader 5

[![MetaTrader 5](https://img.shields.io/badge/Platform-MetaTrader%205-blue)](https://www.metatrader5.com/)
[![Language](https://img.shields.io/badge/Language-MQL5-orange)](https://www.mql5.com/en/docs)
[![License](https://img.shields.io/badge/License-GPL--3.0-green.svg)](LICENSE)

Expert Advisor (EA) **MQL5** untuk trading BTCUSDm dengan strategi scalping pada timeframe **M1** di **MetaTrader 5 (MT5)**. Repositori ini menyediakan source code lengkap, dokumentasi konfigurasi, panel market, pencatatan trading, serta modul analitik untuk pengujian dan penggunaan yang terkontrol.

**File utama:** `BTCUSDmM1.mq5`

**Platform:** MetaTrader 5 / MQL5 Expert Advisor

**Instrument:** `BTCUSDm`

**Timeframe:** `M1` (one-minute chart)
**Tipe:** Scalping Expert Advisor / automated trading bot

## Fitur utama

- Mesin entry scalping pada chart BTCUSDm M1.
- Filter gate, setup BUY/SELL, EMA, RSI, ATR, dan analisis multi-timeframe.
- Manajemen posisi, break-even, trailing stop, batas waktu posisi, dan deteksi spike.
- Dashboard chart berhalaman untuk indikator, bias, gate, posisi, performa, dan analitik market.
- Pencatatan CSV untuk candle M1, kandidat setup, keputusan entry, dan jurnal transaksi.
- Dukungan Telegram, volume profile, footprint proxy, DOM/market analytics, AURUM SMC, dan ORB.
- Kompatibel dengan workflow source build dan pengujian di Strategy Tester MetaTrader 5.

## Kata kunci pencarian

`MetaTrader 5 Expert Advisor` · `MT5 EA` · `MQL5 scalping bot` · `BTCUSDm M1` · `Bitcoin scalping EA` · `BTCUSDm automated trading` · `MetaTrader 5 Bitcoin Expert Advisor`

---

## 1. Tujuan project

Project ini mempertahankan mesin trading M1 dari source EA dasar, lalu menambahkan lapisan tampilan dan pencatatan agar aktivitas EA lebih mudah dipantau dan diuji.

Pemisahan modulnya adalah sebagai berikut:

1. **Mesin entry M1** — tetap memakai fungsi `Gate()`, `FindSetup()`, `TryEntry()`, dan `Execute()` dari source utama.
2. **Manajemen posisi** — tetap memakai pengelolaan posisi, break-even, trailing, batas waktu tahan, dan mekanisme spike yang sudah ada.
3. **Workspace chart** — panel informasi berhalaman yang menampilkan indikator, bias multi-timeframe, status gate, posisi, performa, serta analitik market.
4. **M1 Market Recorder** — menyimpan bar market M1, kandidat pola BUY/SELL, dan hasil evaluasi entry ke CSV.
5. **Modul pendukung** — Telegram, jurnal transaksi, DOM/market analytics, Aurum SMC, dan ORB tetap tersedia.

Recorder dan dashboard bersifat observasional. Kegagalan menulis file atau memperbarui panel tidak dijadikan syarat penolakan entry.

## 2. Ketentuan timeframe

EA wajib dipasang pada chart **BTCUSDm M1**. Jika chart menggunakan timeframe lain, inisialisasi EA dihentikan agar basis candle dan pencatatan tidak berjalan pada periode yang salah.

M1 adalah timeframe utama untuk:

- Candle pemicu setup.
- EMA 9 dan EMA 21 yang digunakan oleh detektor setup.
- ATR 14 dan RSI 7 untuk filter jarak harga, volatilitas, dan kondisi ekstrem.
- Jendela entry per candle.
- Spike detection dan penyimpanan tick.
- Market recorder, kandidat setup, serta audit keputusan.
- Volume profile dan footprint proxy dengan lookback yang dinyatakan dalam candle M1.

**Konteks multi-timeframe asli tetap dipertahankan.** Source utama menggunakan M1, M5, M15, H1, H4, dan D1. Nilai tersebut tidak dipindahkan semua ke M1 karena akan mengubah cara strategi lama membaca arah market.

Catatan indikator:

- EMA/ATR/RSI pada `g_tf[0]` berasal dari M1.
- Skor arah gabungan tetap memakai bobot M1 20%, M5 40%, M15 25%, dan H1 15%.
- ADX M5 tetap menjadi nilai yang dipakai oleh filter entry lama.
- ADX M1 ditambahkan untuk tampilan dan pencatatan saja. Nilainya tidak digunakan untuk meloloskan atau menolak order.
- H4 dan D1 tetap menjadi konteks laporan jangka lebih panjang.
- SMC tetap menggunakan timeframe yang dipilih pada Inputs. SMC merupakan modul visual/analisis, bukan pengganti setup scalper.

## 3. Logika entry yang dipertahankan

### 3.1 Urutan evaluasi

Alur order otomatis tetap:

`OnTick M1 → UpdateModel() → TryEntry() → Gate() → FindSetup() → filter teknikal → Execute()`

Urutan gerbang umum:

1. Data indikator wajib tersedia.
2. Trading otomatis di Inputs harus aktif.
3. Terminal, program MQL, dan akun harus mengizinkan trading.
4. Batas posisi milik Magic Number EA harus tersedia.
5. Untuk akun netting, posisi asing pada simbol yang sama tetap dapat menahan scalper.
6. Pending ORB pada akun netting dapat menahan scalper sesuai pengaturan ORB.
7. Jam yang tercantum pada `InpBlockHours` tidak boleh aktif.
8. News filter USD berdampak tinggi tidak boleh sedang aktif.
9. Pemeriksaan jeda sesi broker dan waktu tunggu setelah pasar buka tetap berlaku.
10. Cooldown setelah posisi ditutup harus selesai.
11. Bias, konteks M5, pola M1, RSI, jarak EMA, ADX, spike, tick confirmation, biaya, SL/TP, dan margin harus lolos.

### 3.2 Deteksi setup pada candle M1 tertutup

| Setup | Kriteria utama pada source dasar |
|---|---|
| `PULLBACK EMA` | EMA 9 dan EMA 21 searah; harga menyentuh area EMA cepat dengan toleransi 0,20 ATR M1; candle tertutup kembali di sisi EMA yang sesuai arah. |
| `BREAKOUT` | Close candle M1 melewati ekstrem empat candle sebelumnya; body minimal 0,22 ATR M1. |
| `SWEEP REVERSAL` | Menyapu level ekstrem enam candle sebelumnya, reclaim level tersebut, dan wick minimal 40% dari range candle. |
| `MOMENTUM CONTINUATION` | EMA cepat/lambat searah, close berada pada sisi EMA cepat yang sesuai arah, body minimal 0,22 ATR M1 dan minimal 38% dari range. |
| `SPIKE PULLBACK` | Dikelola oleh modul spike tersendiri: mendeteksi gerak cepat, menunggu retracement, lalu mencari pantulan. |

Deteksi kandidat recorder untuk BUY dan SELL berjalan terpisah. Hasil kandidat tersebut hanya catatan pola awal, bukan bukti bahwa seluruh gate dan perhitungan risiko telah lolos.

### 3.3 Filter arah dan indikator

- Bias arah menggunakan bobot MTF yang berasal dari source dasar.
- Bias di bawah `InpMinBias` menghasilkan status menunggu.
- Skor M5 yang terlalu berlawanan dapat menolak arah entry.
- Candle spike yang terlalu besar dilewati.
- RSI M1 ekstrem dapat menolak entry sesuai arah.
- Harga yang terlalu jauh dari EMA lambat M1 dibanding ATR M1 ditolak.
- ADX M5 minimum diterapkan pada setup selain `SWEEP REVERSAL` dan `MOMENTUM CONTINUATION`, sesuai kondisi source dasar.
- Jika `InpTickConfirmSec` lebih besar dari nol, arah pergerakan harga dibandingkan dengan harga beberapa detik sebelumnya.

### 3.4 Jendela evaluasi M1

EA memproses candle M1 baru dan mengizinkan percobaan selama `InpEntryWindowSec`. Default-nya 55 detik. Spread dan tick confirmation dapat dicoba ulang selama jendela tersebut. Keputusan yang sudah final tidak diulang sampai candle M1 berikutnya.

## 4. Perhitungan risiko dan pengelolaan posisi

Default source dasar yang dipertahankan:

- Lot awal: 0,01.
- Batas risiko nominal per posisi: USD 5,00.
- Target bersih: USD 0,40 sampai USD 3,00.
- Minimum reward/risk bersih: 0,80.
- SL berbasis ATR M1, dengan batas minimum yang memperhitungkan spread dan stop level broker.
- TP berbasis ATR M1 dan dibatasi oleh `InpMaxTPATR`.
- Komisi dan cadangan slippage masuk ke perhitungan biaya.
- Spread dibandingkan dengan batas nominal dan proporsi terhadap jarak TP.
- Ruang menuju swing M15 diperiksa agar target tidak ditempatkan menembus hambatan yang sudah terukur.
- Margin diperiksa sebelum order dikirim.

Manajemen posisi:

- Break-even dimulai pada progres TP `InpBEAt`.
- Trailing dimulai pada progres TP `InpTrailAt`.
- Jarak trailing mengikuti `InpTrailGap`.
- `InpMaxHoldMin` menentukan batas umur posisi. Nilai 0 menonaktifkan batas waktu tersebut.

Versi ini tidak menambahkan lot otomatis, tidak mengganti metode SL M1, dan tidak menerapkan risk model lama pada mesin entry. Batas dan formula tetap mengikuti source dasar.

## 5. Workspace informasi pada chart

Panel dibuat menggunakan `CCanvas` dan dapat dibagi menjadi beberapa halaman.

Informasi yang ditampilkan:

- Simbol, timeframe, waktu server, sesi lokal, sisa waktu candle M1.
- Bid, Ask, spread, bias gabungan, dan status entry terakhir.
- Status AutoTrading, News Filter, dan jam blokir.
- EMA 9/21, ATR, RSI, skor arah untuk M1/M5/M15/H1/H4/D1.
- ADX M1 untuk monitor dan ADX M5 yang dipakai oleh filter entry baseline.
- Status setup pullback, breakout, sweep, momentum, dan spike.
- Nilai lot, target, risk cap, minimum RR, jendela entry, dan cooldown.
- Jumlah posisi EA, deteksi posisi asing, statistik harian, dan statistik jurnal.
- Counter hasil gate: ENTRY, SPREAD, BIAS, SETUP, FILTER, RISK, LIMIT, dan TICK.
- Status dan nama file M1 recorder.
- DOM, delta/CVD proxy, volume profile, simulasi liquidation, SMC, ORB, dan narasi market.

**Navigasi panel:** klik sisi kiri area panel untuk halaman sebelumnya dan sisi kanan untuk halaman berikutnya.

Jika `InpPanelEnable=false`, EA kembali menampilkan teks informasi melalui fungsi `Comment()`.

## 6. M1 Market Recorder

Recorder berjalan pada candle M1 tertutup. Ia tidak dipakai untuk menentukan apakah entry diizinkan.

### 6.1 File yang dibuat

Tiga file CSV akan dibuat:

| File | Isi |
|---|---|
| `..._Market.csv` | OHLC M1, tick volume, spread, Bid/Ask, EMA, ATR, RSI, ADX M1/M5, skor MTF, bias gabungan, DOM, delta/CVD proxy, VPOC/VAH/VAL, sesi, dan kesiapan model. |
| `..._Candidates.csv` | Satu catatan BUY dan satu SELL untuk setiap candle M1 yang diproses; berisi apakah pola awal ditemukan, nama setup, skor, indikator, harga candle, body, range, dan volume. |
| `..._Decisions.csv` | Keputusan akhir mesin entry untuk candle tersebut, kode hasil, arah, status, spread, ATR, ADX, dan tahap keputusan. |

Nama file dibentuk dari prefix, nomor login akun, dan Magic Number. Formatnya antara lain:

```text
BTCUSDm_M1_Intelligence_v555_<login>_<magic>_Market.csv
BTCUSDm_M1_Intelligence_v555_<login>_<magic>_Candidates.csv
BTCUSDm_M1_Intelligence_v555_<login>_<magic>_Decisions.csv
```

### 6.2 Lokasi penyimpanan

Default `InpM1RecorderUseCommonFiles=false` menyimpan file di:

```text
MT5 Data Folder/MQL5/Files/
```

Jika diubah menjadi `true`, lokasi menjadi:

```text
Terminal/Common/Files/
```

Folder dapat dibuka dari MT5 melalui **File → Open Data Folder**.

### 6.3 Perilaku recorder

- `InpM1RecorderEnable` mengaktifkan atau mematikan keseluruhan recorder.
- `InpM1RecordMarketBars` mengatur penyimpanan candle dan indikator market.
- `InpM1RecordSetupCandidates` mengatur penyimpanan deteksi pola BUY/SELL.
- `InpM1RecorderFlushEachRow` memaksa flush setelah satu baris ditulis untuk mengurangi risiko kehilangan data.
- Jika file tidak dapat dibuka atau ditulis, status recorder menampilkan error dan trading tetap mengikuti mesin entry baseline.
- Tidak ada backfill historis pada inisialisasi. Recorder mulai berjalan dari candle M1 tertutup yang terdeteksi setelah EA aktif.
- Counter pada panel menunjukkan jumlah record sejak instance EA berjalan. Jumlah baris keseluruhan dapat lebih besar karena file CSV lama tetap ditambahkan.

Kolom `raw_candidate` di Candidates berarti pola awal terdeteksi. Kolom tersebut bukan sinyal eksekusi, bukan transaksi, dan tidak berarti semua syarat Gate/risiko telah lolos.
Jika history indikator belum siap hingga jendela entry berakhir, audit keputusan mencatat hasil `FILTER` dengan status model belum siap. Jika data kembali tersedia sebelum jendela berakhir, mesin entry tetap mencoba sesuai alur source dasar.

## 7. Analitik market dan batas interpretasi data

Modul analitik yang sudah ada tetap dipakai:

- **DOM/L2:** membaca snapshot order book jika feed broker menyediakan data.
- **Delta/CVD:** dihitung sebagai proxy dari perubahan tick, bukan trade aggressor exchange yang terverifikasi.
- **Volume Profile:** memakai tick volume candle M1 sesuai `InpAnalyticsLookbackM1`.
- **Liquidation Map:** simulasi level hipotetis berdasarkan harga basis dan asumsi maintenance margin. Bukan data likuidasi exchange.
- **Options/Gamma:** feed CFD BTCUSDm tidak menyediakan option chain, implied volatility, options open interest, atau dealer positioning; statusnya memang N/A.

Informasi tersebut digunakan untuk analisis dan tampilan. Jangan menganggapnya sebagai data order-flow exchange yang lengkap.

## 8. Telegram dan keamanan kredensial

Kolom token dan Chat ID pada source hasil build dikosongkan. Isi melalui Inputs MT5:

- `InpTgEnable=true`
- `InpTgToken` = token bot Telegram
- `InpTgChatID` = Chat ID tujuan
- `InpReportMin` = interval laporan sesuai implementasi report yang ada
- `InpTgPhoto` = mengizinkan pengiriman screenshot chart

Tambahkan URL Telegram ke daftar WebRequest yang diizinkan di MT5 bila diminta oleh terminal.

Source yang sebelumnya diunggah memuat token bot secara langsung. Token tersebut sebaiknya dicabut melalui BotFather dan diganti dengan token baru. Jangan menaruh token aktif di source yang dibagikan atau disimpan pada repositori publik.

## 9. Aurum SMC dan ORB

### Aurum SMC

SMC tetap merupakan modul visual/analitik. Struktur, FVG, dan Order Block memakai timeframe yang dipilih pada Inputs. Modul ini tidak menggantikan generator sinyal scalper M1.

### Opening Range Breakout

ORB merupakan modul otomatis opsional yang terpisah dari scalper. Default `InpORBEnable=false`. Uji konfigurasi ORB secara terpisah pada akun demo sebelum mengaktifkannya. ORB memiliki Magic Number turunan dari `InpMagic + InpORBMagicOffset`.

## 10. Daftar konfigurasi Inputs

Nilai pada tabel di bawah merupakan default yang ditulis di source hasil build. Penjelasan singkat disertakan agar file `.set` dapat disesuaikan secara terkontrol.

### Trading

| Input | Default | Keterangan |
|---|---:|---|
| `InpEnableTrading` | `true` | Izin entry otomatis. |
| `InpAllowReal` | `true` | Mengizinkan akun real; validasi simbol/kontrak tetap aktif. |
| `InpMagic` | `7584701` | Magic Number scalper. |
| `InpLot` | `0.01` | Volume transaksi. |
| `InpDeviation` | `100` | Deviasi maksimum dalam points. |
| `InpMaxPositions` | `1` | Maksimum posisi yang memakai Magic Number EA ini. |

### Target dan risiko

| Input | Default | Keterangan |
|---|---:|---|
| `InpTPMinUSD` | `0.40` | Target profit bersih minimum. |
| `InpTPMaxUSD` | `3.00` | Batas target profit bersih. |
| `InpMaxRiskUSD` | `5.00` | Batas risiko nominal per posisi. |
| `InpMinRR` | `0.80` | Minimum reward/risk bersih. |
| `InpSLATR` | `1.30` | Pengali ATR M1 untuk SL. |
| `InpTPATR` | `1.15` | Pengali ATR M1 untuk target awal. |
| `InpMaxTPATR` | `4.00` | Jarak TP maksimum dalam ATR M1. |
| `InpCommissionPerLotUSD` | `0.0` | Komisi round-turn per lot. |
| `InpSlipReserveUSD` | `0.05` | Cadangan slippage per transaksi. |

### Filter dan waktu eksekusi

| Input | Default | Keterangan |
|---|---:|---|
| `InpMaxSpread` | `250.00` | Spread harga maksimum. |
| `InpMaxSpreadToTP` | `0.60` | Spread maksimum sebagai proporsi TP. |
| `InpMinSLSpread` | `2.00` | Jarak SL minimum terhadap spread. |
| `InpMinBias` | `10` | Ambang bias gabungan untuk menentukan arah. |
| `InpRSIMax` | `84.0` | Ambang RSI ekstrem. |
| `InpMaxEMADistATR` | `3.50` | Batas jarak harga dari EMA lambat dalam ATR. |
| `InpSpikeATR` | `4.00` | Candle yang terlalu besar dilewati. |
| `InpEntryWindowSec` | `55` | Jendela evaluasi setiap candle M1. |
| `InpCooldownSec` | `15` | Jeda setelah posisi ditutup. |

### Manajemen posisi

| Input | Default | Keterangan |
|---|---:|---|
| `InpBEAt` | `0.60` | Progres TP untuk break-even. |
| `InpTrailAt` | `0.80` | Progres TP untuk mulai trailing. |
| `InpTrailGap` | `0.30` | Jarak trailing sebagai bagian dari TP. |
| `InpMaxHoldMin` | `15` | Maksimum durasi posisi; 0 menonaktifkan. |

### Setup dan konfirmasi

| Input | Default | Keterangan |
|---|---:|---|
| `InpUsePullback` | `true` | Aktifkan setup pullback EMA. |
| `InpUseBreakout` | `true` | Aktifkan setup breakout. |
| `InpUseSweep` | `true` | Aktifkan setup sweep reversal. |
| `InpUseMomentum` | `true` | Aktifkan momentum continuation. |
| `InpMinADX` | `8.0` | Ambang ADX M5 untuk setup yang mewajibkannya. |
| `InpTickConfirmSec` | `0` | 0 berarti konfirmasi tick nonaktif. |

### Spike mode

| Input | Default | Keterangan |
|---|---:|---|
| `InpSpikeMode` | `true` | Aktifkan deteksi spike dan pullback. |
| `InpSpikeSec` | `15` | Jendela deteksi gerak cepat. |
| `InpSpikeTrigATR` | `1.00` | Besaran gerak minimum dalam ATR M1. |
| `InpSpikeWaitSec` | `120` | Batas menunggu pullback. |

### Waktu dan berita

| Input | Default | Keterangan |
|---|---:|---|
| `InpTzOffset` | `7` | Offset lokal; 7 untuk WIB. |
| `InpBlockHours` | `""` | Daftar jam lokal yang diblokir, dipisahkan koma. |
| `InpNewsFilter` | `true` | Filter berita USD berdampak tinggi. |
| `InpNewsBeforeMin` | `30` | Jeda sebelum berita. |
| `InpNewsAfterMin` | `15` | Jeda sesudah berita. |
| `InpStopBeforeCloseMin` | `10` | Hentikan entry menjelang penutupan/jeda broker. |
| `InpCloseBeforeBreakMin` | `5` | Parameter yang digunakan modul manajemen jeda sesuai fungsi source. |
| `InpWaitAfterOpenMin` | `5` | Masa tunggu setelah sesi broker kembali dibuka. |
| `InpCloseOnNews` | `true` | Pengaturan penutupan posisi saat jeda berita pada fungsi terkait. |

### Evaluasi performa

| Input | Default | Keterangan |
|---|---:|---|
| `InpEvalDays` | `7` | Rentang riwayat evaluasi. |
| `InpEvalHour` | `23` | Jam lokal laporan harian. |
| `InpEvalEvery` | `20` | Kirim evaluasi setiap jumlah trade tertutup; 0 menonaktifkan. |
| `InpAutoDisable` | `false` | Bila aktif, setup dapat dinonaktifkan berdasarkan evaluasi riwayat source. |

### Telegram

| Input | Default | Keterangan |
|---|---:|---|
| `InpTgEnable` | `true` | Aktifkan koneksi Telegram. |
| `InpTgToken` | kosong | Token bot diisi lewat Inputs. |
| `InpTgChatID` | kosong | Chat ID diisi lewat Inputs. |
| `InpReportMin` | `5` | Interval pelaporan yang dipakai modul report. |
| `InpTgPhoto` | `true` | Izinkan pengiriman screenshot. |

### Analitik market microstructure

| Input | Default | Keterangan |
|---|---:|---|
| `InpDomLevels` | `10` | Jumlah level DOM yang diringkas per sisi. |
| `InpAnalyticsLookbackM1` | `60` | Lookback volume profile/footprint dalam candle M1. |
| `InpLiqMaintMarginPct` | `0.50` | Asumsi maintenance margin simulasi liquidation map. |

### Arrow key manager dan jurnal

| Input | Default | Keterangan |
|---|---:|---|
| `InpArrowKeysEnable` | `true` | LEFT/RIGHT untuk order manual; UP/DOWN untuk aksi tutup posisi sesuai fungsi arrow manager. |

**Catatan kendali manual:** fitur tombol panah diwarisi dari source awal. LEFT/RIGHT mengirim order manual secara langsung dan tidak melewati `Gate()`/`Execute()`; fungsi tersebut juga tidak memasang SL/TP otomatis. Bila hanya ingin transaksi otomatis yang tunduk pada seluruh pemeriksaan entry, ubah `InpArrowKeysEnable=false`.
| `InpJournalEnable` | `true` | Aktifkan jurnal deal. |
| `InpJournalAllAccount` | `false` | false hanya BTCUSDm; true seluruh akun. |
| `InpJournalWriteCsv` | `true` | Simpan jurnal ke CSV. |
| `InpJournalFileName` | `BTCUSDm_Trade_Journal.csv` | Nama file jurnal. |
| `InpJournalTelegram` | `true` | Kirim notifikasi transaksi eksternal/manual melalui Telegram. |

### Aurum SMC

| Input | Default | Keterangan |
|---|---:|---|
| `InpSMCEnable` | `true` | Aktifkan tampilan SMC. |
| `InpSMCStructureTF` | `M5` | Timeframe struktur. |
| `InpSMCContextTF` | `M30` | Timeframe konteks. |
| `InpSMCFvgTF` | `M5` | Timeframe Fair Value Gap. |
| `InpSMCOrderBlockTF` | `M30` | Timeframe Order Block. |
| `InpSMCSwingDepth` | `3` | Kedalaman pivot. |
| `InpSMCLookbackBars` | `160` | Batas bar historis. |
| `InpSMCUpdateSeconds` | `10` | Interval pembaruan visual. |
| `InpSMCZoneExtendBars` | `30` | Perpanjangan zona ke kanan. |
| `InpSMCShowStructure` | `true` | Tampilkan struktur. |
| `InpSMCShowFVG` | `true` | Tampilkan FVG. |
| `InpSMCShowOrderBlocks` | `true` | Tampilkan Order Block. |

### Opening Range Breakout

| Input | Default | Keterangan |
|---|---:|---|
| `InpORBEnable` | `false` | Mengaktifkan modul ORB. |
| `InpORBStartServer` | `"08:00"` | Awal range menurut waktu server broker. |
| `InpORBEndServer` | `"09:00"` | Akhir range menurut waktu server broker. |
| `InpORBExpiryServer` | `"20:00"` | Waktu expiry ORB menurut server. |
| `InpORBBufferPoints` | `50.0` | Buffer harga di luar range dalam points. |
| `InpORBStopRangeMultiple` | `1.00` | Kelipatan range untuk SL. |
| `InpORBTargetRangeMultiple` | `1.50` | Kelipatan range untuk TP. |
| `InpORBRiskPercent` | `0.25` | Risiko equity per sisi pending order. |
| `InpORBBreakevenEnable` | `true` | Aktifkan break-even ORB. |
| `InpORBBETriggerRange` | `1.00` | Trigger BE dalam kelipatan range. |
| `InpORBBELockRange` | `0.10` | Kunci profit dalam kelipatan range. |
| `InpORBMagicOffset` | `100000` | Offset Magic Number ORB. |
| `InpORBPauseScalperNetting` | `true` | Jeda scalper saat pending ORB aktif pada akun netting. |

### Panel dan M1 recorder

| Input | Default | Keterangan |
|---|---:|---|
| `InpPanelEnable` | `true` | Tampilkan panel canvas. |
| `InpPanelWidth` | `520` | Lebar panel pixel. |
| `InpPanelHeight` | `620` | Tinggi panel pixel. |
| `InpPanelFontSize` | `8` | Ukuran font panel. |
| `InpPanelX` | `8` | Offset horizontal. |
| `InpPanelY` | `18` | Offset vertikal. |
| `InpM1RecorderEnable` | `true` | Aktifkan recorder M1. |
| `InpM1RecordMarketBars` | `true` | Simpan data candle dan indikator. |
| `InpM1RecordSetupCandidates` | `true` | Simpan kandidat pola BUY/SELL. |
| `InpM1RecorderUseCommonFiles` | `false` | Gunakan folder Common/Files jika true. |
| `InpM1RecorderFlushEachRow` | `true` | Flush setiap baris CSV. |
| `InpM1RecorderPrefix` | `BTCUSDm_M1_Intelligence_v555` | Prefix file recorder. |

## 11. Instalasi

1. Buka MetaTrader 5.
2. Pilih **File → Open Data Folder**.
3. Masuk ke `MQL5/Experts/`.
4. Salin `BTCUSDmM1.mq5` ke folder tersebut.
5. Buka MetaEditor, lalu buka file EA dan tekan **Compile**.
6. Kembali ke MT5 dan refresh Navigator → Expert Advisors.
7. Buka chart `BTCUSDm`, ubah timeframe ke **M1**, lalu pasang EA.
8. Periksa Inputs: lot, risk cap, jam blokir, Telegram, panel, dan recorder.
9. Aktifkan Algo Trading bila memang akan menjalankan order otomatis.
10. Periksa panel dan file CSV setelah candle M1 tertutup.

## 12. Pemeriksaan sebelum demo/real

- Pastikan nama simbol broker tepat `BTCUSDm`.
- Source melakukan validasi akun USD dan contract size 1.00 sesuai baseline. Jika spesifikasi broker berbeda, EA berhenti agar kalkulasi risiko tidak salah.
- Pastikan lot sesuai volume minimum, maksimum, dan step broker.
- Periksa margin bebas sebelum menjalankan EA.
- Uji di akun demo dan Strategy Tester pada M1, idealnya dengan **Every tick based on real ticks**.
- Bandingkan jumlah setup, alasan penolakan, spread, hasil transaksi, net profit, profit factor, dan drawdown.
- Periksa file Decisions untuk mengetahui tahap yang paling sering menolak kandidat.
- Jangan menganggap kandidat di Candidates sebagai peluang yang pasti dapat dieksekusi.

## 13. Status validasi source

Pemeriksaan statis yang dilakukan pada source project:

- Fungsi `Gate()`, `Execute()`, dan `TryEntry()` identik dengan fungsi pada source `EABTCUSDm.mq5` yang diberikan.
- Tidak ada nama input duplikat.
- Tidak ada definisi fungsi duplikat.
- Kurung kurawal, tanda kurung, dan bracket seimbang setelah komentar/string dikecualikan.
- Jumlah kolom header dan baris penulisan pada tiga CSV M1 sudah dicocokkan.
- Token Telegram lama tidak disalin ke source hasil build.

**Batas validasi:** file belum dikompilasi di MetaEditor dan belum dijalankan pada Strategy Tester di lingkungan penyusunan ini. Kompilasi dan pengujian demo tetap wajib sebelum dipasang pada akun real.

---

**Ringkasan project:** Project ini menyediakan workspace chart, pencatatan market M1, pencatatan kandidat BUY/SELL, dan audit keputusan. Mesin entry tetap mengikuti source M1 dasar.

---

## Hak cipta dan lisensi

Copyright (c) 2026 TjokoToekang

Project ini dilisensikan di bawah **GNU General Public License v3.0 (GPL-3.0)**.
Lisensi ini memberi kebebasan untuk menggunakan, mempelajari, mengubah, dan mendistribusikan
source code, termasuk hasil fork atau modifikasi, selama turunan yang didistribusikan juga
tetap dilisensikan di bawah GPL-3.0 dan menyertakan source code beserta pemberitahuan lisensi
yang relevan.

Teks lisensi lengkap tersedia pada file [LICENSE](LICENSE).

Project ini disediakan **"sebagaimana adanya"**, tanpa jaminan apa pun, termasuk jaminan
kelayakan untuk tujuan tertentu. Penggunaan untuk trading berisiko; pengguna bertanggung jawab
penuh atas pengujian, konfigurasi, kepatuhan, dan kerugian yang dapat timbul.
