#ifndef BOTJAH_H
#define BOTJAH_H
#include "config.h"
#include "display/DisplayManager.h"
#include "display/FaceEngine.h"
#include "display/Screens.h"
#include "input/EarInput.h"
#include "sensors/BatteryMonitor.h"
#include "sensors/ShakeSensor.h"
#include "time/ClockManager.h"
#include "audio/AudioManager.h"
#include "audio/AlarmManager.h"
#include "audio/MicManager.h"
#include "ble/BLEManager.h"
#include "system/MoodEngine.h"
#include "system/MenuSystem.h"
#include "system/NotificationManager.h"
#include "system/PowerManager.h"
#include "system/DailyReminder.h"
#include "system/Lang.h"
#include "system/Board.h"
#include "system/OtaManager.h"
#include "net/WifiLink.h"

// Dipakai bersama oleh main.cpp dan uji.cpp
extern DisplayManager display;
extern FaceEngine face;
extern EarInput ears;
extern ClockManager rtc;
extern AudioManager audio;
extern AlarmManager alarms;
extern MoodEngine mood;
extern NotificationManager notif;
extern MenuSystem menu;
extern BLEManager ble;
extern OtaManager ota;
extern DailyReminder water, meals;
extern AppState state;
void onEar(EarAction a);
void onShake();
void onBle(const BleEvent& e);
void tick();
void drawFrame(uint32_t now);
#endif
