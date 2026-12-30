#pragma once

#include <Arduino.h>

struct TelemetryData {
    char clock[9] = "--:--:--";

    int integrity = 0;
    int motors[4] = {0, 0, 0, 0};

    char balance[32] = "--";
    char balanceBrl[32] = "--";
    char price[32] = "--";
    char change[16] = "--";

    int securityStatus = 4;
    int exposure = 0;
    int compromised = 0;

    uint32_t updatedAt = 0;
    bool valid = false;
};

void telemetryUpdate();
TelemetryData telemetrySnapshot();
