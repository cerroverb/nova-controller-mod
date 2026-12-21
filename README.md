Controller firmware mod for the Retroid Pocket Nova. 1000 reports per second instead of 111, with a CRC on every report. No vendor firmware bytes are included, the patcher builds the images from your own stock firmware.

| Retroid Pocket Nova on ROCKNIX | reports/s |
|---|---|
| stock firmware, ROCKNIX driver | 111 |
| stock firmware, 2 ms wait after each report | 249 |
| mod, 1000000 baud with report CRC | 997-999 |

- Two minutes logged during play gave 998-999 reports/s and no driver messages.
- After sleep and wake the link came back at 1000000 baud with CRC, 999 interrupts/s before and 1000 after, no rejected frame.
- 60 s idle checks of the last two images showed 0 events. Some first checks right after a flash showed 3 to 4 axis events, a repeat showed 0.
- The emulator suite passes with 2174 checks and 0 failed.

It is a port of cerroverb/odin3-controller-mod, which describes every change. The Nova runs the same firmware code base as the Odin 3 (cerroverb/nova-mcu-firmware, docs/firmware-overview.md).

Needs an rsinput module with the patches 1325 to 1331 of cerroverb/armada-rsinput, built for the running ROCKNIX kernel, and the stock mcuapp_firmware.bin (V02.11.001.01, 18704 bytes, sha256 8a66cd6298b67e1732a1bdb11903a15d566d8bb628a74cab5651587e4fde3652). ROCKNIX's own rsinput driver has no update path, so it cannot flash. It talks to the mod firmware at 115200 baud as it does to the stock firmware (it reads the version at boot). The report rate in that combination was not measured.

```
echo "=== get the stock file ==="
curl -fL -o mcuapp_firmware.bin https://raw.githubusercontent.com/TheMuppets/proprietary_vendor_retroidpocket_RPN/lineage-24.0/proprietary/vendor/firmware/mcuapp_firmware.bin
echo "=== build the images from the stock file ==="
python3 -I patcher/apply_patch.py mcuapp_firmware.bin
```

Use nova-controller-mod-crc-cap-keyfast-adcirq-rxgap.bin (sha256 b6a46e90...). It is the capped image that reports a button press or release at once, with two fixes for a link request that could go unanswered after a driver reload (cerroverb/odin3-controller-mod describes them as changes 10 and 11). nova-controller-mod-crc-cap-keyfast.bin (sha256 28ba8148...) is the same without those fixes, and nova-controller-mod-crc-cap.bin (sha256 8026d694...) also lacks the fast key handling.

The block below is an example for the test device, where the module is /storage/Games/nova-rsinput/rsinput_nova.ko and takes the place of the built-in driver. ROCKNIX runs it as root.

```
echo "=== stage the image ==="
mkdir -p /storage/Games/nova-rsinput/fw
cp patcher/out/nova-controller-mod-crc-cap-keyfast-adcirq-rxgap.bin /storage/Games/nova-rsinput/fw/rsinput-mcu-update.bin
echo -n /storage/Games/nova-rsinput/fw > /sys/module/firmware_class/parameters/path
echo "=== replace the built-in driver ==="
echo serial1-0 > /sys/bus/serial/drivers/rsinput/unbind
insmod /storage/Games/nova-rsinput/rsinput_nova.ko mcu_update=1
echo "=== flash ==="
echo enter_bootloader > /sys/bus/serial/devices/serial1-0/mcu_update
echo flash > /sys/bus/serial/devices/serial1-0/mcu_update
echo probe > /sys/bus/serial/devices/serial1-0/mcu_update
echo "=== reload with the fast link and CRC, expect: mcu link at 1000000 baud, reports with CRC ==="
rmmod rsinput_nova
insmod /storage/Games/nova-rsinput/rsinput_nova.ko link_baud=1000000 frame_check=1 report_period=0
dmesg | grep "mcu link at" | tail -n 1
```

report_period is a parameter of the module build used on the test device, it is not in the Armada patches. After a reboot the built-in driver is back. The test device loads the module from an autostart script with the same three parameters and runs with InputPlumber masked.

Flash the stock file the same way to go back. That round trip was tested on the Nova before the first mod image, with a power_cycle while the bootloader was resident.

Tested on one Retroid Pocket Nova on ROCKNIX nightly 20261219. Use at your own risk.

docs/device-tests has the flash steps, the reboot and the sleep test. mod/README.md says what the port changed.

mod/src is the decompiled stock source (cerroverb/nova-mcu-decomp) with the mod behind its switches, and mod/stock-to-mod.diff lists every change to the stock files. To rebuild the images from source instead of the patcher, set TOOLCHAIN to your Arm Compiler 6.18 folder (holding ac6/6.18/bin) and STOCK_FIRMWARE to your stock file, then run mod/build.sh. Without them the script looks under /opt.

Thanks to AYNThorOS/thor-gamepad-mcu (BSD-3-Clause) for the recovery, link and key code, Zephyr's crc16_sw.c (Apache-2.0), and portare-ch/portareos issue 447 for the update protocol notes.

GPL-3.0-or-later for my own code, except mod/src which is MIT (mod/src/LICENSE) so it can be built into the vendor's firmware. Ported files keep their licences (SPDX lines, mod/src/recovery/LICENSE-ThorOS, mod/src/link/LICENSE-Zephyr, the notice in mod/src/startup/startup_gd32e23x.s). The GD32E23x library files in mod/src/drivers keep their BSD-3-Clause headers. The decompiled stock files in mod/src reproduce the vendor's program and are not licensed by me. The stock firmware image belongs to its vendor and is not part of this repository.
