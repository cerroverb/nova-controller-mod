Image crc-cap-keyfast-adcirq-rxgap (sha256 b6a46e90...) on the Retroid Pocket Nova, 2026-12-21. ROCKNIX nightly 20261219, module rsinput_nova with link_baud=1000000 frame_check=1 report_period=0.

Why

- In the stock firmware the ADC interrupt has the priority of the USART1 interrupt. At 1000000 baud it can cost 2 or 3 received bytes. When they belong to a link request after a driver reload, the firmware reads a wrong frame length and answers no request until it is power-cycled.
- The Nova showed it once on the previous image. Reload 17 of 20 came up at 115200 baud and 519 reports/s, and the kernel log has four "mcu does not answer the link speed request" lines from that reload.

Result

- Flashed on the first try. Boot record: boot_failures 0.
- 20 driver reloads in a row. All came up at 1000000 baud with CRC, none read below 990 reports/s, no new unanswered link request.
- With the normal driver loaded again: 999 interrupts/s, and 60 s idle with 0 key events, 0 axis events and no key held.
- The emulator suite on the Nova images passes with 2174 checks and 0 failed.

The sources of the two changes are not in this repository yet. The delta in patcher/deltas builds the image.
