/*
 * Change 4 (MOD_FAST_I2C, mod/README.md): iic_send_byte_dual and iic_read_byte_dual of iic.c without the pin
 * calls inside the bit loop. Everything else of the stick read is the stock code (KTH577XReadMeasureData,
 * KTH577XSendCommandIIC, KTH577XReadDataIIC_DUAL, START, STOP, acknowledge, delay_us(20) after the read address).
 *
 * Same edges in the same order as stock on each bus and the same waits: every delay_us(BUS.delay) of the stock
 * functions stays where it is, and the SDA direction changes stay the stock calls through the bus objects
 * (gpio_mode_set). Those calls are the stock SCL low phase at every byte boundary, including the gap between
 * the acknowledge of the read address and the first data clock, which the sensor needs (the step 4 image of
 * 2026-12-20 shortened that gap to about 10 us and the sensor missed the first clock, mod/README.md). Only the
 * pin calls through function pointers between the waits inside a byte go (except for the first data bit of
 * a read, which keeps them so that gap stays the stock length), both buses are written with one GPIOA BOP or
 * BC write, and SDA of both buses is read with one ISTAT read right after SCL rises, as stock reads it right
 * after its scl_high calls.
 */
#include "../include/mod_config.h"

#if MOD_FAST_I2C

#include "../drivers/gd32e23x.h"
#include "i2c_kth.h"

#define BUS (*kth57cc_iic_current)
#define BUS0 kth57cc_iic_00_left
#define BUS1 kth57cc_iic_01_right

#define SCL_BOTH (GPIO_PIN_0 | GPIO_PIN_4)  /* iic00_scl_*, iic01_scl_* */
#define SDA_LEFT GPIO_PIN_1                 /* iic00_sda_* */
#define SDA_RIGHT GPIO_PIN_5                /* iic01_sda_* */

void iic_send_byte_dual(uint8_t txd)
{
    uint8_t t;

    BUS0.sda_out();
    BUS1.sda_out();
    GPIO_BC(GPIOA) = SCL_BOTH;
    for (t = 0; t < 8; t++) {
        if (txd & 0x80)
            GPIO_BOP(GPIOA) = SDA_LEFT | SDA_RIGHT;
        else
            GPIO_BC(GPIOA) = SDA_LEFT | SDA_RIGHT;
        delay_us(BUS.delay);
        GPIO_BOP(GPIOA) = SCL_BOTH;
        delay_us(BUS.delay);
        delay_us(BUS.delay);
        GPIO_BC(GPIOA) = SCL_BOTH;
        txd <<= 1;
    }
}

void iic_read_byte_dual(uint8_t *left, uint8_t *right)
{
    uint8_t i = 7;
    uint32_t sda;

    BUS0.sda_in();
    BUS1.sda_in();
    /* The first bit with the stock pin calls: its SCL low phase ends the gap after an acknowledge that the
       sensor needs to get its byte ready (stock length, see the comment at the top). */
    *left <<= 1;
    *right <<= 1;
    BUS0.scl_low();
    BUS1.scl_low();
    delay_us(BUS.delay);
    BUS0.scl_high();
    BUS1.scl_high();
    if (BUS0.sda_read())
        *left |= 1;
    if (BUS1.sda_read())
        *right |= 1;
    delay_us(BUS.delay);
    while (i--) {
        GPIO_BC(GPIOA) = SCL_BOTH;
        delay_us(BUS.delay);
        GPIO_BOP(GPIOA) = SCL_BOTH;
#if MOD_I2C_SAMPLE_LATE
        /* Sampled at the end of the SCL high phase instead of right after the rise: SDA then has the low and
           the high phase to rise through the pull-up, and the sensor changes it only after the next fall. */
        delay_us(BUS.delay);
        sda = GPIO_ISTAT(GPIOA);
#else
        sda = GPIO_ISTAT(GPIOA);
#endif
        *left = (uint8_t)(*left << 1 | ((sda & SDA_LEFT) != 0));
        *right = (uint8_t)(*right << 1 | ((sda & SDA_RIGHT) != 0));
#if !MOD_I2C_SAMPLE_LATE
        delay_us(BUS.delay);
#endif
    }
}

#endif
