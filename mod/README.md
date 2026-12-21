The modified Nova controller firmware, built from a matching decompile of the stock application (V02.11.001.01) with compile-time switches. The decompiled stock source is vendor code and is not part of this repository. Only the new code is here (src/recovery, src/link, src/diag, src/i2c_kth/stick_async.c and .h, src/main/key_fast.c and .h, src/include/mod_config.h), together with the startup file, the build script, the tests and the image check. The stock files the changes touch exist only in the decompiled tree, and the deltas in ../patcher carry the result.

This is the mod of cerroverb/odin3-controller-mod. Its mod/README.md describes changes 1 to 9, the switches and the tests. The new files are the Odin 3 ones. The stock files got the same changes, taken as the difference between the Odin 3 stock source and the Odin 3 mod source and applied to the Nova source. Two places did not apply and were done by hand, the missing-acknowledge debug line in KTH577XReadRaweDataIIC and the mod block in joystick_process.

What is specific to the Nova

- The Nova firmware sets the mounting direction of the left stick sensor on every report (data_set_left_direction, see cerroverb/nova-mcu-firmware docs/firmware-overview.md). Without the stepped stick read it stays right after the key read. With the stepped stick read (MOD_STICK_ASYNC) it runs only when the direction changed, after a read is complete, because the stepped read uses the dual-bus functions and selects no bus.
- The stock initial SP is 0x20001128. build.sh keeps it in every image.
- No image with the diagnostic counters (MOD_DIAG) is built. The largest would be 22728 bytes, above the 22528 bytes of the application area. src/diag is still compiled into every image with the switch off.
- src/recovery/recovery.c keeps STACK_TOP 0x20001120 of the Odin 3. A fault frame that ends in the top 8 bytes of the Nova stack is recorded without its PC and LR. The images in ../patcher were built this way.

With the decompiled tree in place, build.sh builds every image, checks each with tools/check_image.py and fails unless the build with all switches off is byte-identical to the stock file. The tests run in the Unicorn emulator (python-unicorn).

```
echo "=== build ==="
mod/build.sh
echo "=== emulator tests ==="
cd mod && python3 -I test/run_tests.py
```

build.sh gives 17 images, out/SHA256SUMS lists them. The steps flashed on the Nova are in ../docs/device-tests/2026-12-21-nova-flash-steps.md. The two published ones are these.

- out/nova-mod-recovery-txdma-link-i2cdelay5-quieti2c-stickasync-crc-cap.bin, 20984 bytes, sha256 8026d694fe81e6d339e8892de59118510321f15c714ae6e3014bccaa683c73e0. Recovery layer, reports by DMA, link speed switch, stick read in steps between reports, report CRC on request, at most one report per ms.
- out/nova-mod-recovery-txdma-link-i2cdelay5-quieti2c-stickasync-crc-cap-keyfast.bin, 21224 bytes, sha256 28ba81484284e54e085bda60b425ce1fd6f3db71bd3caf49dec1ae7c811e1dde. The same plus change 9, keys sampled in SysTick and key edges sent at once.

run_tests.py is the Odin 3 suite without the diagnostic image tests. On the Nova images it gives 1917 checks, 0 failed. It needs the decompiled tree, because it runs the built images with their maps. Its device rates, stick rest values and ghost-input case are those measured on the Odin 3 Ultra, so the rate model is not calibrated on a Nova.

src/startup/startup_gd32e23x.s is the GigaDevice GD32E23x startup file V1.0.0 (BSD-3-Clause, notice in the file) with the stack size switch and the two recovery hooks of the mod (reset entry, default handler).
