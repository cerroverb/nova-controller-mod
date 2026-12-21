/* printf output on the debug UART (USART0 of the GD32E23x, 0x40013800),
   in the form of fputc() of the GigaDevice GD32E23x examples. */
/* stdio.h of Arm Compiler holds pragmas, so FILE is declared here as stdio.h does */
typedef struct __FILE FILE;
#include "board.h"
#include "../include/mod_config.h"
#include "../diag/diag.h"

int fputc(int ch, FILE *f)
{
#if MOD_LINK_SPEED
    /* Inside an interrupt (printf of processData, called from USART1_IRQHandler) the character is dropped.
       Waiting for the debug UART there (about 2 to 4 ms for one line) loses the host bytes that arrive
       meanwhile: USART1 keeps only the newest unread byte (usart_overrun_disable in uart1_config). */
    if (__builtin_arm_rsr("ipsr")) {
#if MOD_DIAG
        diag_debug_char(1);
#endif
        return ch;
    }
#endif
#if MOD_DIAG
    diag_debug_char(0);
#endif
    usart_data_transmit(USART0, (uint8_t)ch);
    while (RESET == usart_flag_get(USART0, USART_FLAG_TBE))
        ;
    return ch;
}
