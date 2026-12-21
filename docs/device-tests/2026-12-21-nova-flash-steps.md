Flash steps on the Retroid Pocket Nova, 2026-12-21. ROCKNIX nightly 20261219, kernel 7.3.5. The rsinput driver of cerroverb/armada-rsinput (patches up to 1331) built as the module rsinput_nova for this kernel and loaded in place of the built-in driver, with mcu_update=1 and without link_baud for every flash, on serial1-0.

Stock round trip, before any mod image

1. Probe on stock. Application V02.11.001.01, 249 reports in 1000 ms.
2. enter_bootloader. 0xEA, then the bootloader B02.01.001.01 of 2023-10-07 answered, the same as on the Odin 3 and the Thor.
3. power_cycle. vdd_still_on_at_power_off read 0, so the MCU supply is really cut on the Nova. The bootloader answered again afterwards.
4. Flash of the stock file (18704 bytes, sha256 8a66cd62..., 74 frames). 0xEE, the application answered, 256 reports in 1000 ms. First try.

Mod images, one per flash. Each step was enter_bootloader, flash, probe, mcu_status and a 60 s idle check. Every flash worked at the first try. boot_count went from 1 to 10 and boot_failures stayed 0.

1. recovery (sha256 1227ff8a..., 19944 bytes). 255 reports/s.
2. recovery-txdma (e68e00c0..., 20064 bytes). 334 to 411 reports/s.
3. recovery-txdma-link (8f26d248..., 20760 bytes). The link at 1000000 baud works on the Nova, 640 to 677 reports/s, one interrupt per report.
4. i2cdelay5 (b3c11624..., 20784 bytes). 434 reports/s at 115200, the sticks read correctly.
5. quieti2c (d6b38a85..., 20264 bytes).
6. linkquiet (c63f2c99..., 20288 bytes).
7. stickasync (0f5690a5..., 20800 bytes). 998 reports/s at 1000000 baud.
8. crc (4c2c2f6b..., 21008 bytes).
9. crc-cap (8026d694..., 20984 bytes). 997 to 999 reports/s with frame_check=1, 60 s idle 0 events.
10. crc-cap-keyfast (28ba8148..., 21224 bytes). 997 to 998 reports/s, 60 s idle 0 events.

The first idle check right after a flash showed 3 to 4 axis events several times. A repeat showed 0.

The Nova runs image 10 since then, the module loaded with link_baud=1000000 frame_check=1 report_period=0 and InputPlumber masked. The Nova has no back buttons, so forward_paddles is not set. Image 9 is the fallback. The stock file stays on the device for the way back.
