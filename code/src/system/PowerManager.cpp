#include "PowerManager.h"
#include "config.h"
#include <esp_sleep.h>
#include <driver/gpio.h>

uint32_t Power::sleepSeconds(int32_t s) {
    if (s < 0) return 0;
    const int32_t early = s - 20 - s / 50;     // 20 detik + 2 % lebih awal, sisanya tidur lagi
    return early > 5 ? early : 5;
}

void Power::deepSleep(int32_t s) {
    esp_sleep_disable_wakeup_source(ESP_SLEEP_WAKEUP_ALL);
    esp_deep_sleep_enable_gpio_wakeup(1ULL << PIN_TOUCH_LEFT | 1ULL << PIN_TOUCH_RIGHT, ESP_GPIO_WAKEUP_GPIO_HIGH);
#if WAKE_BY_SHAKE
    esp_deep_sleep_enable_gpio_wakeup(1ULL << PIN_SHAKE, ESP_GPIO_WAKEUP_GPIO_LOW);
#endif
    if (s >= 0) esp_sleep_enable_timer_wakeup(sleepSeconds(s) * 1000000ULL);
    // Tahan BLK tetap LOW selama tidur, kalau tidak lampu layar bisa menyala sendiri
    pinMode(PIN_LCD_BLK, OUTPUT);
    digitalWrite(PIN_LCD_BLK, LOW);
    gpio_hold_en((gpio_num_t)PIN_LCD_BLK);
    gpio_deep_sleep_hold_en();
    Serial.printf("[Daya] Deep sleep, alarm berikutnya %ld detik lagi\n", (long)s);
    Serial.flush();
    esp_deep_sleep_start();
}

bool Power::wokeByTimer() { return esp_sleep_get_wakeup_cause() == ESP_SLEEP_WAKEUP_TIMER; }
bool Power::wokeFromSleep() { return esp_sleep_get_wakeup_cause() != ESP_SLEEP_WAKEUP_UNDEFINED; }
