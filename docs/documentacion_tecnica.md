# HabitPet: mascota virtual "Loti" en FPGA DE10-Lite

**Plataforma:** Terasic DE10-Lite, Intel MAX 10 **10M50DAF484C7G**, reloj de 50 MHz
**Lenguaje:** Verilog-2001/2005 sintetizable, de un solo reloj, con señales de habilitación
**Herramientas:** Active-HDL Student Edition (simulación) y Quartus Prime Lite 21.1.1 (síntesis)
**Pantalla:** el ESP32 recibe tramas por UART a 115200 baud, 8N1, y solo dibuja a Loti en la TFT

Toda la lógica de la mascota (hábitos, porcentaje, racha, ánimo y crecimiento) se ejecuta en la FPGA.

---

## 1. Estructura de carpetas

```
HabitPet/
├── rtl/        12 módulos sintetizables
├── tb/         12 testbenches autoverificables (imprimen PASS/FAIL)
├── sim/        sesiones de simulación de Active-HDL (.asdb y .awc)
├── quartus/    HabitPet.qpf, HabitPet.qsf (pines), HabitPet.sdc (timing)
├── esp32/      programa de la pantalla
└── docs/       reporte, manual de usuario, evidencias y este documento
```

## 2. Jerarquía de módulos

```
HabitPet (tarjeta: pines, displays de 7 segmentos, LEDs)
└── habitpet_top (núcleo)
    ├── debounce x5          (4 hábitos + KEY1)
    ├── clk_tick x3          (segundo del RTC, latido de 1 Hz, tramas a 10/s)
    ├── rtc
    ├── sleep_scheduler
    ├── habit_sched x4       (agua, pausa, pantalla, dormir)
    ├── habit_tracker        (contadores, divisor secuencial, racha)
    ├── mood_fsm
    ├── growth_fsm
    └── habitpet_uart
        └── uart_tx
```

## 3. Modos de operación (parámetro `MODO`)

| MODO | Nombre | 1 s del RTC dura | Un día dura | Uso |
|---|---|---|---|---|
| 0 | REAL | 1 s | 24 h | funcionamiento normal |
| 1 | DEMO | 1 s (velocidad real) | 24 h, o minutos con avance rápido | presentación: los mismos tiempos del modo real pero en segundos (pantalla cada 20 s, agua cada 30 s, pausa cada 60 s; ventanas de 5, 10 y 15 s; dormir 30 s). Avance rápido con SW8 arriba y SW7 abajo (1 min cada 0.1 s) |
| 2 | SIM | 1 ciclo de reloj | 86 400 ciclos (1.728 ms) | solo simulación |

En Quartus el modo se cambia en `HabitPet.qsf` con `set_parameter -name MODO 1`. El latido (LEDR9), el antirrebote (20 ms) y la UART (115200) funcionan en tiempo real en los modos 0 y 1.

## 4. Reglas de HabitPet implementadas

| Hábito | Periodo | Vencimiento | Pulsador | LED |
|---|---|---|---|---|
| Agua | cada 30 min | 10 min | BTN_HAB_N[0] (GPIO0) | LEDR0 |
| Pausa activa | cada 60 min | 15 min | BTN_HAB_N[1] (GPIO1) | LEDR1 |
| Descanso de pantalla | cada 20 min | 5 min | BTN_HAB_N[2] (GPIO2) | LEDR2 |
| Dormir | a la hora de dormir | 30 min | BTN_HAB_N[3] (GPIO3) | LEDR3 |

- **Hora de dormir** = (hora de despertar + 24 − duración) mod 24. Ejemplo: despertar a las 7 con 8 h de sueño → dormir a las 23.
- Los recordatorios periódicos solo existen mientras Loti está despierta. Al dormir se limpian sin penalización.
- **El día va de despertar a despertar.** A la hora de despertar se cierra el día y se calcula `pct = floor(hechos·100 / (hechos+fallos))` con un divisor secuencial de 15 ciclos (no se usa `/` combinacional).
- **Día exitoso:** pct ≥ 75 %. La racha sube en 1 o vuelve a 0.
- **Ánimo** (SAD ↔ TIRED ↔ NORMAL ↔ HAPPY, inicio NORMAL): sube un nivel con pct ≥ 75 %, baja un nivel con pct ≤ 25 % y se mantiene en los demás casos.
- **Crecimiento** (EGG → BABY → YOUNG → ADULT): se alcanza con rachas de 3, 7 y 14 días y no hay regresión.
- Con despertar a las 7:00 y dormir a las 23:00 hay **94 recordatorios por día**: 31 de agua, 15 de pausa, 47 de pantalla y 1 de dormir.
- El LED del hábito queda **fijo** mientras el recordatorio está pendiente y **parpadea** en sus 2 últimos minutos.

## 5. Interfaz con el usuario en la DE10-Lite

| Control | Función |
|---|---|
| KEY0 | Reset general |
| KEY1 | Ajuste de hora (con SW7 = 1) |
| SW[3:0] | Hora de despertar (0–15 h) |
| SW[6:4] | Duración del sueño = 5 + valor (5–12 h) |
| SW7 | 1 = modo ajuste (el reloj se detiene) |
| SW8 | En ajuste: 0 → KEY1 suma 1 h; 1 → KEY1 suma 10 min |
| SW9 | Vista de displays: 0 = `HH.MM.SS`; 1 = `PPP E RR` (% de ayer, etapa, racha) |
| LEDR[3:0] | Recordatorios de agua, pausa, pantalla y dormir |
| LEDR[5:4] | Ánimo: 00 SAD, 01 TIRED, 10 NORMAL, 11 HAPPY |
| LEDR[7:6] | Etapa: 00 EGG, 01 BABY, 10 YOUNG, 11 ADULT |
| LEDR8 | Despierto |
| **LEDR9** | **Latido de 1 Hz: indicador visible de que el sistema funciona** |

Tras el reset el RTC arranca a las 07:00:00. Para ajustar la hora: SW7 = 1, se pulsa KEY1 (horas con SW8 = 0, decenas de minutos con SW8 = 1) y después SW7 = 0.

## 6. Conexiones físicas

### 6.1 Pulsadores de hábitos (conector GPIO JP1, 2×20)

| Señal | Pin FPGA | Pin JP1 | Hábito |
|---|---|---|---|
| BTN_HAB_N[0] | PIN_V10 (GPIO[0]) | 1 | Agua |
| BTN_HAB_N[1] | PIN_W10 (GPIO[1]) | 2 | Pausa activa |
| BTN_HAB_N[2] | PIN_V9 (GPIO[2]) | 3 | Pantalla |
| BTN_HAB_N[3] | PIN_W9 (GPIO[3]) | 4 | Dormir |
| GND | — | 12 o 30 | Común de los pulsadores |
| 3.3 V | — | 29 | Para las resistencias pull-up |

Cada pulsador va entre el pin GPIO y GND, con una **resistencia de 10 kΩ de pull-up a 3.3 V** (pin 29). El `.qsf` también activa el pull-up débil interno, pero conviene la resistencia externa. **No conectar 5 V (pin 11) a los GPIO.**

### 6.2 Enlace UART FPGA → ESP32

| DE10-Lite | | ESP32 (DevKit) |
|---|---|---|
| UART_TXD = ARDUINO_IO[1] (PIN_AB6, header Arduino "D1/TX") | → | GPIO35 (`Serial2`, sólo entrada; GPIO16 lo usa el shield TFT) |
| GND del header Arduino | — | GND |

Ambos trabajan con 3.3 V LVTTL, así que la conexión es directa, sin adaptador de nivel. El ESP32 no transmite hacia la FPGA. La alimentación del ESP32 va por su USB. Es obligatorio unir las tierras.

### 6.3 Pines de la tarjeta (resumen; la lista completa está en `HabitPet.qsf`)

- Reloj: MAX10_CLK1_50 = PIN_P11
- KEY0 = B8, KEY1 = A7 (3.3 V Schmitt trigger)
- SW0..9 = C10, C11, D12, C12, A12, B12, A13, A14, B14, F15
- LEDR0..9 = A8, A9, A10, B10, D13, C13, E14, D14, A11, B11
- HEX0..HEX5: ver `.qsf` (8 pines cada uno, activos en bajo, bit 7 = punto)

> Los pines provienen del manual de usuario de la DE10-Lite. Antes de programar, verifícalos con el DE10-Lite System Builder o con el manual de la revisión de tu tarjeta.

## 7. Protocolo UART (trama de 26 bytes, 10 tramas por segundo)

| Byte | Contenido |
|---|---|
| 0 | `0xA5` inicio de trama |
| 1, 2, 3 | hora, minuto, segundo |
| 4 | `[1:0]` ánimo, `[3:2]` etapa, `[4]` despierto, `[5]` ayer exitoso |
| 5 | pendientes: `[0]` agua, `[1]` pausa, `[2]` pantalla, `[3]` dormir |
| 6 | % del último día (0–100) |
| 7 | racha de días exitosos |
| 8, 9 | hábitos cumplidos / no cumplidos hoy (total) |
| 10, 11 | hora de despertar, hora de dormir |
| 12–15 | cumplidos hoy por hábito (agua, pausa, pantalla, dormir) |
| 16–19 | no cumplidos hoy por hábito |
| 20–23 | minutos restantes de cada recordatorio (0 = ninguno) |
| 24 | checksum = XOR de los bytes 1..23 |
| 25 | `0x5A` fin de trama |

El ESP32 debe sincronizarse con `0xA5`, leer 25 bytes más, validar el checksum y el `0x5A`, y solo entonces redibujar.

## 8. Restricciones de temporización (`HabitPet.sdc`)

- `create_clock` de 20 ns sobre MAX10_CLK1_50 y `derive_clock_uncertainty`.
- `set_false_path` en las entradas humanas (KEY, SW, BTN), porque todas pasan por sincronizadores de 2 FF.
- `set_false_path` en las salidas lentas (LEDR, HEX y UART_TXD, que dura 8.68 µs por bit).

Decisiones de diseño para cerrar timing a 50 MHz:
- Un único reloj; los ticks son habilitaciones de un ciclo.
- La división del porcentaje es secuencial (1 bit por ciclo).
- ×100 se hace con desplazamientos.
- La trama UART usa un registro de desplazamiento en lugar de un multiplexor de 26 entradas.
- El BCD y los 7 segmentos están segmentados en 2 etapas de registros.
- Las comparaciones son de 5 a 10 bits.

Después de compilar, revisa en *Timing Analyzer → Slow 1200mV 85C Model → Fmax Summary* que Fmax sea mayor que 50 MHz y que el setup slack sea positivo.

## 9. Plan de verificación (un módulo a la vez, en este orden)

En Active-HDL, agrega al diseño el módulo, sus dependencias y su testbench; compílalos, elige el testbench como unidad superior, agrega las señales de la tabla al visor de formas de onda y ejecuta la simulación. No avances al siguiente módulo hasta ver **`RESULTADO tb_xxx: PASS`** en la consola. Las sesiones de simulación con sus formas de onda están guardadas en `sim/`.

| # | Módulo | Señales a observar | Tiempo de sim. | Resultado esperado |
|---|---|---|---|---|
| 1 | clk_tick | clk, rst, en, tick5, tick1 | ~6 µs | Intervalos de 5 ciclos exactos, ningún tick con en=0, tick de 1 ciclo |
| 2 | debounce | btn_n, dut.s1, dut.cnt, nivel, pulso | ~8 µs | Glitch: 0 pulsos; pulsación con rebotes: 1; liberación: 0; segunda pulsación: 2 |
| 3 | rtc | tick, adj, hora, minuto, segundo, tm | ~1.8 ms | 1440 tick_min por día, vuelta a 07:00:00, ajuste a 03:13, medianoche a 00:10:00 |
| 4 | sleep_scheduler | hora, minuto, tmin, despierto, trig_dormir, fin_dia | ~0.95 ms | 8 configuraciones: dormir correcto, 1 trig y 1 fin_dia por día, (24−dur)·60 min despierto |
| 5 | habit_sched | tmin, pendA/B, restA/B, hechoA/B, falloA/B | ~3 µs | A: 2 hechos y 1 fallo; B: 2 hechos y 2 fallos; botón gana al vencimiento |
| 6 | habit_tracker | hecho_p, fallo_p, fin_dia, dut.estado, dut.dvd, pct_ayer, racha | ~40 µs | pct 75, 25, 0, 66, 100, 100, 74, 75, 100; rachas 1, 0, 0, 0, 1, 2, 0, 1, 2 |
| 7 | mood_fsm | eval_p, pct, animo, cambio | ~2 µs | 13 evaluaciones correctas y 8 pulsos de cambio |
| 8 | growth_fsm | eval_p, racha, etapa, evoluciono | ~4 µs | EGG→BABY(3)→YOUNG(7)→ADULT(14), sin regresión, 6 pulsos de evolución |
| 9 | uart_tx | ini, dato, tx, ocupado, fin | ~0.15 ms | 6 bytes recuperados, bits de 8 ciclos; modo real con 434 ciclos por bit |
| 10 | habitpet_uart | enviar, tx, ocupado, trama_fin, dut.idx, dut.chk | ~90 µs | 2 tramas de 26 bytes idénticas a las esperadas; la foto funciona; pulsos extra ignorados |
| 11 | habitpet_top | hora, pendientes, btn_n, led_habito, eval_dia, pct_ayer, racha, animo, etapa, uart_txd | ~12.2 ms | 7 días: 100/0/34/100/100/100/0 %, ánimo H-N-N-H-H-H-N, BABY el día 6 y se conserva, más de 100 tramas válidas |
| 12 | HabitPet | HEX0..HEX5, LEDR, UART_TXD | ~0.3 ms | Displays "07 00 00" → "08 00 00" → "08 10 00" → "  0 E 00"; LEDs; latido; UART activa |


## 10. Compilación en Quartus

1. Abre `quartus/HabitPet.qpf` (el `.qsf` ya contiene dispositivo, archivos, pines y SDC).
2. Elige `MODO` en el `.qsf` (0 = real, 1 = demo).
3. Ejecuta *Processing → Start Compilation*.
4. Revisa la Fmax en el Timing Analyzer.
5. En *Tools → Programmer*, con USB-Blaster, carga `output_files/HabitPet.sof`.
6. Comprueba que LEDR9 parpadea a 1 Hz y que el reloj aparece en los displays.
