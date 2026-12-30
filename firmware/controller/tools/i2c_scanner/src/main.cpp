#include <Arduino.h>
#include <U8g2lib.h>

U8G2_SSD1306_128X64_NONAME_F_SW_I2C display(
    U8G2_R0,
    9, // SCL
    8, // SDA
    U8X8_PIN_NONE
);

void setup() {
    Serial.begin(115200);

    delay(5000);

    Serial.println("[1] ESP32 iniciado");
    Serial.flush();

    display.setI2CAddress(0x3C << 1);
    display.setBusClock(100000);

    Serial.println("[2] Inicializando display");
    Serial.flush();

    display.begin();

    Serial.println("[3] Display inicializado");
    Serial.flush();

    display.clearBuffer();

    display.setFont(u8g2_font_7x13B_tf);

    display.drawFrame(0, 0, 128, 64);
    display.drawUTF8(45, 25, "Olá!");
    display.drawUTF8(20, 45, "CONTROLE OK");

    Serial.println("[4] Enviando imagem");
    Serial.flush();

    display.sendBuffer();

    Serial.println("[5] Imagem enviada");
}

void loop() {
    Serial.println("[OK] ESP32 funcionando");
    delay(1000);
}
