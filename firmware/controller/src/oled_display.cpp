#include <Arduino.h>
#include <U8g2lib.h>

#include "oled_display.h"
#include "telemetry.h"

namespace {

constexpr uint8_t PIN_SDA = 8;
constexpr uint8_t PIN_SCL = 9;
constexpr uint8_t PIN_BUTTON = 11;

constexpr uint32_t BOOT_DURATION = 2000;
constexpr uint32_t UPDATE_INTERVAL = 500;
constexpr uint32_t DEBOUNCE_MS = 50;

U8G2_SSD1306_128X64_NONAME_F_SW_I2C display(
    U8G2_R0,
    PIN_SCL,
    PIN_SDA,
    U8X8_PIN_NONE
);

uint8_t page = 0;

constexpr uint8_t PAGE_COUNT = 4;
constexpr uint32_t ALERT_DURATION = 5000;

uint32_t alertStarted = 0;
bool alertActive = false;
int previousSecurityStatus = -1;
TelemetryData alertData;


bool redrawRequired = true;
bool bootFinished = false;


uint32_t bootStarted = 0;
uint32_t lastUpdate = 0;
uint32_t buttonChanged = 0;

bool displayAvailable = false;
bool previousButton = HIGH;
bool stableButton = HIGH;

void centeredText(
    const char* text,
    uint8_t y
) {
    int width = display.getUTF8Width(text);

    display.drawUTF8(
        max(0, (128 - width) / 2),
        y,
        text
    );
}

void smallFont() {
    display.setFont(u8g2_font_5x7_tf);
}

void drawHeader(const char* title) {
    smallFont();

    display.drawUTF8(2, 8, title);
    display.drawHLine(2, 11, 124);
}

void drawFooter() {
    display.drawHLine(2, 55, 124);

    for (uint8_t i = 0; i < PAGE_COUNT; i++) {
        uint8_t x = 52 + i * 8;

        if (i == page) {
            display.drawDisc(x, 60, 2);
        } else {
            display.drawCircle(x, 60, 2);
        }
    }
}

void drawChip() {
    display.drawRFrame(53, 3, 22, 22, 2);
    display.drawFrame(59, 9, 10, 10);

    for (int i = 0; i < 4; i++) {
        int offset = i * 5;

        display.drawHLine(49, 6 + offset, 4);
        display.drawHLine(75, 6 + offset, 4);

        display.drawVLine(56 + offset, 0, 3);
        display.drawVLine(56 + offset, 25, 4);
    }
}

void drawBoot(uint32_t elapsed) {
    drawChip();

    smallFont();

    centeredText("SISTEMA DE CONTROLE", 39);
    centeredText("INICIALIZANDO...", 49);

    display.drawFrame(19, 55, 90, 7);

    int progress = constrain(
        elapsed * 86 / BOOT_DURATION,
        0UL,
        86UL
    );

    display.drawBox(21, 57, progress, 3);
}


void drawUnavailable() {
    drawHeader("TELEMETRIA");

    smallFont();
    centeredText("AGUARDANDO", 30);
    centeredText("CONEXÃO COM O JOGO", 42);

    drawFooter();
}



void drawMoon() {
    constexpr int CX = 22;
    constexpr int CY = 33;
    constexpr int ORBIT_RADIUS = 16;

    // Lua crescente
    display.drawDisc(CX, CY, 10);

    display.setDrawColor(0);
    display.drawDisc(CX + 5, CY - 5, 10);
    display.setDrawColor(1);

    // Orbita pontilhada
    for (int i = 0; i < 28; i++) {
        float angle = i * TWO_PI / 28.0f;

        int x = CX + roundf(
            cosf(angle) * ORBIT_RADIUS
        );

        int y = CY + roundf(
            sinf(angle) * ORBIT_RADIUS
        );

        display.drawPixel(x, y);
    }

    // Movimento orbital
    float angle = (
        millis() % 12000UL
    ) * TWO_PI / 12000.0f;

    int satelliteX = CX + roundf(
        cosf(angle) * ORBIT_RADIUS
    );

    int satelliteY = CY + roundf(
        sinf(angle) * ORBIT_RADIUS
    );

    display.drawDisc(
        satelliteX,
        satelliteY,
        2
    );
}

void drawSun() {
    display.drawDisc(21, 32, 8);

    display.drawVLine(21, 17, 5);
    display.drawVLine(21, 43, 5);

    display.drawHLine(6, 32, 5);
    display.drawHLine(32, 32, 5);

    display.drawLine(10, 21, 13, 24);
    display.drawLine(29, 40, 32, 43);

    display.drawLine(10, 43, 13, 40);
    display.drawLine(29, 24, 32, 21);
}

void drawClock(const TelemetryData& data) {
    drawHeader("HORÁRIO VIRTUAL");

    int hour = atoi(data.clock);

    if (hour >= 6 && hour < 18) {
        drawSun();
    } else {
        drawMoon();
    }

    char time[6];

    snprintf(
        time, sizeof(time),
        "%.5s", data.clock
    );

    display.setFont(u8g2_font_logisoso20_tn);

    int width = display.getStrWidth(time);

    display.drawStr(
        126 - width,
        39,
        time
    );

    smallFont();

    const char* period;

    if (hour < 5) {
        period = "MADRUGADA";
    } else if (hour < 6) {
        period = "AMANHECER";
    } else if (hour < 12) {
        period = "MANHÃ";
    } else if (hour < 17) {
        period = "TARDE";
    } else if (hour < 18) {
        period = "ENTARDECER";
    } else {
        period = "NOITE";
    }

    display.drawUTF8(
        126 - display.getUTF8Width(period),
        50,
        period
    );

    drawFooter();
}

void drawIntegrity(const TelemetryData& data) {
    drawHeader("INTEGRIDADE");

    char total[8];

    snprintf(
        total, sizeof(total),
        "%d%%", data.integrity
    );

    display.drawStr(103, 8, total);

    for (int i = 0; i < 4; i++) {
        int y = 14 + i * 10;

        char label[8];
        char value[8];

        snprintf(label, sizeof(label), "M%d", i + 1);
        snprintf(value, sizeof(value), "%d%%", data.motors[i]);

        display.drawStr(2, y + 7, label);

        display.drawFrame(19, y, 80, 8);

        display.drawBox(
            21,
            y + 2,
            data.motors[i] * 76 / 100,
            4
        );

        display.drawStr(103, y + 7, value);
    }

    drawFooter();
}


void drawEconomy(const TelemetryData& data) {
    drawHeader("CARTEIRA VIRTUAL");

    display.setFont(u8g2_font_5x7_tf);
    display.drawStr(2, 18, "SALDO BTC");

    display.setFont(u8g2_font_7x13B_tf);

    if (display.getStrWidth(data.balance) > 124) {
        display.setFont(u8g2_font_5x7_tf);
    }

    display.drawStr(2, 30, data.balance);

    display.setFont(u8g2_font_7x13B_tf);

    if (display.getStrWidth(data.balanceBrl) > 124) {
        display.setFont(u8g2_font_5x7_tf);
    }

    display.drawStr(2, 41, data.balanceBrl);

    for (int x = 2; x < 126; x += 4) {
        display.drawHLine(x, 44, 2);
    }

    display.setFont(u8g2_font_5x7_tf);

    int changeWidth = display.getStrWidth(data.change);
    int priceWidth = display.getStrWidth(data.price);

    if (priceWidth + changeWidth + 6 <= 124) {
        display.drawStr(2, 53, data.price);

        display.drawStr(
            126 - changeWidth,
            53,
            data.change
        );
    } else {
        display.drawStr(2, 53, data.price);
    }

    drawFooter();
}



void drawSecurityCamera() {
    display.drawCircle(21, 32, 15);

    display.drawTriangle(
        10, 26, 27, 22, 30, 34
    );

    display.drawTriangle(
        10, 26, 13, 37, 30, 34
    );

    display.drawFrame(29, 25, 5, 8);

    display.drawLine(20, 36, 20, 44);
    display.drawHLine(20, 44, 9);
}

void drawShield() {
    display.drawLine(21, 18, 32, 23);
    display.drawLine(32, 23, 32, 35);
    display.drawLine(32, 35, 21, 46);
    display.drawLine(21, 46, 10, 35);
    display.drawLine(10, 35, 10, 23);
    display.drawLine(10, 23, 21, 18);

    display.drawLine(15, 31, 20, 36);
    display.drawLine(20, 36, 27, 27);
}

void drawSurveillance(
    const TelemetryData& data,
    bool temporaryAlert,
    uint32_t now
) {
    drawHeader(
        temporaryAlert
            ? "ALERTA DE SEGURANCA"
            : "VIGILANCIA"
    );

    smallFont();

    display.drawStr(43, 22, "STATUS ATUAL");

    if (data.securityStatus == 0) {
        drawShield();

        display.setFont(u8g2_font_7x13B_tf);
        display.drawStr(43, 35, "SEGURO");

        smallFont();
        display.drawStr(43, 46, "NAO DETECTADO");

    } else if (data.securityStatus == 1) {
        drawSecurityCamera();

        display.setFont(u8g2_font_7x13B_tf);
        display.drawStr(43, 35, "EXPOSICAO");

        char exposure[20];

        snprintf(
            exposure, sizeof(exposure),
            "RISCO: %d%%", data.exposure
        );

        smallFont();
        display.drawStr(43, 46, exposure);

    } else if (
        data.securityStatus == 2 ||
        data.securityStatus == 3
    ) {
        drawSecurityCamera();

        display.setFont(u8g2_font_7x13B_tf);
        display.drawStr(43, 35, "DETECTADO");

        smallFont();

        display.drawStr(
            43, 45,
            data.securityStatus == 2
                ? "PERSONAGEM"
                : "DRONE"
        );

        if (data.compromised) {
            display.drawStr(43, 53, "INCIDENTE ATIVO");
        }

        if (temporaryAlert && (now / 400) % 2) {
            display.drawFrame(3, 14, 36, 36);
        }

    } else {
        smallFont();
        centeredText("INDISPONIVEL", 34);
        centeredText("SEM MONITORAMENTO", 46);
    }

    if (temporaryAlert) {
        uint32_t elapsed = now - alertStarted;

        int remaining = constrain(
            120 - int(elapsed * 120 / ALERT_DURATION),
            0, 120
        );

        display.drawFrame(2, 57, 124, 5);
        display.drawBox(4, 59, remaining, 1);
    } else {
        drawFooter();
    }
}

void updateButton(uint32_t now) {
    bool reading = digitalRead(PIN_BUTTON);




    if (reading != previousButton) {
        previousButton = reading;
        buttonChanged = now;
    }

    if (now - buttonChanged < DEBOUNCE_MS) {
        return;
    }

    if (reading == stableButton) {
        return;
    }

    stableButton = reading;

    if (stableButton == LOW &&
        now - bootStarted >= BOOT_DURATION) {

        page = (page + 1) % PAGE_COUNT;
        redrawRequired = true;



    }
}

}

void oledInit() {
    pinMode(PIN_BUTTON, INPUT_PULLUP);

    display.setI2CAddress(0x3C << 1);
    display.setBusClock(100000);


    display.begin();





    displayAvailable = true;

    bootStarted = millis();

    previousButton = digitalRead(PIN_BUTTON);
    stableButton = previousButton;
}


void oledUpdate() {
    if (!displayAvailable) {
        return;
    }

    uint32_t now = millis();

    TelemetryData data = telemetrySnapshot();

    if (data.valid) {
        bool detected = (
            data.securityStatus == 2 ||
            data.securityStatus == 3
        );

        if (
            detected &&
            data.securityStatus != previousSecurityStatus
        ) {
            alertActive = true;
            alertStarted = now;
            alertData = data;
            redrawRequired = true;
        }

        previousSecurityStatus = data.securityStatus;
    }

    if (
        alertActive &&
        now - alertStarted >= ALERT_DURATION
    ) {
        alertActive = false;
        redrawRequired = true;
    }

    if (!alertActive) {
        updateButton(now);
    }

    if (
        !bootFinished &&
        now - bootStarted >= BOOT_DURATION
    ) {
        bootFinished = true;
        redrawRequired = true;
    }

    if (now - lastUpdate < UPDATE_INTERVAL) {
        return;
    }

    lastUpdate = now;

    display.clearBuffer();

    if (!bootFinished) {
        drawBoot(now - bootStarted);

    } else if (alertActive) {
        drawSurveillance(alertData, true, now);

    } else if (!data.valid) {
        drawUnavailable();

    } else {
        switch (page) {
            case 0:
                drawClock(data);
                break;

            case 1:
                drawIntegrity(data);
                break;

            case 2:
                drawEconomy(data);
                break;

            case 3:
                drawSurveillance(data, false, now);
                break;
        }
    }

    display.sendBuffer();
    redrawRequired = false;
}
