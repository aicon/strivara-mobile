# BLE — working baseline (no native GATT)

## Proven path

Android + iOS: **`universal_ble` owns scan + GATT**.  
Activity handoff: **off** (start/stop must not disconnect).  
Native `SensorBleService`: **removed from connect path** (FGS around connect
killed Polar A370 links — shade icon, spinner forever).

This matches the earlier known-good behaviour: map/Sensors showed live BPM until
we introduced native GATT / presence FGS.

## Polar Beat / Wahoo takeaway

They keep **one** BLE owner and never hand off mid-session. We do the same with
Dart BLE in-process; GPS FGS does not open GATT.

## Install note

Uninstall the previous APK (or clear app data) before installing so a leftover
`SensorBleService` process cannot hold the radio.
