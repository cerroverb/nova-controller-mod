Load, reload, sleep and idle checks on the Retroid Pocket Nova, 2026-12-21. Image crc-cap-keyfast (sha256 28ba8148...), ROCKNIX nightly 20261219, kernel 7.3.5, module rsinput_nova with link_baud=1000000 frame_check=1 report_period=0, InputPlumber masked. All run by script with nobody touching the device, battery discharging at 35 %. Rates are the driver's report_rate attribute, five readings of one second each.

Report rate

| condition | reports/s |
|---|---|
| idle | 997 to 999 |
| all 8 cores busy (one sha256sum of /dev/zero per core) | 997 to 998 |
| GPU busy (vkmark, GPU at 680 MHz) | 996 to 997 |

Input at rest

- 30 s with the trigger deadzones set to 0 (the stick deadzones are 0 already). 0 key events, 0 axis events.
- 60 s idle. 0 key events, 0 axis events.
- The interval between reports was not measured. The kernel has no interrupt trace events enabled.

Driver reloads

- 20 reloads in a row, each read 4 s after the load. Every one came up at 1000000 baud with CRC.
- 19 read 997 to 999 reports/s. Reload 17 read 519 in its first second, with the link already at 1000000 baud. The cause is not known.

Sleep and wake

- 3 cycles of deep sleep with a 20 s timer wake. After each the rate was back within 8 s (990 to 1003 reports/s in the five readings) and no frame was rejected.
- The boot record afterwards shows boot_count 1 and boot_failures 0. The controller loses power in sleep, and a power-on resets the count.

Rumble

- The gamepad node of this module has no force feedback. The module registers it only with a rumble-haptics device tree property, which the ROCKNIX device tree of the Nova does not have. ROCKNIX's built-in driver has rumble.
- Fixed the same day with a rumble_haptics module parameter. Three rumble effects of 0.5 s played through the haptics driver without an error, 997 to 998 reports/s during them, no rejected frame. Nobody held the device, so the motor itself was not felt.

Battery

- Idle with the screen on, unplugged. About 0.33 A at 3.73 V, so about 1.2 W, from five readings of current_now and voltage_now. power_now of the battery driver does not change and was not used. No reading with the built-in driver was taken for comparison.

Frame errors

- No rejected frame, checksum mismatch or overflow line from the module in the kernel log over the whole run.
