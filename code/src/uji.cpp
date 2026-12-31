// Pengujian tanpa alat (env:uji, dijalankan di QEMU lewat tools/uji_qemu.py).
#ifdef BOTJAH_UJI
#include <Arduino.h>
#include <Preferences.h>
#include "botjah.h"
#include "system/DeviceId.h"

static int s_fail = 0, s_pass = 0;
static void cek(bool ok, const char* nama) { ok ? s_pass++ : s_fail++; Serial.printf("%s %s\n", ok ? "LULUS" : "GAGAL", nama); }

static void run(uint32_t ms) { for (const uint32_t t = millis(); millis() - t < ms; delay(5)) tick(); }

/// Kirim isi kanvas lewat serial: pasangan jumlah(4 hex) + warna(4 hex) per baris.
static void foto(const char* nama, bool gambar = true) {
    if (gambar) drawFrame(millis());
    const uint16_t* p = (const uint16_t*)display.canvas().getBuffer();
    Serial.printf("\nFOTO %s\n", nama);
    for (int i = 0, k = 0; i < LCD_SIZE * LCD_SIZE;) {
        int n = 1;
        while (i + n < LCD_SIZE * LCD_SIZE && p[i + n] == p[i]) n++;
        Serial.printf("%04X%04X", n, __builtin_bswap16(p[i]));
        if (++k % 16 == 0) Serial.println();
        i += n;
    }
    Serial.println("\nAKHIR");
}

static EarAction s_ev[8];
static int s_n = 0;
static void sentuh(EarInput& e, uint32_t& t, uint32_t ms, bool l, bool r) { for (uint32_t k = t + ms; t < k; t += 5) e.process(t, l, r); }

static void ujiTelinga() {
    static EarInput e;
    e.setCallback([](EarAction a) { if (s_n < 8) s_ev[s_n++] = a; });
    uint32_t t = 1000;
    auto reset = [&] { sentuh(e, t, 400, 0, 0); s_n = 0; };
    reset(); sentuh(e, t, 100, 1, 0); sentuh(e, t, 400, 0, 0); cek(s_n == 1 && s_ev[0] == EAR_CLICK_LEFT, "ketuk kiri");
    reset(); sentuh(e, t, 100, 0, 1); sentuh(e, t, 400, 0, 0); cek(s_n == 1 && s_ev[0] == EAR_CLICK_RIGHT, "ketuk kanan");
    reset(); sentuh(e, t, 500, 0, 1); sentuh(e, t, 400, 0, 0); cek(s_n == 1 && s_ev[0] == EAR_CLICK_RIGHT, "ketuk agak lama tetap ketuk");
    reset(); sentuh(e, t, 60, 1, 0); sentuh(e, t, 80, 1, 1); sentuh(e, t, 60, 0, 1); sentuh(e, t, 400, 0, 0); cek(s_n == 1 && s_ev[0] == EAR_CLICK_BOTH, "ketuk keduanya");
    reset(); sentuh(e, t, 80, 1, 0); sentuh(e, t, 60, 0, 0); sentuh(e, t, 80, 0, 1); sentuh(e, t, 400, 0, 0); cek(s_n == 1 && s_ev[0] == EAR_CLICK_BOTH, "ketuk berurutan cepat = keduanya");
    reset(); sentuh(e, t, 1200, 0, 1); sentuh(e, t, 400, 0, 0); cek(s_n == 2 && s_ev[0] == EAR_HOLD_RIGHT && s_ev[1] == EAR_RELEASE_RIGHT, "tahan kanan lalu lepas");
    reset(); sentuh(e, t, 60, 1, 0); sentuh(e, t, 1200, 1, 1); sentuh(e, t, 60, 1, 0); sentuh(e, t, 400, 0, 0); cek(s_n == 2 && s_ev[0] == EAR_HOLD_BOTH && s_ev[1] == EAR_RELEASE_BOTH, "tahan keduanya");
    reset(); sentuh(e, t, 15, 1, 0); sentuh(e, t, 400, 0, 0); cek(s_n == 0, "gangguan singkat diabaikan");
}

static BleEvent ev(BleEventType t, std::initializer_list<int> d) { BleEvent e; e.type = t; e.len = 0; for (int v : d) e.data[e.len++] = v; return e; }
static BleEvent pesan(const char* judul, const char* isi) {
    BleEvent e; e.type = BLE_EV_NOTIF; e.data[0] = strlen(judul); e.len = 1 + strlen(judul) + strlen(isi);
    memcpy(e.data + 1, judul, strlen(judul)); memcpy(e.data + 1 + strlen(judul), isi, strlen(isi)); return e;
}

void loop() {
    ujiTelinga();
    cek(display.canvas().getBuffer() != nullptr, "kanvas 240x240 muat di RAM");
    cek(!rtc.valid(), "jam belum disetel saat baru menyala");
    state = STATE_CLOCK; foto("jam_kosong"); state = STATE_FACE;

    onBle(ev(BLE_EV_TIME, {2027 >> 8, 2027 & 255, 2, 30, 25, 0, 0, 0}));
    cek(!rtc.valid(), "waktu ngawur ditolak");
    onBle(ev(BLE_EV_TIME, {2027 >> 8, 2027 & 255, 1, 4, 6, 29, 57, 1}));      // Senin
    cek(rtc.valid() && rtc.now().tm_hour == 6 && rtc.now().tm_wday == 1, "waktu dari aplikasi");

    for (int i = 0; i < 5; i++) onBle(ev(BLE_EV_ALARM, {i, 0, 0, 0, 0, 0}));
    cek(alarms.secondsToNext(rtc.now()) == -1, "tidak ada alarm aktif");
    onBle(ev(BLE_EV_ALARM, {1, 6, 0, 1 << 1, 0, 1}));
    cek(abs(alarms.secondsToNext(rtc.now()) - (7 * 86400 - 1797)) <= 1, "alarm Senin yang sudah lewat = minggu depan");
    onBle(ev(BLE_EV_ALARM, {0, 6, 30, 62, 2, 1}));
    cek(alarms.secondsToNext(rtc.now()) <= 3, "alarm berikutnya 3 detik lagi");
    cek(!alarms.syncFromData((const uint8_t*)"\x09\x06\x1e\x3e\x00\x01", 6), "slot alarm salah ditolak");
    run(3600);
    cek(state == STATE_ALARM_ACTIVE, "alarm berbunyi tepat waktu");
    foto("alarm_bunyi");
    onEar(EAR_CLICK_LEFT);
    run(900);
    cek(state == STATE_FACE && mood.mood() == EXPR_HAPPY, "sentuh telinga mematikan alarm, tidak berulang");
    cek(Power::sleepSeconds(3600) == 3508 && Power::sleepSeconds(10) == 5 && Power::sleepSeconds(-1) == 0, "bangun lebih awal sebelum alarm");
    run(1500);

    onEar(EAR_CLICK_RIGHT); cek(state == STATE_CLOCK, "geser ke jam"); foto("jam");
    onEar(EAR_CLICK_RIGHT);
    onBle(ev(BLE_EV_ALARM, {2, 12, 15, 0, 1, 1})); onBle(ev(BLE_EV_ALARM, {3, 21, 5, 65, 1, 1})); foto("daftar_alarm");
    onEar(EAR_CLICK_RIGHT); cek(state == STATE_STATUS, "geser ke status"); foto("status");
    onEar(EAR_CLICK_RIGHT); cek(state == STATE_STATUS, "berhenti di layar terakhir");
    onEar(EAR_CLICK_BOTH); cek(state == STATE_MENU, "buka menu"); foto("menu_kecerahan");
    onEar(EAR_CLICK_RIGHT); const int v = audio.volume(); onEar(EAR_CLICK_BOTH); cek(audio.volume() == v + 20, "menu volume"); foto("menu_volume");
    onEar(EAR_CLICK_LEFT); onEar(EAR_CLICK_LEFT); cek(menu.selected() == MENU_ABOUT, "menu memutar ke belakang");
    onEar(EAR_HOLD_BOTH); cek(state == STATE_FACE, "tahan keduanya = kembali");

    onBle(ev(BLE_EV_SETTINGS, {255, 35})); cek(audio.volume() == 35, "volume dari aplikasi");
    { uint8_t i[9]; char k[16]; DeviceId::info(i);
      snprintf(k, sizeof(k), "%02X%02X-%02X%02X-%02X%02X", i[1], i[2], i[3], i[4], i[5], i[6]);
      cek(DeviceId::code() == k && DeviceId::bleName() == String("BOTJAH-") + (k + 10), "kode alat = MAC ESP32");
      cek(i[0] == 1 && String(i[7]) + "." + String(i[8]) == FIRMWARE_VERSION, "versi firmware untuk aplikasi"); }
    { extern uint8_t look[3];
      cek(look[0] == COLOR_HITAM && look[1] == EARS_KUCING && look[2] == TAIL_KUCING, "bentuk bawaan: hitam, telinga dan ekor kucing");
      onBle(ev(BLE_EV_LOOK, {1, 9, 0, 0})); onBle(ev(BLE_EV_LOOK, {2, 0, 0, 0})); onBle(ev(BLE_EV_LOOK, {1, 0})); cek(look[0] == COLOR_HITAM, "bentuk salah ditolak");
      onBle(ev(BLE_EV_LOOK, {1, COLOR_ABU, EARS_BERUANG, TAIL_BERUANG})); cek(look[0] == COLOR_ABU && look[1] == EARS_BERUANG && look[2] == TAIL_BERUANG, "bentuk baru dari aplikasi");
      Preferences p; uint8_t l[3] = {}; p.begin("botjah", true); p.getBytes("bentuk", l, 3); p.end(); cek(!memcmp(l, look, 3), "bentuk tersimpan di alat");
      p.begin("botjah", false); p.remove("bentuk"); p.end(); }
    onBle(pesan("Ibu", "Jangan lupa makan siang ya, nanti sore ibu jemput di depan sekolah \xF0\x9F\x98\x8A"));
    run(200); cek(mood.mood() == EXPR_VERY_HAPPY && notif.active(), "pesan masuk"); foto("pesan_hal1"); run(2500); foto("pesan_hal2"); run(2500); foto("pesan_hal3");
    notif.dismiss(); ble.post(BLE_EV_NOTIF, (const uint8_t*)"\x03" "IbuHalo", 8); tick(); cek(notif.active() && notif.message() == "Halo", "pesan lewat antrean Bluetooth");
    run(4700); cek(notif.active(), "pesan tampil hampir 5 detik"); run(500); cek(!notif.active(), "pesan tertutup sendiri");
    onBle(pesan("Ibu", "Halo"));
    onEar(EAR_CLICK_LEFT); cek(!notif.active() && state == STATE_FACE, "ketuk menutup pesan");
    onBle(ev(BLE_EV_NOTIF, {50, 'a', 'b'})); cek(!notif.active(), "pesan rusak ditolak");
    onBle(ev(BLE_EV_COUPLE, {0})); run(100); cek(mood.mood() == EXPR_LOVE, "pelukan dari pasangan"); foto("pelukan"); notif.dismiss();
    onEar(EAR_HOLD_RIGHT); cek(mood.mood() == EXPR_CONFUSED, "bicara tanpa HP = bingung");
    ble.ujiSambung(true);
    ble.ujiEvent[0] = 99; ble.post(BLE_EV_NOTIF, (const uint8_t*)"\x03" "IbuHalo", 8); tick();
    onEar(EAR_HOLD_LEFT); cek(!notif.active() && ble.ujiEvent[0] == 0, "tahan saat ada pesan: langsung membalas");
    onEar(EAR_HOLD_LEFT); cek(ble.ujiEvent[0] == 0 && mood.mood() == EXPR_LOVE, "tahan kiri mengirim pelukan");
    onEar(EAR_HOLD_RIGHT); cek(ble.ujiEvent[0] == DEV_EV_VOICE_START && mood.mood() == EXPR_LISTENING, "tahan kanan mulai merekam");
    { static uint8_t suara[160]; for (int i = 0; i < 500; i++) ble.sendVoice(suara, 160); }
    onEar(EAR_RELEASE_RIGHT); cek(ble.ujiEvent[0] == DEV_EV_VOICE_END && ble.ujiEvent[1] == 0x80 && ble.ujiEvent[2] == 0x38 && ble.ujiEvent[3] == 1, "lepas kanan menutup rekaman, jumlah byte benar");
    onEar(EAR_HOLD_RIGHT); ble.ujiEvent[0] = 0; run(RECORD_MAX_MS + 200); cek(ble.ujiEvent[0] == DEV_EV_VOICE_END, "rekaman berhenti sendiri di batas waktu");
    ble.ujiSambung(false);
    onShake(); run(100); cek(mood.mood() == EXPR_DIZZY, "digoyang = pusing");
    run(3300); Serial.printf("(suasana sesudah pusing: %d)\n", mood.mood()); cek(mood.mood() != EXPR_DIZZY, "pusing berakhir");   // bisa santai atau ekspresi acak
    cek(BatteryMonitor::percentFor(3.2f) == 0 && BatteryMonitor::percentFor(3.8f) == 50 && BatteryMonitor::percentFor(4.2f) == 100, "persen baterai");

    static MoodEngine m;
    { LGFX_Sprite& c = display.canvas(); c.fillScreen(0); Screens::status(c, 64, true, 3.88f, true, true, false, 60); foto("status_baterai", false); }
    m.update(1000, 0, 80, 12); cek(m.mood() == EXPR_IDLE, "tanpa kejadian = santai");
    m.update(1000, SLEEPY_AFTER_MS, 80, 12); cek(m.mood() == EXPR_SLEEPY, "5 menit diam = ngantuk");
    m.update(1000, SLEEPING_AFTER_MS, 80, 12); cek(m.mood() == EXPR_SLEEPING, "10 menit diam = tidur");
    m.update(1000, 0, 10, 12); cek(m.mood() == EXPR_HUNGRY, "baterai 10% = lapar");

    for (int i = 0; i < EXPR_COUNT; i++) {
        char n[16]; snprintf(n, sizeof(n), "wajah_%02d", i);
        mood.force((FaceExpressionType)i, 60000); state = STATE_FACE;
        face.setExpression((FaceExpressionType)i); face.update(millis() + 1000); foto(n);
    }
    Serial.printf("RAM sisa terkecil %u\nSELESAI lulus=%d gagal=%d\n", ESP.getMinFreeHeap(), s_pass, s_fail);
    for (;;) delay(1000);
}
#endif
