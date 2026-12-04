#==============================================================================
# HabitPet.sdc - Restricciones de temporizacion (TimeQuest / Timing Analyzer)
# Un solo reloj: MAX10_CLK1_50 = 50 MHz (periodo 20 ns)
#==============================================================================
create_clock -name CLK50 -period 20.000 [get_ports {MAX10_CLK1_50}]
derive_clock_uncertainty

# Entradas humanas asincronas: pasan por sincronizadores de 2 FF y antirrebote,
# por lo que no tienen relacion de tiempo con el reloj.
set_false_path -from [get_ports {KEY[*]}]
set_false_path -from [get_ports {SW[*]}]
set_false_path -from [get_ports {BTN_HAB_N[*]}]

# Salidas lentas (LEDs, displays) y UART (8.68 us por bit): sin requisito
# de tiempo de salida respecto al reloj.
set_false_path -to [get_ports {LEDR[*]}]
set_false_path -to [get_ports {HEX0[*] HEX1[*] HEX2[*] HEX3[*] HEX4[*] HEX5[*]}]
set_false_path -to [get_ports {UART_TXD}]
