#property strict
#property description "BTCUSDm M1 scalping Expert Advisor for MetaTrader 5: hybrid micro-account execution with M5 structure and M15/H1 context"

#include <Trade/Trade.mqh>
#include <Canvas\Canvas.mqh>

#define VK_LEFT  37
#define VK_UP    38
#define VK_RIGHT 39
#define VK_DOWN  40

input group "=== TRADING ==="
input bool   InpEnableTrading    = true;    // Aktifkan entry otomatis
input bool   InpAllowReal        = true;    // Akun DEMO dan REAL diizinkan; kontrak tetap divalidasi
input long   InpMagic            = 7584705; // Magic number unik untuk EA BTCUSDm Standard
input double InpLot              = 0.01;    // Standard lot; contract size divalidasi dari server (BTCUSDm = 1 BTC/lot)
input int    InpDeviation        = 100;     // Deviasi (points)
input int    InpMaxPositions     = 4;       // Maksimal posisi EA terbuka bersamaan; default 4 layer, tetap tunduk pada risiko akun

input group "=== TARGET DAN RISIKO (USD - AKUN STANDARD) ==="
input double InpTPMinUSD         = 0.40;    // Target bersih minimum USD untuk setiap entry; diselaraskan dengan baseline scalping
input double InpTPMaxUSD         = 3.00;    // Batas target bersih USD
input double InpMaxRiskUSD       = 5.00;    // Batas absolut risiko per posisi USD; tetap dibatasi persentase equity
input double InpMaxRiskEquityPct = 5.00;  // Batas risiko per posisi sebagai % equity; 0=nonaktif (default 5%, profil mikro)
input double InpMinRR            = 0.80;    // Minimum reward/risk bersih
input double InpTargetObstacleBufferATR = 0.10; // Buffer target sebelum swing M15; target boleh dipendekkan jika syarat net/RR tetap terpenuhi
input double InpSLATR            = 1.30;    // SL virtual berbasis ATR M5
input double InpTPATR            = 1.50;    // Potensi TP dihitung dari ATR M5
input double InpMaxTPATR         = 4.00;    // Tolak jika TP lebih jauh dari ATR x ini
input double InpCommissionPerLotUSD = 0.0;  // Komisi round-turn per 1.00 lot, USD (akun Standard umumnya 0; verifikasi kondisi akun)
input double InpSlipReserveUSD   = 0.05;      // Cadangan slippage round-turn per posisi, USD
input double InpMaxCostToTPPct  = 0.20;      // Biaya round-turn maksimal 20% dari target bersih
input bool   InpAutoAdjustLotToRisk = true;  // Kecilkan lot otomatis bila SL struktural terlalu lebar
input double InpSLM5ATR          = 1.20;     // SL minimum juga mempertimbangkan ATR M5

input group "=== FILTER ==="
input double InpMaxSpread        = 250.00;    // Batas spread harga dalam USD; rasio terhadap TP tetap aktif
input double InpMaxSpreadToTP    = 0.25;    // Spread maksimum 25% dari jarak TP harga
input double InpMinSLSpread      = 2.00;    // Jarak virtual SL minimal sekian kali spread

input group "=== DYNAMIC SPREAD & WEEKEND INTELLIGENCE ==="
input bool   InpDynamicSpreadEnable       = true;  // Bandingkan spread kini dengan median rolling
input int    InpSpreadLookbackMin         = 60;    // Jendela baseline spread (menit)
input int    InpSpreadSampleSec           = 5;     // Ambil satu sampel spread tiap N detik
input int    InpSpreadWarmupSamples       = 24;    // Jumlah sampel minimum sebelum median dipakai
input double InpMaxSpreadVsMedian         = 2.00;  // Spread maksimum relatif median rolling pada hari biasa
input bool   InpWeekendModeEnable         = false; // LEGACY v5.56: hari hanya label informasi
input double InpWeekendRiskFactor         = 1.00;  // LEGACY v5.56: tidak mengalikan risiko berdasarkan hari
input double InpWeekendMaxSpreadVsMedian  = 2.00;  // LEGACY v5.56: gunakan baseline spread aktual 24/7
input bool   InpEvaluateOppositeDirection = true;  // Bila arah pertama gagal, evaluasi arah lawan secara independen
input int    InpMinBias          = 10;      // Lebih fleksibel; multi-timeframe tetap dihitung
input double InpRSIMax           = 88.0;    // RSI ekstrem tetap diperiksa, tetapi tidak terlalu cepat memveto momentum
input double InpMaxEMADistATR    = 3.50;    // Anti-kejar harga, lebih fleksibel
input double InpSpikeATR         = 4.00;    // Lewati candle ekstrem
input int    InpEntryWindowSec   = 50;      // Jendela evaluasi dan retry per candle M1 tertutup (detik)

input group "=== FREKUENSI: ENTRY SETIAP CANDLE M1 ==="
input int    InpCooldownSec      = 15;      // Jeda singkat setelah posisi ditutup; bukan batas harian
input bool   InpRetryTemporaryBlocksWithinM5 = true; // Retry cooldown/slot/spread/tick dalam siklus candle M1 yang sama
input int    InpRetryIntervalSec  = 2;       // Jarak minimal antarretry agar tidak memindai setiap tick

input group "=== MANAJEMEN POSISI ==="
input double InpBEAt             = 0.60;    // Break-even saat progres TP mencapai
input double InpTrailAt          = 0.80;    // Trailing saat progres TP mencapai
input double InpTrailGap         = 0.30;    // Jarak trailing (porsi jarak TP)
input int    InpMaxHoldMin       = 15;      // Batas umur posisi absolut (menit, 0 = mati)
input int    InpProgressCheckMin  = 4;       // Evaluasi progres setelah 4 menit
input double InpMinProgressPct    = 0.50;    // Tutup bila progres belum mencapai 50% TP

input group "=== KETEPATAN ENTRY (FLEKSIBEL) ==="
input bool   InpUsePullback      = true;    // Setup pullback EMA
input bool   InpUseBreakout      = true;    // Setup breakout
input bool   InpUseSweep         = true;    // Setup sweep reversal
input bool   InpUseMomentum      = true;    // Setup momentum continuation tambahan
input double InpMinADX           = 12.0;   // ADX normal M5; M1 signal berkualitas boleh memakai rentang 8-12 dengan diskon risiko
input double InpHardMinADX        = 8.0;    // Hard floor ADX untuk setup momentum kuat; di bawah ini momentum ditolak
input double InpLowADXRiskFactor  = 0.70;   // Pengurangan risiko untuk momentum valid ketika ADX 8-12
input int    InpTickConfirmSec   = 2;       // Konfirmasi tick singkat; retry tetap tersedia selama jendela M1
input double InpTickConfirmMinMovePoints = 1.0; // Gerak minimum searah dalam points
input double InpMaxM5CounterScore  = 0.30;  // Batas skor kontra M5 (-1..+1)
input double InpMaxM15CounterScore = 0.25;  // M15 hard block hanya saat konflik nyata; konflik ringan diberi diskon, bukan veto berlapis
input double InpMaxH1CounterScore  = 0.35;   // Batas skor kontra H1 (-1..+1)
input int    InpBreakoutLookbackBars = 6;   // Level breakout dihitung dari M5 tertutup
input double InpBreakoutDisplacementATR = 0.65; // Body displacement minimal dalam ATR M5
input double InpBreakoutCloseExtremePct = 0.75; // Close berada di 25% ekstrem candle
input double InpBreakoutRetestATR = 0.30;  // Toleransi retest pada candle M5 tertutup
input int    InpBreakoutExpiryMin = 20;    // Setup breakout kedaluwarsa setelah menit ini
input double InpSweepDisplacementATR = 0.55; // Displacement sweep confirmed dalam ATR M5
input bool   InpSweepEarlyEnable      = true; // Izinkan early confirmation dengan reclaim + displacement moderat dan risiko tereduksi
input double InpSweepEarlyDisplacementATR = 0.22; // Displacement minimum early sweep
input double InpSweepEarlyMinBodyRange = 0.35; // Body/range minimum early sweep
input bool   InpBreakoutContinuationEnable = true; // Jalur breakout B tanpa menunggu retest M5
input int    InpBreakoutContinuationLookbackBars = 4; // Lookback struktur breakout continuation
input double InpBreakoutContinuationBodyATR = 0.25; // Body minimum breakout B dalam ATR M5
input double InpBreakoutContinuationMaxBodyATR = 1.20; // Anti-chase untuk breakout B
input double InpBreakoutContinuationCloseExtremePct = 0.65; // Close minimal pada 35% ekstrem candle
input double InpBreakoutContinuationMinRelativeVolume = 0.95; // Relative tick-volume minimum breakout B

input group "=== ADAPTIVE MULTI-TIMEFRAME INTELLIGENCE ==="
input bool   InpAdaptiveH1Filter          = true;  // H1 menjadi konteks adaptif, bukan veto mutlak
input double InpH1AbsoluteHardBlock       = 0.95;  // Blokir bila skor kontra H1 mencapai batas ekstrem
input int    InpCountertrendMinFastBias   = 55;    // Fast bias minimum untuk countertrend normal; M1 transition memiliki validasi tersendiri
input double InpCountertrendMinM1Score    = 0.35;  // Legacy compatibility; M1 score tidak menentukan setup M5
input double InpCountertrendMinM5Score    = 0.25;  // Skor M5 searah entry minimum untuk countertrend normal
input double InpCountertrendMaxM15Against = 0.20;  // Countertrend normal masih memerlukan M15 tidak berlawanan kuat
input double InpCountertrendRiskFactor    = 0.50;  // Batas risiko/lot countertrend sebagai fraksi risiko normal
input double InpCountertrendMinADX        = 10.0;  // ADX M5 minimal untuk countertrend normal
input bool   InpCountertrendStructuralOnly = true; // Countertrend hanya pullback/breakout/sweep; momentum chase ditolak
input double InpMinM5DirectionalScore       = 0.05;  // Skor M5 searah minimal untuk entry utama
input double InpM15NoTradeZoneATR            = 0.25;  // Buffer zona swing M15 dibuat lebih proporsional untuk eksekusi M1; ruang TP tetap dihitung
input bool   InpRelativeVolumeFilter         = true;  // Relative tick-volume untuk setup M5; M1 memakai ambang/fallback tersendiri
input int    InpVolumeAverageBars            = 20;    // Baseline tick-volume per candle M5
input double InpMinRelativeTickVolume        = 0.95;  // Pullback: ambang awal 0.95x (adaptif terhadap rezim volume)
input double InpSweepMinRelativeTickVolume   = 1.00;  // Sweep perlu aktivitas sedikit di atas baseline
input double InpMomentumMinRelativeTickVolume= 1.10;  // Momentum perlu aktivitas lebih kuat
input double InpBreakoutRelativeTickVolume  = 1.35;  // Breakout displacement tetap perlu volume kuat
input double InpRetestMinRelativeTickVolume = 0.75;  // Retest boleh lebih tenang setelah displacement tervalidasi
input int    InpRelativeVolumeRegimeBars     = 30;    // Jendela median rezim volume dari 20-50 candle M5 terakhir
input double InpRelativeVolumeMinRegimeFactor = 0.90; // Batas bawah penyesuaian rezim agar tidak terlalu longgar
input double InpRelativeVolumeMaxRegimeFactor = 1.10; // Batas atas penyesuaian rezim agar tidak terlalu ketat
input int    InpM15CounterMinFastBias        = 50;    // Konflik M15 ringan memerlukan fast-bias moderat
input double InpM15CounterMinM5Score         = 0.10;  // Konflik M15 ringan memerlukan dukungan M5 dasar
input double InpM15NeutralBand                = 0.07;  // Fluktuasi skor M15 kecil diperlakukan netral
input double InpM15CounterRiskFactor         = 0.80;  // Konflik M15 ringan mengurangi risiko 20%, bukan membatalkan sinyal
input bool   InpEnableM1MomentumEngine        = true;  // Engine B: trigger momentum M1 dengan konteks struktural M5/M15/H1
input double InpM1MomentumMinBodyATR          = 0.16;  // Body M1 minimum; setup dinilai dengan skor kualitas, bukan satu ambang tunggal
input double InpM1MomentumStrongBodyATR       = 0.25;  // Body M1 kuat untuk validasi momentum pada ADX rendah
input double InpM1MomentumMaxBodyATR          = 1.50;  // Batas anti-chase candle M1; candle ekstrem tetap difilter terpisah
input double InpM1MomentumMinBodyRange        = 0.30;  // Body/range minimum candle M1
input double InpM1MomentumCloseExtremePct     = 0.55;  // Close cukup dekat ke ekstrem tanpa menuntut candle sempurna
input double InpM1MomentumMinRelativeVolume   = 0.80;  // Aktivitas M1 minimum; kekurangan data volume tidak otomatis mematikan sinyal
input double InpM1MomentumMaxEMADistATR       = 2.20;  // Anti-chase M1 terhadap EMA lambat
input double InpM1MinM5ContextScore           = -0.15; // M1 boleh bekerja saat M5 netral atau sedikit kontra; konflik lebih besar masuk transition gate
input double InpM1MomentumSLATR               = 1.30;  // Virtual SL seluruh setup M1 berbasis ATR M1
input double InpM1MomentumM5SLFloorATR        = 0.45;  // SL M1 tetap menghormati floor volatilitas/struktur M5
input bool   InpM1TransitionEnable              = true;  // Izinkan M1 continuation searah M15+H1 saat M5 masih pullback/berlawanan
input double InpM1TransitionMaxM5CounterScore   = 0.70;  // Batas konflik M5 yang masih dapat dipulihkan oleh M1 + konteks lebih tinggi
input double InpM1TransitionMinM15AlignedScore  = -0.10; // M15 boleh sedikit berlawanan; hard block tetap berlaku untuk konflik besar
input double InpM1TransitionMinH1AlignedScore   = -0.50; // H1 menjadi pagar konteks; tidak wajib selalu positif
input double InpM1TransitionMinADX             = 8.0;   // ADX M5 di atas hard floor cukup untuk transisi yang terkonfirmasi
input double InpM1TransitionMinBodyATR         = 0.18;  // Body candle M1 minimum untuk transisi
input double InpM1TransitionMinRelativeVolume  = 0.75;  // Aktivitas M1 moderat cukup; volume tetap menjadi penilaian kualitas
input double InpM1TransitionRiskFactor        = 0.85;  // Risiko transisi dibatasi 85% dari budget normal

input group "=== M1 PRIMARY EXECUTION ENGINE ==="
input bool   InpM1PrimaryEngineEnable          = true;  // M1 menjadi pemicu entry utama; M5 tetap menjadi konteks struktural
input double InpM1PrimaryMinBodyATR            = 0.14;  // Body minimum untuk candle pemicu M1
input double InpM1PrimaryMinCloseLocation      = 0.54;  // Posisi close minimum di sisi arah candle
input double InpM1PrimaryMinRelativeVolume     = 0.80;  // Ambang volume normal; bukan syarat tunggal
input double InpM1PrimaryHardMinRelativeVolume = 0.55;  // Volume sangat rendah hanya diterima dengan candle/struktur kuat
input double InpM1PrimaryPullbackATR           = 0.30;  // Jarak sentuh EMA M1 untuk setup pullback
input double InpM1PrimarySweepWickPct          = 0.32;  // Proporsi wick minimum untuk sweep M1
input int    InpM1PrimaryStructureBars         = 3;     // Lookback micro-structure M1 (2-5 candle)
input bool   InpM1VolumeFallbackWhenUnavailable= true;  // History volume belum siap: gunakan nilai netral dan catat kondisi
input bool   InpM1RecorderEnable               = true;  // Simpan candle M1 dan keputusan entry terpisah dari CML M5
input bool   InpM1RecorderUseCommonFiles       = false; // false=MQL5/Files; true=Terminal/Common/Files
input string InpM1RecorderFilePrefix           = "BTCUSDm_M1_Hybrid_v556";

input group "=== PROTEKSI RISIKO LINTAS MAGIC / AKUN ==="
input int    InpAccountMaxSymbolPositions  = 0;     // 0=tanpa batas jumlah posisi lintas Magic; risiko gabungan akun tetap wajib lolos
input bool   InpCountPendingOrdersForSymbolCap = true; // Pending order BTCUSDm juga memakai slot risiko
input double InpAccountMaxSymbolRiskUSD    = 10.0;  // Batas absolut risiko terbuka gabungan BTCUSDm dalam USD; 0=nonaktif
input double InpAccountMaxSymbolRiskEquityPct = 15.00; // Batas risiko terbuka gabungan sebagai % equity; 0=nonaktif (default 15%)
input bool   InpBlockIfExistingPositionNoSL = true; // Blokir bila posisi ATAU pending order BTCUSDm lain tidak punya SL terukur

input group "=== STEALTH VIRTUAL STOP LOSS ==="
input bool   InpStealthSL                 = true;  // Scalper + Arrow: virtual SL utama; hybrid hard floor dipasang di broker untuk darurat (ORB tetap hard SL)
input bool   InpStealthSLFallbackHard     = true;  // Jika penyimpanan virtual gagal, pasang hard SL; jika gagal, tutup posisi
input bool   InpStealthSLNotify           = true;  // Notifikasi Telegram/log saat virtual SL dipicu atau dipulihkan
input bool   InpHybridHardFloorEnable      = true;  // Pasang emergency hard SL broker di luar virtual SL
input double InpHardFloorMultiplier        = 1.80;  // Jarak hard floor = jarak virtual SL x multiplier

input group "=== MODE SPIKE ==="
input bool   InpSpikeMode        = true;    // Cari pullback setelah spike
input int    InpSpikeSec         = 15;      // Jendela deteksi (detik)
input double InpSpikeTrigATR     = 1.00;    // Gerak minimal = ATR M1 x nilai ini
input int    InpSpikeWaitSec     = 120;      // Batas menunggu pullback (detik)

input group "=== WAKTU DAN BERITA ==="
input int    InpTzOffset         = 7;       // Zona waktu Anda (WIB = 7)
input string InpBlockHours       = "";      // LEGACY v5.56: tidak membatasi entry; market berjalan 24/7
input bool   InpNewsFilter       = true;    // Filter kalender ekonomi MT5
input string InpNewsCurrency     = "USD";   // Mata uang yang difilter (BTCUSDm: USD)
input int    InpNewsBeforeMin    = 30;      // Blok entry beberapa menit sebelum berita
input int    InpNewsAfterMin     = 30;      // Blok entry beberapa menit sesudah berita
input int    InpNewsLookAheadHours = 24;    // Tampilkan agenda berita berdampak tinggi ke depan
input int    InpNewsNotifyWithinHours = 6;  // Notifikasi Telegram saat berita masuk jendela ini
input bool   InpNewsFailClosed   = true;   // Jika kalender error, tahan entry demi keamanan
input bool   InpNewsTelegram     = true;   // Kirim agenda + klasifikasi tema/bias berita ke Telegram
input int    InpNewsPostCooldownSec = 300;    // Cooldown ekstra setelah jendela post-news berakhir
input bool   InpBlockMajorUSDNewsDay = false; // Opsional: blokir seharian saat CPI/NFP/FOMC high-impact

input group "=== SESSION LABEL (INFORMATIONAL ONLY - 24/7) ==="
input bool   InpSessionFilterEnable = false;  // LEGACY v5.56: diabaikan; tidak ada pembatasan sesi/jam/hari
input int    InpSessionStartHourWIB = 14;     // LEGACY: hanya tersimpan untuk kompatibilitas set lama
input int    InpSessionEndHourWIB   = 20;     // LEGACY: hanya tersimpan untuk kompatibilitas set lama

input group "=== PANEL INFORMASI CHART ==="
input bool   InpPanelEnable      = true;    // Panel solid dengan teks kontras
input int    InpPanelWidth       = 500;     // Lebar panel dalam pixel
input int    InpPanelHeight      = 560;     // Tinggi panel dalam pixel; isi panjang dapat digulir
input int    InpPanelFontSize    = 8;       // Ukuran font panel
input int    InpPanelX           = 8;       // Jarak dari sisi kiri chart
input int    InpPanelY           = 18;      // Jarak dari sisi atas chart

input group "=== JAM PASAR KRIPTO / JEDA BROKER ==="
input int    InpStopBeforeCloseMin = 10;  // LEGACY v5.56: tidak dipakai untuk membatasi entry 24/7
input int    InpCloseBeforeBreakMin = 5;  // LEGACY v5.56: tidak menutup posisi berdasarkan jam sesi broker
input int    InpWaitAfterOpenMin = 5;    // LEGACY v5.56: tidak ada cooldown pembukaan sesi
input bool   InpCloseOnNews      = true;  // Tutup posisi saat masuk jeda berita

input group "=== EVALUASI ==="
input int    InpEvalDays         = 7;       // Data evaluasi (hari)
input int    InpEvalHour         = 23;      // Jam kirim harian (zona Anda)
input int    InpEvalEvery        = 20;      // Kirim juga tiap sekian trade (0 = mati)
input bool   InpAutoDisable      = false;   // Adaptasi setup opsional; nonaktif default, bukan batas harian

input group "=== CONTINUOUS MARKET LEARNING & SETUP RECORDER ==="
input bool   InpCML_Enable                 = true;   // Wajib aktif untuk merekam market & setup secara kontinu
input bool   InpCML_RecordMarketBars       = true;   // Rekam konteks struktur M5; data M1 direkam pada file terpisah
input bool   InpCML_RecordRawSetups        = true;   // Rekam kandidat BUY/SELL dan alasan kelayakannya
input bool   InpCML_ShadowTrackOutcomes     = true;   // Simulasikan outcome kandidat tanpa membuka transaksi
input int    InpCML_ForwardBars             = 12;     // Horizon evaluasi shadow: 12 candle M5 (60 menit)
input int    InpCML_MaxPendingSamples       = 128;    // Maksimum kandidat shadow yang menunggu outcome
input int    InpCML_MaxBackfillBars         = 5000;   // Catch-up maksimal 5.000 candle M5 setelah restart (OHLC-only untuk bar lampau)
input int    InpCML_BackfillChunkBars       = 250;    // Maksimum candle catch-up per siklus timer agar event trading tidak tertahan lama
input int    InpCML_MinSamplesForAdaptation = 30;     // Minimal outcome TP/SL sebelum statistik memengaruhi risiko
input double InpCML_ShadowTPATR             = 1.50;   // Target shadow = ATR M5 x faktor ini
input double InpCML_ShadowVirtualSLATR      = 1.30;   // Virtual SL shadow = ATR M5 x faktor ini
input double InpCML_ShadowHardFloorMultiple = 1.80;   // Hard floor shadow = virtual SL x faktor hybrid
input bool   InpCML_UseCommonFiles         = false;  // false: MQL5/Files terminal ini; true: Terminal/Common/Files
input bool   InpCML_FlushEachRecord         = true;   // Flush CSV setelah setiap record untuk mengurangi kehilangan data
input bool   InpCML_BlockTradingOnStorageError = false; // OFF: recorder gagal tidak mematikan mesin trading; audit tetap memberi peringatan
input bool   InpCML_TelegramOutcomeNotice   = false;  // Notifikasi setiap outcome (OFF agar Telegram tidak spam)
input string InpCML_FilePrefix              = "BTCUSDm_CML_v556"; // Prefix data hybrid v5.56 terpisah dari versi sebelumnya

input group "=== TELEGRAM ==="
input bool   InpTgEnable         = true;
input string InpTgToken          = "";      // Masukkan token BARU di Inputs MT5 (jangan hard-code di source)
input string InpTgChatID         = "";      // Masukkan Chat ID di Inputs MT5
input int    InpReportMin        = 5;       // Interval menit; laporan dikirim pada penutupan candle M5
input bool   InpTgPhoto          = true;    // Kirim screenshot chart

input group "=== ANALITIK MARKET MICROSTRUCTURE ==="
input int    InpDomLevels         = 10;      // Jumlah level DOM per sisi yang diringkas
input int    InpAnalyticsLookbackM1 = 60;     // Lookback footprint/profile dalam candle M1
input double InpLiqMaintMarginPct  = 0.50;    // Asumsi maintenance margin untuk simulasi likuidasi (%)

input group "=== ARROW KEY MANAGER ==="
input bool   InpArrowKeysEnable  = true;    // Aktifkan LEFT/RIGHT/UP/DOWN pada chart aktif

input group "=== JURNAL TRANSAKSI (PER SIMBOL) ==="
input bool   InpJournalEnable      = true;    // Catat setiap deal BUY/SELL
input bool   InpJournalAllAccount  = false;    // true=seluruh akun; false=hanya BTCUSDm
input bool   InpJournalWriteCsv    = true;    // Simpan jurnal ke MQL5/Files
input string InpJournalFileName    = "BTCUSDm_Trade_Journal_USD.csv";
input bool   InpJournalSeparateMagicFiles = true; // Pisahkan file berdasarkan login akun + originating Magic
input bool   InpJournalTelegram    = true;    // Notifikasi deal eksternal/manual ke Telegram


//+------------------------------------------------------------------+
//| AURUM SMC TOOLKIT + OPENING RANGE BREAKOUT                        |
//| SMC hanya visual/analisis, bukan generator sinyal BUY/SELL.      |
//| ORB adalah modul otomatis terpisah dan dapat dimatikan.          |
//+------------------------------------------------------------------+
input group "=== AURUM SMC TOOLKIT (VISUAL SAJA) ==="
input bool            InpSMCEnable          = true;       // Gambar SMC tanpa membuat sinyal trading
input ENUM_TIMEFRAMES InpSMCStructureTF     = PERIOD_M5;  // Struktur: timeframe independen
input ENUM_TIMEFRAMES InpSMCContextTF       = PERIOD_M30; // Konteks HTF default M30
input ENUM_TIMEFRAMES InpSMCFvgTF           = PERIOD_M5;  // FVG: timeframe independen
input ENUM_TIMEFRAMES InpSMCOrderBlockTF    = PERIOD_M30;// Order block: timeframe independen
input int             InpSMCSwingDepth      = 3;         // Pivot dikonfirmasi setelah N candle tertutup
input int             InpSMCLookbackBars    = 160;       // Batas history untuk menjaga performa
input int             InpSMCUpdateSeconds   = 10;        // Update objek maksimal tiap N detik
input int             InpSMCZoneExtendBars  = 30;        // Panjang zona ke kanan (bar TF masing-masing)
input bool            InpSMCShowStructure   = true;
input bool            InpSMCShowFVG         = true;
input bool            InpSMCShowOrderBlocks = true;

input group "=== OPENING RANGE BREAKOUT (OPSIONAL) ==="
input bool   InpORBEnable             = false;   // Default OFF; aktifkan setelah diuji di DEMO
input string InpORBStartServer        = "08:00";// Jam server broker, bukan WIB/UTC
input string InpORBEndServer          = "09:00";// Range dari candle M15 tertutup saja
input string InpORBExpiryServer       = "20:00";// Expiry lokal; order broker tetap GTC
input double InpORBBufferPoints       = 50.0;    // Buffer di luar high/low dalam points simbol
input double InpORBStopRangeMultiple = 1.00;    // SL = kelipatan lebar range
input double InpORBTargetRangeMultiple= 1.50;    // TP = kelipatan lebar range
input double InpORBRiskPercent        = 0.25;    // Risk equity per sisi pending order
input bool   InpORBBreakevenEnable    = true;
input double InpORBBETriggerRange      = 1.00;    // BE setelah profit sebesar kelipatan range
input double InpORBBELockRange        = 0.10;    // Kunci profit dalam unit range
input long   InpORBMagicOffset         = 100000;  // Magic terpisah dari mesin scalping
input bool   InpORBPauseScalperNetting = true;    // Hindari bentrok posisi pada akun netting

#define TF_N 6
#define R_ENTRY  0
#define R_SPREAD 1
#define R_BIAS   2
#define R_SETUP  3
#define R_FILTER 4
#define R_RISK   5
#define R_LIMIT  6
#define R_TICK   7
#define R_N      8

struct TFData
{
   ENUM_TIMEFRAMES tf;
   string name;
   int    hFast, hSlow, hATR, hRSI;
   bool   valid;
   double score;                 // -1 .. +1
   double emaF, emaS, atr, rsi;
   double close, swingHi, swingLo;
};

struct DayStats
{
   double   net;
   int      trades, wins;
   datetime lastExit;
};

CTrade   trade;
string   sym;
TFData   g_tf[TF_N];
bool     g_ready = false;
int      g_bias = 0, g_medium = 0, g_long = 0;
int      g_fastBias = 0;
bool     g_entryCountertrend = false;
bool     g_entryM1Transition = false;
bool     g_lastEntryVirtualSL = false;
string   g_entryContext = "Menunggu evaluasi MTF";
string   g_lastBuyEvaluation = "Belum dievaluasi";
string   g_lastSellEvaluation = "Belum dievaluasi";
string   g_lastExecutionStatus = "Belum ada hasil eksekusi";
datetime g_lastDualEvaluationTime = 0;
datetime g_lastEntryAttemptTime = 0;
datetime g_lastM1EntryCycleBar = 0;
bool     g_m1RefreshOnly = false;
datetime g_entryCycleBar = 0;
datetime g_m1SignalBarTime = 0;
bool     g_m5FallbackAvailable = false; // Satu evaluasi struktural per candle M5; M1 tetap dipindai setiap candle.
datetime g_m1MarketLastBar = 0;
datetime g_m1DecisionLastBar = 0;
bool     g_entryM1Primary = false;
string   g_lastSelectedSetup = "NONE";
int      g_lastSelectedDirection = 0;
string   g_m1MarketFile = "";
string   g_m1DecisionFile = "";
long     g_m1MarketRows = 0;
long     g_m1DecisionRows = 0;
string   g_executionStage = "NOT_EVALUATED";
long     g_executionAuditSequence = 0;
double   g_currentSpread = 0.0;
double   g_signalRelativeVolume = 0.0;
double   g_spreadMedian = 0.0;
double   g_dynamicSpreadLimit = 0.0;
int      g_spreadSampleCount = 0;
int      g_spreadRecentSampleCount = 0;
datetime g_lastSpreadSample = 0;
int      g_spreadSampleNext = 0;
double   g_spreadSamples[720];
datetime g_spreadSampleTimes[720];
bool     g_weekendMode = false;
datetime g_bar = 0;
bool     g_barDone = true;
int      g_pending = -1;
int      g_cnt[R_N];
datetime g_day = 0;
string   g_status = "Menunggu data";
string   g_queue[];
datetime g_lastReport = 0;
int      g_lastDecision = 99;
datetime g_lastReportBar = 0;       // Waktu candle M5 terakhir yang sudah dilaporkan
datetime g_lastAnalyticsUpdate = 0;
bool     g_bookSubscribed = false;
bool     g_domAvailable = false;
double   g_domBidVol = 0.0, g_domAskVol = 0.0, g_domImbalance = 0.0;
double   g_domBidWallPrice = 0.0, g_domBidWallVol = 0.0;
double   g_domAskWallPrice = 0.0, g_domAskWallVol = 0.0;
string   g_domStatus = "Menunggu data DOM";
double   g_flowDelta = 0.0, g_flowCvd = 0.0, g_flowDeltaPct = 0.0;
double   g_tapeBuyVol = 0.0, g_tapeSellVol = 0.0;
int      g_tapeTrades = 0;
bool     g_realTapeAvailable = false;
string   g_flowStatus = "Menunggu data footprint";
string   g_trapSignal = "Belum ada konfirmasi jebakan";
double   g_vpoc = 0.0, g_vah = 0.0, g_val = 0.0;
double   g_profileTickVolume = 0.0;
string   g_profileStatus = "Menunggu volume profile";
double   g_liqLong10 = 0.0, g_liqLong20 = 0.0, g_liqLong50 = 0.0;
double   g_liqShort10 = 0.0, g_liqShort20 = 0.0, g_liqShort50 = 0.0;
string   g_gammaStatus = "Tidak tersedia: feed options/gamma tidak disediakan untuk BTCUSDm";
int      g_hADX = INVALID_HANDLE;
int      g_hSMCOBATR = INVALID_HANDLE;
double   g_adx = 0.0;
long     g_tms[];
double   g_tpx[];
int      g_spDir = 0;
double   g_spBase = 0.0, g_spPeak = 0.0, g_spPull = 0.0;
long     g_spStart = 0, g_spBlock = 0;
datetime g_lastBreakoutM5Bar = 0;
datetime g_breakoutConfirmedAt = 0;
int      g_breakoutDir = 0;
double   g_breakoutLevel = 0.0;
int      g_closedSinceEval = 0;
int      g_evalDay = -1;
double   g_lot = 0.01;
double   g_cur = 1.0;          // Akun Standard USD: OrderCalcProfit sudah dalam USD
// Economic-calendar state. Calendar timestamps are broker trade-server time.
datetime g_newsLastRefresh = 0;
datetime g_newsCooldownUntil = 0;
bool     g_majorNewsDayBlocked = false;
bool     g_newsAvailable = false;
bool     g_newsBlocked = false;
string   g_newsStatus = "Kalender belum diperbarui";
string   g_newsSummary = "Menunggu kalender ekonomi MT5";
string   g_newsTrend = "Belum ada data aktual untuk membaca bias berita";
string   g_newsActiveEvents = "";
string   g_newsNextEvent = "Tidak ada agenda berdampak tinggi dalam jendela";
datetime g_newsNextEventTime = 0;
ulong    g_newsNextValueId = 0;
CCanvas  g_infoCanvas;
bool     g_infoCanvasCreated = false;
string   g_panelCachedText = "";
string   g_panelRows[];
int      g_panelPage = 0;
int      g_panelRowsPerPage = 1;
int      g_panelWidthUsed = 0, g_panelHeightUsed = 0;
int      g_panelXUsed = 0, g_panelYUsed = 0;
bool     g_arrowHeld[4];
long     g_prevKeyboardControl = 1;
bool     g_keyboardControlCaptured = false;

// Lifetime account journal statistics (account currency: USD).
int      g_journalClosedPositions = 0;
int      g_journalWins = 0;
int      g_journalLosses = 0;
int      g_journalBreakeven = 0;
double   g_journalAccumulatedNet = 0.0;

// Continuous Market Learning v5.56: 24/7 market recorder + candidate shadow outcomes + post-evaluation execution audit.
datetime g_cmlLastProcessedBar = 0;
datetime g_cmlLastExecutionDecisionBar = 0;
long     g_cmlBarsRecorded = 0;
long     g_cmlCandidatesRecorded = 0;
long     g_cmlOutcomesResolved = 0;
long     g_cmlShadowWins = 0;
long     g_cmlShadowLosses = 0;
long     g_cmlShadowAmbiguous = 0;
long     g_cmlShadowTimeouts = 0;
long     g_cmlRejectedShadowWins = 0;
long     g_cmlRejectedShadowLosses = 0;
long     g_cmlDroppedSamples = 0;
long     g_cmlBackfilledBars = 0;
long     g_cmlSkippedBars = 0;
long     g_cmlGapInvalidatedSamples = 0;
int      g_cmlPendingCount = 0;
bool     g_cmlOperational = false;
bool     g_cmlStorageHealthy = false; // Kondisi recorder; tidak mematikan trading kecuali input fail-closed diaktifkan.
string   g_cmlStatus = "CML belum diinisialisasi";
string   g_cmlLastBarText = "Belum ada candle terekam";
string   g_cmlMarketFile = "";
string   g_cmlSetupFile = "";
string   g_cmlLastOutcome = "Belum ada outcome shadow";
string   g_cmlLearningSummary = "Belum cukup sampel untuk adaptasi";


// AURUM SMC / ORB state
bool     g_smcReady = false;
datetime g_lastSMCUpdate = 0;
double   g_smcSwingHigh = 0.0, g_smcSwingLow = 0.0;
datetime g_smcSwingHighTime = 0, g_smcSwingLowTime = 0;
int      g_smcStructureBias = 0;
string   g_smcStructureStatus = "Menunggu swing terkonfirmasi";
string   g_smcFvgStatus = "Menunggu FVG";
string   g_smcObStatus = "Menunggu Order Block";
double   g_smcBullFvgLow = 0.0, g_smcBullFvgHigh = 0.0;
double   g_smcBearFvgLow = 0.0, g_smcBearFvgHigh = 0.0;
double   g_smcBullObLow = 0.0, g_smcBullObHigh = 0.0;
double   g_smcBearObLow = 0.0, g_smcBearObHigh = 0.0;

long     g_orbMagic = 0;
bool     g_orbDone = false;
datetime g_orbRangeStart = 0, g_orbRangeEnd = 0, g_orbExpiry = 0;
double   g_orbHigh = 0.0, g_orbLow = 0.0;
ulong    g_orbBuyTicket = 0, g_orbSellTicket = 0;
string   g_orbState = "ORB nonaktif";
string   g_orbKey = "";

bool ORBHasPendingOrders();

struct TradeRec
{
   ulong    pid;
   string   setup;
   datetime opened, closed;
   double   net;
   long     reason;
};

struct CMLSideState
{
   bool rawSetup;
   bool eligible;
   bool mtfOK;
   bool h1OK;
   bool volumeOK;
   bool technicalOK;
   bool costOK;
   bool newsOK;
   bool trainable;
   string setup;
   string blockers;
   double relativeVolume;
   double signalATR;
   double entryReference;
   int setupCode;
};

//+------------------------------------------------------------------+
//| UTIL                                                             |
//+------------------------------------------------------------------+
double Limit(double v, double lo, double hi) { return MathMax(lo, MathMin(hi, v)); }
int    Digit() { return (int)SymbolInfoInteger(sym, SYMBOL_DIGITS); }
string Px(double p) { return DoubleToString(p, Digit()); }

double NormPrice(double p)
{
   double ts = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
   if(ts > 0.0) p = MathRound(p / ts) * ts;
   return NormalizeDouble(p, Digit());
}

double StopsDist()
{
   long lv = MathMax(SymbolInfoInteger(sym, SYMBOL_TRADE_STOPS_LEVEL),
                     SymbolInfoInteger(sym, SYMBOL_TRADE_FREEZE_LEVEL));
   return (double)lv * SymbolInfoDouble(sym, SYMBOL_POINT);
}

// Nilai uang untuk pergerakan harga $1; volume eksplisit agar manajemen posisi
// tidak bergantung pada nilai g_lot yang mungkin berubah pada entry berikutnya.
double ValuePerDollarForVolume(const double price, const double volume)
{
   if(price <= 0.0 || volume <= 0.0) return 0.0;
   double p = 0.0;
   if(!OrderCalcProfit(ORDER_TYPE_BUY, sym, volume, price, price + 100.0, p)) return 0.0;
   return p / 100.0 / g_cur;
}

double ValuePerDollar(const double price)
{
   return ValuePerDollarForVolume(price, g_lot);
}

double TPMinUSD()  { return InpTPMinUSD; }
double TPMaxUSD()  { return InpTPMaxUSD; }

// Exness BTCUSDm Standard uses a 1 BTC contract per 1.00 lot.
// Keep the original price-distance/cost model in account USD, but cap risk
// against current equity so the 100x larger minimum contract cannot silently
// consume an excessive fraction of a small USD account.
double MaxRiskUSD()
{
   double absoluteCap = InpMaxRiskUSD;
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   if(InpMaxRiskEquityPct > 0.0 && equity > 0.0)
      absoluteCap = MathMin(absoluteCap, equity * InpMaxRiskEquityPct / 100.0);
   return MathMax(0.0, absoluteCap);
}

double AccountSymbolRiskLimitUSD()
{
   if(InpAccountMaxSymbolRiskUSD <= 0.0) return 0.0;
   double limit = InpAccountMaxSymbolRiskUSD;
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   if(InpAccountMaxSymbolRiskEquityPct > 0.0 && equity > 0.0)
      limit = MathMin(limit, equity * InpAccountMaxSymbolRiskEquityPct / 100.0);
   return MathMax(0.0, limit);
}

double CostUSD()
{
   // Komisi round-turn + cadangan slippage; keduanya dalam mata uang akun USD.
   return (InpCommissionPerLotUSD * g_lot + InpSlipReserveUSD);
}

double CostUSDForVolume(const double volume)
{
   return (InpCommissionPerLotUSD * volume + InpSlipReserveUSD);
}

// Nilai internal strategi memakai mata uang akun (USD) agar perilaku strategi v5.1 tidak berubah.
// Laporan menggunakan mata uang akun USD.
string MoneyUnit() { return AccountInfoString(ACCOUNT_CURRENCY); }
double MoneyDisplay(const double usdValue) { return usdValue; }

datetime DayStart()
{
   MqlDateTime d;
   TimeToStruct(TimeCurrent(), d);
   d.hour = 0; d.min = 0; d.sec = 0;
   return StructToTime(d);
}

string DirText(int score)
{
   if(score >= InpMinBias)  return "BUY";
   if(score <= -InpMinBias) return "SELL";
   return "TUNGGU";
}

string DirIcon(int score)
{
   if(score >= InpMinBias)  return "🟢";
   if(score <= -InpMinBias) return "🔴";
   return "🟡";
}

//+------------------------------------------------------------------+
//| DATA MULTI TIMEFRAME                                             |
//+------------------------------------------------------------------+
bool UpdateTF(TFData &t)
{
   t.valid = false;
   double f[], s[], a[], r[];
   MqlRates m[];
   ArraySetAsSeries(f, true); ArraySetAsSeries(s, true);
   ArraySetAsSeries(a, true); ArraySetAsSeries(r, true);
   ArraySetAsSeries(m, true);
   if(CopyBuffer(t.hFast, 0, 1, 4, f) != 4) return false;
   if(CopyBuffer(t.hSlow, 0, 1, 4, s) != 4) return false;
   if(CopyBuffer(t.hATR, 0, 1, 1, a) != 1) return false;
   if(CopyBuffer(t.hRSI, 0, 1, 1, r) != 1) return false;
   if(CopyRates(sym, t.tf, 1, 10, m) != 10) return false;
   if(a[0] <= 0.0) return false;

   t.emaF = f[0]; t.emaS = s[0]; t.atr = a[0]; t.rsi = r[0]; t.close = m[0].close;
   t.swingHi = m[0].high; t.swingLo = m[0].low;
   for(int i = 1; i < 10; i++)
   {
      t.swingHi = MathMax(t.swingHi, m[i].high);
      t.swingLo = MathMin(t.swingLo, m[i].low);
   }

   double sc = 0.0;
   sc += (t.emaF > t.emaS) ? 0.35 : -0.35;
   sc += (t.close > t.emaS) ? 0.25 : -0.25;
   sc += Limit((s[0] - s[3]) / t.atr * 0.80, -0.25, 0.25);
   sc += Limit((m[0].close - m[3].close) / t.atr * 0.10, -0.15, 0.15);
   t.score = sc;
   t.valid = true;
   return true;
}

void UpdateModel()
{
   for(int i = 0; i < TF_N; i++) UpdateTF(g_tf[i]);
   // M5/M15/H1 remain the structural context. M1 is also evaluated as the
   // independent momentum trigger when a closed M1 impulse is available.
   double adx[];
   bool adxOk = (CopyBuffer(g_hADX, 0, 1, 1, adx) == 1);
   if(adxOk) g_adx = adx[0];
   g_ready = adxOk && g_tf[1].valid && g_tf[2].valid && g_tf[3].valid;
   if(!g_ready) return;

   // Decision bias untuk entry: M5 70%, M15 30%. H1 menjadi konteks.
   g_bias = (int)MathRound(100.0 * (0.70 * g_tf[1].score + 0.30 * g_tf[2].score));
   g_fastBias = g_bias;
   double h4 = g_tf[4].valid ? g_tf[4].score : 0.0;
   double d1 = g_tf[5].valid ? g_tf[5].score : 0.0;
   g_medium = (int)MathRound(100.0 * (0.25 * g_tf[2].score + 0.45 * g_tf[3].score + 0.30 * h4));
   g_long   = (int)MathRound(100.0 * (0.40 * h4 + 0.60 * d1));
}

// Composite context uses closed M5 as primary signal (70%) and M15 as direction
// filter (30%). The separate M1 momentum engine may select an entry trigger, but
// it never replaces M5/M15/H1 context validation.
int CalculateFastBias()
{
   if(!g_tf[1].valid || !g_tf[2].valid) return 0;
   return (int)MathRound(100.0 * (0.70 * g_tf[1].score + 0.30 * g_tf[2].score));
}

// Resolve direction from the composite model first. If H1 is the main source of
// conflict, a strong and aligned M5/M15 impulse may define a short countertrend scalp.
int ResolveEntryDirection(int &fastBias)
{
   fastBias = CalculateFastBias();
   int compositeDir = (g_bias >= InpMinBias) ? 1 : ((g_bias <= -InpMinBias) ? -1 : 0);

   if(InpAdaptiveH1Filter && MathAbs(fastBias) >= InpCountertrendMinFastBias)
   {
      int fastDir = (fastBias > 0) ? 1 : -1;
      bool h1Opposes = (fastDir * g_tf[3].score < -InpMaxH1CounterScore);
      bool m15Accepts = (fastDir * g_tf[2].score >= -InpCountertrendMaxM15Against);
      if(h1Opposes && m15Accepts)
         return fastDir;
   }
   return compositeDir;
}

// H1 remains a hard contextual warning. Countertrend is allowed only with strong
// M5/M15 fast bias, controlled M15 conflict and H1 short of the absolute hard block.
bool CheckH1Context(const int dir, const int fastBias,
                    bool &countertrend, string &reason)
{
   countertrend = false;
   reason = "";
   if(dir == 0 || !g_tf[3].valid)
   {
      reason = "Data H1 atau arah entry belum valid";
      return false;
   }

   double alignedH1 = dir * g_tf[3].score;
   if(alignedH1 >= -InpMaxH1CounterScore)
   {
      reason = "H1 searah/netral relatif terhadap arah entry";
      return true;
   }

   countertrend = true;
   if(!InpAdaptiveH1Filter)
   {
      reason = StringFormat("H1 kontra (%.2f); adaptive H1 OFF", g_tf[3].score);
      return false;
   }
   if(alignedH1 <= -InpH1AbsoluteHardBlock)
   {
      reason = StringFormat("H1 kontra ekstrem (%.2f), hard-block aktif", g_tf[3].score);
      return false;
   }

   // M1 transition has already passed its dedicated M5/M15/H1 and candle
   // progression checks. Do not repeat the same confirmation as a second veto.
   if(g_entryM1Transition)
   {
      reason = StringFormat("H1 kontra moderat diterima oleh M1 transition | H1 %.2f | risiko x%.2f",
                            alignedH1, InpM1TransitionRiskFactor);
      return true;
   }

   // M1 structural triggers can take a controlled countertrend entry when M5
   // is no longer strongly opposed and M15 is neutral/supportive.
   if(g_entryM1Primary && alignedH1 > -0.80 &&
      dir * g_tf[1].score >= -0.10 && dir * g_tf[2].score >= -0.15 &&
      g_adx >= InpHardMinADX)
   {
      reason = StringFormat("H1 kontra moderat diterima oleh M1 structural trigger | H1 %.2f | risiko x%.2f",
                            alignedH1, InpCountertrendRiskFactor);
      return true;
   }

   if(dir * fastBias < InpCountertrendMinFastBias)
   {
      reason = StringFormat("Countertrend ditolak: fast bias %d di bawah %d", dir * fastBias,
                            InpCountertrendMinFastBias);
      return false;
   }
   if(dir * g_tf[1].score < InpCountertrendMinM5Score)
   {
      reason = StringFormat("Countertrend ditolak: skor M5 %.2f di bawah %.2f",
                            dir * g_tf[1].score, InpCountertrendMinM5Score);
      return false;
   }
   if(dir * g_tf[2].score < -InpCountertrendMaxM15Against)
   {
      reason = StringFormat("Countertrend ditolak: M15 terlalu kontra, skor searah %.2f (batas -%.2f)",
                            dir * g_tf[2].score, InpCountertrendMaxM15Against);
      return false;
   }
   if(g_adx < InpCountertrendMinADX)
   {
      reason = StringFormat("Countertrend ditolak: ADX %.1f di bawah %.1f", g_adx,
                            InpCountertrendMinADX);
      return false;
   }
   reason = StringFormat("Countertrend tervalidasi | fast %d | H1 %.2f | risiko x%.2f",
                         dir * fastBias, g_tf[3].score, InpCountertrendRiskFactor);
   return true;
}

bool CheckM15DirectionalContext(const int dir, const int fastBias,
                                bool &softCounter, string &reason)
{
   softCounter = false;
   reason = "";
   if(dir == 0 || !g_tf[1].valid || !g_tf[2].valid)
   {
      reason = "Data M5/M15 belum valid";
      return false;
   }
   double alignedM15 = dir * g_tf[2].score;
   if(alignedM15 < -InpMaxM15CounterScore)
   {
      reason = StringFormat("M15 kontra kuat: skor searah %.2f, batas -%.2f",
                            alignedM15, InpMaxM15CounterScore);
      return false;
   }
   if(alignedM15 >= -InpM15NeutralBand)
   {
      reason = StringFormat("M15 searah/netral (%.2f; neutral band -%.2f)",
                            alignedM15, InpM15NeutralBand);
      return true;
   }

   softCounter = true;
   if(g_entryM1Transition)
   {
      reason = StringFormat("M15 konflik ringan diterima setelah validasi M1 transition (%.2f); risiko x%.2f",
                            alignedM15, InpM15CounterRiskFactor);
      return true;
   }
   if(g_entryM1Primary && alignedM15 >= -0.15 && dir * g_tf[1].score >= -0.10)
   {
      reason = StringFormat("M15 konflik terbatas diterima oleh M1 primary (%.2f); risiko x%.2f",
                            alignedM15, InpM15CounterRiskFactor);
      return true;
   }
   if(dir * fastBias < InpM15CounterMinFastBias ||
      dir * g_tf[1].score < InpM15CounterMinM5Score)
   {
      reason = StringFormat("M15 konflik %.2f: dukungan M5/fast bias belum mencukupi (%d / %.2f)",
                            alignedM15, dir * fastBias, dir * g_tf[1].score);
      return false;
   }
   reason = StringFormat("M15 konflik ringan %.2f diterima dengan pengurangan risiko x%.2f",
                         alignedM15, InpM15CounterRiskFactor);
   return true;
}

//+------------------------------------------------------------------+
//| RIWAYAT HARIAN                                                   |
//+------------------------------------------------------------------+
void GetDayStats(DayStats &st)
{
   st.net = 0.0; st.trades = 0; st.wins = 0; st.lastExit = 0;
   if(!HistorySelect(DayStart(), TimeCurrent() + 60)) return;
   int total = HistoryDealsTotal();
   for(int i = 0; i < total; i++)
   {
      ulong d = HistoryDealGetTicket(i);
      if(d == 0) continue;
      if(HistoryDealGetString(d, DEAL_SYMBOL) != sym) continue;
      if(HistoryDealGetInteger(d, DEAL_MAGIC) != InpMagic) continue;
      double v = HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_SWAP) +
                 HistoryDealGetDouble(d, DEAL_COMMISSION) + HistoryDealGetDouble(d, DEAL_FEE);
      st.net += v / g_cur;
      if(HistoryDealGetInteger(d, DEAL_ENTRY) == DEAL_ENTRY_IN) continue;
      st.trades++;
      st.lastExit = (datetime)HistoryDealGetInteger(d, DEAL_TIME);
      if(v > 0.0) st.wins++;
   }
}

int MyPositions(bool &foreign)
{
   int n = 0;
   foreign = false;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i);
      if(tk == 0 || PositionGetString(POSITION_SYMBOL) != sym) continue;
      if(PositionGetInteger(POSITION_MAGIC) == InpMagic) n++;
      else foreign = true;
   }
   return n;
}

int AccountSymbolPositionCount()
{
   int count = 0;
   for(int i = PositionsTotal() - 1; i >= 0; --i)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) == sym)
         count++;
   }
   return count;
}

int AccountSymbolPendingOrderCount()
{
   int count = 0;
   for(int i = OrdersTotal() - 1; i >= 0; --i)
   {
      ulong ticket = OrderGetTicket(i);
      if(ticket == 0) continue;
      if(OrderGetString(ORDER_SYMBOL) == sym)
         count++;
   }
   return count;
}

string AccountSymbolPositionSummary()
{
   string out = "";
   for(int i = PositionsTotal() - 1; i >= 0; --i)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || PositionGetString(POSITION_SYMBOL) != sym) continue;
      long magic = PositionGetInteger(POSITION_MAGIC);
      ENUM_POSITION_TYPE type = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      string side = (type == POSITION_TYPE_BUY) ? "BUY" : "SELL";
      double volume = PositionGetDouble(POSITION_VOLUME);
      double sl = PositionGetDouble(POSITION_SL);
      double profit = PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
      out += StringFormat("#%I64u %s %.2f lot | Magic %I64d | SL %s | floating %.2f USD\n",
                          ticket, side, volume, magic, sl > 0.0 ? Px(sl) : "NONE", profit);
   }
   if(out == "") out = "Tidak ada posisi terbuka pada simbol ini\n";
   return out;
}

//==================== PERSISTENT VIRTUAL STOP LOSS ==================
// Uses terminal Global Variables keyed by account, Magic and POSITION_IDENTIFIER.
// POSITION_IDENTIFIER survives ticket changes during the lifetime of a position.
string VirtualStopKey(const ulong positionId)
{
   return StringFormat("SC5VSL_%I64d_%I64d_%I64u",
                       (long)AccountInfoInteger(ACCOUNT_LOGIN), InpMagic, positionId);
}

bool SaveVirtualStop(const ulong positionId, const double stopPrice)
{
   if(positionId == 0 || stopPrice <= 0.0 || !MathIsValidNumber(stopPrice)) return false;
   string key = VirtualStopKey(positionId);
   ResetLastError();
   datetime changed = GlobalVariableSet(key, stopPrice);
   if(changed == 0 || !GlobalVariableCheck(key))
   {
      PrintFormat("Gagal menyimpan virtual SL untuk position ID %I64u. Error=%d",
                  positionId, GetLastError());
      return false;
   }
   GlobalVariablesFlush();
   return true;
}

bool LoadVirtualStop(const ulong positionId, double &stopPrice)
{
   stopPrice = 0.0;
   if(positionId == 0) return false;
   string key = VirtualStopKey(positionId);
   if(!GlobalVariableCheck(key)) return false;
   stopPrice = GlobalVariableGet(key);
   return (stopPrice > 0.0 && MathIsValidNumber(stopPrice));
}

void DeleteVirtualStop(const ulong positionId)
{
   if(positionId == 0) return;
   string key = VirtualStopKey(positionId);
   if(GlobalVariableCheck(key))
   {
      GlobalVariableDel(key);
      GlobalVariablesFlush();
   }
}

bool FindPositionTicketByIdentifier(const ulong positionId, ulong &ticket)
{
   ticket = 0;
   if(positionId == 0) return false;
   for(int i = PositionsTotal() - 1; i >= 0; --i)
   {
      ulong currentTicket = PositionGetTicket(i);
      if(currentTicket == 0) continue;
      if((ulong)PositionGetInteger(POSITION_IDENTIFIER) == positionId)
      {
         ticket = currentTicket;
         return true;
      }
   }
   return false;
}

bool PositionIdentifierIsOpen(const ulong positionId)
{
   ulong ticket = 0;
   return FindPositionTicketByIdentifier(positionId, ticket);
}

bool GetLastManagedPosition(const int direction, const double expectedFill,
                            ulong &positionId, ulong &positionTicket)
{
   positionId = 0;
   positionTicket = 0;

   // Preferred source: the position identifier carried by the executed deal.
   ulong deal = trade.ResultDeal();
   if(deal > 0 && HistoryDealSelect(deal))
   {
      string dealSymbol = HistoryDealGetString(deal, DEAL_SYMBOL);
      long dealMagic = HistoryDealGetInteger(deal, DEAL_MAGIC);
      ENUM_DEAL_TYPE dealType = (ENUM_DEAL_TYPE)HistoryDealGetInteger(deal, DEAL_TYPE);
      if(dealSymbol == sym && dealMagic == InpMagic &&
         ((direction > 0 && dealType == DEAL_TYPE_BUY) ||
          (direction < 0 && dealType == DEAL_TYPE_SELL)))
         positionId = (ulong)HistoryDealGetInteger(deal, DEAL_POSITION_ID);
   }
   if(positionId > 0 && FindPositionTicketByIdentifier(positionId, positionTicket))
      return true;

   // Fallback for brokers/builds where ResultDeal history is not immediately selectable.
   double tickSize = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
   double tolerance = MathMax(20.0 * tickSize, 5.0 * SymbolInfoDouble(sym, SYMBOL_POINT));
   datetime newestTime = 0;
   ulong recentTicket = 0, recentPositionId = 0;
   datetime recentTime = 0;
   for(int i = PositionsTotal() - 1; i >= 0; --i)
   {
      ulong currentTicket = PositionGetTicket(i);
      if(currentTicket == 0 || PositionGetString(POSITION_SYMBOL) != sym ||
         PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;
      int currentDirection = PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1;
      if(currentDirection != direction) continue;
      double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
      datetime openTime = (datetime)PositionGetInteger(POSITION_TIME);
      if(openTime >= TimeCurrent() - 30 && openTime >= recentTime)
      {
         recentTime = openTime;
         recentTicket = currentTicket;
         recentPositionId = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
      }
      if(expectedFill > 0.0 && MathAbs(openPrice - expectedFill) > tolerance) continue;
      if(openTime >= newestTime)
      {
         newestTime = openTime;
         positionTicket = currentTicket;
         positionId = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
      }
   }
   // If fill-price matching failed but a new managed position appeared moments ago,
   // select that one so storage can still be attached before returning control.
   if(positionId == 0 && recentPositionId > 0)
   {
      positionId = recentPositionId;
      positionTicket = recentTicket;
   }
   return (positionId > 0 && positionTicket > 0);
}

bool EnsureBrokerHardFloor(const ulong ticket, const int direction,
                           const double desiredFloor, const double takeProfit,
                           const string source)
{
   if(ticket == 0 || desiredFloor <= 0.0 || !PositionSelectByTicket(ticket))
      return false;

   double currentSL = PositionGetDouble(POSITION_SL);
   double tickSize = MathMax(SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE),
                             SymbolInfoDouble(sym, SYMBOL_POINT));
   bool tooWideOrMissing = (currentSL <= 0.0);
   if(!tooWideOrMissing)
   {
      // BUY: a lower broker SL is farther/worse. SELL: a higher broker SL is farther/worse.
      if(direction > 0) tooWideOrMissing = (currentSL < desiredFloor - tickSize);
      else              tooWideOrMissing = (currentSL > desiredFloor + tickSize);
   }

   if(tooWideOrMissing)
   {
      if(!ModifyManagedPosition(ticket, desiredFloor, takeProfit))
      {
         PrintFormat("Hybrid hard floor gagal dipasang/dirapatkan #%I64u (%s)", ticket, source);
         return false;
      }
   }

   if(!PositionSelectByTicket(ticket)) return false;
   currentSL = PositionGetDouble(POSITION_SL);
   if(currentSL <= 0.0) return false;
   if(direction > 0 && currentSL < desiredFloor - tickSize) return false;
   if(direction < 0 && currentSL > desiredFloor + tickSize) return false;
   return true;
}

bool ProtectNewPosition(const int direction, const double virtualStop,
                        const double hardFloorStop, const double takeProfit,
                        const double expectedFill, const string source)
{
   g_lastEntryVirtualSL = false;
   if(!InpStealthSL) return true;

   ulong positionId = 0, positionTicket = 0;
   if(!GetLastManagedPosition(direction, expectedFill, positionId, positionTicket))
   {
      g_status = "Posisi terbuka tetapi ticket/identifier tidak dapat diverifikasi untuk proteksi SL";
      Print(g_status, " | source=", source);
      for(int i = PositionsTotal() - 1; i >= 0; --i)
      {
         ulong candidate = PositionGetTicket(i);
         if(candidate == 0 || PositionGetString(POSITION_SYMBOL) != sym ||
            PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;
         int candidateDir = PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1;
         datetime candidateTime = (datetime)PositionGetInteger(POSITION_TIME);
         if(candidateDir == direction && candidateTime >= TimeCurrent() - 30)
            CloseManagedPosition(candidate, "cannot attach hybrid stop state");
      }
      return false;
   }

   MqlTick liveTick;
   if(!SymbolInfoTick(sym, liveTick))
   {
      g_status = "Tick tidak tersedia saat mengaktifkan hybrid stop";
      CloseManagedPosition(positionTicket, "no quote while activating hybrid stop");
      return false;
   }
   bool alreadyTriggered = (direction > 0) ? (liveTick.bid <= virtualStop) : (liveTick.ask >= virtualStop);
   if(alreadyTriggered)
   {
      g_status = "Harga sudah menyentuh virtual SL saat proteksi diaktifkan; posisi ditutup";
      CloseManagedPosition(positionTicket, "virtual SL already touched at activation");
      return false;
   }

   bool hybridFloor = InpHybridHardFloorEnable;
   if(hybridFloor)
   {
      if(!EnsureBrokerHardFloor(positionTicket, direction, hardFloorStop, takeProfit, source))
      {
         // Last-resort broker protection is the nearer virtual SL, never an empty stop.
         if(InpStealthSLFallbackHard &&
            ModifyManagedPosition(positionTicket, virtualStop, takeProfit))
         {
            g_lastEntryVirtualSL = false;
            g_status = "Hybrid floor gagal diverifikasi; hard SL pada level virtual dipasang sebagai fallback";
            Queue("⚠️ <b>HYBRID HARD FLOOR FALLBACK</b>\nBroker floor darurat gagal diverifikasi. Hard SL yang lebih dekat dipasang pada level virtual.");
            return true;
         }
         g_status = "Hybrid hard floor gagal dipasang dan fallback gagal; posisi ditutup";
         CloseManagedPosition(positionTicket, "hybrid hard floor installation failure");
         return false;
      }
   }

   if(SaveVirtualStop(positionId, virtualStop))
   {
      g_lastEntryVirtualSL = true;
      if(InpStealthSLNotify)
      {
         string floorText = hybridFloor ? Px(hardFloorStop) : "tidak dipasang";
         Queue(StringFormat("🛡️ <b>HYBRID STOP AKTIF</b> | %s %s\nPosition ID: %I64u\nVirtual SL utama: %s\nHard floor broker: %s\nMultiplier: %.2fx\nVirtual SL memerlukan terminal/VPS aktif; hard floor tetap di broker.",
                            sym, direction > 0 ? "BUY" : "SELL", positionId,
                            Px(virtualStop), floorText,
                            hybridFloor ? InpHardFloorMultiplier : 1.0));
      }
      return true;
   }

   // If local state cannot persist, fall back to a closer broker hard SL.
   if(InpStealthSLFallbackHard && ModifyManagedPosition(positionTicket, virtualStop, takeProfit))
   {
      g_lastEntryVirtualSL = false;
      g_status = "Virtual SL gagal disimpan; hard SL broker dipasang pada level virtual";
      Print(g_status, " | position ID=", positionId, " | source=", source);
      Queue("⚠️ <b>HYBRID STOP FALLBACK</b>\nPenyimpanan virtual gagal. Broker hard SL dipasang pada level virtual yang lebih dekat.");
      return true;
   }

   g_status = "Gagal menyimpan virtual SL dan fallback hard SL; posisi ditutup demi keselamatan";
   Print(g_status, " | position ID=", positionId, " | source=", source);
   CloseManagedPosition(positionTicket, "virtual SL storage failure");
   return false;
}

// Restore/migrate protection on terminal start. Missing virtual state with no broker SL
// is treated as an unsafe orphan and closed immediately.
void RestoreStealthStops()
{
   for(int i = PositionsTotal() - 1; i >= 0; --i)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || PositionGetString(POSITION_SYMBOL) != sym ||
         PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;

      ulong positionId = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
      int direction = PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1;
      double serverSL = PositionGetDouble(POSITION_SL);
      double tp = PositionGetDouble(POSITION_TP);
      double storedSL = 0.0;
      bool hasVirtual = LoadVirtualStop(positionId, storedSL);

      if(InpStealthSL)
      {
         if(!hasVirtual)
         {
            if(serverSL <= 0.0)
            {
               string msg = StringFormat("STEALTH SL STATE HILANG: posisi #%I64u tidak punya virtual SL maupun hard SL. Posisi ditutup untuk mencegah risiko tanpa batas.", ticket);
               Print(msg);
               Queue("🚨 <b>STEALTH SL RECOVERY</b>\n" + HtmlSafe(msg));
               CloseManagedPosition(ticket, "missing virtual SL state on startup");
               continue;
            }
            // Migrate a position opened by an older hard-SL build.
            if(!SaveVirtualStop(positionId, serverSL))
            {
               PrintFormat("Virtual SL migration gagal untuk #%I64u; hard SL broker dipertahankan", ticket);
               continue;
            }
            storedSL = serverSL;
            hasVirtual = true;
         }

         if(serverSL > 0.0 && hasVirtual)
         {
            // The virtual stop is usually tighter. Preserve the more protective level
            // in local storage while retaining the broker hard floor as emergency cover.
            double saferSL = (direction > 0) ? MathMax(storedSL, serverSL) : MathMin(storedSL, serverSL);
            if(MathAbs(saferSL - storedSL) >= SymbolInfoDouble(sym, SYMBOL_POINT))
            {
               if(SaveVirtualStop(positionId, saferSL)) storedSL = saferSL;
            }
            PrintFormat("Hybrid protection restored #%I64u | virtual SL %s | broker hard floor %s",
                        ticket, Px(storedSL), Px(serverSL));
         }
         else if(InpHybridHardFloorEnable && hasVirtual && serverSL <= 0.0)
         {
            // Legacy v5.46 virtual-only positions have no historical initial-distance
            // record. Do not invent a wider floor: install their existing virtual level
            // as a closer broker-side fallback, which is conservative and verifiable.
            if(ModifyManagedPosition(ticket, storedSL, tp))
            {
               PrintFormat("Legacy virtual-only position #%I64u migrated to broker fallback SL %s",
                           ticket, Px(storedSL));
               Queue(StringFormat("🛡️ <b>HYBRID RECOVERY</b> | Ticket #%I64u\nVirtual state dipulihkan; broker fallback dipasang pada level virtual %s.",
                                  ticket, Px(storedSL)));
            }
            else
            {
               PrintFormat("Tidak dapat memasang broker fallback pada posisi legacy #%I64u; posisi ditutup", ticket);
               CloseManagedPosition(ticket, "legacy virtual-only position could not be hardened");
            }
         }
      }
      else
      {
         // Switching stealth OFF must not leave a virtual-only position unprotected.
         if(serverSL <= 0.0)
         {
            if(hasVirtual && ModifyManagedPosition(ticket, storedSL, tp))
               DeleteVirtualStop(positionId);
            else
            {
               PrintFormat("Stealth OFF tetapi hard SL tidak dapat dipulihkan untuk #%I64u; posisi ditutup", ticket);
               CloseManagedPosition(ticket, "cannot migrate virtual SL to broker SL");
            }
         }
         else if(hasVirtual) DeleteVirtualStop(positionId);
      }
   }
}

// Estimate current worst-case loss for every open position on this symbol, regardless of Magic.
// For hybrid positions, use the farther of virtual SL and broker hard floor: this is the
// emergency loss boundary, not the tighter normal virtual exit.
bool AccountSymbolOpenRisk(double &riskTotal, string &reason)
{
   riskTotal = 0.0;
   reason = "";
   for(int i = PositionsTotal() - 1; i >= 0; --i)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || PositionGetString(POSITION_SYMBOL) != sym) continue;

      double volume = PositionGetDouble(POSITION_VOLUME);
      double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
      double stopPrice = PositionGetDouble(POSITION_SL);
      long positionMagic = PositionGetInteger(POSITION_MAGIC);
      ulong positionId = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
      if(InpStealthSL && positionMagic == InpMagic)
      {
         double virtualStop = 0.0;
         bool hasVirtual = LoadVirtualStop(positionId, virtualStop);
         ENUM_POSITION_TYPE virtualType = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);

         // Hybrid mode must retain a broker-side emergency floor. A virtual
         // GlobalVariable alone is not counted as offline protection.
         if(InpHybridHardFloorEnable && stopPrice <= 0.0)
         {
            reason = StringFormat("Posisi #%I64u memiliki virtual state tetapi hard floor broker tidak ada; entry baru ditahan",
                                  ticket);
            return false;
         }

         if(hasVirtual)
         {
            if(stopPrice <= 0.0) stopPrice = virtualStop;
            else stopPrice = (virtualType == POSITION_TYPE_BUY)
                             ? MathMin(stopPrice, virtualStop) : MathMax(stopPrice, virtualStop);
         }
      }
      ENUM_POSITION_TYPE posType = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      if(volume <= 0.0 || openPrice <= 0.0)
      {
         reason = StringFormat("Data posisi #%I64u tidak valid untuk hitung risiko akun", ticket);
         return false;
      }
      if(stopPrice <= 0.0)
      {
         if(InpBlockIfExistingPositionNoSL)
         {
            reason = StringFormat("Posisi #%I64u pada %s tidak memiliki SL; entry baru ditahan", ticket, sym);
            return false;
         }
         riskTotal += MaxRiskUSD(); // konservatif: anggap satu posisi tanpa SL memakai seluruh risk budget normal
         continue;
      }

      ENUM_ORDER_TYPE orderType = (posType == POSITION_TYPE_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
      double estimated = 0.0;
      if(!OrderCalcProfit(orderType, sym, volume, openPrice, stopPrice, estimated))
      {
         reason = StringFormat("OrderCalcProfit gagal untuk posisi #%I64u; risiko akun tidak dapat diverifikasi", ticket);
         return false;
      }
      double lossAtSL = MathMax(0.0, -estimated) / g_cur;
      // OrderCalcProfit(openPrice -> stopPrice) already measures the adverse
      // price move from the executed side of the quote. Adding current spread
      // here would charge the spread twice. Keep commission and slippage reserve.
      riskTotal += lossAtSL + InpCommissionPerLotUSD * volume + InpSlipReserveUSD;
   }

   // Pending orders also reserve account risk. Counting only their slot while
   // omitting their possible loss would understate combined symbol exposure.
   for(int i = OrdersTotal() - 1; i >= 0; --i)
   {
      ulong orderTicket = OrderGetTicket(i);
      if(orderTicket == 0 || OrderGetString(ORDER_SYMBOL) != sym) continue;
      ENUM_ORDER_TYPE pendingType = (ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      ENUM_ORDER_TYPE calcType;
      if(pendingType == ORDER_TYPE_BUY_LIMIT || pendingType == ORDER_TYPE_BUY_STOP ||
         pendingType == ORDER_TYPE_BUY_STOP_LIMIT)
         calcType = ORDER_TYPE_BUY;
      else if(pendingType == ORDER_TYPE_SELL_LIMIT || pendingType == ORDER_TYPE_SELL_STOP ||
              pendingType == ORDER_TYPE_SELL_STOP_LIMIT)
         calcType = ORDER_TYPE_SELL;
      else
         continue;

      double volume = OrderGetDouble(ORDER_VOLUME_CURRENT);
      if(volume <= 0.0) volume = OrderGetDouble(ORDER_VOLUME_INITIAL);
      double openPrice = OrderGetDouble(ORDER_PRICE_OPEN);
      double stopPrice = OrderGetDouble(ORDER_SL);
      if(volume <= 0.0 || openPrice <= 0.0)
      {
         reason = StringFormat("Pending order #%I64u memiliki volume/harga tidak valid; risiko tidak dapat diverifikasi",
                               orderTicket);
         return false;
      }
      if(stopPrice <= 0.0)
      {
         if(InpBlockIfExistingPositionNoSL)
         {
            reason = StringFormat("Pending order #%I64u pada %s tidak memiliki SL; entry baru ditahan",
                                  orderTicket, sym);
            return false;
         }
         riskTotal += MaxRiskUSD();
         continue;
      }

      double pendingProfit = 0.0;
      if(!OrderCalcProfit(calcType, sym, volume, openPrice, stopPrice, pendingProfit))
      {
         reason = StringFormat("OrderCalcProfit gagal untuk pending order #%I64u; risiko akun tidak dapat diverifikasi",
                               orderTicket);
         return false;
      }
      // The pending entry price and its stop define the full adverse move;
      // spread remains a separate market-quality filter, not a second risk charge.
      riskTotal += MathMax(0.0, -pendingProfit) / g_cur +
                   InpCommissionPerLotUSD * volume + InpSlipReserveUSD;
   }
   return true;
}

//+------------------------------------------------------------------+
//| WAKTU, BERITA, TICK                                              |
//+------------------------------------------------------------------+
datetime ToLocal(datetime server)
{
   double diff = (double)(TimeGMT() + InpTzOffset * 3600 - TimeTradeServer());
   return server + (int)(MathRound(diff / 1800.0) * 1800);
}

int LocalHour(datetime server)
{
   MqlDateTime d;
   TimeToStruct(ToLocal(server), d);
   return d.hour;
}

string Session()
{
   int h = LocalHour(TimeCurrent());
   if(h >= 7 && h < 14)  return "Asia";
   if(h >= 14 && h < 20) return "London";
   if(h >= 20 || h < 5)  return "New York";
   return "Transisi";
}

// Session() is a descriptive label only. v5.56 does not block any weekday, hour,
// Asia/London/New York period, or weekend; only material news/risk/execution gates apply.
//====================================================================
// ECONOMIC NEWS INTELLIGENCE (MT5 Economic Calendar)
// Semua waktu kalender MT5 menggunakan trade-server time.
// Arah USD hanya inferensi heuristik dari actual-vs-forecast untuk
// jenis indikator yang dikenali; bukan sinyal arah BTC yang dijamin.
//====================================================================
string UpperCopy(const string source)
{
   string value = source;
   StringToUpper(value);
   return value;
}

string NewsTheme(const string eventName)
{
   string n = UpperCopy(eventName);
   if(StringFind(n, "CPI") >= 0 || StringFind(n, "PCE") >= 0 ||
      StringFind(n, "INFLATION") >= 0 || StringFind(n, "PRICE INDEX") >= 0)
      return "Inflasi / tekanan harga";
   if(StringFind(n, "FOMC") >= 0 || StringFind(n, "FEDERAL FUNDS") >= 0 ||
      StringFind(n, "INTEREST RATE") >= 0 || StringFind(n, "RATE DECISION") >= 0 ||
      StringFind(n, "POWELL") >= 0)
      return "Kebijakan Fed / suku bunga";
   if(StringFind(n, "NONFARM") >= 0 || StringFind(n, "PAYROLL") >= 0 ||
      StringFind(n, "UNEMPLOY") >= 0 || StringFind(n, "JOBLESS") >= 0 ||
      StringFind(n, "EMPLOYMENT") >= 0 || StringFind(n, "CLAIMS") >= 0 ||
      StringFind(n, "AVERAGE HOURLY EARNINGS") >= 0)
      return "Tenaga kerja";
   if(StringFind(n, "GDP") >= 0 || StringFind(n, "GROSS DOMESTIC") >= 0)
      return "Pertumbuhan ekonomi";
   if(StringFind(n, "PMI") >= 0 || StringFind(n, "ISM") >= 0 ||
      StringFind(n, "INDUSTRIAL PRODUCTION") >= 0)
      return "Aktivitas bisnis";
   if(StringFind(n, "RETAIL SALES") >= 0 || StringFind(n, "CONSUMER") >= 0 ||
      StringFind(n, "PERSONAL SPENDING") >= 0)
      return "Konsumsi";
   if(StringFind(n, "TREASURY") >= 0 || StringFind(n, "BOND AUCTION") >= 0)
      return "Obligasi / likuiditas";
   return "Makroekonomi USD";
}

bool IsMajorUSDNewsEvent(const string eventName)
{
   string n = UpperCopy(eventName);
   bool isInflation = (StringFind(n, "CPI") >= 0 ||
                       StringFind(n, "CONSUMER PRICE") >= 0 ||
                       StringFind(n, "PCE") >= 0);
   bool isPayroll = (StringFind(n, "NONFARM") >= 0 ||
                     StringFind(n, "NON-FARM") >= 0 ||
                     StringFind(n, "PAYROLL") >= 0);
   bool isFomc = (StringFind(n, "FOMC") >= 0 ||
                  StringFind(n, "FEDERAL FUNDS") >= 0 ||
                  StringFind(n, "RATE DECISION") >= 0 ||
                  StringFind(n, "INTEREST RATE") >= 0);
   return (isInflation || isPayroll || isFomc);
}

bool IsSameServerDate(const datetime a, const datetime b)
{
   MqlDateTime da, db;
   if(!TimeToStruct(a, da) || !TimeToStruct(b, db)) return false;
   return (da.year == db.year && da.mon == db.mon && da.day == db.day);
}

void ApplyNewsCooldownTransition(const bool wasBlocked, const datetime serverNow)
{
   if(wasBlocked && !g_newsBlocked && InpNewsPostCooldownSec > 0)
   {
      g_newsCooldownUntil = serverNow + InpNewsPostCooldownSec;
      string msg = StringFormat("POST-NEWS COOLDOWN aktif %d menit setelah jeda kalender berakhir.",
                                (int)MathCeil((double)InpNewsPostCooldownSec / 60.0));
      Print(msg);
      if(InpNewsTelegram) Queue("⏳ <b>POST-NEWS COOLDOWN</b>\n" + HtmlSafe(msg));
   }
}

string NewsImpactText(const ENUM_CALENDAR_EVENT_IMPORTANCE importance)
{
   if(importance == CALENDAR_IMPORTANCE_HIGH) return "TINGGI";
   if(importance == CALENDAR_IMPORTANCE_MODERATE) return "SEDANG";
   if(importance == CALENDAR_IMPORTANCE_LOW) return "RENDAH";
   return "TIDAK DIKETAHUI";
}

string NewsActualForecastText(const MqlCalendarValue &value, const MqlCalendarEvent &event)
{
   string actualText = "N/A";
   string forecastText = "N/A";
   if(value.actual_value != LONG_MIN)
      actualText = DoubleToString((double)value.actual_value / 1000000.0, (int)event.digits);
   if(value.forecast_value != LONG_MIN)
      forecastText = DoubleToString((double)value.forecast_value / 1000000.0, (int)event.digits);
   return "Aktual " + actualText + " | Forecast " + forecastText;
}

string NewsTrendFromValue(const MqlCalendarValue &value, const MqlCalendarEvent &event)
{
   if(value.actual_value == LONG_MIN)
      return "Menunggu rilis; arah belum diketahui";
   if(value.forecast_value == LONG_MIN)
      return "Aktual tersedia, forecast tidak tersedia; bias tidak disimpulkan";

   string n = UpperCopy(event.name + " " + event.event_code);
   bool inverseMetric = (StringFind(n, "UNEMPLOY") >= 0 ||
                         StringFind(n, "JOBLESS CLAIM") >= 0 ||
                         StringFind(n, "INITIAL CLAIM") >= 0 ||
                         StringFind(n, "CONTINUING CLAIM") >= 0);
   bool recognized = (NewsTheme(event.name) != "Makroekonomi USD" ||
                      StringFind(n, "FEDERAL FUNDS") >= 0 ||
                      StringFind(n, "INTEREST RATE") >= 0 ||
                      StringFind(n, "RATE DECISION") >= 0);
   if(!recognized)
      return "Jenis indikator belum dikenali; bias tidak disimpulkan";

   double actual = (double)value.actual_value / 1000000.0;
   double forecast = (double)value.forecast_value / 1000000.0;
   double tolerance = MathMax(0.0000001, MathAbs(forecast) * 0.000001);
   if(MathAbs(actual - forecast) <= tolerance)
      return "USD: netral terhadap forecast (belum tentu netral untuk BTC)";

   bool actualAbove = (actual > forecast);
   bool usdPositive = inverseMetric ? !actualAbove : actualAbove;
   if(usdPositive)
      return "USD cenderung didukung (aktual vs forecast); bukan sinyal BUY/SELL BTC";
   return "USD cenderung tertekan (aktual vs forecast); bukan sinyal BUY/SELL BTC";
}

string NewsValueGlobalKey(const ulong valueId)
{
   return "SC5N_" + StringFormat("%I64d", (long)InpMagic) + "_" + StringFormat("%I64u", valueId);
}

void QueueUpcomingNews(const MqlCalendarValue &value,
                       const MqlCalendarEvent &event,
                       const string currency,
                       const int secondsToEvent)
{
   if(!InpNewsTelegram || !TgReady() || secondsToEvent <= 0 || InpNewsNotifyWithinHours <= 0) return;
   if(secondsToEvent > InpNewsNotifyWithinHours * 3600) return;

   string key = NewsValueGlobalKey(value.id);
   if(GlobalVariableCheck(key)) return;

   string msg = StringFormat(
      "📢 <b>AGENDA NEWS %s - %s</b>\n"
      "Mata uang: %s | Dampak: %s\n"
      "Tema: %s\n"
      "Waktu server: %s\n"
      "Waktu lokal WIB: %s\n"
      "Mulai dalam: %d menit\n"
      "Trend sebelum rilis: belum diketahui; tunggu data aktual.\n"
      "EA menahan entry %d menit sebelum, %d menit sesudah, lalu cooldown ekstra %d detik.",
      currency, HtmlSafe(event.name), currency, NewsImpactText(event.importance),
      HtmlSafe(NewsTheme(event.name)),
      TimeToString(value.time, TIME_DATE | TIME_MINUTES),
      TimeToString(ToLocal(value.time), TIME_DATE | TIME_MINUTES),
      (int)MathCeil((double)secondsToEvent / 60.0),
      InpNewsBeforeMin, InpNewsAfterMin, InpNewsPostCooldownSec);
   int oldCount = ArraySize(g_queue);
   Queue(msg);
   if(ArraySize(g_queue) > oldCount)
      GlobalVariableSet(key, (double)TimeCurrent());
}

void QueueReleasedNews(const MqlCalendarValue &value,
                       const MqlCalendarEvent &event,
                       const string currency,
                       const string trend)
{
   if(!InpNewsTelegram || !TgReady() || value.actual_value == LONG_MIN) return;
   string key = NewsValueGlobalKey(value.id) + "_R";
   if(GlobalVariableCheck(key)) return;

   string msg = StringFormat(
      "📰 <b>HASIL RILIS NEWS %s - %s</b>\n"
      "Dampak: %s | Tema: %s\n"
      "%s\n"
      "Bias indikatif: %s\n"
      "Waktu WIB: %s\n"
      "Catatan: perbandingan aktual/forecast bukan jaminan arah BTCUSDm.",
      currency, HtmlSafe(event.name), NewsImpactText(event.importance),
      HtmlSafe(NewsTheme(event.name)), NewsActualForecastText(value, event),
      HtmlSafe(trend), TimeToString(ToLocal(value.time), TIME_DATE | TIME_MINUTES));
   int oldCount = ArraySize(g_queue);
   Queue(msg);
   if(ArraySize(g_queue) > oldCount)
      GlobalVariableSet(key, (double)TimeCurrent());
}

void RefreshNews(const bool force=false)
{
   bool wasBlocked = g_newsBlocked;
   if(!InpNewsFilter)
   {
      g_newsAvailable = true;
      g_newsBlocked = false;
      g_newsCooldownUntil = 0;
      g_majorNewsDayBlocked = false;
      g_newsStatus = "Filter berita OFF";
      g_newsSummary = "Filter kalender ekonomi dinonaktifkan";
      g_newsTrend = "Tidak dianalisis";
      g_newsActiveEvents = "";
      g_newsNextEvent = "Tidak dipantau";
      return;
   }
   if(MQLInfoInteger(MQL_TESTER))
   {
      g_newsAvailable = false;
      g_newsBlocked = false;
      g_newsStatus = "Kalender ekonomi MT5 tidak tersedia di Strategy Tester";
      g_newsSummary = "News filter tidak dapat diverifikasi di Strategy Tester";
      g_newsTrend = "Gunakan forward-test/demo untuk kalender live";
      g_newsActiveEvents = "";
      g_newsNextEvent = "N/A di Strategy Tester";
      return;
   }

   datetime serverNow = TimeTradeServer();
   if(serverNow <= 0) serverNow = TimeCurrent();
   if(!force && g_newsLastRefresh > 0 && serverNow - g_newsLastRefresh < 25)
      return;
   g_newsLastRefresh = serverNow;

   string currency = UpperCopy(InpNewsCurrency);
   StringTrimLeft(currency);
   StringTrimRight(currency);
   if(currency == "") currency = "USD";

   int lookAhead = MathMax(1, MathMin(168, InpNewsLookAheadHours));
   datetime fromTime = serverNow - (datetime)(MathMax(120, InpNewsAfterMin * 60) + 6 * 3600);
   datetime toTime = serverNow + (datetime)(lookAhead * 3600);
   MqlCalendarValue values[];
   ResetLastError();
   int copied = CalendarValueHistory(values, fromTime, toTime, NULL, currency);
   int calendarError = GetLastError();

   if(copied < 0 || calendarError != 0)
   {
      g_newsAvailable = false;
      g_newsBlocked = false;
      g_newsStatus = StringFormat("Feed kalender gagal (err %d)", calendarError);
      g_newsSummary = "Tidak dapat membaca agenda ekonomi MT5";
      g_newsTrend = "Bias berita tidak tersedia";
      g_newsActiveEvents = "";
      g_newsNextEvent = "Tidak tersedia - periksa koneksi/server kalender";
      return;
   }

   // CalendarValueHistory dapat berhasil dengan hasil kosong. Tangani kondisi itu
   // sebelum mengakses values[0], agar tidak ada akses array di luar batas.
   if(copied == 0)
   {
      g_newsAvailable = true;
      g_newsBlocked = false;
      g_newsStatus = StringFormat("Kalender aktif | %s | 0 event diperiksa", currency);
      g_newsSummary = "Tidak ada data agenda pada jendela kalender yang diminta";
      g_newsTrend = "Belum ada rilis aktual untuk dianalisis";
      g_newsActiveEvents = "";
      g_newsNextEvent = "Tidak ada agenda berdampak tinggi dalam " + IntegerToString(lookAhead) + " jam";
      g_newsNextEventTime = 0;
      g_newsNextValueId = 0;
      ApplyNewsCooldownTransition(wasBlocked, serverNow);
      return;
   }

   g_newsAvailable = true;
   g_newsBlocked = false;
   g_majorNewsDayBlocked = false;
   g_newsStatus = StringFormat("Kalender aktif | %s | %d event diperiksa", currency, copied);
   g_newsActiveEvents = "";
   g_newsNextEvent = "Tidak ada agenda berdampak tinggi dalam " + IntegerToString(lookAhead) + " jam";
   g_newsNextEventTime = 0;
   g_newsNextValueId = 0;
   int activeCount = 0;
   datetime latestRelease = 0;
   string latestTrend = "Belum ada data aktual untuk membaca bias berita";
   string latestReleaseName = "";
   string latestBiasOnly = "";
   MqlCalendarValue latestReleaseValue;
   // copied > 0 dijamin oleh guard di atas. Salin nilai kalender valid sebagai
   // inisialisasi eksplisit agar MetaEditor tidak memberi warning uninitialized.
   latestReleaseValue = values[0];
   MqlCalendarEvent latestReleaseEvent;
   ZeroMemory(latestReleaseEvent);
   bool hasLatestRelease = false;
   int upcomingCount = 0;

   for(int i = 0; i < copied; i++)
   {
      MqlCalendarEvent event;
      if(!CalendarEventById(values[i].event_id, event)) continue;
      if(event.importance != CALENDAR_IMPORTANCE_HIGH) continue;

      if(IsMajorUSDNewsEvent(event.name) && IsSameServerDate(values[i].time, serverNow))
         g_majorNewsDayBlocked = true;

      int secondsToEvent = (int)(values[i].time - serverNow);
      bool inBlockWindow = (secondsToEvent <= InpNewsBeforeMin * 60 &&
                            secondsToEvent >= -InpNewsAfterMin * 60);
      if(inBlockWindow)
      {
         g_newsBlocked = true;
         activeCount++;
         if(activeCount <= 3)
         {
            if(g_newsActiveEvents != "") g_newsActiveEvents += " | ";
            g_newsActiveEvents += event.name + " (" +
               IntegerToString((int)MathAbs(secondsToEvent) / 60) + "m)";
         }
      }

      if(secondsToEvent > 0 && secondsToEvent <= lookAhead * 3600)
      {
         upcomingCount++;
         if(g_newsNextEventTime == 0 || values[i].time < g_newsNextEventTime)
         {
            g_newsNextEventTime = values[i].time;
            g_newsNextValueId = values[i].id;
            g_newsNextEvent = StringFormat("%s | %s | %s WIB | %d menit lagi",
               event.name, NewsTheme(event.name),
               TimeToString(ToLocal(values[i].time), TIME_DATE | TIME_MINUTES),
               (int)MathCeil((double)secondsToEvent / 60.0));
         }
         QueueUpcomingNews(values[i], event, currency, secondsToEvent);
      }

      if(secondsToEvent <= 0 && values[i].actual_value != LONG_MIN &&
         (latestRelease == 0 || values[i].time > latestRelease))
      {
         latestRelease = values[i].time;
         latestReleaseName = event.name;
         latestBiasOnly = NewsTrendFromValue(values[i], event);
         latestTrend = latestBiasOnly + " | " + NewsActualForecastText(values[i], event);
         latestReleaseValue = values[i];
         latestReleaseEvent = event;
         hasLatestRelease = true;
      }
   }

   if(InpBlockMajorUSDNewsDay && g_majorNewsDayBlocked)
   {
      g_newsBlocked = true;
      if(g_newsActiveEvents != "") g_newsActiveEvents += " | ";
      g_newsActiveEvents += "Major USD macro day (CPI/PCE/NFP/FOMC)";
   }

   ApplyNewsCooldownTransition(wasBlocked, serverNow);

   if(g_newsBlocked)
   {
      g_newsSummary = "ENTRY DIBLOKIR: " + g_newsActiveEvents;
   }
   else
   {
      g_newsSummary = (upcomingCount > 0)
         ? StringFormat("%d agenda high-impact berikutnya: %s", upcomingCount, g_newsNextEvent)
         : "Tidak ada agenda high-impact pada jendela yang dipantau";
   }
   if(latestRelease > 0 && hasLatestRelease)
   {
      g_newsTrend = latestReleaseName + " | " + latestTrend;
      QueueReleasedNews(latestReleaseValue, latestReleaseEvent, currency, latestBiasOnly);
   }
   else
      g_newsTrend = "Belum ada rilis high-impact terbaru dengan data aktual/forecast";
}

bool NewsBlocked()
{
   RefreshNews(false);
   return g_newsBlocked;
}

void StoreTick(const MqlTick &t)
{
   int n = ArraySize(g_tms);
   ArrayResize(g_tms, n + 1, 2000);
   ArrayResize(g_tpx, n + 1, 2000);
   g_tms[n] = t.time_msc;
   g_tpx[n] = t.bid;
   int old = 0;
   while(old < n && g_tms[old] < t.time_msc - 60000) old++;
   if(old > 0)
   {
      ArrayRemove(g_tms, 0, old);
      ArrayRemove(g_tpx, 0, old);
   }
}

double PriceAgo(long nowMs, int sec)
{
   if(sec <= 0 || nowMs <= 0) return 0.0;
   long target = nowMs - (long)sec * 1000;
   for(int i = ArraySize(g_tms) - 1; i >= 0; i--)
   {
      if(g_tms[i] > target) continue;
      // Hindari memakai sampel yang terlalu lama saat feed sedang macet/tidak aktif.
      if(nowMs - g_tms[i] > (long)(sec + 2) * 1000) return 0.0;
      return g_tpx[i];
   }
   return 0.0;
}

//==================== DYNAMIC SPREAD MODEL =========================
bool IsWeekendServerTime()
{
   datetime now = TimeTradeServer();
   if(now <= 0) now = TimeCurrent();
   MqlDateTime dt;
   TimeToStruct(now, dt);
   return (dt.day_of_week == 0 || dt.day_of_week == 6);
}

void UpdateSpreadModel(const MqlTick &tick)
{
   if(tick.ask <= tick.bid || tick.bid <= 0.0) return;
   datetime now = (datetime)tick.time;
   if(now <= 0) now = TimeTradeServer();
   if(now <= 0) now = TimeCurrent();
   g_currentSpread = tick.ask - tick.bid;
   g_weekendMode = IsWeekendServerTime(); // informational label only; never gates trading or risk

   int sampleSec = MathMax(1, InpSpreadSampleSec);
   if(g_lastSpreadSample == 0 || now - g_lastSpreadSample >= sampleSec)
   {
      g_spreadSamples[g_spreadSampleNext] = g_currentSpread;
      g_spreadSampleTimes[g_spreadSampleNext] = now;
      g_spreadSampleNext = (g_spreadSampleNext + 1) % 720;
      if(g_spreadSampleCount < 720) g_spreadSampleCount++;
      g_lastSpreadSample = now;
   }

   double recent[];
   ArrayResize(recent, 0);
   int lookbackSec = MathMax(1, InpSpreadLookbackMin) * 60;
   for(int i = 0; i < g_spreadSampleCount; i++)
   {
      datetime ts = g_spreadSampleTimes[i];
      if(ts <= 0 || now < ts || now - ts > lookbackSec) continue;
      int n = ArraySize(recent);
      ArrayResize(recent, n + 1);
      recent[n] = g_spreadSamples[i];
   }
   int nRecent = ArraySize(recent);
   g_spreadRecentSampleCount = nRecent;
   if(nRecent > 0)
   {
      ArraySort(recent);
      if((nRecent % 2) == 1) g_spreadMedian = recent[nRecent / 2];
      else g_spreadMedian = 0.5 * (recent[nRecent / 2 - 1] + recent[nRecent / 2]);
   }
   else g_spreadMedian = 0.0;

   g_dynamicSpreadLimit = InpMaxSpread;
   if(InpDynamicSpreadEnable && nRecent >= InpSpreadWarmupSamples && g_spreadMedian > 0.0)
   {
      // Satu model spread 24/7. Tidak ada ambang khusus Sabtu/Minggu;
      // distribusi spread aktual menentukan batas dinamis.
      g_dynamicSpreadLimit = MathMin(InpMaxSpread, g_spreadMedian * InpMaxSpreadVsMedian);
   }
}

double WeekendRiskMultiplier()
{
   // v5.56: tidak ada pengurangan risiko berdasarkan hari kalender.
   // Spread/liquidity dinilai dari sampel pasar aktual, bukan label weekend.
   return 1.0;
}

string SpreadModeDescription()
{
   if(!InpDynamicSpreadEnable)
      return StringFormat("24/7 | dynamic spread OFF | now %.2f", g_currentSpread);
   if(g_spreadMedian <= 0.0 || g_spreadRecentSampleCount < InpSpreadWarmupSamples)
      return StringFormat("24/7 | baseline warming up %d/%d | now %.2f",
                          g_spreadRecentSampleCount, InpSpreadWarmupSamples, g_currentSpread);
   return StringFormat("24/7 | now %.2f | median %.2f | limit %.2f | samples %d",
                       g_currentSpread, g_spreadMedian, g_dynamicSpreadLimit,
                       g_spreadRecentSampleCount);
}

//+------------------------------------------------------------------+
//| EVALUASI DARI RIWAYAT AKUN                                       |
//+------------------------------------------------------------------+
int CollectTrades(TradeRec &t[])
{
   ArrayResize(t, 0);
   if(!HistorySelect(TimeCurrent() - InpEvalDays * 86400, TimeCurrent() + 60)) return 0;
   for(int i = 0; i < HistoryDealsTotal(); i++)
   {
      ulong d = HistoryDealGetTicket(i);
      if(d == 0 || HistoryDealGetString(d, DEAL_SYMBOL) != sym) continue;
      ulong pid = (ulong)HistoryDealGetInteger(d, DEAL_POSITION_ID);
      long entry = HistoryDealGetInteger(d, DEAL_ENTRY);
      int k = -1;
      for(int j = ArraySize(t) - 1; j >= 0; j--)
         if(t[j].pid == pid) { k = j; break; }
      if(k < 0)
      {
         if(entry != DEAL_ENTRY_IN || HistoryDealGetInteger(d, DEAL_MAGIC) != InpMagic) continue;
         k = ArraySize(t);
         ArrayResize(t, k + 1, 100);
         t[k].pid = pid;
         t[k].setup = HistoryDealGetString(d, DEAL_COMMENT);
         StringReplace(t[k].setup, "SC556 ", "");
         StringReplace(t[k].setup, "SC551 ", ""); // compatibility with v5.51 deals
         StringReplace(t[k].setup, "SC5 ", ""); // compatibility with legacy v5.5x deals
         t[k].opened = (datetime)HistoryDealGetInteger(d, DEAL_TIME);
         t[k].closed = 0;
         t[k].net = 0.0;
         t[k].reason = -1;
      }
      t[k].net += HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_SWAP) +
                  HistoryDealGetDouble(d, DEAL_COMMISSION) + HistoryDealGetDouble(d, DEAL_FEE);
      if(entry != DEAL_ENTRY_IN)
      {
         t[k].closed = (datetime)HistoryDealGetInteger(d, DEAL_TIME);
         t[k].reason = HistoryDealGetInteger(d, DEAL_REASON);
      }
   }
   for(int i = 0; i < ArraySize(t); i++) t[i].net /= g_cur;
   return ArraySize(t);
}

bool SetupDisabled(const string setup)
{
   if(!InpAutoDisable) return false;
   TradeRec t[];
   int total = CollectTrades(t), n = 0;
   double net = 0.0;
   for(int i = 0; i < total; i++)
      if(t[i].closed > 0 && t[i].setup == setup) { n++; net += t[i].net; }
   return n >= 20 && net < 0.0;
}

string BuildEval()
{
   TradeRec t[];
   int total = CollectTrades(t);
   string names[11] = {"PULLBACK EMA", "BREAKOUT", "BREAKOUT CONTINUATION", "SWEEP REVERSAL",
                       "SWEEP EARLY", "MOMENTUM CONTINUATION", "SPIKE PULLBACK",
                       "M1 PULLBACK", "M1 BREAKOUT", "M1 SWEEP", "M1 MOMENTUM"};
   int sn[11], sw[11], hn[24];
   double snet[11], hnet[24];
   ArrayInitialize(sn, 0); ArrayInitialize(sw, 0); ArrayInitialize(hn, 0);
   ArrayInitialize(snet, 0.0); ArrayInitialize(hnet, 0.0);
   int n = 0, w = 0, tpN = 0, slN = 0;
   double gw = 0.0, gl = 0.0, hold = 0.0;
   for(int i = 0; i < total; i++)
   {
      if(t[i].closed == 0) continue;
      n++;
      if(t[i].net > 0.0) { w++; gw += t[i].net; } else gl -= t[i].net;
      if(t[i].reason == DEAL_REASON_TP) tpN++;
      if(t[i].reason == DEAL_REASON_SL) slN++;
      hold += (double)(t[i].closed - t[i].opened);
      for(int k = 0; k < 11; k++)
         if(t[i].setup == names[k]) { sn[k]++; snet[k] += t[i].net; if(t[i].net > 0.0) sw[k]++; }
      int h = LocalHour(t[i].opened);
      hn[h]++;
      hnet[h] += t[i].net;
   }
   string s = StringFormat("📋 <b>EVALUASI %d HARI</b>\n━━━━━━━━━━━━━━\n", InpEvalDays);
   if(n == 0) return s + "Belum ada trade yang selesai.";
   double aw = (w > 0) ? gw / w : 0.0;
   double al = (n > w) ? gl / (n - w) : 0.0;
   double wr = 100.0 * w / n;
   double need = (aw + al > 0.0) ? 100.0 * al / (aw + al) : 0.0;
   s += StringFormat("<pre>Trade     : %d\nWin rate  : %.0f%%\nImpas di  : %.0f%%\nNet       : %.2f %s\n"
                     "PF        : %s\nRata menang: %.2f %s\nRata kalah : %.2f %s\n"
                     "TP/SL/lain: %d/%d/%d\nDurasi    : %.1f mnt</pre>\n",
                     n, wr, need, MoneyDisplay(gw - gl), MoneyUnit(), gl > 0.0 ? DoubleToString(gw / gl, 2) : "-",
                     MoneyDisplay(aw), MoneyUnit(), MoneyDisplay(al), MoneyUnit(),
                     tpN, slN, n - tpN - slN, hold / n / 60.0);
   s += "<b>Per setup</b>\n<pre>";
   for(int k = 0; k < 11; k++)
      if(sn[k] > 0)
         s += StringFormat("%-14s %3d  %3.0f%%  %8.2f %s\n", names[k], sn[k], 100.0 * sw[k] / sn[k], MoneyDisplay(snet[k]), MoneyUnit());
   s += "</pre>";

   int best = -1, worst = -1;
   for(int h = 0; h < 24; h++)
   {
      if(hn[h] == 0) continue;
      if(best < 0 || hnet[h] > hnet[best]) best = h;
      if(worst < 0 || hnet[h] < hnet[worst]) worst = h;
   }
   if(best >= 0)
      s += StringFormat("Jam terbaik %02d:00 (%.2f %s) | terburuk %02d:00 (%.2f %s)\n",
                        best, MoneyDisplay(hnet[best]), MoneyUnit(), worst, MoneyDisplay(hnet[worst]), MoneyUnit());

   s += "\n<b>Catatan perbaikan</b>\n";
   if(n < 30) s += "• Data masih sedikit, jangan ubah setting dulu.\n";
   else
   {
      if(wr < need) s += "• Win rate di bawah titik impas: strategi sedang rugi.\n";
      else s += "• Win rate di atas titik impas pada periode ini.\n";
      for(int k = 0; k < 11; k++)
         if(sn[k] >= 20 && snet[k] < 0.0) s += "• Pertimbangkan tinjau " + names[k] + ".\n";
      if(worst >= 0 && hn[worst] >= 8 && hnet[worst] < 0.0)
         s += StringFormat("• Pertimbangkan blokir jam %d.\n", worst);
      if(n - tpN - slN > n * 0.3) s += "• Banyak keluar bukan lewat TP/SL: cek batas waktu tahan.\n";
   }
   return s;
}

// Relative tick-volume for a CLOSED M5 signal candle.
// Baseline uses the 20 completed M5 candles immediately before the signal candle.
// This is broker-feed activity, not exchange-traded BTC volume.
bool GetRelativeTickVolumeM5(const MqlRates &signalBar, double &ratio)
{
   ratio = 0.0;
   if(!InpRelativeVolumeFilter)
   {
      ratio = 1.0;
      return true;
   }

   int count = (int)MathMax(5, MathMin(100, InpVolumeAverageBars));
   MqlRates history[];
   ArraySetAsSeries(history, true);
   int copied = CopyRates(sym, PERIOD_M5, 2, count, history);
   if(copied != count || signalBar.tick_volume <= 0)
      return false;

   double sum = 0.0;
   int valid = 0;
   for(int i = 0; i < copied; ++i)
   {
      if(history[i].tick_volume <= 0) continue;
      sum += (double)history[i].tick_volume;
      valid++;
   }
   if(valid < MathMax(5, count / 2)) return false;

   double average = sum / valid;
   if(average <= 0.0) return false;
   ratio = (double)signalBar.tick_volume / average;
   return MathIsValidNumber(ratio) && ratio > 0.0;
}

// Median regime factor of recent completed M5 relative tick-volume ratios.
// The factor can move thresholds only within configured bounds; it never
// disables volume confirmation or uses the still-forming candle.
bool GetRelativeVolumeRegimeFactor(double &factor)
{
   factor = 1.0;
   int avgBars = (int)MathMax(5, MathMin(100, InpVolumeAverageBars));
   int sampleBars = (int)MathMax(20, MathMin(50, InpRelativeVolumeRegimeBars));
   MqlRates history[];
   ArraySetAsSeries(history, true);
   int required = sampleBars + avgBars;
   int copied = CopyRates(sym, PERIOD_M5, 2, required, history);
   if(copied != required) return false;

   double ratios[];
   ArrayResize(ratios, sampleBars);
   int valid = 0;
   for(int i = 0; i < sampleBars; ++i)
   {
      long currentVolume = history[i].tick_volume;
      if(currentVolume <= 0) continue;
      double sum = 0.0;
      int n = 0;
      for(int j = 1; j <= avgBars; ++j)
      {
         long v = history[i + j].tick_volume;
         if(v <= 0) continue;
         sum += (double)v;
         n++;
      }
      if(n < MathMax(5, avgBars / 2)) continue;
      double avg = sum / n;
      if(avg <= 0.0) continue;
      ratios[valid++] = (double)currentVolume / avg;
   }
   if(valid < MathMax(10, sampleBars / 2)) return false;
   ArrayResize(ratios, valid);
   if(!ArraySort(ratios)) return false;
   double median = (valid % 2 == 1) ? ratios[valid / 2] :
                   0.5 * (ratios[valid / 2 - 1] + ratios[valid / 2]);
   double lo = MathMax(0.50, MathMin(1.00, InpRelativeVolumeMinRegimeFactor));
   double hi = MathMax(lo, MathMin(1.50, InpRelativeVolumeMaxRegimeFactor));
   factor = Limit(median, lo, hi);
   return MathIsValidNumber(factor) && factor > 0.0;
}

// M1 broker tick-volume ratio for the M1 momentum engine. The signal bar is
// closed; its baseline is formed only from earlier completed M1 bars.
bool GetRelativeTickVolumeM1(const MqlRates &signalBar, double &ratio)
{
   ratio = 0.0;
   if(signalBar.tick_volume <= 0) return false;
   int count = (int)MathMax(8, MathMin(60, InpVolumeAverageBars));
   MqlRates history[];
   ArraySetAsSeries(history, true);
   int copied = CopyRates(sym, PERIOD_M1, 2, count, history);
   if(copied != count) return false;
   double sum = 0.0;
   int valid = 0;
   for(int i = 0; i < copied; ++i)
   {
      if(history[i].tick_volume <= 0) continue;
      sum += (double)history[i].tick_volume;
      valid++;
   }
   if(valid < MathMax(5, count / 2)) return false;
   double average = sum / valid;
   if(average <= 0.0) return false;
   ratio = (double)signalBar.tick_volume / average;
   return MathIsValidNumber(ratio) && ratio > 0.0;
}

// Engine B: a closed M1 impulse must show a directional body, strong close,
// acceptable EMA distance, local structure progression and relative activity.
bool FindM1MomentumSetup(const int dir, const MqlRates &r[], string &name,
                         double &relativeVolume)
{
   name = "";
   relativeVolume = 0.0;
   if(!InpEnableM1MomentumEngine || dir == 0 || !g_tf[0].valid || g_tf[0].atr <= 0.0)
      return false;
   double atr = g_tf[0].atr;
   double range = r[0].high - r[0].low;
   double body = MathAbs(r[0].close - r[0].open);
   if(range <= 0.0 || body < InpM1MomentumMinBodyATR * atr ||
      body > InpM1MomentumMaxBodyATR * atr || body < InpM1MomentumMinBodyRange * range)
      return false;
   if(dir * (r[0].close - r[0].open) <= 0.0) return false;
   double closeLocation = (dir > 0) ? (r[0].close - r[0].low) / range
                                   : (r[0].high - r[0].close) / range;
   if(closeLocation < InpM1MomentumCloseExtremePct) return false;
   if(dir * (r[0].close - g_tf[0].emaF) <= 0.0) return false;
   if(MathAbs(r[0].close - g_tf[0].emaS) > InpM1MomentumMaxEMADistATR * atr) return false;
   bool localProgress = (dir > 0)
      ? (r[0].close > r[1].high || (r[0].close > r[1].close && body >= InpM1MomentumStrongBodyATR * atr))
      : (r[0].close < r[1].low  || (r[0].close < r[1].close && body >= InpM1MomentumStrongBodyATR * atr));
   if(!localProgress) return false;
   if(InpRelativeVolumeFilter)
   {
      if(!GetRelativeTickVolumeM1(r[0], relativeVolume) ||
         relativeVolume < InpM1MomentumMinRelativeVolume)
         return false;
   }
   else relativeVolume = 1.0;
   name = "M1 MOMENTUM";
   return true;
}

// M1 is the primary execution timeframe. This finder recognizes four
// practical entry structures using completed candles only. It scores body,
// close location, local progress and relative activity; no single soft metric
// is allowed to veto an otherwise well-formed signal on its own.
bool FindM1PrimarySetup(const int dir, const MqlRates &r[], string &name,
                        double &relativeVolume, bool &volumeAvailable)
{
   name = "";
   relativeVolume = 1.0;
   volumeAvailable = false;
   int bars = ArraySize(r);
   if(!InpM1PrimaryEngineEnable || dir == 0 || bars < 5 ||
      !g_tf[0].valid || g_tf[0].atr <= 0.0)
      return false;

   double atr = g_tf[0].atr;
   double range = r[0].high - r[0].low;
   double body = MathAbs(r[0].close - r[0].open);
   if(range <= 0.0 || body <= 0.0) return false;
   bool directionalClose = (dir * (r[0].close - r[0].open) > 0.0);
   if(!directionalClose) return false;

   double closeLocation = (dir > 0)
      ? (r[0].close - r[0].low) / range
      : (r[0].high - r[0].close) / range;
   bool bodyQuality = (body >= InpM1PrimaryMinBodyATR * atr &&
                       body >= InpM1MomentumMinBodyRange * range);
   bool closeQuality = (closeLocation >= InpM1PrimaryMinCloseLocation);
   bool localProgress = (dir > 0)
      ? (r[0].close > r[1].close || r[0].close > r[1].high)
      : (r[0].close < r[1].close || r[0].close < r[1].low);

   volumeAvailable = GetRelativeTickVolumeM1(r[0], relativeVolume);
   if(!volumeAvailable)
   {
      if(!InpM1VolumeFallbackWhenUnavailable) return false;
      relativeVolume = 1.0; // neutral placeholder; availability is recorded separately
   }
   bool volumeQuality = (!InpRelativeVolumeFilter || !volumeAvailable ||
                         relativeVolume >= InpM1PrimaryMinRelativeVolume);
   int qualityScore = (bodyQuality ? 1 : 0) + (closeQuality ? 1 : 0) +
                      (localProgress ? 1 : 0) + (volumeQuality ? 1 : 0);
   if(qualityScore < 2) return false;

   // Anti-chase is measured against M1 ATR and the M1 slow EMA.
   if(MathAbs(r[0].close - g_tf[0].emaS) > InpM1MomentumMaxEMADistATR * atr)
      return false;
   if(r[0].high - r[0].low > InpSpikeATR * atr) return false;

   int lookback = (int)MathMax(2, MathMin(5, InpM1PrimaryStructureBars));
   double priorHigh = r[1].high;
   double priorLow = r[1].low;
   for(int i = 2; i <= lookback && i < bars; ++i)
   {
      priorHigh = MathMax(priorHigh, r[i].high);
      priorLow = MathMin(priorLow, r[i].low);
   }

   double wick = (dir > 0)
      ? MathMin(r[0].open, r[0].close) - r[0].low
      : r[0].high - MathMax(r[0].open, r[0].close);
   bool sweptAndReclaimed = (dir > 0)
      ? (r[0].low < priorLow && r[0].close > priorLow && wick >= InpM1PrimarySweepWickPct * range)
      : (r[0].high > priorHigh && r[0].close < priorHigh && wick >= InpM1PrimarySweepWickPct * range);
   if(InpUseSweep && sweptAndReclaimed)
   {
      name = "M1 SWEEP";
      return true;
   }

   bool touchedFastEMA = (dir > 0)
      ? (MathMin(r[0].low, r[1].low) <= g_tf[0].emaF + InpM1PrimaryPullbackATR * atr &&
         r[0].close >= g_tf[0].emaF - 0.05 * atr)
      : (MathMax(r[0].high, r[1].high) >= g_tf[0].emaF - InpM1PrimaryPullbackATR * atr &&
         r[0].close <= g_tf[0].emaF + 0.05 * atr);
   if(InpUsePullback && touchedFastEMA && directionalClose)
   {
      name = "M1 PULLBACK";
      return true;
   }

   bool microBreak = (dir > 0) ? (r[0].close > priorHigh) : (r[0].close < priorLow);
   if(InpUseBreakout && microBreak && body >= 0.14 * atr &&
      closeLocation >= InpM1PrimaryMinCloseLocation)
   {
      name = "M1 BREAKOUT";
      return true;
   }

   if(InpUseMomentum && localProgress && bodyQuality)
   {
      name = "M1 MOMENTUM";
      return true;
   }
   return false;
}

// A counter-M5 M1 signal is accepted only as a confirmed higher-timeframe
// continuation: M15/H1 must align, ADX/volume/body must be strong, and the
// closed M1 candle must break the prior three-bar micro swing. This is stricter
// than a single opposite-color impulse because the supplied shadow sample
// included an M1 reversal that later reached its virtual stop.
bool M1TransitionContextAllowed(const int dir, const MqlRates &r[],
                                const double relativeVolume, string &reason)
{
   reason = "";
   if(!InpM1TransitionEnable || dir == 0 || ArraySize(r) < 3 ||
      !g_tf[0].valid || !g_tf[1].valid || !g_tf[2].valid || !g_tf[3].valid)
   {
      reason = "M1 transition disabled or history incomplete";
      return false;
   }

   double alignedM5 = dir * g_tf[1].score;
   double alignedM15 = dir * g_tf[2].score;
   double alignedH1 = dir * g_tf[3].score;
   if(alignedM5 >= InpM1MinM5ContextScore)
   {
      reason = "M5 context masih dalam toleransi normal";
      return false;
   }
   if(alignedM5 < -MathAbs(InpM1TransitionMaxM5CounterScore))
   {
      reason = StringFormat("M5 conflict %.2f melewati batas keras -%.2f",
                            alignedM5, InpM1TransitionMaxM5CounterScore);
      return false;
   }
   if(alignedM15 < InpM1TransitionMinM15AlignedScore ||
      alignedH1 < InpM1TransitionMinH1AlignedScore)
   {
      reason = StringFormat("Konteks tinggi belum cukup: M15 %.2f (min %.2f), H1 %.2f (min %.2f)",
                            alignedM15, InpM1TransitionMinM15AlignedScore,
                            alignedH1, InpM1TransitionMinH1AlignedScore);
      return false;
   }
   // At least one higher timeframe must support the transition. The other may
   // be neutral or mildly opposed, but both cannot point against the M1 signal.
   if(alignedM15 < 0.0 && alignedH1 < 0.0)
   {
      reason = "M15 dan H1 sama-sama berlawanan; transisi tidak dikonfirmasi";
      return false;
   }
   if(g_adx < InpM1TransitionMinADX || g_adx < InpHardMinADX)
   {
      reason = StringFormat("ADX M5 %.1f di bawah batas transisi/hard %.1f", g_adx,
                            MathMax(InpM1TransitionMinADX, InpHardMinADX));
      return false;
   }

   double body = MathAbs(r[0].close - r[0].open);
   if(g_tf[0].atr <= 0.0 || body < InpM1TransitionMinBodyATR * g_tf[0].atr)
   {
      reason = "Body M1 belum cukup untuk memulihkan konflik M5";
      return false;
   }
   if(InpRelativeVolumeFilter && relativeVolume < InpM1TransitionMinRelativeVolume)
   {
      reason = StringFormat("Aktivitas M1 %.2fx di bawah batas transisi %.2fx",
                            relativeVolume, InpM1TransitionMinRelativeVolume);
      return false;
   }
   bool progression = (dir > 0)
      ? (r[0].close > r[1].close || r[0].close > r[1].high)
      : (r[0].close < r[1].close || r[0].close < r[1].low);
   if(!progression)
   {
      reason = "M1 belum menunjukkan kelanjutan harga dari candle sebelumnya";
      return false;
   }

   reason = StringFormat("M1 TRANSITION ACCEPTED | M5 %.2f | M15 %.2f | H1 %.2f | ADX %.1f | RV %.2fx | risk x%.2f",
                         alignedM5, alignedM15, alignedH1, g_adx,
                         relativeVolume, InpM1TransitionRiskFactor);
   return true;
}

// Setup-specific requirements: pullbacks can occur on quieter participation,
// while displacement breakouts and momentum continuation still need stronger activity.
double RequiredRelativeVolumeForSetup(const string setup, const bool breakoutImpulse=false)
{
   double base = InpMinRelativeTickVolume;
   double absoluteFloor = 0.85;
   if(breakoutImpulse)
   {
      base = InpBreakoutRelativeTickVolume;
      absoluteFloor = 1.20;
   }
   else if(StringFind(setup, "BREAKOUT CONTINUATION") >= 0)
   {
      base = InpBreakoutContinuationMinRelativeVolume;
      absoluteFloor = 0.85;
   }
   else if(StringFind(setup, "BREAKOUT") >= 0)
   {
      base = InpRetestMinRelativeTickVolume;
      absoluteFloor = 0.70;
   }
   else if(StringFind(setup, "SWEEP") >= 0)
   {
      base = InpSweepMinRelativeTickVolume;
      absoluteFloor = 0.90;
   }
   else if(StringFind(setup, "MOMENTUM") >= 0)
   {
      base = InpMomentumMinRelativeTickVolume;
      absoluteFloor = 1.00;
   }
   double factor = 1.0;
   GetRelativeVolumeRegimeFactor(factor); // fallback remains neutral if history is not yet sufficient
   return MathMax(absoluteFloor, base * factor);
}

// Avoid opening into the nearest recent M15 swing obstacle.
bool IsInsideM15OpposingZone(const int dir, const double entry, string &reason)
{
   reason = "";
   if(InpM15NoTradeZoneATR <= 0.0 || !g_tf[2].valid || g_tf[2].atr <= 0.0)
      return false;

   double room = (dir > 0) ? (g_tf[2].swingHi - entry) : (entry - g_tf[2].swingLo);
   if(room > 0.0 && room <= g_tf[2].atr * InpM15NoTradeZoneATR)
   {
      reason = StringFormat("Zona terlarang M15: swing lawan berjarak %.2f (<= %.2f ATR M15)",
                            room, g_tf[2].atr * InpM15NoTradeZoneATR);
      return true;
   }
   return false;
}

//+------------------------------------------------------------------+
//| SETUP ENTRY (candle M5 tertutup, r[0] = candle M5 terakhir)      |
//+------------------------------------------------------------------+
bool FindSetup(int dir, const MqlRates &r[], string &name)
{
   double atr = g_tf[1].atr, emaF = g_tf[1].emaF, emaS = g_tf[1].emaS;
   double c = r[0].close;
   double range = r[0].high - r[0].low;
   double body = MathAbs(c - r[0].open);
   if(range <= 0.0 || atr <= 0.0) return false;

   bool directionalClose = (dir * (c - r[0].open) > 0.0);

   // 1) Pullback EMA: candle konfirmasi tetap harus ditutup searah bias.
   bool touched = (dir > 0) ? (MathMin(r[0].low, r[1].low) <= emaF + 0.20 * atr)
                            : (MathMax(r[0].high, r[1].high) >= emaF - 0.20 * atr);
   if(InpUsePullback && directionalClose && dir * (emaF - emaS) > 0.0 &&
      touched && dir * (c - emaF) > 0.0)
   { name = "PULLBACK EMA"; return true; }

   // 2) Sweep berurutan: r[1] = candle sweep/reclaim, r[0] = candle MSS/displacement.
   // Candle konfirmasi harus menembus ekstrem candle sweep dan tidak membuat ekstrem baru.
   double priorLevel = (dir > 0) ? r[2].low : r[2].high;
   for(int i = 3; i <= 6; i++)
      priorLevel = (dir > 0) ? MathMin(priorLevel, r[i].low) : MathMax(priorLevel, r[i].high);

   double sweepRange = r[1].high - r[1].low;
   double sweepWick = (dir > 0)
                      ? (MathMin(r[1].open, r[1].close) - r[1].low)
                      : (r[1].high - MathMax(r[1].open, r[1].close));
   bool sweptAndReclaimed = false;
   if(sweepRange > 0.0)
   {
      sweptAndReclaimed = (dir > 0)
         ? (r[1].low < priorLevel && r[1].close > priorLevel && sweepWick >= 0.40 * sweepRange)
         : (r[1].high > priorLevel && r[1].close < priorLevel && sweepWick >= 0.40 * sweepRange);
   }

   bool displacement = (body >= InpSweepDisplacementATR * atr &&
                        body >= 0.45 * range && directionalClose);
   bool noNewExtreme = (dir > 0) ? (r[0].low > r[1].low) : (r[0].high < r[1].high);
   bool structureShift = (dir > 0) ? (r[0].close > r[1].high) : (r[0].close < r[1].low);
   if(InpUseSweep && sweptAndReclaimed && displacement && noNewExtreme && structureShift)
   { name = "SWEEP REVERSAL"; return true; }

   // Early sweep: reclaim sudah terjadi pada candle sweep, lalu M5 berikutnya
   // memberi displacement moderat. Risiko diturunkan pada unified risk engine.
   bool earlySweepDisplacement = (body >= InpSweepEarlyDisplacementATR * atr &&
                                  body >= InpSweepEarlyMinBodyRange * range && directionalClose);
   bool earlySweepProgress = (dir > 0) ? (r[0].close > r[1].close && r[0].low > r[1].low)
                                       : (r[0].close < r[1].close && r[0].high < r[1].high);
   if(InpUseSweep && InpSweepEarlyEnable && sweptAndReclaimed &&
      earlySweepDisplacement && earlySweepProgress)
   { name = "SWEEP EARLY"; return true; }

   // Breakout B: structure close + moderate displacement + activity. Unlike
   // institutional breakout A, it does not require a later M5 retest.
   if(InpUseBreakout && InpBreakoutContinuationEnable)
   {
      int lookbackB = (int)MathMax(2, MathMin(8, InpBreakoutContinuationLookbackBars));
      double priorHighB = r[1].high;
      double priorLowB = r[1].low;
      for(int b = 2; b <= lookbackB; ++b)
      {
         priorHighB = MathMax(priorHighB, r[b].high);
         priorLowB = MathMin(priorLowB, r[b].low);
      }
      double relVolB = 1.0;
      bool volumeB = (!InpRelativeVolumeFilter ||
                      (GetRelativeTickVolumeM5(r[0], relVolB) &&
                       relVolB >= InpBreakoutContinuationMinRelativeVolume));
      double locationB = (dir > 0) ? (c - r[0].low) / range : (r[0].high - c) / range;
      bool structureB = (dir > 0) ? (c > priorHighB) : (c < priorLowB);
      if(structureB && directionalClose &&
         body >= InpBreakoutContinuationBodyATR * atr &&
         body <= InpBreakoutContinuationMaxBodyATR * atr &&
         locationB >= InpBreakoutContinuationCloseExtremePct && volumeB)
      { name = "BREAKOUT CONTINUATION"; return true; }
   }

   // 4) Momentum continuation: candle M5 searah dan body bermakna.
   bool momentum = (directionalClose && dir * (emaF - emaS) > 0.0 &&
                    dir * (c - emaF) > 0.0 &&
                    body >= 0.22 * atr && body >= 0.38 * range);
   if(InpUseMomentum && momentum)
   { name = "MOMENTUM CONTINUATION"; return true; }

   return false;
}

// Konfirmasi dan retest breakout seluruhnya memakai candle M5 yang sudah tertutup.
// M1 hanya digunakan untuk konfirmasi tick pada saat keputusan eksekusi.
void RefreshBreakoutCandidate()
{
   if(!InpUseBreakout || !g_tf[1].valid || g_tf[1].atr <= 0.0) return;

   int lookback = InpBreakoutLookbackBars;
   MqlRates m5[];
   ArraySetAsSeries(m5, true);
   if(CopyRates(sym, PERIOD_M5, 1, lookback + 1, m5) != lookback + 1) return;
   if(m5[0].time == g_lastBreakoutM5Bar) return;
   g_lastBreakoutM5Bar = m5[0].time;

   double priorHigh = m5[1].high;
   double priorLow  = m5[1].low;
   for(int i = 2; i <= lookback; i++)
   {
      priorHigh = MathMax(priorHigh, m5[i].high);
      priorLow  = MathMin(priorLow, m5[i].low);
   }

   double range = m5[0].high - m5[0].low;
   double body = MathAbs(m5[0].close - m5[0].open);
   double relativeVolume = 1.0;
   double breakoutVolumeFloor = RequiredRelativeVolumeForSetup("BREAKOUT", true);
   bool volumeOK = (!InpRelativeVolumeFilter ||
                    (GetRelativeTickVolumeM5(m5[0], relativeVolume) &&
                     relativeVolume >= breakoutVolumeFloor));
   bool bull = false, bear = false;
   if(range > 0.0 && body >= InpBreakoutDisplacementATR * g_tf[1].atr && volumeOK)
   {
      double bullCloseLocation = (m5[0].close - m5[0].low) / range;
      double bearCloseLocation = (m5[0].high - m5[0].close) / range;
      bull = (m5[0].close > priorHigh && m5[0].close > m5[0].open &&
              bullCloseLocation >= InpBreakoutCloseExtremePct);
      bear = (m5[0].close < priorLow && m5[0].close < m5[0].open &&
              bearCloseLocation >= InpBreakoutCloseExtremePct);
   }
   if(range > 0.0 && body >= InpBreakoutDisplacementATR * g_tf[1].atr &&
      InpRelativeVolumeFilter && !volumeOK)
      g_status = StringFormat("Breakout ditolak: relative tick-volume %.2fx di bawah ambang adaptif %.2fx",
                              relativeVolume, breakoutVolumeFloor);

   if(bull || bear)
   {
      g_breakoutDir = bull ? 1 : -1;
      g_breakoutLevel = bull ? priorHigh : priorLow;
      g_breakoutConfirmedAt = m5[0].time + PeriodSeconds(PERIOD_M5);
      g_status = StringFormat("Breakout M5 %s terkonfirmasi | relative tick-volume %.2fx; menunggu retest M5",
                              bull ? "BUY" : "SELL", relativeVolume);
      return;
   }

   // Batalkan setup bila M5 berikutnya menutup kembali jauh ke dalam range.
   if(g_breakoutDir > 0 && m5[0].close < g_breakoutLevel - 0.10 * g_tf[1].atr)
   {
      g_breakoutDir = 0;
      g_breakoutLevel = 0.0;
      g_breakoutConfirmedAt = 0;
   }
   else if(g_breakoutDir < 0 && m5[0].close > g_breakoutLevel + 0.10 * g_tf[1].atr)
   {
      g_breakoutDir = 0;
      g_breakoutLevel = 0.0;
      g_breakoutConfirmedAt = 0;
   }
}

bool BreakoutRetestReady(const int dir, const MqlRates &m5[], const MqlTick &tick)
{
   if(!InpUseBreakout || g_breakoutDir != dir || g_breakoutLevel <= 0.0 ||
      g_breakoutConfirmedAt <= 0) return false;

   if(TimeCurrent() > g_breakoutConfirmedAt + InpBreakoutExpiryMin * 60)
   {
      g_breakoutDir = 0;
      g_breakoutLevel = 0.0;
      g_breakoutConfirmedAt = 0;
      return false;
   }

   // Pastikan candle M5 retest terbentuk setelah candle konfirmasi M5 selesai.
   if(m5[0].time < g_breakoutConfirmedAt) return false;

   double point = SymbolInfoDouble(sym, SYMBOL_POINT);
   double tol = MathMax(g_tf[1].atr * InpBreakoutRetestATR,
                        5.0 * SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE));
   tol = MathMax(tol, 2.0 * point);

   if(dir > 0)
   {
      bool touched = (m5[0].low <= g_breakoutLevel + tol &&
                      m5[0].low >= g_breakoutLevel - tol);
      bool reclaimed = (m5[0].close > g_breakoutLevel + point &&
                        m5[0].close > m5[0].open);
      bool notChasing = (tick.bid > g_breakoutLevel && tick.bid <= g_breakoutLevel + 2.0 * tol);
      return (touched && reclaimed && notChasing);
   }

   bool touched = (m5[0].high >= g_breakoutLevel - tol &&
                   m5[0].high <= g_breakoutLevel + tol);
   bool reclaimed = (m5[0].close < g_breakoutLevel - point &&
                     m5[0].close < m5[0].open);
   bool notChasing = (tick.ask < g_breakoutLevel && tick.ask >= g_breakoutLevel - 2.0 * tol);
   return (touched && reclaimed && notChasing);
}

//====================================================================
// CONTINUOUS MARKET LEARNING & SETUP RECORDER (CML) v5.56
// M5 dataset: structural context and M5 shadow horizon.
// M1 datasets: per-candle execution market state and per-cycle decisions.
// - Records each closed M5 candle 24/7, including bars with no setup.
// - Records raw BUY/SELL setup candidates without sending orders.
// - Tracks candidates in shadow mode for a forward M5 horizon.
// - Persists pending samples and setup outcome counters in terminal GVs.
// - Appends detailed datasets in MQL5/Files (or Common/Files when selected).
// - Uses only closed M5 OHLC for outcomes; same-bar TP/SL ambiguity is excluded
//   from reliability statistics to avoid inventing an intrabar price sequence.
//====================================================================

string CMLGVBase()
{
   // Versioned namespace prevents v5.49 pending samples/counters from being
   // mixed with the v5.56 adaptive thresholds and CSV schema.
   return StringFormat("CML.v556.%I64d.%I64d.",
                       (long)AccountInfoInteger(ACCOUNT_LOGIN), InpMagic);
}

string CMLCounterKey(const string name) { return CMLGVBase() + "C." + name; }
string CMLSlotKey(const int slot, const string field)
{
   return CMLGVBase() + "P" + IntegerToString(slot) + "." + field;
}

bool CMLSetGV(const string key, const double value)
{
   if(!MathIsValidNumber(value)) return false;
   datetime stamp = GlobalVariableSet(key, value);
   return (stamp > 0);
}

double CMLGetGV(const string key, const double fallback=0.0)
{
   if(!GlobalVariableCheck(key)) return fallback;
   double value = GlobalVariableGet(key);
   return MathIsValidNumber(value) ? value : fallback;
}

long CMLGetCounter(const string name)
{
   return (long)MathMax(0.0, CMLGetGV(CMLCounterKey(name), 0.0));
}

void CMLSetCounter(const string name, const long value)
{
   CMLSetGV(CMLCounterKey(name), (double)MathMax(0, value));
}

long CMLIncCounter(const string name)
{
   long value = CMLGetCounter(name) + 1;
   CMLSetCounter(name, value);
   return value;
}

string CMLClean(string value, const int maxLength=180)
{
   StringReplace(value, ";", ",");
   StringReplace(value, "\r", " ");
   StringReplace(value, "\n", " ");
   StringReplace(value, "\t", " ");
   if(StringLen(value) > maxLength) value = StringSubstr(value, 0, maxLength);
   return value;
}

string M1RecorderSafePrefix()
{
   string value = InpM1RecorderFilePrefix;
   for(int i = 0; i < StringLen(value); ++i)
   {
      ushort c = StringGetCharacter(value, i);
      bool ok = ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
                 (c >= '0' && c <= '9') || c == '_' || c == '-');
      if(!ok) StringSetCharacter(value, i, '_');
   }
   if(StringLen(value) < 3) value = "BTCUSDm_M1_Hybrid_v556";
   return value;
}

int M1RecorderFlags()
{
   int flags = FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_SHARE_READ | FILE_SHARE_WRITE;
   if(InpM1RecorderUseCommonFiles) flags |= FILE_COMMON;
   return flags;
}

bool M1RecorderInitialize()
{
   if(!InpM1RecorderEnable) return true;
   string suffix = StringFormat("_%I64d_%I64d", (long)AccountInfoInteger(ACCOUNT_LOGIN), InpMagic);
   string prefix = M1RecorderSafePrefix() + suffix;
   g_m1MarketFile = prefix + "_Market.csv";
   g_m1DecisionFile = prefix + "_Decisions.csv";

   int hm = FileOpen(g_m1MarketFile, M1RecorderFlags(), ';', CP_UTF8);
   if(hm == INVALID_HANDLE) return false;
   if(FileSize(hm) == 0)
   {
      if(FileWrite(hm, "bar_open_server","bar_close_local","symbol","open","high","low","close",
                   "tick_volume","bid","ask","spread","m1_atr","m1_ema_fast","m1_ema_slow",
                   "m1_rsi","m1_relative_volume","m1_volume_available","m1_score","m5_score",
                   "m15_score","h1_score","adx_m5","bias_m5_m15","model_ready") == 0)
      { FileClose(hm); return false; }
   }
   FileFlush(hm);
   FileClose(hm);

   int hd = FileOpen(g_m1DecisionFile, M1RecorderFlags(), ';', CP_UTF8);
   if(hd == INVALID_HANDLE) return false;
   if(FileSize(hd) == 0)
   {
      if(FileWrite(hd, "signal_bar_server","recorded_server","symbol","result","execution_stage",
                   "selected_direction","selected_setup","buy_evaluation","sell_evaluation",
                   "entry_context","status","spread","bid","ask","lot","risk_budget",
                   "m1_atr","m5_atr","m15_score","h1_score","m1_relative_volume") == 0)
      { FileClose(hd); return false; }
   }
   FileFlush(hd);
   FileClose(hd);
   return true;
}

bool M1RecorderAppendMarketBar(const datetime barTime, const MqlTick &tick)
{
   if(!InpM1RecorderEnable || barTime <= 0 || barTime == g_m1MarketLastBar) return true;
   MqlRates bar[];
   ArraySetAsSeries(bar, true);
   if(CopyRates(sym, PERIOD_M1, 1, 1, bar) != 1 || bar[0].time != barTime) return false;

   double relativeVolume = 1.0;
   bool volumeAvailable = GetRelativeTickVolumeM1(bar[0], relativeVolume);
   int h = FileOpen(g_m1MarketFile, M1RecorderFlags(), ';', CP_UTF8);
   if(h == INVALID_HANDLE) return false;
   FileSeek(h, 0, SEEK_END);
   uint written = FileWrite(h,
      (long)bar[0].time, TimeToString(ToLocal(bar[0].time + PeriodSeconds(PERIOD_M1)), TIME_DATE|TIME_MINUTES),
      sym, DoubleToString(bar[0].open, Digit()), DoubleToString(bar[0].high, Digit()),
      DoubleToString(bar[0].low, Digit()), DoubleToString(bar[0].close, Digit()),
      (long)bar[0].tick_volume, DoubleToString(tick.bid, Digit()), DoubleToString(tick.ask, Digit()),
      DoubleToString(tick.ask - tick.bid, Digit()), DoubleToString(g_tf[0].atr, 6),
      DoubleToString(g_tf[0].emaF, Digit()), DoubleToString(g_tf[0].emaS, Digit()),
      DoubleToString(g_tf[0].rsi, 2), volumeAvailable ? DoubleToString(relativeVolume, 4) : "NA",
      volumeAvailable ? 1 : 0, DoubleToString(g_tf[0].score, 4),
      DoubleToString(g_tf[1].score, 4), DoubleToString(g_tf[2].score, 4),
      DoubleToString(g_tf[3].score, 4), DoubleToString(g_adx, 2), g_bias, g_ready ? 1 : 0);
   if(written > 0)
   {
      FileFlush(h);
      g_m1MarketLastBar = barTime;
      g_m1MarketRows++;
   }
   FileClose(h);
   return (written > 0);
}

bool M1RecorderAppendDecision(const datetime barTime, const int result,
                              const MqlTick &tick)
{
   if(!InpM1RecorderEnable || barTime <= 0 || barTime == g_m1DecisionLastBar) return true;
   int h = FileOpen(g_m1DecisionFile, M1RecorderFlags(), ';', CP_UTF8);
   if(h == INVALID_HANDLE) return false;
   FileSeek(h, 0, SEEK_END);
   uint written = FileWrite(h,
      (long)barTime, (long)TimeCurrent(), sym, CMLExecutionResultName(result),
      CMLClean(g_executionStage, 48), g_lastSelectedDirection > 0 ? "BUY" :
      (g_lastSelectedDirection < 0 ? "SELL" : "NONE"), CMLClean(g_lastSelectedSetup, 48),
      CMLClean(g_lastBuyEvaluation, 180), CMLClean(g_lastSellEvaluation, 180),
      CMLClean(g_entryContext, 180), CMLClean(g_status, 200),
      DoubleToString(tick.ask - tick.bid, Digit()), DoubleToString(tick.bid, Digit()),
      DoubleToString(tick.ask, Digit()), DoubleToString(g_lot, 4),
      DoubleToString(MaxRiskUSD(), 4), DoubleToString(g_tf[0].atr, 6),
      DoubleToString(g_tf[1].atr, 6), DoubleToString(g_tf[2].score, 4),
      DoubleToString(g_tf[3].score, 4), DoubleToString(g_signalRelativeVolume, 4));
   if(written > 0)
   {
      FileFlush(h);
      g_m1DecisionLastBar = barTime;
      g_m1DecisionRows++;
   }
   FileClose(h);
   return (written > 0);
}

string CMLFileSafePrefix()
{
   string value = InpCML_FilePrefix;
   for(int i = 0; i < StringLen(value); ++i)
   {
      ushort c = StringGetCharacter(value, i);
      bool ok = ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
                 (c >= '0' && c <= '9') || c == '_' || c == '-');
      if(!ok) StringSetCharacter(value, i, '_');
   }
   if(StringLen(value) < 3) value = "BTCUSDm_CML";
   // Always isolate v5.56 schema, even if an old .set file still contains a v5.56/v5.51 prefix.
   if(StringFind(value, "v556") < 0) value += "_v556";
   return value;
}

string CMLAccountSuffix()
{
   return StringFormat("_%I64d_%I64d", (long)AccountInfoInteger(ACCOUNT_LOGIN), InpMagic);
}

string CMLBuildMarketFileName()
{
   return CMLFileSafePrefix() + "_Market" + CMLAccountSuffix() + ".csv";
}

string CMLBuildSetupFileName()
{
   return CMLFileSafePrefix() + "_Setups" + CMLAccountSuffix() + ".csv";
}

int CMLFileFlags()
{
   int flags = FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_SHARE_READ | FILE_SHARE_WRITE;
   if(InpCML_UseCommonFiles) flags |= FILE_COMMON;
   return flags;
}

int CMLOpenMarketAppend()
{
   int h = FileOpen(g_cmlMarketFile, CMLFileFlags(), ';', CP_UTF8);
   if(h == INVALID_HANDLE) return INVALID_HANDLE;
   if(FileSize(h) == 0)
   {
      uint headerBytes = FileWrite(h,
         "bar_open_server","bar_close_local","symbol","open","high","low","close","tick_volume",
         "spread_now","spread_median","dynamic_spread_limit","spread_mode","session_label",
         "news_available","news_blocked","news_status","next_high_impact_news",
         "m1_score","m5_score","m15_score","h1_score","h4_score","d1_score","fast_bias",
         "adx_m5","atr_m5","rsi_m5","atr_m15","rsi_m15","relative_tick_volume",
         "buy_raw_setup","buy_setup","buy_mtf_ok","buy_h1_ok","buy_volume_ok","buy_context_eligible","buy_blockers",
         "sell_raw_setup","sell_setup","sell_mtf_ok","sell_h1_ok","sell_volume_ok","sell_context_eligible","sell_blockers",
         "breakout_direction","breakout_level","market_context_status",
         "account_symbol_positions","account_symbol_pending","account_slot_limit",
         "account_symbol_open_risk","account_symbol_risk_limit","account_symbol_risk_status");
      if(headerBytes == 0) { g_cmlStorageHealthy = false; FileClose(h); return INVALID_HANDLE; }
      FileFlush(h);
   }
   FileSeek(h, 0, SEEK_END);
   return h;
}

int CMLOpenSetupAppend()
{
   int h = FileOpen(g_cmlSetupFile, CMLFileFlags(), ';', CP_UTF8);
   if(h == INVALID_HANDLE) return INVALID_HANDLE;
   if(FileSize(h) == 0)
   {
      uint headerBytes = FileWrite(h,
         "event","sample_id","signal_bar_server","recorded_server","symbol","direction","setup",
         "context_eligible_flag_event_specific","blockers","entry_reference","atr_signal","target_distance",
         "virtual_sl_distance","hard_floor_distance","relative_tick_volume","m5_score","m15_score",
         "h1_score","adx_m5","spread_at_signal","news_blocked","forward_bars","mfe_price",
         "mae_price","outcome","hard_floor_touched");
      if(headerBytes == 0) { g_cmlStorageHealthy = false; FileClose(h); return INVALID_HANDLE; }
      FileFlush(h);
   }
   FileSeek(h, 0, SEEK_END);
   return h;
}

bool CMLAppendMarketRow(const MqlRates &bar, const MqlTick &tick,
                        const CMLSideState &buy, const CMLSideState &sell,
                        const double relativeVolume)
{
   int h = CMLOpenMarketAppend();
   if(h == INVALID_HANDLE)
   {
      g_cmlStorageHealthy = false;
      g_cmlStatus = StringFormat("GAGAL membuka market CSV (err %d)", GetLastError());
      return false;
   }
   ulong before = FileSize(h);
   double m1 = g_tf[0].valid ? g_tf[0].score : 0.0;
   double m5 = g_tf[1].valid ? g_tf[1].score : 0.0;
   double m15 = g_tf[2].valid ? g_tf[2].score : 0.0;
   double h1 = g_tf[3].valid ? g_tf[3].score : 0.0;
   double h4 = g_tf[4].valid ? g_tf[4].score : 0.0;
   double d1 = g_tf[5].valid ? g_tf[5].score : 0.0;
   double accountOpenRisk = 0.0;
   string accountRiskReason = "";
   bool accountRiskKnown = AccountSymbolOpenRisk(accountOpenRisk, accountRiskReason);
   double accountRiskLimit = AccountSymbolRiskLimitUSD();
   if(accountRiskKnown && accountRiskReason == "") accountRiskReason = "RISK_VERIFIED";
   uint written = FileWrite(h,
      (long)bar.time, TimeToString(ToLocal(bar.time + PeriodSeconds(PERIOD_M5)), TIME_DATE|TIME_MINUTES),
      sym, bar.open, bar.high, bar.low, bar.close, (long)bar.tick_volume,
      tick.ask - tick.bid, g_spreadMedian, g_dynamicSpreadLimit, SpreadModeDescription(), Session(),
      (int)g_newsAvailable, (int)g_newsBlocked, CMLClean(g_newsStatus), CMLClean(g_newsNextEvent),
      m1, m5, m15, h1, h4, d1, g_fastBias, g_adx,
      g_tf[1].valid ? g_tf[1].atr : 0.0, g_tf[1].valid ? g_tf[1].rsi : 0.0,
      g_tf[2].valid ? g_tf[2].atr : 0.0, g_tf[2].valid ? g_tf[2].rsi : 0.0, relativeVolume,
      (int)buy.rawSetup, CMLClean(buy.setup), (int)buy.mtfOK, (int)buy.h1OK, (int)buy.volumeOK,
      (int)buy.eligible, CMLClean(buy.blockers),
      (int)sell.rawSetup, CMLClean(sell.setup), (int)sell.mtfOK, (int)sell.h1OK, (int)sell.volumeOK,
      (int)sell.eligible, CMLClean(sell.blockers),
      g_breakoutDir, g_breakoutLevel,
      CMLClean("CONTEXT_ONLY | BUY=" + buy.blockers + " | SELL=" + sell.blockers),
      AccountSymbolPositionCount(), AccountSymbolPendingOrderCount(), InpAccountMaxSymbolPositions,
      accountRiskKnown ? accountOpenRisk : -1.0, accountRiskLimit,
      CMLClean(accountRiskKnown ? accountRiskReason : "RISK_UNVERIFIABLE: " + accountRiskReason));
   if(InpCML_FlushEachRecord) FileFlush(h);
   ulong after = FileSize(h);
   FileClose(h);
   if(written == 0 || after <= before)
   {
      g_cmlStorageHealthy = false;
      g_cmlStatus = "GAGAL menulis market CSV; periksa MQL5/Files dan izin file";
      return false;
   }
   g_cmlStorageHealthy = true;
   return true;
}

bool CMLAppendBackfillMarketRow(const int handle, const MqlRates &bar)
{
   if(handle == INVALID_HANDLE) return false;
   double point = SymbolInfoDouble(sym, SYMBOL_POINT);
   double historicalSpread = (point > 0.0) ? (double)bar.spread * point : 0.0;
   // Indicator/news/order-book context is deliberately marked unknown for bars
   // that elapsed while the EA was not attached. Never write current indicators
   // as if they belonged to a historical candle.
   uint written = FileWrite(handle,
      (long)bar.time, TimeToString(ToLocal(bar.time + PeriodSeconds(PERIOD_M5)), TIME_DATE|TIME_MINUTES),
      sym, bar.open, bar.high, bar.low, bar.close, (long)bar.tick_volume,
      historicalSpread, 0.0, 0.0, "HISTORICAL_BACKFILL", "NOT_RECONSTRUCTED",
      0, -1, "HISTORICAL_NEWS_STATE_NOT_RECONSTRUCTED", "",
      0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0,
      0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
      0, "", 0, 0, 0, 0, "HISTORICAL_INDICATORS_NOT_RECONSTRUCTED",
      0, "", 0, 0, 0, 0, "HISTORICAL_INDICATORS_NOT_RECONSTRUCTED",
      0, 0.0, "BACKFILL_OHLC_ONLY",
      -1, -1, InpAccountMaxSymbolPositions,
      -1.0, -1.0, "HISTORICAL_ACCOUNT_RISK_NOT_RECONSTRUCTED");
   // Batch backfill is flushed once at the end of this chunk, not on every row.
   // This avoids thousands of forced disk flushes blocking the EA event queue.
   if(written == 0)
   {
      g_cmlStorageHealthy = false;
      return false;
   }
   g_cmlStorageHealthy = true;
   return true;
}

int CMLSetupCode(const string setup)
{
   if(StringFind(setup, "PULLBACK") >= 0) return 1;
   if(StringFind(setup, "BREAKOUT CONTINUATION") >= 0) return 6;
   if(StringFind(setup, "BREAKOUT") >= 0) return 2;
   if(StringFind(setup, "SWEEP EARLY") >= 0) return 7;
   if(StringFind(setup, "SWEEP") >= 0) return 3;
   if(StringFind(setup, "M1 MOMENTUM") >= 0) return 8;
   if(StringFind(setup, "MOMENTUM") >= 0) return 4;
   if(StringFind(setup, "SPIKE") >= 0) return 5;
   return 0;
}

string CMLSetupName(const int code)
{
   if(code == 1) return "PULLBACK EMA";
   if(code == 2) return "BREAKOUT A / RETEST";
   if(code == 3) return "SWEEP REVERSAL";
   if(code == 4) return "MOMENTUM CONTINUATION";
   if(code == 5) return "SPIKE PULLBACK";
   if(code == 6) return "BREAKOUT CONTINUATION B";
   if(code == 7) return "SWEEP EARLY";
   if(code == 8) return "M1 MOMENTUM";
   return "OTHER";
}

string CMLDirectionName(const int dir) { return dir > 0 ? "BUY" : (dir < 0 ? "SELL" : "DUAL/ACCOUNT"); }

string CMLSetupStatKey(const int code, const int dir, const string metric)
{
   return CMLGVBase() + "S." + IntegerToString(code) + (dir > 0 ? "B." : "S.") + metric;
}

long CMLSetupStat(const int code, const int dir, const string metric)
{
   return (long)MathMax(0.0, CMLGetGV(CMLSetupStatKey(code, dir, metric), 0.0));
}

void CMLUpdateSetupStats(const int code, const int dir, const int outcome)
{
   if(code <= 0 || !InpCML_Enable) return;
   if(outcome != 1 && outcome != 2) return; // ambiguous/timeouts are not win/loss labels
   string metric = (outcome == 1) ? "W" : "L";
   string key = CMLSetupStatKey(code, dir, metric);
   CMLSetGV(key, CMLGetGV(key, 0.0) + 1.0);
   GlobalVariablesFlush();
}

// Counterfactual outcomes of rejected candidates are diagnostic only. They are
// never used by CMLSetupRiskMultiplier to increase or decrease real-order risk.
void CMLUpdateRejectedSetupStats(const int code, const int dir, const int outcome)
{
   if(code <= 0 || !InpCML_Enable || (outcome != 1 && outcome != 2)) return;
   string metric = (outcome == 1) ? "RW" : "RL";
   string key = CMLSetupStatKey(code, dir, metric);
   CMLSetGV(key, CMLGetGV(key, 0.0) + 1.0);
   GlobalVariablesFlush();
}

// Conservative learning: only reduce risk for a setup with >= minimum resolved
// TP-first/SL-first shadow samples. Never increase the baseline risk above 1.0.
double CMLSetupRiskMultiplier(const string setup, const int dir)
{
   if(!InpCML_Enable || !g_cmlOperational) return 1.0;
   int code = CMLSetupCode(setup);
   if(code <= 0) return 1.0;
   long wins = CMLSetupStat(code, dir, "W");
   long losses = CMLSetupStat(code, dir, "L");
   long n = wins + losses;
   if(n < InpCML_MinSamplesForAdaptation) return 1.0;
   // Beta(2,2) smoothing avoids treating a small streak as a stable edge.
   double posterior = (double)(wins + 2) / (double)(n + 4);
   if(posterior < 0.40) return 0.50;
   if(posterior < 0.47) return 0.75;
   return 1.0;
}

string CMLSetupReliabilityText(const int code, const int dir)
{
   long wins = CMLSetupStat(code, dir, "W");
   long losses = CMLSetupStat(code, dir, "L");
   long n = wins + losses;
   long rejectedWins = CMLSetupStat(code, dir, "RW");
   long rejectedLosses = CMLSetupStat(code, dir, "RL");
   if(n < InpCML_MinSamplesForAdaptation)
      return StringFormat("%s %s: eligible %d/%d (belum adaptif) | rejected shadow TP/SL %d/%d (diagnostik saja)",
                          CMLSetupName(code), CMLDirectionName(dir), (int)n,
                          InpCML_MinSamplesForAdaptation, (int)rejectedWins, (int)rejectedLosses);
   double posterior = 100.0 * (double)(wins + 2) / (double)(n + 4);
   double factor = CMLSetupRiskMultiplier(CMLSetupName(code), dir);
   return StringFormat("%s %s: eligible TP-first %d / SL-first %d | reliabilitas %.1f%% | risk x%.2f | rejected shadow TP/SL %d/%d (diagnostik, bukan adaptasi risiko)",
                       CMLSetupName(code), CMLDirectionName(dir), (int)wins, (int)losses,
                       posterior, factor, (int)rejectedWins, (int)rejectedLosses);
}

int CMLFindFreeSlot()
{
   int limit = MathMax(16, MathMin(512, InpCML_MaxPendingSamples));
   for(int i = 0; i < limit; ++i)
      if(!GlobalVariableCheck(CMLSlotKey(i, "ID")) || CMLGetGV(CMLSlotKey(i, "ID"), 0.0) <= 0.0) return i;
   return -1;
}

int CMLCountPending()
{
   int count = 0;
   int limit = MathMax(16, MathMin(512, InpCML_MaxPendingSamples));
   for(int i = 0; i < limit; ++i)
      if(GlobalVariableCheck(CMLSlotKey(i, "ID")) && CMLGetGV(CMLSlotKey(i, "ID"), 0.0) > 0.0)
         count++;
   return count;
}

void CMLDeletePendingSlot(const int slot)
{
   string fields[22] = {"ID","BT","DIR","SET","ENT","ATR","TP","VS","HS","MFE","MAE",
                        "AGE","Q","RV","M5","M15","H1","ADX","SP","NB","FIN","OUT"};
   for(int i = 0; i < ArraySize(fields); ++i)
   {
      string key = CMLSlotKey(slot, fields[i]);
      if(GlobalVariableCheck(key)) GlobalVariableDel(key);
   }
   string hardKey = CMLSlotKey(slot, "HF");
   if(GlobalVariableCheck(hardKey)) GlobalVariableDel(hardKey);
}

bool CMLStorePending(const int slot, const double sampleId, const datetime barTime,
                     const int dir, const int setupCode, const double entry,
                     const double atr, const double tpDist, const double virtualDist,
                     const double hardDist, const bool eligible, const double relVol,
                     const double m5Score, const double m15Score, const double h1Score,
                     const double adx, const double spread, const bool newsBlocked)
{
   bool ok = true;
   ok = CMLSetGV(CMLSlotKey(slot,"BT"), (double)barTime) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"DIR"), (double)dir) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"SET"), (double)setupCode) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"ENT"), entry) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"ATR"), atr) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"TP"), tpDist) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"VS"), virtualDist) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"HS"), hardDist) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"MFE"), 0.0) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"MAE"), 0.0) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"AGE"), 0.0) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"Q"), eligible ? 1.0 : 0.0) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"RV"), relVol) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"M5"), m5Score) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"M15"), m15Score) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"H1"), h1Score) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"ADX"), adx) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"SP"), spread) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"NB"), newsBlocked ? 1.0 : 0.0) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"FIN"), 0.0) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"OUT"), 0.0) && ok;
   ok = CMLSetGV(CMLSlotKey(slot,"HF"), 0.0) && ok;
   if(ok) ok = CMLSetGV(CMLSlotKey(slot,"ID"), sampleId); // ID is the active-slot marker; write last.
   if(ok)
   {
      g_cmlStorageHealthy = true;
      GlobalVariablesFlush();
   }
   else
   {
      g_cmlStorageHealthy = false;
      CMLDeletePendingSlot(slot);
   }
   return ok;
}

bool CMLAppendSetupEvent(const string eventName, const double sampleId,
                         const datetime signalBar, const int dir, const int setupCode,
                         const bool eligible, const string blockers,
                         const double entry, const double atr, const double tpDist,
                         const double virtualDist, const double hardDist,
                         const double relVol, const double m5Score,
                         const double m15Score, const double h1Score,
                         const double adx, const double spread, const bool newsBlocked,
                         const int age, const double mfe, const double mae,
                         const string outcome, const bool hardTouched)
{
   int h = CMLOpenSetupAppend();
   if(h == INVALID_HANDLE)
   {
      g_cmlStorageHealthy = false;
      g_cmlStatus = StringFormat("GAGAL membuka setup CSV (err %d)", GetLastError());
      return false;
   }
   ulong before = FileSize(h);
   uint written = FileWrite(h,
      eventName, DoubleToString(sampleId, 0), (long)signalBar,
      TimeToString(TimeTradeServer(), TIME_DATE|TIME_SECONDS), sym, CMLDirectionName(dir),
      CMLSetupName(setupCode), (int)eligible, CMLClean(blockers), entry, atr, tpDist,
      virtualDist, hardDist, relVol, m5Score, m15Score, h1Score, adx, spread,
      (int)newsBlocked, age, mfe, mae, outcome, (int)hardTouched);
   if(InpCML_FlushEachRecord) FileFlush(h);
   ulong after = FileSize(h);
   FileClose(h);
   if(written == 0 || after <= before)
   {
      g_cmlStorageHealthy = false;
      g_cmlStatus = "GAGAL menulis setup CSV; pending sample tidak dihapus";
      return false;
   }
   g_cmlStorageHealthy = true;
   return true;
}

void CMLRecordExecutionAudit(const string stage, const string details,
                             const MqlTick &tick, const int dir=0,
                             const string setup="NONE")
{
   if(!InpCML_Enable || !g_cmlOperational) return;
   g_executionAuditSequence++;
   double eventId = (double)TimeCurrent() * 100000.0 +
                    (double)(GetTickCount() % 100000);
   eventId += (double)(g_executionAuditSequence % 10);
   datetime signalBar = (g_m1SignalBarTime > 0 ? g_m1SignalBarTime : iTime(sym, PERIOD_M5, 1));
   if(signalBar <= 0) signalBar = TimeCurrent();
   string detail = "STAGE=" + stage + " | " + CMLClean(details, 150);
   CMLAppendSetupEvent("EXECUTION_AUDIT", eventId, signalBar, dir,
                       CMLSetupCode(setup), false, detail,
                       (tick.bid + tick.ask) * 0.5,
                       (dir != 0 && StringFind(setup, "M1 ") == 0 && g_tf[0].valid) ? g_tf[0].atr :
                       (g_tf[1].valid ? g_tf[1].atr : 0.0),
                       0.0, 0.0, 0.0, g_signalRelativeVolume,
                       g_tf[1].valid ? g_tf[1].score : 0.0,
                       g_tf[2].valid ? g_tf[2].score : 0.0,
                       g_tf[3].valid ? g_tf[3].score : 0.0,
                       g_adx, tick.ask - tick.bid, g_newsBlocked,
                       0, 0.0, 0.0, stage, false);
}

string CMLExecutionResultName(const int result)
{
   if(result == R_ENTRY) return "ENTRY_ACCEPTED";
   if(result == R_SPREAD) return "REJECTED_SPREAD_OR_COST";
   if(result == R_BIAS) return "REJECTED_BIAS_MTF";
   if(result == R_SETUP) return "REJECTED_NO_SETUP";
   if(result == R_FILTER) return "REJECTED_TECHNICAL_FILTER";
   if(result == R_RISK) return "REJECTED_RISK_OR_MARGIN";
   if(result == R_LIMIT) return "REJECTED_GLOBAL_GATE_OR_POSITION_CAP";
   if(result == R_TICK) return "REJECTED_TICK_CONFIRMATION";
   return "REJECTED_UNKNOWN";
}

bool CMLRecordExecutionDecision(const datetime barTime, const int result, const MqlTick &tick)
{
   if(!InpCML_Enable || !g_cmlOperational || barTime <= 0) return false;
   if(g_cmlLastExecutionDecisionBar == barTime) return true;
   string detail = StringFormat("STAGE=%s | RESULT=%s | STATUS=%s | SELL=%s | BUY=%s | POS=%d | PENDING=%d | SLOT_LIMIT=%s | ACCOUNT_RISK_CAP=%.3f %s | M1_TRANSITION=%s",
                                 CMLClean(g_executionStage, 40), CMLExecutionResultName(result), CMLClean(g_status, 120),
                                 CMLClean(g_lastSellEvaluation, 100), CMLClean(g_lastBuyEvaluation, 100),
                                 AccountSymbolPositionCount(), AccountSymbolPendingOrderCount(),
                                 InpAccountMaxSymbolPositions > 0 ? IntegerToString(InpAccountMaxSymbolPositions) : "OFF / RISK-BASED",
                                 AccountSymbolRiskLimitUSD(), MoneyUnit(),
                                 g_entryM1Transition ? "YES" : "NO");
   double id = (double)barTime * 100.0 + (double)(result + 10);
   bool saved = CMLAppendSetupEvent("EXECUTION_DECISION", id, barTime, 0, 0,
                                    result == R_ENTRY, detail,
                                    (tick.bid + tick.ask) * 0.5, g_tf[1].valid ? g_tf[1].atr : 0.0,
                                    0.0, 0.0, 0.0, g_signalRelativeVolume,
                                    g_tf[1].valid ? g_tf[1].score : 0.0,
                                    g_tf[2].valid ? g_tf[2].score : 0.0,
                                    g_tf[3].valid ? g_tf[3].score : 0.0,
                                    g_adx, tick.ask - tick.bid, g_newsBlocked,
                                    0, 0.0, 0.0, CMLExecutionResultName(result), false);
   if(saved)
   {
      g_cmlLastExecutionDecisionBar = barTime;
      CMLSetCounter("DECISIONBAR", (long)barTime);
      GlobalVariablesFlush();
      g_lastExecutionStatus = CMLExecutionResultName(result) + " | " + g_status;
   }
   return saved;
}

void CMLUpdateLearningSummary()
{
   double decisive = (double)(g_cmlShadowWins + g_cmlShadowLosses);
   double winRate = decisive > 0.0 ? 100.0 * (double)g_cmlShadowWins / decisive : 0.0;
   g_cmlPendingCount = CMLCountPending();
   g_cmlLearningSummary = StringFormat("TP-first %d | SL-first %d | shadow win-rate %.1f%% | rejected counterfactual TP/SL %d/%d | ambiguous %d | timeout %d | pending %d",
                                       (int)g_cmlShadowWins, (int)g_cmlShadowLosses, winRate,
                                       (int)g_cmlRejectedShadowWins, (int)g_cmlRejectedShadowLosses,
                                       (int)g_cmlShadowAmbiguous, (int)g_cmlShadowTimeouts,
                                       g_cmlPendingCount);
}

bool CMLInitialize()
{
   if(!InpCML_Enable)
   {
      g_cmlOperational = false;
      g_cmlStorageHealthy = false;
      g_cmlStatus = "CML dinonaktifkan melalui Inputs";
      return true;
   }
   g_cmlMarketFile = CMLBuildMarketFileName();
   g_cmlSetupFile = CMLBuildSetupFileName();
   int hm = CMLOpenMarketAppend();
   if(hm == INVALID_HANDLE)
   {
      g_cmlStatus = StringFormat("CML gagal membuat market file (err %d)", GetLastError());
      Print(g_cmlStatus);
      return false;
   }
   FileFlush(hm);
   FileClose(hm);
   int hs = CMLOpenSetupAppend();
   if(hs == INVALID_HANDLE)
   {
      g_cmlStatus = StringFormat("CML gagal membuat setup file (err %d)", GetLastError());
      Print(g_cmlStatus);
      return false;
   }
   FileFlush(hs);
   FileClose(hs);

   g_cmlBarsRecorded = CMLGetCounter("BARS");
   g_cmlCandidatesRecorded = CMLGetCounter("CAND");
   g_cmlOutcomesResolved = CMLGetCounter("RES");
   g_cmlShadowWins = CMLGetCounter("WIN");
   g_cmlShadowLosses = CMLGetCounter("LOSS");
   g_cmlShadowAmbiguous = CMLGetCounter("AMB");
   g_cmlShadowTimeouts = CMLGetCounter("TIME");
   g_cmlRejectedShadowWins = CMLGetCounter("REJWIN");
   g_cmlRejectedShadowLosses = CMLGetCounter("REJLOSS");
   g_cmlDroppedSamples = CMLGetCounter("DROP");
   g_cmlBackfilledBars = CMLGetCounter("BACKFILL");
   g_cmlSkippedBars = CMLGetCounter("GAP");
   g_cmlGapInvalidatedSamples = CMLGetCounter("GAPINV");

   g_cmlLastExecutionDecisionBar = (datetime)CMLGetGV(CMLCounterKey("DECISIONBAR"), 0.0);
   double lastBar = CMLGetGV(CMLCounterKey("LASTBAR"), 0.0);
   if(lastBar > 0.0)
      g_cmlLastProcessedBar = (datetime)lastBar;
   else
   {
      g_cmlLastProcessedBar = iTime(sym, PERIOD_M5, 1);
      if(g_cmlLastProcessedBar > 0)
         CMLSetCounter("LASTBAR", (long)g_cmlLastProcessedBar);
   }
   if(g_cmlLastProcessedBar > 0)
      g_cmlLastBarText = TimeToString(ToLocal(g_cmlLastProcessedBar + PeriodSeconds(PERIOD_M5)), TIME_DATE|TIME_MINUTES);
   g_cmlPendingCount = CMLCountPending();
   g_cmlOperational = true;
   g_cmlStorageHealthy = true;
   g_cmlStatus = StringFormat("AKTIF 24/7 | storage OK | menunggu candle M5 tertutup berikutnya | pending %d", g_cmlPendingCount);
   CMLUpdateLearningSummary();
   GlobalVariablesFlush();
   return true;
}

void CMLUpdatePendingWithBar(const MqlRates &bar)
{
   if(!InpCML_ShadowTrackOutcomes || !g_cmlOperational) return;
   int limit = MathMax(16, MathMin(512, InpCML_MaxPendingSamples));
   for(int slot = 0; slot < limit; ++slot)
   {
      string idKey = CMLSlotKey(slot, "ID");
      if(!GlobalVariableCheck(idKey)) continue;
      double id = GlobalVariableGet(idKey);
      if(id <= 0.0) continue;

      double finalized = CMLGetGV(CMLSlotKey(slot,"FIN"), 0.0);
      int dir = (int)CMLGetGV(CMLSlotKey(slot,"DIR"), 0.0);
      int setupCode = (int)CMLGetGV(CMLSlotKey(slot,"SET"), 0.0);
      datetime signalBar = (datetime)CMLGetGV(CMLSlotKey(slot,"BT"), 0.0);
      double entry = CMLGetGV(CMLSlotKey(slot,"ENT"), 0.0);
      double atr = CMLGetGV(CMLSlotKey(slot,"ATR"), 0.0);
      double tpDist = CMLGetGV(CMLSlotKey(slot,"TP"), 0.0);
      double virtualDist = CMLGetGV(CMLSlotKey(slot,"VS"), 0.0);
      double hardDist = CMLGetGV(CMLSlotKey(slot,"HS"), 0.0);
      double mfe = CMLGetGV(CMLSlotKey(slot,"MFE"), 0.0);
      double mae = CMLGetGV(CMLSlotKey(slot,"MAE"), 0.0);
      int age = (int)CMLGetGV(CMLSlotKey(slot,"AGE"), 0.0);
      bool eligible = (CMLGetGV(CMLSlotKey(slot,"Q"), 0.0) > 0.5);
      double relVol = CMLGetGV(CMLSlotKey(slot,"RV"), 0.0);
      double m5 = CMLGetGV(CMLSlotKey(slot,"M5"), 0.0);
      double m15 = CMLGetGV(CMLSlotKey(slot,"M15"), 0.0);
      double h1 = CMLGetGV(CMLSlotKey(slot,"H1"), 0.0);
      double adx = CMLGetGV(CMLSlotKey(slot,"ADX"), 0.0);
      double spread = CMLGetGV(CMLSlotKey(slot,"SP"), 0.0);
      bool newsAtSignal = (CMLGetGV(CMLSlotKey(slot,"NB"), 0.0) > 0.5);
      int outcome = (int)CMLGetGV(CMLSlotKey(slot,"OUT"), 0.0);
      bool hardTouched = (CMLGetGV(CMLSlotKey(slot,"HF"), 0.0) > 0.5);

      if(finalized < 0.5)
      {
         if(bar.time <= signalBar || dir == 0 || entry <= 0.0 || atr <= 0.0) continue;
         double favorable = (dir > 0) ? (bar.high - entry) : (entry - bar.low);
         double adverse = (dir > 0) ? (entry - bar.low) : (bar.high - entry);
         mfe = MathMax(mfe, MathMax(0.0, favorable));
         mae = MathMax(mae, MathMax(0.0, adverse));
         age++;
         bool hitTP = (favorable >= tpDist);
         bool hitVirtualSL = (adverse >= virtualDist);
         hardTouched = hardTouched || (adverse >= hardDist);

         if(hitTP && hitVirtualSL) outcome = 3;             // OHLC cannot reveal which happened first.
         else if(hitTP) outcome = 1;                        // TP touched without same-bar SL touch.
         else if(hitVirtualSL) outcome = 2;                 // Virtual SL touched.
         else if(age >= InpCML_ForwardBars) outcome = 4;    // No target/SL touch inside horizon.

         CMLSetGV(CMLSlotKey(slot,"MFE"), mfe);
         CMLSetGV(CMLSlotKey(slot,"MAE"), mae);
         CMLSetGV(CMLSlotKey(slot,"AGE"), age);
         CMLSetGV(CMLSlotKey(slot,"HF"), hardTouched ? 1.0 : 0.0);
         if(outcome > 0)
         {
            CMLSetGV(CMLSlotKey(slot,"OUT"), (double)outcome);
            CMLSetGV(CMLSlotKey(slot,"FIN"), 1.0);
            GlobalVariablesFlush();
            finalized = 1.0;
         }
      }

      if(finalized > 0.5 && outcome > 0)
      {
         string outcomeText = (outcome == 1) ? "TP_FIRST" :
                              (outcome == 2) ? "VIRTUAL_SL_FIRST" :
                              (outcome == 3) ? "AMBIGUOUS_TP_AND_SL_SAME_BAR" :
                              (outcome == 5) ? "DATA_GAP_INVALIDATED" : "TIMEOUT_NO_TOUCH";
         if(CMLAppendSetupEvent("OUTCOME", id, signalBar, dir, setupCode, eligible,
                                "Forward shadow outcome; same-bar OHLC ordering is unknown",
                                entry, atr, tpDist, virtualDist, hardDist, relVol, m5, m15, h1,
                                adx, spread, newsAtSignal, age, mfe, mae, outcomeText, hardTouched))
         {
            CMLIncCounter("RES");
            g_cmlOutcomesResolved++;
            if(outcome == 1)
            {
               CMLIncCounter("WIN"); g_cmlShadowWins++;
               if(eligible) CMLUpdateSetupStats(setupCode, dir, 1);
               else
               {
                  CMLUpdateRejectedSetupStats(setupCode, dir, 1);
                  CMLIncCounter("REJWIN");
                  g_cmlRejectedShadowWins++;
               }
            }
            else if(outcome == 2)
            {
               CMLIncCounter("LOSS"); g_cmlShadowLosses++;
               if(eligible) CMLUpdateSetupStats(setupCode, dir, 2);
               else
               {
                  CMLUpdateRejectedSetupStats(setupCode, dir, 2);
                  CMLIncCounter("REJLOSS");
                  g_cmlRejectedShadowLosses++;
               }
            }
            else if(outcome == 3)
            {
               CMLIncCounter("AMB"); g_cmlShadowAmbiguous++;
            }
            else if(outcome == 4)
            {
               CMLIncCounter("TIME"); g_cmlShadowTimeouts++;
            }
            else if(outcome == 5)
            {
               CMLIncCounter("GAPINV"); g_cmlGapInvalidatedSamples++;
            }
            g_cmlLastOutcome = StringFormat("%s %s | %s | MFE %.2f / MAE %.2f | %d bar",
                                              CMLDirectionName(dir), CMLSetupName(setupCode),
                                              outcomeText, mfe, mae, age);
            if(InpCML_TelegramOutcomeNotice)
               Queue("🧠 <b>CML SHADOW OUTCOME</b>\n" + HtmlSafe(g_cmlLastOutcome) +
                     "\nCatatan: hasil virtual dari OHLC M5, bukan transaksi nyata.");
            CMLDeletePendingSlot(slot);
         }
         else
         {
            g_cmlStatus = "Outcome sudah dihitung tetapi CSV gagal ditulis; pending dipertahankan untuk retry";
         }
      }
   }
   g_cmlPendingCount = CMLCountPending();
   CMLUpdateLearningSummary();
}

void CMLInvalidatePendingForGap()
{
   if(!g_cmlOperational) return;
   int limit = MathMax(16, MathMin(512, InpCML_MaxPendingSamples));
   bool changed = false;
   for(int slot = 0; slot < limit; ++slot)
   {
      if(CMLGetGV(CMLSlotKey(slot, "ID"), 0.0) <= 0.0) continue;
      double finalized = CMLGetGV(CMLSlotKey(slot, "FIN"), 0.0);
      if(finalized > 0.5) continue; // already has a measured outcome; let normal CSV retry finish it.
      CMLSetGV(CMLSlotKey(slot, "OUT"), 5.0);
      CMLSetGV(CMLSlotKey(slot, "FIN"), 1.0);
      changed = true;
   }
   if(changed)
   {
      GlobalVariablesFlush();
      MqlRates noBar;
      ZeroMemory(noBar);
      CMLUpdatePendingWithBar(noBar); // writes DATA_GAP_INVALIDATED and never trains on it.
   }
}

void CMLEvaluateSide(const int dir, const MqlRates &rates[], const MqlTick &tick,
                     CMLSideState &state)
{
   state.rawSetup = false;
   state.eligible = false;
   state.mtfOK = false;
   state.h1OK = false;
   state.volumeOK = false;
   state.technicalOK = false;
   state.costOK = false;
   state.newsOK = false;
   state.trainable = false;
   state.setup = "NONE";
   state.blockers = "";
   state.relativeVolume = 0.0;
   state.signalATR = g_tf[1].atr;
   state.entryReference = rates[0].close;
   state.setupCode = 0;
   if(!g_ready || !g_tf[1].valid || !g_tf[2].valid || !g_tf[3].valid)
   {
      state.blockers = "MTF_HISTORY_NOT_READY";
      return;
   }

   bool breakoutReady = BreakoutRetestReady(dir, rates, tick);
   bool breakoutPending = (g_breakoutDir == dir && g_breakoutConfirmedAt > 0);
   if(breakoutPending && !breakoutReady)
   {
      state.blockers = "BREAKOUT_CONFIRMED_WAITING_M5_RETEST";
      return; // never mislabel the breakout displacement candle as generic momentum
   }
   bool m1Candidate = false;
   MqlRates m1Rates[];
   if(breakoutReady)
   {
      state.rawSetup = true;
      state.setup = "BREAKOUT";
   }
   else
   {
      state.rawSetup = FindSetup(dir, rates, state.setup);
      if(!state.rawSetup && InpEnableM1MomentumEngine)
      {
         ArraySetAsSeries(m1Rates, true);
         if(CopyRates(sym, PERIOD_M1, 1, 6, m1Rates) == 6)
         {
            double m1RelativeVolume = 0.0;
            if(FindM1MomentumSetup(dir, m1Rates, state.setup, m1RelativeVolume))
            {
               state.rawSetup = true;
               m1Candidate = true;
               state.relativeVolume = m1RelativeVolume;
               state.signalATR = g_tf[0].atr;
            }
         }
      }
   }
   if(!state.rawSetup)
   {
      state.blockers = "NO_RAW_M5_OR_M1_SETUP";
      if(g_breakoutDir == dir && g_breakoutConfirmedAt > 0)
         state.blockers = "BREAKOUT_CONFIRMED_WAITING_M5_RETEST";
      return;
   }
   state.setupCode = CMLSetupCode(state.setup);

   bool m15SoftCounter = false;
   string m15ContextReason = "";
   bool m5DirectionalOK = m1Candidate
      ? (dir * g_tf[1].score >= InpM1MinM5ContextScore)
      : (dir * g_tf[1].score >= InpMinM5DirectionalScore);
   string transitionReason = "";
   bool m1Transition = (m1Candidate && !m5DirectionalOK &&
                        M1TransitionContextAllowed(dir, m1Rates, state.relativeVolume, transitionReason));
   bool m15DirectionalOK = CheckM15DirectionalContext(dir, CalculateFastBias(),
                                                       m15SoftCounter, m15ContextReason);
   state.mtfOK = ((m5DirectionalOK || m1Transition) && m15DirectionalOK);
   if(m1Transition)
      m15ContextReason = transitionReason + " | M15 context accepted";
   if(m15SoftCounter && m15DirectionalOK)
      m15ContextReason += StringFormat(" | soft M15 conflict risk x%.2f", InpM15CounterRiskFactor);
   if(!m5DirectionalOK)
      m15ContextReason = StringFormat("Skor M5 searah %.2f di bawah minimum %.2f; %s",
                                      dir * g_tf[1].score, InpMinM5DirectionalScore,
                                      m15ContextReason);
   bool counter = false;
   string h1Reason = "";
   state.h1OK = CheckH1Context(dir, CalculateFastBias(), counter, h1Reason);

   if(m1Candidate)
   {
      state.volumeOK = (!InpRelativeVolumeFilter ||
                        state.relativeVolume >= InpM1MomentumMinRelativeVolume);
   }
   else if(!InpRelativeVolumeFilter)
   {
      state.relativeVolume = 1.0;
      state.volumeOK = true;
   }
   else
   {
      state.volumeOK = GetRelativeTickVolumeM5(rates[0], state.relativeVolume);
      double volumeFloor = RequiredRelativeVolumeForSetup(state.setup, false);
      if(state.volumeOK && state.relativeVolume < volumeFloor) state.volumeOK = false;
   }

   MqlRates signalBar = rates[0];
   if(m1Candidate) signalBar = m1Rates[0];
   double atr = state.signalATR;
   double signalRSI = m1Candidate ? g_tf[0].rsi : g_tf[1].rsi;
   double signalEMASlow = m1Candidate ? g_tf[0].emaS : g_tf[1].emaS;
   double maxEMADistance = m1Candidate ? InpM1MomentumMaxEMADistATR : InpMaxEMADistATR;
   bool candleOK = (atr > 0.0 && signalBar.high - signalBar.low <= InpSpikeATR * atr);
   bool rsiOK = (dir > 0) ? (signalRSI <= InpRSIMax) : (signalRSI >= 100.0 - InpRSIMax);
   bool emaOK = (atr > 0.0 && MathAbs(signalBar.close - signalEMASlow) <= maxEMADistance * atr);
   double signalBody = MathAbs(signalBar.close - signalBar.open);
   bool isSweepSetup = (StringFind(state.setup, "SWEEP") >= 0);
   bool isMomentumSetup = (StringFind(state.setup, "MOMENTUM") >= 0 ||
                           StringFind(state.setup, "BREAKOUT CONTINUATION") >= 0);
   bool lowAdxMomentumOK = (isMomentumSetup && g_adx >= InpHardMinADX &&
                            signalBody >= InpM1MomentumStrongBodyATR * atr &&
                            state.relativeVolume >= (m1Candidate ? InpM1MomentumMinRelativeVolume : 0.95));
   bool adxOK = (g_adx >= InpHardMinADX &&
                 (isSweepSetup || g_adx >= InpMinADX || lowAdxMomentumOK));
   string zoneReason = "";
   double contextEntryPrice = (dir > 0) ? tick.ask : tick.bid;
   bool zoneOK = !IsInsideM15OpposingZone(dir, contextEntryPrice, zoneReason);
   state.technicalOK = candleOK && rsiOK && emaOK && adxOK && zoneOK;

   double spread = tick.ask - tick.bid;
   double entry = (dir > 0) ? tick.ask : tick.bid;
   state.entryReference = entry;
   double referenceLot = InpLot;
   double valuePerDollar = ValuePerDollarForVolume(entry, referenceLot);
   double executionCost = CostUSDForVolume(referenceLot);
   // Cash costs are commission and slippage reserve. The entry quote uses
   // Ask for BUY / Bid for SELL, so the spread is already reflected in price
   // distance and is enforced separately by spread-to-TP validation.
   double totalCost = executionCost;
   double requiredNet = (InpMaxCostToTPPct > 0.0) ? totalCost / InpMaxCostToTPPct : 1.0e100;
   double plannedNet = MathMax(TPMinUSD(), requiredNet);
   double plannedDist = (valuePerDollar > 0.0) ? (plannedNet + totalCost) / valuePerDollar : 1.0e100;
   bool spreadLimitsOK = (spread > 0.0 && spread <= InpMaxSpread &&
                          (g_dynamicSpreadLimit <= 0.0 || spread <= g_dynamicSpreadLimit) &&
                          plannedNet <= TPMaxUSD() && plannedDist <= atr * InpMaxTPATR &&
                          spread <= plannedDist * InpMaxSpreadToTP);
   state.costOK = spreadLimitsOK;

   state.newsOK = (!InpNewsFilter ||
                  ((g_newsAvailable || !InpNewsFailClosed) && !g_newsBlocked &&
                   g_newsCooldownUntil <= TimeCurrent()));
   state.eligible = state.rawSetup && state.mtfOK && state.h1OK && state.volumeOK &&
                    state.technicalOK && state.costOK && state.newsOK;
   // This is CONTEXT_ELIGIBLE only. Order/margin/broker execution eligibility is
   // recorded separately by CMLRecordExecutionDecision and never inferred here.
   state.trainable = state.eligible;

   string blockers = "";
   if(!state.mtfOK) blockers += "MTF:" + CMLClean(m15ContextReason, 90) + ";";
   if(!state.h1OK) blockers += "H1_CONTEXT;";
   if(!state.volumeOK) blockers += "RELATIVE_TICK_VOLUME;";
   if(!state.technicalOK)
   {
      if(!candleOK) blockers += "EXTREME_CANDLE;";
      if(!rsiOK) blockers += "RSI;";
      if(!emaOK) blockers += "EMA_DISTANCE;";
      if(!adxOK) blockers += "ADX;";
      if(!zoneOK) blockers += "M15_OPPOSING_ZONE;";
   }
   if(!state.costOK) blockers += "SPREAD_OR_COST;";
   if(!state.newsOK) blockers += "NEWS_OR_CALENDAR_UNAVAILABLE;";
   if(blockers == "") blockers = "CONTEXT_ELIGIBLE";
   else blockers = "RAW_CANDIDATE;" + blockers;
   if(m1Transition) blockers += ";M1_TRANSITION_CONFIRMED";
   state.blockers = blockers;
}

void CMLRecordCandidate(const MqlRates &bar, const CMLSideState &state,
                        const int dir, const MqlTick &tick)
{
   if(!InpCML_RecordRawSetups || !InpCML_ShadowTrackOutcomes || !state.rawSetup || !g_cmlOperational)
      return;
   string lastKey = CMLCounterKey(dir > 0 ? "LASTBUY" : "LASTSELL");
   if((datetime)CMLGetGV(lastKey, 0.0) == bar.time) return;
   int slot = CMLFindFreeSlot();
   if(slot < 0)
   {
      g_cmlDroppedSamples++;
      CMLSetCounter("DROP", g_cmlDroppedSamples);
      CMLAppendSetupEvent("SAMPLE_DROPPED_NO_SLOT", (double)bar.time * 10.0 + (dir > 0 ? 1.0 : 2.0),
                          bar.time, dir, state.setupCode, state.eligible, state.blockers,
                          state.entryReference, state.signalATR, 0.0, 0.0, 0.0,
                          state.relativeVolume, g_tf[1].score, g_tf[2].score, g_tf[3].score,
                          g_adx, tick.ask - tick.bid, g_newsBlocked, 0, 0.0, 0.0,
                          "NOT_TRACKED_PENDING_CAPACITY", false);
      CMLUpdateLearningSummary();
      return;
   }

   double atr = state.signalATR;
   double entry = state.entryReference;
   double valuePerDollar = ValuePerDollarForVolume(entry, InpLot);
   double costPriceFloor = (valuePerDollar > 0.0) ? (TPMinUSD() / valuePerDollar) : 0.0;
   double tpDist = MathMax(atr * InpCML_ShadowTPATR, costPriceFloor);
   double virtualDist = atr * InpCML_ShadowVirtualSLATR;
   double hardDist = virtualDist * InpCML_ShadowHardFloorMultiple;
   if(entry <= 0.0 || atr <= 0.0 || tpDist <= 0.0 || virtualDist <= 0.0 || hardDist < virtualDist)
      return;

   double sampleId = (double)bar.time * 10.0 + (dir > 0 ? 1.0 : 2.0);
   if(!CMLAppendSetupEvent("RAW_CANDIDATE", sampleId, bar.time, dir, state.setupCode,
                           state.eligible, state.blockers, entry, atr, tpDist,
                           virtualDist, hardDist, state.relativeVolume,
                           g_tf[1].score, g_tf[2].score, g_tf[3].score,
                           g_adx, tick.ask - tick.bid, g_newsBlocked,
                           0, 0.0, 0.0, "PENDING", false))
      return;

   if(!CMLStorePending(slot, sampleId, bar.time, dir, state.setupCode, entry, atr,
                       tpDist, virtualDist, hardDist, state.eligible,
                       state.relativeVolume, g_tf[1].score, g_tf[2].score,
                       g_tf[3].score, g_adx, tick.ask - tick.bid, g_newsBlocked))
   {
      g_cmlStatus = "CSV sample tercatat tetapi penyimpanan pending gagal; kandidat tidak masuk statistik adaptif";
      g_cmlDroppedSamples++;
      CMLSetCounter("DROP", g_cmlDroppedSamples);
      CMLAppendSetupEvent("SAMPLE_DROPPED_STATE_ERROR", sampleId, bar.time, dir, state.setupCode,
                          state.eligible, state.blockers + ";PENDING_STATE_SAVE_FAILED",
                          entry, atr, tpDist, virtualDist, hardDist, state.relativeVolume,
                          g_tf[1].score, g_tf[2].score, g_tf[3].score, g_adx,
                          tick.ask - tick.bid, g_newsBlocked, 0, 0.0, 0.0,
                          "PENDING_STATE_SAVE_FAILED", false);
      g_cmlStorageHealthy = false;
      return;
   }
   CMLSetGV(lastKey, (double)bar.time);
   CMLIncCounter("CAND");
   g_cmlCandidatesRecorded++;
   g_cmlPendingCount = CMLCountPending();
}

void CMLProcessClosedBar(const MqlTick &tick)
{
   if(!InpCML_Enable || !g_cmlOperational) return;

   datetime latestClosedBar = iTime(sym, PERIOD_M5, 1);
   if(latestClosedBar <= 0) return;
   if(g_cmlLastProcessedBar <= 0)
   {
      // History may not have been synchronized when OnInit ran. Establish a
      // baseline now; start recording the next fully completed M5 candle.
      g_cmlLastProcessedBar = latestClosedBar;
      CMLSetCounter("LASTBAR", (long)latestClosedBar);
      g_cmlLastBarText = TimeToString(ToLocal(latestClosedBar + PeriodSeconds(PERIOD_M5)), TIME_DATE|TIME_MINUTES);
      g_cmlStatus = "History M5 siap; baseline CML ditetapkan, menunggu candle berikutnya";
      GlobalVariablesFlush();
      return;
   }
   if(latestClosedBar <= g_cmlLastProcessedBar) return;

   int lastProcessedShift = iBarShift(sym, PERIOD_M5, g_cmlLastProcessedBar, false);
   if(lastProcessedShift < 1)
   {
      g_cmlStatus = "Menunggu history M5 untuk menyambungkan posisi recorder terakhir";
      return;
   }

   int barsAvailable = lastProcessedShift - 1;
   if(barsAvailable <= 0) return;
   int requestBars = (int)MathMin(barsAvailable, InpCML_MaxBackfillBars);

   MqlRates backlog[];
   ArraySetAsSeries(backlog, true);
   int copied = CopyRates(sym, PERIOD_M5, 1, requestBars, backlog);
   if(copied <= 0)
   {
      g_cmlStatus = StringFormat("Backfill menunggu history M5 (CopyRates=%d, err=%d)", copied, GetLastError());
      return;
   }
   if(copied < requestBars)
   {
      // A partial CopyRates can mean the terminal is still synchronizing history.
      // Never mark bars as permanently skipped until the requested range is complete.
      g_cmlStatus = StringFormat("History M5 belum tersinkron penuh (%d/%d candle); backfill menunggu retry",
                                 copied, requestBars);
      return;
   }

   int skipped = (int)MathMax(0, barsAvailable - requestBars);
   if(skipped > 0)
   {
      // Only the configured catch-up cap is skipped. Partial/missing CopyRates
      // data is handled above and is never mislabeled as a permanent history gap.
      datetime skippedThrough = iTime(sym, PERIOD_M5, requestBars + 1);
      if(skippedThrough <= 0 || skippedThrough >= backlog[copied - 1].time)
      {
         g_cmlStatus = "Backfill memiliki gap tetapi timestamp batas tidak valid; menunggu sinkronisasi history";
         return;
      }
      g_cmlLastProcessedBar = skippedThrough;
      CMLSetCounter("LASTBAR", (long)skippedThrough);
      g_cmlSkippedBars += skipped;
      CMLSetCounter("GAP", g_cmlSkippedBars);
      GlobalVariablesFlush();
      CMLInvalidatePendingForGap();
   }

   int processedThisRun = 0;
   int backfilledThisRun = 0;
   bool latestFullContextSaved = false;
   int chunkBars = (int)MathMax(50, MathMin(1000, InpCML_BackfillChunkBars));
   int firstIndexThisChunk = MathMax(0, copied - chunkBars); // process oldest outstanding bars first
   int backfillHandle = INVALID_HANDLE;
   if(InpCML_RecordMarketBars && copied > 1)
   {
      backfillHandle = CMLOpenMarketAppend();
      if(backfillHandle == INVALID_HANDLE)
      {
         g_cmlStorageHealthy = false;
         g_cmlStatus = StringFormat("GAGAL membuka market CSV untuk batch backfill (err %d)", GetLastError());
         return;
      }
   }

   // CopyRates with AS_SERIES=true exposes newest at [0]. Process from oldest
   // to newest so every pending shadow sample sees each available forward bar.
   for(int i = copied - 1; i >= firstIndexThisChunk; --i)
   {
      MqlRates bar = backlog[i];
      if(bar.time <= g_cmlLastProcessedBar) continue;

      bool isLatestClosed = (bar.time == latestClosedBar);
      bool marketSaved = false;
      CMLSideState buy, sell;
      ZeroMemory(buy);
      ZeroMemory(sell);

      if(isLatestClosed)
      {
         if(backfillHandle != INVALID_HANDLE)
         {
            if(InpCML_FlushEachRecord) FileFlush(backfillHandle);
            FileClose(backfillHandle);
            backfillHandle = INVALID_HANDLE;
         }
         MqlRates signalRates[];
         ArraySetAsSeries(signalRates, true);
         if(CopyRates(sym, PERIOD_M5, 1, 10, signalRates) != 10)
         {
            g_cmlStatus = "Menunggu 10 candle M5 tertutup untuk evaluasi setup terbaru";
            return;
         }
         if(g_ready && InpUseBreakout) RefreshBreakoutCandidate();
         CMLEvaluateSide(1, signalRates, tick, buy);
         CMLEvaluateSide(-1, signalRates, tick, sell);
         double relativeVolume = 0.0;
         if(g_ready) GetRelativeTickVolumeM5(bar, relativeVolume);
         marketSaved = (!InpCML_RecordMarketBars || CMLAppendMarketRow(bar, tick, buy, sell, relativeVolume));
         latestFullContextSaved = marketSaved;
      }
      else
      {
         // Historical rows preserve OHLC/tick-volume and are explicitly tagged
         // as OHLC-only. Historical indicator/news signals are not fabricated.
         marketSaved = (!InpCML_RecordMarketBars || CMLAppendBackfillMarketRow(backfillHandle, bar));
         if(marketSaved && InpCML_RecordMarketBars)
         {
            backfilledThisRun++;
            g_cmlBackfilledBars++;
            CMLSetCounter("BACKFILL", g_cmlBackfilledBars);
         }
      }

      if(!marketSaved)
      {
         if(backfillHandle != INVALID_HANDLE) FileClose(backfillHandle);
         return; // do not advance the persistent marker on a file error
      }

      // Resolve pending shadow samples using each chronological closed M5 bar.
      CMLUpdatePendingWithBar(bar);

      if(isLatestClosed)
      {
         if(buy.rawSetup) CMLRecordCandidate(bar, buy, 1, tick);
         if(sell.rawSetup) CMLRecordCandidate(bar, sell, -1, tick);
      }

      g_cmlLastProcessedBar = bar.time;
      CMLSetCounter("LASTBAR", (long)bar.time);
      CMLIncCounter("BARS");
      g_cmlBarsRecorded++;
      g_cmlLastBarText = TimeToString(ToLocal(bar.time + PeriodSeconds(PERIOD_M5)), TIME_DATE|TIME_MINUTES);
      processedThisRun++;
      GlobalVariablesFlush();
   }
   if(backfillHandle != INVALID_HANDLE)
   {
      if(InpCML_FlushEachRecord) FileFlush(backfillHandle);
      FileClose(backfillHandle);
   }

   g_cmlPendingCount = CMLCountPending();
   CMLUpdateLearningSummary();
   int latestShiftRemaining = iBarShift(sym, PERIOD_M5, g_cmlLastProcessedBar, false) - 1;
   if(latestShiftRemaining > 0)
   {
      g_cmlStatus = StringFormat("BACKFILL BERJALAN 24/7 | %d candle diproses pada chunk ini | sisa catch-up %d | batch %d | total OHLC-only %d | gap %d | pending %d",
                                 processedThisRun, latestShiftRemaining, chunkBars,
                                 (int)g_cmlBackfilledBars, (int)g_cmlSkippedBars, g_cmlPendingCount);
   }
   else if(processedThisRun > 0)
   {
      g_cmlStatus = StringFormat("AKTIF 24/7 | %d candle diproses | backfill OHLC-only %d | total backfill %d | gap dilewati %d | pending %d | sample %d | resolved %d",
                                 processedThisRun, backfilledThisRun, (int)g_cmlBackfilledBars,
                                 (int)g_cmlSkippedBars, g_cmlPendingCount,
                                 (int)g_cmlCandidatesRecorded, (int)g_cmlOutcomesResolved);
      if(!latestFullContextSaved && InpCML_RecordMarketBars)
         g_cmlStatus += " | konteks candle terakhir belum tersimpan penuh";
      else if(!latestFullContextSaved)
         g_cmlStatus += " | market CSV OFF";
   }
   if(!g_cmlStorageHealthy)
      g_cmlStatus += (InpCML_BlockTradingOnStorageError
                      ? " | STORAGE ERROR - trading ditahan (fail-closed aktif)"
                      : " | STORAGE ERROR - trading tetap aktif; rekaman CML tertunda");
   GlobalVariablesFlush();
}

string BuildCMLReport(const bool html)
{
   string nl = "\n";
   string b1 = html ? "<b>" : "";
   string b2 = html ? "</b>" : "";
   string s = nl + "🧠 " + b1 + "CONTINUOUS MARKET LEARNING & SETUP RECORDER" + b2 + nl;
   s += StringFormat("Status: %s | Storage %s | Entry 24/7 | Market CSV %s | Setup shadow %s\n",
                     g_cmlStatus, g_cmlStorageHealthy ? "HEALTHY" : "ERROR/OFF",
                     InpCML_RecordMarketBars ? "ON" : "OFF",
                     (InpCML_RecordRawSetups && InpCML_ShadowTrackOutcomes) ? "ON" : "OFF");
   s += StringFormat("M5 structural bars recorded: %d | Raw setup candidates: %d | Resolved outcomes: %d\n",
                     (int)g_cmlBarsRecorded, (int)g_cmlCandidatesRecorded, (int)g_cmlOutcomesResolved);
   s += StringFormat("Backfill OHLC-only: %d | History gaps skipped: %d | Invalidated shadow samples: %d | Max catch-up: %d bars | Batch: %d\n",
                     (int)g_cmlBackfilledBars, (int)g_cmlSkippedBars,
                     (int)g_cmlGapInvalidatedSamples, InpCML_MaxBackfillBars, InpCML_BackfillChunkBars);
   s += StringFormat("Shadow all candidates: TP-first %d | SL-first %d | Ambiguous %d | Timeout %d | Pending %d | Dropped %d\n",
                     (int)g_cmlShadowWins, (int)g_cmlShadowLosses, (int)g_cmlShadowAmbiguous,
                     (int)g_cmlShadowTimeouts, g_cmlPendingCount, (int)g_cmlDroppedSamples);
   s += StringFormat("Rejected counterfactual TP/SL: %d/%d | eligible-only adaptation sample policy: ON\n",
                     (int)g_cmlRejectedShadowWins, (int)g_cmlRejectedShadowLosses);
   s += "Last closed M5 recorded: " + g_cmlLastBarText + "\n";
   s += "Last shadow outcome: " + CMLClean(g_cmlLastOutcome, 140) + "\n";
   s += "Learning: hanya outcome kandidat context-eligible yang memengaruhi risk multiplier; minimum " + IntegerToString(InpCML_MinSamplesForAdaptation) +
        " decisive TP/SL per setup+direction. Rejected shadow outcomes hanya diagnosis false-negative filter, tidak mengubah risiko otomatis.\n";
   s += "Engine: M1 primary + M5 structural fallback | M1 momentum " + (InpEnableM1MomentumEngine ? "ON" : "OFF") +
        " | M15 neutral band -" + DoubleToString(InpM15NeutralBand, 2) +
        " | ADX hard/normal " + DoubleToString(InpHardMinADX, 1) + "/" + DoubleToString(InpMinADX, 1) + "\n";
   s += "Adaptive volume floors: pullback " + DoubleToString(RequiredRelativeVolumeForSetup("PULLBACK EMA"), 2) +
        "x | sweep " + DoubleToString(RequiredRelativeVolumeForSetup("SWEEP REVERSAL"), 2) +
        "x | momentum " + DoubleToString(RequiredRelativeVolumeForSetup("MOMENTUM CONTINUATION"), 2) +
        "x | breakout impulse " + DoubleToString(RequiredRelativeVolumeForSetup("BREAKOUT", true), 2) +
        "x | retest " + DoubleToString(RequiredRelativeVolumeForSetup("BREAKOUT"), 2) + "x\n";
   s += "M15 tolerance: -" + DoubleToString(InpMaxM15CounterScore, 2) +
        " | soft-conflict risk factor " + DoubleToString(InpM15CounterRiskFactor, 2) +
        " | opposing zone " + DoubleToString(InpM15NoTradeZoneATR, 2) + " ATR\n";
   s += "CML market/shadow rows tetap berbasis candle M5. Evaluasi entry M1 direkam terpisah pada file M1 Market dan M1 Decisions.\n";
   s += "Adaptation is conservative rule-based risk scaling, not autonomous AI or a promise of profit.\n";
   s += "Shadow result uses OHLC M5; if TP and SL touch in one candle, label is AMBIGUOUS and excluded from win-rate.\n";
   s += "Data file (Market): " + g_cmlMarketFile + "\n";
   s += "Data file (Setups / M5 shadow): " + g_cmlSetupFile + "\n";
   if(InpM1RecorderEnable) s += "M1 Market: " + g_m1MarketFile + " | M1 Decisions: " + g_m1DecisionFile + "\n";
   if(!html)
   {
      StringReplace(s, "<b>", "");
      StringReplace(s, "</b>", "");
   }
   return s;
}

string CMLBuildReliabilitySummary()
{
   string s = "";
   for(int code = 1; code <= 8; ++code)
   {
      long buyN = CMLSetupStat(code, 1, "W") + CMLSetupStat(code, 1, "L");
      long sellN = CMLSetupStat(code, -1, "W") + CMLSetupStat(code, -1, "L");
      long buyRejected = CMLSetupStat(code, 1, "RW") + CMLSetupStat(code, 1, "RL");
      long sellRejected = CMLSetupStat(code, -1, "RW") + CMLSetupStat(code, -1, "RL");
      if(buyN > 0 || buyRejected > 0) s += CMLSetupReliabilityText(code, 1) + "\n";
      if(sellN > 0 || sellRejected > 0) s += CMLSetupReliabilityText(code, -1) + "\n";
   }
   if(s == "") s = "Belum ada minimal satu hasil TP-first/SL-first yang valid.\n";
   return s;
}

//+------------------------------------------------------------------+
//| ENTRY                                                            |
//+------------------------------------------------------------------+
int Gate()
{
   if(!g_ready) { g_status = "Data timeframe belum lengkap"; return R_FILTER; }
   if(!InpEnableTrading) { g_status = "Trading dimatikan di Inputs"; return R_LIMIT; }
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) ||
      !MQLInfoInteger(MQL_TRADE_ALLOWED) ||
      !AccountInfoInteger(ACCOUNT_TRADE_ALLOWED))
   { g_status = "Tombol Algo Trading MT5 masih OFF"; return R_LIMIT; }
   if(InpCML_Enable && InpCML_BlockTradingOnStorageError &&
      (!g_cmlOperational || !g_cmlStorageHealthy))
   { g_status = "Entry ditahan: CML storage fail-closed diaktifkan dan recorder belum sehat"; return R_LIMIT; }

   bool foreign = false;
   int mine = MyPositions(foreign);
   if(mine >= InpMaxPositions) { g_status = "Posisi EA ini masih terbuka"; return R_LIMIT; }
   int accountSymbolPositions = AccountSymbolPositionCount();
   int accountSymbolPending = InpCountPendingOrdersForSymbolCap ? AccountSymbolPendingOrderCount() : 0;
   int accountSymbolSlotsUsed = accountSymbolPositions + accountSymbolPending;
   if(InpAccountMaxSymbolPositions > 0 && accountSymbolSlotsUsed >= InpAccountMaxSymbolPositions)
   {
      g_status = StringFormat("Proteksi akun: %d posisi + %d pending %s lintas Magic (batas slot %d)",
                              accountSymbolPositions, accountSymbolPending, sym,
                              InpAccountMaxSymbolPositions);
      return R_LIMIT;
   }
   if(foreign && AccountInfoInteger(ACCOUNT_MARGIN_MODE) != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
   { g_status = "Akun netting: ada posisi lain di simbol ini"; return R_LIMIT; }
   if(InpORBEnable && InpORBPauseScalperNetting &&
      AccountInfoInteger(ACCOUNT_MARGIN_MODE) != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING && ORBHasPendingOrders())
   { g_status = "ORB OCO pending aktif: scalping dijeda pada akun netting untuk mencegah benturan posisi"; return R_LIMIT; }

   RefreshNews(false);
   if(InpNewsFilter && !g_newsAvailable && InpNewsFailClosed && !MQLInfoInteger(MQL_TESTER))
   { g_status = "Entry ditahan: feed kalender berita tidak tersedia"; return R_LIMIT; }
   if(NewsBlocked()) { g_status = "Jeda berita " + InpNewsCurrency + ": " + g_newsActiveEvents; return R_LIMIT; }
   if(InpNewsFilter && g_newsCooldownUntil > TimeCurrent())
   {
      g_status = StringFormat("Post-news cooldown: %d detik tersisa",
                              (int)(g_newsCooldownUntil - TimeCurrent()));
      return R_LIMIT;
   }

   // Statistik harian dipakai hanya untuk cooldown dan laporan; tidak ada batas jumlah trade/loss harian.
   DayStats st;
   GetDayStats(st);
   if(st.lastExit > 0 && TimeCurrent() - st.lastExit < InpCooldownSec) { g_status = "Cooldown singkat setelah posisi ditutup"; return R_LIMIT; }

   return R_ENTRY;
}

int Execute(int dir, const string setup, double extreme, const MqlTick &tick)
{
   bool m1Execution = (StringFind(setup, "M1 ") == 0);
   double atr = m1Execution ? g_tf[0].atr : g_tf[1].atr;
   double targetATR = m1Execution ? MathMax(g_tf[0].atr, g_tf[1].atr * 0.60) : g_tf[1].atr;
   if(atr <= 0.0 || targetATR <= 0.0 || g_tf[1].atr <= 0.0)
   { g_status = "ATR signal/M5 tidak valid"; return R_RISK; }
   g_executionStage = "EXECUTION_CHECKS";

   bool countertrend = (dir * g_tf[3].score < -InpMaxH1CounterScore);
   bool m1StructuralTrigger = (m1Execution &&
      (StringFind(setup, "SWEEP") >= 0 || StringFind(setup, "PULLBACK") >= 0 ||
       StringFind(setup, "BREAKOUT") >= 0 || g_entryM1Transition));
   if(countertrend && InpCountertrendStructuralOnly &&
      setup != "PULLBACK EMA" && setup != "BREAKOUT" &&
      setup != "BREAKOUT CONTINUATION" && setup != "SWEEP REVERSAL" &&
      setup != "SWEEP EARLY" && !m1StructuralTrigger)
   {
      g_status = "Countertrend hanya menerima setup struktural atau M1 transition yang terkonfirmasi";
      return R_BIAS;
   }

   bool m15SoftCounter = (dir * g_tf[2].score < -InpM15NeutralBand);
   // M5 CML shadow horizon is not reused to scale M1 setups. M1 outcomes are
   // kept in the M1 recorder and real-trade journal until an M1-specific shadow
   // horizon has been resolved from M1 bars.
   double cmlSetupFactor = m1Execution ? 1.0 : CMLSetupRiskMultiplier(setup, dir);
   double m15RiskFactor = m15SoftCounter ? InpM15CounterRiskFactor : 1.0;
   double h1RiskFactor = countertrend ? InpCountertrendRiskFactor : 1.0;
   double adxRiskFactor = (g_adx < InpMinADX && g_adx >= InpHardMinADX &&
                           (m1Execution || StringFind(setup, "MOMENTUM") >= 0 ||
                            StringFind(setup, "BREAKOUT CONTINUATION") >= 0))
                          ? InpLowADXRiskFactor : 1.0;
   double transitionRiskFactor = (m1Execution && g_entryM1Transition)
                                 ? Limit(InpM1TransitionRiskFactor, 0.10, 1.0) : 1.0;
   // Coordinate discounts: take the strongest single discount instead of
   // multiplying every moderate penalty into an unusably small lot budget.
   double riskFactor = MathMin(h1RiskFactor,
                       MathMin(m15RiskFactor,
                       MathMin(cmlSetupFactor, MathMin(adxRiskFactor, transitionRiskFactor))));
   double effectiveRiskBudget = MaxRiskUSD() * riskFactor;
   double spread = tick.ask - tick.bid;
   double point = SymbolInfoDouble(sym, SYMBOL_POINT);
   double tickSize = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
   if(spread <= 0.0 || point <= 0.0 || tickSize <= 0.0)
   { g_status = "Quote/spesifikasi simbol tidak valid"; return R_SPREAD; }

   double dynamicSpreadLimit = (g_dynamicSpreadLimit > 0.0 ? g_dynamicSpreadLimit : InpMaxSpread);
   if(spread > InpMaxSpread || spread > dynamicSpreadLimit)
   {
      g_status = StringFormat("Spread %.2f di atas batas absolut/dinamis %.2f/%.2f | median %.2f | model 24/7 (tanpa filter hari)",
                              spread, InpMaxSpread, dynamicSpreadLimit, g_spreadMedian);
      return R_SPREAD;
   }
   if(SetupDisabled(setup)) { g_status = "Setup dimatikan evaluasi: " + setup; return R_FILTER; }

   double entry = (dir > 0) ? tick.ask : tick.bid;
   ENUM_ORDER_TYPE type = (dir > 0) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   double swing = dir * (entry - extreme) + 0.15 * atr;
   double floorDist = MathMax(atr,
                     MathMax(spread * InpMinSLSpread,
                     StopsDist() + spread + 5.0 * tickSize));
   // M5 structural setups retain their M5 ATR/structure stop. M1 timing setups
   // use M1 volatility plus a smaller M5 floor; emergency broker hard floor
   // remains the configured 1.8x multiple of this virtual stop.
   double structuralATRStop = m1Execution
      ? MathMax(atr * InpM1MomentumSLATR, g_tf[1].atr * InpM1MomentumM5SLFloorATR)
      : MathMax(atr * InpSLATR, g_tf[1].atr * InpSLM5ATR);
   double slDist = MathMax(floorDist, MathMax(structuralATRStop, swing));
   double virtualSL = NormPrice(entry - dir * slDist);
   bool hybridFloor = (InpStealthSL && InpHybridHardFloorEnable);
   double hardFloorMultiplier = hybridFloor ? MathMax(1.0, InpHardFloorMultiplier) : 1.0;
   double hardFloorDist = slDist * hardFloorMultiplier;
   double hardFloorSL = NormPrice(entry - dir * hardFloorDist);
   double riskStop = hardFloorSL;

   double stopProfitAtBase = 0.0;
   if(!OrderCalcProfit(type, sym, InpLot, entry, riskStop, stopProfitAtBase))
   { g_status = "OrderCalcProfit gagal menghitung risiko hard floor"; return R_RISK; }

   double oneLotValuePerDollar = ValuePerDollarForVolume(entry, 1.0);
   if(oneLotValuePerDollar <= 0.0)
   { g_status = "Gagal menghitung nilai harga per 1 lot"; return R_RISK; }

   // Size volume against the emergency hard-floor loss. OrderCalcProfit from
   // executable entry quote to hard-floor price already includes the spread
   // through the entry-side price. Add commission and slippage once only.
   double baseRiskPerLot = MathMax(0.0, -stopProfitAtBase) / InpLot +
                           InpCommissionPerLotUSD;
   double availableRisk = effectiveRiskBudget - InpSlipReserveUSD;
   if(baseRiskPerLot <= 0.0 || availableRisk <= 0.0)
   { g_status = "Batas risiko tidak cukup untuk biaya/slippage minimum"; return R_RISK; }

   double requestedLot = InpLot;
   double vstep = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
   double vmin = SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN);
   double vmax = SymbolInfoDouble(sym, SYMBOL_VOLUME_MAX);
   if(vstep <= 0.0 || vmin <= 0.0 || vmax < vmin)
   { g_status = "Spesifikasi volume broker tidak valid"; return R_RISK; }

   // Risk factor scales the USD risk budget first. The normalized minimum
   // broker lot is accepted only after its full hard-floor loss plus costs
   // is independently proven to fit that reduced budget below.
   double desiredLot = requestedLot;
   if(InpAutoAdjustLotToRisk)
   {
      double maxRiskLot = availableRisk / baseRiskPerLot;
      desiredLot = MathMin(desiredLot, maxRiskLot);
   }
   desiredLot = MathMin(desiredLot, vmax);
   desiredLot = MathFloor((desiredLot + vstep * 1e-9) / vstep) * vstep;
   desiredLot = NormalizeDouble(desiredLot, 8);
   if(desiredLot < vmin)
   {
      double minLotProfit = 0.0;
      if(!OrderCalcProfit(type, sym, vmin, entry, riskStop, minLotProfit))
      {
         g_status = "Gagal menghitung risiko hard floor minimum lot broker";
         return R_RISK;
      }
      double minLotRisk = MathMax(0.0, -minLotProfit) +
                          InpCommissionPerLotUSD * vmin + InpSlipReserveUSD;
      if(minLotRisk > effectiveRiskBudget + 1e-8)
      {
         double riskShortfall = minLotRisk - effectiveRiskBudget;
         double normalBudget = MaxRiskUSD();
         g_executionStage = "MIN_LOT_RISK_REJECTED";
         g_status = StringFormat(
            "MIN_LOT_RISK_REJECTED | broker min %.4f lot | loss to hard-floor %.3f + commission %.3f + slippage reserve %.3f = required %.3f %s | hard-floor distance %.2f | virtual SL distance %.2f | normal budget %.3f x factor %.2f = %.3f %s | shortfall %.3f %s | equity %.2f %s",
            vmin, MathMax(0.0, -minLotProfit), InpCommissionPerLotUSD * vmin,
            InpSlipReserveUSD, minLotRisk, MoneyUnit(), hardFloorDist, slDist,
            normalBudget, riskFactor, effectiveRiskBudget, MoneyUnit(),
            riskShortfall, MoneyUnit(), AccountInfoDouble(ACCOUNT_EQUITY), MoneyUnit());
         CMLRecordExecutionAudit("MIN_LOT_RISK_REJECTED", g_status, tick, dir, setup);
         return R_RISK;
      }
      desiredLot = vmin;
   }
   g_lot = desiredLot;

   double vpu = ValuePerDollar(entry);
   if(vpu <= 0.0) { g_status = "Gagal hitung nilai kontrak"; return R_RISK; }
   double executionCost = CostUSDForVolume(g_lot);
   // Spread is validated via absolute, dynamic and spread/TP gates. Because
   // entry uses Ask/Bid and target/stop are measured from that executable side,
   // do not deduct its cash equivalent a second time.
   double spreadEquivalent = spread * vpu; // diagnostic only; not added to risk/TP costs
   double totalEntryCost = executionCost;

   double costRequiredNet = totalEntryCost / InpMaxCostToTPPct;
   if(costRequiredNet > TPMaxUSD())
   {
      g_status = StringFormat("Biaya %.3f %s terlalu tinggi: butuh TP bersih %.3f %s agar biaya <= %.0f%%, batas TP %.3f %s",
                              totalEntryCost, MoneyUnit(), costRequiredNet, MoneyUnit(),
                              100.0 * InpMaxCostToTPPct, TPMaxUSD(), MoneyUnit());
      return R_SPREAD;
   }

   double hardFloorProfit = 0.0;
   if(!OrderCalcProfit(type, sym, g_lot, entry, riskStop, hardFloorProfit))
   { g_status = "Gagal verifikasi ulang risiko hard floor"; return R_RISK; }
   double risk = MathMax(0.0, -hardFloorProfit) + totalEntryCost;
   if(risk > effectiveRiskBudget + 1e-8)
   {
      g_status = StringFormat("Risiko sampai hard floor %.3f %s melewati budget mode %.3f %s",
                              risk, MoneyUnit(), effectiveRiskBudget, MoneyUnit());
      return R_RISK;
   }

   double accountSymbolRiskLimit = AccountSymbolRiskLimitUSD();
   if(accountSymbolRiskLimit > 0.0)
   {
      double openRisk = 0.0;
      string openRiskReason = "";
      if(!AccountSymbolOpenRisk(openRisk, openRiskReason))
      {
         g_status = "Proteksi risiko akun: " + openRiskReason;
         return R_RISK;
      }
      if(openRisk + risk > accountSymbolRiskLimit + 1e-8)
      {
         g_status = StringFormat("ACCOUNT_SYMBOL_RISK_REJECTED | posisi+pending %.3f + risiko order baru %.3f > batas %.3f %s | sisa budget %.3f %s",
                                 openRisk, risk, accountSymbolRiskLimit, MoneyUnit(),
                                 MathMax(0.0, accountSymbolRiskLimit - openRisk), MoneyUnit());
         g_executionStage = "ACCOUNT_SYMBOL_RISK_REJECTED";
         CMLRecordExecutionAudit("ACCOUNT_SYMBOL_RISK_REJECTED", g_status, tick, dir, setup);
         return R_RISK;
      }
   }

   double minimumRequiredNet = MathMax(TPMinUSD(),
                               MathMax(risk * InpMinRR, costRequiredNet));
   if(minimumRequiredNet > TPMaxUSD())
   { g_status = "Reward/risk + biaya berdasarkan hard floor tidak cukup dalam batas TP maksimum"; return R_RISK; }

   double atrNetPotential = targetATR * InpTPATR * vpu - totalEntryCost;
   double tpNet = MathMax(minimumRequiredNet, MathMin(atrNetPotential, TPMaxUSD()));
   tpNet = MathMax(tpNet, costRequiredNet);
   if(tpNet > TPMaxUSD())
   {
      g_status = StringFormat("TP bersih yang dibutuhkan %.3f %s melebihi batas maksimum %.3f %s",
                              tpNet, MoneyUnit(), TPMaxUSD(), MoneyUnit());
      return R_RISK;
   }

   double tpDist = (tpNet + totalEntryCost) / vpu;
   bool adaptiveTarget = false;
   // If a nearby M15 swing blocks the preferred target, place the target just
   // before that obstacle only when net target, cost ceiling and minimum RR
   // remain satisfied. Otherwise reject; never silently weaken the minimum.
   double room = (dir > 0) ? g_tf[2].swingHi - entry : entry - g_tf[2].swingLo;
   if(setup != "SPIKE PULLBACK" && room > 0.0 && room < tpDist)
   {
      double obstacleBuffer = MathMax(g_tf[2].atr * InpTargetObstacleBufferATR,
                                      spread + tickSize);
      double safeRoom = room - obstacleBuffer;
      double achievableNet = safeRoom * vpu - totalEntryCost;
      if(safeRoom <= 0.0 || achievableNet + 1e-8 < minimumRequiredNet ||
         achievableNet + 1e-8 < risk * InpMinRR)
      {
         g_status = StringFormat("Ruang M15 %.2f tidak cukup: target adaptif bersih %.3f %s < minimum %.3f %s (RR %.2f)",
                                 room, achievableNet, MoneyUnit(), minimumRequiredNet, MoneyUnit(), InpMinRR);
         return R_FILTER;
      }
      tpDist = safeRoom;
      tpNet = achievableNet;
      adaptiveTarget = true;
   }
   if(tpDist > targetATR * InpMaxTPATR)
   { g_status = "Pasar terlalu sepi untuk capai TP setelah biaya"; return R_RISK; }
   if(spread > tpDist * InpMaxSpreadToTP)
   { g_status = StringFormat("Spread %.2f > %.0f%% jarak TP %.2f", spread, 100.0 * InpMaxSpreadToTP, tpDist); return R_SPREAD; }
   if(tpDist <= StopsDist() + spread + tickSize)
   { g_status = "Jarak TP di bawah minimum eksekusi broker"; return R_RISK; }

   string zoneReason = "";
   if(IsInsideM15OpposingZone(dir, entry, zoneReason))
   { g_status = zoneReason; return R_FILTER; }

   double tp = NormPrice(entry + dir * tpDist);
   double margin = 0.0;
   if(!OrderCalcMargin(type, sym, g_lot, entry, margin) ||
      margin * 1.2 > AccountInfoDouble(ACCOUNT_MARGIN_FREE))
   {
      g_status = StringFormat("Margin tidak cukup: butuh %.2f %s, tersedia %.2f %s",
                              margin * 1.2, MoneyUnit(),
                              AccountInfoDouble(ACCOUNT_MARGIN_FREE), MoneyUnit());
      return R_RISK;
   }

   // Hybrid mode: the tighter virtual SL remains the primary EA-managed exit;
   // a wider broker-side hard SL is the emergency floor if terminal/VPS is offline.
   double brokerSL = 0.0;
   if(!InpStealthSL) brokerSL = virtualSL;
   else if(hybridFloor) brokerSL = hardFloorSL;

   g_executionStage = "EXECUTION_ELIGIBLE";
   CMLRecordExecutionAudit("EXECUTION_ELIGIBLE",
                           StringFormat("%s %s lot %.4f | risk %.3f %s | budget %.3f %s | hard floor %s | TP %s",
                                        dir > 0 ? "BUY" : "SELL", setup, g_lot, risk, MoneyUnit(),
                                        effectiveRiskBudget, MoneyUnit(), Px(hardFloorSL), Px(tp)),
                           tick, dir, setup);
   g_executionStage = "ORDER_SENT";
   CMLRecordExecutionAudit("ORDER_SENT", StringFormat("%s %s lot %.4f", dir > 0 ? "BUY" : "SELL", setup, g_lot),
                           tick, dir, setup);
   bool ok = (dir > 0) ? trade.Buy(g_lot, sym, 0.0, brokerSL, tp, "SC556 " + setup)
                       : trade.Sell(g_lot, sym, 0.0, brokerSL, tp, "SC556 " + setup);
   uint rc = trade.ResultRetcode();
   if(!ok || (rc != TRADE_RETCODE_DONE && rc != TRADE_RETCODE_DONE_PARTIAL && rc != TRADE_RETCODE_PLACED))
   {
      g_executionStage = "ORDER_REJECTED";
      g_status = StringFormat("ORDER_REJECTED | %s (%u)", trade.ResultRetcodeDescription(), rc);
      CMLRecordExecutionAudit("ORDER_REJECTED", g_status, tick, dir, setup);
      Print(g_status);
      return R_FILTER;
   }
   g_executionStage = (rc == TRADE_RETCODE_PLACED) ? "ORDER_PLACED" : "SERVER_CONFIRMED";
   CMLRecordExecutionAudit(g_executionStage,
                           StringFormat("retcode=%u | deal=%I64u | order=%I64u | price=%s",
                                        rc, trade.ResultDeal(), trade.ResultOrder(), Px(trade.ResultPrice())),
                           tick, dir, setup);

   double actualFill = trade.ResultPrice();
   if(actualFill <= 0.0) actualFill = entry;
   g_lastEntryVirtualSL = false;
   if(InpStealthSL && !ProtectNewPosition(dir, virtualSL, hardFloorSL, tp, actualFill, setup))
   {
      g_executionStage = "SERVER_CONFIRMED_PROTECTION_FAILED";
      return R_RISK;
   }

   if(setup == "BREAKOUT")
   {
      g_breakoutDir = 0;
      g_breakoutLevel = 0.0;
      g_breakoutConfirmedAt = 0;
   }

   string side = (dir > 0) ? "BUY" : "SELL";
   MqlTick eventTick = tick;
   SymbolInfoTick(sym, eventTick);
   g_status = "ENTRY " + side + " " + setup;
   Queue(StringFormat(
      "%s <b>ENTRY %s</b> | %s\n"
      "━━━━━━━━━━━━━━\n"
      "<pre>"
      "Signal TF       : %s\n"
      "Setup           : %s\n"
      "Fill            : %s\n"
      "Bid / Ask       : %s / %s\n"
      "Virtual SL      : %s  (risiko dihitung sampai hard floor %.3f %s)\n"
      "Hard floor      : %s | multiplier %.2fx\n"
      "TP              : %s  (target bersih %.3f %s)\n"
      "Target placement: %s\n"
      "SL visibility   : %s\n"
      "Lot             : %.3f\n"
      "Spread          : %.3f (filter spread/TP aktif; ekuivalen %.3f %s, tidak dihitung dua kali)\n"
      "Komisi+slip     : %.3f %s\n"
      "Total biaya tunai: %.3f %s\n"
      "Bias M5/M15     : %d/100 | M5 %.2f | M15 %.2f | H1 %.2f\n"
      "Relative volume : %.2fx\n"
      "Mode            : %s\n"
      "M1 transition   : %s\n"
      "Risk budget     : %.3f %s\n"
      "ATR M5          : %.2f | ATR M1 diagnostic: %.2f\n"
      "Tick confirm    : %d detik\n"
      "Spread mode     : %s\n"
      "Calendar-day factor: x%.2f (fixed; no day filter)"
      "</pre>",
      dir > 0 ? "🟢" : "🔴", side, sym, m1Execution ? "M1 closed candle + M5/M15/H1 context" : "M5 structural fallback",
      setup, Px(actualFill),
      Px(eventTick.bid), Px(eventTick.ask), Px(virtualSL), risk, MoneyUnit(),
      Px(hardFloorSL), hardFloorMultiplier, Px(tp), tpNet, MoneyUnit(),
      adaptiveTarget ? "ADAPTIVE BEFORE M15 SWING" : "STANDARD TP",
      hybridFloor ? "VIRTUAL PRIMARY + BROKER HARD FLOOR" : (InpStealthSL ? "VIRTUAL ONLY (terminal must stay online)" : "HARD BROKER SL"),
      g_lot, eventTick.ask - eventTick.bid, spreadEquivalent, MoneyUnit(),
      executionCost, MoneyUnit(), totalEntryCost, MoneyUnit(),
      g_bias, g_tf[1].score, g_tf[2].score, g_tf[3].score,
      g_signalRelativeVolume, StringFormat("%s | unified risk x%.2f (H1 %.2f / M15 %.2f / CML %.2f / ADX+transition %.2f)",
                                             countertrend ? "COUNTERTREND" : "NORMAL / TREND CONTINUATION",
                                             riskFactor, h1RiskFactor, m15RiskFactor, cmlSetupFactor,
                                             MathMin(adxRiskFactor, transitionRiskFactor)),
      g_entryM1Transition ? "CONFIRMED / DISCOUNTED" : "NO",
      effectiveRiskBudget, MoneyUnit(), atr, g_tf[0].atr, InpTickConfirmSec,
      SpreadModeDescription(), 1.0));

   return R_ENTRY;
}

int EvaluateDirection(const int dir, const MqlTick &tick, const MqlRates &r[], string &reason)
{
   reason = "";
   g_entryM1Transition = false;
   g_entryM1Primary = false;
   g_lastSelectedSetup = "NONE";
   g_lastSelectedDirection = 0;
   if(dir == 0 || !g_tf[0].valid || !g_tf[1].valid || !g_tf[2].valid || !g_tf[3].valid)
   {
      reason = "Data M1/M5/M15/H1 atau arah belum valid";
      g_status = reason;
      return R_FILTER;
   }

   int fastBias = CalculateFastBias();
   g_fastBias = fastBias;
   g_signalRelativeVolume = 1.0;

   string setup = "";
   bool hasSetup = false;
   bool m1Signal = false;
   bool m1VolumeAvailable = false;
   MqlRates m1Rates[];
   double m1RelativeVolume = 1.0;
   ArraySetAsSeries(m1Rates, true);

   // Primary route: a completed M1 setup gets first evaluation. Missing
   // relative-volume history is logged as unavailable, not treated as zero.
   if(InpM1PrimaryEngineEnable && CopyRates(sym, PERIOD_M1, 1, 8, m1Rates) >= 5 &&
      FindM1PrimarySetup(dir, m1Rates, setup, m1RelativeVolume, m1VolumeAvailable))
   {
      hasSetup = true;
      m1Signal = true;
      g_entryM1Primary = true;
      g_signalRelativeVolume = m1RelativeVolume;
   }

   // Structural M5 route is retained as a fallback. It is not a mandatory
   // confirmation for a valid M1 setup and still uses closed M5 candles.
   if(!hasSetup && !g_m1RefreshOnly && g_m5FallbackAvailable)
   {
      bool breakoutReady = BreakoutRetestReady(dir, r, tick);
      bool breakoutPending = (g_breakoutDir == dir && g_breakoutConfirmedAt > 0);
      if(breakoutPending && !breakoutReady)
      {
         reason = "Breakout A M5 menunggu retest; pemicu M1 tidak ditemukan pada candle ini";
         g_status = reason;
         return R_SETUP;
      }
      if(breakoutReady)
      {
         setup = "BREAKOUT";
         hasSetup = true;
      }
      else
         hasSetup = FindSetup(dir, r, setup);
   }

   if(!hasSetup)
   {
      reason = g_m5FallbackAvailable
         ? "Belum ada pola M1 yang cukup; M5 struktural juga belum memberi setup"
         : "Belum ada pola M1; jendela fallback struktural M5 untuk candle ini sudah digunakan";
      g_status = reason;
      return R_SETUP;
   }

   g_lastSelectedSetup = setup;
   g_lastSelectedDirection = dir;
   double alignedM5 = dir * g_tf[1].score;
   if(m1Signal)
   {
      if(alignedM5 < InpM1MinM5ContextScore)
      {
         string transitionReason = "";
         if(!M1TransitionContextAllowed(dir, m1Rates, m1RelativeVolume, transitionReason))
         {
            reason = StringFormat("M1 signal ditahan oleh konflik M5: searah %.2f, normal minimum %.2f | %s",
                                  alignedM5, InpM1MinM5ContextScore, transitionReason);
            g_status = reason;
            return R_BIAS;
         }
         g_entryM1Transition = true;
         reason = transitionReason;
      }
   }
   else if(alignedM5 < InpMinM5DirectionalScore)
   {
      reason = StringFormat("Konteks struktural M5 belum cukup: skor searah %.2f, minimum %.2f",
                            alignedM5, InpMinM5DirectionalScore);
      g_status = reason;
      return R_BIAS;
   }

   bool m15SoftCounter = false;
   string m15ContextReason = "";
   if(!CheckM15DirectionalContext(dir, fastBias, m15SoftCounter, m15ContextReason))
   {
      reason = m15ContextReason;
      g_status = reason;
      return R_BIAS;
   }

   bool countertrend = false;
   string h1Reason = "";
   if(!CheckH1Context(dir, fastBias, countertrend, h1Reason))
   {
      reason = h1Reason;
      g_entryCountertrend = false;
      g_entryContext = h1Reason;
      g_status = h1Reason;
      return R_BIAS;
   }
   g_entryCountertrend = countertrend;
   g_entryContext = h1Reason + " | " + m15ContextReason +
                    (m1Signal ? " | M1 PRIMARY ENGINE" : " | M5 STRUCTURAL FALLBACK") +
                    (g_entryM1Transition ? " | M1 TRANSITION DISCOUNTED" : "");

   bool m1CountertrendAllowed = (m1Signal &&
      (StringFind(setup, "SWEEP") >= 0 || StringFind(setup, "PULLBACK") >= 0 ||
       StringFind(setup, "BREAKOUT") >= 0 || g_entryM1Transition));
   if(countertrend && InpCountertrendStructuralOnly &&
      setup != "PULLBACK EMA" && setup != "BREAKOUT" &&
      setup != "BREAKOUT CONTINUATION" && setup != "SWEEP REVERSAL" &&
      setup != "SWEEP EARLY" && !m1CountertrendAllowed)
   {
      reason = "H1 berlawanan: M1 momentum chase ditahan; tunggu pullback, sweep, breakout atau transition valid";
      g_status = reason;
      return R_BIAS;
   }

   // Volume is a quality factor for M1 rather than a universal hard gate.
   // A very low measured ratio still needs stronger body and price progress.
   MqlRates signalBar = m1Signal ? m1Rates[0] : r[0];
   double atr = m1Signal ? g_tf[0].atr : g_tf[1].atr;
   double signalRSI = m1Signal ? g_tf[0].rsi : g_tf[1].rsi;
   double signalEMASlow = m1Signal ? g_tf[0].emaS : g_tf[1].emaS;
   double maxEMADistance = m1Signal ? InpM1MomentumMaxEMADistATR : InpMaxEMADistATR;

   if(m1Signal)
   {
      if(InpRelativeVolumeFilter && m1VolumeAvailable &&
         m1RelativeVolume < InpM1PrimaryHardMinRelativeVolume)
      {
         double body = MathAbs(signalBar.close - signalBar.open);
         double range = signalBar.high - signalBar.low;
         double closeLocation = (dir > 0 && range > 0.0)
            ? (signalBar.close - signalBar.low) / range
            : ((range > 0.0) ? (signalBar.high - signalBar.close) / range : 0.0);
         bool strongPriceAction = (body >= 0.24 * atr && closeLocation >= 0.60);
         if(!strongPriceAction)
         {
            reason = StringFormat("Aktivitas M1 sangat rendah %.2fx; candle belum cukup kuat untuk menggantikannya",
                                  m1RelativeVolume);
            g_status = reason;
            return R_FILTER;
         }
      }
      g_signalRelativeVolume = m1VolumeAvailable ? m1RelativeVolume : 1.0;
   }
   else if(InpRelativeVolumeFilter)
   {
      double relativeVolume = 0.0;
      if(!GetRelativeTickVolumeM5(r[0], relativeVolume))
      {
         reason = "Relative tick-volume M5 belum cukup/valid; setup M5 fallback ditahan";
         g_status = reason;
         return R_FILTER;
      }
      g_signalRelativeVolume = relativeVolume;
      double minVolume = RequiredRelativeVolumeForSetup(setup, false);
      if(relativeVolume < minVolume)
      {
         reason = StringFormat("Tick-volume M5 %.2fx di bawah ambang adaptif %.2fx untuk %s",
                               relativeVolume, minVolume, setup);
         g_status = reason;
         return R_FILTER;
      }
   }

   if(atr <= 0.0)
   {
      reason = "ATR signal belum valid";
      g_status = reason;
      return R_FILTER;
   }
   if(signalBar.high - signalBar.low > InpSpikeATR * atr)
   {
      reason = StringFormat("Range candle %s ekstrem terhadap ATR", m1Signal ? "M1" : "M5");
      g_status = reason;
      return R_FILTER;
   }
   if((dir > 0 && signalRSI > InpRSIMax) ||
      (dir < 0 && signalRSI < 100.0 - InpRSIMax))
   {
      reason = StringFormat("RSI %s berada di area ekstrem %.0f", m1Signal ? "M1" : "M5", signalRSI);
      g_status = reason;
      return R_FILTER;
   }
   if(MathAbs(signalBar.close - signalEMASlow) > maxEMADistance * atr)
   {
      reason = StringFormat("Harga %s terlalu jauh dari EMA; anti-chase aktif", m1Signal ? "M1" : "M5");
      g_status = reason;
      return R_FILTER;
   }

   double signalBody = MathAbs(signalBar.close - signalBar.open);
   bool isSweepSetup = (StringFind(setup, "SWEEP") >= 0);
   bool isMomentumSetup = (StringFind(setup, "MOMENTUM") >= 0 ||
                           StringFind(setup, "BREAKOUT CONTINUATION") >= 0 ||
                           setup == "M1 BREAKOUT");
   bool lowAdxMomentumOK = ((isMomentumSetup || m1Signal) && g_adx >= InpHardMinADX &&
                            signalBody >= (m1Signal ? InpM1PrimaryMinBodyATR : InpM1MomentumStrongBodyATR) * atr &&
                            g_signalRelativeVolume >= (m1Signal ? InpM1PrimaryHardMinRelativeVolume : 0.85));
   if(g_adx < InpHardMinADX)
   {
      reason = StringFormat("ADX M5 %.1f di bawah hard minimum %.1f", g_adx, InpHardMinADX);
      g_status = reason;
      return R_FILTER;
   }
   if(!isSweepSetup && g_adx < InpMinADX && !lowAdxMomentumOK)
   {
      reason = StringFormat("ADX M5 %.1f di bawah normal %.1f; kualitas candle/volume belum cukup",
                            g_adx, InpMinADX);
      g_status = reason;
      return R_FILTER;
   }

   if(InpTickConfirmSec > 0)
   {
      double past = PriceAgo(tick.time_msc, InpTickConfirmSec);
      if(past <= 0.0)
      {
         reason = "Menunggu riwayat tick untuk konfirmasi singkat";
         g_status = reason;
         return R_TICK;
      }
      double minMove = MathMax(InpTickConfirmMinMovePoints * SymbolInfoDouble(sym, SYMBOL_POINT),
                               SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE));
      double confirmedMove = dir * (tick.bid - past);
      if(confirmedMove < minMove)
      {
         reason = StringFormat("Tick belum mengonfirmasi %s: gerak %.5f, minimum %.5f",
                               dir > 0 ? "BUY" : "SELL", confirmedMove, minMove);
         g_status = reason;
         return R_TICK;
      }
   }

   string zoneReason = "";
   double entryPrice = (dir > 0) ? tick.ask : tick.bid;
   if(IsInsideM15OpposingZone(dir, entryPrice, zoneReason))
   {
      reason = zoneReason;
      g_status = reason;
      return R_FILTER;
   }

   double extreme = 0.0;
   if(m1Signal)
   {
      int count = (int)MathMin(4, ArraySize(m1Rates));
      extreme = (dir > 0) ? m1Rates[0].low : m1Rates[0].high;
      for(int i = 1; i < count; ++i)
         extreme = (dir > 0) ? MathMin(extreme, m1Rates[i].low) : MathMax(extreme, m1Rates[i].high);
   }
   else
   {
      extreme = (dir > 0) ? r[0].low : r[0].high;
      for(int i = 1; i < 5; ++i)
         extreme = (dir > 0) ? MathMin(extreme, r[i].low) : MathMax(extreme, r[i].high);
      if(setup == "BREAKOUT")
         extreme = (dir > 0) ? MathMin(extreme, g_breakoutLevel) : MathMax(extreme, g_breakoutLevel);
   }

   g_executionStage = "CONTEXT_ELIGIBLE";
   CMLRecordExecutionAudit("CONTEXT_ELIGIBLE",
                           g_entryContext + " | setup=" + setup +
                           (g_entryM1Transition ? " | transition=YES" : " | transition=NO"),
                           tick, dir, setup);
   int result = Execute(dir, setup, extreme, tick);
   reason = g_status;
   return result;
}

int RejectionPriority(const int result)
{
   if(result == R_SPREAD) return 8;
   if(result == R_TICK)   return 7;
   if(result == R_RISK)   return 6;
   if(result == R_LIMIT)  return 5;
   if(result == R_FILTER) return 4;
   if(result == R_BIAS)   return 3;
   if(result == R_SETUP)  return 2;
   return 1;
}

int TryEntry(const MqlTick &tick)
{
   g_lastDualEvaluationTime = TimeCurrent();
   g_executionStage = "CONTEXT_OR_EXECUTION_REJECTED";
   int gate = Gate();
   if(gate != R_ENTRY)
   {
      g_lastBuyEvaluation = "Global gate: " + g_status;
      g_lastSellEvaluation = "Global gate: " + g_status;
      g_entryContext = "BUY dan SELL belum dievaluasi karena global gate menahan entry";
      return gate;
   }

   MqlRates r[];
   ArraySetAsSeries(r, true);
   if(CopyRates(sym, PERIOD_M5, 1, 10, r) != 10)
   {
      g_status = "Data candle M5 untuk konteks struktural belum siap";
      g_lastBuyEvaluation = g_status;
      g_lastSellEvaluation = g_status;
      g_entryContext = "BUY dan SELL belum dievaluasi: history konteks M5 belum lengkap";
      return R_FILTER;
   }

   RefreshBreakoutCandidate();
   int fastBias = CalculateFastBias();
   int firstDir = ResolveEntryDirection(fastBias);
   // Select the first evaluation direction from the latest completed M1 setup.
   // The complete M15/H1 and execution checks still run in EvaluateDirection.
   if(InpM1PrimaryEngineEnable && g_tf[0].valid)
   {
      MqlRates m1CandidateRates[];
      ArraySetAsSeries(m1CandidateRates, true);
      if(CopyRates(sym, PERIOD_M1, 1, 8, m1CandidateRates) >= 5)
      {
         string m1Name = "";
         double m1Volume = 1.0;
         bool m1VolumeAvailable = false;
         int m1Dir = 0;
         if(FindM1PrimarySetup(1, m1CandidateRates, m1Name, m1Volume, m1VolumeAvailable)) m1Dir = 1;
         else if(FindM1PrimarySetup(-1, m1CandidateRates, m1Name, m1Volume, m1VolumeAvailable)) m1Dir = -1;
         string transitionPriorityReason = "";
         bool normalM1Context = (m1Dir != 0 && m1Dir * g_tf[1].score >= InpM1MinM5ContextScore);
         bool transitionM1Context = (m1Dir != 0 && !normalM1Context &&
            M1TransitionContextAllowed(m1Dir, m1CandidateRates, m1Volume, transitionPriorityReason));
         if(m1Dir != 0 && (normalM1Context || transitionM1Context))
            firstDir = m1Dir;
      }
   }
   if(firstDir == 0)
   {
      if(MathAbs(fastBias) >= InpMinBias) firstDir = (fastBias > 0) ? 1 : -1;
      else if(MathAbs(g_tf[2].score) > 0.0001) firstDir = (g_tf[2].score > 0.0) ? 1 : -1;
      else if(MathAbs(g_tf[1].score) >= MathAbs(g_tf[3].score)) firstDir = (g_tf[1].score >= 0.0) ? 1 : -1;
      else firstDir = (g_tf[3].score >= 0.0) ? 1 : -1;
   }

   string firstReason = "", secondReason = "";
   int firstResult = EvaluateDirection(firstDir, tick, r, firstReason);
   if(firstDir > 0) g_lastBuyEvaluation = firstReason;
   else g_lastSellEvaluation = firstReason;
   if(firstResult == R_ENTRY)
   {
      if(firstDir > 0) g_lastSellEvaluation = "Tidak dievaluasi: BUY berhasil dieksekusi lebih dahulu";
      else g_lastBuyEvaluation = "Tidak dievaluasi: SELL berhasil dieksekusi lebih dahulu";
      g_entryContext = StringFormat("Arah %s lolos dan dieksekusi; arah lawan dihentikan untuk mencegah posisi ganda",
                                    firstDir > 0 ? "BUY" : "SELL");
      return R_ENTRY;
   }

   if(!InpEvaluateOppositeDirection)
   {
      if(firstDir > 0) g_lastSellEvaluation = "Dual-direction OFF; sisi lawan tidak dievaluasi";
      else g_lastBuyEvaluation = "Dual-direction OFF; sisi lawan tidak dievaluasi";
      g_status = firstReason;
      return firstResult;
   }

   // Evaluasi arah lawan secara independen. Semua filter MTF/H1, setup struktural,
   // konfirmasi tick, spread, biaya, margin, serta risiko tetap berlaku.
   int secondDir = -firstDir;
   int secondResult = EvaluateDirection(secondDir, tick, r, secondReason);
   if(secondDir > 0) g_lastBuyEvaluation = secondReason;
   else g_lastSellEvaluation = secondReason;
   if(secondResult == R_ENTRY) return R_ENTRY;

   int finalResult = (RejectionPriority(secondResult) > RejectionPriority(firstResult))
                     ? secondResult : firstResult;
   g_entryContext = StringFormat("SELL: %s | BUY: %s", g_lastSellEvaluation, g_lastBuyEvaluation);
   g_status = StringFormat("Dua arah dievaluasi | SELL: %s | BUY: %s",
                           g_lastSellEvaluation, g_lastBuyEvaluation);
   return finalResult;
}

// Spike: tidak mengejar candle, tunggu pullback 25-60% lalu pantulan
void CheckSpike(const MqlTick &tick)
{
   // M1 tick impulse hanya pemicu timing; tidak boleh menjadi setup entry mandiri.
   if(!InpSpikeMode || !g_ready || !g_tf[0].valid || g_tf[0].atr <= 0.0) return;
   long now = tick.time_msc;
   if(g_spDir == 0)
   {
      if(now < g_spBlock) return;
      double past = PriceAgo(now, InpSpikeSec);
      if(past <= 0.0 || MathAbs(tick.bid - past) < InpSpikeTrigATR * g_tf[0].atr) return;
      g_spDir = (tick.bid > past) ? 1 : -1;
      g_spBase = past;
      g_spPeak = tick.bid;
      g_spPull = tick.bid;
      g_spStart = now;
      Queue(StringFormat("⚡ <b>SPIKE TICK %s</b> gerak %.2f dalam %d detik. Ini hanya pemicu; menunggu struktur candle M5.",
                         g_spDir > 0 ? "NAIK" : "TURUN", MathAbs(tick.bid - past), InpSpikeSec));
      return;
   }

   if(g_spDir * (tick.bid - g_spPeak) > 0.0) { g_spPeak = tick.bid; g_spPull = tick.bid; return; }
   if(g_spDir * (tick.bid - g_spPull) < 0.0) g_spPull = tick.bid;

   double size = g_spDir * (g_spPeak - g_spBase);
   double depth = g_spDir * (g_spPeak - g_spPull);
   if(size <= 0.0 || depth > 0.60 * size || now - g_spStart > InpSpikeWaitSec * 1000)
   {
      g_spDir = 0;
      g_spBlock = now + 60000;
      return;
   }
   if(depth < 0.25 * size || g_spDir * (tick.bid - g_spPull) < 0.25 * depth) return;

   int gate = Gate();
   if(gate != R_ENTRY)
   {
      g_status = "Spike timing ditahan oleh gate: " + g_status;
      return;
   }

   // Struktur harus berasal dari candle M5 yang sudah tertutup.
   MqlRates m5[];
   ArraySetAsSeries(m5, true);
   if(CopyRates(sym, PERIOD_M5, 1, 10, m5) != 10)
   {
      g_status = "Spike ditolak: history M5 belum siap";
      return;
   }
   RefreshBreakoutCandidate();
   string m5Setup = "";
   bool breakoutReady = BreakoutRetestReady(g_spDir, m5, tick);
   bool breakoutPending = (g_breakoutDir == g_spDir && g_breakoutConfirmedAt > 0);
   bool structural = false;
   if(breakoutPending && !breakoutReady)
   {
      g_status = "Spike timing ditahan: breakout M5 masih menunggu retest M5";
      return;
   }
   if(breakoutReady)
   {
      structural = true;
      m5Setup = "BREAKOUT";
   }
   else
      structural = FindSetup(g_spDir, m5, m5Setup);

   if(!structural)
   {
      g_status = "Spike hanya pemicu tick; belum ada setup M5 terkonfirmasi";
      return;
   }

   int fastBias = CalculateFastBias();
   bool countertrend = false;
   string h1Reason = "";
   bool m15SoftCounter = false;
   string m15ContextReason = "";
   if(g_spDir * g_tf[1].score < InpMinM5DirectionalScore ||
      !CheckM15DirectionalContext(g_spDir, fastBias, m15SoftCounter, m15ContextReason) ||
      !CheckH1Context(g_spDir, fastBias, countertrend, h1Reason))
   {
      g_status = (h1Reason != "") ? "Spike ditolak: " + h1Reason :
                 "Spike ditolak: M5/M15 tidak mengonfirmasi arah";
      return;
   }
   if(countertrend)
   {
      g_status = "Spike countertrend ditolak; hanya mesin setup struktural utama yang boleh mengevaluasi countertrend";
      return;
   }

   double relativeVolume = 1.0;
   if(InpRelativeVolumeFilter &&
      (!GetRelativeTickVolumeM5(m5[0], relativeVolume) ||
       relativeVolume < RequiredRelativeVolumeForSetup(m5Setup, false)))
   {
      g_status = StringFormat("Spike ditolak: relative tick-volume M5 %.2fx belum mencukupi", relativeVolume);
      return;
   }
   if(g_spDir * g_bias < InpMinBias && g_spDir * fastBias < InpCountertrendMinFastBias)
   {
      g_status = "Spike ditolak: bias M5/M15 tidak cukup kuat";
      return;
   }

   if(InpTickConfirmSec > 0)
   {
      double past = PriceAgo(now, InpTickConfirmSec);
      if(past <= 0.0)
      { g_status = "Spike menunggu riwayat tick untuk konfirmasi"; return; }
      double minMove = MathMax(InpTickConfirmMinMovePoints * SymbolInfoDouble(sym, SYMBOL_POINT),
                               SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE));
      if(g_spDir * (tick.bid - past) < minMove)
      { g_status = "Spike ditolak: tick belum searah"; return; }
   }

   string zoneReason = "";
   double entry = (g_spDir > 0) ? tick.ask : tick.bid;
   if(IsInsideM15OpposingZone(g_spDir, entry, zoneReason))
   {
      g_status = "Spike ditolak: " + zoneReason;
      return;
   }

   g_entryCountertrend = false;
   g_fastBias = fastBias;
   g_entryContext = "Spike tick hanya timing; setup M5: " + m5Setup +
                    " | " + m15ContextReason;
   int result = Execute(g_spDir, m5Setup, g_spPull, tick);
   if(result == R_SPREAD || result == R_TICK) return;
   g_spDir = 0;
   g_spBlock = now + 60000;
}

// CTrade bool-return is not enough: confirm the server-side result code too.
bool CloseManagedPosition(const ulong ticket, const string reason)
{
   bool sent = trade.PositionClose(ticket, (ulong)InpDeviation);
   uint rc = trade.ResultRetcode();
   if(!sent || (rc != TRADE_RETCODE_DONE && rc != TRADE_RETCODE_DONE_PARTIAL))
   {
      PrintFormat("Gagal close posisi %I64u (%s): %s [%u]", ticket, reason,
                  trade.ResultRetcodeDescription(), rc);
      return false;
   }
   return true;
}

bool ModifyManagedPosition(const ulong ticket, const double sl, const double tp)
{
   bool sent = trade.PositionModify(ticket, sl, tp);
   uint rc = trade.ResultRetcode();
   if(!sent || (rc != TRADE_RETCODE_DONE && rc != TRADE_RETCODE_NO_CHANGES))
   {
      PrintFormat("Gagal modify posisi %I64u: %s [%u]", ticket,
                  trade.ResultRetcodeDescription(), rc);
      return false;
   }
   return true;
}

//+------------------------------------------------------------------+
//| MANAJEMEN POSISI                                                 |
//+------------------------------------------------------------------+
void ManagePositions(const MqlTick &tick)
{
   // No scheduled session/day/weekend flattening in 24/7 mode. News impact is the only
   // calendar-based forced flatten condition; broker-side hard floor remains active.
   bool flat = (InpCloseOnNews && NewsBlocked());
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i);
      if(tk == 0 || PositionGetString(POSITION_SYMBOL) != sym) continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;

      ulong positionId = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
      if(flat)
      {
         CloseManagedPosition(tk, "jeda pasar/berita");
         continue;
      }

      datetime openedAt = (datetime)PositionGetInteger(POSITION_TIME);
      int heldSeconds = (int)(TimeCurrent() - openedAt);
      int dir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? 1 : -1;
      double entry = PositionGetDouble(POSITION_PRICE_OPEN);
      double serverSL = PositionGetDouble(POSITION_SL);
      double tp = PositionGetDouble(POSITION_TP);
      double volume = PositionGetDouble(POSITION_VOLUME);
      if(entry <= 0.0 || volume <= 0.0) continue;

      double activeSL = serverSL;
      bool usingVirtualSL = false;
      if(InpStealthSL)
      {
         double storedSL = 0.0;
         if(LoadVirtualStop(positionId, storedSL))
         {
            activeSL = storedSL;
            usingVirtualSL = true;
            // If an old broker SL could not be removed during migration, retain the tighter level.
            if(serverSL > 0.0)
            {
               double saferSL = (dir > 0) ? MathMax(activeSL, serverSL) : MathMin(activeSL, serverSL);
               if(MathAbs(saferSL - activeSL) >= SymbolInfoDouble(sym, SYMBOL_POINT))
               {
                  if(SaveVirtualStop(positionId, saferSL)) activeSL = saferSL;
               }
            }
         }
         else if(serverSL > 0.0)
         {
            // Hard-SL fallback after a persistent-storage failure.
            activeSL = serverSL;
            usingVirtualSL = false;
         }
         else
         {
            string missing = StringFormat("Posisi #%I64u tidak memiliki state Virtual SL maupun hard SL. Menutup posisi.", tk);
            Print(missing);
            Queue("🚨 <b>PROTEKSI STEALTH SL</b>\n" + HtmlSafe(missing));
            CloseManagedPosition(tk, "missing virtual SL state");
            continue;
         }
      }

      // Virtual SL is checked against the executable side of the quote on every tick:
      // BUY closes at Bid, SELL closes at Ask. It is not protected while terminal is offline.
      if(activeSL > 0.0)
      {
         bool stopHit = (dir > 0) ? (tick.bid <= activeSL) : (tick.ask >= activeSL);
         if(stopHit)
         {
            if(CloseManagedPosition(tk, usingVirtualSL ? "virtual SL tersentuh" : "hard SL fallback tersentuh"))
            {
               if(InpStealthSLNotify)
                  Queue(StringFormat("🛑 <b>%s TERPICU</b> | %s\nTicket: %I64u\nLevel: %s\nBid/Ask: %s / %s\nEksekusi: market close; periksa slippage.",
                                     usingVirtualSL ? "VIRTUAL STOP LOSS" : "HARD STOP LOSS FALLBACK",
                                     dir > 0 ? "BUY" : "SELL", tk, Px(activeSL), Px(tick.bid), Px(tick.ask)));
            }
            continue;
         }
      }

      if(tp <= 0.0) continue;
      double price = (dir > 0) ? tick.bid : tick.ask;
      double tpDist = MathAbs(tp - entry);
      double move = dir * (price - entry);
      if(tpDist <= 0.0) continue;

      // Time-stop progres: bebaskan modal bila setelah waktu evaluasi trade belum bergerak cukup.
      if(InpProgressCheckMin > 0 && heldSeconds >= InpProgressCheckMin * 60 &&
         move < tpDist * InpMinProgressPct)
      {
         if(CloseManagedPosition(tk, "progres di bawah ambang"))
            PrintFormat("Time-stop progres: posisi %I64u ditutup; progres %.1f%% dari TP", tk,
                        100.0 * move / tpDist);
         continue;
      }

      if(InpMaxHoldMin > 0 && heldSeconds >= InpMaxHoldMin * 60)
      {
         CloseManagedPosition(tk, "batas waktu maksimum");
         continue;
      }

      if(move < tpDist * InpBEAt) continue;
      double vpu = ValuePerDollarForVolume(entry, volume);
      if(vpu <= 0.0) continue;
      double positionCost = CostUSDForVolume(volume);
      double newSL = entry + dir * (positionCost + 0.03) / vpu;
      if(move >= tpDist * InpTrailAt)
      {
         double trail = price - dir * tpDist * InpTrailGap;
         if(dir * (trail - newSL) > 0.0) newSL = trail;
      }
      newSL = NormPrice(newSL);

      double step = tpDist * 0.05;
      bool better = (activeSL <= 0.0) || (dir * (newSL - activeSL) > step);
      double minLegalDistance = usingVirtualSL ? SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE) : StopsDist();
      bool legal = dir * (price - newSL) > minLegalDistance;
      if(better && legal)
      {
         if(usingVirtualSL)
         {
            if(!SaveVirtualStop(positionId, newSL))
            {
               // If updating the virtual trail fails, preserve the old stop and warn; do not loosen it.
               PrintFormat("Gagal memperbarui trailing Virtual SL #%I64u; level sebelumnya tetap aktif", tk);
               if(InpStealthSLNotify)
                  Queue(StringFormat("⚠️ <b>VIRTUAL SL UPDATE GAGAL</b> | ticket %I64u. Level lama tetap dipertahankan.", tk));
            }
         }
         else
            ModifyManagedPosition(tk, newSL, tp);
      }
   }
}

//+------------------------------------------------------------------+
//| TELEGRAM                                                         |
//+------------------------------------------------------------------+
bool TgReady()
{
   return InpTgEnable && InpTgToken != "" && InpTgChatID != "" && !MQLInfoInteger(MQL_TESTER);
}

string UrlEncode(const string text)
{
   uchar b[];
   int n = StringToCharArray(text, b, 0, WHOLE_ARRAY, CP_UTF8) - 1;
   string out = "";
   for(int i = 0; i < n; i++)
   {
      uchar c = b[i];
      if((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') ||
         c == '-' || c == '_' || c == '.' || c == '~')
         out += CharToString(c);
      else
         out += StringFormat("%%%02X", c);
   }
   return out;
}

string HtmlSafe(string s)
{
   StringReplace(s, "&", "&amp;");
   StringReplace(s, "<", "&lt;");
   StringReplace(s, ">", "&gt;");
   return s;
}

void AddBytes(char &buf[], const string s)
{
   char tmp[];
   int n = StringToCharArray(s, tmp, 0, WHOLE_ARRAY, CP_UTF8) - 1;
   if(n > 0) ArrayCopy(buf, tmp, ArraySize(buf), 0, n);
}

bool TgPost(const string method, const string contentType, char &data[])
{
   char result[];
   string rh = "";
   ResetLastError();
   int http = WebRequest("POST", "https://api.telegram.org/bot" + InpTgToken + "/" + method,
                         "Content-Type: " + contentType + "\r\n", 5000, data, result, rh);
   if(http == 200) return true;
   PrintFormat("Telegram %s gagal: http=%d err=%d %s", method, http, GetLastError(),
               CharArrayToString(result, 0, WHOLE_ARRAY, CP_UTF8));
   return false;
}

bool TgText(const string html)
{
   if(!TgReady()) return false;
   char data[];
   AddBytes(data, "chat_id=" + UrlEncode(InpTgChatID) + "&parse_mode=HTML&text=" + UrlEncode(html));
   return TgPost("sendMessage", "application/x-www-form-urlencoded", data);
}

bool TgChart(const string caption)
{
   if(!TgReady() || !InpTgPhoto) return false;
   string file = "btc_chart.png";
   ChartRedraw();
   if(!ChartScreenShot(0, file, 1280, 720, ALIGN_RIGHT)) return false;
   int h = FileOpen(file, FILE_READ | FILE_BIN);
   if(h == INVALID_HANDLE) return false;
   char img[];
   FileReadArray(h, img);
   FileClose(h);
   if(ArraySize(img) == 0) return false;

   string b = "----SC5Boundary9271";
   char data[];
   AddBytes(data, "--" + b + "\r\nContent-Disposition: form-data; name=\"chat_id\"\r\n\r\n" + InpTgChatID + "\r\n");
   AddBytes(data, "--" + b + "\r\nContent-Disposition: form-data; name=\"caption\"\r\n\r\n" + caption + "\r\n");
   AddBytes(data, "--" + b + "\r\nContent-Disposition: form-data; name=\"photo\"; filename=\"chart.png\"\r\n" +
                  "Content-Type: image/png\r\n\r\n");
   ArrayCopy(data, img, ArraySize(data));
   AddBytes(data, "\r\n--" + b + "--\r\n");
   return TgPost("sendPhoto", "multipart/form-data; boundary=" + b, data);
}

// Pesan diantrekan dan dikirim dari OnTimer agar tidak menahan proses entry
void Queue(const string msg)
{
   if(!TgReady()) return;
   int n = ArraySize(g_queue);
   ArrayResize(g_queue, n + 1);
   g_queue[n] = msg;
}

//+------------------------------------------------------------------+
//| TRADE JOURNAL: complete-position lifetime statistics             |
//+------------------------------------------------------------------+
bool JournalPositionIsOpen(const long positionId)
{
   for(int i = PositionsTotal() - 1; i >= 0; --i)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if((long)PositionGetInteger(POSITION_IDENTIFIER) == positionId)
         return true;
   }
   return false;
}

void CalculateJournalStats(const long targetPositionId,
                           int &closedPositions,
                           int &wins,
                           int &losses,
                           int &breakeven,
                           double &accumulatedNet,
                           double &targetPositionNet,
                           bool &targetPositionFound)
{
   closedPositions = 0;
   wins = 0;
   losses = 0;
   breakeven = 0;
   accumulatedNet = 0.0;
   targetPositionNet = 0.0;
   targetPositionFound = false;

   if(!HistorySelect((datetime)0, TimeCurrent()))
      return;

   long positionIds[];
   double positionNets[];
   bool positionHasExit[];

   int dealCount = HistoryDealsTotal();
   for(int i = 0; i < dealCount; ++i)
   {
      ulong dealTicket = HistoryDealGetTicket(i);
      if(dealTicket == 0) continue;

      ENUM_DEAL_TYPE dealType = (ENUM_DEAL_TYPE)HistoryDealGetInteger(dealTicket, DEAL_TYPE);
      if(dealType != DEAL_TYPE_BUY && dealType != DEAL_TYPE_SELL)
         continue;

      if(!InpJournalAllAccount &&
         HistoryDealGetString(dealTicket, DEAL_SYMBOL) != sym)
         continue;

      long positionId = (long)HistoryDealGetInteger(dealTicket, DEAL_POSITION_ID);
      if(positionId <= 0) continue;

      ENUM_DEAL_ENTRY entryType = (ENUM_DEAL_ENTRY)HistoryDealGetInteger(dealTicket, DEAL_ENTRY);
      double net = HistoryDealGetDouble(dealTicket, DEAL_PROFIT) +
                   HistoryDealGetDouble(dealTicket, DEAL_SWAP) +
                   HistoryDealGetDouble(dealTicket, DEAL_COMMISSION) +
                   HistoryDealGetDouble(dealTicket, DEAL_FEE);

      int index = -1;
      for(int j = 0; j < ArraySize(positionIds); ++j)
      {
         if(positionIds[j] == positionId)
         {
            index = j;
            break;
         }
      }

      if(index < 0)
      {
         index = ArraySize(positionIds);
         ArrayResize(positionIds, index + 1);
         ArrayResize(positionNets, index + 1);
         ArrayResize(positionHasExit, index + 1);
         positionIds[index] = positionId;
         positionNets[index] = 0.0;
         positionHasExit[index] = false;
      }

      positionNets[index] += net;
      if(entryType == DEAL_ENTRY_OUT ||
         entryType == DEAL_ENTRY_OUT_BY ||
         entryType == DEAL_ENTRY_INOUT)
         positionHasExit[index] = true;
   }

   for(int k = 0; k < ArraySize(positionIds); ++k)
   {
      if(positionIds[k] == targetPositionId)
      {
         targetPositionNet = positionNets[k];
         targetPositionFound = true;
      }

      if(!positionHasExit[k] || JournalPositionIsOpen(positionIds[k]))
         continue;

      closedPositions++;
      accumulatedNet += positionNets[k];

      if(positionNets[k] > 0.0000001) wins++;
      else if(positionNets[k] < -0.0000001) losses++;
      else breakeven++;
   }
}

void RefreshJournalStats(const long targetPositionId,
                         double &targetPositionNet,
                         bool &targetPositionFound)
{
   CalculateJournalStats(targetPositionId,
                         g_journalClosedPositions,
                         g_journalWins,
                         g_journalLosses,
                         g_journalBreakeven,
                         g_journalAccumulatedNet,
                         targetPositionNet,
                         targetPositionFound);
}

double JournalWinRate()
{
   int decisive = g_journalWins + g_journalLosses;
   if(decisive <= 0) return 0.0;
   return 100.0 * (double)g_journalWins / (double)decisive;
}

string JournalDealAction(const ENUM_DEAL_TYPE dealType,
                         const ENUM_DEAL_ENTRY entryType)
{
   if(entryType == DEAL_ENTRY_IN)
      return (dealType == DEAL_TYPE_BUY ? "ENTRY BUY" : "ENTRY SELL");

   if(entryType == DEAL_ENTRY_OUT || entryType == DEAL_ENTRY_OUT_BY)
      return (dealType == DEAL_TYPE_SELL ? "CLOSE BUY" : "CLOSE SELL");

   if(entryType == DEAL_ENTRY_INOUT)
      return (dealType == DEAL_TYPE_BUY ? "REVERSAL TO BUY" : "REVERSAL TO SELL");

   return "TRADE DEAL";
}

// Determines the originating position magic, not merely the closing request magic.
// This keeps account-wide arrow closes from reclassifying manual positions as Scalper trades.
bool JournalGetOrigin(const long positionId,
                      const string fallbackSymbol,
                      const long fallbackMagic,
                      string &originSymbol,
                      long &originMagic)
{
   originSymbol = fallbackSymbol;
   originMagic = fallbackMagic;

   if(positionId <= 0 || !HistorySelectByPosition((ulong)positionId))
      return false;

   int n = HistoryDealsTotal();
   for(int i = 0; i < n; ++i)
   {
      ulong d = HistoryDealGetTicket(i);
      if(d == 0) continue;

      ENUM_DEAL_TYPE t = (ENUM_DEAL_TYPE)HistoryDealGetInteger(d, DEAL_TYPE);
      if(t != DEAL_TYPE_BUY && t != DEAL_TYPE_SELL) continue;

      ENUM_DEAL_ENTRY e = (ENUM_DEAL_ENTRY)HistoryDealGetInteger(d, DEAL_ENTRY);
      if(e == DEAL_ENTRY_IN || e == DEAL_ENTRY_INOUT)
      {
         originSymbol = HistoryDealGetString(d, DEAL_SYMBOL);
         originMagic = (long)HistoryDealGetInteger(d, DEAL_MAGIC);
         return true;
      }
   }
   return false;
}

string JournalFileForMagic(const long originMagic)
{
   if(!InpJournalSeparateMagicFiles)
      return InpJournalFileName;

   string filename = InpJournalFileName;
   int dot = -1;
   for(int i = StringLen(filename) - 1; i >= 0; --i)
   {
      if(StringGetCharacter(filename, i) == '.')
      {
         dot = i;
         break;
      }
   }
   string suffix = "_A" + StringFormat("%I64d", (long)AccountInfoInteger(ACCOUNT_LOGIN)) +
                   "_M" + StringFormat("%I64d", originMagic);
   if(dot > 0)
      return StringSubstr(filename, 0, dot) + suffix + StringSubstr(filename, dot);
   return filename + suffix;
}

string JournalDealGlobalKey(const ulong dealTicket)
{
   return "SC5J_" + StringFormat("%I64d", (long)AccountInfoInteger(ACCOUNT_LOGIN)) +
          "_" + StringFormat("%I64u", dealTicket);
}

bool AppendJournalCsv(const string dealTime,
                      const ulong dealTicket,
                      const ulong orderTicket,
                      const long positionId,
                      const string symbol,
                      const string action,
                      const double volume,
                      const double executionPrice,
                      const double bid,
                      const double ask,
                      const double profit,
                      const double swap,
                      const double commission,
                      const double fee,
                      const double dealNet,
                      const double positionNet,
                      const bool positionStillOpen,
                      const long originMagic,
                      const string dealComment)
{
   if(!InpJournalWriteCsv) return true;

   string journalFileName = JournalFileForMagic(originMagic);
   int file = FileOpen(journalFileName,
                       FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI |
                       FILE_SHARE_READ | FILE_SHARE_WRITE,
                       ';');
   if(file == INVALID_HANDLE)
   {
      PrintFormat("Trade journal: cannot open %s. Error=%d",
                  journalFileName, GetLastError());
      return false;
   }

   if(FileSize(file) == 0)
   {
      FileWrite(file,
                "Time", "DealTicket", "OrderTicket", "PositionID", "Symbol", "Action",
                "Volume", "ExecutionPrice", "BidAtEvent", "AskAtEvent",
                "Profit", "Swap", "Commission", "Fee", "DealNet",
                "PositionNetToDate", "PositionStillOpen",
                "ClosedPositions", "Wins", "Losses", "Breakeven",
                "WinRatePct", "AccumulatedClosedNet", "AccountCurrency",
                "AccountBalance", "AccountEquity", "Magic", "Comment");
   }

   int digits = (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
   FileSeek(file, 0, SEEK_END);
   FileWrite(file,
             dealTime,
             StringFormat("%I64u", dealTicket),
             StringFormat("%I64u", orderTicket),
             StringFormat("%I64d", positionId),
             symbol,
             action,
             DoubleToString(volume, 8),
             DoubleToString(executionPrice, digits),
             DoubleToString(bid, digits),
             DoubleToString(ask, digits),
             DoubleToString(profit, 2),
             DoubleToString(swap, 2),
             DoubleToString(commission, 2),
             DoubleToString(fee, 2),
             DoubleToString(dealNet, 2),
             DoubleToString(positionNet, 2),
             positionStillOpen ? "YES" : "NO",
             IntegerToString(g_journalClosedPositions),
             IntegerToString(g_journalWins),
             IntegerToString(g_journalLosses),
             IntegerToString(g_journalBreakeven),
             DoubleToString(JournalWinRate(), 2),
             DoubleToString(g_journalAccumulatedNet, 2),
             AccountInfoString(ACCOUNT_CURRENCY),
             DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE), 2),
             DoubleToString(AccountInfoDouble(ACCOUNT_EQUITY), 2),
             StringFormat("%I64d", originMagic),
             dealComment);

   FileFlush(file);
   FileClose(file);
   return true;
}

string BuildJournalTelegramMessage(const string dealTime,
                                   const ulong dealTicket,
                                   const ulong orderTicket,
                                   const long positionId,
                                   const string symbol,
                                   const string action,
                                   const double volume,
                                   const double executionPrice,
                                   const double bid,
                                   const double ask,
                                   const double dealNet,
                                   const bool isExit,
                                   const bool positionStillOpen,
                                   const double positionNet,
                                   const bool positionNetFound,
                                   const long originMagic)
{
   string currency = AccountInfoString(ACCOUNT_CURRENCY);
   int digits = (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);

   string message = "📒 <b>MT5 TRADE UPDATE</b>\n";
   message += "━━━━━━━━━━━━━━\n";
   message += "<pre>";
   message += "Action        : " + action + "\n";
   message += "Symbol        : " + symbol + "\n";
   message += "Volume        : " + DoubleToString(volume, 2) + " lot\n";
   message += "Execution     : " + DoubleToString(executionPrice, digits) + "\n";
   message += "Market Bid    : " + DoubleToString(bid, digits) + "\n";
   message += "Market Ask    : " + DoubleToString(ask, digits) + "\n";
   message += "Deal net P/L  : " + DoubleToString(dealNet, 2) + " " + currency + "\n";
   message += "Origin Magic  : " + StringFormat("%I64d", originMagic) + "\n";
   if(InpJournalWriteCsv)
      message += "CSV journal   : " + JournalFileForMagic(originMagic) + "\n";
   message += "Position ID   : " + StringFormat("%I64d", positionId) + "\n";
   message += "Deal ticket   : " + StringFormat("%I64u", dealTicket) + "\n";
   message += "Order ticket  : " + StringFormat("%I64u", orderTicket) + "\n";
   message += "Time          : " + dealTime + "\n";
   message += "</pre>";

   if(isExit)
   {
      if(positionStillOpen)
         message += "Status: <b>PARTIAL CLOSE / POSITION STILL OPEN</b>\n";
      else if(positionNetFound)
      {
         string outcome = "BREAKEVEN";
         if(positionNet > 0.0000001) outcome = "WIN";
         else if(positionNet < -0.0000001) outcome = "LOSS";
         message += "Final position result: <b>" + DoubleToString(positionNet, 2) +
                    " " + currency + " (" + outcome + ")</b>\n";
      }
   }

   message += "━━━━━━━━━━━━━━\n";
   message += "📊 <b>CUMULATIVE ACCOUNT STATISTICS</b>\n";
   message += "<pre>";
   message += "Closed positions : " + IntegerToString(g_journalClosedPositions) + "\n";
   message += "Wins             : " + IntegerToString(g_journalWins) + "\n";
   message += "Losses           : " + IntegerToString(g_journalLosses) + "\n";
   message += "Breakeven        : " + IntegerToString(g_journalBreakeven) + "\n";
   message += "Win rate         : " + DoubleToString(JournalWinRate(), 2) + "%\n";
   message += "Accumulated P/L  : " + DoubleToString(g_journalAccumulatedNet, 2) + " " + currency + "\n";
   message += "Balance          : " + DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE), 2) + " " + currency + "\n";
   message += "Equity           : " + DoubleToString(AccountInfoDouble(ACCOUNT_EQUITY), 2) + " " + currency;
   message += "</pre>";
   return message;
}

void ProcessJournalDeal(const ulong dealTicket)
{
   if(!InpJournalEnable || dealTicket == 0 || !HistoryDealSelect(dealTicket))
      return;

   ENUM_DEAL_TYPE dealType = (ENUM_DEAL_TYPE)HistoryDealGetInteger(dealTicket, DEAL_TYPE);
   if(dealType != DEAL_TYPE_BUY && dealType != DEAL_TYPE_SELL)
      return;

   string symbol = HistoryDealGetString(dealTicket, DEAL_SYMBOL);
   if(!InpJournalAllAccount && symbol != sym)
      return;

   ENUM_DEAL_ENTRY entryType = (ENUM_DEAL_ENTRY)HistoryDealGetInteger(dealTicket, DEAL_ENTRY);
   long positionId = (long)HistoryDealGetInteger(dealTicket, DEAL_POSITION_ID);
   ulong orderTicket = (ulong)HistoryDealGetInteger(dealTicket, DEAL_ORDER);
   datetime dealDateTime = (datetime)HistoryDealGetInteger(dealTicket, DEAL_TIME);
   string dealTime = TimeToString(dealDateTime, TIME_DATE | TIME_SECONDS);
   double volume = HistoryDealGetDouble(dealTicket, DEAL_VOLUME);
   double executionPrice = HistoryDealGetDouble(dealTicket, DEAL_PRICE);
   double profit = HistoryDealGetDouble(dealTicket, DEAL_PROFIT);
   double swap = HistoryDealGetDouble(dealTicket, DEAL_SWAP);
   double commission = HistoryDealGetDouble(dealTicket, DEAL_COMMISSION);
   double fee = HistoryDealGetDouble(dealTicket, DEAL_FEE);
   double dealNet = profit + swap + commission + fee;
   string action = JournalDealAction(dealType, entryType);
   long dealMagic = (long)HistoryDealGetInteger(dealTicket, DEAL_MAGIC);
   string dealComment = HistoryDealGetString(dealTicket, DEAL_COMMENT);

   MqlTick tick;
   double bid = 0.0, ask = 0.0;
   if(SymbolInfoTick(symbol, tick))
   {
      bid = tick.bid;
      ask = tick.ask;
   }

   string dedupeKey = JournalDealGlobalKey(dealTicket);
   if(GlobalVariableCheck(dedupeKey))
      return; // Multiple EA instances can receive the same account deal event.

   bool isExit = (entryType == DEAL_ENTRY_OUT ||
                  entryType == DEAL_ENTRY_OUT_BY ||
                  entryType == DEAL_ENTRY_INOUT);
   bool positionStillOpen = (positionId > 0 && JournalPositionIsOpen(positionId));
   double positionNet = 0.0;
   bool positionNetFound = false;
   RefreshJournalStats(positionId, positionNet, positionNetFound);

   // Use the opening deal's Magic, not a possible closing-request Magic, for file separation.
   string originSymbol = symbol;
   long originMagic = dealMagic;
   JournalGetOrigin(positionId, symbol, dealMagic,
                    originSymbol, originMagic);
   bool csvOK = AppendJournalCsv(dealTime, dealTicket, orderTicket, positionId,
                                 symbol, action, volume, executionPrice, bid, ask,
                                 profit, swap, commission, fee, dealNet,
                                 positionNet, positionStillOpen, originMagic, dealComment);
   if(InpJournalWriteCsv && !csvOK)
      PrintFormat("Journal deal %I64u belum berhasil disimpan ke CSV", dealTicket);

   // Tandai deal hanya setelah penulisan berhasil (atau CSV memang dimatikan).
   // Jika file sedang terkunci/gagal dibuka, instance lain masih boleh mencoba ulang.
   if(!InpJournalWriteCsv || csvOK)
      GlobalVariableSet(dedupeKey, (double)TimeCurrent());

   // Existing Scalper entries and Arrow Key entries already send a tailored
   // Telegram message. Suppress only those duplicates; log all deals to CSV.
   bool managedByThisEA = (originSymbol == sym && originMagic == InpMagic);

   if(InpJournalTelegram && !managedByThisEA)
   {
      string message = BuildJournalTelegramMessage(dealTime, dealTicket,
                                                    orderTicket, positionId,
                                                    symbol, action, volume,
                                                    executionPrice, bid, ask,
                                                    dealNet, isExit,
                                                    positionStillOpen,
                                                    positionNet, positionNetFound,
                                                    originMagic);
      Queue(message);
   }

   PrintFormat("Journal: %s %s vol=%.2f dealNet=%.2f %s | closed=%d winRate=%.2f%%",
               action, symbol, volume, dealNet,
               AccountInfoString(ACCOUNT_CURRENCY),
               g_journalClosedPositions, JournalWinRate());
}

//+------------------------------------------------------------------+
//| MARKET MICROSTRUCTURE / DERIVATIVES ANALYTICS                    |
//| Semua modul di bawah hanya untuk informasi, tidak mengubah entry. |
//+------------------------------------------------------------------+
double BookVolume(const MqlBookInfo &item)
{
   if(item.volume_real > 0.0) return item.volume_real;
   return (double)item.volume;
}

void UpdateDOMAnalytics()
{
   g_domAvailable = false;
   g_domBidVol = 0.0; g_domAskVol = 0.0; g_domImbalance = 0.0;
   g_domBidWallPrice = 0.0; g_domBidWallVol = 0.0;
   g_domAskWallPrice = 0.0; g_domAskWallVol = 0.0;

   if(!g_bookSubscribed)
   {
      g_domStatus = "DOM/L2 tidak disediakan broker untuk simbol ini";
      return;
   }

   MqlBookInfo book[];
   if(!MarketBookGet(sym, book) || ArraySize(book) == 0)
   {
      g_domStatus = "DOM/L2 belum tersedia dari feed broker";
      return;
   }

   int bids = 0, asks = 0;
   int maxLevels = (int)Limit((double)InpDomLevels, 1.0, 50.0);
   for(int i = 0; i < ArraySize(book); i++)
   {
      double vol = BookVolume(book[i]);
      if(vol <= 0.0) continue;

      if(book[i].type == BOOK_TYPE_BUY && bids < maxLevels)
      {
         g_domBidVol += vol;
         bids++;
         if(vol > g_domBidWallVol)
         {
            g_domBidWallVol = vol;
            g_domBidWallPrice = book[i].price;
         }
      }
      else if(book[i].type == BOOK_TYPE_SELL && asks < maxLevels)
      {
         g_domAskVol += vol;
         asks++;
         if(vol > g_domAskWallVol)
         {
            g_domAskWallVol = vol;
            g_domAskWallPrice = book[i].price;
         }
      }
   }

   double total = g_domBidVol + g_domAskVol;
   if(total <= 0.0)
   {
      g_domStatus = "DOM aktif tetapi level bid/ask kosong";
      return;
   }
   g_domImbalance = 100.0 * (g_domBidVol - g_domAskVol) / total;
   g_domAvailable = true;
   g_domStatus = StringFormat("Snapshot %d level/sisi | Bid %.2f vs Ask %.2f | Imbalance %+.1f%% (bukan heatmap historis)",
                               maxLevels, g_domBidVol, g_domAskVol, g_domImbalance);
}

void UpdateFlowAndProfileAnalytics()
{
   int lookback = (int)Limit((double)InpAnalyticsLookbackM1, 20.0, 240.0);
   MqlRates rates[];
   ArraySetAsSeries(rates, true);
   int copied = CopyRates(sym, PERIOD_M1, 1, lookback, rates); // hanya candle M1 yang sudah selesai
   if(copied < 10)
   {
      g_flowDelta = 0.0; g_flowCvd = 0.0; g_flowDeltaPct = 0.0;
      g_tapeBuyVol = 0.0; g_tapeSellVol = 0.0; g_tapeTrades = 0;
      g_realTapeAvailable = false;
      g_vpoc = 0.0; g_vah = 0.0; g_val = 0.0; g_profileTickVolume = 0.0;
      g_trapSignal = "Belum cukup candle untuk deteksi trapped";
      g_flowStatus = "History M1 belum cukup";
      g_profileStatus = "History M1 belum cukup";
      return;
   }

   double hi = rates[0].high, lo = rates[0].low;
   double delta = 0.0, totalTickVol = 0.0;
   for(int i = 0; i < copied; i++)
   {
      hi = MathMax(hi, rates[i].high);
      lo = MathMin(lo, rates[i].low);
      double v = (double)rates[i].tick_volume;
      totalTickVol += v;
      if(rates[i].close > rates[i].open) delta += v;
      else if(rates[i].close < rates[i].open) delta -= v;
   }
   g_flowDelta = delta;
   g_flowCvd = delta; // rolling CVD proxy, bukan CVD exchange dari transaksi sesungguhnya
   g_flowDeltaPct = totalTickVol > 0.0 ? 100.0 * delta / totalTickVol : 0.0;

   // Footprint proxy: tick volume M1 diberi arah menurut warna candle.
   // Pada CFD OTC, tick_volume bukan executed volume exchange.
   g_tapeBuyVol = 0.0; g_tapeSellVol = 0.0; g_tapeTrades = 0;
   g_realTapeAvailable = false;
   MqlRates closedM5[];
   ArraySetAsSeries(closedM5, true);
   if(CopyRates(sym, PERIOD_M5, 1, 1, closedM5) == 1)
   {
      MqlTick ticks[];
      ulong fromMsc = (ulong)closedM5[0].time * 1000;
      ulong toMsc = (ulong)(closedM5[0].time + 300) * 1000 - 1;
      int tickCount = CopyTicksRange(sym, ticks, COPY_TICKS_ALL, fromMsc, toMsc);
      if(tickCount > 0)
      {
         for(int k = 0; k < tickCount; k++)
         {
            bool buyTick = ((ticks[k].flags & TICK_FLAG_BUY) == TICK_FLAG_BUY);
            bool sellTick = ((ticks[k].flags & TICK_FLAG_SELL) == TICK_FLAG_SELL);
            if(!buyTick && !sellTick) continue;
            double v = ticks[k].volume_real > 0.0 ? ticks[k].volume_real : (double)ticks[k].volume;
            if(v <= 0.0) continue;
            if(buyTick && !sellTick) g_tapeBuyVol += v;
            else if(sellTick && !buyTick) g_tapeSellVol += v;
            g_tapeTrades++;
         }
      }
   }
   g_realTapeAvailable = (g_tapeTrades > 0 && (g_tapeBuyVol + g_tapeSellVol) > 0.0);

   // Deteksi indikatif trapped buyers/sellers: failed breakout atau delta-proxy
   // berlawanan dengan arah penutupan candle terbaru.
   double priorHigh = rates[1].high, priorLow = rates[1].low;
   int scan = (int)MathMin(copied - 1, 20);
   for(int j = 2; j <= scan; j++)
   {
      priorHigh = MathMax(priorHigh, rates[j].high);
      priorLow = MathMin(priorLow, rates[j].low);
   }
   if(rates[0].high > priorHigh && rates[0].close < priorHigh)
      g_trapSignal = "Potensi trapped buyers: breakout high gagal ditutup di atas level";
   else if(rates[0].low < priorLow && rates[0].close > priorLow)
      g_trapSignal = "Potensi trapped sellers: breakdown low gagal ditutup di bawah level";
   else if((delta > 0.0 && rates[0].close < rates[0].open) ||
           (delta < 0.0 && rates[0].close > rates[0].open))
      g_trapSignal = "Ada indikasi absorption/delta berlawanan candle; perlu konfirmasi";
   else
      g_trapSignal = "Belum ada pola trapped yang cukup jelas";

   if(g_realTapeAvailable)
      g_flowStatus = StringFormat("Time&Sales nyata tersedia untuk candle M5 terakhir: Buy %.2f / Sell %.2f (%d tick trade)",
                                  g_tapeBuyVol, g_tapeSellVol, g_tapeTrades);
   else
      g_flowStatus = "Time&Sales executed volume tidak tersedia; Delta/CVD memakai proxy tick-volume candle";

   // Volume profile sederhana dari tick_volume candle M1 (bukan exchange volume).
   const int bins = 24;
   double profile[24];
   ArrayInitialize(profile, 0.0);
   double span = hi - lo;
   if(span <= 0.0) span = SymbolInfoDouble(sym, SYMBOL_POINT);
   for(int n = 0; n < copied; n++)
   {
      double typical = (rates[n].high + rates[n].low + rates[n].close) / 3.0;
      int idx = (int)MathFloor((typical - lo) / span * bins);
      idx = (int)Limit((double)idx, 0.0, (double)(bins - 1));
      profile[idx] += (double)rates[n].tick_volume;
   }
   int poc = 0;
   for(int b = 1; b < bins; b++) if(profile[b] > profile[poc]) poc = b;
   double profTotal = 0.0;
   for(int b = 0; b < bins; b++) profTotal += profile[b];
   int lowBin = poc, highBin = poc;
   double covered = profile[poc], target = profTotal * 0.70;
   while(covered < target && (lowBin > 0 || highBin < bins - 1))
   {
      double leftVol = lowBin > 0 ? profile[lowBin - 1] : -1.0;
      double rightVol = highBin < bins - 1 ? profile[highBin + 1] : -1.0;
      if(rightVol > leftVol && highBin < bins - 1)
      {
         highBin++;
         covered += profile[highBin];
      }
      else if(lowBin > 0)
      {
         lowBin--;
         covered += profile[lowBin];
      }
      else break;
   }
   double step = span / bins;
   g_vpoc = lo + (poc + 0.5) * step;
   g_val = lo + lowBin * step;
   g_vah = lo + (highBin + 1) * step;
   g_profileTickVolume = profTotal;
   g_profileStatus = StringFormat("VPOC %s | VAH %s | VAL %s | tick-volume %.0f (%d candle M1)",
                                  Px(g_vpoc), Px(g_vah), Px(g_val), g_profileTickVolume, copied);
}

void UpdateLiquidationScenarios()
{
   MqlTick tick;
   if(!SymbolInfoTick(sym, tick) || tick.bid <= 0.0 || tick.ask <= tick.bid) return;
   double basis = g_vpoc > 0.0 ? g_vpoc : (tick.bid + tick.ask) * 0.5;
   double mm = Limit(InpLiqMaintMarginPct, 0.0, 5.0) / 100.0;
   // Estimasi matematis posisi hipotetis yang masuk di VPOC; bukan liquidation feed/OI.
   g_liqLong10  = basis * (1.0 - 1.0 / 10.0 + mm);
   g_liqLong20  = basis * (1.0 - 1.0 / 20.0 + mm);
   g_liqLong50  = basis * (1.0 - 1.0 / 50.0 + mm);
   g_liqShort10 = basis * (1.0 + 1.0 / 10.0 - mm);
   g_liqShort20 = basis * (1.0 + 1.0 / 20.0 - mm);
   g_liqShort50 = basis * (1.0 + 1.0 / 50.0 - mm);
}

void UpdateMarketAnalytics()
{
   UpdateDOMAnalytics();
   UpdateFlowAndProfileAnalytics();
   UpdateLiquidationScenarios();
   // BTCUSDm adalah CFD; feed MT5 ini tidak memuat options chain/IV/OI/dealer gamma.
   g_gammaStatus = "N/A untuk feed BTCUSDm: CFD MT5 tidak menyediakan options chain, IV, OI options atau dealer positioning";
}

string BuildMarketAnalytics(const bool html)
{
   string nl = "\n";
   string b1 = html ? "<b>" : "";
   string b2 = html ? "</b>" : "";
   string s = nl + "🧭 " + b1 + "LEVEL 2 / ORDER BOOK" + b2 + nl;
   if(g_domAvailable)
   {
      s += StringFormat("Bid %.2f | Ask %.2f | Imbalance %+.1f%%\n", g_domBidVol, g_domAskVol, g_domImbalance);
      s += StringFormat("Wall bid %s (%.2f) | Wall ask %s (%.2f)\n",
                        g_domBidWallPrice > 0.0 ? Px(g_domBidWallPrice) : "-", g_domBidWallVol,
                        g_domAskWallPrice > 0.0 ? Px(g_domAskWallPrice) : "-", g_domAskWallVol);
   }
   else s += g_domStatus + "\n";
   s += "Catatan: snapshot resting order dapat berubah/ditarik; spoofing, pulling dan iceberg tidak dapat dipastikan dari snapshot.\n";

   s += nl + "📊 " + b1 + "FOOTPRINT / DELTA / CVD" + b2 + nl;
   s += StringFormat("Delta proxy %+.0f | CVD rolling %+.0f | Delta %.1f%%\n",
                     g_flowDelta, g_flowCvd, g_flowDeltaPct);
   s += g_flowStatus + "\n";
   if(g_realTapeAvailable)
      s += StringFormat("Time&Sales: Buy %.2f / Sell %.2f | %d trade ticks\n",
                        g_tapeBuyVol, g_tapeSellVol, g_tapeTrades);
   s += "Jejak: " + g_trapSignal + "\n";

   s += nl + "📚 " + b1 + "VOLUME PROFILE" + b2 + nl;
   s += g_profileStatus + "\n";

   s += nl + "🌡️ " + b1 + "LIQUIDATION MAP (SIMULASI)" + b2 + nl;
   if(g_liqLong20 > 0.0)
   {
      s += StringFormat("Basis VPOC %.2f | asumsi entry=VPOC, MM %.2f%%\n",
                        g_vpoc, Limit(InpLiqMaintMarginPct, 0.0, 5.0));
      s += StringFormat("Long liq 10x/20x/50x: %s / %s / %s\n",
                        Px(g_liqLong10), Px(g_liqLong20), Px(g_liqLong50));
      s += StringFormat("Short liq 10x/20x/50x: %s / %s / %s\n",
                        Px(g_liqShort10), Px(g_liqShort20), Px(g_liqShort50));
   }
   else s += "Belum ada harga dasar untuk simulasi.\n";
   s += "Bukan data liquidation exchange: OI, entry rata-rata dan leverage aktual tidak tersedia.\n";

   s += nl + "🧮 " + b1 + "OPTIONS GAMMA / DEALER POSITIONING" + b2 + nl;
   s += g_gammaStatus + "\n";
   s += "\n<i>Analitik ini informasional. Delta/profile adalah proxy tick-volume; skenario likuidasi bukan data margin mentah.</i>";
   if(!html)
   {
      StringReplace(s, "<i>", "");
      StringReplace(s, "</i>", "");
      StringReplace(s, "<b>", "");
      StringReplace(s, "</b>", "");
   }
   return s;
}

//+------------------------------------------------------------------+
//| NARASI MARKET OTOMATIS                                           |
//| Mengubah indikator yang sudah dihitung EA menjadi bahasa analis.  |
//| Fungsi ini hanya untuk informasi; tidak memengaruhi entry/exit.   |
//+------------------------------------------------------------------+
string GenerateMarketNarrative()
{
   string narrative = "";
   MqlTick tick;
   MqlRates closedM5[];
   ArraySetAsSeries(closedM5, true);

   bool hasPrice = (SymbolInfoTick(sym, tick) && tick.bid > 0.0 && tick.ask > tick.bid);
   bool hasM5 = (CopyRates(sym, PERIOD_M5, 1, 1, closedM5) == 1);
   double currentPrice = hasPrice ? (tick.bid + tick.ask) * 0.5 : 0.0;
   double point = SymbolInfoDouble(sym, SYMBOL_POINT);

   // 1. Anomali Delta Proxy terhadap perubahan harga sejak close M5.
   if(hasPrice && hasM5)
   {
      if(currentPrice > closedM5[0].close && g_flowDelta < 0.0)
      {
         narrative += "WASPADA BULL TRAP: Harga naik namun Delta negatif (tekanan jual agresif masih mendominasi, rawan banting balik)";
      }
      else if(currentPrice < closedM5[0].close && g_flowDelta > 0.0)
      {
         narrative += "WASPADA BEAR TRAP: Harga turun namun Delta positif (ada indikasi penyerapan/absorption beli di bawah)";
      }
   }

   // 2. Posisi harga terhadap Value Area dari Volume Profile.
   if(hasPrice && g_vah > 0.0 && g_val > 0.0 && g_vah >= g_val)
   {
      if(currentPrice > g_vah)
      {
         if(narrative != "") narrative += " | ";
         narrative += "Harga menembus ke atas Value Area (Bullish Breakout), berpotensi menguji Resisten M15";
      }
      else if(currentPrice < g_val)
      {
         if(narrative != "") narrative += " | ";
         narrative += "Harga berada di bawah Value Area (Bearish Breakdown), area VAL dan VPOC kini menjadi tahanan atas";
      }
      else if(currentPrice >= g_val && currentPrice <= g_vah)
      {
         if(narrative != "") narrative += " | ";
         narrative += "Harga terjepit di dalam Value Area (Konsolidasi/Choppy), hindari entry di tengah rentang";
      }
   }

   // 3. Pergeseran RSI dan keselarasan momentum multi-timeframe.
   if(g_tf[3].valid && g_tf[0].valid && g_tf[3].rsi > 75.0 && g_tf[0].rsi < 35.0)
   {
      if(narrative != "") narrative += " | ";
      narrative += "Tren besar H1 sangat kuat (Overbought), namun momentum M5 sedang jenuh jual (Oversold) — potensi koreksi untuk dipantau, bukan sinyal entry otomatis";
   }

   if(g_tf[0].valid && g_tf[1].valid && g_tf[2].valid && g_tf[3].valid)
   {
      if(g_tf[0].score > 0.0 && g_tf[1].score > 0.0 &&
         g_tf[2].score > 0.0 && g_tf[3].score > 0.0)
      {
         if(narrative != "") narrative += " | ";
         narrative += "SINYAL KUAT: Seluruh timeframe intraday (M5-H1) selaras NAIK";
      }
      else if((g_tf[0].score > 0.0 && g_tf[1].score > 0.0 &&
               g_tf[2].score < 0.0 && g_tf[3].score < 0.0) ||
              (g_tf[0].score < 0.0 && g_tf[1].score < 0.0 &&
               g_tf[2].score > 0.0 && g_tf[3].score > 0.0))
      {
         if(narrative != "") narrative += " | ";
         narrative += "PASAR TARIK-MENARIK: Timeframe kecil sedang koreksi melawan tren utama H1";
      }
   }

   // 4. Candle M5 bearish tanpa ekor atas (toleransi setengah point).
   if(hasM5 && point > 0.0 &&
      MathAbs(closedM5[0].open - closedM5[0].high) <= point * 0.5 &&
      closedM5[0].close < closedM5[0].open)
   {
      if(narrative != "") narrative += " | ";
      narrative += "Candle M5 ditutup tanpa ekor atas (tekanan jual penuh sejak pembukaan candle)";
   }

   if(narrative == "")
      narrative = "Belum ada konfluensi khusus dari Delta, Value Area, RSI, momentum multi-timeframe, atau pola Marubozu pada data yang tersedia.";

   return narrative;
}

string Outlook(string title, int score, double base, double price, double lo, double hi)
{
   double k = MathAbs(score) / 100.0;
   string s = StringFormat("\n%s <b>%s: %s</b>  (kekuatan %d/100)\n",
                           DirIcon(score), title, DirText(score), (int)MathAbs(score));
   double a = base * 0.30, z = base * (0.60 + 0.60 * k);
   if(score >= InpMinBias)
      s += StringFormat("   Estimasi naik $%.2f - $%.2f\n   Area %s - %s\n   Batal jika turun tembus %s\n",
                        a, z, Px(price + a), Px(price + z), Px(MathMin(lo, price - base * 0.5)));
   else if(score <= -InpMinBias)
      s += StringFormat("   Estimasi turun $%.2f - $%.2f\n   Area %s - %s\n   Batal jika naik tembus %s\n",
                        a, z, Px(price - z), Px(price - a), Px(MathMax(hi, price + base * 0.5)));
   else
      s += StringFormat("   Belum ada arah. Rentang %s - %s\n   Condong %s\n",
                        Px(price - base * 0.6), Px(price + base * 0.6),
                        score > 0 ? "naik (lemah)" : (score < 0 ? "turun (lemah)" : "netral"));
   return s;
}

string BuildReport()
{
   MqlTick tick;
   ZeroMemory(tick);
   SymbolInfoTick(sym, tick);
   double price = (tick.bid + tick.ask) * 0.5;
   MqlRates lastM5[];
   ArraySetAsSeries(lastM5, true);
   bool hasM5 = (CopyRates(sym, PERIOD_M5, 1, 1, lastM5) == 1);

   string s = "🧠 <b>BTCUSDm | CONTINUOUS INTELLIGENCE v5.56</b>\n";
   s += "🕒 " + TimeToString(ToLocal(TimeCurrent()), TIME_DATE|TIME_MINUTES) +
        " | Label sesi: " + Session() + " (informasi saja)\n";
   s += StringFormat("💰 Harga %s | Bid %s | Ask %s | Spread %.2f USD\n",
                     Px(price), Px(tick.bid), Px(tick.ask), tick.ask - tick.bid);
   s += "⚙️ <b>MODE OPERASI</b>\n24/7: tidak ada filter jam, hari, weekend, atau sesi. Entry dibatasi oleh news high-impact USD, kesehatan recorder, quote/broker, struktur, spread/biaya, margin dan risiko.\n";
   if(hasM5)
      s += StringFormat("🕯 M5 CLOSED %s | O %s H %s L %s C %s | TV %I64u\n",
                        TimeToString(ToLocal(lastM5[0].time + 300), TIME_DATE|TIME_MINUTES),
                        Px(lastM5[0].open), Px(lastM5[0].high), Px(lastM5[0].low),
                        Px(lastM5[0].close), lastM5[0].tick_volume);

   s += "\n📈 <b>MARKET CONTEXT</b>\n<pre>TF   DIR     SCORE   RSI     ATR\n";
   for(int i = 0; i < TF_N; ++i)
   {
      if(!g_tf[i].valid) continue;
      int score = (int)MathRound(g_tf[i].score * 100.0);
      string direction = (score >= InpMinBias) ? "UP" : ((score <= -InpMinBias) ? "DOWN" : "FLAT");
      s += StringFormat("%-4s %-6s %+4d %6.1f %8.2f\n", g_tf[i].name, direction,
                        score, g_tf[i].rsi, g_tf[i].atr);
   }
   s += "</pre>";
   s += StringFormat("Fast bias M5/M15: %d/100 | ADX M5 %.1f | Rel.TickVol %.2fx\n",
                     g_fastBias, g_adx, g_signalRelativeVolume);
   s += StringFormat("Support M15 %s | Resistance M15 %s\n",
                     Px(g_tf[2].swingLo), Px(g_tf[2].swingHi));

   s += "\n🧭 <b>DUAL DIRECTION SETUP EVALUATION</b>\n";
   s += "Waktu evaluasi terakhir: " + (g_lastDualEvaluationTime > 0 ? TimeToString(ToLocal(g_lastDualEvaluationTime), TIME_DATE|TIME_SECONDS) : "Belum ada siklus evaluasi") + "\n";
   s += "🔴 SELL: " + HtmlSafe(g_lastSellEvaluation) + "\n";
   s += "🟢 BUY : " + HtmlSafe(g_lastBuyEvaluation) + "\n";
   s += "Context: " + HtmlSafe(g_entryContext) + "\n";

   s += "\n📰 <b>NEWS IMPACT GATE</b>\n";
   s += "Calendar: " + HtmlSafe(g_newsStatus) + "\n";
   s += "Entry block: " + (g_newsBlocked ? "ACTIVE - " : "OFF - ") + HtmlSafe(g_newsActiveEvents) + "\n";
   s += "Next high-impact USD: " + HtmlSafe(g_newsNextEvent) + "\n";
   s += "Last release context: " + HtmlSafe(g_newsTrend) + "\n";
   s += StringFormat("Pre %d min | Post %d min | Cooldown remaining %d sec | Major-news all-day block %s\n",
                     InpNewsBeforeMin, InpNewsAfterMin,
                     (int)MathMax(0, g_newsCooldownUntil - TimeCurrent()),
                     InpBlockMajorUSDNewsDay ? "ON" : "OFF");

   s += "\n💸 <b>EXECUTION COST & LIQUIDITY</b>\n";
   s += HtmlSafe(SpreadModeDescription()) + "\n";
   s += StringFormat("Max spread %.2f | Cost/TP %.0f%% | Spread/TP %.0f%% | Calendar-day risk factor %.2f (fixed; no weekday filter)\n",
                     InpMaxSpread, InpMaxCostToTPPct*100.0, InpMaxSpreadToTP*100.0, 1.0);

   s += "\n🛡️ <b>RISK & POSITION PROTECTION</b>\n";
   s += StringFormat("Account %s | Contract %.2f BTC/lot | Base lot %.2f | Broker min lot %.2f\n",
                     MoneyUnit(), SymbolInfoDouble(sym, SYMBOL_TRADE_CONTRACT_SIZE),
                     InpLot, SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN));
   s += StringFormat("SL: %s | Virtual SL primary; hard floor %.2fx | Risk max/position %.2f USD | Account symbol risk %.2f USD\n",
                     (InpStealthSL && InpHybridHardFloorEnable) ? "HYBRID HARD FLOOR" : "CHECK INPUT",
                     InpHardFloorMultiplier, MaxRiskUSD(), AccountSymbolRiskLimitUSD());
   s += StringFormat("Open BTCUSDm positions %d | pending %d | slot limit %d\n",
                     AccountSymbolPositionCount(),
                     InpCountPendingOrdersForSymbolCap ? AccountSymbolPendingOrderCount() : 0,
                     InpAccountMaxSymbolPositions);
   s += "Position details: \n" + HtmlSafe(AccountSymbolPositionSummary());
   s += "Last execution event: " + HtmlSafe(g_lastExecutionStatus) + "\n";

   DayStats stats;
   GetDayStats(stats);
   s += "\n🤖 <b>EA STATUS</b>\n" + HtmlSafe(g_status) + "\n";
   s += StringFormat("Today realized %.2f USD | Closed trades %d | Winners %d\n",
                     stats.net, stats.trades, stats.wins);
   s += StringFormat("M1 decision counters: Entry %d | Spread %d | Bias %d | Setup %d | Filter/Tick %d | Risk %d | Other %d\n",
                     g_cnt[R_ENTRY], g_cnt[R_SPREAD], g_cnt[R_BIAS], g_cnt[R_SETUP],
                     g_cnt[R_FILTER]+g_cnt[R_TICK], g_cnt[R_RISK], g_cnt[R_LIMIT]);
   s += StringFormat("M15 soft counter tolerance %.2f | risk factor %.2f | volume floors P/S/M/B/R %.2f/%.2f/%.2f/%.2f/%.2f\n",
                     InpMaxM15CounterScore, InpM15CounterRiskFactor,
                     RequiredRelativeVolumeForSetup("PULLBACK EMA"),
                     RequiredRelativeVolumeForSetup("SWEEP REVERSAL"),
                     RequiredRelativeVolumeForSetup("MOMENTUM CONTINUATION"),
                     RequiredRelativeVolumeForSetup("BREAKOUT", true),
                     RequiredRelativeVolumeForSetup("BREAKOUT"));
   s += "\n<i>Shadow outcomes are simulated from closed M5 OHLC, not real orders. Same-bar TP/SL is marked ambiguous. No profit guarantee.</i>";
   return s;
}

string BuildLearningReport()
{
   string s = "🧠 <b>BTCUSDm | CONTINUOUS MARKET LEARNING v5.56</b>\n";
   s += BuildCMLReport(true);
   s += "\n📚 <b>SETUP RELIABILITY / ADAPTIVE RISK</b>\n";
   s += HtmlSafe(CMLBuildReliabilitySummary());
   s += "\n📁 <b>LOKASI DATA</b>\n";
   s += InpCML_UseCommonFiles ? "Terminal Common Files\n" : "Terminal Data Folder / MQL5 / Files\n";
   s += "CML menyimpan candle M5, kandidat struktural, blocker, dan outcome shadow M5. Entry M1 dicatat terpisah pada M1 Market/Decisions dan Trade Journal; statistik shadow M5 tidak dipakai untuk mengubah risiko setup M1.\n";
   s += "Terminal/VPS harus tetap berjalan dan feed BTCUSDm harus tersedia agar observasi baru terus direkam.\n";
   return s;
}

string BuildReportDetails()
{
   string s = "📊 <b>MARKET MICROSTRUCTURE</b>\n";
   s += BuildMarketAnalytics(true);
   s += "\n🟡 <b>AURUM SMC TOOLKIT</b>\n" + BuildSMCReport(true);
   s += "\n🟠 <b>OPENING RANGE BREAKOUT</b>\n" + BuildORBReport(true);
   s += "\n📝 <b>MARKET NARRATIVE</b>\n" + HtmlSafe(GenerateMarketNarrative());
   return s;
}

void SendReport()
{
   TgChart(StringFormat("BTCUSDm v5.56 | M1 entry / M5 structure | M5/M15 %d/100 | News %s",
                        g_fastBias, g_newsBlocked ? "BLOCKED" : "CLEAR"));
   TgText(BuildReport());
   TgText(BuildLearningReport());
   TgText(BuildReportDetails());
}

//+------------------------------------------------------------------+
//| ARROW KEY TRADE MANAGER                                          |
//| LEFT=SELL, RIGHT=BUY, UP=CLOSE PROFIT, DOWN=CLOSE ALL            |
//+------------------------------------------------------------------+
void ArrowMarketOrder(const int dir)
{
   // Arrow Key tetap manual, tetapi mematuhi semua gerbang global:
   // kalender berita, cooldown, slot akun, trade permission, CML storage health, dan data M5.
   int gate = Gate();
   if(gate != R_ENTRY)
   {
      Queue("⚠️ <b>ARROW ORDER DITAHAN</b>\n" + HtmlSafe(g_status));
      return;
   }

   if(!g_tf[1].valid || !g_tf[2].valid || g_tf[1].atr <= 0.0)
   {
      g_status = "Arrow order ditahan: data M5/M15 belum siap";
      Queue("⚠️ <b>ARROW ORDER DITAHAN</b>\n" + HtmlSafe(g_status));
      return;
   }

   g_lot = InpLot;
   MqlTick tick;
   if(!SymbolInfoTick(sym, tick) || tick.bid <= 0.0 || tick.ask <= tick.bid)
   {
      g_status = "Arrow trade gagal: tick BTCUSDm tidak tersedia";
      Queue("⚠️ <b>ARROW ORDER DITOLAK</b>\n" + HtmlSafe(g_status));
      return;
   }

   double spread = tick.ask - tick.bid;
   double tickSize = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
   double entry = (dir > 0) ? tick.ask : tick.bid;
   string side = (dir > 0) ? "BUY" : "SELL";
   double dynamicSpreadLimit = (g_dynamicSpreadLimit > 0.0 ? g_dynamicSpreadLimit : InpMaxSpread);
   if(spread <= 0.0 || spread > InpMaxSpread || spread > dynamicSpreadLimit)
   {
      g_status = StringFormat("Arrow ditahan: spread %.2f di atas batas absolut/dinamis %.2f/%.2f",
                              spread, InpMaxSpread, dynamicSpreadLimit);
      Queue("⚠️ <b>ARROW ORDER DITAHAN</b>\n" + HtmlSafe(g_status));
      return;
   }

   // Manual Arrow tetap menghormati arah M5/M15; ini bukan tombol untuk
   // melewati filter arah atau membuka posisi melawan struktur M15.
   bool m15SoftCounter = false;
   string m15ContextReason = "";
   if(dir * g_tf[1].score < InpMinM5DirectionalScore ||
      !CheckM15DirectionalContext(dir, CalculateFastBias(), m15SoftCounter, m15ContextReason))
   {
      g_status = StringFormat("Arrow %s ditahan: %s", side, m15ContextReason);
      Queue("⚠️ <b>ARROW ORDER DITAHAN</b>\n" + HtmlSafe(g_status));
      return;
   }

   bool countertrend = false;
   string contextReason = "";
   int fastBias = CalculateFastBias();
   if(!CheckH1Context(dir, fastBias, countertrend, contextReason))
   {
      g_status = "Arrow " + side + " ditahan: " + contextReason;
      Queue("⚠️ <b>ARROW ORDER DITAHAN</b>\n" + HtmlSafe(g_status));
      return;
   }

   string zoneReason = "";
   if(IsInsideM15OpposingZone(dir, entry, zoneReason))
   {
      g_status = "Arrow " + side + " ditahan: " + zoneReason;
      Queue("⚠️ <b>ARROW ORDER DITAHAN</b>\n" + HtmlSafe(g_status));
      return;
   }

   MqlRates signal[];
   ArraySetAsSeries(signal, true);
   if(CopyRates(sym, PERIOD_M5, 1, 1, signal) != 1)
   {
      g_status = "Arrow order ditahan: candle M5 tertutup belum tersedia";
      Queue("⚠️ <b>ARROW ORDER DITAHAN</b>\n" + HtmlSafe(g_status));
      return;
   }

   double relativeVolume = 1.0;
   double arrowVolumeFloor = RequiredRelativeVolumeForSetup("PULLBACK EMA", false);
   if(InpRelativeVolumeFilter &&
      (!GetRelativeTickVolumeM5(signal[0], relativeVolume) ||
       relativeVolume < arrowVolumeFloor))
   {
      g_status = StringFormat("Arrow %s ditahan: relative tick-volume M5 %.2fx belum memenuhi ambang adaptif %.2fx",
                              side, relativeVolume, arrowVolumeFloor);
      Queue("⚠️ <b>ARROW ORDER DITAHAN</b>\n" + HtmlSafe(g_status));
      return;
   }

   double slDistance = MathMax(g_tf[1].atr * InpSLATR,
                       MathMax(g_tf[1].atr * InpSLM5ATR,
                       MathMax(spread * InpMinSLSpread, StopsDist() + spread + 5.0 * tickSize)));
   double virtualSL = NormPrice(entry - dir * slDistance);
   double hardDistance = slDistance * (InpStealthSL && InpHybridHardFloorEnable
                                       ? InpHardFloorMultiplier : 1.0);
   double hardFloorSL = NormPrice(entry - dir * hardDistance);
   double brokerSL = InpStealthSL
                     ? (InpHybridHardFloorEnable ? hardFloorSL : 0.0)
                     : virtualSL;

   double vpu = ValuePerDollarForVolume(entry, g_lot);
   if(vpu <= 0.0)
   {
      g_status = "Arrow order ditahan: nilai kontrak per USD tidak dapat dihitung";
      Queue("⚠️ <b>ARROW ORDER DITAHAN</b>\n" + HtmlSafe(g_status));
      return;
   }

   ENUM_ORDER_TYPE orderType = dir > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   double hardFloorProfit = 0.0;
   if(!OrderCalcProfit(orderType, sym, g_lot, entry, hardFloorSL, hardFloorProfit))
   {
      g_status = "Arrow order ditahan: OrderCalcProfit gagal pada hard floor";
      Queue("⚠️ <b>ARROW ORDER DITAHAN</b>\n" + HtmlSafe(g_status));
      return;
   }

   double spreadEquivalent = spread * vpu; // diagnostic only; spread is already reflected in executable entry price
   double executionCost = CostUSDForVolume(g_lot);
   double totalCost = executionCost;
   double estimatedRisk = MathMax(0.0, -hardFloorProfit) / g_cur + totalCost;
   // Keep arrow/manual orders on the same coordinated discount model as
   // automatic execution: apply the strongest active discount, not stacked products.
   double arrowH1RiskFactor = countertrend ? InpCountertrendRiskFactor : 1.0;
   double arrowM15RiskFactor = m15SoftCounter ? InpM15CounterRiskFactor : 1.0;
   double riskBudget = MaxRiskUSD() * MathMin(arrowH1RiskFactor, arrowM15RiskFactor);
   double openRisk = 0.0;
   string openRiskReason = "";
   double accountBudget = AccountSymbolRiskLimitUSD();
   if(!AccountSymbolOpenRisk(openRisk, openRiskReason))
   {
      g_status = "Arrow ditahan: " + openRiskReason;
      Queue("⚠️ <b>ARROW ORDER DITAHAN</b>\n" + HtmlSafe(g_status));
      return;
   }
   if(estimatedRisk > riskBudget || (accountBudget > 0.0 && openRisk + estimatedRisk > accountBudget))
   {
      g_status = StringFormat("Arrow ditahan: risiko hard-floor+komisi+slippage %.2f USD; budget posisi %.2f; risiko akun %.2f/%.2f USD (spread tetap diperiksa terpisah)",
                              estimatedRisk, riskBudget, openRisk, accountBudget);
      Queue("⚠️ <b>ARROW ORDER DITAHAN</b>\n" + HtmlSafe(g_status));
      return;
   }

   double costRequiredNet = totalCost / InpMaxCostToTPPct;
   double desiredNetTP = MathMax(TPMinUSD(), MathMax(costRequiredNet,
                                            estimatedRisk * InpMinRR));
   if(desiredNetTP > TPMaxUSD())
   {
      g_status = StringFormat("Arrow ditahan: target bersih perlu %.2f USD, melebihi TP maksimum %.2f USD",
                              desiredNetTP, TPMaxUSD());
      Queue("⚠️ <b>ARROW ORDER DITAHAN</b>\n" + HtmlSafe(g_status));
      return;
   }

   double tpDistance = (desiredNetTP + totalCost) / vpu;
   if(spread > tpDistance * InpMaxSpreadToTP ||
      tpDistance > g_tf[1].atr * InpMaxTPATR ||
      tpDistance <= StopsDist() + spread + tickSize)
   {
      g_status = StringFormat("Arrow ditahan: spread/TP %.1f%%, TP distance %.2f, ATR M5 %.2f",
                              tpDistance > 0.0 ? spread / tpDistance * 100.0 : 999.0,
                              tpDistance, g_tf[1].atr);
      Queue("⚠️ <b>ARROW ORDER DITAHAN</b>\n" + HtmlSafe(g_status));
      return;
   }

   double tp = NormPrice(entry + dir * tpDistance);
   double margin = 0.0;
   if(!OrderCalcMargin(orderType, sym, g_lot, entry, margin) ||
      margin > AccountInfoDouble(ACCOUNT_MARGIN_FREE) * 0.90)
   {
      g_status = "Arrow order ditahan: free margin tidak mencukupi";
      Queue("⚠️ <b>ARROW ORDER DITAHAN</b>\n" + HtmlSafe(g_status));
      return;
   }

   bool ok = (dir > 0)
             ? trade.Buy(g_lot, sym, 0.0, brokerSL, tp, "SC5 ARROW BUY M5")
             : trade.Sell(g_lot, sym, 0.0, brokerSL, tp, "SC5 ARROW SELL M5");
   uint rc = trade.ResultRetcode();
   if(!ok || (rc != TRADE_RETCODE_DONE &&
              rc != TRADE_RETCODE_DONE_PARTIAL &&
              rc != TRADE_RETCODE_PLACED))
   {
      g_status = StringFormat("Arrow %s ditolak: %s (%u)", side, trade.ResultRetcodeDescription(), rc);
      Queue("⚠️ <b>ARROW ORDER DITOLAK</b>\n" + HtmlSafe(g_status));
      return;
   }

   double fill = trade.ResultPrice();
   if(fill <= 0.0) fill = entry;
   g_lastEntryVirtualSL = false;
   if(InpStealthSL && !ProtectNewPosition(dir, virtualSL, hardFloorSL, tp, fill, "ARROW KEY M5"))
   {
      g_status = "Arrow entry gagal mengaktifkan hybrid hard-floor/virtual stop; fallback atau close sudah dicoba";
      Queue("🚨 <b>ARROW PROTECTION FAILED</b>\n" + HtmlSafe(g_status));
      return;
   }

   g_status = "ARROW ENTRY " + side;
   Queue(StringFormat(
      "%s <b>ARROW ENTRY %s</b> | %s\n━━━━━━━━━━━━━━\n<pre>"
      "Mode       : Market M5\nSymbol     : %s\nLot        : %.2f\nFill       : %s\n"
      "Virtual SL : %s\nHard floor : %s (%.2fx)\nTP         : %s\n"
      "Risk       : %.2f USD (hard-floor)\nCost       : %.3f USD\n"
      "Relative tick volume M5: %.2fx\nBias M5/M15: %.2f / %.2f\n"
      "Ticket     : %I64u\nTime       : %s\n"
      "Closed     : %d | Win rate: %.2f%%\nTotal P/L  : %.2f USD</pre>",
      dir > 0 ? "🟢" : "🔴", side, sym, sym, g_lot, Px(fill),
      Px(virtualSL), (InpStealthSL && InpHybridHardFloorEnable) ? Px(hardFloorSL) : "OFF",
      (InpStealthSL && InpHybridHardFloorEnable) ? InpHardFloorMultiplier : 1.0, Px(tp),
      estimatedRisk, totalCost, relativeVolume, g_tf[1].score, g_tf[2].score,
      trade.ResultOrder(), TimeToString(ToLocal(TimeCurrent()), TIME_DATE | TIME_SECONDS),
      g_journalClosedPositions, JournalWinRate(), g_journalAccumulatedNet));
}

// Menutup semua posisi akun, atau hanya posisi dengan floating profit + swap positif.
// Pending order tidak dihapus.
void ArrowClosePositions(const bool profitOnly)
{
   int checked = 0, closed = 0, failed = 0;
   double estimatedNet = 0.0;
   string lastError = "";

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;

      string positionSymbol = PositionGetString(POSITION_SYMBOL);
      double floating = PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
      if(profitOnly && floating <= 0.0) continue;

      checked++;
      trade.SetTypeFillingBySymbol(positionSymbol);
      bool ok = trade.PositionClose(ticket, (ulong)InpDeviation);
      uint rc = trade.ResultRetcode();

      if(ok && (rc == TRADE_RETCODE_DONE || rc == TRADE_RETCODE_DONE_PARTIAL))
      {
         closed++;
         estimatedNet += floating;
      }
      else
      {
         failed++;
         lastError = positionSymbol + ": " + trade.ResultRetcodeDescription();
         PrintFormat("Arrow close gagal ticket %I64u (%s): %s (%u)",
                     ticket, positionSymbol, trade.ResultRetcodeDescription(), rc);
      }
   }

   // Pulihkan filling mode untuk strategi BTCUSDm.
   trade.SetTypeFillingBySymbol(sym);

   if(InpJournalEnable)
   {
      double refreshedPositionNet = 0.0;
      bool refreshedPositionFound = false;
      RefreshJournalStats(0, refreshedPositionNet, refreshedPositionFound);
   }

   string action = profitOnly ? "CLOSE ALL PROFIT" : "CLOSE ALL OPEN POSITIONS";
   g_status = StringFormat("%s: closed %d, failed %d", action, closed, failed);

   Queue(StringFormat(
      "%s <b>%s</b>\n"
      "━━━━━━━━━━━━━━\n"
      "<pre>"
      "Scope       : Semua posisi terbuka di akun\n"
      "Diperiksa   : %d\n"
      "Berhasil    : %d\n"
      "Gagal       : %d\n"
      "Estimasi P/L: %.2f %s\n"
      "Closed total: %d\n"
      "Win rate    : %.2f%%\n"
      "Total P/L   : %.2f %s\n"
      "Pending     : tidak dihapus"
      "</pre>%s",
      profitOnly ? "✅" : "🧹", action, checked, closed, failed,
      estimatedNet, MoneyUnit(),
      g_journalClosedPositions, JournalWinRate(),
      g_journalAccumulatedNet, MoneyUnit(),
      lastError == "" ? "" : "\n<i>Last error: " + HtmlSafe(lastError) + "</i>"));
}

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_CLICK && InpPanelEnable && g_infoCanvasCreated)
   {
      int mouseX = (int)lparam;
      int mouseY = (int)dparam;
      if(mouseX >= g_panelXUsed && mouseX <= g_panelXUsed + g_panelWidthUsed &&
         mouseY >= g_panelYUsed && mouseY <= g_panelYUsed + g_panelHeightUsed)
      {
         if(mouseX < g_panelXUsed + g_panelWidthUsed / 2) g_panelPage--;
         else g_panelPage++;
         RenderPanelCanvas();
         return;
      }
   }

   if(!InpArrowKeysEnable) return;

   int key = (int)lparam;
   int index = -1;
   if(key == VK_LEFT) index = 0;
   else if(key == VK_RIGHT) index = 1;
   else if(key == VK_UP) index = 2;
   else if(key == VK_DOWN) index = 3;
   if(index < 0) return;

   // KEYUP membuka lock; KEYDOWN yang berulang saat tombol ditahan diabaikan.
   if(id == CHARTEVENT_KEYUP)
   {
      g_arrowHeld[index] = false;
      return;
   }

   if(id != CHARTEVENT_KEYDOWN) return;
   if(g_arrowHeld[index]) return;

   g_arrowHeld[index] = true;

   if(key == VK_LEFT)       ArrowMarketOrder(-1);
   else if(key == VK_RIGHT) ArrowMarketOrder(1);
   else if(key == VK_UP)    ArrowClosePositions(true);
   else if(key == VK_DOWN)  ArrowClosePositions(false);
}

//+------------------------------------------------------------------+
//| TAMPILAN CHART                                                   |
//+------------------------------------------------------------------+
void Line(const string name, double price, color clr, const string text)
{
   if(ObjectFind(0, name) < 0) ObjectCreate(0, name, OBJ_HLINE, 0, 0, price);
   ObjectSetDouble(0, name, OBJPROP_PRICE, price);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_DASH);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
}

void PanelAppendRow(const string row, string &rows[])
{
   int n = ArraySize(rows);
   ArrayResize(rows, n + 1);
   rows[n] = row;
}

void PanelAppendWrappedLine(const string sourceLine, const int maxChars, string &rows[])
{
   string remaining = sourceLine;
   if(remaining == "")
   {
      PanelAppendRow("", rows);
      return;
   }

   while(StringLen(remaining) > maxChars)
   {
      int cut = maxChars;
      for(int pos = maxChars; pos > maxChars / 2; --pos)
      {
         ushort ch = StringGetCharacter(remaining, pos);
         if(ch == ' ' || ch == '\t')
         {
            cut = pos;
            break;
         }
      }
      if(cut <= 0) cut = maxChars;
      string part = StringSubstr(remaining, 0, cut);
      StringTrimRight(part);
      PanelAppendRow(part, rows);
      remaining = StringSubstr(remaining, cut);
      StringTrimLeft(remaining);
   }
   PanelAppendRow(remaining, rows);
}

void BuildPanelRows(const string text, const int maxChars)
{
   ArrayResize(g_panelRows, 0);
   string rawLines[];
   int count = StringSplit(text, 10, rawLines);
   if(count <= 0)
   {
      PanelAppendWrappedLine(text, maxChars, g_panelRows);
      return;
   }
   for(int i = 0; i < count; i++)
      PanelAppendWrappedLine(rawLines[i], maxChars, g_panelRows);
}

void RenderPanelCanvas()
{
   if(!InpPanelEnable || !g_infoCanvasCreated) return;

   int totalRows = ArraySize(g_panelRows);
   int totalPages = MathMax(1, (int)MathCeil((double)totalRows / (double)g_panelRowsPerPage));
   if(g_panelPage < 0) g_panelPage = 0;
   if(g_panelPage >= totalPages) g_panelPage = totalPages - 1;

   uint backColor = ColorToARGB(C'17,25,39', 255);
   uint headerColor = ColorToARGB(C'34,51,73', 255);
   uint borderColor = ColorToARGB(C'83,112,145', 255);
   uint textColor = ColorToARGB(C'232,240,249', 255);
   uint newsColor = ColorToARGB(C'117,215,255', 255);
   uint warningColor = ColorToARGB(C'255,190,90', 255);
   uint mutedColor = ColorToARGB(C'160,178,199', 255);

   g_infoCanvas.Erase(backColor);
   g_infoCanvas.FillRectangle(0, 0, g_panelWidthUsed - 1, 28, headerColor);
   g_infoCanvas.Rectangle(0, 0, g_panelWidthUsed - 1, g_panelHeightUsed - 1, borderColor);
   int renderFontSize = MathMax(7, MathMin(14, InpPanelFontSize));
   g_infoCanvas.FontSet("Consolas", -10 * renderFontSize);
   g_infoCanvas.TextOut(11, 7,
      StringFormat("BTCUSDm EA v5.56  |  M1 EXECUTION / M5 STRUCTURE  |  HALAMAN %d/%d", g_panelPage + 1, totalPages),
      ColorToARGB(clrWhite, 255));

   int first = g_panelPage * g_panelRowsPerPage;
   int last = MathMin(totalRows, first + g_panelRowsPerPage);
   int lineHeight = MathMax(12, renderFontSize + 5);
   int y = 36;
   for(int i = first; i < last; i++)
   {
      string row = g_panelRows[i];
      uint rowColor = textColor;
      if(StringFind(row, "KALENDER") >= 0 || StringFind(row, "NEWS") >= 0 ||
         StringFind(row, "Agenda berikut") >= 0)
         rowColor = newsColor;
      if(StringFind(row, "ENTRY DIBLOKIR") >= 0 || StringFind(row, "Jeda: AKTIF") >= 0 ||
         StringFind(row, "Feed kalender gagal") >= 0)
         rowColor = warningColor;
      if(row == "") rowColor = mutedColor;

      g_infoCanvas.TextOut(11, y, row, rowColor);
      y += lineHeight;
   }

   g_infoCanvas.FillRectangle(1, g_panelHeightUsed - 21, g_panelWidthUsed - 2,
                              g_panelHeightUsed - 2, ColorToARGB(C'27,39,56', 255));
   g_infoCanvas.FontSet("Consolas", -80);
   g_infoCanvas.TextOut(10, g_panelHeightUsed - 17,
      "Klik sisi kiri panel: sebelumnya  |  sisi kanan: berikutnya",
      mutedColor);
   g_infoCanvas.Update(true);
}

void UpdatePanelObject(const string panelText)
{
   if(!InpPanelEnable)
   {
      if(g_infoCanvasCreated)
      {
         g_infoCanvas.Destroy();
         g_infoCanvasCreated = false;
      }
      return;
   }

   int chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   int chartH = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   int x = MathMax(0, InpPanelX);
   int y = MathMax(0, InpPanelY);
   int width = MathMax(260, MathMin(InpPanelWidth, MathMax(260, chartW - x - 8)));
   int height = MathMax(180, MathMin(InpPanelHeight, MathMax(180, chartH - y - 8)));
   int fontSize = MathMax(7, MathMin(14, InpPanelFontSize));
   int maxChars = MathMax(35, (int)((width - 24) / MathMax(4.0, fontSize * 0.62)));

   bool recreate = (!g_infoCanvasCreated || width != g_panelWidthUsed ||
                    height != g_panelHeightUsed || x != g_panelXUsed || y != g_panelYUsed);
   if(recreate)
   {
      if(g_infoCanvasCreated)
      {
         g_infoCanvas.Destroy();
         g_infoCanvasCreated = false;
      }
      ObjectDelete(0, "SC5_INFO_PANEL");
      if(!g_infoCanvas.CreateBitmapLabel(0, 0, "SC5_INFO_PANEL", x, y, width, height,
                                          COLOR_FORMAT_ARGB_NORMALIZE))
      {
         Print("Gagal membuat CCanvas panel informasi. Error=", GetLastError());
         return;
      }
      g_infoCanvasCreated = true;
      ObjectSetInteger(0, "SC5_INFO_PANEL", OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, "SC5_INFO_PANEL", OBJPROP_BACK, false);
      ObjectSetInteger(0, "SC5_INFO_PANEL", OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, "SC5_INFO_PANEL", OBJPROP_SELECTED, false);
      ObjectSetInteger(0, "SC5_INFO_PANEL", OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, "SC5_INFO_PANEL", OBJPROP_ZORDER, 100);
      g_panelWidthUsed = width;
      g_panelHeightUsed = height;
      g_panelXUsed = x;
      g_panelYUsed = y;
   }

   g_panelCachedText = panelText;
   BuildPanelRows(panelText, maxChars);
   int lineHeight = MathMax(12, fontSize + 5);
   g_panelRowsPerPage = MathMax(5, (height - 62) / lineHeight);
   int totalPages = MathMax(1, (int)MathCeil((double)ArraySize(g_panelRows) / (double)g_panelRowsPerPage));
   if(g_panelPage >= totalPages) g_panelPage = totalPages - 1;
   RenderPanelCanvas();
}

void UpdateChart()
{
   if(g_ready)
   {
      Line("SC5_SUP", g_tf[2].swingLo, clrLimeGreen, "Support M15");
      Line("SC5_RES", g_tf[2].swingHi, clrTomato, "Resisten M15");
   }
   string panel = StringFormat("BTCUSDm v5.56 | ADAPTIVE CML 24/7 | %s\nBias pendek: %s (%d)\nFast M5/M15: %d/100 | Mode: %s\n"
                               "Menengah: %s | Panjang: %s\nATR M5: %.2f | ATR M1 diag: %.2f | Spread: %.2f\nStatus: %s\n",
                               sym, DirText(g_bias), g_bias, g_fastBias,
                               g_entryCountertrend ? "COUNTERTREND" : "NORMAL",
                               DirText(g_medium), DirText(g_long),
                               g_tf[1].atr, g_tf[0].atr, SymbolInfoDouble(sym, SYMBOL_ASK) - SymbolInfoDouble(sym, SYMBOL_BID),
                               g_status);
   panel += "Konteks entry: " + g_entryContext + "\n";
   panel += "Hasil eksekusi terakhir: " + g_lastExecutionStatus + "\n";
   panel += "Evaluasi SELL: " + g_lastSellEvaluation + "\n";
   panel += "Evaluasi BUY : " + g_lastBuyEvaluation + "\n";
   panel += "Mode entry: 24/7 | Blokir terjadwal: NEWS IMPACT ONLY\n";
   panel += BuildCMLReport(false);
   panel += "Spread model: " + SpreadModeDescription() + "\n";
   panel += StringFormat("Stop loss mode: %s | GlobalVariable persistent\n",
                         InpStealthSL ? (InpHybridHardFloorEnable ? "HYBRID virtual + broker floor" : "VIRTUAL ONLY (terminal online wajib)") : "HARD BROKER");
   panel += StringFormat("Eksposur %s: %d posisi + %d pending | Batas slot: %d\n",
                         sym, AccountSymbolPositionCount(),
                         InpCountPendingOrdersForSymbolCap ? AccountSymbolPendingOrderCount() : 0,
                         InpAccountMaxSymbolPositions);
   panel += "Last execution: " + g_lastExecutionStatus + "\n";
   panel += "\n📅 KALENDER EKONOMI / NEWS INTELLIGENCE\n";
   panel += "Status: " + g_newsStatus + "\n";
   panel += "Jeda: " + (g_newsBlocked ? "AKTIF" : "Tidak aktif") + " | " + g_newsSummary + "\n";
   panel += "Agenda berikut: " + g_newsNextEvent + "\n";
   panel += "Trend/bias rilis terakhir: " + g_newsTrend + "\n";
   panel += BuildMarketAnalytics(false);
   panel += BuildSMCReport(false);
   panel += BuildORBReport(false);
   panel += "\n\n📝 ANALISIS NARATIF\n" + GenerateMarketNarrative();
   UpdatePanelObject(panel);
}


//-------------------------- AURUM SMC -------------------------------
string SMCObjectPrefix()
{
   return "AURUM_SMC_" + sym + "_" + IntegerToString((int)InpMagic) + "_";
}

bool SMCGetRates(const ENUM_TIMEFRAMES tf, MqlRates &rates[], int requested)
{
   ArraySetAsSeries(rates, true);
   int copied = CopyRates(sym, tf, 1, requested, rates); // index 0 = candle terakhir yang sudah close
   return (copied >= MathMax(20, InpSMCSwingDepth * 2 + 5));
}

bool SMCFindConfirmedSwings(const ENUM_TIMEFRAMES tf,
                            double &swingHigh, datetime &highTime,
                            double &swingLow, datetime &lowTime)
{
   MqlRates rates[];
   if(!SMCGetRates(tf, rates, (int)Limit((double)InpSMCLookbackBars, 40.0, 500.0)))
      return false;
   int n = ArraySize(rates);
   int depth = (int)Limit((double)InpSMCSwingDepth, 2.0, 10.0);
   int hiIndex = -1, loIndex = -1;
   // Rates adalah series: index lebih kecil = lebih baru. Pivot hanya dianggap valid
   // setelah depth candle yang lebih baru dan depth candle yang lebih lama telah close.
   for(int i = depth; i < n - depth; i++)
   {
      bool isHigh = true, isLow = true;
      for(int j = 1; j <= depth; j++)
      {
         if(rates[i].high <= rates[i-j].high || rates[i].high <= rates[i+j].high) isHigh = false;
         if(rates[i].low  >= rates[i-j].low  || rates[i].low  >= rates[i+j].low)  isLow  = false;
         if(!isHigh && !isLow) break;
      }
      if(isHigh && hiIndex < 0) hiIndex = i;
      if(isLow  && loIndex < 0) loIndex = i;
      if(hiIndex >= 0 && loIndex >= 0) break;
   }
   if(hiIndex < 0 || loIndex < 0) return false;
   swingHigh = rates[hiIndex].high; highTime = rates[hiIndex].time;
   swingLow  = rates[loIndex].low;  lowTime  = rates[loIndex].time;
   return (swingHigh > swingLow);
}

void SMCDeleteObjectsByKind(const string kindPrefix)
{
   string prefix = SMCObjectPrefix() + kindPrefix;
   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
   {
      string name = ObjectName(0, i, -1, -1);
      if(StringFind(name, prefix) == 0) ObjectDelete(0, name);
   }
}

void SMCSetHLine(const string name, const double price, const color clr, const string label)
{
   if(price <= 0.0) return;
   if(ObjectFind(0, name) < 0) ObjectCreate(0, name, OBJ_HLINE, 0, 0, price);
   ObjectSetDouble(0, name, OBJPROP_PRICE, price);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_DASH);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetString(0, name, OBJPROP_TEXT, label);
}

void SMCSetRectangle(const string name, const datetime fromTime, const datetime toTime,
                     const double top, const double bottom, const color clr, const string label)
{
   if(top <= bottom || fromTime <= 0 || toTime <= fromTime) return;
   if(ObjectFind(0, name) < 0)
      ObjectCreate(0, name, OBJ_RECTANGLE, 0, fromTime, top, toTime, bottom);
   else
   {
      ObjectMove(0, name, 0, fromTime, top);
      ObjectMove(0, name, 1, toTime, bottom);
   }
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_SOLID);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
   ObjectSetInteger(0, name, OBJPROP_FILL, false);
   ObjectSetInteger(0, name, OBJPROP_BACK, true);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetString(0, name, OBJPROP_TEXT, label);
}

void SMCUpdateStructure()
{
   double sh = 0.0, sl = 0.0;
   datetime sht = 0, slt = 0;
   if(!SMCFindConfirmedSwings(InpSMCStructureTF, sh, sht, sl, slt))
   {
      g_smcStructureStatus = "History belum cukup untuk swing terkonfirmasi";
      return;
   }
   g_smcSwingHigh = sh; g_smcSwingHighTime = sht;
   g_smcSwingLow = sl;  g_smcSwingLowTime = slt;

   MqlRates r[];
   if(SMCGetRates(InpSMCStructureTF, r, 20))
   {
      string tfName = EnumToString(InpSMCStructureTF);
      if(r[0].close > sh && r[1].close <= sh)
      {
         g_smcStructureStatus = (g_smcStructureBias < 0 ? "CHoCH bullish" : "BOS bullish") +
                                StringFormat(" di %s @ %s", tfName, Px(sh));
         g_smcStructureBias = 1;
      }
      else if(r[0].close < sl && r[1].close >= sl)
      {
         g_smcStructureStatus = (g_smcStructureBias > 0 ? "CHoCH bearish" : "BOS bearish") +
                                StringFormat(" di %s @ %s", tfName, Px(sl));
         g_smcStructureBias = -1;
      }
      else
         g_smcStructureStatus = StringFormat("Swing confirmed %s: High %s | Low %s | close %s",
                                               tfName, Px(sh), Px(sl), Px(r[0].close));
   }
   if(InpSMCShowStructure)
   {
      string p = SMCObjectPrefix();
      SMCSetHLine(p + "SWING_HIGH", sh, clrTomato, "SMC confirmed swing high " + EnumToString(InpSMCStructureTF));
      SMCSetHLine(p + "SWING_LOW",  sl, clrLimeGreen, "SMC confirmed swing low " + EnumToString(InpSMCStructureTF));
      double ch = 0.0, cl = 0.0; datetime cht = 0, clt = 0;
      if(SMCFindConfirmedSwings(InpSMCContextTF, ch, cht, cl, clt))
      {
         SMCSetHLine(p + "HTF_HIGH", ch, clrIndianRed, "HTF swing high " + EnumToString(InpSMCContextTF));
         SMCSetHLine(p + "HTF_LOW",  cl, clrSeaGreen, "HTF swing low " + EnumToString(InpSMCContextTF));
      }
   }
   g_smcReady = true;
}

void SMCUpdateFVG()
{
   SMCDeleteObjectsByKind("FVG_");
   g_smcBullFvgLow = 0.0; g_smcBullFvgHigh = 0.0;
   g_smcBearFvgLow = 0.0; g_smcBearFvgHigh = 0.0;
   if(!InpSMCShowFVG) { g_smcFvgStatus = "FVG disembunyikan"; return; }
   MqlRates r[];
   if(!SMCGetRates(InpSMCFvgTF, r, (int)Limit((double)InpSMCLookbackBars, 40.0, 500.0)))
   { g_smcFvgStatus = "History FVG belum cukup"; return; }
   int foundBull = 0, foundBear = 0;
   int maxScan = (int)MathMin(ArraySize(r) - 3, 80);
   string p = SMCObjectPrefix();
   for(int i = 0; i <= maxScan && (foundBull < 3 || foundBear < 3); i++)
   {
      datetime extendTo = TimeCurrent() + (datetime)(PeriodSeconds(InpSMCFvgTF) * MathMax(5, InpSMCZoneExtendBars));
      if(foundBull < 3 && r[i].low > r[i+2].high)
      {
         double zLow = r[i+2].high, zHigh = r[i].low;
         if(foundBull == 0) { g_smcBullFvgLow = zLow; g_smcBullFvgHigh = zHigh; }
         SMCSetRectangle(p + "FVG_BULL_" + IntegerToString((int)r[i].time), r[i+2].time, extendTo,
                         zHigh, zLow, clrDarkSeaGreen, "Bullish FVG " + EnumToString(InpSMCFvgTF));
         foundBull++;
      }
      if(foundBear < 3 && r[i].high < r[i+2].low)
      {
         double zLow = r[i].high, zHigh = r[i+2].low;
         if(foundBear == 0) { g_smcBearFvgLow = zLow; g_smcBearFvgHigh = zHigh; }
         SMCSetRectangle(p + "FVG_BEAR_" + IntegerToString((int)r[i].time), r[i+2].time, extendTo,
                         zHigh, zLow, clrLightCoral, "Bearish FVG " + EnumToString(InpSMCFvgTF));
         foundBear++;
      }
   }
   g_smcFvgStatus = StringFormat("%s FVG bullish / %s FVG bearish pada %s (3-bar closed pattern)",
                                 IntegerToString(foundBull), IntegerToString(foundBear), EnumToString(InpSMCFvgTF));
}

void SMCUpdateOrderBlocks()
{
   SMCDeleteObjectsByKind("OB_");
   g_smcBullObLow = 0.0; g_smcBullObHigh = 0.0;
   g_smcBearObLow = 0.0; g_smcBearObHigh = 0.0;
   if(!InpSMCShowOrderBlocks) { g_smcObStatus = "Order Block disembunyikan"; return; }
   MqlRates r[];
   if(!SMCGetRates(InpSMCOrderBlockTF, r, (int)Limit((double)InpSMCLookbackBars, 40.0, 500.0)))
   { g_smcObStatus = "History Order Block belum cukup"; return; }
   int foundBull = 0, foundBear = 0;
   string p = SMCObjectPrefix();
   double atr = 0.0;
   if(g_hSMCOBATR != INVALID_HANDLE)
   {
      double av[]; ArraySetAsSeries(av, true);
      if(CopyBuffer(g_hSMCOBATR, 0, 1, 1, av) == 1) atr = av[0];
   }
   if(atr <= 0.0) atr = SymbolInfoDouble(sym, SYMBOL_POINT) * 100.0;
   int maxScan = (int)MathMin(ArraySize(r) - 2, 60);
   for(int i = 0; i <= maxScan && (foundBull < 2 || foundBear < 2); i++)
   {
      double body = MathAbs(r[i].close - r[i].open);
      datetime extendTo = TimeCurrent() + (datetime)(PeriodSeconds(InpSMCOrderBlockTF) * MathMax(5, InpSMCZoneExtendBars));
      // Candle displacement tertutup diikuti candle lawan lebih tua sebagai kandidat OB.
      if(foundBull < 2 && r[i].close > r[i].open && body >= 0.60 * atr && r[i+1].close < r[i+1].open)
      {
         double zLow = r[i+1].low, zHigh = r[i+1].high;
         if(foundBull == 0) { g_smcBullObLow = zLow; g_smcBullObHigh = zHigh; }
         SMCSetRectangle(p + "OB_BULL_" + IntegerToString((int)r[i+1].time), r[i+1].time, extendTo,
                         zHigh, zLow, clrSteelBlue, "Bullish OB candidate " + EnumToString(InpSMCOrderBlockTF));
         foundBull++;
      }
      if(foundBear < 2 && r[i].close < r[i].open && body >= 0.60 * atr && r[i+1].close > r[i+1].open)
      {
         double zLow = r[i+1].low, zHigh = r[i+1].high;
         if(foundBear == 0) { g_smcBearObLow = zLow; g_smcBearObHigh = zHigh; }
         SMCSetRectangle(p + "OB_BEAR_" + IntegerToString((int)r[i+1].time), r[i+1].time, extendTo,
                         zHigh, zLow, clrSandyBrown, "Bearish OB candidate " + EnumToString(InpSMCOrderBlockTF));
         foundBear++;
      }
   }
   g_smcObStatus = StringFormat("%s bullish / %s bearish candidate pada %s; displacement ATR-filtered",
                                IntegerToString(foundBull), IntegerToString(foundBear), EnumToString(InpSMCOrderBlockTF));
}

void UpdateSMCToolkit()
{
   if(!InpSMCEnable) { g_smcStructureStatus = "SMC nonaktif"; return; }
   SMCUpdateStructure();
   SMCUpdateFVG();
   SMCUpdateOrderBlocks();
   g_lastSMCUpdate = TimeLocal();
}

string BuildSMCReport(const bool html)
{
   string b = html ? "<b>" : "", e = html ? "</b>" : "";
   string s = "\n🟡 " + b + "AURUM SMC TOOLKIT — ANALISIS VISUAL" + e + "\n";
   if(!InpSMCEnable) return s + "Modul nonaktif. Tidak ada sinyal BUY/SELL yang dihasilkan.\n";
   s += "Structure: " + g_smcStructureStatus + "\n";
   s += "FVG: " + g_smcFvgStatus + "\n";
   s += "Order Block: " + g_smcObStatus + "\n";
   s += StringFormat("TF independen: Structure %s | Context %s | FVG %s | OB %s\n",
                     EnumToString(InpSMCStructureTF), EnumToString(InpSMCContextTF),
                     EnumToString(InpSMCFvgTF), EnumToString(InpSMCOrderBlockTF));
   s += "Catatan: swing hanya digambar setelah terkonfirmasi oleh candle tertutup; modul ini tidak membuat sinyal entry.\n";
   return s;
}

//----------------------- OPENING RANGE BREAKOUT --------------------
bool ORBParseTime(const string value, int &secondsOfDay)
{
   string parts[];
   if(StringSplit(value, ':', parts) != 2) return false;
   int hh = (int)StringToInteger(parts[0]);
   int mm = (int)StringToInteger(parts[1]);
   if(hh < 0 || hh > 23 || mm < 0 || mm > 59) return false;
   secondsOfDay = hh * 3600 + mm * 60;
   return true;
}

datetime ORBMidnight(datetime t)
{
   MqlDateTime d; TimeToStruct(t, d);
   d.hour = 0; d.min = 0; d.sec = 0;
   return StructToTime(d);
}

string ORBDateTag(datetime t)
{
   MqlDateTime d; TimeToStruct(t, d);
   return StringFormat("%04d%02d%02d", d.year, d.mon, d.day);
}

string ORBGlobalPrefix()
{
   return StringFormat("AURORB_%I64d_%s_%I64d_", AccountInfoInteger(ACCOUNT_LOGIN), sym, g_orbMagic);
}

string ORBDayKey(datetime anchor)
{
   return ORBGlobalPrefix() + ORBDateTag(anchor);
}

bool ORBGetWindow(datetime now, datetime &rangeStart, datetime &rangeEnd,
                  datetime &expiry, string &dayKey)
{
   int startSec = 0, endSec = 0, expirySec = 0;
   if(!ORBParseTime(InpORBStartServer, startSec) ||
      !ORBParseTime(InpORBEndServer, endSec) ||
      !ORBParseTime(InpORBExpiryServer, expirySec)) return false;
   datetime midnight = ORBMidnight(now);
   MqlDateTime d; TimeToStruct(now, d);
   int nowSec = d.hour * 3600 + d.min * 60 + d.sec;
   datetime anchor = midnight + (nowSec >= startSec ? 0 : -86400);
   rangeStart = anchor + startSec;
   rangeEnd = anchor + endSec;
   if(endSec <= startSec) rangeEnd += 86400; // window melewati tengah malam
   expiry = anchor + expirySec;
   while(expiry <= rangeEnd) expiry += 86400;
   dayKey = ORBDayKey(anchor);
   return true;
}

int ORBVolumeDigits(const double step)
{
   for(int d = 0; d <= 8; d++)
      if(MathAbs(step - NormalizeDouble(step, d)) < 1e-10) return d;
   return 2;
}

double ORBCalcRiskVolume(const ENUM_ORDER_TYPE type, const double entry, const double sl)
{
   double lossOneLot = 0.0;
   if(!OrderCalcProfit(type, sym, 1.0, entry, sl, lossOneLot)) return 0.0;
   lossOneLot = MathAbs(lossOneLot);
   if(lossOneLot <= 0.0) return 0.0;
   double riskMoney = AccountInfoDouble(ACCOUNT_EQUITY) * InpORBRiskPercent / 100.0;
   double rawVolume = riskMoney / lossOneLot;
   double step = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
   double minVol = SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN);
   double maxVol = SymbolInfoDouble(sym, SYMBOL_VOLUME_MAX);
   if(step <= 0.0 || rawVolume < minVol) return 0.0;
   double volume = MathFloor(rawVolume / step + 1e-9) * step;
   volume = MathMin(volume, maxVol);
   return NormalizeDouble(volume, ORBVolumeDigits(step));
}

bool ORBHasPendingOrders()
{
   if(!InpORBEnable) return false;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      ulong ticket = OrderGetTicket(i);
      if(ticket == 0) continue;
      if(OrderGetString(ORDER_SYMBOL) != sym || OrderGetInteger(ORDER_MAGIC) != g_orbMagic) continue;
      ENUM_ORDER_TYPE type = (ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      if(type == ORDER_TYPE_BUY_STOP || type == ORDER_TYPE_SELL_STOP ||
         type == ORDER_TYPE_BUY_STOP_LIMIT || type == ORDER_TYPE_SELL_STOP_LIMIT)
         return true;
   }
   return false;
}

void ORBFindPendingTickets()
{
   g_orbBuyTicket = 0; g_orbSellTicket = 0;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      ulong ticket = OrderGetTicket(i);
      if(ticket == 0) continue;
      if(OrderGetString(ORDER_SYMBOL) != sym || OrderGetInteger(ORDER_MAGIC) != g_orbMagic) continue;
      ENUM_ORDER_TYPE type = (ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      if(type == ORDER_TYPE_BUY_STOP) g_orbBuyTicket = ticket;
      if(type == ORDER_TYPE_SELL_STOP) g_orbSellTicket = ticket;
   }
}

void ORBDeletePending(const bool buySide, const bool sellSide)
{
   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      ulong ticket = OrderGetTicket(i);
      if(ticket == 0) continue;
      if(OrderGetString(ORDER_SYMBOL) != sym || OrderGetInteger(ORDER_MAGIC) != g_orbMagic) continue;
      ENUM_ORDER_TYPE type = (ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      bool isBuy = (type == ORDER_TYPE_BUY_STOP || type == ORDER_TYPE_BUY_STOP_LIMIT);
      bool isSell = (type == ORDER_TYPE_SELL_STOP || type == ORDER_TYPE_SELL_STOP_LIMIT);
      if((isBuy && buySide) || (isSell && sellSide))
      {
         if(!trade.OrderDelete(ticket))
            PrintFormat("ORB: gagal menghapus pending %I64u: %s", ticket, trade.ResultRetcodeDescription());
      }
   }
   ORBFindPendingTickets();
}

bool ORBHasOpenPosition()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) == sym && PositionGetInteger(POSITION_MAGIC) == g_orbMagic)
         return true;
   }
   return false;
}

void ORBDrawRange()
{
   if(g_orbHigh <= g_orbLow || g_orbRangeStart <= 0 || g_orbExpiry <= g_orbRangeStart) return;
   string p = "AURORB_" + sym + "_" + IntegerToString((int)g_orbMagic) + "_" + ORBDateTag(g_orbRangeStart) + "_";
   SMCSetRectangle(p + "RANGE", g_orbRangeStart, g_orbExpiry, g_orbHigh, g_orbLow, clrDarkOrange, "Opening Range M15");
   SMCSetHLine(p + "HIGH", g_orbHigh, clrOrange, "ORB High");
   SMCSetHLine(p + "LOW",  g_orbLow,  clrOrange, "ORB Low");
   double buffer = InpORBBufferPoints * SymbolInfoDouble(sym, SYMBOL_POINT);
   SMCSetHLine(p + "BUY_TRIGGER", g_orbHigh + buffer, clrLimeGreen, "ORB Buy Stop trigger");
   SMCSetHLine(p + "SELL_TRIGGER", g_orbLow - buffer, clrTomato, "ORB Sell Stop trigger");
}

bool ORBCalculateRange(const datetime fromTime, const datetime toTime, double &hi, double &lo)
{
   MqlRates rates[];
   ArraySetAsSeries(rates, false);
   int copied = CopyRates(sym, PERIOD_M15, fromTime, toTime, rates);
   if(copied <= 0) return false;
   hi = -1.0e100; lo = 1.0e100;
   int used = 0;
   for(int i = 0; i < copied; i++)
   {
      datetime barOpen = rates[i].time;
      datetime barClose = barOpen + PeriodSeconds(PERIOD_M15);
      if(barOpen < fromTime || barClose > toTime || barClose > TimeTradeServer()) continue;
      hi = MathMax(hi, rates[i].high);
      lo = MathMin(lo, rates[i].low);
      used++;
   }
   return (used > 0 && hi > lo && hi > -1.0e100 && lo < 1.0e100);
}

void ORBCreateOrders()
{
   datetime now = TimeTradeServer();
   datetime rangeStart = 0, rangeEnd = 0, expiry = 0;
   string dayKey = "";
   if(!ORBGetWindow(now, rangeStart, rangeEnd, expiry, dayKey))
   { g_orbState = "Format jam ORB salah; gunakan HH:MM server"; return; }
   if(g_orbKey != "" && g_orbKey != dayKey)
   {
      g_orbHigh = 0.0; g_orbLow = 0.0;
      g_orbRangeStart = 0; g_orbRangeEnd = 0; g_orbExpiry = 0;
      g_orbBuyTicket = 0; g_orbSellTicket = 0;
   }
   g_orbKey = dayKey;
   if(now < rangeEnd) { g_orbState = "Mengukur Opening Range M15 sampai " + TimeToString(rangeEnd, TIME_DATE|TIME_MINUTES); return; }
   if(GlobalVariableCheck(dayKey) && GlobalVariableGet(dayKey) > 0.0)
   { g_orbDone = true; g_orbState = "Setup hari ini sudah dipakai (persisten)"; return; }
   if(now >= expiry)
   {
      GlobalVariableSet(dayKey, 1.0); g_orbDone = true;
      g_orbState = "Window ORB hari ini sudah kedaluwarsa"; return;
   }
   // Hindari netting/hedging collision dengan posisi yang sudah ada di simbol ini.
   if(PositionSelect(sym))
   { g_orbState = "Menunggu posisi simbol kosong sebelum menempatkan ORB"; return; }

   double hi = 0.0, lo = 0.0;
   if(!ORBCalculateRange(rangeStart, rangeEnd, hi, lo))
   { g_orbState = "Range belum dapat dihitung: tunggu closed M15 bars"; return; }
   double range = hi - lo;
   g_orbRangeStart = rangeStart; g_orbRangeEnd = rangeEnd; g_orbExpiry = expiry;
   g_orbHigh = hi; g_orbLow = lo;
   GlobalVariableSet(dayKey + "_RANGE_START", (double)rangeStart);
   GlobalVariableSet(dayKey + "_RANGE_END", (double)rangeEnd);
   GlobalVariableSet(dayKey + "_EXPIRY", (double)expiry);
   GlobalVariableSet(dayKey + "_HIGH", hi);
   GlobalVariableSet(dayKey + "_LOW", lo);
   ORBDrawRange(); // semua range yang terukur selalu divisualisasikan
   double point = SymbolInfoDouble(sym, SYMBOL_POINT);
   double minDistance = MathMax(StopsDist() + 2.0 * point, InpORBBufferPoints * point);
   double buffer = MathMax(InpORBBufferPoints * point, minDistance);
   MqlTick tick;
   if(!SymbolInfoTick(sym, tick) || tick.ask <= tick.bid || tick.bid <= 0.0)
   { g_orbState = "Tick belum tersedia untuk pending ORB"; return; }

   double buyEntry = NormPrice(hi + buffer);
   double sellEntry = NormPrice(lo - buffer);
   double buySL = NormPrice(buyEntry - range * InpORBStopRangeMultiple);
   double buyTP = NormPrice(buyEntry + range * InpORBTargetRangeMultiple);
   double sellSL = NormPrice(sellEntry + range * InpORBStopRangeMultiple);
   double sellTP = NormPrice(sellEntry - range * InpORBTargetRangeMultiple);
   if(buyEntry <= tick.ask + StopsDist() || sellEntry >= tick.bid - StopsDist())
   { g_orbState = "Pending ORB belum legal relatif terhadap harga / stop level"; return; }

   double buyVolume = ORBCalcRiskVolume(ORDER_TYPE_BUY, buyEntry, buySL);
   double sellVolume = ORBCalcRiskVolume(ORDER_TYPE_SELL, sellEntry, sellSL);
   if(buyVolume <= 0.0 || sellVolume <= 0.0)
   { g_orbState = "Risiko ORB terlalu kecil untuk mencapai minimum lot broker"; return; }

   trade.SetExpertMagicNumber((ulong)g_orbMagic);
   trade.SetTypeFillingBySymbol(sym);
   bool buyOK = trade.BuyStop(buyVolume, buyEntry, sym, buySL, buyTP, ORDER_TIME_GTC, 0, "AURORB BUY");
   ulong buyTicket = buyOK ? trade.ResultOrder() : 0;
   string buyErr = buyOK ? "" : trade.ResultRetcodeDescription();
   bool sellOK = trade.SellStop(sellVolume, sellEntry, sym, sellSL, sellTP, ORDER_TIME_GTC, 0, "AURORB SELL");
   ulong sellTicket = sellOK ? trade.ResultOrder() : 0;
   trade.SetExpertMagicNumber((ulong)InpMagic);
   trade.SetTypeFillingBySymbol(sym);

   if(!buyOK || !sellOK)
   {
      if(buyTicket > 0) trade.OrderDelete(buyTicket);
      if(sellTicket > 0) trade.OrderDelete(sellTicket);
      g_orbState = "Gagal memasang pasangan OCO: BUY=" + buyErr + " SELL=" + (sellOK ? "OK" : trade.ResultRetcodeDescription());
      return;
   }

   g_orbRangeStart = rangeStart; g_orbRangeEnd = rangeEnd; g_orbExpiry = expiry;
   g_orbHigh = hi; g_orbLow = lo; g_orbBuyTicket = buyTicket; g_orbSellTicket = sellTicket;
   GlobalVariableSet(dayKey, 1.0);
      GlobalVariableSet(dayKey + "_FILLED", 0.0);
   g_orbDone = true;
   ORBDrawRange();
   g_orbState = StringFormat("OCO aktif: High %s Low %s | BuyStop %s (%.2f lot) / SellStop %s (%.2f lot) | expiry %s",
                             Px(hi), Px(lo), Px(buyEntry), buyVolume, Px(sellEntry), sellVolume,
                             TimeToString(expiry, TIME_DATE|TIME_MINUTES));
   Queue("🟠 <b>ORB RANGE SIAP</b> | " + sym + "\n" + HtmlSafe(g_orbState) +
         "\nPending GTC; expiry dikelola EA secara lokal. OCO client-side.");
}

void ORBRestoreState()
{
   datetime now = TimeTradeServer(), rs = 0, re = 0, ex = 0;
   string key = "";
   if(!ORBGetWindow(now, rs, re, ex, key)) return;
   g_orbKey = key;
   g_orbDone = (GlobalVariableCheck(key) && GlobalVariableGet(key) > 0.0);
   if(GlobalVariableCheck(key + "_RANGE_START")) g_orbRangeStart = (datetime)GlobalVariableGet(key + "_RANGE_START");
   if(GlobalVariableCheck(key + "_RANGE_END"))   g_orbRangeEnd = (datetime)GlobalVariableGet(key + "_RANGE_END");
   if(GlobalVariableCheck(key + "_EXPIRY"))      g_orbExpiry = (datetime)GlobalVariableGet(key + "_EXPIRY");
   if(GlobalVariableCheck(key + "_HIGH"))        g_orbHigh = GlobalVariableGet(key + "_HIGH");
   if(GlobalVariableCheck(key + "_LOW"))         g_orbLow = GlobalVariableGet(key + "_LOW");
   ORBFindPendingTickets();
   if(g_orbHigh > g_orbLow) ORBDrawRange();
}

void ORBManagePositions()
{
   if(!InpORBEnable || !InpORBBreakevenEnable || g_orbHigh <= g_orbLow) return;
   MqlTick tick;
   if(!SymbolInfoTick(sym, tick)) return;
   double range = g_orbHigh - g_orbLow;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || PositionGetString(POSITION_SYMBOL) != sym ||
         PositionGetInteger(POSITION_MAGIC) != g_orbMagic) continue;
      int dir = PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1;
      double entry = PositionGetDouble(POSITION_PRICE_OPEN);
      double oldSL = PositionGetDouble(POSITION_SL);
      double price = dir > 0 ? tick.bid : tick.ask;
      double moved = dir * (price - entry);
      if(moved < range * InpORBBETriggerRange) continue;
      double newSL = NormPrice(entry + dir * range * InpORBBELockRange);
      bool improves = oldSL <= 0.0 || dir * (newSL - oldSL) > SymbolInfoDouble(sym, SYMBOL_POINT);
      if(improves && dir * (price - newSL) > StopsDist())
         trade.PositionModify(ticket, newSL, PositionGetDouble(POSITION_TP));
   }
}

void ORBProcess()
{
   if(!InpORBEnable) { g_orbState = "ORB tersedia tetapi nonaktif"; return; }
   ORBFindPendingTickets();
   if(g_orbMagic == 0) g_orbMagic = InpMagic + InpORBMagicOffset;
   datetime now = TimeTradeServer();
   datetime rs = 0, re = 0, ex = 0; string activeKey = "";
   if(ORBGetWindow(now, rs, re, ex, activeKey) && activeKey != g_orbKey)
   {
      g_orbKey = activeKey;
      g_orbHigh = 0.0; g_orbLow = 0.0;
      g_orbRangeStart = 0; g_orbRangeEnd = 0; g_orbExpiry = 0;
      g_orbBuyTicket = 0; g_orbSellTicket = 0;
      ORBRestoreState();
   }
   // Rehidrasi ticket/range agar restart terminal tidak menghilangkan state.
   if(g_orbHigh <= 0.0 && GlobalVariableCheck(g_orbKey + "_HIGH")) ORBRestoreState();
   if(ORBHasOpenPosition())
   {
      ORBDeletePending(true, true); // OCO: posisi fill -> hapus order lawan/semua sisa pending
      GlobalVariableSet(g_orbKey + "_FILLED", 1.0);
      g_orbState = "Posisi ORB aktif; OCO membatalkan pending lawan";
   }
   if(g_orbExpiry > 0 && now >= g_orbExpiry && ORBHasPendingOrders())
   {
      ORBDeletePending(true, true);
      g_orbState = "Pending ORB dihapus oleh expiry lokal server-time";
   }
   if(!g_orbDone && !ORBHasOpenPosition()) ORBCreateOrders();
   ORBManagePositions();
}

string BuildORBReport(const bool html)
{
   string b = html ? "<b>" : "", e = html ? "</b>" : "";
   string s = "\n🟠 " + b + "OPENING RANGE BREAKOUT" + e + "\n";
   s += "Status: " + g_orbState + "\n";
   if(g_orbHigh > g_orbLow)
      s += StringFormat("Range M15: High %s | Low %s | Width %.2f\nExpiry local: %s\n",
                        Px(g_orbHigh), Px(g_orbLow), g_orbHigh - g_orbLow,
                        g_orbExpiry > 0 ? TimeToString(g_orbExpiry, TIME_DATE|TIME_MINUTES) : "N/A");
   s += "Server-time range, closed M15 bars, one setup/day persisted via terminal Global Variables.\n";
   s += "OCO is client-side; pending orders use GTC and EA deletes at local expiry. On netting, scalp is paused while ORB pending exists if option is enabled.\n";
   return s;
}


//+------------------------------------------------------------------+
//| EVENT                                                            |
//+------------------------------------------------------------------+
int OnInit()
{
   sym = _Symbol;
   if(StringCompare(sym, "BTCUSDm", false) != 0 || _Period != PERIOD_M1)
   { Alert("EA hybrid ini khusus simbol Exness BTCUSDm dan wajib dipasang pada chart BTCUSDm M1."); return INIT_FAILED; }
   string currency = AccountInfoString(ACCOUNT_CURRENCY);
   if(currency != "USD")
   { Alert("EA BTCUSDm Standard memerlukan akun bermata uang USD. Akun USC/EUC atau mata uang lain tidak didukung oleh varian ini."); return INIT_FAILED; }
   g_cur = 1.0;
   g_lot = InpLot;
   g_spreadSampleCount = 0;
   g_spreadRecentSampleCount = 0;
   g_spreadSampleNext = 0;
   g_lastSpreadSample = 0;
   g_spreadMedian = 0.0;
   g_dynamicSpreadLimit = InpMaxSpread;
   g_currentSpread = 0.0;
   g_weekendMode = IsWeekendServerTime(); // informational label only; never gates trading or risk
   g_lastBuyEvaluation = "Belum ada evaluasi BUY";
   g_lastSellEvaluation = "Belum ada evaluasi SELL";
   double expectedContract = 1.0; // Exness BTCUSDm Standard: 1 BTC per 1.00 lot
   double serverContract = SymbolInfoDouble(sym, SYMBOL_TRADE_CONTRACT_SIZE);
   if(serverContract <= 0.0 || MathAbs(serverContract - expectedContract) > 0.000001)
   { Alert(StringFormat("Contract size BTCUSDm tidak sesuai. Diharapkan %.2f BTC/lot, server memberi %.8f. EA dihentikan agar risiko tidak salah.", expectedContract, serverContract)); return INIT_FAILED; }
   if(!MQLInfoInteger(MQL_TESTER) && !InpAllowReal &&
      AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_REAL)
   { Alert("Akun REAL dikunci. Ubah InpAllowReal=true setelah uji DEMO."); return INIT_FAILED; }
   if(TPMinUSD() <= 0.0 || TPMaxUSD() < TPMinUSD() || InpMaxRiskUSD <= CostUSD() || InpMinRR <= 0.0 ||
      InpMaxCostToTPPct <= 0.0 || InpMaxCostToTPPct > 1.0 || InpSLM5ATR <= 0.0 ||
      InpCommissionPerLotUSD < 0.0 || InpSlipReserveUSD < 0.0 ||
      InpProgressCheckMin < 0 || InpMinProgressPct < 0.0 || InpMinProgressPct > 1.0 ||
      InpTickConfirmSec < 0 || InpTickConfirmMinMovePoints < 0.0 ||
      InpNewsBeforeMin < 0 || InpNewsAfterMin < 0 || InpNewsPostCooldownSec < 0 || InpNewsLookAheadHours < 1 ||
      InpNewsNotifyWithinHours < 0 || InpPanelWidth < 260 || InpPanelHeight < 180 ||
      InpPanelFontSize < 7 || StringLen(InpJournalFileName) < 5 ||
      InpMaxM5CounterScore < 0.0 || InpMaxM15CounterScore < 0.0 || InpMaxH1CounterScore < 0.0 ||
      InpH1AbsoluteHardBlock <= InpMaxH1CounterScore || InpH1AbsoluteHardBlock > 1.0 ||
      InpCountertrendMinFastBias < 1 || InpCountertrendMinFastBias > 100 ||
      InpCountertrendMinM1Score < 0.0 || InpCountertrendMinM1Score > 1.0 ||
      InpCountertrendMinM5Score < 0.0 || InpCountertrendMinM5Score > 1.0 ||
      InpCountertrendMaxM15Against < 0.0 || InpCountertrendMaxM15Against > 1.0 ||
      InpCountertrendRiskFactor <= 0.0 || InpCountertrendRiskFactor > 1.0 ||
      InpCountertrendMinADX < 0.0 || InpCountertrendMinADX > 100.0 ||
      InpMinADX < 0.0 || InpHardMinADX < 0.0 || InpHardMinADX > InpMinADX ||
      InpLowADXRiskFactor <= 0.0 || InpLowADXRiskFactor > 1.0 ||
      InpTargetObstacleBufferATR < 0.0 || InpTargetObstacleBufferATR > 0.50 ||
      InpAccountMaxSymbolPositions < 0 ||
      InpAccountMaxSymbolRiskUSD < 0.0 ||
      InpMaxRiskEquityPct < 0.0 || InpMaxRiskEquityPct > 100.0 ||
      InpAccountMaxSymbolRiskEquityPct < 0.0 || InpAccountMaxSymbolRiskEquityPct > 100.0 ||
      InpSpreadLookbackMin < 1 || InpSpreadSampleSec < 1 || InpSpreadWarmupSamples < 3 ||
      InpSpreadWarmupSamples > 720 || InpMaxSpreadVsMedian <= 1.0 ||
      InpWeekendRiskFactor <= 0.0 || InpWeekendRiskFactor > 1.0 ||
      InpWeekendMaxSpreadVsMedian <= 1.0 ||
      InpBreakoutLookbackBars < 3 || InpBreakoutDisplacementATR <= 0.0 ||
      InpBreakoutCloseExtremePct <= 0.5 || InpBreakoutCloseExtremePct > 1.0 ||
      InpBreakoutRetestATR <= 0.0 || InpBreakoutExpiryMin <= 0 || InpSweepDisplacementATR <= 0.0 ||
      InpMinM5DirectionalScore < 0.0 || InpMinM5DirectionalScore > 1.0 ||
      InpM15NoTradeZoneATR < 0.0 || InpM15NoTradeZoneATR > 5.0 ||
      InpMaxM15CounterScore > 1.0 ||
      InpM15CounterMinFastBias < 0 || InpM15CounterMinFastBias > 100 ||
      InpM15CounterMinM5Score < 0.0 || InpM15CounterMinM5Score > 1.0 ||
      InpM15NeutralBand < 0.0 || InpM15NeutralBand > InpMaxM15CounterScore ||
      InpM15CounterRiskFactor <= 0.0 || InpM15CounterRiskFactor > 1.0 ||
      InpM1MomentumMinBodyATR <= 0.0 || InpM1MomentumStrongBodyATR < InpM1MomentumMinBodyATR ||
      InpM1MomentumMaxBodyATR < InpM1MomentumStrongBodyATR ||
      InpM1MomentumMinBodyRange <= 0.0 || InpM1MomentumMinBodyRange > 1.0 ||
      InpM1MomentumCloseExtremePct < 0.50 || InpM1MomentumCloseExtremePct > 1.0 ||
      InpM1MomentumMinRelativeVolume <= 0.0 || InpM1MomentumMaxEMADistATR <= 0.0 ||
      InpM1MinM5ContextScore < -1.0 || InpM1MinM5ContextScore > 1.0 ||
      InpM1MomentumSLATR <= 0.0 || InpM1MomentumM5SLFloorATR <= 0.0 ||
      InpM1TransitionMaxM5CounterScore <= 0.0 || InpM1TransitionMaxM5CounterScore > 1.0 ||
      InpM1TransitionMinM15AlignedScore < -0.50 || InpM1TransitionMinM15AlignedScore > 1.0 ||
      InpM1TransitionMinH1AlignedScore < -0.90 || InpM1TransitionMinH1AlignedScore > 1.0 ||
      InpM1TransitionMinADX < 0.0 || InpM1TransitionMinADX > 100.0 ||
      InpM1TransitionMinBodyATR <= 0.0 || InpM1TransitionMinRelativeVolume <= 0.0 ||
      InpM1TransitionRiskFactor < 0.10 || InpM1TransitionRiskFactor > 1.0 ||
      InpM1PrimaryMinBodyATR <= 0.0 || InpM1PrimaryMinCloseLocation < 0.50 || InpM1PrimaryMinCloseLocation > 1.0 ||
      InpM1PrimaryMinRelativeVolume <= 0.0 || InpM1PrimaryHardMinRelativeVolume < 0.0 ||
      InpM1PrimaryPullbackATR <= 0.0 || InpM1PrimarySweepWickPct <= 0.0 || InpM1PrimarySweepWickPct > 1.0 ||
      InpM1PrimaryStructureBars < 2 || InpM1PrimaryStructureBars > 5 ||
      StringLen(InpM1RecorderFilePrefix) < 3 ||
      InpSweepEarlyDisplacementATR <= 0.0 || InpSweepEarlyMinBodyRange <= 0.0 || InpSweepEarlyMinBodyRange > 1.0 ||
      InpBreakoutContinuationLookbackBars < 2 || InpBreakoutContinuationLookbackBars > 8 ||
      InpBreakoutContinuationBodyATR <= 0.0 || InpBreakoutContinuationMaxBodyATR < InpBreakoutContinuationBodyATR ||
      InpBreakoutContinuationCloseExtremePct < 0.50 || InpBreakoutContinuationCloseExtremePct > 1.0 ||
      InpBreakoutContinuationMinRelativeVolume <= 0.0 ||
      InpRetryIntervalSec < 0 || InpRetryIntervalSec > 15 ||
      InpVolumeAverageBars < 5 || InpVolumeAverageBars > 100 ||
      InpRelativeVolumeRegimeBars < 20 || InpRelativeVolumeRegimeBars > 50 ||
      InpRelativeVolumeMinRegimeFactor < 0.50 || InpRelativeVolumeMinRegimeFactor > 1.00 ||
      InpRelativeVolumeMaxRegimeFactor < 1.00 || InpRelativeVolumeMaxRegimeFactor > 1.50 ||
      InpMinRelativeTickVolume <= 0.0 || InpSweepMinRelativeTickVolume <= 0.0 ||
      InpMomentumMinRelativeTickVolume <= 0.0 || InpBreakoutRelativeTickVolume <= 0.0 ||
      InpRetestMinRelativeTickVolume < 0.0 ||
      InpHybridHardFloorEnable && (InpHardFloorMultiplier <= 1.0 || InpHardFloorMultiplier > 5.0) ||
      InpCML_ForwardBars < 1 || InpCML_ForwardBars > 96 ||
      InpCML_MaxPendingSamples < 16 || InpCML_MaxPendingSamples > 512 ||
      InpCML_MaxBackfillBars < 100 || InpCML_MaxBackfillBars > 20000 ||
      InpCML_BackfillChunkBars < 50 || InpCML_BackfillChunkBars > 1000 ||
      InpCML_MinSamplesForAdaptation < 10 || InpCML_MinSamplesForAdaptation > 1000 ||
      InpCML_ShadowTPATR <= 0.0 || InpCML_ShadowVirtualSLATR <= 0.0 ||
      InpCML_ShadowHardFloorMultiple < 1.0 || InpCML_ShadowHardFloorMultiple > 5.0 ||
      StringLen(InpCML_FilePrefix) < 3)
   { Alert("Input TP/risiko/filter struktur tidak valid; periksa parameter baru dan lama."); return INIT_PARAMETERS_INCORRECT; }
   double step = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
   if(step <= 0.0 || g_lot < SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN) ||
      g_lot > SymbolInfoDouble(sym, SYMBOL_VOLUME_MAX) ||
      MathAbs(g_lot / step - MathRound(g_lot / step)) > 1e-8)
   { Alert("Lot tidak sesuai aturan broker"); return INIT_PARAMETERS_INCORRECT; }

   ENUM_TIMEFRAMES tfs[TF_N] = {PERIOD_M1, PERIOD_M5, PERIOD_M15, PERIOD_H1, PERIOD_H4, PERIOD_D1};
   string names[TF_N] = {"M1", "M5", "M15", "H1", "H4", "D1"};
   for(int i = 0; i < TF_N; i++)
   {
      g_tf[i].tf = tfs[i];
      g_tf[i].name = names[i];
      g_tf[i].valid = false;
      g_tf[i].hFast = iMA(sym, tfs[i], 9, 0, MODE_EMA, PRICE_CLOSE);
      g_tf[i].hSlow = iMA(sym, tfs[i], 21, 0, MODE_EMA, PRICE_CLOSE);
      g_tf[i].hATR  = iATR(sym, tfs[i], 14);
      g_tf[i].hRSI  = iRSI(sym, tfs[i], 7, PRICE_CLOSE);
      if(g_tf[i].hFast == INVALID_HANDLE || g_tf[i].hSlow == INVALID_HANDLE ||
         g_tf[i].hATR == INVALID_HANDLE || g_tf[i].hRSI == INVALID_HANDLE)
         return INIT_FAILED;
   }

   g_hADX = iADX(sym, PERIOD_M5, 14);
   if(g_hADX == INVALID_HANDLE) return INIT_FAILED;
   g_hSMCOBATR = iATR(sym, InpSMCOrderBlockTF, 14);
   if(g_hSMCOBATR == INVALID_HANDLE && InpSMCEnable && InpSMCShowOrderBlocks)
      Print("SMC OB ATR handle tidak tersedia; zona OB akan memakai fallback point.");

   g_orbMagic = InpMagic + InpORBMagicOffset;
   trade.SetExpertMagicNumber((ulong)InpMagic);
   trade.SetDeviationInPoints((ulong)InpDeviation);
   trade.SetTypeFillingBySymbol(sym);
   trade.SetAsyncMode(false);
   RestoreStealthStops();
   g_bookSubscribed = MarketBookAdd(sym);
   if(!g_bookSubscribed)
      Print("DOM/L2 tidak tersedia untuk ", sym, " pada feed broker; bagian L2 akan ditandai N/A.");
   if(InpArrowKeysEnable)
   {
      g_prevKeyboardControl = ChartGetInteger(0, CHART_KEYBOARD_CONTROL);
      g_keyboardControlCaptured = true;
      ChartSetInteger(0, CHART_KEYBOARD_CONTROL, false);
   }

   if(_Period == PERIOD_M1 && !MQLInfoInteger(MQL_TESTER))
   {
      ChartIndicatorAdd(0, 0, g_tf[0].hFast);
      ChartIndicatorAdd(0, 0, g_tf[0].hSlow);
      ChartSetInteger(0, CHART_MODE, CHART_CANDLES);
      ChartSetInteger(0, CHART_SHIFT, true);
   }

   double ask = SymbolInfoDouble(sym, SYMBOL_ASK);
   double need = 0.0;
   if(OrderCalcMargin(ORDER_TYPE_BUY, sym, g_lot, ask, need))
   {
      PrintFormat("Exness Standard USD | Lot %.2f | P/L per perubahan harga 1.00 = %.4f USD | contract size server %.2f BTC/lot (expected %.2f) | margin %.2f %s | free margin %.2f %s",
                  g_lot, ValuePerDollar(ask), SymbolInfoDouble(sym, SYMBOL_TRADE_CONTRACT_SIZE), expectedContract,
                  need, MoneyUnit(), AccountInfoDouble(ACCOUNT_MARGIN_FREE), MoneyUnit());
      if(need * 1.2 > AccountInfoDouble(ACCOUNT_MARGIN_FREE))
         Alert(StringFormat("Margin kurang: butuh sekitar %.2f %s. Cek leverage akun.", need * 1.2, MoneyUnit()));
   }

   ArrayInitialize(g_cnt, 0);
   g_day = DayStart();

   double initialPositionNet = 0.0;
   bool initialPositionFound = false;
   if(InpJournalEnable)
      RefreshJournalStats(0, initialPositionNet, initialPositionFound);

   MqlRates initM5[];
   ArraySetAsSeries(initM5, true);
   if(CopyRates(sym, PERIOD_M5, 1, 1, initM5) == 1)
      g_lastReportBar = initM5[0].time;
   else
      g_lastReportBar = iTime(sym, PERIOD_M5, 1);
   UpdateMarketAnalytics();
   g_lastAnalyticsUpdate = TimeLocal();
   UpdateSMCToolkit();
   ORBRestoreState();

   if(!CMLInitialize())
   {
      g_cmlOperational = false;
      g_cmlStorageHealthy = false;
      string cmlWarning = "CML recorder tidak dapat diinisialisasi: " + g_cmlStatus;
      Print(cmlWarning);
      if(InpCML_BlockTradingOnStorageError)
      {
         Alert(cmlWarning + ". Fail-closed aktif; EA tidak dijalankan.");
         return INIT_FAILED;
      }
      Alert(cmlWarning + ". Trading tetap berjalan; data CML tidak direkam sampai storage pulih.");
   }
   if(InpM1RecorderEnable && !M1RecorderInitialize())
      Print("M1 recorder tidak dapat diinisialisasi; trading tetap berjalan. Periksa MQL5/Files: ", GetLastError());

   if(!EventSetTimer(1))
   {
      Print("Gagal mengaktifkan timer EA. Error=", GetLastError());
      return INIT_FAILED;
   }
   RefreshNews(true);
   if(InpTgEnable && !TgReady() && !MQLInfoInteger(MQL_TESTER))
      Print("Telegram belum aktif: isi token dan chat ID di Inputs");
   Queue(StringFormat(
      "🚀 <b>BTCUSDm v5.56 | M1 PRIMARY EXECUTION + M5 STRUCTURE + M15/H1 CONTEXT + HYBRID HARD FLOOR aktif</b> di %s\n"
      "Chart TF: M1 | Signal: closed M1 candle | Structure: closed M5 | Context: M15/H1 | Akun: %s | Lot: %.2f lot | Contract: %.2f\n"
      "Engines: M1 primary (pullback/breakout/sweep/momentum) + M5 structural fallback | M1 transition: %s (M5 cap %.2f / M15 %.2f / H1 %.2f / risk x%.2f)\n"
      "M15 neutral band: -%.2f | ADX hard/normal: %.1f/%.1f\n"
      "Trading window: 24/7 | Tidak ada filter jam/hari/sesi; blokir hanya news high-impact USD + gate risiko/biaya/broker\n"
      "Continuous Market Learning: %s | Storage fail-closed: %s | Forward horizon: %d candle M5 | Backfill cap/chunk: %d/%d | Recorder files: %s / %s\n"
      "Daily loss cap: NONE | Daily scalping trade cap: NONE\n"
      "Adaptive H1: %s | Dual direction: %s\n"
      "Dynamic spread/weekend: %s | Account symbol max positions: %s\n"
      "Account risk guard: positions + pending orders | unprotected foreign SL blocks: %s\n"
      "Risk cap: %.2f%% equity / max %.2f USD | Account cap: %.2f%% equity / max %.2f USD\n"
      "Stop loss mode: %s\n"
      "Journal per Magic: %s\n"
      "Closed positions: %d | Win rate: %.2f%%\n"
      "Accumulated P/L: %.2f %s",
      sym, MoneyUnit(), g_lot, SymbolInfoDouble(sym, SYMBOL_TRADE_CONTRACT_SIZE),
      InpM1TransitionEnable ? "ON" : "OFF", InpM1TransitionMaxM5CounterScore,
      InpM1TransitionMinM15AlignedScore, InpM1TransitionMinH1AlignedScore, InpM1TransitionRiskFactor,
      InpM15NeutralBand, InpHardMinADX, InpMinADX,
      g_cmlOperational ? "ACTIVE" : "OFF/ERROR",
      InpCML_BlockTradingOnStorageError ? "ON" : "OFF", InpCML_ForwardBars,
      InpCML_MaxBackfillBars, InpCML_BackfillChunkBars, g_cmlMarketFile, g_cmlSetupFile,
      InpAdaptiveH1Filter ? "ON" : "OFF", InpEvaluateOppositeDirection ? "ON" : "OFF",
      InpDynamicSpreadEnable ? "ON" : "OFF",
      InpAccountMaxSymbolPositions > 0 ? IntegerToString(InpAccountMaxSymbolPositions) : "OFF / RISK-BASED",
      InpBlockIfExistingPositionNoSL ? "ON" : "OFF",
      InpMaxRiskEquityPct, InpMaxRiskUSD, InpAccountMaxSymbolRiskEquityPct,
      InpAccountMaxSymbolRiskUSD,
      InpStealthSL ? (InpHybridHardFloorEnable ? "HYBRID VIRTUAL + HARD FLOOR" : "VIRTUAL ONLY - terminal online wajib") : "HARD BROKER",
      InpJournalSeparateMagicFiles ? "ON" : "OFF", g_journalClosedPositions,
      JournalWinRate(), g_journalAccumulatedNet, MoneyUnit()));
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   if(InpCML_Enable) GlobalVariablesFlush();
   EventKillTimer();
   if(g_bookSubscribed) MarketBookRelease(sym);
   if(g_keyboardControlCaptured) ChartSetInteger(0, CHART_KEYBOARD_CONTROL, g_prevKeyboardControl);
   IndicatorRelease(g_hADX);
   if(g_hSMCOBATR != INVALID_HANDLE) IndicatorRelease(g_hSMCOBATR);
   ObjectDelete(0, "SC5_SUP");
   ObjectDelete(0, "SC5_RES");
   if(g_infoCanvasCreated)
   {
      g_infoCanvas.Destroy();
      g_infoCanvasCreated = false;
   }
   ObjectDelete(0, "SC5_INFO_PANEL");
   for(int i = 0; i < TF_N; i++)
   {
      IndicatorRelease(g_tf[i].hFast);
      IndicatorRelease(g_tf[i].hSlow);
      IndicatorRelease(g_tf[i].hATR);
      IndicatorRelease(g_tf[i].hRSI);
   }
   Comment("");
}

bool IsTemporaryRetryBlock(const int result)
{
   if(result == R_SPREAD || result == R_TICK) return true;
   if(result != R_LIMIT) return false;
   return (StringFind(g_status, "Posisi EA ini masih terbuka") >= 0 ||
           StringFind(g_status, "Proteksi akun:") >= 0 ||
           StringFind(g_status, "Cooldown singkat setelah posisi ditutup") >= 0);
}

void OnTick()
{
   MqlTick tick;
   if(!SymbolInfoTick(sym, tick) || tick.bid <= 0.0 || tick.ask <= tick.bid) return;

   ManagePositions(tick);
   if(InpORBEnable) ORBManagePositions();
   StoreTick(tick);
   UpdateSpreadModel(tick);

   if(DayStart() != g_day)
   {
      g_day = DayStart();
      ArrayInitialize(g_cnt, 0);
   }

   // Structural model and CML remain synchronized to completed M5 candles.
   datetime currentM5Bar = iTime(sym, PERIOD_M5, 0);
   if(currentM5Bar > 0 && currentM5Bar != g_bar)
   {
      g_bar = currentM5Bar;
      UpdateModel();
      CMLProcessClosedBar(tick);
      g_m5FallbackAvailable = true;
   }

   // Trading engine is scheduled from M1. A signal uses the last closed M1
   // candle and is evaluated during the first part of the new M1 candle.
   datetime currentM1Bar = iTime(sym, PERIOD_M1, 0);
   datetime closedM1Bar = iTime(sym, PERIOD_M1, 1);
   if(currentM1Bar <= 0 || closedM1Bar <= 0) return;

   if(currentM1Bar != g_entryCycleBar)
   {
      // A temporary block that lasted until the M1 candle rolled over is
      // finalized against the signal candle that generated it.
      if(g_entryCycleBar > 0 && !g_barDone)
      {
         int previousResult = (g_pending >= 0 ? g_pending : R_FILTER);
         if(g_pending < 0)
         {
            g_executionStage = "MODEL_NOT_READY";
            if(g_status == "" || g_status == "Menunggu data")
               g_status = "MODEL_NOT_READY | Riwayat M1/M5/M15/H1 belum lengkap dalam jendela evaluasi";
         }
         g_cnt[previousResult]++;
         g_lastExecutionStatus = CMLExecutionResultName(previousResult) + " | " + g_status;
         CMLRecordExecutionDecision(g_m1SignalBarTime, previousResult, tick);
         M1RecorderAppendDecision(g_m1SignalBarTime, previousResult, tick);
      }

      g_entryCycleBar = currentM1Bar;
      g_m1SignalBarTime = closedM1Bar;
      g_barDone = false;
      g_pending = -1;
      g_m1RefreshOnly = false;
      g_lastSelectedSetup = "NONE";
      g_lastSelectedDirection = 0;
      UpdateModel();
      M1RecorderAppendMarketBar(closedM1Bar, tick);
   }

   CheckSpike(tick);
   if(g_barDone) return;
   if(g_pending >= 0 && InpRetryIntervalSec > 0 &&
      TimeCurrent() - g_lastEntryAttemptTime < InpRetryIntervalSec)
      return;

   int entryWindow = (int)MathMax(5, MathMin(59, InpEntryWindowSec));
   if(TimeCurrent() - g_entryCycleBar > entryWindow)
   {
      int finalResult = (g_pending >= 0 ? g_pending : R_FILTER);
      if(g_pending < 0)
      {
         g_executionStage = "MODEL_NOT_READY";
         if(g_status == "" || g_status == "Menunggu data")
            g_status = "MODEL_NOT_READY | Riwayat M1/M5/M15/H1 belum lengkap dalam jendela evaluasi";
      }
      g_cnt[finalResult]++;
      g_lastExecutionStatus = CMLExecutionResultName(finalResult) + " | " + g_status;
      CMLRecordExecutionDecision(g_m1SignalBarTime, finalResult, tick);
      M1RecorderAppendDecision(g_m1SignalBarTime, finalResult, tick);
      g_m5FallbackAvailable = false;
      Print("M1 entry window closed: ", g_status);
      g_barDone = true;
      return;
   }

   UpdateModel();
   if(!g_ready)
   {
      g_status = "History M1/M5/M15/H1 sedang disinkronkan";
      return; // retry inside this M1 window; no signal is fabricated
   }

   int result = TryEntry(tick);
   g_lastEntryAttemptTime = TimeCurrent();
   if(InpRetryTemporaryBlocksWithinM5 && IsTemporaryRetryBlock(result))
   {
      g_pending = result;
      return; // spread, tick, cooldown and position locks may clear within this M1 candle
   }

   // A final decision consumes this M5 structural opportunity. M1 continues
   // to be scanned every minute, but the same M5 pattern is not re-traded 5x.
   g_m5FallbackAvailable = false;
   g_lastExecutionStatus = CMLExecutionResultName(result) + " | " + g_status;
   CMLRecordExecutionDecision(g_m1SignalBarTime, result, tick);
   M1RecorderAppendDecision(g_m1SignalBarTime, result, tick);
   g_cnt[result]++;
   g_barDone = true;
   g_pending = -1;
   PrintFormat("M1 ENTRY EVALUATION %s | M1 ATR=%.2f | M5 ATR=%.2f | M5/M15/H1=%.2f/%.2f/%.2f | ADX_M5=%.1f | spread=%.2f | %s",
               TimeToString(g_m1SignalBarTime, TIME_DATE|TIME_MINUTES),
               g_tf[0].atr, g_tf[1].atr, g_tf[1].score, g_tf[2].score, g_tf[3].score,
               g_adx, tick.ask - tick.bid, g_status);
}

void OnTimer()
{
   // SMC diperbarui periodik dari candle tertutup; tidak memindai seluruh history setiap tick.
   if(InpSMCEnable && (g_lastSMCUpdate == 0 || TimeLocal() - g_lastSMCUpdate >= MathMax(5, InpSMCUpdateSeconds)))
      UpdateSMCToolkit();
   if(InpORBEnable) ORBProcess();
   RefreshNews(false);
   // Terminal analytics refresh live every 5 seconds; Telegram snapshot is candle-locked.
   if(g_lastAnalyticsUpdate == 0 || TimeLocal() - g_lastAnalyticsUpdate >= 5)
   {
      UpdateMarketAnalytics();
      g_lastAnalyticsUpdate = TimeLocal();
   }
   // Continuous recorder is independent of Telegram and trading-session gates.
   if(InpCML_Enable && g_cmlOperational)
   {
      datetime latestClosedBar = iTime(sym, PERIOD_M5, 1);
      if(latestClosedBar > 0 && latestClosedBar > g_cmlLastProcessedBar)
      {
         UpdateModel();
         MqlTick cmlTick;
         if(SymbolInfoTick(sym, cmlTick) && cmlTick.bid > 0.0 && cmlTick.ask > cmlTick.bid)
            CMLProcessClosedBar(cmlTick);
      }
   }
   UpdateChart();
   if(!TgReady()) return;

   // iTime shift=1 is the most recently completed M5 candle, not the running candle.
   datetime closedM5 = iTime(sym, PERIOD_M5, 1);
   if(closedM5 > 0 && g_lastReportBar == 0)
      g_lastReportBar = closedM5;
   else if(closedM5 > 0 && closedM5 > g_lastReportBar &&
           (closedM5 - g_lastReportBar) >= (long)MathMax(5, InpReportMin) * 60)
   {
      if(!g_ready) UpdateModel();
      // Jika history indikator belum siap, jangan tandai candle sudah dilaporkan.
      // Timer akan mencoba lagi sampai data MTF siap.
      if(g_ready)
      {
         g_lastReportBar = closedM5;
         UpdateMarketAnalytics();
         g_lastAnalyticsUpdate = TimeLocal();
         SendReport();
         return;
      }
   }

   if(ArraySize(g_queue) > 0)
   {
      TgText(g_queue[0]);
      ArrayRemove(g_queue, 0, 1);
      return;
   }

   MqlDateTime lt;
   TimeToStruct(ToLocal(TimeCurrent()), lt);
   bool daily = (lt.hour == InpEvalHour && lt.day_of_year != g_evalDay);
   if(daily || (InpEvalEvery > 0 && g_closedSinceEval >= InpEvalEvery))
   {
      if(daily) g_evalDay = lt.day_of_year;
      g_closedSinceEval = 0;
      TgText(BuildEval());
      return;
   }
}

void OnTradeTransaction(const MqlTradeTransaction &trans, const MqlTradeRequest &request,
                        const MqlTradeResult &result)
{
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD || trans.deal == 0)
      return;

   // OCO client-side: ketika salah satu pending ORB terisi, hapus pending lawannya.
   if(HistoryDealSelect(trans.deal))
   {
      string dealSymbolForSL = HistoryDealGetString(trans.deal, DEAL_SYMBOL);
      ENUM_DEAL_ENTRY entryForSL = (ENUM_DEAL_ENTRY)HistoryDealGetInteger(trans.deal, DEAL_ENTRY);
      if(dealSymbolForSL == sym && entryForSL != DEAL_ENTRY_IN)
      {
         ulong closedPositionId = (ulong)HistoryDealGetInteger(trans.deal, DEAL_POSITION_ID);
         if(closedPositionId > 0 && !PositionIdentifierIsOpen(closedPositionId))
            DeleteVirtualStop(closedPositionId);
      }

      string orbDealSymbol = HistoryDealGetString(trans.deal, DEAL_SYMBOL);
      long orbDealMagic = HistoryDealGetInteger(trans.deal, DEAL_MAGIC);
      ENUM_DEAL_ENTRY orbEntry = (ENUM_DEAL_ENTRY)HistoryDealGetInteger(trans.deal, DEAL_ENTRY);
      if(orbDealSymbol == sym && orbDealMagic == g_orbMagic && orbEntry == DEAL_ENTRY_IN)
      {
         ENUM_DEAL_TYPE orbType = (ENUM_DEAL_TYPE)HistoryDealGetInteger(trans.deal, DEAL_TYPE);
         if(orbType == DEAL_TYPE_BUY) ORBDeletePending(false, true);
         else if(orbType == DEAL_TYPE_SELL) ORBDeletePending(true, false);
         GlobalVariableSet(g_orbKey + "_FILLED", 1.0);
         g_orbState = "OCO fill terdeteksi; pending sisi lawan dibatalkan";
         Queue("🟠 <b>ORB OCO FILL</b> | " + sym + "\n" + HtmlSafe(g_orbState));
      }
   }

   // Record every executed BUY/SELL deal on the account (or only BTCUSDm if selected).
   ProcessJournalDeal(trans.deal);

   if(!HistoryDealSelect(trans.deal))
      return;

   string dealSymbol = HistoryDealGetString(trans.deal, DEAL_SYMBOL);
   if(dealSymbol != sym)
      return;

   ENUM_DEAL_TYPE dealType = (ENUM_DEAL_TYPE)HistoryDealGetInteger(trans.deal, DEAL_TYPE);
   if(dealType != DEAL_TYPE_BUY && dealType != DEAL_TYPE_SELL)
      return;

   ENUM_DEAL_ENTRY entryType = (ENUM_DEAL_ENTRY)HistoryDealGetInteger(trans.deal, DEAL_ENTRY);
   if(entryType == DEAL_ENTRY_IN)
      return;

   ulong pid = (ulong)HistoryDealGetInteger(trans.deal, DEAL_POSITION_ID);

   // Use the opening deal's magic so closing a manual position with the arrow
   // manager does not falsely attribute it to this Scalper.
   string originSymbol = dealSymbol;
   long originMagic = (long)HistoryDealGetInteger(trans.deal, DEAL_MAGIC);
   JournalGetOrigin((long)pid, dealSymbol, originMagic, originSymbol, originMagic);
   if(originSymbol != sym || originMagic != InpMagic)
      return;

   double exitPrice = HistoryDealGetDouble(trans.deal, DEAL_PRICE);
   MqlTick closeTick;
   double closeBid = 0.0, closeAsk = 0.0;
   if(SymbolInfoTick(sym, closeTick))
   {
      closeBid = closeTick.bid;
      closeAsk = closeTick.ask;
   }
   long why = HistoryDealGetInteger(trans.deal, DEAL_REASON);
   if(!HistorySelectByPosition(pid))
      return;

   double net = 0.0;
   for(int i = 0; i < HistoryDealsTotal(); i++)
   {
      ulong d = HistoryDealGetTicket(i);
      if(d == 0) continue;
      net += HistoryDealGetDouble(d, DEAL_PROFIT) +
             HistoryDealGetDouble(d, DEAL_SWAP) +
             HistoryDealGetDouble(d, DEAL_COMMISSION) +
             HistoryDealGetDouble(d, DEAL_FEE);
   }

   g_closedSinceEval++;
   net /= g_cur;
   DayStats st;
   GetDayStats(st);
   string cause = (why == DEAL_REASON_TP) ? "Take profit" :
                  ((why == DEAL_REASON_SL) ? "Stop loss / trailing" : "Ditutup EA / manual");

   Queue(StringFormat(
      "%s <b>POSISI DITUTUP</b>\n━━━━━━━━━━━━━━\n<pre>"
      "Hasil        : %.2f %s\n"
      "Exit         : %s\n"
      "Market Bid   : %s\n"
      "Market Ask   : %s\n"
      "Sebab        : %s\n"
      "Hari ini     : %.2f %s\n"
      "Menang hari  : %d/%d\n"
      "Closed total : %d\n"
      "Win rate     : %.2f%%\n"
      "Total P/L    : %.2f %s"
      "</pre>",
      net >= 0.0 ? "✅" : "❌",
      MoneyDisplay(net), MoneyUnit(), Px(exitPrice), Px(closeBid), Px(closeAsk), cause,
      MoneyDisplay(st.net), MoneyUnit(), st.wins, st.trades,
      g_journalClosedPositions, JournalWinRate(),
      g_journalAccumulatedNet, MoneyUnit()));
}
//+------------------------------------------------------------------+
