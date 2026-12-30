#include <Arduino.h>
#include "oled_display.h"
#include "telemetry.h"

constexpr uint8_t PIN_YAW = 4;
constexpr uint8_t PIN_THROTTLE = 5;
constexpr uint8_t PIN_ROLL = 6;
constexpr uint8_t PIN_PITCH = 7;
constexpr uint8_t PIN_ARM = 13;

constexpr uint32_t HOLD_DURATION = 2000;
constexpr uint32_t UPDATE_INTERVAL = 20;

uint32_t pressedAt = 0;
uint32_t lastUpdate = 0;

bool buttonHeld = false;
bool commandSent = false;

void oledTask(void* parameter) {
    oledInit();

    while (true) {
        oledUpdate();
        vTaskDelay(pdMS_TO_TICKS(10));
    }
}


void setup() {
    Serial.begin(115200);

    analogReadResolution(12);

    pinMode(PIN_YAW, INPUT);
    pinMode(PIN_THROTTLE, INPUT);
    pinMode(PIN_ROLL, INPUT);
    pinMode(PIN_PITCH, INPUT);

    pinMode(PIN_ARM, INPUT_PULLUP);

    BaseType_t result = xTaskCreatePinnedToCore(
        oledTask,
        "OLED",
        4096,
        nullptr,
        1,
        nullptr,
        0
    );

    if (result != pdPASS) {
        Serial.println("[ERRO] Falha ao criar tarefa OLED");
    }

}

void loop() {
    telemetryUpdate();
    const uint32_t now = millis();

    const bool pressed = digitalRead(PIN_ARM) == LOW;

    bool armToggle = false;

    if (pressed) {
        if (!buttonHeld) {
            buttonHeld = true;
            pressedAt = now;
        }

        if (!commandSent &&
            now - pressedAt >= HOLD_DURATION) {

            commandSent = true;
            armToggle = true;
        }
    } else {
        buttonHeld = false;
        commandSent = false;
    }

    if (now - lastUpdate >= UPDATE_INTERVAL || armToggle) {
        lastUpdate = now;

        Serial.printf(
            "%d,%d,%d,%d,%d,%d\n",
            analogRead(PIN_YAW),
            analogRead(PIN_THROTTLE),
            analogRead(PIN_ROLL),
            analogRead(PIN_PITCH),
            pressed ? 1 : 0,
            armToggle ? 1 : 0
        );
    }
    delay(1);
}
