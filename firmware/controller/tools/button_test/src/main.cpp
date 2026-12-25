#include <Arduino.h>

constexpr int PIN_BUTTON = 10;

void setup() {
    Serial.begin(115200);

    pinMode(PIN_BUTTON, INPUT_PULLUP);
}

void loop() {
    int state = digitalRead(PIN_BUTTON);

    Serial.printf(
        "GPIO 10: %d | %s\n",
        state,
        state == LOW ? "PRESSIONADO" : "SOLTO"
    );

    delay(200);
}
