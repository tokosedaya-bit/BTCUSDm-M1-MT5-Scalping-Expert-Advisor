#property strict
//+------------------------------------------------------------------+
//| BTCUSDm M1 Trading System                                        |
//| Release 5.55                                                     |
//| Modules: M1 execution, market workspace, telemetry, journal,    |
//|          microstructure, Aurum SMC and optional ORB              |
//| Execution rules are inherited from the EABTCUSDm M1 baseline.   |
//+------------------------------------------------------------------+
#property version   "5.55"
#property description "BTCUSDm Exness Standard USD M1 Scalper v5.55 | Market Dashboard | M1 Recorder | SMC | ORB"

#include <Trade/Trade.mqh>
#include <Canvas\Canvas.mqh>

#define VK_LEFT  37
#define VK_UP    38
#define VK_RIGHT 39
#define VK_DOWN  40

input group "=== TRADING ==="
input bool   InpEnableTrading    = true;    // Aktifkan entry otomatis
input bool   InpAllowReal        = true;    // Akun DEMO dan REAL diizinkan; kontrak tetap divalidasi
input long   InpMagic            = 7584701; // Magic number unik untuk EA BTCUSDm
input double InpLot              = 0.01;    // Standard USD lot; contract size divalidasi dari server
input int    InpDeviation        = 100;     // Deviasi (points)
input int    InpMaxPositions     = 1;       // Maksimal posisi terbuka bersamaan; bukan kuota harian

input group "=== TARGET DAN RISIKO (USD) ==="
input double InpTPMinUSD         = 0.40;    // Target bersih minimum USD
input double InpTPMaxUSD         = 3.00;    // Batas target bersih USD
input double InpMaxRiskUSD       = 5.00;    // Risiko maksimum per posisi USD
input double InpMinRR            = 0.80;    // Minimum reward/risk bersih
input double InpSLATR            = 1.30;    // SL berbasis ATR M1
input double InpTPATR            = 1.15;    // TP berbasis ATR M1
input double InpMaxTPATR         = 4.00;    // Tolak jika TP lebih jauh dari ATR x ini
input double InpCommissionPerLotUSD = 0.0;  // Komisi round-turn per lot, USD
input double InpSlipReserveUSD   = 0.05;   // Cadangan slippage USD

input group "=== FILTER ==="
input double InpMaxSpread        = 250.00;    // Batas spread harga dalam USD; rasio terhadap TP tetap aktif
input double InpMaxSpreadToTP    = 0.60;    // Spread maksimum dibanding jarak TP
input double InpMinSLSpread      = 2.00;    // SL minimal sekian kali spread
input int    InpMinBias          = 10;      // Lebih fleksibel; multi-timeframe tetap dihitung
input double InpRSIMax           = 84.0;    // Filter RSI lebih longgar
input double InpMaxEMADistATR    = 3.50;    // Anti-kejar harga, lebih fleksibel
input double InpSpikeATR         = 4.00;    // Lewati candle ekstrem
input int    InpEntryWindowSec   = 55;      // Evaluasi tiap candle M1, retry sampai 55 detik

input group "=== FREKUENSI: SCAN SETIAP CANDLE M1 ==="
input int    InpCooldownSec      = 15;      // Jeda singkat setelah posisi ditutup; bukan batas harian

input group "=== MANAJEMEN POSISI ==="
input double InpBEAt             = 0.60;    // Break-even saat progres TP mencapai
input double InpTrailAt          = 0.80;    // Trailing saat progres TP mencapai
input double InpTrailGap         = 0.30;    // Jarak trailing (porsi jarak TP)
input int    InpMaxHoldMin       = 15;      // Tutup paksa setelah (menit, 0 = mati)

input group "=== KETEPATAN ENTRY (FLEKSIBEL) ==="
input bool   InpUsePullback      = true;    // Setup pullback EMA
input bool   InpUseBreakout      = true;    // Setup breakout
input bool   InpUseSweep         = true;    // Setup sweep reversal
input bool   InpUseMomentum      = true;    // Setup momentum continuation tambahan
input double InpMinADX           = 8.0;    // ADX lebih fleksibel kecuali spike/sweep
input int    InpTickConfirmSec   = 0;       // 0=nonaktif; evaluasi arah tetap dari candle M1 tertutup

input group "=== MODE SPIKE ==="
input bool   InpSpikeMode        = true;    // Cari pullback setelah spike
input int    InpSpikeSec         = 15;      // Jendela deteksi (detik)
input double InpSpikeTrigATR     = 1.00;    // Gerak minimal = ATR M1 x nilai ini
input int    InpSpikeWaitSec     = 120;      // Batas menunggu pullback (detik)

input group "=== WAKTU DAN BERITA ==="
input int    InpTzOffset         = 7;       // Zona waktu Anda (WIB = 7)
input string InpBlockHours       = "";      // Jam diblokir, contoh: 3,4,5
input bool   InpNewsFilter       = true;    // Hindari berita USD berdampak tinggi
input int    InpNewsBeforeMin    = 30;      // Menit sebelum berita
input int    InpNewsAfterMin     = 15;      // Menit sesudah berita

input group "=== JAM PASAR KRIPTO / JEDA BROKER ==="
input int    InpStopBeforeCloseMin = 10;  // Stop entry sebelum pasar jeda (menit)
input int    InpCloseBeforeBreakMin = 5;  // Tutup posisi sebelum pasar jeda (menit)
input int    InpWaitAfterOpenMin = 5;    // Tunggu setelah pasar buka lagi (menit)
input bool   InpCloseOnNews      = true;  // Tutup posisi saat masuk jeda berita

input group "=== EVALUASI ==="
input int    InpEvalDays         = 7;       // Data evaluasi (hari)
input int    InpEvalHour         = 23;      // Jam kirim harian (zona Anda)
input int    InpEvalEvery        = 20;      // Kirim juga tiap sekian trade (0 = mati)
input bool   InpAutoDisable      = false;   // Adaptasi setup opsional; nonaktif default, bukan batas harian


input group "=== WORKSPACE INFORMASI CHART ==="
input bool   InpPanelEnable       = true;       // Tampilkan panel informasi pada chart
input int    InpPanelWidth        = 520;        // Lebar panel dalam pixel
input int    InpPanelHeight       = 620;        // Tinggi panel dalam pixel
input int    InpPanelFontSize     = 8;          // Ukuran huruf panel
input int    InpPanelX            = 8;          // Posisi horizontal panel
input int    InpPanelY            = 18;         // Posisi vertikal panel

input group "=== PENCATATAN MARKET M1 ==="
input bool   InpM1RecorderEnable       = true;  // Rekam market dan kandidat pada candle M1 tertutup
input bool   InpM1RecordMarketBars     = true;  // Simpan OHLC, indikator, spread dan data microstructure
input bool   InpM1RecordSetupCandidates= true;  // Simpan hasil deteksi pola BUY dan SELL tanpa mengubah entry
input bool   InpM1RecorderUseCommonFiles = false; // false: MQL5/Files; true: Terminal/Common/Files
input bool   InpM1RecorderFlushEachRow = true;   // Pastikan baris CSV tersimpan setelah ditulis
input string InpM1RecorderPrefix      = "BTCUSDm_M1_Intelligence_v555"; // Awalan nama file pencatatan

input group "=== TELEGRAM ==="
input bool   InpTgEnable         = true;
input string InpTgToken          = "";      // Masukkan token bot yang aktif melalui Inputs MT5
input string InpTgChatID         = "";      // Masukkan Chat ID melalui Inputs MT5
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
input string InpJournalFileName    = "BTCUSDm_Trade_Journal.csv";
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
int      g_hADX = INVALID_HANDLE;       // ADX M5: dipertahankan untuk aturan entry baseline
int      g_hADX_M1 = INVALID_HANDLE;    // ADX M1: informasi panel dan rekaman saja
double   g_adxM1 = 0.0;
int      g_hSMCOBATR = INVALID_HANDLE;
double   g_adx = 0.0;
long     g_tms[];
double   g_tpx[];
int      g_spDir = 0;
double   g_spBase = 0.0, g_spPeak = 0.0, g_spPull = 0.0;
long     g_spStart = 0, g_spBlock = 0;
int      g_closedSinceEval = 0;
int      g_evalDay = -1;
double   g_lot = 0.01;
double   g_cur = 1.0;          // Akun Standard USD: 1 USD = 1 USD
datetime g_resume = 0;
bool     g_arrowHeld[4];
long     g_prevKeyboardControl = 1;
bool     g_keyboardControlCaptured = false;


// Workspace state.
CCanvas  g_infoCanvas;
bool     g_infoCanvasCreated = false;
string   g_panelRows[];
int      g_panelPage = 0;
int      g_panelRowsPerPage = 1;
int      g_panelWidthUsed = 0, g_panelHeightUsed = 0;
int      g_panelXUsed = 0, g_panelYUsed = 0;

// M1 recorder state. The recorder is observational and never changes order decisions.
bool     g_m1RecorderReady = false;
string   g_m1MarketFile = "";
string   g_m1CandidateFile = "";
string   g_m1DecisionFile = "";
string   g_m1RecorderStatus = "Belum diinisialisasi";
datetime g_m1LastRecordedBar = 0;
datetime g_m1LastDecisionBar = 0;
long     g_m1RecordedBars = 0;
long     g_m1RecordedCandidates = 0;
long     g_m1RecordedDecisions = 0;
long     g_m1RecorderErrors = 0;
string   g_m1LastRecordedBarText = "Belum ada data";
string   g_m1LastDecisionText = "Belum ada evaluasi";

// Lifetime account journal statistics (account currency: USD).
int      g_journalClosedPositions = 0;
int      g_journalWins = 0;
int      g_journalLosses = 0;
int      g_journalBreakeven = 0;
double   g_journalAccumulatedNet = 0.0;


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

// Nilai uang untuk pergerakan harga $1 pada lot yang dipakai
double ValuePerDollar(double price)
{
   double p = 0.0;
   if(!OrderCalcProfit(ORDER_TYPE_BUY, sym, g_lot, price, price + 100.0, p)) return 0.0;
   return p / 100.0 / g_cur;   // OrderCalcProfit USD untuk perubahan harga sebesar 100
}

double TPMinUSD()  { return InpTPMinUSD; }
double TPMaxUSD()  { return InpTPMaxUSD; }
double MaxRiskUSD(){ return InpMaxRiskUSD; }
double CostUSD()
{
   // Input pengguna dan kalkulasi strategi sama-sama menggunakan USD.
   return (InpCommissionPerLotUSD * g_lot + InpSlipReserveUSD);
}

// Nilai internal strategi tetap ekuivalen USD agar perilaku strategi v5.1 tidak berubah.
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
   // M1, M5, M15, H1 wajib ada. H4 dan D1 hanya untuk laporan.
   double adx[];
   bool adxOk = (CopyBuffer(g_hADX, 0, 1, 1, adx) == 1);
   if(adxOk) g_adx = adx[0];

   // ADX M1 is display-only. The entry filter continues to read g_adx from M5.
   double adxM1[];
   if(g_hADX_M1 != INVALID_HANDLE && CopyBuffer(g_hADX_M1, 0, 1, 1, adxM1) == 1)
      g_adxM1 = adxM1[0];

   g_ready = adxOk && g_tf[0].valid && g_tf[1].valid && g_tf[2].valid && g_tf[3].valid;
   if(!g_ready) return;
   // BTC: bobot lebih besar pada orderflow momentum M1/M5, tetap dikonfirmasi M15/H1.
   g_bias = (int)MathRound(100.0 * (0.20 * g_tf[0].score + 0.40 * g_tf[1].score +
                                  0.25 * g_tf[2].score + 0.15 * g_tf[3].score));
   double h4 = g_tf[4].valid ? g_tf[4].score : 0.0;
   double d1 = g_tf[5].valid ? g_tf[5].score : 0.0;
   g_medium = (int)MathRound(100.0 * (0.25 * g_tf[2].score + 0.45 * g_tf[3].score + 0.30 * h4));
   g_long   = (int)MathRound(100.0 * (0.40 * h4 + 0.60 * d1));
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

bool HourBlocked()
{
   if(InpBlockHours == "") return false;
   string part[];
   int n = StringSplit(InpBlockHours, ',', part);
   int h = LocalHour(TimeCurrent());
   for(int i = 0; i < n; i++)
   {
      StringTrimLeft(part[i]);
      StringTrimRight(part[i]);
      if(part[i] != "" && (int)StringToInteger(part[i]) == h) return true;
   }
   return false;
}

// Kalender ekonomi MT5 (tidak tersedia di Strategy Tester)
bool NewsBlocked()
{
   static datetime checked = 0;
   static bool blocked = false;
   if(!InpNewsFilter || MQLInfoInteger(MQL_TESTER)) return false;
   datetime now = TimeTradeServer();
   if(now - checked < 30) return blocked;
   checked = now;
   blocked = false;
   MqlCalendarValue v[];
   CalendarValueHistory(v, now - InpNewsAfterMin * 60, now + InpNewsBeforeMin * 60, NULL, "USD");
   for(int i = 0; i < ArraySize(v); i++)
   {
      MqlCalendarEvent e;
      if(CalendarEventById(v[i].event_id, e) && e.importance == CALENDAR_IMPORTANCE_HIGH)
      { blocked = true; break; }
   }
   return blocked;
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
   for(int i = ArraySize(g_tms) - 1; i >= 0; i--)
      if(g_tms[i] <= nowMs - sec * 1000) return g_tpx[i];
   return 0.0;
}

// Menit tersisa sampai sesi trading jeda atau tutup (-1 = tidak diketahui)
int MinutesToClose()
{
   MqlDateTime d;
   TimeToStruct(TimeTradeServer(), d);
   long now = d.hour * 3600 + d.min * 60 + d.sec;
   datetime from, to;
   for(uint i = 0; SymbolInfoSessionTrade(sym, (ENUM_DAY_OF_WEEK)d.day_of_week, i, from, to); i++)
   {
      if(now < (long)from || now >= (long)to) continue;
      long left = (long)to - now;
      datetime f2, t2;
      // sesi yang menyambung melewati tengah malam
      if((long)to >= 86340 &&
         SymbolInfoSessionTrade(sym, (ENUM_DAY_OF_WEEK)((d.day_of_week + 1) % 7), 0, f2, t2) &&
         (long)f2 <= 60)
         left += (long)t2;
      return (int)(left / 60);
   }
   return -1;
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
         StringReplace(t[k].setup, "SC5 ", "");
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
   string names[4] = {"PULLBACK EMA", "BREAKOUT", "SWEEP REVERSAL", "SPIKE PULLBACK"};
   int sn[4], sw[4], hn[24];
   double snet[4], hnet[24];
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
      for(int k = 0; k < 4; k++)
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
   for(int k = 0; k < 4; k++)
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
      for(int k = 0; k < 4; k++)
         if(sn[k] >= 20 && snet[k] < 0.0) s += "• Pertimbangkan matikan " + names[k] + ".\n";
      if(worst >= 0 && hn[worst] >= 8 && hnet[worst] < 0.0)
         s += StringFormat("• Pertimbangkan blokir jam %d.\n", worst);
      if(n - tpN - slN > n * 0.3) s += "• Banyak keluar bukan lewat TP/SL: cek batas waktu tahan.\n";
   }
   return s;
}

//+------------------------------------------------------------------+
//| SETUP ENTRY (candle M1 tertutup, r[0] = candle terakhir)         |
//+------------------------------------------------------------------+
bool FindSetup(int dir, const MqlRates &r[], string &name)
{
   double atr = g_tf[0].atr, emaF = g_tf[0].emaF, emaS = g_tf[0].emaS;
   double o = r[0].open, c = r[0].close, h = r[0].high, l = r[0].low;
   double range = h - l, body = MathAbs(c - o);
   if(range <= 0.0 || dir * (c - o) <= 0.0) return false;

   // 1) Pullback ke EMA lalu lanjut searah
   bool touched = (dir > 0) ? (MathMin(r[0].low, r[1].low) <= emaF + 0.20 * atr)
                            : (MathMax(r[0].high, r[1].high) >= emaF - 0.20 * atr);
   if(InpUsePullback && dir * (emaF - emaS) > 0.0 && touched && dir * (c - emaF) > 0.0)
   { name = "PULLBACK EMA"; return true; }

   // 2) Breakout 6 candle
   int breakBars = 4;
   double ext = (dir > 0) ? r[1].high : r[1].low;
   for(int i = 2; i <= breakBars; i++)
      ext = (dir > 0) ? MathMax(ext, r[i].high) : MathMin(ext, r[i].low);
   if(InpUseBreakout && dir * (c - ext) > 0.0 && body >= 0.22 * atr)
   { name = "BREAKOUT"; return true; }

   // 3) Sapuan likuiditas lalu berbalik searah bias
   double sweep = (dir > 0) ? r[1].low : r[1].high;
   for(int i = 2; i <= 6; i++)
      sweep = (dir > 0) ? MathMin(sweep, r[i].low) : MathMax(sweep, r[i].high);
   double wick = (dir > 0) ? (MathMin(o, c) - l) : (h - MathMax(o, c));
   bool swept = (dir > 0) ? (l < sweep && c > sweep) : (h > sweep && c < sweep);
   if(InpUseSweep && swept && wick >= 0.40 * range)
   { name = "SWEEP REVERSAL"; return true; }

   // Momentum continuation: candle tertutup searah EMA fast/slow dan body cukup.
   // Ini menambah peluang entry tanpa menghilangkan setup pullback/breakout/sweep.
   bool momentum = (dir * (emaF - emaS) > 0.0 &&
                    dir * (c - emaF) > 0.0 &&
                    body >= 0.22 * atr &&
                    body >= 0.38 * range);
   if(InpUseMomentum && momentum)
   { name = "MOMENTUM CONTINUATION"; return true; }

   return false;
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

   bool foreign = false;
   int mine = MyPositions(foreign);
   if(mine >= InpMaxPositions) { g_status = "Posisi masih terbuka"; return R_LIMIT; }
   if(foreign && AccountInfoInteger(ACCOUNT_MARGIN_MODE) != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
   { g_status = "Akun netting: ada posisi lain di simbol ini"; return R_LIMIT; }
   if(InpORBEnable && InpORBPauseScalperNetting &&
      AccountInfoInteger(ACCOUNT_MARGIN_MODE) != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING && ORBHasPendingOrders())
   { g_status = "ORB OCO pending aktif: scalping dijeda pada akun netting untuk mencegah benturan posisi"; return R_LIMIT; }

   if(HourBlocked()) { g_status = "Jam diblokir"; return R_LIMIT; }
   if(NewsBlocked()) { g_status = "Jeda berita USD"; return R_LIMIT; }

   int left = MinutesToClose();
   if(left >= 0 && left < InpStopBeforeCloseMin) { g_status = "Menjelang jeda pasar"; return R_LIMIT; }
   if(TimeCurrent() < g_resume) { g_status = "Pasar baru buka, menunggu stabil"; return R_LIMIT; }

   // Statistik harian dipakai hanya untuk cooldown dan laporan; tidak ada batas jumlah trade/loss harian.
   DayStats st;
   GetDayStats(st);
   if(st.lastExit > 0 && TimeCurrent() - st.lastExit < InpCooldownSec) { g_status = "Cooldown singkat setelah posisi ditutup"; return R_LIMIT; }

   return R_ENTRY;
}

int Execute(int dir, const string setup, double extreme, const MqlTick &tick)
{
   double atr = g_tf[0].atr;
   double spread = tick.ask - tick.bid;
   if(spread > InpMaxSpread) { g_status = StringFormat("Spread %.2f di atas batas %.2f", spread, InpMaxSpread); return R_SPREAD; }
   if(SetupDisabled(setup)) { g_status = "Setup dimatikan evaluasi: " + setup; return R_FILTER; }

   // ----- Hitung SL dan TP -----
   double entry = (dir > 0) ? tick.ask : tick.bid;
   double vpu = ValuePerDollar(entry);
   if(vpu <= 0.0) { g_status = "Gagal hitung nilai kontrak"; return R_RISK; }
   double cost = CostUSD();

   double swing = dir * (entry - extreme) + 0.15 * atr + (dir < 0 ? spread : 0.0);

   double floorDist = MathMax(atr, MathMax(spread * InpMinSLSpread, StopsDist() + spread + 5.0 * SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE)));
   double slDist = MathMax(floorDist, MathMax(atr * InpSLATR, swing));
   double maxDist = (MaxRiskUSD() - cost) / vpu;
   if(maxDist < floorDist)
   { g_status = StringFormat("Volatilitas terlalu besar: Jarak SL minimal %.2f, batas %.2f", floorDist, maxDist); return R_RISK; }
   if(slDist > maxDist) { g_status = "SL di balik swing melebihi risiko"; return R_RISK; }

   double risk = slDist * vpu + cost;
   if(risk * InpMinRR > TPMaxUSD()) { g_status = "Reward/risk tidak cukup dalam batas TP"; return R_RISK; }
   double tpNet = atr * InpTPATR * vpu - cost;
   tpNet = MathMax(tpNet, MathMax(TPMinUSD(), risk * InpMinRR));
   tpNet = MathMin(tpNet, TPMaxUSD());
   double tpDist = (tpNet + cost) / vpu;

   if(tpDist > atr * InpMaxTPATR) { g_status = "Pasar terlalu sepi untuk capai TP"; return R_RISK; }
   if(spread > tpDist * InpMaxSpreadToTP)
   { g_status = StringFormat("Spread %.2f terlalu mahal untuk jarak TP %.2f", spread, tpDist); return R_SPREAD; }

   // Jangan entry bila TP terhalang support/resisten M15
   double room = (dir > 0) ? g_tf[2].swingHi - entry : entry - g_tf[2].swingLo;
   if(setup != "SPIKE PULLBACK" && room > 0.0 && room < tpDist)
   { g_status = "TP terhalang support/resisten M15"; return R_FILTER; }

   double sl = NormPrice(entry - dir * slDist);
   double tp = NormPrice(entry + dir * tpDist);

   double margin = 0.0;
   ENUM_ORDER_TYPE type = (dir > 0) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   if(!OrderCalcMargin(type, sym, g_lot, entry, margin) || margin * 1.2 > AccountInfoDouble(ACCOUNT_MARGIN_FREE))
   { g_status = StringFormat("Margin tidak cukup: butuh %.2f %s, tersedia %.2f %s", margin * 1.2, MoneyUnit(), AccountInfoDouble(ACCOUNT_MARGIN_FREE), MoneyUnit()); return R_RISK; }

   bool ok = (dir > 0) ? trade.Buy(g_lot, sym, 0.0, sl, tp, "SC5 " + setup)
                       : trade.Sell(g_lot, sym, 0.0, sl, tp, "SC5 " + setup);
   uint rc = trade.ResultRetcode();
   if(!ok || (rc != TRADE_RETCODE_DONE && rc != TRADE_RETCODE_PLACED))
   {
      g_status = StringFormat("Order ditolak: %s (%u)", trade.ResultRetcodeDescription(), rc);
      Print(g_status);
      return R_FILTER;
   }

   string side = (dir > 0) ? "BUY" : "SELL";
   double actualFill = trade.ResultPrice();
   if(actualFill <= 0.0) actualFill = entry;
   MqlTick eventTick = tick;
   SymbolInfoTick(sym, eventTick);
   g_status = "ENTRY " + side + " " + setup;
   Queue(StringFormat(
      "%s <b>ENTRY %s</b> | %s\n"
      "━━━━━━━━━━━━━━\n"
      "<pre>"
      "Setup      : %s\n"
      "Fill       : %s\n"
      "Bid now    : %s\n"
      "Ask now    : %s\n"
      "SL         : %s  (-%.2f %s)\n"
      "TP         : %s  (+%.2f %s)\n"
      "Lot        : %.2f lot\n"
      "Spread     : %.2f\n"
      "Bias       : %d/100"
      "</pre>",
      dir > 0 ? "🟢" : "🔴", side, sym, setup, Px(actualFill),
      Px(eventTick.bid), Px(eventTick.ask), Px(sl), MoneyDisplay(risk), MoneyUnit(),
      Px(tp), MoneyDisplay(tpNet), MoneyUnit(),
      g_lot, eventTick.ask - eventTick.bid, (int)MathAbs(g_bias)));
   return R_ENTRY;
}

int TryEntry(const MqlTick &tick)
{
   int gate = Gate();
   if(gate != R_ENTRY) return gate;

   int dir = (g_bias >= InpMinBias) ? 1 : ((g_bias <= -InpMinBias) ? -1 : 0);
   if(dir == 0) { g_status = StringFormat("Bias lemah (%d)", g_bias); return R_BIAS; }
   if(dir * g_tf[1].score < -0.50) { g_status = "M5 sedang melawan arah"; return R_BIAS; }

   MqlRates r[];
   ArraySetAsSeries(r, true);
   if(CopyRates(sym, PERIOD_M1, 1, 10, r) != 10) { g_status = "Data M1 belum siap"; return R_FILTER; }

   string setup = "";
   if(!FindSetup(dir, r, setup)) { g_status = "Menunggu setup " + (dir > 0 ? "BUY" : "SELL"); return R_SETUP; }

   double atr = g_tf[0].atr;
   if(r[0].high - r[0].low > InpSpikeATR * atr) { g_status = "Candle lonjakan, dilewati"; return R_FILTER; }
   if((dir > 0 && g_tf[0].rsi > InpRSIMax) || (dir < 0 && g_tf[0].rsi < 100.0 - InpRSIMax))
   { g_status = StringFormat("RSI ekstrem %.0f", g_tf[0].rsi); return R_FILTER; }
   if(MathAbs(r[0].close - g_tf[0].emaS) > InpMaxEMADistATR * atr)
   { g_status = "Harga terlalu jauh dari EMA"; return R_FILTER; }

   if(setup != "SWEEP REVERSAL" && setup != "MOMENTUM CONTINUATION" && g_adx < InpMinADX)
   { g_status = StringFormat("Sideways, ADX M5 %.0f", g_adx); return R_FILTER; }

   if(InpTickConfirmSec > 0)
   {
      double past = PriceAgo(tick.time_msc, InpTickConfirmSec);
      if(past > 0.0 && dir * (tick.bid - past) < 0.0) { g_status = "Menunggu tick searah"; return R_TICK; }
   }

   double extreme = (dir > 0) ? r[0].low : r[0].high;
   for(int i = 1; i < 5; i++)
      extreme = (dir > 0) ? MathMin(extreme, r[i].low) : MathMax(extreme, r[i].high);
   return Execute(dir, setup, extreme, tick);
}

// Spike: tidak mengejar candle, tunggu pullback 25-60% lalu pantulan
void CheckSpike(const MqlTick &tick)
{
   if(!InpSpikeMode || !g_ready) return;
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
      Queue(StringFormat("⚡ <b>SPIKE %s</b> gerak harga %.2f dalam %d detik. Menunggu pullback.",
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
   if(g_spDir * g_tf[2].score < -0.50) { g_status = "Spike melawan tren M15"; return; }

   int result = Gate();
   if(result == R_ENTRY) result = Execute(g_spDir, "SPIKE PULLBACK", g_spPull, tick);
   if(result == R_SPREAD) return;
   g_spDir = 0;
   g_spBlock = now + 60000;
}

//+------------------------------------------------------------------+
//| MANAJEMEN POSISI                                                 |
//+------------------------------------------------------------------+
void ManagePositions(const MqlTick &tick)
{
   int left = MinutesToClose();
   bool flat = (left >= 0 && left <= InpCloseBeforeBreakMin) || (InpCloseOnNews && NewsBlocked());
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i);
      if(tk == 0 || PositionGetString(POSITION_SYMBOL) != sym) continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;

      if(flat) { trade.PositionClose(tk); continue; }

      if(InpMaxHoldMin > 0 && TimeCurrent() - (datetime)PositionGetInteger(POSITION_TIME) >= InpMaxHoldMin * 60)
      {
         trade.PositionClose(tk);
         continue;
      }

      int dir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? 1 : -1;
      double entry = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl = PositionGetDouble(POSITION_SL);
      double tp = PositionGetDouble(POSITION_TP);
      if(tp <= 0.0) continue;

      double price = (dir > 0) ? tick.bid : tick.ask;
      double tpDist = MathAbs(tp - entry);
      double move = dir * (price - entry);
      if(tpDist <= 0.0 || move < tpDist * InpBEAt) continue;

      double vpu = ValuePerDollar(entry);
      if(vpu <= 0.0) continue;
      double newSL = entry + dir * (CostUSD() + 0.03) / vpu;
      if(move >= tpDist * InpTrailAt)
      {
         double trail = price - dir * tpDist * InpTrailGap;
         if(dir * (trail - newSL) > 0.0) newSL = trail;
      }
      newSL = NormPrice(newSL);

      double step = tpDist * 0.05;
      bool better = (sl <= 0.0) || (dir * (newSL - sl) > step);
      bool legal = dir * (price - newSL) > StopsDist();
      if(better && legal) trade.PositionModify(tk, newSL, tp);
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

void AppendJournalCsv(const string dealTime,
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
                      const bool positionStillOpen)
{
   if(!InpJournalWriteCsv) return;

   int file = FileOpen(InpJournalFileName,
                       FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI |
                       FILE_SHARE_READ | FILE_SHARE_WRITE,
                       ';');
   if(file == INVALID_HANDLE)
   {
      PrintFormat("Trade journal: cannot open %s. Error=%d",
                  InpJournalFileName, GetLastError());
      return;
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
             StringFormat("%I64d", (long)HistoryDealGetInteger(dealTicket, DEAL_MAGIC)),
             HistoryDealGetString(dealTicket, DEAL_COMMENT));

   FileFlush(file);
   FileClose(file);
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
                                   const bool positionNetFound)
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

   bool isExit = (entryType == DEAL_ENTRY_OUT ||
                  entryType == DEAL_ENTRY_OUT_BY ||
                  entryType == DEAL_ENTRY_INOUT);
   bool positionStillOpen = (positionId > 0 && JournalPositionIsOpen(positionId));
   double positionNet = 0.0;
   bool positionNetFound = false;
   RefreshJournalStats(positionId, positionNet, positionNetFound);

   AppendJournalCsv(dealTime, dealTicket, orderTicket, positionId,
                    symbol, action, volume, executionPrice, bid, ask,
                    profit, swap, commission, fee, dealNet,
                    positionNet, positionStillOpen);

   // Existing Scalper entries and Arrow Key entries already send a tailored
   // Telegram message. Suppress only those duplicates; log all deals to CSV.
   string originSymbol = symbol;
   long originMagic = dealMagic;
   JournalGetOrigin(positionId, symbol, dealMagic,
                    originSymbol, originMagic);
   bool managedByThisEA = (originSymbol == sym && originMagic == InpMagic);

   if(InpJournalTelegram && !managedByThisEA)
   {
      string message = BuildJournalTelegramMessage(dealTime, dealTicket,
                                                    orderTicket, positionId,
                                                    symbol, action, volume,
                                                    executionPrice, bid, ask,
                                                    dealNet, isExit,
                                                    positionStillOpen,
                                                    positionNet, positionNetFound);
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
      narrative += "Tren besar H1 sangat kuat (Overbought), namun M1 sedang jenuh jual (Oversold) — peluang koreksi sehat untuk Buy on Dip";
   }

   if(g_tf[0].valid && g_tf[1].valid && g_tf[2].valid && g_tf[3].valid)
   {
      if(g_tf[0].score > 0.0 && g_tf[1].score > 0.0 &&
         g_tf[2].score > 0.0 && g_tf[3].score > 0.0)
      {
         if(narrative != "") narrative += " | ";
         narrative += "SINYAL KUAT: Seluruh timeframe intraday (M1-H1) selaras NAIK";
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
   MqlTick t;
   SymbolInfoTick(sym, t);
   double price = (t.bid + t.ask) * 0.5;

   string s = "📊 <b>" + sym + " | LAPORAN PASAR</b>\n";
   s += "🕒 " + TimeToString(ToLocal(TimeCurrent()), TIME_DATE | TIME_MINUTES) + " | Sesi " + Session() + "\n";
   s += StringFormat("💰 Harga %s | Spread %.2f\n", Px(price), t.ask - t.bid);
   MqlRates lastM5[];
   ArraySetAsSeries(lastM5, true);
   if(CopyRates(sym, PERIOD_M5, 1, 1, lastM5) == 1)
   {
      s += StringFormat("🕯 Candle M5 selesai %s | O %s H %s L %s C %s | range %.2f\n",
                        TimeToString(ToLocal(lastM5[0].time + 300), TIME_DATE | TIME_MINUTES),
                        Px(lastM5[0].open), Px(lastM5[0].high), Px(lastM5[0].low), Px(lastM5[0].close),
                        lastM5[0].high - lastM5[0].low);
   }
   s += "━━━━━━━━━━━━━━\n🎯 <b>KEPUTUSAN ARAH</b>\n";
   s += Outlook("Pendek ±15 menit", g_bias, g_tf[1].atr * 1.73, price, g_tf[1].swingLo, g_tf[1].swingHi);
   s += Outlook("Menengah ±4 jam", g_medium, g_tf[3].atr * 2.0, price, g_tf[3].swingLo, g_tf[3].swingHi);
   if(g_tf[5].valid)
      s += Outlook("Panjang ±1-3 hari", g_long, g_tf[5].atr * 1.4, price, g_tf[5].swingLo, g_tf[5].swingHi);

   s += "\n📈 <b>PETA TIMEFRAME</b>\n<pre>TF   ARAH  SKOR RSI  ATR\n";
   for(int i = 0; i < TF_N; i++)
   {
      if(!g_tf[i].valid) continue;
      int sc = (int)MathRound(g_tf[i].score * 100.0);
      s += StringFormat("%-4s %-5s %4d %3.0f %5.2f\n", g_tf[i].name,
                        sc >= InpMinBias ? "NAIK" : (sc <= -InpMinBias ? "TURUN" : "DATAR"),
                        sc, g_tf[i].rsi, g_tf[i].atr);
   }
   s += "</pre>";
   s += StringFormat("📍 Support M15 %s | Resisten M15 %s\n", Px(g_tf[2].swingLo), Px(g_tf[2].swingHi));
   s += BuildMarketAnalytics(true);
   s += BuildSMCReport(true);
   s += BuildORBReport(true);

   DayStats st;
   GetDayStats(st);
   s += "━━━━━━━━━━━━━━\n🤖 <b>STATUS EA</b>\n" + HtmlSafe(g_status) + "\n";
   s += StringFormat("<pre>Hari ini : %.2f %s\nTrade    : %d (menang %d)\n"
                     "Daily loss cap : NONE\nDaily trade cap: NONE\n"
                     "-- candle M1 per alasan --\n"
                     "Entry    : %d\nSpread   : %d\nBias     : %d\nNo setup : %d\n"
                     "Filter   : %d\nRisiko   : %d\nGate lain: %d</pre>",
                     MoneyDisplay(st.net), MoneyUnit(), st.trades, st.wins, g_cnt[R_ENTRY], g_cnt[R_SPREAD], g_cnt[R_BIAS],
                     g_cnt[R_SETUP], g_cnt[R_FILTER] + g_cnt[R_TICK], g_cnt[R_RISK], g_cnt[R_LIMIT]);
   s += "\n<i>Estimasi berbasis tren dan ATR, bukan kepastian.</i>";
   s += "\n\n📝 <b>ANALISIS NARATIF</b>\n" + HtmlSafe(GenerateMarketNarrative());
   return s;
}

void SendReport()
{
   TgChart(StringFormat("%s | Pendek: %s %d/100 | Menengah: %s | Panjang: %s", sym,
                        DirText(g_bias), (int)MathAbs(g_bias), DirText(g_medium),
                        g_tf[5].valid ? DirText(g_long) : "N/A"));
   TgText(BuildReport());
}


//+------------------------------------------------------------------+
//| ARROW KEY TRADE MANAGER                                          |
//| LEFT=SELL, RIGHT=BUY, UP=CLOSE PROFIT, DOWN=CLOSE ALL            |
//+------------------------------------------------------------------+
void ArrowMarketOrder(const int dir)
{
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) ||
      !MQLInfoInteger(MQL_TRADE_ALLOWED) ||
      !AccountInfoInteger(ACCOUNT_TRADE_ALLOWED))
   {
      g_status = "Arrow trade gagal: Algo Trading MT5 OFF";
      Print(g_status);
      Queue("⚠️ <b>ARROW ORDER DITOLAK</b>\n" + HtmlSafe(g_status));
      return;
   }

   MqlTick tick;
   if(!SymbolInfoTick(sym, tick) || tick.bid <= 0.0 || tick.ask <= tick.bid)
   {
      g_status = "Arrow trade gagal: tick BTCUSDm tidak tersedia";
      Print(g_status);
      return;
   }

   string side = (dir > 0) ? "BUY" : "SELL";
   bool ok = (dir > 0)
             ? trade.Buy(g_lot, sym, 0.0, 0.0, 0.0, "SC5 ARROW BUY")
             : trade.Sell(g_lot, sym, 0.0, 0.0, 0.0, "SC5 ARROW SELL");
   uint rc = trade.ResultRetcode();

   if(!ok || (rc != TRADE_RETCODE_DONE &&
              rc != TRADE_RETCODE_DONE_PARTIAL &&
              rc != TRADE_RETCODE_PLACED))
   {
      g_status = StringFormat("Arrow %s ditolak: %s (%u)", side, trade.ResultRetcodeDescription(), rc);
      Print(g_status);
      Queue("⚠️ <b>ARROW ORDER DITOLAK</b>\n" + HtmlSafe(g_status));
      return;
   }

   double fill = trade.ResultPrice();
   if(fill <= 0.0) fill = (dir > 0) ? tick.ask : tick.bid;

   g_status = "ARROW ENTRY " + side;
   Queue(StringFormat(
      "%s <b>ARROW ENTRY %s</b> | %s\n"
      "━━━━━━━━━━━━━━\n"
      "<pre>"
      "Mode       : Market execution\n"
      "Symbol     : %s\n"
      "Lot        : %.2f lot\n"
      "Fill price : %s\n"
      "Bid now    : %s\n"
      "Ask now    : %s\n"
      "SL / TP    : tidak dipasang oleh Arrow Key\n"
      "Ticket     : %I64u\n"
      "Time       : %s\n"
      "Closed     : %d | Win rate: %.2f%%\n"
      "Total P/L  : %.2f %s"
      "</pre>",
      dir > 0 ? "🟢" : "🔴", side, sym, sym, g_lot, Px(fill),
      Px(tick.bid), Px(tick.ask), trade.ResultOrder(),
      TimeToString(ToLocal(TimeCurrent()), TIME_DATE | TIME_SECONDS),
      g_journalClosedPositions, JournalWinRate(),
      g_journalAccumulatedNet, MoneyUnit()));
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
         if(ch == ' ' || ch == '\t') { cut = pos; break; }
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

void BuildPanelRows(const string sourceText, const int maxChars)
{
   ArrayResize(g_panelRows, 0);
   string rawLines[];
   int count = StringSplit(sourceText, 10, rawLines);
   if(count <= 0)
   {
      PanelAppendWrappedLine(sourceText, maxChars, g_panelRows);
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
   uint accentColor = ColorToARGB(C'117,215,255', 255);
   uint warningColor = ColorToARGB(C'255,190,90', 255);
   uint mutedColor = ColorToARGB(C'160,178,199', 255);

   g_infoCanvas.Erase(backColor);
   g_infoCanvas.FillRectangle(0, 0, g_panelWidthUsed - 1, 28, headerColor);
   g_infoCanvas.Rectangle(0, 0, g_panelWidthUsed - 1, g_panelHeightUsed - 1, borderColor);
   int fontSize = MathMax(7, MathMin(14, InpPanelFontSize));
   g_infoCanvas.FontSet("Consolas", -10 * fontSize);
   g_infoCanvas.TextOut(11, 7,
      StringFormat("BTCUSDm EA 5.55  |  M1 WORKSPACE  |  HALAMAN %d/%d", g_panelPage + 1, totalPages),
      ColorToARGB(clrWhite, 255));

   int first = g_panelPage * g_panelRowsPerPage;
   int last = MathMin(totalRows, first + g_panelRowsPerPage);
   int lineHeight = MathMax(12, fontSize + 5);
   int y = 36;
   for(int i = first; i < last; i++)
   {
      string row = g_panelRows[i];
      uint rowColor = textColor;
      if(StringFind(row, "STATUS MARKET") >= 0 || StringFind(row, "INDIKATOR M1") >= 0 ||
         StringFind(row, "PENCATATAN M1") >= 0)
         rowColor = accentColor;
      if(StringFind(row, "DITAHAN") >= 0 || StringFind(row, "BLOKIR") >= 0 ||
         StringFind(row, "GAGAL") >= 0 || StringFind(row, "WARNING") >= 0)
         rowColor = warningColor;
      if(row == "") rowColor = mutedColor;
      g_infoCanvas.TextOut(11, y, row, rowColor);
      y += lineHeight;
   }

   g_infoCanvas.FillRectangle(1, g_panelHeightUsed - 21, g_panelWidthUsed - 2,
                              g_panelHeightUsed - 2, ColorToARGB(C'27,39,56', 255));
   g_infoCanvas.FontSet("Consolas", -10 * MathMax(7, fontSize - 1));
   g_infoCanvas.TextOut(10, g_panelHeightUsed - 17,
      "Klik kiri: halaman sebelumnya   |   klik kanan: halaman berikutnya",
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
      Comment(panelText);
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
         Print("Panel informasi tidak dapat dibuat. Error=", GetLastError());
         Comment(panelText);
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

   BuildPanelRows(panelText, maxChars);
   int lineHeight = MathMax(12, fontSize + 5);
   g_panelRowsPerPage = MathMax(5, (height - 62) / lineHeight);
   int totalPages = MathMax(1, (int)MathCeil((double)ArraySize(g_panelRows) / (double)g_panelRowsPerPage));
   if(g_panelPage >= totalPages) g_panelPage = totalPages - 1;
   RenderPanelCanvas();
}

string BuildM1Workspace()
{
   MqlTick tick;
   bool hasTick = SymbolInfoTick(sym, tick) && tick.bid > 0.0 && tick.ask > tick.bid;
   double spread = hasTick ? tick.ask - tick.bid : 0.0;
   datetime currentBar = iTime(sym, PERIOD_M1, 0);
   int secondsLeft = currentBar > 0 ? (int)MathMax(0, 60 - (TimeCurrent() - currentBar)) : 0;

   bool foreign = false;
   int ownPositions = MyPositions(foreign);
   DayStats day;
   GetDayStats(day);

   string s = "STATUS MARKET\n";
   s += StringFormat("Simbol       : %s | Chart: %s | Mode: M1 SCALPER\n", sym, EnumToString((ENUM_TIMEFRAMES)_Period));
   s += StringFormat("Waktu server : %s | Sesi lokal: %s | Sisa candle: %d detik\n",
                     TimeToString(TimeTradeServer(), TIME_DATE|TIME_SECONDS), Session(), secondsLeft);
   s += StringFormat("Bid / Ask    : %s / %s | Spread: %.2f | Max: %.2f\n",
                     hasTick ? Px(tick.bid) : "N/A", hasTick ? Px(tick.ask) : "N/A", spread, InpMaxSpread);
   s += StringFormat("Bias gabungan: %s (%d/100) | Menengah: %s (%d) | Panjang: %s (%d)\n",
                     DirText(g_bias), g_bias, DirText(g_medium), g_medium, DirText(g_long), g_long);
   s += "Status entry : " + g_status + "\n";
   s += StringFormat("Trading: %s | Algo: %s | News filter: %s | Jam blokir: %s\n",
                     InpEnableTrading ? "ON" : "OFF",
                     (TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED) && AccountInfoInteger(ACCOUNT_TRADE_ALLOWED)) ? "READY" : "OFF",
                     InpNewsFilter ? (NewsBlocked() ? "BLOCKED" : "ACTIVE") : "OFF",
                     HourBlocked() ? "BLOCKED" : "CLEAR");

   s += "\nINDIKATOR M1 DAN KONTEKS MULTI-TIMEFRAME\n";
   for(int i = 0; i < TF_N; i++)
   {
      if(g_tf[i].valid)
         s += StringFormat("%-3s score:%+.2f | EMA9:%s | EMA21:%s | ATR:%s | RSI:%.1f\n",
                           g_tf[i].name, g_tf[i].score, Px(g_tf[i].emaF), Px(g_tf[i].emaS),
                           DoubleToString(g_tf[i].atr, 2), g_tf[i].rsi);
      else
         s += StringFormat("%-3s data: menunggu history\n", g_tf[i].name);
   }
   s += StringFormat("ADX M1: %.1f (monitor) | ADX M5: %.1f (filter entry baseline)\n", g_adxM1, g_adx);

   s += "\nKONFIGURASI MESIN ENTRY M1\n";
   s += StringFormat("Setup: Pullback %s | Breakout %s | Sweep %s | Momentum %s | Spike %s\n",
                     InpUsePullback ? "ON" : "OFF", InpUseBreakout ? "ON" : "OFF",
                     InpUseSweep ? "ON" : "OFF", InpUseMomentum ? "ON" : "OFF",
                     InpSpikeMode ? "ON" : "OFF");
   s += StringFormat("Bias minimum: %d | ADX floor: %.1f | RSI limit: %.1f | EMA distance: %.2f ATR\n",
                     InpMinBias, InpMinADX, InpRSIMax, InpMaxEMADistATR);
   s += StringFormat("Entry window: %d detik M1 | Tick confirm: %d detik | Cooldown: %d detik\n",
                     InpEntryWindowSec, InpTickConfirmSec, InpCooldownSec);
   s += StringFormat("Lot: %.2f | TP bersih: %.2f-%.2f USD | Risk cap: %.2f USD | Min RR: %.2f\n",
                     g_lot, TPMinUSD(), TPMaxUSD(), MaxRiskUSD(), InpMinRR);

   s += "\nPOSISI DAN HASIL HARIAN\n";
   s += StringFormat("Posisi EA: %d/%d | Posisi asing terdeteksi: %s\n",
                     ownPositions, InpMaxPositions, foreign ? "YA" : "TIDAK");
   s += StringFormat("Trade hari ini: %d | Menang: %d | P/L: %.2f %s | Win rate: %.1f%%\n",
                     day.trades, day.wins, day.net, MoneyUnit(),
                     day.trades > 0 ? 100.0 * day.wins / day.trades : 0.0);
   s += StringFormat("Jurnal total: %d closed | Win rate: %.1f%% | Net: %.2f %s\n",
                     g_journalClosedPositions, JournalWinRate(), g_journalAccumulatedNet, MoneyUnit());
   s += StringFormat("Gate counters: ENTRY %d | SPREAD %d | BIAS %d | SETUP %d | FILTER %d | RISK %d | LIMIT %d | TICK %d\n",
                     g_cnt[R_ENTRY], g_cnt[R_SPREAD], g_cnt[R_BIAS], g_cnt[R_SETUP],
                     g_cnt[R_FILTER], g_cnt[R_RISK], g_cnt[R_LIMIT], g_cnt[R_TICK]);

   s += "\nPENCATATAN M1\n";
   s += StringFormat("Status: %s\n", g_m1RecorderStatus);
   s += StringFormat("Bar direkam: %I64d | Kandidat: %I64d | Keputusan: %I64d | Error: %I64d\n",
                     g_m1RecordedBars, g_m1RecordedCandidates, g_m1RecordedDecisions, g_m1RecorderErrors);
   s += "Bar terakhir: " + g_m1LastRecordedBarText + " | Keputusan terakhir: " + g_m1LastDecisionText + "\n";
   s += "Market CSV: " + (g_m1MarketFile == "" ? "N/A" : g_m1MarketFile) + "\n";
   s += "Setup CSV : " + (g_m1CandidateFile == "" ? "N/A" : g_m1CandidateFile) + "\n";
   s += "Audit CSV : " + (g_m1DecisionFile == "" ? "N/A" : g_m1DecisionFile) + "\n";

   s += "\n" + BuildMarketAnalytics(false);
   s += "\n" + BuildSMCReport(false);
   s += "\n" + BuildORBReport(false);
   s += "\nANALISIS MARKET\n" + GenerateMarketNarrative() + "\n";
   s += "\nCATATAN: ADX M1 hanya untuk informasi. Filter ADX entry tetap memakai ADX M5 sesuai baseline.\n";
   return s;
}

void UpdateChart()
{
   if(g_ready)
   {
      Line("SC5_SUP", g_tf[2].swingLo, clrLimeGreen, "Support M15");
      Line("SC5_RES", g_tf[2].swingHi, clrTomato, "Resisten M15");
   }
   string panelText = BuildM1Workspace();
   UpdatePanelObject(panelText);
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
   hi = -DBL_MAX; lo = DBL_MAX;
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
   return (used > 0 && hi > lo && hi > -DBL_MAX && lo < DBL_MAX);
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

//+------------------------------------------------------------------+
//| M1 MARKET RECORDER                                               |
//| Pencatatan bersifat pasif dan tidak ikut menentukan izin entry.  |
//+------------------------------------------------------------------+
int M1RFileFlags()
{
   int flags = FILE_READ | FILE_WRITE | FILE_CSV | FILE_SHARE_READ | FILE_SHARE_WRITE;
   if(InpM1RecorderUseCommonFiles) flags |= FILE_COMMON;
   return flags;
}

string M1RSafeName(string value)
{
   StringReplace(value, "/", "_");
   StringReplace(value, "\\", "_");
   StringReplace(value, ":", "_");
   StringReplace(value, " ", "_");
   return value;
}

int M1ROpenAppend(const string fileName)
{
   ResetLastError();
   int handle = FileOpen(fileName, M1RFileFlags(), ';', CP_UTF8);
   if(handle == INVALID_HANDLE)
   {
      g_m1RecorderErrors++;
      g_m1RecorderStatus = StringFormat("GAGAL membuka %s (error %d)", fileName, GetLastError());
      Print(g_m1RecorderStatus);
      return INVALID_HANDLE;
   }
   FileSeek(handle, 0, SEEK_END);
   return handle;
}

void M1RBuildFileNames()
{
   string prefix = M1RSafeName(InpM1RecorderPrefix);
   if(prefix == "") prefix = "BTCUSDm_M1_Intelligence_v555";
   string identity = StringFormat("_%I64d_%I64d", (long)AccountInfoInteger(ACCOUNT_LOGIN), InpMagic);
   g_m1MarketFile = prefix + identity + "_Market.csv";
   g_m1CandidateFile = prefix + identity + "_Candidates.csv";
   g_m1DecisionFile = prefix + identity + "_Decisions.csv";
}

bool M1RPrepareFile(const string fileName, const string headerLine)
{
   int handle = M1ROpenAppend(fileName);
   if(handle == INVALID_HANDLE) return false;
   if(FileSize(handle) == 0)
   {
      ResetLastError();
      FileWriteString(handle, headerLine + "\r\n");
   }
   if(InpM1RecorderFlushEachRow) FileFlush(handle);
   FileClose(handle);
   return true;
}

void M1RInitialize()
{
   if(!InpM1RecorderEnable)
   {
      g_m1RecorderReady = false;
      g_m1RecorderStatus = "Dinonaktifkan melalui Inputs";
      return;
   }

   M1RBuildFileNames();
   bool marketOK = true, candidatesOK = true, decisionsOK = true;
   if(InpM1RecordMarketBars)
      marketOK = M1RPrepareFile(g_m1MarketFile,
         "server_time;bar_time;symbol;timeframe;open;high;low;close;tick_volume;real_volume;bar_spread;bid;ask;spread_price;ema9_m1;ema21_m1;atr14_m1;rsi7_m1;adx14_m1;adx14_m5;score_m1;score_m5;score_m15;score_h1;score_h4;score_d1;bias;medium_bias;long_bias;dom_bid_volume;dom_ask_volume;dom_imbalance;delta_proxy;cvd_proxy;vpoc;vah;val;session;model_ready");
   if(InpM1RecordSetupCandidates)
      candidatesOK = M1RPrepareFile(g_m1CandidateFile,
         "server_time;bar_time;symbol;timeframe;side;raw_candidate;setup;aligned_bias;combined_bias;m1_score;m5_score;m15_score;h1_score;ema9_m1;ema21_m1;atr_m1;rsi_m1;adx_m1;adx_m5;bar_open;bar_high;bar_low;bar_close;body_size;range_size;tick_volume;spread_price;recorder_note");
   decisionsOK = M1RPrepareFile(g_m1DecisionFile,
      "server_time;bar_time;symbol;timeframe;result_code;result_name;direction;setup;combined_bias;adx_m5;atr_m1;spread_price;bid;ask;status;stage");

   g_m1RecorderReady = marketOK && candidatesOK && decisionsOK;
   if(g_m1RecorderReady)
      g_m1RecorderStatus = "AKTIF | log market, kandidat dan keputusan pada M1";
   else
      g_m1RecorderStatus = "Sebagian file tidak tersedia; trading tetap berjalan tanpa recorder";

   // Start from the latest closed M1 candle. Historical backfill is intentionally disabled.
   g_m1LastRecordedBar = 0;
   g_m1LastDecisionBar = 0;
}

bool M1RWriteMarketBar(const MqlRates &bar, const MqlTick &tick)
{
   if(!InpM1RecorderEnable || !InpM1RecordMarketBars || !g_m1RecorderReady) return false;
   int handle = M1ROpenAppend(g_m1MarketFile);
   if(handle == INVALID_HANDLE) return false;

   double spread = tick.ask > tick.bid && tick.bid > 0.0 ? tick.ask - tick.bid : 0.0;
   ResetLastError();
   uint written = FileWrite(handle,
      TimeToString(TimeTradeServer(), TIME_DATE|TIME_SECONDS),
      TimeToString(bar.time, TIME_DATE|TIME_MINUTES), sym, "M1",
      DoubleToString(bar.open, Digit()), DoubleToString(bar.high, Digit()),
      DoubleToString(bar.low, Digit()), DoubleToString(bar.close, Digit()),
      (long)bar.tick_volume, (long)bar.real_volume, (long)bar.spread,
      tick.bid, tick.ask, spread,
      g_tf[0].valid ? g_tf[0].emaF : 0.0,
      g_tf[0].valid ? g_tf[0].emaS : 0.0,
      g_tf[0].valid ? g_tf[0].atr : 0.0,
      g_tf[0].valid ? g_tf[0].rsi : 0.0,
      g_adxM1, g_adx,
      g_tf[0].valid ? g_tf[0].score : 0.0,
      g_tf[1].valid ? g_tf[1].score : 0.0,
      g_tf[2].valid ? g_tf[2].score : 0.0,
      g_tf[3].valid ? g_tf[3].score : 0.0,
      g_tf[4].valid ? g_tf[4].score : 0.0,
      g_tf[5].valid ? g_tf[5].score : 0.0,
      g_bias, g_medium, g_long,
      g_domBidVol, g_domAskVol, g_domImbalance,
      g_flowDelta, g_flowCvd, g_vpoc, g_vah, g_val, Session(), g_ready ? 1 : 0);
   if(InpM1RecorderFlushEachRow) FileFlush(handle);
   FileClose(handle);
   if(written == 0)
   {
      g_m1RecorderErrors++;
      g_m1RecorderStatus = "GAGAL menulis bar market M1";
      return false;
   }
   g_m1RecordedBars++;
   g_m1LastRecordedBarText = TimeToString(bar.time, TIME_DATE|TIME_MINUTES);
   return true;
}

bool M1RWriteCandidate(const MqlRates &bar, const MqlRates &rates[], const int direction,
                       const bool candidate, const string setup, const MqlTick &tick)
{
   if(!InpM1RecorderEnable || !InpM1RecordSetupCandidates || !g_m1RecorderReady) return false;
   int handle = M1ROpenAppend(g_m1CandidateFile);
   if(handle == INVALID_HANDLE) return false;

   double spread = tick.ask > tick.bid && tick.bid > 0.0 ? tick.ask - tick.bid : 0.0;
   double body = MathAbs(bar.close - bar.open);
   double range = bar.high - bar.low;
   double alignedBias = direction * g_bias;
   string side = direction > 0 ? "BUY" : "SELL";
   string note = g_ready ? "RAW_PATTERN_ONLY; tidak menilai Gate/risiko" : "MODEL_NOT_READY";
   uint written = FileWrite(handle,
      TimeToString(TimeTradeServer(), TIME_DATE|TIME_SECONDS),
      TimeToString(bar.time, TIME_DATE|TIME_MINUTES), sym, "M1", side,
      candidate ? 1 : 0, candidate ? setup : "NONE", alignedBias, g_bias,
      g_tf[0].valid ? g_tf[0].score : 0.0,
      g_tf[1].valid ? g_tf[1].score : 0.0,
      g_tf[2].valid ? g_tf[2].score : 0.0,
      g_tf[3].valid ? g_tf[3].score : 0.0,
      g_tf[0].valid ? g_tf[0].emaF : 0.0,
      g_tf[0].valid ? g_tf[0].emaS : 0.0,
      g_tf[0].valid ? g_tf[0].atr : 0.0,
      g_tf[0].valid ? g_tf[0].rsi : 0.0,
      g_adxM1, g_adx, bar.open, bar.high, bar.low, bar.close,
      body, range, (long)bar.tick_volume, spread, note);
   if(InpM1RecorderFlushEachRow) FileFlush(handle);
   FileClose(handle);
   if(written == 0)
   {
      g_m1RecorderErrors++;
      g_m1RecorderStatus = "GAGAL menulis kandidat M1";
      return false;
   }
   if(candidate) g_m1RecordedCandidates++;
   return true;
}

string M1RResultName(const int result)
{
   switch(result)
   {
      case R_ENTRY:  return "ENTRY";
      case R_SPREAD: return "SPREAD";
      case R_BIAS:   return "BIAS";
      case R_SETUP:  return "SETUP";
      case R_FILTER: return "FILTER";
      case R_RISK:   return "RISK";
      case R_LIMIT:  return "LIMIT";
      case R_TICK:   return "TICK";
   }
   return "UNKNOWN";
}

void M1RRecordDecision(const datetime barTime, const int result,
                       const MqlTick &tick, const string stage)
{
   if(!InpM1RecorderEnable || !g_m1RecorderReady || barTime <= 0 ||
      g_m1LastDecisionBar == barTime) return;
   int handle = M1ROpenAppend(g_m1DecisionFile);
   if(handle == INVALID_HANDLE) return;

   int direction = g_bias >= InpMinBias ? 1 : (g_bias <= -InpMinBias ? -1 : 0);
   double spread = tick.ask > tick.bid && tick.bid > 0.0 ? tick.ask - tick.bid : 0.0;
   string setup = "N/A";
   if(StringFind(g_status, "PULLBACK EMA") >= 0) setup = "PULLBACK EMA";
   else if(StringFind(g_status, "BREAKOUT") >= 0) setup = "BREAKOUT";
   else if(StringFind(g_status, "SWEEP REVERSAL") >= 0) setup = "SWEEP REVERSAL";
   else if(StringFind(g_status, "MOMENTUM CONTINUATION") >= 0) setup = "MOMENTUM CONTINUATION";
   else if(StringFind(g_status, "SPIKE PULLBACK") >= 0) setup = "SPIKE PULLBACK";

   uint written = FileWrite(handle,
      TimeToString(TimeTradeServer(), TIME_DATE|TIME_SECONDS),
      TimeToString(barTime, TIME_DATE|TIME_MINUTES), sym, "M1",
      result, M1RResultName(result), direction, setup, g_bias,
      g_adx, g_tf[0].atr, spread, tick.bid, tick.ask, g_status, stage);
   if(InpM1RecorderFlushEachRow) FileFlush(handle);
   FileClose(handle);
   if(written == 0)
   {
      g_m1RecorderErrors++;
      g_m1RecorderStatus = "GAGAL menulis audit keputusan M1";
      return;
   }
   g_m1LastDecisionBar = barTime;
   g_m1RecordedDecisions++;
   g_m1LastDecisionText = M1RResultName(result) + " | " + g_status;
}

void M1RProcessClosedBar(const MqlTick &tick)
{
   if(!InpM1RecorderEnable || !g_m1RecorderReady) return;
   datetime closedBarTime = iTime(sym, PERIOD_M1, 1);
   if(closedBarTime <= 0 || closedBarTime <= g_m1LastRecordedBar) return;

   MqlRates rates[];
   ArraySetAsSeries(rates, true);
   if(CopyRates(sym, PERIOD_M1, 1, 10, rates) != 10) return;

   UpdateModel();
   bool marketWritten = true;
   if(InpM1RecordMarketBars)
      marketWritten = M1RWriteMarketBar(rates[0], tick);

   if(!marketWritten) return;

   if(InpM1RecordSetupCandidates)
   {
      for(int sideIndex = 0; sideIndex < 2; sideIndex++)
      {
         int direction = sideIndex == 0 ? 1 : -1;
         string setup = "";
         bool found = g_ready && FindSetup(direction, rates, setup);
         M1RWriteCandidate(rates[0], rates, direction, found, setup, tick);
      }
   }

   g_m1LastRecordedBar = closedBarTime;
   g_m1LastRecordedBarText = TimeToString(closedBarTime, TIME_DATE|TIME_MINUTES);
   if(g_m1RecorderStatus == "AKTIF | log market, kandidat dan keputusan pada M1")
      g_m1RecorderStatus = "AKTIF | candle M1 terakhir berhasil disimpan";
}

int OnInit()
{
   sym = _Symbol;
   if(_Period != PERIOD_M1)
   { Alert("Gunakan chart BTCUSDm timeframe M1. Mesin entry dan pencatatan utama berjalan pada candle M1."); return INIT_FAILED; }
   if(StringCompare(sym, "BTCUSDm", false) != 0)
   { Alert("EA ini khusus simbol Exness BTCUSDm. Pasang pada chart BTCUSDm M1."); return INIT_FAILED; }
   string currency = AccountInfoString(ACCOUNT_CURRENCY);
   if(currency != "USD")
   { Alert("EA BTCUSDm memerlukan akun dengan mata uang saldo USD agar kalkulasi risiko/target akurat (DEMO maupun REAL)."); return INIT_FAILED; }
   g_cur = 1.0;
   g_lot = InpLot;
   double expectedContract = 1.00;
   double serverContract = SymbolInfoDouble(sym, SYMBOL_TRADE_CONTRACT_SIZE);
   if(serverContract <= 0.0 || MathAbs(serverContract - expectedContract) > 0.000001)
   { Alert(StringFormat("Contract size BTCUSDm tidak sesuai. Diharapkan %.2f, server memberi %.8f. EA dihentikan agar risiko tidak salah.", expectedContract, serverContract)); return INIT_FAILED; }
   if(!MQLInfoInteger(MQL_TESTER) && !InpAllowReal &&
      AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_REAL)
   { Alert("Akun REAL dikunci. Ubah InpAllowReal=true setelah uji DEMO."); return INIT_FAILED; }
   if(TPMinUSD() <= 0.0 || TPMaxUSD() < TPMinUSD() || MaxRiskUSD() <= CostUSD() || InpMinRR <= 0.0)
   { Alert("Input TP / risiko tidak valid"); return INIT_PARAMETERS_INCORRECT; }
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
   g_hADX_M1 = iADX(sym, PERIOD_M1, 14); // Panel/recorder only; not used by the entry gate.
   if(g_hADX_M1 == INVALID_HANDLE)
      Print("ADX M1 monitor tidak tersedia; kolom ADX M1 akan ditampilkan sebagai 0.0.");
   g_hSMCOBATR = iATR(sym, InpSMCOrderBlockTF, 14);
   if(g_hSMCOBATR == INVALID_HANDLE && InpSMCEnable && InpSMCShowOrderBlocks)
      Print("SMC OB ATR handle tidak tersedia; zona OB akan memakai fallback point.");

   g_orbMagic = InpMagic + InpORBMagicOffset;
   trade.SetExpertMagicNumber((ulong)InpMagic);
   trade.SetDeviationInPoints((ulong)InpDeviation);
   trade.SetTypeFillingBySymbol(sym);
   trade.SetAsyncMode(false);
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
      PrintFormat("Exness Standard USD | Lot %.2f | P/L per perubahan harga 1.00 = %.4f USD | contract size server %.2f (expected %.2f) | margin %.2f %s | free margin %.2f %s",
                  g_lot, ValuePerDollar(ask), SymbolInfoDouble(sym, SYMBOL_TRADE_CONTRACT_SIZE), expectedContract,
                  need, MoneyUnit(), AccountInfoDouble(ACCOUNT_MARGIN_FREE), MoneyUnit());
      if(need * 1.2 > AccountInfoDouble(ACCOUNT_MARGIN_FREE))
         Alert(StringFormat("Margin kurang: butuh sekitar %.2f %s. Cek leverage akun.", need * 1.2, MoneyUnit()));
   }

   ArrayInitialize(g_cnt, 0);
   g_day = DayStart();
   M1RInitialize();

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

   EventSetTimer(1);
   if(InpTgEnable && !TgReady() && !MQLInfoInteger(MQL_TESTER))
      Print("Telegram belum aktif: isi token dan chat ID di Inputs");
   Queue(StringFormat(
      "🚀 <b>Scalper BTC M1 v5.55 aktif</b> di %s\n"
      "Akun: %s | Lot: %.2f lot | Contract: %.2f\n"
      "Daily loss cap: NONE | Daily scalping trade cap: NONE\n"
      "Closed positions: %d | Win rate: %.2f%%\n"
      "Accumulated P/L: %.2f %s",
      sym, MoneyUnit(), g_lot, SymbolInfoDouble(sym, SYMBOL_TRADE_CONTRACT_SIZE), g_journalClosedPositions,
      JournalWinRate(), g_journalAccumulatedNet, MoneyUnit()));
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   EventKillTimer();
   if(g_bookSubscribed) MarketBookRelease(sym);
   if(g_keyboardControlCaptured) ChartSetInteger(0, CHART_KEYBOARD_CONTROL, g_prevKeyboardControl);
   IndicatorRelease(g_hADX);
   if(g_hADX_M1 != INVALID_HANDLE) IndicatorRelease(g_hADX_M1);
   if(g_hSMCOBATR != INVALID_HANDLE) IndicatorRelease(g_hSMCOBATR);
   if(g_infoCanvasCreated)
   {
      g_infoCanvas.Destroy();
      g_infoCanvasCreated = false;
   }
   ObjectDelete(0, "SC5_INFO_PANEL");
   ObjectDelete(0, "SC5_SUP");
   ObjectDelete(0, "SC5_RES");
   for(int i = 0; i < TF_N; i++)
   {
      IndicatorRelease(g_tf[i].hFast);
      IndicatorRelease(g_tf[i].hSlow);
      IndicatorRelease(g_tf[i].hATR);
      IndicatorRelease(g_tf[i].hRSI);
   }
   Comment("");
}

void OnTick()
{
   MqlTick tick;
   if(!SymbolInfoTick(sym, tick) || tick.bid <= 0.0 || tick.ask <= tick.bid) return;

   ManagePositions(tick);
   if(InpORBEnable) ORBManagePositions();
   StoreTick(tick);
   M1RProcessClosedBar(tick);

   if(DayStart() != g_day)
   {
      g_day = DayStart();
      ArrayInitialize(g_cnt, 0);
   }

   datetime bar = iTime(sym, PERIOD_M1, 0);
   if(bar != g_bar)
   {
      if(!g_barDone && g_pending >= 0)
      {
         g_cnt[g_pending]++;
         M1RRecordDecision(g_bar, g_pending, tick, "BAR_ROLLOVER");
      }
      datetime prev = iTime(sym, PERIOD_M1, 1);
      if(bar - prev > 1800) g_resume = bar + InpWaitAfterOpenMin * 60;
      g_bar = bar;
      g_barDone = false;
      g_pending = -1;
      UpdateModel();
   }
   CheckSpike(tick);
   if(g_barDone) return;

   if(TimeCurrent() - bar > InpEntryWindowSec)
   {
      if(g_pending >= 0)
      {
         g_cnt[g_pending]++;
         M1RRecordDecision(bar, g_pending, tick, "ENTRY_WINDOW_EXPIRED");
         Print("Lewat: ", g_status);
      }
      g_barDone = true;
      return;
   }

   UpdateModel();
   if(!g_ready)
   {
      g_status = "Memuat history MTF; evaluasi diulang pada tick berikutnya";
      g_pending = R_FILTER; // hanya untuk audit jika data belum siap sampai jendela M1 berakhir
      return;
   }

   int result = TryEntry(tick);
   if(result == R_SPREAD || result == R_TICK) { g_pending = result; return; } // coba lagi dalam jendela
   M1RRecordDecision(bar, result, tick, "FINAL_ENTRY_EVALUATION");
   g_cnt[result]++;
   g_barDone = true;
   g_pending = -1;
   PrintFormat("M1 EVALUATION %s | bias=%d ADX=%.1f ATR=%.2f spread=%.2f | %s", TimeToString(bar, TIME_DATE|TIME_MINUTES), g_bias, g_adx, g_tf[0].atr, tick.ask - tick.bid, g_status);
}

void OnTimer()
{
   // SMC diperbarui periodik dari candle tertutup; tidak memindai seluruh history setiap tick.
   if(InpSMCEnable && (g_lastSMCUpdate == 0 || TimeLocal() - g_lastSMCUpdate >= MathMax(5, InpSMCUpdateSeconds)))
      UpdateSMCToolkit();
   if(InpORBEnable) ORBProcess();
   MqlTick recorderTick;
   if(SymbolInfoTick(sym, recorderTick) && recorderTick.bid > 0.0 && recorderTick.ask > recorderTick.bid)
      M1RProcessClosedBar(recorderTick);
   // Terminal analytics refresh live every 5 seconds; Telegram snapshot is candle-locked.
   if(g_lastAnalyticsUpdate == 0 || TimeLocal() - g_lastAnalyticsUpdate >= 5)
   {
      UpdateMarketAnalytics();
      g_lastAnalyticsUpdate = TimeLocal();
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
