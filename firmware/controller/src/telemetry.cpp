#include "telemetry.h"
#include <cstring>
#include <cstdio>

namespace {

TelemetryData currentData;

portMUX_TYPE telemetryMux =
    portMUX_INITIALIZER_UNLOCKED;

char buffer[256];
size_t position = 0;
bool overflow = false;

void parsePacket(const char* packet) {
    TelemetryData next;

    int fields = sscanf(
        packet,
        "TEL;%8[^;];%d;%d;%d;%d;%d;%31[^;];%31[^;];%15[^;];%d;%d;%d;%31[^;]",
        next.clock,
        &next.integrity,
        &next.motors[0],
        &next.motors[1],
        &next.motors[2],
        &next.motors[3],
        next.balance,
        next.price,
        next.change,
        &next.securityStatus,
        &next.exposure,
        &next.compromised,
        next.balanceBrl
    );

    if (fields != 9 && fields != 12 && fields != 13) {
        return;
    }

    if (strlen(next.clock) != 8 ||
        next.clock[2] != ':' ||
        next.clock[5] != ':') {
        return;
    }

    next.integrity = constrain(
        next.integrity, 0, 100
    );

    for (int i = 0; i < 4; i++) {
        next.motors[i] = constrain(
            next.motors[i], 0, 100
        );
    }

    if (fields == 9) {
        next.securityStatus = 4;
        next.exposure = 0;
        next.compromised = 0;
    }

    next.securityStatus = constrain(
        next.securityStatus, 0, 4
    );

    next.exposure = constrain(
        next.exposure, 0, 100
    );

    next.updatedAt = millis();
    next.valid = true;

    portENTER_CRITICAL(&telemetryMux);
    currentData = next;
    portEXIT_CRITICAL(&telemetryMux);
}

}

void telemetryUpdate() {
    int processed = 0;

    while (Serial.available() && processed < 256) {
        processed++;

        char character = Serial.read();

        if (character == '\r') {
            continue;
        }

        if (character == '\n') {
            if (!overflow) {
                buffer[position] = '\0';
                parsePacket(buffer);
            }

            position = 0;
            overflow = false;
            continue;
        }

        if (position < sizeof(buffer) - 1) {
            buffer[position++] = character;
        } else {
            overflow = true;
        }
    }
}

TelemetryData telemetrySnapshot() {
    portENTER_CRITICAL(&telemetryMux);
    TelemetryData snapshot = currentData;
    portEXIT_CRITICAL(&telemetryMux);

    if (millis() - snapshot.updatedAt > 2000) {
        snapshot.valid = false;
    }

    return snapshot;
}
