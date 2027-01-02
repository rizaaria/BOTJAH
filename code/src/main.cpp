// BOTJAH V4 - ESP32-C3 Super Mini
#include <Arduino.h>
#include <Preferences.h>
#include "system/DeviceId.h"
#include "botjah.h"

DisplayManager      display;
FaceEngine          face(display);
EarInput            ears;
ShakeSensor         shake;
BatteryMonitor      battery;
ClockManager        rtc;
AudioManager        audio;
AlarmManager        alarms;
MicManager          mic;
BLEManager          ble;
MoodEngine          mood;
MenuSystem          menu;
NotificationManager notif;
OtaManager          ota;
WifiLink            net;
DailyReminder       water("minum", WATER_SYNC, WATER_GOAL), meals("makan", MEAL_SYNC, MEAL_GOAL);
bool g_english = false;
RTC_DATA_ATTR static time_t s_hungryAt = 0, s_thirstyAt = 0;     // 0 = tidak pernah

AppState state = STATE_FACE;
static uint32_t lastActivity = 0, ringStart = 0, recordStart = 0, settingsChanged = 0;
static int8_t ringSlot = 0;
static uint8_t brightness = 100;
static bool screenOff = false;
static bool untouched = true;       // belum disentuh atau dipakai sejak menyala
static int32_t pairCode = -1;       // kode pairing di layar, -1 = tidak ada
static uint32_t pairStart = 0;
static FaceExpressionType afterTalk = EXPR_HAPPY;   // wajah sesudah menjawab
static bool nearby = true;          // Bluetooth yang menyala; false = Wi-Fi. Tidak pernah dua-duanya
static uint32_t restartAt = 0, askStart = 0;
static WifiTrouble asking = WIFI_FINE;     // pertanyaan "pakai Bluetooth?" di layar
static struct { bool on, asked; String name; uint32_t since, hold; } vow;      // janji dua telinga
static struct { bool on; String name; uint32_t since; } heard;       // suara teman menunggu didengar
uint8_t look[3] = {DEFAULT_COLOR, DEFAULT_EARS, DEFAULT_TAIL};

// ── Pengaturan tersimpan ─────────────────────────────────────
static bool lookValid(const uint8_t* l) { return l[0] < LOOK_COLORS && l[1] < LOOK_EARS && l[2] < LOOK_TAILS; }

static void loadSettings() {
    Preferences p;
    p.begin("botjah", false);
    brightness = p.getUChar("cerah", 100);
    audio.setVolume(p.getUChar("volume", 60));
    audio.setMuted(p.getBool("senyap", false));
    g_english = p.getBool("inggris", false);
    uint8_t l[3];
    if (p.getBytesLength("bentuk") == 3 && p.getBytes("bentuk", l, 3) == 3 && lookValid(l)) memcpy(look, l, 3);
    p.end();
}

static void saveSettings() {
    Preferences p;
    p.begin("botjah", false);
    p.putUChar("cerah", brightness);        // NVS hanya menulis bila nilainya berubah
    p.putUChar("volume", audio.volume());
    p.putBool("senyap", audio.muted());
    p.putBool("inggris", g_english);
    p.end();
}

static void settingsDirty() { settingsChanged = millis() | 1; ble.setLevels(brightness, audio.volume()); }

/// Ada HP yang mendengarkan, lewat Bluetooth atau internet
static bool linked() { return ble.connected() || net.live(); }

static void touchActivity() {
    lastActivity = millis();
    screenOff = false;
}

/// Pindah radio dengan mulai ulang, supaya RAM radio yang lama benar-benar bebas.
static void switchLink(bool wifi) {
    if (restartAt || (wifi && !net.saved())) return;
    saveSettings();
    net.choose(wifi);
    audio.stop();
    asking = WIFI_FINE;
    touchActivity();
    restartAt = (millis() + LINK_SWITCH_MS) | 1;
}

static void forgetAll() {
    ble.forgetPhones();
    net.forget();
    if (nearby) return;
    Preferences p;          // daftar HP hanya bisa dihapus saat Bluetooth menyala
    p.begin("botjah", false);
    p.putBool("lupa", true);
    p.end();
    switchLink(false);
}

/// Sekali saja tiap Wi-Fi bermasalah; tidak menyalakan layar yang sudah mati.
static void updateLink(uint32_t now) {
    static bool told = false;
    const WifiTrouble t = net.trouble();
    if (!t) { told = false; asking = WIFI_FINE; return; }
    if (asking && (now - askStart >= LINK_ASK_MS)) asking = WIFI_FINE;
    if (told || screenOff || state != STATE_FACE || vow.on || heard.on || recordStart || notif.active() || (untouched && Power::wokeByTimer())) return;
    told = true;
    asking = t;
    askStart = now;
    touchActivity();
    audio.play(SOUND_NOTIF);
}

// ── Telinga ──────────────────────────────────────────────────
static void stopRecording() {
    if (!recordStart) return;
    recordStart = 0;
    mic.stop();         // sisa suara ikut terkirim di sini
    ble.sendVoiceEnd();
    mood.force(EXPR_HAPPY, 2000);
}

static void runMenu() {
    switch (menu.selected()) {
        case MENU_BRIGHTNESS: brightness = brightness >= 100 ? 25 : min(brightness / 25 * 25 + 25, 100); break;
        case MENU_VOLUME:     audio.setVolume(audio.volume() >= 100 ? 20 : min(audio.volume() / 20 * 20 + 20, 100)); break;
        case MENU_LINK:
            if (net.saved()) { switchLink(nearby); return; }
            state = STATE_FACE;
            notif.push(TR("Belum ada Wi-Fi", "No Wi-Fi yet"), TR("Daftarkan dari aplikasi", "Add it from the app"));
            return;
        case MENU_PHONES:     if ((ble.phones() || net.saved()) && menu.confirm()) forgetAll(); return;
        case MENU_MUTE:       audio.setMuted(!audio.muted()); break;
        case MENU_ABOUT:      state = STATE_STATUS; return;
        default: return;
    }
    settingsDirty();
}

void onEar(EarAction a) {
    if (ota.active() || restartAt) return;
    untouched = false;
    if (a >= EAR_RELEASE_RIGHT) {
        if (a == EAR_RELEASE_RIGHT) stopRecording();
        vow.hold = 0;
        return;
    }
    const bool asleep = screenOff || mood.mood() == EXPR_SLEEPING;
    touchActivity();

    // Sentuhan pertama hanya membangunkan / mematikan alarm
    if (state == STATE_ALARM_ACTIVE) {
        audio.stop();
        state = STATE_FACE;
        mood.force(EXPR_HAPPY, 2000);
        return;
    }
    if (pairCode >= 0) {        // bukan HP-nya sendiri: tolak
        pairCode = -1;
        ble.dropPeer();
        return;
    }
    if (asking && state == STATE_FACE && !vow.on) {
        if (a == EAR_CLICK_BOTH) switchLink(false);
        asking = WIFI_FINE;
        return;
    }
    if (vow.on) {
        if (a == EAR_HOLD_BOTH) { vow.hold = millis() | 1; audio.play(SOUND_TICK); }
        else if (a == EAR_CLICK_LEFT || a == EAR_CLICK_RIGHT || a == EAR_CLICK_BOTH) vow.on = false;
        return;
    }
    if (heard.on && state == STATE_FACE && !notif.active()) {
        heard.on = false;
        if (a == EAR_CLICK_RIGHT) {
            if (!linked()) { mood.force(EXPR_CONFUSED, 2000); return; }
            audio.expectVoice();
            afterTalk = EXPR_HAPPY;
            ble.sendListen();
            mood.force(EXPR_WALKIE_RECV, 4000);
            return;
        }
        if (a == EAR_CLICK_LEFT || a == EAR_CLICK_BOTH) { mood.force(EXPR_HAPPY, 1500); return; }
    }
    if (audio.isVoice()) {      // sedang bicara: diam, lalu dengarkan bila telinga kanan ditahan
        audio.skipVoice();
        ble.sendVoiceStop();
        mood.force(EXPR_HAPPY, 1200);
        if (a != EAR_HOLD_RIGHT) return;
    }
    if (asleep) {
        state = STATE_FACE;
        mood.force(EXPR_SURPRISED, 1500);
        audio.play(SOUND_MEOW);
        return;
    }
    if (notif.active()) {       // ketuk kanan = halaman berikutnya, ketuk lain = tutup pesan, tahan = tutup lalu langsung balas
        if (a == EAR_CLICK_RIGHT && notif.next(millis())) return;
        notif.dismiss();
        if (a == EAR_CLICK_LEFT || a == EAR_CLICK_RIGHT || a == EAR_CLICK_BOTH) return;
    }

    switch (a) {
        case EAR_HOLD_RIGHT:        // bicara ke aplikasi selama ditahan
            state = STATE_FACE;
            if (linked()) {
                audio.stop();
                ble.sendVoiceStart();
                mic.start();
                recordStart = millis() | 1;
                mood.force(EXPR_LISTENING, RECORD_MAX_MS);
            } else mood.force(EXPR_CONFUSED, 2000);
            return;
        case EAR_HOLD_LEFT:         // kirim pelukan
            state = STATE_FACE;
            ble.sendCoupleAction(0);
            mood.force(EXPR_LOVE, 3000);
            audio.play(SOUND_LOVE);
            return;
        case EAR_HOLD_BOTH:
            state = STATE_FACE;
            return;
        case EAR_CLICK_BOTH:
            audio.play(SOUND_TICK);
            if (state == STATE_MENU) runMenu();
            else { state = STATE_MENU; menu.reset(); }
            return;
        default: break;
    }
    audio.play(SOUND_TICK);
    if (state == STATE_MENU) { if (a == EAR_CLICK_RIGHT) menu.next(); else menu.prev(); }
    else if (a == EAR_CLICK_RIGHT && state < SCROLL_SCREEN_LAST) state = (AppState)(state + 1);
    else if (a == EAR_CLICK_LEFT && state > STATE_FACE) state = (AppState)(state - 1);
}

void onShake() {
    if (ota.active()) return;
    untouched = false;
    touchActivity();
    if (state == STATE_ALARM_ACTIVE) return;
    state = STATE_FACE;
    mood.force(EXPR_DIZZY, 3000);
    audio.play(SOUND_DIZZY);
}

// ── Perintah dari aplikasi ───────────────────────────────────
static int32_t secondsToAlarm() { return rtc.valid() ? alarms.secondsToNext(rtc.now()) : -1; }
/// Alarm atau pengingat, mana yang lebih dulu
static int32_t secondsToWake() {
    int32_t best = secondsToAlarm();
    if (!rtc.valid()) return best;
    for (const int32_t s : {water.secondsToNext(rtc.now()), meals.secondsToNext(rtc.now())}) if (s >= 0 && (best < 0 || s < best)) best = s;
    return best;
}

/// Wajah lapar atau haus menurut catatan di aplikasi; bergantian tiap 10 detik bila dua-duanya.
FaceExpressionType wanting() {
    if (!rtc.valid()) return EXPR_COUNT;
    const time_t t = time(nullptr);
    const bool h = s_hungryAt && t >= s_hungryAt, w = s_thirstyAt && t >= s_thirstyAt;
    return h && (!w || t / 10 % 2 == 0) ? EXPR_HUNGRY : w ? EXPR_THIRSTY : EXPR_COUNT;
}

static void setNeeds(const uint8_t* d, size_t n) {
    if (n != 5 || !rtc.valid()) return;
    const uint16_t h = d[1] << 8 | d[2], w = d[3] << 8 | d[4];
    const time_t t = time(nullptr);
    s_hungryAt = h == 0xFFFF ? 0 : t + h * 60;
    s_thirstyAt = w == 0xFFFF ? 0 : t + w * 60;
}

static void startUpdate(const BleEvent& e) {
    const int32_t s = secondsToAlarm();
    OtaReply block = OTA_OK;
    if (battery.present() && battery.percent() < OTA_MIN_BATTERY) block = OTA_ERR_BATTERY;
    else if (state == STATE_ALARM_ACTIVE || (s >= 0 && s < 300)) block = OTA_ERR_ALARM;
    ota.command(e.data, e.len, block);
    if (!ota.active()) return;
    stopRecording();
    audio.stop();       // menulis flash menghentikan suara sesaat
    notif.dismiss();
    state = STATE_FACE;
}

/// Chat AI di aplikasi: berpikir selama menunggu, lalu bicara. Alarm, rekaman, kode HP, dan menu tidak diganggu.
static void onAi(const BleEvent& e) {
    if (state == STATE_ALARM_ACTIVE || state == STATE_MENU || recordStart || pairCode >= 0) return;
    touchActivity();
    state = STATE_FACE;
    switch (e.data[0]) {
        case AI_THINKING: mood.force(EXPR_THINKING, THINK_MAX_MS); break;
        case AI_ANSWER:
            afterTalk = e.len > 2 && e.data[2] < EXPR_COUNT ? (FaceExpressionType)e.data[2] : EXPR_HAPPY;
            mood.force(EXPR_TALKING, constrain(e.len > 1 ? (int)e.data[1] : 3, 1, 10) * 1000UL, afterTalk, 2500);
            break;
        default:          mood.force(EXPR_CONFUSED, 3000); break;
    }
}

static void onVow(const BleEvent& e) {
    const String name = NotificationManager::clean(e.data + 1 + (e.data[0] == VOW), e.len - min<int>(e.len, 1 + (e.data[0] == VOW)));
    const bool ringing = state == STATE_ALARM_ACTIVE;
    if (e.data[0] == VOW_DONE) {
        vow.on = false;
        touchActivity();
        notif.push(name.length() ? name : String(TR("Kalian", "You two")), TR("Resmi jadi pasanganmu!", "is now your partner!"));
        mood.force(EXPR_LOVE, 8000, EXPR_VERY_HAPPY, 3000);
        if (!ringing) { state = STATE_FACE; audio.play(SOUND_COUPLE); }
        return;
    }
    if (e.len < 2 || e.data[1] > 2) return;
    vow.hold = 0;
    vow.on = e.data[1] < 2 && !recordStart;
    if (!vow.on) return;
    vow.asked = e.data[1] == 1;
    vow.name = name.length() ? name : String("?");
    vow.since = millis();
    touchActivity();
    notif.dismiss();
    if (!ringing) { state = STATE_FACE; audio.play(SOUND_LOVE); }
}

static void updateVow(uint32_t now) {
    if (!vow.on) return;
    if (vow.hold) {
        touchActivity();
        if ((int32_t)(now - vow.hold) < VOW_HOLD_MS) return;
        vow.on = false;
        ble.sendVow();
        mood.force(EXPR_LOVE, 4000);
        audio.play(SOUND_LOVE);
    } else if ((int32_t)(now - vow.since) >= (int32_t)VOW_WAIT_MS) vow.on = false;
}

void onBle(const BleEvent& e) {
    const bool ringing = state == STATE_ALARM_ACTIVE;
    untouched = false;
    switch (e.type) {
        case BLE_EV_PASSKEY: {
            uint32_t k;
            if (e.len != 4) break;
            memcpy(&k, e.data, 4);
            pairCode = k % 1000000;
            pairStart = millis();
            stopRecording();
            notif.dismiss();
            touchActivity();
            if (!ringing) { state = STATE_FACE; audio.play(SOUND_NOTIF); }
            break;
        }
        case BLE_EV_CONNECTED:
            pairCode = -1;
            ble.sendStatus(battery.percent(), mood.mood());
            touchActivity();
            mood.force(EXPR_WINK, 2000);
            break;
        case BLE_EV_DISCONNECTED:
            pairCode = -1;
            stopRecording();
            if (mood.mood() == EXPR_THINKING) mood.force(EXPR_CONFUSED, 2000);    // jawabannya tidak akan datang
            ota.cancel();
            break;
        case BLE_EV_OTA:
            startUpdate(e);
            break;
        case BLE_EV_WIFI:
            // [4] pakai Wi-Fi, [5] pakai Bluetooth, selain itu lihat WifiLink::command
            if (e.len && (e.data[0] == 4 || e.data[0] == 5)) { if ((e.data[0] == 4) == nearby) switchLink(nearby); }
            else if (net.command(e.data, e.len)) switchLink(true);
            touchActivity();
            break;
        case BLE_EV_STATUS_WANTED:
            ble.sendStatus(battery.percent(), mood.mood());
            break;
        case BLE_EV_TIME:
            if (rtc.setFromApp(e.data, e.len)) Serial.println("[Jam] Disetel dari aplikasi");
            break;
        case BLE_EV_NOTIF:
            if (e.len && e.data[0] == 255) {        // sambungan: tanpa bunyi lagi
                if (notif.append(e.data, e.len)) mood.force(EXPR_VERY_HAPPY, notif.duration());
                break;
            }
            if (!notif.pushFromApp(e.data, e.len)) break;
            touchActivity();
            mood.force(EXPR_VERY_HAPPY, notif.duration());
            if (!ringing) { state = STATE_FACE; audio.play(SOUND_NOTIF); }
            break;
        case BLE_EV_COUPLE: {
            if (!e.len || e.data[0] > VOW_DONE) break;
            if (e.data[0] >= VOW) { onVow(e); break; }
            if (e.data[0] >= AI_THINKING && e.data[0] <= AI_FAILED) { onAi(e); break; }
            touchActivity();
            if (e.data[0] == 3 || e.data[0] == PET_EAT) {       // [3, gelas hari ini]: pemiliknya minum, BOTJAH ikut minum
                const bool eat = e.data[0] == PET_EAT;
                if (e.len > 1) (eat ? meals : water).setCount(e.data[1], rtc.now());
                notif.dismiss();
                mood.force(eat ? EXPR_EATING : EXPR_DRINKING, DRINK_MS, EXPR_HAPPY, 2000);
                if (!ringing) { state = STATE_FACE; audio.play(eat ? SOUND_EAT : SOUND_DRINK); }
                break;
            }
            if (e.data[0] < 3) {        // [0 peluk | 1 cubit | 2 kangen, nama pengirim...]
                const char* did[] = {TR("memelukmu", "hugged you"), TR("mencubitmu", "pinched you"), TR("kangen kamu", "misses you")};
                const String from = NotificationManager::clean(e.data + 1, e.len - 1);
                notif.push(from.length() ? from : String(TR("Pasanganmu", "Your partner")), did[e.data[0]]);
            }
            switch (e.data[0]) {
                case 0:  mood.force(EXPR_LOVE, NOTIF_DISPLAY_MS); break;
                case 1:  mood.force(EXPR_SURPRISED, 800, EXPR_SHY, NOTIF_DISPLAY_MS - 800); break;
                case 2:  mood.force(EXPR_SHY, 1800, EXPR_LOVE, NOTIF_DISPLAY_MS - 1800); break;
                default: mood.force(EXPR_SHY, 3000); break;     // 4 = dielus pemiliknya dari aplikasi
            }
            if (!ringing) { state = STATE_FACE; audio.play(e.data[0] == 1 ? SOUND_MEOW : SOUND_LOVE); }
            break;
        }
        case BLE_EV_WALKIE:     // 0 = ada pesan suara, 1 = berhenti
            if (!e.len) break;
            touchActivity();
            if (e.data[0] == 0 && e.len > 1) {      // [0, nama]: suaranya baru dikirim bila telinga kanan diketuk
                const String from = NotificationManager::clean(e.data + 1, e.len - 1);
                heard.name = from.length() ? from : String(TR("Teman", "Friend"));
                heard.since = millis();
                heard.on = !audio.muted();
                notif.dismiss();
                if (!heard.on) notif.push(heard.name, TR("mengirim suara. Dengarkan di HP", "sent a voice message. Listen on your phone"));
                if (!recordStart && !audio.isVoice()) {
                    mood.force(EXPR_WALKIE_RECV, 5000);
                    if (!ringing) { state = STATE_FACE; audio.play(SOUND_NOTIF); }
                }
            } else if (e.data[0] == 0) {
                mood.force(EXPR_WALKIE_RECV, 5000);
                if (!ringing) { state = STATE_FACE; audio.play(SOUND_NOTIF); }
            } else if (e.data[0] == 1 && audio.isVoice()) audio.stop();
            break;
        case BLE_EV_ALARM:
            if (e.len && e.data[0] == WATER_SYNC) water.sync(e.data, e.len, rtc.now());
            else if (e.len && e.data[0] == MEAL_SYNC) meals.sync(e.data, e.len, rtc.now());
            else if (e.len && e.data[0] == NEEDS_SYNC) setNeeds(e.data, e.len);
            else alarms.syncFromData(e.data, e.len);
            break;
        case BLE_EV_SETTINGS:   // [kecerahan, volume, 1 = Inggris (boleh tidak ada)], 255 = tidak diubah
            if (e.len < 2) break;
            if (e.len > 2) g_english = e.data[2] == 1;
            if (e.data[0] == 255 && e.data[1] == 255) { settingsDirty(); break; }     // hanya bahasa
            if (e.data[0] != 255) brightness = constrain((int)e.data[0], 5, 100);
            if (e.data[1] != 255) audio.setVolume(e.data[1]);
            touchActivity();
            settingsDirty();
            break;
        case BLE_EV_LOOK: {     // [versi 1, warna, telinga, ekor]: telinga/ekor alat baru diganti
            const bool ok = e.len == 4 && e.data[0] == 1 && lookValid(e.data + 1);
            if (ok && memcmp(look, e.data + 1, 3)) {
                memcpy(look, e.data + 1, 3);
                Preferences p;
                p.begin("botjah", false);
                p.putBytes("bentuk", look, 3);
                p.end();
                mood.force(EXPR_VERY_HAPPY, 2000);
            }
            touchActivity();
            ble.setLook(look);  // kiriman yang salah dikembalikan ke nilai sebenarnya
            break;
        }
    }
}

// ── Alarm & daya ─────────────────────────────────────────────
static void checkAlarm(uint32_t now) {
    if (state == STATE_ALARM_ACTIVE) {
        if (now - ringStart >= ALARM_MAX_RING_MS) { audio.stop(); state = STATE_FACE; }
        return;
    }
    if (!rtc.valid()) return;
    const int8_t slot = alarms.check(rtc.now());
    if (slot < 0) return;
    stopRecording();
    untouched = false;
    ringSlot = slot;
    ringStart = now;
    state = STATE_ALARM_ACTIVE;
    touchActivity();
    audio.play((Sound)(SOUND_ALARM_1 + alarms.get(slot).tone), true);
}

/// Waktunya makan atau minum. Menunggu bila alarm berbunyi, sedang merekam, atau pengingat lain masih tampil.
static void checkReminders() {
    static bool thirst = false, meal = false;
    if (!rtc.valid()) return;
    if (water.check(rtc.now())) thirst = true;
    if (meals.check(rtc.now())) meal = true;
    if ((!thirst && !meal) || state == STATE_ALARM_ACTIVE || recordStart || notif.active()) return;
    const bool eat = meal;
    (eat ? meal : thirst) = false;
    char b[40];
    const int n = (eat ? meals : water).count(rtc.now());
    if (eat && n) snprintf(b, sizeof(b), TR("Kamu sudah makan %d dari %d kali", "You had %d of %d meals"), n, MEAL_GOAL);
    else if (eat) strcpy(b, TR("Yuk, makan dulu!", "Let's eat!"));
    else if (n) snprintf(b, sizeof(b), TR("Kamu sudah %d dari %d gelas", "You had %d of %d glasses"), n, WATER_GOAL);
    else strcpy(b, TR("Yuk, gelas pertamamu!", "Your first glass!"));
    touchActivity();
    state = STATE_FACE;
    notif.push(eat ? TR("Waktunya makan", "Time to eat") : TR("Waktunya minum", "Time to drink"), b);
    mood.force(EXPR_VERY_HAPPY, notif.duration());
    audio.play(SOUND_NOTIF);
}

static void goToSleep(bool withAlarm) {
    saveSettings();
    audio.stop();
    display.sleep();
    Power::deepSleep(withAlarm ? secondsToWake() : -1);
}

static void managePower(uint32_t idle) {
    if (battery.critical()) goToSleep(false);
    if (state == STATE_ALARM_ACTIVE) return;
    if (idle >= SLEEPY_AFTER_MS) state = STATE_FACE;
    screenOff = idle >= SCREEN_OFF_AFTER_MS;
    if (idle >= (untouched && Power::wokeByTimer() ? REMINDER_AWAKE_MS : DEEP_SLEEP_AFTER_MS) && !linked() &&
        !(net.online() && (!battery.present() || battery.percent() >= LINK_MIN_BATTERY))) {       // di rumah tetap bisa dihubungi
        // Alarm atau pengingat kurang dari 1 menit lagi: tunggu saja
        const int32_t s = secondsToWake();
        if (s < 0 || s > 60) goToSleep(true);
    }
}

// ── Gambar ───────────────────────────────────────────────────
void drawFrame(uint32_t now) {
    LGFX_Sprite& c = display.canvas();
    c.fillScreen(COLOR_BG);
    if (restartAt) { Screens::switching(c, net.wanted()); display.push(); return; }
    if (ota.active()) { Screens::updating(c, ota.percent()); display.push(); return; }
    if (pairCode >= 0 && state != STATE_ALARM_ACTIVE) { Screens::pairing(c, pairCode); display.push(); return; }
    if (vow.on && state == STATE_FACE) {
        Screens::vow(c, vow.name.c_str(), vow.asked, vow.hold ? constrain((int32_t)(now - vow.hold) / (float)VOW_HOLD_MS, 0.01f, 1.0f) : 0);
        display.push();
        return;
    }
    if (heard.on && state == STATE_FACE && !recordStart && !notif.active()) { Screens::voice(c, heard.name.c_str()); display.push(); return; }
    if (asking && state == STATE_FACE) {
        const char* why[] = {"", TR("Wi-Fi tidak ada", "No Wi-Fi here"), TR("Sandi Wi-Fi salah", "Wrong Wi-Fi password"), TR("Wi-Fi tanpa internet", "Wi-Fi has no internet"), TR("Wi-Fi gagal menyala", "Wi-Fi failed to start")};
        Screens::ask(c, why[asking]);
        display.push();
        return;
    }
    switch (state) {
        case STATE_FACE:       face.draw(); break;
        case STATE_CLOCK:      Screens::clock(c, rtc.now(), rtc.valid()); break;
        case STATE_ALARM_LIST: Screens::alarms(c, alarms); break;
        case STATE_STATUS:
            Screens::status(c, battery.percent(), battery.present(), battery.voltage(), ble.isOn(), ble.connected(), audio.muted(), audio.volume(),
                            net.live() ? TR("HP lewat internet", "Phone via internet") : nearby ? nullptr : net.online() ? TR("Wi-Fi tersambung", "Wi-Fi connected") : net.trouble() ? TR("Wi-Fi terputus", "Wi-Fi offline") : TR("Mencari Wi-Fi", "Looking for Wi-Fi"));
            break;
        case STATE_MENU: {
            char v[20];
            switch (menu.selected()) {
                case MENU_BRIGHTNESS: snprintf(v, sizeof(v), "%d%%", brightness); break;
                case MENU_VOLUME:     snprintf(v, sizeof(v), "%d%%", audio.volume()); break;
                case MENU_LINK:       strcpy(v, nearby ? "Bluetooth" : "Wi-Fi"); break;
                case MENU_PHONES:     if (menu.asking()) strcpy(v, TR("Yakin? Ketuk lagi", "Sure? Tap again")); else if (!nearby) strcpy(v, TR("Hapus semua", "Erase all")); else snprintf(v, sizeof(v), TR("%d terdaftar", "%d paired"), ble.phones()); break;
                case MENU_MUTE:       strcpy(v, audio.muted() ? TR("Ya", "Yes") : TR("Tidak", "No")); break;
                default:              strcpy(v, TR("Buka", "Open")); break;
            }
            Screens::menu(c, menu.selected(), v);
            break;
        }
        case STATE_ALARM_ACTIVE: Screens::ringing(c, alarms.get(ringSlot), (now / 400) % 2); break;
    }
    if (notif.active() && state != STATE_ALARM_ACTIVE && state != STATE_MENU) Screens::popup(c, notif, now);
    display.push();
}

/// Gambar ulang hanya bila isi layar berubah: hemat baterai dan mic tidak terputus.
static void render(uint32_t now, uint32_t idle) {
    static uint32_t lastKey = 0, lastFrame = 0;
    static uint8_t lastLevel = 255;
    static bool first = true;
    const uint8_t level = screenOff ? 0 : idle >= DIM_AFTER_MS && state != STATE_ALARM_ACTIVE ? max(brightness / 4, 5) : brightness;
    if (level != lastLevel) { display.setBrightness(level); lastLevel = level; first = true; }
    if (now - lastFrame < 40 && !first) return;
    if (screenOff && !first) return;

    face.setExpression(mood.mood());
    uint32_t key = face.update(now);
    switch (state) {
        case STATE_FACE: break;
        case STATE_CLOCK: key = rtc.now().tm_sec | rtc.valid() << 8; break;
        case STATE_ALARM_ACTIVE: key = (now / 400) % 2; break;
        default: key = now / 500; break;        // daftar, status, menu: cukup 2x per detik
    }
    key = key * 31 + state;
    key = key * 31 + (notif.active() ? notif.serial() + 1 + notif.page(now) * 256 : 0);
    key = key * 31 + menu.selected() + brightness * 7 + audio.volume() * 11 + audio.muted() * 13 + g_english * 23 + net.trouble() * 17 + menu.asking() * 19;
    if (vow.on && state == STATE_FACE) key = 0x0B000000 + vow.asked + (vow.hold ? 2 + (now - vow.hold) / 50 * 2 : 0);
    if (pairCode >= 0 && state != STATE_ALARM_ACTIVE) key = 0x0C000000 + pairCode;
    if (asking && state == STATE_FACE && !vow.on && pairCode < 0) key = 0x0D000000 + asking;
    if (heard.on && state == STATE_FACE && !vow.on && !recordStart && !notif.active() && pairCode < 0) key = 0x0F000000 + heard.since % 0xFFFFFF;
    if (restartAt) key = 0x0E000000;
    if (ota.active()) key = 0x07A00000 + ota.percent();
    if (key == lastKey && !first) return;
    lastKey = key;
    lastFrame = now;
    first = false;
    static uint32_t slowest = 0;
    const uint32_t t0 = micros();
    drawFrame(now);
    const uint32_t us = micros() - t0;
    if (us > slowest + 1000) { slowest = us; Serial.printf("[Layar] gambar terlama %u ms (batas 40)\n", us / 1000); }
}

// ── Mulai ────────────────────────────────────────────────────
void setup() {
    Serial.begin(115200);
    rtc.update();
    alarms.begin();
    water.begin();
    meals.begin();

    // Bangun sebentar karena waktu alarm: bila masih lama, tidur lagi tanpa menyalakan layar
    if (Power::wokeByTimer() && rtc.valid()) {
        const int32_t s = secondsToWake();
        if (s > 90) Power::deepSleep(s);
    }

    Serial.println("\n--- BOTJAH " FIRMWARE_VERSION " ---");
    Serial.printf("[Kode alat] %s\n", DeviceId::code().c_str());
    board.load();
    if (!display.begin()) Serial.println("[LCD] GAGAL");      // paling awal: butuh 115 KB RAM utuh
    if (!audio.begin()) Serial.println("[Audio] GAGAL");
    if (!mic.begin()) Serial.println("[Mic] GAGAL");
    ears.begin();
    shake.begin();
#ifndef BOTJAH_UJI
    battery.begin();
#endif
    net.begin([](uint8_t k, const uint8_t* d, size_t n) { if (!ota.active()) ble.postKind(k, d, n); }, [](const uint8_t* d, size_t n) { ble.sendWifi(d, n); });
    nearby = !net.wanted();
    ble.begin([](const uint8_t* d, size_t n) { if (!ota.active()) audio.pushVoice(d, n); }, [](const uint8_t* d, size_t n) { ota.data(d, n); }, nearby);
    { uint8_t b[72]; ble.sendWifi(b, net.info(b)); }
    ota.begin([](OtaReply r, uint32_t offset) { ble.sendOta(r, offset); });
    ears.setCallback(onEar);
    mic.setCallback([](const uint8_t* d, size_t n) { ble.sendVoice(d, n); });
    loadSettings();
    if (nearby) {
        Preferences p;
        p.begin("botjah", false);
        if (p.getBool("lupa", false)) { ble.forgetPhones(); p.remove("lupa"); }
        p.end();
        ble.setOn(true);
    }
    ble.setLevels(brightness, audio.volume());
    ble.setLook(look);
    touchActivity();

    if (net.fresh()) {
        notif.push(nearby ? TR("Bluetooth menyala", "Bluetooth is on") : TR("Wi-Fi menyala", "Wi-Fi is on"), nearby ? String(TR("Buka aplikasi di HP-mu", "Open the app on your phone")) : TR("Mencari ", "Looking for ") + net.name());
        mood.force(EXPR_HAPPY, NOTIF_DISPLAY_MS);
    } else if (Power::wokeFromSleep()) mood.force(EXPR_SURPRISED, 1500);
    else { mood.force(EXPR_HAPPY, 2500); audio.play(SOUND_BOOT); }
    Serial.printf("[RAM] sisa %u, blok terbesar %u\n", ESP.getFreeHeap(), ESP.getMaxAllocHeap());
}

/// Semua logika per putaran, tanpa membaca pin (dipakai juga oleh pengujian).
void tick() {
    BleEvent e;
    while (ble.poll(e)) onBle(e);
    ota.update();
    net.pause(ota.active());
    const uint32_t now = millis();      // sesudah semua perintah, supaya tidak lebih tua dari waktu mulai pesan/rekaman

    if (ota.active()) { touchActivity(); render(now, 0); return; }
    if (restartAt) {
        render(now, 0);
        if ((int32_t)(now - restartAt) < 0) return;
#ifdef BOTJAH_UJI
        nearby = !net.wanted();
        restartAt = 0;
#else
        ESP.restart();
#endif
    }

    static uint32_t lastClock = 0;
    if (now - lastClock >= 200) { lastClock = now; rtc.update(); checkAlarm(now); checkReminders(); }

    if (recordStart && now - recordStart >= RECORD_MAX_MS) stopRecording();
    ble.update(now);
    if (pairCode >= 0 && (int32_t)(now - pairStart) >= (int32_t)BLE_PAIR_MS) pairCode = -1;
    net.update(now);
    updateVow(now);
    updateLink(now);
    if (heard.on && (int32_t)(now - heard.since) >= (int32_t)VOICE_ASK_MS) heard.on = false;
    audio.update(!ble.connected());
    if (audio.isVoice()) { mood.force(EXPR_TALKING, 400, afterTalk, 2500); touchActivity(); }
    notif.update(now);

    const uint32_t idle = millis() - lastActivity;
    mood.update(now, idle, battery.percent(), rtc.valid() ? rtc.now().tm_hour : -1, wanting());
    managePower(idle);

    // Kabari aplikasi hanya bila ada yang berubah
    static uint16_t lastStatus = 0xFFFF;
    const uint16_t s = battery.percent() << 8 | mood.mood();
    if (s != lastStatus) { lastStatus = s; ble.sendStatus(battery.percent(), mood.mood()); }

    if (settingsChanged && now - settingsChanged >= 3000) { settingsChanged = 0; saveSettings(); }
    render(now, idle);
}

#ifndef BOTJAH_UJI
void loop() {
    const uint32_t now = millis();
    ears.update();
    mic.update();
    if (audio.isPlaying()) shake.ignore();          // getaran speaker jangan dianggap goyangan
    else if (shake.shaken()) onShake();
    static uint32_t lastBatt = 0;
    if (now - lastBatt >= BATT_UPDATE_MS) { lastBatt = now; battery.update(); }
    tick();
    delay(screenOff ? 20 : 3);
}
#endif
