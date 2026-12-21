Reboot, play and sleep on the Retroid Pocket Nova, 2026-12-21. Image crc-cap-keyfast (sha256 28ba8148...), ROCKNIX nightly 20261219, module rsinput_nova loaded by an autostart script with link_baud=1000000 frame_check=1 report_period=0, InputPlumber masked.

Reboot

- The autostart script unbinds the built-in rsinput driver and loads the module. It falls back to the built-in driver when the module does not load, for example after a kernel update.
- After the reboot the module was loaded 8 s into the boot. Link at 1000000 baud with CRC, 999 interrupts/s, InputPlumber inactive, and ROCKNIX picked the gamepad as the controller.

Play

- A game was played on this image and felt more responsive than before.
- Two minutes logged during play gave 998 to 999 reports/s and no driver log lines.

Sleep and wake

- Deep sleep with an RTC wake alarm 30 s ahead.
- 999 interrupts/s before, 1000 at 8 s and at 33 s after the wake.
- The kernel log showed "mcu link at 1000000 baud, reports with CRC" again at resume and 0 "frame rejected" lines.
- mcu_status after the test and a driver reload read boot_count 1, boot_failures 0, record 1, reset_flags por, report_rate 998. A power-on clears the count.
