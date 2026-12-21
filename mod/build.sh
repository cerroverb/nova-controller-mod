#!/bin/sh
# Builds the modified firmware images from mod/src (see README.md). Never flashes anything.
# Compile and link steps as in ../build/compile.sh and ../build/link.sh (same compiler builds, flags, startup,
# scatter file and microlib), with the MOD_* switches of src/include/mod_config.h per image.
#   out/nova-mod-recovery.bin        change 1
#   out/nova-mod-recovery-txdma.bin  change 1 + change 2
#   out/nova-mod-recovery-txdma-link.bin  changes 1 to 3
#   out/nova-mod-recovery-txdma-link-fasti2c.bin  changes 1 to 4
#   out/nova-mod-recovery-txdma-link-i2cdelayN.bin  changes 1 to 3 + the stock stick read with delay_us(N), N = 7, 6, 5
#   out/nova-mod-recovery-txdma-link-fasti2c-i2cdelay5.bin  changes 1 to 4 with delay_us(5) (step 4e)
#   out/nova-mod-recovery-txdma-link-i2cdelay5-adcscan.bin  changes 1 to 3, delay_us(5), change 5
#   out/nova-mod-recovery-txdma-link-i2cdelay5-adcscan-loopidle.bin  the same plus change 6
#   out/nova-mod-recovery-txdma-link-i2cdelay5-loopidle.bin  changes 1 to 3, delay_us(5), change 6 (step 4g)
#   out/nova-mod-recovery-txdma-link-i2cdelay5-quieti2c.bin  4d without the debug lines of a missing acknowledge (4i)
#   out/nova-mod-recovery-txdma-link-i2cdelay5-quieti2c-linkquiet.bin  4i without reports during a link switch (4i-q)
#   out/nova-mod-recovery-txdma-link-i2cdelay5-quieti2c-stickasync.bin  4i-q with the stick read in steps between reports (change 7)
#   out/nova-mod-recovery-txdma-link-i2cdelay5-quieti2c-stickasync-crc.bin  change 7 with report CRC on request (change 8)
#   out/nova-mod-recovery-txdma-link-i2cdelay5-quieti2c-stickasync-crc-cap.bin  change 8 with the 1 ms floor of change 7 kept
#   out/nova-mod-recovery-txdma-link-i2cdelay5-quieti2c-stickasync-crc-cap-keyfast.bin  the same plus change 9
# The baseline (all switches off) is linked into work/baseline only, to show that mod/src without switches is
# still the decompiled stock source. It has no recovery layer and must never be flashed.
set -eu
# the toolchain and the key are root-owned under /opt
ROOT=/opt
TOOLCHAIN=${TOOLCHAIN:-$ROOT/odin3-mcu-matchcheck/toolchain}
TC=$TOOLCHAIN/ac6/6.18/bin
KEY=${STOCK_FIRMWARE:-$ROOT/nova-mcu-answer-key/mcuapp_firmware.bin}
FLAGS="--target=arm-arm-none-eabi -mcpu=cortex-m0 -Os -fshort-enums -fshort-wchar -g"
STOCK_STACK=2048
STOCK_SP=0x20001128
cd "$(dirname "$0")"
MOD=$(pwd)

# compile CONFIG_DIR DEFINES: every src/**/*.c with the build that the ledger names for its file
compile() {
  objdir=$1; defines=$2; fail=0
  mkdir -p "$objdir"
  for src in $(cd src && find . -name "*.c" | sort); do
    dir=$(dirname "$src"); file=$(basename "$src"); obj=$(echo "${src#./}" | tr / _); obj=${obj%.c}
    builds=$(awk -F'\t' -v f="$file" '$4 == f {print $5}' "src/$dir/ledger.tsv" 2>/dev/null | sort -u)
    case $(echo "$builds" | grep -c .) in
      0) build=ac6/6.18 ;;
      1) build=$builds ;;
      *) echo "FAIL $src: the ledger names more than one build"; fail=1; continue ;;
    esac
    "$TOOLCHAIN/$build/bin/armclang" $FLAGS $defines -I"src/$dir" -c "src/$src" -o "$objdir/$obj.o" || { echo "FAIL $src"; fail=1; }
  done
  return $fail
}

# link CONFIG_DIR RECOVERY(0/1) STACK_SIZE: startup + objects -> CONFIG_DIR/odin.axf, .bin, .map
link() {
  objdir=$1; recovery=$2; stack=$3
  set -- --pd "__MICROLIB SETA 1" --pd "MOD_STACK_SIZE SETA $stack"
  [ "$recovery" = 1 ] && set -- "$@" --pd "MOD_RECOVERY SETL {TRUE}"
  "$TC/armasm" --cpu=Cortex-M0 --apcs=interwork "$@" \
    -o "$objdir/startup.o" src/startup/startup_gd32e23x.s 2>&1 | grep -v -e A1950W -e "^0 Errors, 1 Warning" || true
  first="$objdir/main_main.o $objdir/protocol_protocol.o $objdir/i2c_kth_kth577x.o $objdir/i2c_kth_iic_pins.o"
  rest=$(ls "$objdir"/*.o | grep -vxF "$(echo "$first" | tr ' ' '\n')")
  # shellcheck disable=SC2086
  "$TC/armlink" --cpu=Cortex-M0 --library_type=microlib --strict --scatter=odin.sct \
    --map --symbols --list="$objdir/odin.map" --info=sizes,totals,unused --callgraph --callgraph_file="$objdir/callgraph.htm" \
    -o "$objdir/odin.axf" $first $rest > "$objdir/link.log"
  "$TC/fromelf" --bin -o "$objdir/odin.bin" "$objdir/odin.axf"
}

initial_sp() {
  od -An -tx4 -N4 "$1/odin.bin" | tr -d ' '
}

# build NAME DEFINES RECOVERY(0/1): two links, the second with the stack shrunk so the initial SP stays at the stock value
build() {
  name=$1; defines=$2; recovery=$3; objdir=work/$name
  rm -rf "$objdir"
  compile "$objdir" "$defines"
  link "$objdir" "$recovery" $STOCK_STACK
  sp=$((0x$(initial_sp "$objdir")))
  stack=$((STOCK_STACK - (sp - STOCK_SP)))
  if [ "$stack" -ne "$STOCK_STACK" ]; then
    link "$objdir" "$recovery" $stack
  fi
  echo "$name: stack $stack bytes (stock $STOCK_STACK)"
  python3 -I tools/check_image.py "$objdir/odin.bin" "$KEY" "$objdir/odin.map"
}

mkdir -p out work
build baseline "" 0
if cmp -s work/baseline/odin.bin "$KEY"; then
  echo "baseline: byte-identical to the stock image $KEY"
else
  echo "FAIL baseline: differs from the stock image (src/ changed after mod/src was rebased, or a mod change leaks)"
  exit 1
fi
build recovery "-DMOD_RECOVERY=1" 1
build recovery-txdma "-DMOD_RECOVERY=1 -DMOD_TX_DMA=1" 1
build recovery-txdma-link "-DMOD_RECOVERY=1 -DMOD_TX_DMA=1 -DMOD_LINK_SPEED=1" 1
build recovery-txdma-link-fasti2c "-DMOD_RECOVERY=1 -DMOD_TX_DMA=1 -DMOD_LINK_SPEED=1 -DMOD_FAST_I2C=1" 1
LINK="-DMOD_RECOVERY=1 -DMOD_TX_DMA=1 -DMOD_LINK_SPEED=1"
for delay in 7 6 5; do
  build recovery-txdma-link-i2cdelay$delay "$LINK -DMOD_I2C_DELAY=$delay" 1
done
build recovery-txdma-link-fasti2c-i2cdelay5 "$LINK -DMOD_FAST_I2C=1 -DMOD_I2C_DELAY=5 -DMOD_I2C_SAMPLE_LATE=1" 1
build recovery-txdma-link-i2cdelay5-adcscan "$LINK -DMOD_I2C_DELAY=5 -DMOD_ADC_TRIGGER_SCAN=1" 1
build recovery-txdma-link-i2cdelay5-adcscan-loopidle "$LINK -DMOD_I2C_DELAY=5 -DMOD_ADC_TRIGGER_SCAN=1 -DMOD_LOOP_IDLE=1" 1
build recovery-txdma-link-i2cdelay5-loopidle "$LINK -DMOD_I2C_DELAY=5 -DMOD_LOOP_IDLE=1" 1
build recovery-txdma-link-i2cdelay5-quieti2c "$LINK -DMOD_I2C_DELAY=5 -DMOD_QUIET_I2C=1" 1
build recovery-txdma-link-i2cdelay5-quieti2c-linkquiet "$LINK -DMOD_I2C_DELAY=5 -DMOD_QUIET_I2C=1 -DMOD_LINK_QUIET=1" 1
build recovery-txdma-link-i2cdelay5-quieti2c-stickasync "$LINK -DMOD_I2C_DELAY=5 -DMOD_QUIET_I2C=1 -DMOD_LINK_QUIET=1 -DMOD_STICK_ASYNC=1" 1
build recovery-txdma-link-i2cdelay5-quieti2c-stickasync-crc "$LINK -DMOD_I2C_DELAY=5 -DMOD_QUIET_I2C=1 -DMOD_LINK_QUIET=1 -DMOD_STICK_ASYNC=1 -DMOD_FRAME_CRC=1" 1
build recovery-txdma-link-i2cdelay5-quieti2c-stickasync-crc-cap "$LINK -DMOD_I2C_DELAY=5 -DMOD_QUIET_I2C=1 -DMOD_LINK_QUIET=1 -DMOD_STICK_ASYNC=1 -DMOD_FRAME_CRC=1 -DMOD_CRC_CAP=1" 1
build recovery-txdma-link-i2cdelay5-quieti2c-stickasync-crc-cap-keyfast "$LINK -DMOD_I2C_DELAY=5 -DMOD_QUIET_I2C=1 -DMOD_LINK_QUIET=1 -DMOD_STICK_ASYNC=1 -DMOD_FRAME_CRC=1 -DMOD_CRC_CAP=1 -DMOD_KEY_FAST=1" 1
build recovery-txdma-link-i2cdelay5-quieti2c-stickasync-crc-cap-keyfast-adcirq "$LINK -DMOD_I2C_DELAY=5 -DMOD_QUIET_I2C=1 -DMOD_LINK_QUIET=1 -DMOD_STICK_ASYNC=1 -DMOD_FRAME_CRC=1 -DMOD_CRC_CAP=1 -DMOD_KEY_FAST=1 -DMOD_ADC_IRQ_LOW=1" 1
build recovery-txdma-link-i2cdelay5-quieti2c-stickasync-crc-cap-keyfast-adcirq-rxgap "$LINK -DMOD_I2C_DELAY=5 -DMOD_QUIET_I2C=1 -DMOD_LINK_QUIET=1 -DMOD_STICK_ASYNC=1 -DMOD_FRAME_CRC=1 -DMOD_CRC_CAP=1 -DMOD_KEY_FAST=1 -DMOD_ADC_IRQ_LOW=1 -DMOD_RX_GAP=1" 1
rm -f out/*.bin
for name in recovery recovery-txdma recovery-txdma-link recovery-txdma-link-fasti2c \
    recovery-txdma-link-i2cdelay7 recovery-txdma-link-i2cdelay6 recovery-txdma-link-i2cdelay5 \
    recovery-txdma-link-fasti2c-i2cdelay5 \
    recovery-txdma-link-i2cdelay5-adcscan recovery-txdma-link-i2cdelay5-adcscan-loopidle \
    recovery-txdma-link-i2cdelay5-loopidle \
    recovery-txdma-link-i2cdelay5-quieti2c \
    recovery-txdma-link-i2cdelay5-quieti2c-linkquiet \
    recovery-txdma-link-i2cdelay5-quieti2c-stickasync \
    recovery-txdma-link-i2cdelay5-quieti2c-stickasync-crc recovery-txdma-link-i2cdelay5-quieti2c-stickasync-crc-cap \
    recovery-txdma-link-i2cdelay5-quieti2c-stickasync-crc-cap-keyfast \
    recovery-txdma-link-i2cdelay5-quieti2c-stickasync-crc-cap-keyfast-adcirq \
    recovery-txdma-link-i2cdelay5-quieti2c-stickasync-crc-cap-keyfast-adcirq-rxgap; do
  cp work/$name/odin.bin out/nova-mod-$name.bin
done
(cd out && sha256sum ./*.bin > SHA256SUMS)
ls -l out
