#ifndef CONFIG_H
#define CONFIG_H
#include <stdint.h>

// ============================================================
// BOTJAH V4 - ESP32-C3 Super Mini, LCD bulat GC9A01 1,28" 240x240
// Diagram kabel lengkap: WIRING.md
// ============================================================
#define FIRMWARE_VERSION    "5.0"

// ===================== BENTUK ALAT INI =====================
// Dibaca aplikasi saat pairing, supaya tampilannya langsung sama dengan alatnya.
// Ganti sesuai hasil cetak. Bisa juga diubah dari aplikasi: Dandani > Simpan ke BOTJAH.
enum LookColor : uint8_t { COLOR_KREM = 0, COLOR_OREN, COLOR_ABU, COLOR_HITAM, COLOR_PUTIH, LOOK_COLORS };
enum LookEars  : uint8_t { EARS_KUCING = 0, EARS_MUNGIL, EARS_LANCIP, EARS_BERUANG, EARS_KELINCI, LOOK_EARS };
enum LookTail  : uint8_t { TAIL_KUCING = 0, TAIL_BERUANG, TAIL_KELINCI, TAIL_TANPA, LOOK_TAILS };
#define DEFAULT_COLOR       COLOR_HITAM
#define DEFAULT_EARS        EARS_KUCING
#define DEFAULT_TAIL        TAIL_KUCING

// ===================== PIN =====================
// GPIO0-5 bisa membangunkan alat dari tidur, jadi sentuh dan getar ada di sana.
#define PIN_BATT_ADC        0   // titik tengah 100k + 100k dari baterai
#define PIN_TOUCH_LEFT      1   // TTP223 telinga kiri (HIGH = disentuh)
#define PIN_LCD_DC          2
#define PIN_TOUCH_RIGHT     3   // TTP223 telinga kanan
#define PIN_SHAKE           4   // SW-18010P ke GND, pull-up internal
#define PIN_AUDIO           5   // PWM (sigma-delta) -> filter -> PAM8403
#define PIN_LCD_SCLK        6
#define PIN_LCD_MOSI        7
#define PIN_MIC_SCK         8
#define PIN_MIC_WS          9
#define PIN_LCD_BLK         10  // biarkan kosong bila modul LCD tidak punya pin BLK
#define PIN_MIC_SD          20
#define PIN_LCD_RST         21
// LCD CS langsung ke GND, INMP441 L/R ke GND

// 1 = modul LCD punya pin BLK. 0 = tidak ada: kecerahan diatur dengan menggelapkan gambar.
#define LCD_HAS_BLK         1
#define LCD_SPI_HZ          40000000
#define LCD_INVERT          true    // ubah ke false bila warna terbalik seperti negatif foto
#define LCD_SIZE            240

// ===================== BATERAI =====================
#define BATT_V_FULL         4.15f
#define BATT_V_EMPTY        3.40f   // 0 %, tidur: di bawah ini tegangan sesudah dioda + regulator kurang untuk ESP32
#define BATT_V_PRESENT      2.50f   // di bawah ini = pembagi tegangan belum dipasang
#define BATT_DIVIDER        2.0f
#define BATT_UPDATE_MS      10000

// ===================== TELINGA & GETAR =====================
#define EAR_DEBOUNCE_MS     30
#define EAR_HOLD_MS         700
#define EAR_BOTH_WINDOW_MS  140     // jeda agar ketukan kiri+kanan dihitung bersamaan
#define SHAKE_PULSES        6       // makin kecil makin peka
#define SHAKE_WINDOW_MS     700
#define WAKE_BY_SHAKE       0       // 1 = goyangan membangunkan. Boros bila dipakai jadi gantungan tas.

// ===================== WAKTU & DAYA =====================
#define WATER_GOAL          8           // gelas per hari, sama dengan aplikasi
#define WATER_SYNC          0x10        // jadwal minum, lewat karakteristik alarm (nomor slot alarm hanya 0-4)
#define MEAL_GOAL           3           // kali makan per hari, sama dengan aplikasi
#define MEAL_SYNC           0x11        // jadwal makan, bentuknya sama dengan minum
#define NEEDS_SYNC          0x12        // [menit sampai lapar (2 byte), menit sampai haus (2 byte)], 0xFFFF = tidak pernah
#define DRINK_MS            3500
#define THINK_MAX_MS        125000UL    // menunggu jawaban AI, sedikit lebih lama dari batas di aplikasi
#define REMINDER_AWAKE_MS   60000UL     // terbangun hanya untuk mengingatkan: tidur lagi sesudah 1 menit
#define NOTIF_DISPLAY_MS    5000
#define NOTIF_MAX           660     // huruf; aplikasi mengirim paling banyak 600, dibagi per 150
#define NOTIF_PAGE_MS       2500    // pesan panjang dibagi per 2 baris, berganti otomatis
#define DIM_AFTER_MS        60000UL     // layar diredupkan
#define SLEEPY_AFTER_MS     300000UL    // 5 menit: ngantuk
#define SLEEPING_AFTER_MS   600000UL    // 10 menit: tidur
#define SCREEN_OFF_AFTER_MS 780000UL    // 13 menit: layar mati (BLE tetap nyala)
#define DEEP_SLEEP_AFTER_MS 900000UL    // 15 menit: deep sleep bila HP tidak terhubung
#define ALARM_MAX_RING_MS   180000UL    // alarm berhenti sendiri setelah 3 menit
#define RECORD_MAX_MS       30000UL

// ===================== UPDATE FIRMWARE =====================
#define OTA_MIN_BATTERY     30          // persen
#define OTA_TIMEOUT_MS      20000UL     // kiriman terhenti selama ini = batal
#define OTA_CONFIRM_MS      10000UL     // firmware baru dianggap sehat sesudah berjalan selama ini

// ===================== TAMPILAN =====================
enum AppState : uint8_t {
    STATE_FACE = 0, STATE_CLOCK, STATE_ALARM_LIST, STATE_STATUS,   // digeser dengan telinga
    STATE_MENU, STATE_ALARM_ACTIVE,
};
#define SCROLL_SCREEN_LAST  STATE_STATUS

enum EarAction : uint8_t {
    EAR_NONE = 0,
    EAR_CLICK_RIGHT, EAR_CLICK_LEFT, EAR_CLICK_BOTH,
    EAR_HOLD_RIGHT, EAR_HOLD_LEFT, EAR_HOLD_BOTH,
    EAR_RELEASE_RIGHT, EAR_RELEASE_LEFT, EAR_RELEASE_BOTH,
};

// Urutan sama dengan MoodType di aplikasi dan gambar di faces_data.cpp
enum FaceExpressionType : uint8_t {
    EXPR_IDLE = 0, EXPR_HAPPY, EXPR_VERY_HAPPY, EXPR_SAD, EXPR_ANGRY, EXPR_ANNOYED,
    EXPR_DIZZY, EXPR_CONFUSED, EXPR_SLEEPY, EXPR_SLEEPING, EXPR_LOVE, EXPR_WALKIE_RECV,
    EXPR_LISTENING, EXPR_TALKING, EXPR_WINK, EXPR_SHY, EXPR_SURPRISED, EXPR_HUNGRY,
    EXPR_DRINKING,
    EXPR_THINKING,      // digambar dari wajah santai + titik-titik, tidak punya gambar sendiri
    EXPR_EATING, EXPR_THIRSTY,      // sama, ditambah nasi kepal atau tetes air
    EXPR_COUNT
};

// Chat AI di aplikasi, lewat karakteristik pasangan
#define AI_THINKING         5
#define AI_ANSWER           6           // [6, lama bicara dalam detik, wajah sesudahnya (boleh tidak ada)]
#define AI_FAILED           7
#define VOW                 9           // [9, 0 mengajak | 1 diajak | 2 batal, nama]: janji dua telinga
#define VOW_DONE            10          // [10, nama]: resmi berpasangan
#define VOW_HOLD_MS         3000        // lama menahan kedua telinga
#define VOW_WAIT_MS         60000UL
#define PET_EAT             8           // [8, kali makan hari ini]: pemiliknya makan, BOTJAH ikut makan

#define MAX_ALARMS          5

// Warna RGB565
#define COLOR_BG            0x0000
#define COLOR_TEXT          0xFFFF
#define COLOR_MUTED         0xAD98
#define COLOR_OFF           0x632F
#define COLOR_YELLOW        0xFEE3
#define COLOR_PINK          0xFC76
#define COLOR_PINK_DARK     0x3863
#define COLOR_RED           0xF967
#define COLOR_GREEN         0x3693

// ===================== BLE (sama dengan aplikasi) =====================
#define BLE_DEVICE_NAME "BOTJAH"
#define BLE_MTU_SIZE    247
#define BLE_PAIR_MS     60000UL     // HP yang belum lolos kode diputus sesudah ini
#define BLE_SERVICE_UUID            "b07a4001-1234-4321-abcd-000000000000"
#define BLE_CHAR_TIME_SYNC_UUID     "b07a4002-1234-4321-abcd-000000000000"
#define BLE_CHAR_NOTIFICATION_UUID  "b07a4003-1234-4321-abcd-000000000000"
#define BLE_CHAR_COUPLE_UUID        "b07a4004-1234-4321-abcd-000000000000"
#define BLE_CHAR_DEVICE_STATUS_UUID "b07a4005-1234-4321-abcd-000000000000"
#define BLE_CHAR_AUDIO_STREAM_UUID  "b07a4006-1234-4321-abcd-000000000000"
#define BLE_CHAR_WALKIE_CMD_UUID    "b07a4007-1234-4321-abcd-000000000000"
#define BLE_CHAR_QUICK_ACTION_UUID  "b07a4008-1234-4321-abcd-000000000000"
#define BLE_CHAR_ALARM_SYNC_UUID    "b07a4009-1234-4321-abcd-000000000000"
#define BLE_CHAR_SETTINGS_UUID      "b07a400a-1234-4321-abcd-000000000000"
#define BLE_CHAR_LOOK_UUID          "b07a400b-1234-4321-abcd-000000000000"   // [versi 1, warna, telinga, ekor]
#define BLE_CHAR_INFO_UUID          "b07a400c-1234-4321-abcd-000000000000"   // [versi 1, MAC 6 byte, firmware mayor, minor]
#define BLE_CHAR_OTA_UUID           "b07a400d-1234-4321-abcd-000000000000"   // perintah dan jawaban update, lihat OtaManager.h
#define BLE_CHAR_WIFI_UUID          "b07a400f-1234-4321-abcd-000000000000"   // Wi-Fi alat, lihat WifiLink.h
#define BLE_CHAR_OTA_DATA_UUID      "b07a400e-1234-4321-abcd-000000000000"   // [posisi 4 byte][isi maks 240 byte]

// ===================== INTERNET =====================
// Hanya satu radio yang menyala: Wi-Fi bila ada yang terdaftar, atau Bluetooth bila dipilih di alat. Pindah = mulai ulang.
#define LINK_ASK_MS         30000UL     // lama pertanyaan "pakai Bluetooth?" di layar
#define LINK_SWITCH_MS      1500        // jeda supaya jawaban sempat sampai ke aplikasi
// Perantara umum untuk uji coba, sama dengan aplikasi (Social.brokerUrl). Ganti dengan server sendiri sebelum dijual.
#define LINK_BROKER         "mqtt://broker.emqx.io:1883"
#define LINK_MIN_BATTERY    30          // persen; di atas ini alat tidak tidur nyenyak selama tersambung Wi-Fi

// ===================== SUARA =====================
// Suara lewat BLE: PCM 8-bit unsigned, 8000 Hz, mono (dua arah)
#define VOICE_RATE          8000
#define MIC_SAMPLE_RATE     16000
#define VOICE_ASK_MS        60000UL     // lama tawaran mendengar suara teman
#define VOICE_CHUNK         160     // 20 ms per paket BLE

#endif
