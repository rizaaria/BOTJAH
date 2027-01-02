// Fungsi uji dibuat noinline: bila digabung ke loop(), stack-nya penuh.
// Pengujian tanpa alat (env:uji, dijalankan di QEMU lewat tools/uji_qemu.py).
#ifdef BOTJAH_UJI
#include <Arduino.h>
#include <Preferences.h>
#include "botjah.h"
#include "system/DeviceId.h"
#include <esp_flash.h>
#include <esp_image_format.h>
#include <mbedtls/ecdsa.h>
#include <mbedtls/sha256.h>

SET_LOOP_TASK_STACK_SIZE(20480);       // hanya untuk pengujian: satu loop() memuat ratusan pemeriksaan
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

// ── Update firmware ──────────────────────────────────────────
// Kunci sekali pakai dan kepala buatan tools/rilis_firmware.py: memastikan kedua sisi memakai format yang sama
static const uint8_t UJI_KUNCI[65] = {
    0x04, 0xE5, 0x17, 0x56, 0x03, 0x65, 0xCE, 0xF8, 0xF6, 0xCE, 0xC0, 0xDF, 0xBF, 0x3A, 0xD4, 0xDC,
    0x5B, 0xB8, 0xC6, 0x55, 0xAA, 0xE7, 0xE2, 0xD7, 0xCD, 0xE2, 0x38, 0x4C, 0x97, 0xC5, 0xBA, 0x52,
    0x29, 0x53, 0x54, 0x6E, 0x95, 0x8C, 0xDD, 0xEF, 0x77, 0x88, 0x69, 0xB0, 0xC7, 0xFE, 0xE5, 0xC2,
    0xC5, 0x6C, 0xA3, 0x5E, 0xD7, 0xBC, 0x17, 0x9D, 0xDA, 0xF9, 0x21, 0x33, 0x91, 0x93, 0xA9, 0xBA,
    0xE6};
static const uint8_t UJI_KEPALA[108] = {     // versi 9.1, isi "contoh"
    0x42, 0x4A, 0x46, 0x57, 0x01, 0x09, 0x01, 0x00, 0x06, 0x00, 0x00, 0x00, 0x77, 0xFF, 0xC4, 0xCB,
    0x69, 0xB6, 0x36, 0x0F, 0x27, 0xE0, 0x4A, 0xDA, 0xA1, 0x30, 0x51, 0x1F, 0xD6, 0xFB, 0x54, 0x9D,
    0x63, 0x2D, 0x7D, 0x5B, 0x38, 0xF9, 0x8B, 0x92, 0xC0, 0xED, 0x2D, 0x35, 0xE3, 0xB2, 0xD4, 0x0D,
    0x30, 0xC5, 0x11, 0xFF, 0xB1, 0xCF, 0xB4, 0x81, 0x7B, 0x01, 0x18, 0xC9, 0xD3, 0xD5, 0xD8, 0xAD,
    0x4C, 0x7C, 0x37, 0x54, 0x15, 0x7D, 0x69, 0x56, 0xBB, 0xC3, 0xB2, 0x4E, 0xDC, 0xD0, 0xDC, 0xBD,
    0x93, 0x59, 0x7D, 0x7A, 0x36, 0x5E, 0xF8, 0x1D, 0x4F, 0xED, 0xC9, 0x8B, 0xBF, 0x83, 0x97, 0x96,
    0x49, 0x59, 0x67, 0x48, 0x53, 0xA9, 0xDC, 0x84, 0x77, 0x64, 0x38, 0x96};

static mbedtls_ecp_keypair s_kunci;
static uint8_t s_publik[65];
static int acak(void*, unsigned char* b, size_t n) { esp_fill_random(b, n); return 0; }

static void buatKunci() {
    size_t n;
    mbedtls_ecp_keypair_init(&s_kunci);
    mbedtls_ecp_gen_key(MBEDTLS_ECP_DP_SECP256R1, &s_kunci, acak, nullptr);
    mbedtls_ecp_point_write_binary(&s_kunci.MBEDTLS_PRIVATE(grp), &s_kunci.MBEDTLS_PRIVATE(Q), MBEDTLS_ECP_PF_UNCOMPRESSED, &n, s_publik, 65);
}

static BleEvent mulai(uint8_t mayor, uint8_t minor, uint32_t ukuran, const uint8_t hash[32]) {
    BleEvent e; e.type = BLE_EV_OTA; e.len = 109; e.data[0] = 1;
    uint8_t* h = e.data + 1; uint8_t x[32];
    memcpy(h, "BJFW\x01", 5); h[5] = mayor; h[6] = minor; h[7] = 0; memcpy(h + 8, &ukuran, 4); memcpy(h + 12, hash, 32);
    mbedtls_sha256(h, 44, x, 0);
    mbedtls_mpi r, s; mbedtls_mpi_init(&r); mbedtls_mpi_init(&s);
    mbedtls_ecdsa_sign(&s_kunci.MBEDTLS_PRIVATE(grp), &r, &s, &s_kunci.MBEDTLS_PRIVATE(d), x, 32, acak, nullptr);
    mbedtls_mpi_write_binary(&r, h + 44, 32); mbedtls_mpi_write_binary(&s, h + 76, 32);
    mbedtls_mpi_free(&r); mbedtls_mpi_free(&s);
    return e;
}

/// Kirim isi partisi seperti aplikasi. rusak = posisi byte yang diubah, hilang = tiap paket ke-n tidak sampai.
static bool kirim(const esp_partition_t* p, uint32_t ukuran, uint32_t rusak = UINT32_MAX, int hilang = 0) {
    static uint8_t b[244];
    int k = 0, ulang = 0;
    while (ble.ujiOta == OTA_OK && ulang < 20) {
        const uint32_t blok = ble.ujiOtaOffset, akhir = min(blok + (uint32_t)OtaManager::BLOCK, ukuran);
        ble.ujiOta = 0;
        for (uint32_t a = blok; a < akhir; a += 240) {
            const uint32_t n = min((uint32_t)240, akhir - a);
            if (hilang && ++k % hilang == 0) continue;
            memcpy(b, &a, 4); esp_partition_read(p, a, b + 4, n);
            if (rusak >= a && rusak < a + n) b[4 + rusak - a] ^= 1;
            ota.data(b, n + 4);
        }
        ota.update();
        if (!ble.ujiOta) { ble.ujiOta = OTA_OK; ble.ujiOtaOffset = blok; ulang++; } else ulang = 0;    // tidak dijawab: ulangi blok
    }
    return ble.ujiOta == OTA_DONE;
}

static int tahap(int isi = -1) {
    Preferences p; p.begin("uji", false);
    if (isi >= 0) { p.putInt("tahap", isi); p.putInt("lulus", s_pass); p.putInt("gagal", s_fail); }
    else { s_pass += p.getInt("lulus", 0); s_fail += p.getInt("gagal", 0); }
    const int t = p.getInt("tahap", 0); p.end(); return t;
}
static bool slot(const char* n) { return !strcmp(esp_ota_get_running_partition()->label, n); }
static bool menunggu() { esp_ota_img_states_t s; return esp_ota_get_state_partition(esp_ota_get_running_partition(), &s) == ESP_OK && s == ESP_OTA_IMG_PENDING_VERIFY; }

static void ujiUpdate() {
    cek(OtaManager::verify(UJI_KEPALA, UJI_KUNCI), "tanda tangan dari rilis_firmware.py diterima");
    { uint8_t h[108]; int lolos = 0;
      for (int i : {4, 5, 6, 8, 12, 43, 44, 107}) { memcpy(h, UJI_KEPALA, 108); h[i] ^= 1; lolos += OtaManager::verify(h, UJI_KUNCI); }
      cek(!lolos, "kepala yang diubah ditolak"); }
    buatKunci();
    const esp_partition_t* p = esp_ota_get_running_partition();
    esp_partition_pos_t pos = {p->address, p->size}; esp_image_metadata_t m = {}; m.start_addr = p->address;
    esp_image_get_metadata(&pos, &m);
    const uint32_t n = m.image_len;
    uint8_t h[32], b[256]; mbedtls_sha256_context c; mbedtls_sha256_init(&c); mbedtls_sha256_starts(&c, 0);
    for (uint32_t a = 0; a < n; a += 256) { const uint32_t k = min((uint32_t)256, n - a); esp_partition_read(p, a, b, k); mbedtls_sha256_update(&c, b, k); }
    mbedtls_sha256_finish(&c, h);
    Serial.printf("(firmware uji %u byte)\n", n);
    ble.ujiSambung(true);
    onBle(mulai(9, 0, n, h)); cek(ble.ujiOta == OTA_ERR_SIGNATURE && !ota.active(), "firmware bertanda tangan orang lain ditolak");
    ota.ujiKey = s_publik;
    onBle(mulai(4, 0, n, h)); cek(ble.ujiOta == OTA_ERR_VERSION, "versi lama ditolak");
    onBle(mulai(9, 0, 3000000, h)); cek(ble.ujiOta == OTA_ERR_SIZE, "berkas terlalu besar ditolak");
    onBle(mulai(9, 0, n, h)); cek(ble.ujiOta == OTA_OK && ota.active(), "update dimulai");
    onEar(EAR_CLICK_BOTH); cek(state == STATE_FACE, "telinga diabaikan selama update");
    onBle(ev(BLE_EV_DISCONNECTED, {})); cek(ble.ujiOta == OTA_ERR_STOPPED && !ota.active(), "HP menjauh = batal");
    onBle(mulai(9, 0, 9000, h)); cek(!kirim(p, 9000) && ble.ujiOta == OTA_ERR_HASH, "isi tidak lengkap ditolak");
    onBle(mulai(9, 0, n, h)); cek(!kirim(p, n, n / 2) && ble.ujiOta == OTA_ERR_HASH, "satu bit rusak ditolak");
    cek(esp_ota_get_boot_partition() == p, "sesudah gagal tetap memakai firmware lama");
    onBle(mulai(9, 0, n, h)); cek(kirim(p, n, UINT32_MAX, 97), "update berhasil walau ada paket hilang");
    foto("update");
    cek(esp_ota_get_boot_partition() != p, "firmware baru dipilih");
    tahap(1); Serial.println("(menyala ulang)"); run(5000);
    cek(false, "menyala ulang sendiri");
}

/// Sesudah menyala ulang: tahap 1 di firmware baru, tahap 2 kembali ke lama karena belum dinyatakan sehat, tahap 3 baru dan menetap.
static void lanjutUpdate() {
    const int t = tahap();
    if (!t) return;
    if (t == 1) { cek(slot("app1") && menunggu(), "berjalan di firmware baru, menunggu dinyatakan sehat"); tahap(2); ESP.restart(); }
    if (t == 2) { cek(slot("app0"), "firmware baru gagal = kembali ke yang lama"); esp_ota_set_boot_partition(esp_ota_get_next_update_partition(nullptr)); tahap(3); ESP.restart(); }
    if (t == 3) { cek(slot("app1") && menunggu(), "dicoba lagi"); run(OTA_CONFIRM_MS + 500); cek(!menunggu(), "dinyatakan sehat sesudah 10 detik"); tahap(4); ESP.restart(); }
    cek(slot("app1"), "firmware baru menetap");
    Serial.printf("SELESAI lulus=%d gagal=%d\n", s_pass, s_fail);
    for (;;) delay(1000);
}

// ── Internet ─────────────────────────────────────────────────
/// Kiriman dari HP ke alat, dibuat seperti aplikasi
static size_t dariHp(uint32_t hp, uint64_t no, uint8_t jenis, std::initializer_list<int> isi, uint8_t* out, const uint8_t* kunci = nullptr) {
    uint8_t p[64]; memcpy(p, net.seal.session(), 8);
    for (int i = 0; i < 4; i++) p[8 + i] = hp >> (24 - i * 8);
    for (int i = 0; i < 8; i++) p[12 + i] = no >> (56 - i * 8);
    p[20] = jenis; size_t n = 21; for (int v : isi) p[n++] = v;
    return Seal::encrypt(kunci ? kunci : net.seal.key(), 'a', p, n, out);
}

/// Dipanggil dengan alat dalam mode Wi-Fi.
static void __attribute__((noinline)) ujiKoneksi() {
    state = STATE_FACE; notif.dismiss();
    net.ujiSulit = WIFI_NOT_FOUND; run(100); foto("tanya_bluetooth");
    onEar(EAR_CLICK_LEFT); run(200); cek(net.wanted() && state == STATE_FACE, "Wi-Fi tidak ada: ketuk satu = tetap Wi-Fi");
    onEar(EAR_CLICK_RIGHT); cek(state == STATE_CLOCK, "tidak ditanya berulang"); state = STATE_FACE;
    net.ujiSulit = WIFI_FINE; run(100); net.ujiSulit = WIFI_WRONG; run(100); foto("tanya_sandi"); net.ujiSulit = WIFI_FINE; run(100); net.ujiSulit = WIFI_NO_INTERNET; run(100); foto("tanya_internet");
    onEar(EAR_CLICK_BOTH); run(100); foto("pindah_bluetooth"); net.ujiSulit = WIFI_FINE; run(LINK_SWITCH_MS + 200); cek(!net.wanted() && net.saved() == 3, "ketuk dua telinga: pindah ke Bluetooth, Wi-Fi tetap tersimpan");
    { WifiLink w; w.begin(nullptr, nullptr); cek(!w.wanted() && w.state() == WIFI_STANDBY && w.fresh(), "pilihan Bluetooth diingat sesudah mulai ulang"); WifiLink x; x.begin(nullptr, nullptr); cek(!x.fresh(), "sapaan pindah hanya sekali"); }
    onBle(ev(BLE_EV_WIFI, {5})); run(LINK_SWITCH_MS + 200); cek(!net.wanted(), "sudah Bluetooth: tidak berubah");
    onEar(EAR_CLICK_BOTH); onEar(EAR_CLICK_RIGHT); onEar(EAR_CLICK_RIGHT); foto("menu_koneksi"); onEar(EAR_CLICK_BOTH); run(LINK_SWITCH_MS + 200); cek(net.wanted(), "menu Koneksi: kembali ke Wi-Fi"); state = STATE_FACE;
    ble.postKind(0x10, (const uint8_t*)"\x04", 1); ble.postKind(0x10, (const uint8_t*)"\x01\x02", 2); run(LINK_SWITCH_MS + 200); cek(net.wanted() && net.saved() == 3, "lewat internet hanya boleh minta Bluetooth");
    ble.postKind(0x10, (const uint8_t*)"\x05", 1); run(LINK_SWITCH_MS + 200); cek(!net.wanted(), "aplikasi meminta Bluetooth lewat internet");
    onBle(ev(BLE_EV_WIFI, {4})); run(LINK_SWITCH_MS + 200); cek(net.wanted(), "aplikasi meminta Wi-Fi lewat Bluetooth"); mood.force(EXPR_HAPPY, 1);
}

static void __attribute__((noinline)) ujiPesanPanjang() {
    String a = "Halo sayang, hari ini aku pulang agak malam karena masih ada kerjaan. Jangan lupa makan, ada sayur di kulkas tinggal dipanaskan. Kalau hujan";
    onBle(pesan("Ibu", a.c_str()));
    for (int k = 0; k < 3; k++) { BleEvent e = {BLE_EV_NOTIF, 1, {255}}; for (const char* p = "tolong angkat jemuran di belakang ya, terus kunci pagarnya. Nanti aku kabari lagi kalau sudah di jalan, tunggu aku ya dan jangan tidur dulu."; *p; p++) e.data[e.len++] = *p; onBle(e); }
    cek(notif.message().length() > 500 && notif.message().endsWith("tidur dulu."), "pesan panjang disambung utuh");
    run(200); cek(notif.duration() > 30000, "pesan panjang tampil sampai habis"); foto("pesan_panjang");
    for (int i = 0; i < 3; i++) onEar(EAR_CLICK_RIGHT); cek(notif.active() && notif.page(millis()) == 3, "ketuk kanan: halaman berikutnya"); run(100); foto("pesan_panjang4");
    int n = 0; while (notif.active() && n < 60) { onEar(EAR_CLICK_RIGHT); n++; } cek(n > 8 && n < 30 && state == STATE_FACE, "ketuk di halaman terakhir menutup pesan");
    BleEvent e = {BLE_EV_NOTIF, 3, {255, 'a', 'b'}}; onBle(e); cek(!notif.active(), "sambungan tanpa pesan diabaikan"); mood.force(EXPR_HAPPY, 1); run(100);
}

static void __attribute__((noinline)) ujiInternet() {
    { uint8_t k[32]; for (int i = 0; i < 32; i++) k[i] = i;      // contoh yang sama ada di test/internet_test.dart
      uint8_t p[] = {0x01, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6A, 0x6B, 0x6C, 0x6D, 0x6E, 0x6F, 0x48, 0x1B, 0xDE, 0x66, 0x79, 0xE9, 0x56, 0x9E, 0x3F, 0x60, 0x5C, 0xEC, 0xDA, 0x65, 0x6A, 0xFD, 0x42, 0xC2, 0x06, 0x0F, 0x8A, 0x65, 0xFB, 0x75, 0xA1, 0xD4, 0xA8, 0x4B, 0xF9, 0x12, 0xD5, 0x47, 0x76, 0x3E, 0x5A, 0x48, 0x5F, 0x46, 0x8E, 0x54, 0x44, 0xB9, 0x25, 0x0E, 0xE0};
      Seal a; a.setKey(k); uint8_t j; const uint8_t* d; size_t n;
      cek(a.topic('a') == "botjah1/d/8a485487b6d5aeaea7dcb67ca30401a5/a", "alamat internet dari kunci, sama dengan aplikasi");
      cek(a.open(p, sizeof(p), j, d, n) && j == LINK_PING && n == 8 && d[0] == 9 && d[7] == 2, "amplop dari aplikasi terbuka"); }
    uint8_t b[128], c[128], f[72]; size_t n = net.info(f); cek(n == 36 && f[1] == WIFI_NONE && !f[2], "belum ada Wi-Fi terdaftar");
    uint8_t lama[32]; memcpy(lama, net.seal.key(), 32);
    onBle(ev(BLE_EV_WIFI, {1, 4, 'R', 'u', 'm', 'a', 3, 'a', 'b', 'c'})); cek(!net.saved(), "sandi terlalu pendek ditolak");
    onBle(ev(BLE_EV_WIFI, {1, 9, 'R'})); cek(!net.saved(), "kiriman Wi-Fi terpotong ditolak");
    for (int i = 0; i < 4; i++) onBle(ev(BLE_EV_WIFI, {1, 2, 'R', 'a' + i, 8, '1', '2', '3', '4', '5', '6', '7', '8'}));
    n = net.info(f); cek(net.saved() == 3 && n == 38 && f[37] == 'd', "paling banyak 3 Wi-Fi, yang terlama diganti");
    foto("pindah_wifi"); onEar(EAR_CLICK_BOTH); cek(state == STATE_FACE, "telinga diabaikan selama pindah"); run(LINK_SWITCH_MS + 200); cek(net.wanted(), "Wi-Fi baru terdaftar: pindah ke Wi-Fi");
    { WifiLink w; w.begin(nullptr, nullptr); cek(w.saved() == 3 && !memcmp(w.seal.key(), lama, 32), "Wi-Fi dan kunci tersimpan di alat"); }

    ble.ujiSambung(false); net.ujiOnline(true); cek(!net.live(), "tersambung internet, tetapi belum ada HP");
    n = dariHp(1, 0, LINK_PING, {1, 2, 3, 4, 5, 6, 7, 8}, b); net.ujiLen = 0; net.receive(b, n); tick();
    cek(net.ujiLen == 13 + Seal::TO_PHONE + Seal::EXTRA && Seal::decrypt(net.seal.key(), 'h', net.ujiOut, net.ujiLen) && !memcmp(net.ujiOut + 13, net.seal.session(), 8) && net.ujiOut[13 + 13] == 1, "ping dibalas dengan nomor sesi");
    cek(!net.live(), "ping saja belum membuktikan HP-nya ada");
    n = dariHp(1, 10, LINK_KEEP, {12}, b); memcpy(c, b, n); net.receive(b, n); cek(net.live(), "HP hadir lewat internet");
    net.receive(c, n); n = dariHp(1, 9, 0x04, {0, 'A'}, b); notif.dismiss(); net.receive(b, n); tick(); cek(!notif.active(), "nomor lama (rekaman diulang) ditolak");
    n = dariHp(1, 11, 0x04, {0, 'A', 'n', 'a'}, b); net.receive(b, n); tick(); cek(notif.active() && notif.title() == "Ana", "pelukan lewat internet"); notif.dismiss();
    n = dariHp(1, 12, 0x04, {0, 'B'}, b); b[20] ^= 1; net.receive(b, n); tick(); cek(!notif.active(), "kiriman yang diubah ditolak");
    { uint8_t k[32] = {}; n = dariHp(1, 13, 0x04, {0, 'B'}, b, k); net.receive(b, n); tick(); cek(!notif.active(), "kunci lain ditolak"); }
    n = dariHp(1, 14, 0x0D, {1}, b); ble.ujiOta = 99; net.receive(b, n); tick(); cek(ble.ujiOta == 99, "update firmware tidak bisa lewat internet");
    n = dariHp(1, 15, 0x0F, {12}, b); memcpy(c, b, n); net.ujiOnline(false); net.ujiOnline(true); net.receive(c, n); cek(!net.live(), "rekaman dari sesi sebelumnya ditolak");
    n = dariHp(1, 1, LINK_KEEP, {12}, b); net.receive(b, n);
    net.ujiLen = 0; onEar(EAR_HOLD_LEFT); cek(net.ujiLen && Seal::decrypt(net.seal.key(), 'h', net.ujiOut, net.ujiLen) && net.ujiOut[13 + 12] == 0x08 && net.ujiOut[13 + 13] == 0, "pelukan ke HP lewat internet tanpa Bluetooth"); run(3200);
    onEar(EAR_HOLD_RIGHT); net.ujiCount = 0; { static uint8_t suara[160]; for (int i = 0; i < 50; i++) ble.sendVoice(suara, 160); } cek(net.ujiCount == 10, "suara dikirim per 0,1 detik");
    onEar(EAR_RELEASE_RIGHT); cek(net.ujiCount >= 11, "rekaman ditutup lewat internet"); run(2200);
    ble.ujiSambung(true); ble.ujiEvent[0] = 99; onEar(EAR_HOLD_LEFT); cek(ble.ujiEvent[0] == 99, "internet didahulukan walau Bluetooth tersambung");
    onEar(EAR_HOLD_RIGHT); cek(ble.ujiEvent[0] == DEV_EV_VOICE_START, "suara lewat Bluetooth selama HP dekat"); onEar(EAR_RELEASE_RIGHT);
    net.ujiOnline(false); onEar(EAR_HOLD_LEFT); cek(ble.ujiEvent[0] == 0, "Wi-Fi hilang: kembali ke Bluetooth");
    ble.ujiSambung(false); run(3200); ujiKoneksi();
    ble.ujiHp = 1; onEar(EAR_CLICK_BOTH); for (int i = 0; i < 3; i++) onEar(EAR_CLICK_RIGHT); onEar(EAR_CLICK_BOTH); onEar(EAR_CLICK_BOTH); onEar(EAR_HOLD_BOTH); run(LINK_SWITCH_MS + 200); state = STATE_FACE;
    cek(!net.saved() && memcmp(net.seal.key(), lama, 32), "lupakan HP: Wi-Fi terhapus, kunci diganti"); ble.ujiSambung(false); run(3200);
}

static void __attribute__((noinline)) ujiJanji() {
    ble.ujiSambung(true); ble.ujiEvent[0] = 99;
    onBle(ev(BLE_EV_COUPLE, {VOW, 1, 'A', 'n', 'a'})); run(100); foto("janji_diajak");
    onEar(EAR_HOLD_BOTH); run(1500); foto("janji_tahan"); onEar(EAR_RELEASE_BOTH); run(100); cek(ble.ujiEvent[0] == 99, "dilepas sebelum 3 detik: belum jadi");
    onEar(EAR_HOLD_BOTH); run(VOW_HOLD_MS + 100); cek(ble.ujiEvent[0] == DEV_EV_VOW && mood.mood() == EXPR_LOVE, "kedua telinga ditahan 3 detik: diterima"); onEar(EAR_RELEASE_BOTH);
    onBle(ev(BLE_EV_COUPLE, {VOW_DONE, 'A', 'n', 'a'})); run(1200); cek(notif.title() == "Ana" && mood.mood() == EXPR_LOVE, "perayaan pasangan baru"); foto("janji_jadi"); notif.dismiss();
    onBle(ev(BLE_EV_COUPLE, {VOW, 0, 'A', 'n', 'a'})); run(100); foto("janji_mengajak"); ble.ujiEvent[0] = 99; onEar(EAR_CLICK_LEFT); onEar(EAR_HOLD_BOTH); run(VOW_HOLD_MS + 100); cek(ble.ujiEvent[0] == 99, "ketuk = nanti");
    onBle(ev(BLE_EV_COUPLE, {VOW, 1, 'A'})); onBle(ev(BLE_EV_COUPLE, {VOW, 2})); onEar(EAR_HOLD_BOTH); run(VOW_HOLD_MS + 100); cek(ble.ujiEvent[0] == 99, "ajakan dibatalkan dari aplikasi");
    onBle(ev(BLE_EV_COUPLE, {VOW})); onBle(ev(BLE_EV_COUPLE, {VOW, 7, 'A'})); onEar(EAR_HOLD_BOTH); run(VOW_HOLD_MS + 100); cek(ble.ujiEvent[0] == 99, "ajakan rusak diabaikan");
    ble.ujiSambung(false);
}

static void __attribute__((noinline)) ujiSuaraTeman() {
    ble.ujiSambung(true); ble.ujiEvent[0] = 99;
    const BleEvent suara = ev(BLE_EV_WALKIE, {0, 'A', 'n', 'a'});
    onBle(suara); run(100); cek(mood.mood() == EXPR_WALKIE_RECV && ble.ujiEvent[0] == 99, "suara teman ditawarkan, belum diputar"); foto("suara_teman");
    onEar(EAR_CLICK_RIGHT); cek(ble.ujiEvent[0] == DEV_EV_LISTEN && state == STATE_FACE, "ketuk kanan: minta suaranya");
    ble.ujiEvent[0] = 99; onEar(EAR_CLICK_RIGHT); cek(ble.ujiEvent[0] == 99 && state == STATE_CLOCK, "sesudahnya telinga kembali biasa"); onEar(EAR_CLICK_LEFT);
    onBle(suara); onEar(EAR_CLICK_LEFT); onEar(EAR_CLICK_RIGHT); cek(ble.ujiEvent[0] == 99, "ketuk kiri = nanti"); state = STATE_FACE;
    onBle(suara); onEar(EAR_HOLD_RIGHT); cek(ble.ujiEvent[0] == DEV_EV_VOICE_START, "tahan kanan tetap merekam");
    onBle(suara); run(100); cek(mood.mood() == EXPR_LISTENING, "suara teman tidak mengganggu rekaman"); onEar(EAR_RELEASE_RIGHT); ble.ujiEvent[0] = 99; onEar(EAR_CLICK_RIGHT); cek(ble.ujiEvent[0] == DEV_EV_LISTEN, "ditawarkan sesudah merekam");
    audio.setMuted(true); ble.ujiEvent[0] = 99; onBle(suara); run(100); cek(notif.active() && notif.title() == "Ana", "senyap: hanya diberi tahu"); onEar(EAR_CLICK_LEFT); cek(ble.ujiEvent[0] == 99, "senyap: tidak diputar"); audio.setMuted(false); notif.dismiss(); state = STATE_FACE;
    onBle(ev(BLE_EV_WALKIE, {0})); run(100); onEar(EAR_CLICK_RIGHT); cek(ble.ujiEvent[0] == 99 && state == STATE_CLOCK, "aplikasi lama: hanya pemberitahuan"); state = STATE_FACE;
    onBle(suara); ble.ujiSambung(false); onEar(EAR_CLICK_RIGHT); cek(ble.ujiEvent[0] == 99 && mood.mood() == EXPR_CONFUSED, "HP sudah putus: bingung"); run(2100);
}

static void __attribute__((noinline)) ujiPapan() {
    const Board asal = {1, 1, 6}, ubah = {0, 0, 9};
    auto sama = [](Board a, Board b) { return !memcmp(&a, &b, 3); };
    const uint8_t baru[] = {0, 0, 9, 0, 0, 9}, sesudah[] = {0, 0, 9, 1, 1, 6}, rusak[] = {7, 0, 0, 1, 1, 6};
    cek(sama(Board::choose(baru, false, false, asal), asal), "papan: pertama kali memakai config.h");
    cek(sama(Board::choose(baru, true, true, asal), ubah), "papan: bertahan sesudah update dari aplikasi");
    cek(sama(Board::choose(sesudah, true, false, asal), ubah), "papan: tetap bertahan saat dinyalakan lagi");
    cek(sama(Board::choose(baru, true, false, asal), asal) && sama(Board::choose(sesudah, true, false, ubah), ubah), "papan: config.h baru lewat USB dipakai");
    cek(sama(Board::choose(rusak, true, true, asal), asal), "papan: simpanan rusak diabaikan");
    Preferences p; const Board kini = board;      // lewat NVS sungguhan
    p.begin("botjah", false); p.putBytes("papan", baru, 6); p.end(); Board::updated(); board.load(); cek(sama(board, ubah), "papan: NVS sesudah update");
    board.load(); cek(sama(board, ubah), "papan: NVS dinyalakan lagi");
    p.begin("botjah", false); cek(!p.isKey("papanApp"), "papan: tanda update terhapus"); p.remove("papan"); p.end(); board.load(); cek(sama(board, kini), "papan: kembali bawaan");
}

static void __attribute__((noinline)) ujiKedua() {
    ujiPesanPanjang();
    { static volatile bool selesai = false; static UBaseType_t sisa = 0;      // kode alat di task sebesar aslinya, dengan pesan terpanjang
      xTaskCreate([](void*) { onBle(pesan("Ibu", "Jangan lupa makan siang ya, nanti sore ibu jemput di depan sekolah")); run(300); onEar(EAR_CLICK_BOTH); run(100); onEar(EAR_CLICK_RIGHT); run(100); state = STATE_FACE; onBle(ev(BLE_EV_COUPLE, {VOW_DONE, 'A'})); run(100); notif.dismiss(); sisa = uxTaskGetStackHighWaterMark(nullptr); selesai = true; vTaskDelete(nullptr); }, "ukur", 8192, nullptr, 1, nullptr);
      while (!selesai) delay(10);
      Serial.printf("[Stack] sisa %u dari 8192\n", (unsigned)sisa); cek(sisa > 2000, "stack alat masih longgar"); }
    ujiInternet();
    ujiJanji();
    ujiSuaraTeman();
    ujiPapan();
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
}

void loop() {
    lanjutUpdate();
    // uji_qemu.py menaruh tanda di ujung flash: 1 = dasar, 2 = update, 3 = koneksi, janji, wajah (tiga emulator berjalan bersamaan)
    uint8_t bagian = 0; esp_flash_read(nullptr, &bagian, 0x3FFFF0, 1);
    if (bagian == 2) ujiUpdate();
    if (bagian == 3) {
        onBle(ev(BLE_EV_TIME, {2027 >> 8, 2027 & 255, 1, 4, 9, 0, 0, 1})); run(2700);
        ujiKedua();
        Serial.printf("RAM sisa terkecil %u\nSELESAI lulus=%d gagal=%d\n", ESP.getMinFreeHeap(), s_pass, s_fail);
        for (;;) delay(1000);
    }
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

    // Kode pairing (radionya sendiri tidak ada di emulator)
    cek(BLEManager::ujiLolos(true, true) && !BLEManager::ujiLolos(true, false) && !BLEManager::ujiLolos(false, true), "hanya HP dengan kode benar yang diterima");
    { bool beda = false; const uint32_t a = ble.onPassKeyDisplay(); for (int i = 0; i < 5; i++) { const uint32_t k = ble.onPassKeyDisplay(); beda |= k != a; if (k > 999999) beda = false; }
      cek(beda, "kode 6 angka, acak tiap kali"); BleEvent e; while (ble.poll(e)) {} }
    onBle(ev(BLE_EV_PASSKEY, {42, 0, 0, 0})); foto("kode_hp"); onEar(EAR_CLICK_LEFT); cek(ble.ujiPutus, "sentuh telinga menolak HP"); ble.ujiPutus = false;
    onEar(EAR_CLICK_RIGHT); cek(state == STATE_CLOCK, "sesudah ditolak telinga normal lagi"); state = STATE_FACE;
    ble.ujiTamu(millis()); ble.update(millis() + BLE_PAIR_MS - 100); cek(!ble.ujiPutus, "HP diberi waktu memasukkan kode");
    ble.update(millis() + BLE_PAIR_MS + 1); cek(ble.ujiPutus, "HP tanpa kode diputus sesudah 1 menit"); ble.ujiPutus = false;
    ble.ujiSambung(true); ble.update(millis() + 3 * BLE_PAIR_MS); cek(!ble.ujiPutus, "HP yang lolos tidak diputus"); ble.ujiSambung(false); ble.ujiTamu(millis() + 86400000UL);
    onBle(ev(BLE_EV_PASSKEY, {42, 0, 0, 0})); onBle(ev(BLE_EV_CONNECTED, {})); run(100); cek(mood.mood() == EXPR_WINK, "kode benar: berkedip"); onEar(EAR_CLICK_RIGHT); cek(!ble.ujiPutus && state == STATE_CLOCK, "kode hilang sesudah tersambung"); state = STATE_FACE;
    ble.ujiHp = 2; onEar(EAR_CLICK_BOTH); for (int i = 0; i < 3; i++) onEar(EAR_CLICK_RIGHT); foto("menu_hp");
    onEar(EAR_CLICK_BOTH); cek(ble.phones() == 2 && menu.asking(), "lupakan HP: ditanya dulu"); foto("menu_hp_yakin");
    onEar(EAR_CLICK_RIGHT); onEar(EAR_CLICK_LEFT); onEar(EAR_CLICK_BOTH); cek(ble.phones() == 2, "pindah menu membatalkan"); onEar(EAR_CLICK_BOTH); cek(ble.phones() == 0, "ketuk dua kali: semua HP dilupakan");
    onEar(EAR_HOLD_BOTH);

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
    { const uint32_t t = millis(); notif.push("Ibu", "Halo"); notif.update(t - 1); cek(notif.active() && notif.page(t - 1) == 0, "pesan baru tidak langsung tertutup"); notif.dismiss(); }
    // Pengingat minum (jam alat sekarang Senin 4 Januari 2027)
    onBle(ev(BLE_EV_TIME, {2027 >> 8, 2027 & 255, 1, 4, 9, 59, 58, 1}));
    onBle(ev(BLE_EV_ALARM, {16, 1, 3, 2, 10, 0, 15, 30})); cek(water.secondsToNext(rtc.now()) == 2 && water.count(rtc.now()) == 3, "jadwal minum dari aplikasi");
    { const tm t = rtc.now(); const uint8_t salah[] = {16, 1, 0, 1, 24, 0};
      cek(!water.sync(salah, 6, t) && !water.sync(salah, 5, t) && water.secondsToNext(t) == 2, "jadwal minum rusak ditolak");
      DailyReminder w("minum", WATER_SYNC, WATER_GOAL); w.begin(); cek(w.secondsToNext(t) == 2, "jadwal minum tersimpan di alat"); }
    onBle(ev(BLE_EV_TIME, {2027 >> 8, 2027 & 255, 1, 4, 9, 59, 58, 1})); onEar(EAR_CLICK_BOTH); run(2600);
    cek(state == STATE_FACE && notif.active() && notif.message() == "Kamu sudah 3 dari 8 gelas", "diingatkan minum tepat waktu"); foto("ingat_minum");
    notif.dismiss(); run(400); cek(!notif.active(), "pengingat tidak berulang");
    cek(water.secondsToNext(rtc.now()) > 5 * 3600, "pengingat berikutnya 15:30");
    onBle(ev(BLE_EV_COUPLE, {3, 4})); run(300); cek(mood.mood() == EXPR_DRINKING && water.count(rtc.now()) == 4 && !notif.active(), "BOTJAH ikut minum"); foto("minum_awal"); run(2700); foto("minum_akhir");
    run(900); cek(mood.mood() == EXPR_HAPPY, "sesudah minum terlihat senang");
    onBle(ev(BLE_EV_TIME, {2027 >> 8, 2027 & 255, 1, 4, 15, 29, 59, 1}));
    onBle(ev(BLE_EV_ALARM, {16, 1, 8, 2, 10, 0, 15, 30})); run(1500); cek(!notif.active() && water.secondsToNext(rtc.now()) > 18 * 3600, "target tercapai = tidak diingatkan lagi");
    onBle(ev(BLE_EV_TIME, {2027 >> 8, 2027 & 255, 1, 5, 9, 59, 59, 2})); cek(water.count(rtc.now()) == 0, "hari baru mulai dari nol");
    onBle(ev(BLE_EV_ALARM, {16, 0, 0, 2, 10, 0, 15, 30})); run(1500); cek(!notif.active() && water.secondsToNext(rtc.now()) == -1, "pengingat dimatikan = diam");
    // Makan, lapar, haus, dan bahasa
    onBle(ev(BLE_EV_TIME, {2027 >> 8, 2027 & 255, 1, 4, 12, 29, 58, 1}));
    onBle(ev(BLE_EV_ALARM, {17, 1, 1, 1, 12, 30})); cek(meals.secondsToNext(rtc.now()) == 2 && water.secondsToNext(rtc.now()) == -1, "jadwal makan terpisah dari minum");
    run(2600); cek(notif.active() && notif.title() == "Waktunya makan" && notif.message() == "Kamu sudah makan 1 dari 3 kali", "diingatkan makan"); foto("ingat_makan");
    onBle(ev(BLE_EV_COUPLE, {PET_EAT, 2})); run(100); cek(mood.mood() == EXPR_EATING && meals.count(rtc.now()) == 2 && water.count(rtc.now()) == 0 && !notif.active(), "BOTJAH ikut makan"); foto("makan_1"); run(700); foto("makan_2"); run(900); foto("makan_3"); for (int i = 0; i < 80 && mood.mood() == EXPR_EATING; i++) run(50); cek(mood.mood() == EXPR_HAPPY, "sesudah makan terlihat senang"); run(2200);
    { extern FaceExpressionType wanting();
      onBle(ev(BLE_EV_ALARM, {18, 0, 0, 255, 255})); cek(wanting() == EXPR_HUNGRY, "lapar menurut aplikasi");
      onBle(ev(BLE_EV_ALARM, {18, 0, 90, 0, 0})); cek(wanting() == EXPR_THIRSTY, "haus menurut aplikasi");
      onBle(ev(BLE_EV_ALARM, {18, 0})); cek(wanting() == EXPR_THIRSTY, "kiriman lapar rusak ditolak");
      { static MoodEngine w; w.update(1000, 0, 80, 12, EXPR_THIRSTY); cek(w.mood() == EXPR_THIRSTY, "wajah haus saat santai"); w.update(1000, 0, 10, 12, EXPR_THIRSTY); cek(w.mood() == EXPR_HUNGRY, "baterai lemah didahulukan"); }
      onBle(ev(BLE_EV_ALARM, {18, 255, 255, 255, 255})); cek(wanting() == EXPR_COUNT, "sudah makan dan minum = biasa lagi"); }
    onBle(ev(BLE_EV_ALARM, {17, 0, 0, 0}));
    { const uint8_t v = audio.volume(); onBle(ev(BLE_EV_SETTINGS, {255, 255, 1})); cek(g_english && audio.volume() == v && !strcmp(MenuSystem::label(0), "Brightness"), "bahasa Inggris dari aplikasi");
      onEar(EAR_CLICK_BOTH); run(100); foto("menu_en"); onEar(EAR_HOLD_BOTH);
      onBle(ev(BLE_EV_COUPLE, {0, 'A', 'n', 'a'})); cek(notif.message() == "hugged you", "pelukan dalam bahasa Inggris"); notif.dismiss();
      onBle(ev(BLE_EV_SETTINGS, {255, 40})); cek(g_english && audio.volume() == 40, "aplikasi lama tidak mengubah bahasa"); onBle(ev(BLE_EV_SETTINGS, {255, v, 0})); cek(!g_english, "kembali ke bahasa Indonesia"); }
    onBle(ev(BLE_EV_COUPLE, {0})); run(100); cek(mood.mood() == EXPR_LOVE && notif.title() == "Pasanganmu", "pelukan dari aplikasi lama tanpa nama"); notif.dismiss();
    onBle(ev(BLE_EV_COUPLE, {0, 'A', 'n', 'a'})); run(1500); cek(mood.mood() == EXPR_LOVE && notif.title() == "Ana" && notif.message() == "memelukmu", "pelukan menyebut pengirimnya"); foto("pelukan"); run(700); notif.dismiss(); foto("pelukan_hati");
    onBle(ev(BLE_EV_COUPLE, {1, 'A', 'n', 'a'})); run(300); cek(mood.mood() == EXPR_SURPRISED && notif.message() == "mencubitmu", "cubitan: kaget dulu"); foto("cubitan"); run(900); cek(mood.mood() == EXPR_SHY, "cubitan: lalu malu"); notif.dismiss();
    onBle(ev(BLE_EV_COUPLE, {2, 'A', 'n', 'a'})); run(300); cek(mood.mood() == EXPR_SHY && notif.message() == "kangen kamu", "kangen: malu dulu"); run(1900); cek(mood.mood() == EXPR_LOVE, "kangen: lalu jatuh cinta"); foto("kangen"); notif.dismiss();
    onBle(ev(BLE_EV_COUPLE, {4})); run(100); cek(mood.mood() == EXPR_SHY && !notif.active(), "dielus dari aplikasi: malu, tanpa pesan");
    onBle(ev(BLE_EV_COUPLE, {11})); run(100); cek(mood.mood() == EXPR_SHY && !notif.active(), "perintah tak dikenal diabaikan");
    // Chat AI di aplikasi
    onBle(ev(BLE_EV_COUPLE, {AI_THINKING})); run(700); cek(mood.mood() == EXPR_THINKING && !notif.active(), "AI ditanya: berpikir, tanpa pesan"); foto("ai_mikir"); run(1500); foto("ai_mikir2");
    onBle(ev(BLE_EV_COUPLE, {AI_ANSWER, 2})); run(1700); cek(mood.mood() == EXPR_TALKING, "AI menjawab: bicara"); foto("ai_bicara"); run(600); cek(mood.mood() == EXPR_HAPPY, "sesudah bicara terlihat senang");
    onBle(ev(BLE_EV_COUPLE, {AI_ANSWER, 1, EXPR_SAD})); run(1200); cek(mood.mood() == EXPR_SAD, "wajah mengikuti isi jawaban"); onBle(ev(BLE_EV_COUPLE, {AI_ANSWER, 1, 200})); run(1200); cek(mood.mood() == EXPR_HAPPY, "wajah tak dikenal = senang");
    onBle(ev(BLE_EV_COUPLE, {AI_THINKING})); onBle(ev(BLE_EV_COUPLE, {AI_FAILED})); run(100); cek(mood.mood() == EXPR_CONFUSED, "AI gagal: bingung");
    onBle(ev(BLE_EV_COUPLE, {AI_THINKING})); onBle(ev(BLE_EV_DISCONNECTED, {})); run(100); cek(mood.mood() == EXPR_CONFUSED, "HP putus: berhenti berpikir");
    onBle(ev(BLE_EV_COUPLE, {AI_THINKING})); onBle(pesan("Ibu", "Halo")); run(100); cek(mood.mood() == EXPR_VERY_HAPPY && notif.active(), "pesan teman tetap tampil saat berpikir"); notif.dismiss();
    onEar(EAR_CLICK_BOTH); onBle(ev(BLE_EV_COUPLE, {AI_ANSWER, 3})); cek(state == STATE_MENU, "menu tidak tertutup oleh AI"); onEar(EAR_HOLD_BOTH);
    onBle(ev(BLE_EV_COUPLE, {4})); run(100);
    {   // beban gambar; angkanya berarti bila emulator dijalankan dengan -icount
        const FaceExpressionType x[] = {EXPR_IDLE, EXPR_DRINKING, EXPR_LOVE}; const char* nm[] = {"santai", "minum", "hati"};
        for (int i = 0; i < 4; i++) { if (i < 3) face.setExpression(x[i]); else notif.push("Ana", "Jangan lupa makan siang ya, nanti sore ibu jemput"); face.update(millis() + 500);
            const uint32_t a = micros(); for (int k = 0; k < 10; k++) drawFrame(millis()); Serial.printf("(gambar %s %u us)\n", i < 3 ? nm[i] : "hati+pesan", (micros() - a) / 10); }
        notif.dismiss(); }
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
    if (bagian != 1) ujiKedua();
    Serial.printf("RAM sisa terkecil %u\n", ESP.getMinFreeHeap());
    if (bagian != 1) ujiUpdate();
    Serial.printf("SELESAI lulus=%d gagal=%d\n", s_pass, s_fail);
    for (;;) delay(1000);
}
#endif
