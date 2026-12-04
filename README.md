<div align="center">

# 🌱 HabitPet

### Mascota virtual para la formación de hábitos saludables implementada en una FPGA Intel MAX 10

<img src="docs/evidencias/HabitPet_todas.png" alt="Pantalla de HabitPet con Loti en distintos estados" width="620">

<br>

![FPGA](https://img.shields.io/badge/FPGA-Intel%20MAX%2010-0071C5)
![Tarjeta](https://img.shields.io/badge/Tarjeta-DE10--Lite-555555)
![Verilog](https://img.shields.io/badge/HDL-Verilog%202005-8A2BE2)
![Pruebas](https://img.shields.io/badge/testbenches-12%2F12%20PASS-2EA44F)
![Recursos](https://img.shields.io/badge/elementos%20l%C3%B3gicos-3%25-F39C12)

**Proyecto final de Sistemas Embebidos — Universidad de las Américas Puebla (UDLAP)**<br>
Dr. Gerardo Díaz

Anellisse Herrera Maldonado · Abril Morales Huerta · José Manuel Daniel Morales

[📄 Reporte (PDF)](docs/reporte/HabitPet_Reporte.pdf) ·
[📘 Manual de usuario](docs/manual/HabitPet_Manual_de_Usuario.pdf) ·
[🎥 Video de demostración](https://youtu.be/XXXXXXXXXXX)

</div>

---

## 📑 Contenido

1. [Resumen](#-resumen)
2. [Planteamiento del problema](#-planteamiento-del-problema)
3. [Objetivos](#-objetivos)
4. [¿Cómo funciona?](#-cómo-funciona)
5. [Arquitectura del sistema](#-arquitectura-del-sistema)
6. [Módulos en Verilog](#-módulos-en-verilog)
7. [Máquinas de estados](#-máquinas-de-estados)
8. [Protocolo FPGA–ESP32](#-protocolo-fpgaesp32)
9. [Resultados](#-resultados)
10. [Uso en la tarjeta](#-uso-en-la-tarjeta)
11. [Cómo reproducir el proyecto](#-cómo-reproducir-el-proyecto)
12. [Estructura del repositorio](#-estructura-del-repositorio)
13. [Limitaciones y trabajo futuro](#-limitaciones-y-trabajo-futuro)
14. [Referencias](#-referencias)

---

## 📝 Resumen

**HabitPet** es un sistema embebido que fomenta hábitos saludables a través de **Loti**, una mascota virtual cuyo **ánimo** y **crecimiento** dependen del cumplimiento de cuatro hábitos: **hidratación, pausas activas, descanso visual y sueño**.

Toda la lógica del sistema (reloj, recordatorios, evaluación diaria y máquinas de estados) se implementó en **Verilog** sobre una **FPGA Intel MAX 10** (tarjeta DE10-Lite) a 50 MHz. Un **ESP32**, conectado por UART, se encarga únicamente de animar a Loti en una pantalla TFT.

Los 12 módulos del diseño se verificaron con testbenches en **Active-HDL**, incluida una simulación de siete días de uso. La implementación ocupa solo el **3 %** de los elementos lógicos y funcionó correctamente en hardware en modo demostración.

---

## 🎯 Planteamiento del problema

Conocer las recomendaciones de salud no es suficiente: lo difícil es sostenerlas como hábitos. Formar un hábito toma en promedio **66 días** [[5]](#-referencias), y durante ese tiempo la persona necesita recordatorios y motivación.

Las mascotas virtuales y la gamificación han mostrado efectos positivos en conductas de salud [[6]](#-referencias)[[7]](#-referencias), pero casi todas las soluciones dependen de un teléfono o un reloj inteligente, y suelen enfocarse en un solo hábito.

> **Nuestra propuesta:** un dispositivo dedicado, con una mascota que reacciona a **cuatro hábitos a la vez**, y con toda su lógica ejecutada en hardware digital, de forma paralela y determinista.

---

## ✅ Objetivos

**Objetivo general.** Diseñar, implementar y verificar sobre una FPGA Intel MAX 10 un sistema embebido que fomente cuatro hábitos saludables mediante una mascota virtual cuyo ánimo y crecimiento dependan de su cumplimiento diario, con toda la lógica del sistema ejecutada en la FPGA.

**Objetivos específicos.**

- [x] Reloj de tiempo real y planificador de sueño que calcule la hora de dormir.
- [x] Recordatorios independientes para cada hábito, con confirmación por pulsador e indicador LED.
- [x] Porcentaje de cumplimiento diario sin divisores combinacionales, y racha de días exitosos.
- [x] Dos máquinas de estados independientes: **ánimo** (reversible) y **crecimiento** (sin retroceso).
- [x] Verificación de cada módulo con simulaciones automáticas y validación en la DE10-Lite.
- [x] Transmisión del estado a un ESP32 por UART (115 200 baud, 8N1) para dibujar a Loti.

---

## 💡 ¿Cómo funciona?

| Hábito | Recordatorio | Plazo para confirmar | Pulsador | LED |
|:---|:---|:---:|:---:|:---:|
| 💧 Agua | Cada 30 min | 10 min | GPIO0 | `LEDR0` |
| 🧘 Pausa activa | Cada 60 min | 15 min | GPIO1 | `LEDR1` |
| 👀 Descanso visual | Cada 20 min | 5 min | GPIO2 | `LEDR2` |
| 😴 Dormir | A la hora de dormir | 30 min | GPIO3 | `LEDR3` |

1. Cuando llega un recordatorio, se enciende el LED del hábito y Loti lo anuncia en la pantalla.
2. El usuario confirma con el pulsador. Si se acaba el plazo, el hábito cuenta como no cumplido.
3. Al llegar la hora de despertar, la FPGA evalúa el día:

$$p = \left\lfloor \frac{100\,H}{H+F} \right\rfloor$$

donde $H$ son los hábitos cumplidos y $F$ los no cumplidos. Un día es **exitoso** si $p \geq 75$.

| Porcentaje del día | Ánimo de Loti | | Racha | Etapa de Loti |
|:---:|:---|---|:---:|:---|
| ≥ 75 % | Sube un nivel ⬆️ | | 0 | 🥚 Huevo |
| 26–74 % | Se mantiene ➡️ | | 3 días | 🐣 Bebé |
| ≤ 25 % | Baja un nivel ⬇️ | | 7 días | 🌿 Joven |
| | | | 14 días | 🌸 Adulto |

> 💚 **El crecimiento nunca retrocede.** Un mal día entristece a Loti, pero no le quita lo que ya creció.

---

## 🏗️ Arquitectura del sistema

Toda la lógica vive en la FPGA. El ESP32 **solo dibuja**: si se desconecta, la FPGA sigue funcionando y muestra el estado en sus LEDs y displays.

```mermaid
flowchart TB
    subgraph FPGA["FPGA Intel MAX 10 (DE10-Lite)"]
        direction TB
        CLK["clk_tick<br/>base de tiempo"] -->|1 Hz| RTC["rtc<br/>hora actual"]
        RTC -->|hora| SLEEP["sleep_scheduler<br/>horario de sueño"]
        RTC -->|hora| SCHED["habit_sched ×4<br/>recordatorios"]
        DB["debounce<br/>pulsadores"] -->|pulsos| SCHED
        SLEEP -->|sueño / vigilia| SCHED
        SCHED -->|cumplido / perdido| TRK["habit_tracker<br/>evaluación diaria"]
        SLEEP -->|fin del día| TRK
        TRK -->|evaluación| MOOD["mood_fsm<br/>ánimo"]
        TRK -->|racha| GROW["growth_fsm<br/>crecimiento"]
        MOOD --> UART["habitpet_uart<br/>trama UART"]
        GROW --> UART
        TRK -->|% y racha| UART
    end
    BTN(["4 pulsadores"]) --> DB
    UART -->|"UART 115 200 baud"| ESP(["ESP32 + pantalla TFT"])
```

### Reparto de funciones

| Función | FPGA | ESP32 |
|:---|:---:|:---:|
| Sincronización y antirrebote de entradas | ✅ | |
| Reloj de tiempo real y horario de sueño | ✅ | |
| Recordatorios, ventanas de vencimiento y confirmación (×4) | ✅ | |
| Conteo, porcentaje diario (división) y racha | ✅ | |
| Máquinas de estados de ánimo y crecimiento | ✅ | |
| Indicadores locales (10 LEDs, 6 displays) | ✅ | |
| Trama, suma de verificación y transmisión UART | ✅ | |
| Recepción, validación de trama y dibujo en la TFT | | ✅ |

### Principios de diseño

- **Un solo reloj de 50 MHz.** No se generan relojes divididos: `clk_tick` produce pulsos de habilitación de un ciclo.
- **Entradas seguras.** Sincronizadores de dos flip-flops y antirrebote de 20 ms.
- **Sin operaciones costosas.** El 100·H se calcula con desplazamientos (64H + 32H + 4H) y la división con un divisor restaurador secuencial.
- **Parámetros configurables.** Periodos, ventanas, umbrales y modo de operación son parámetros de Verilog.

---

## 🧩 Módulos en Verilog

| Módulo | Función |
|:---|:---|
| [`clk_tick`](rtl/clk_tick.v) | Genera pulsos de habilitación a partir del reloj de 50 MHz |
| [`debounce`](rtl/debounce.v) | Sincroniza las entradas y elimina los rebotes (20 ms) |
| [`rtc`](rtl/rtc.v) | Reloj de tiempo real HH:MM:SS con ajuste manual |
| [`sleep_scheduler`](rtl/sleep_scheduler.v) | Calcula la hora de dormir y genera `despierto`, `trig_dormir` y `fin_dia` |
| [`habit_sched`](rtl/habit_sched.v) | Programador genérico de un hábito (se instancia 4 veces) |
| [`habit_tracker`](rtl/habit_tracker.v) | Contadores, porcentaje diario con divisor secuencial y racha |
| [`mood_fsm`](rtl/mood_fsm.v) | Máquina de estados de ánimo |
| [`growth_fsm`](rtl/growth_fsm.v) | Máquina de estados de crecimiento |
| [`uart_tx`](rtl/uart_tx.v) | Transmisor UART 8N1 a 115 200 baud |
| [`habitpet_uart`](rtl/habitpet_uart.v) | Arma la trama de 26 bytes y coordina su envío |
| [`habitpet_top`](rtl/habitpet_top.v) | Núcleo: integra todos los módulos |
| [`HabitPet`](rtl/HabitPet.v) | Entidad superior en Quartus: pines, displays y LEDs |

---

## 🔄 Máquinas de estados

Ambas son de tipo **Moore**, están escritas con el estilo de **dos bloques** [[8]](#-referencias) y solo cambian con el pulso `eval_p`, una vez al día.

<table>
<tr>
<td width="50%" valign="top">

**Ánimo (`mood_fsm`)**: reversible

```mermaid
stateDiagram-v2
    direction LR
    [*] --> NORMAL
    SAD --> TIRED: p ≥ 75
    TIRED --> NORMAL: p ≥ 75
    NORMAL --> HAPPY: p ≥ 75
    HAPPY --> NORMAL: p ≤ 25
    NORMAL --> TIRED: p ≤ 25
    TIRED --> SAD: p ≤ 25
```

</td>
<td width="50%" valign="top">

**Crecimiento (`growth_fsm`)**: monotónica

```mermaid
stateDiagram-v2
    direction LR
    [*] --> EGG
    EGG --> BABY: racha ≥ 3
    BABY --> YOUNG: racha ≥ 7
    YOUNG --> ADULT: racha ≥ 14
```

</td>
</tr>
</table>

---

## 📡 Protocolo FPGA–ESP32

La FPGA envía **10 tramas por segundo** de **26 bytes** cada una:

| Byte | Contenido |
|:---:|:---|
| 0 | `0xA5`: inicio de trama |
| 1–3 | Hora, minuto y segundo |
| 4 | Ánimo [1:0], etapa [3:2], despierto [4], día anterior exitoso [5] |
| 5 | Recordatorios pendientes [3:0] |
| 6–7 | Porcentaje del último día y racha |
| 8–9 | Hábitos cumplidos y no cumplidos hoy |
| 10–11 | Hora de despertar y hora de dormir |
| 12–19 | Cumplidos y no cumplidos por hábito |
| 20–23 | Minutos restantes de cada recordatorio |
| 24 | Suma de verificación: XOR de los bytes 1 a 23 |
| 25 | `0x5A`: fin de trama |

El ESP32 solo acepta una trama si el XOR y el byte final coinciden. Si no recibe tramas válidas durante 1.5 s, muestra **"SIN SEÑAL"**.

---

## 📊 Resultados

### Simulación

Los **12 testbenches** son autoverificables: comparan las salidas con los valores esperados e imprimen `PASS` o `FAIL`.

| Testbench | Qué verifica | Resultado |
|:---|:---|:---:|
| `tb_clk_tick` | Pulso cada DIV ciclos, ancho de 1 ciclo | ✅ PASS |
| `tb_debounce` | Glitch: 0 pulsos; rebotes: 1 pulso | ✅ PASS |
| `tb_rtc` | 1 440 `tick_min` por día, ajuste, medianoche | ✅ PASS |
| `tb_sleep_scheduler` | 8 horarios distintos | ✅ PASS |
| `tb_habit_sched` | 18 verificaciones, prioridad del botón | ✅ PASS |
| `tb_habit_tracker` | 9 días, límites de 74 % y 75 %, saturación | ✅ PASS |
| `tb_mood_fsm` | 13 evaluaciones, 8 cambios de ánimo | ✅ PASS |
| `tb_growth_fsm` | EGG → BABY → YOUNG → ADULT sin retroceso | ✅ PASS |
| `tb_uart_tx` | 6 bytes, 434 ciclos por bit | ✅ PASS |
| `tb_habitpet_uart` | 2 tramas de 26 bytes, captura coherente | ✅ PASS |
| `tb_habitpet_top` | **7 días completos** con usuario automático | ✅ PASS |
| `tb_HabitPet` | Displays, LEDs y UART a nivel de tarjeta | ✅ PASS |

**Simulación de siete días** (`tb_habitpet_top`, 94 recordatorios por día):

| Día | Hábitos confirmados | H | F | p (%) | Racha | Ánimo | Etapa |
|:---:|:---|:---:|:---:|:---:|:---:|:---:|:---:|
| 1 | Todos | 94 | 0 | 100 | 1 | HAPPY | EGG |
| 2 | Ninguno | 0 | 94 | 0 | 0 | NORMAL | EGG |
| 3 | Agua y dormir | 32 | 62 | 34 | 0 | NORMAL | EGG |
| 4 | Todos | 94 | 0 | 100 | 1 | HAPPY | EGG |
| 5 | Todos | 94 | 0 | 100 | 2 | HAPPY | EGG |
| 6 | Todos | 94 | 0 | 100 | 3 | HAPPY | **BABY** |
| 7 | Ninguno | 0 | 94 | 0 | 0 | NORMAL | **BABY** |

El receptor UART del testbench validó **120 de 120 tramas** sin errores.

<details>
<summary><b>🔍 Ver formas de onda</b></summary>
<br>

**Simulación de siete días** (`tb_habitpet_top`)
<img src="docs/evidencias/sim_top_ondas.png" alt="Formas de onda de la simulación de siete días" width="100%">

**Evaluación diaria** (`tb_habit_tracker`)
<img src="docs/evidencias/sim_tracker.png" alt="Formas de onda de habit_tracker" width="100%">

</details>

### Implementación en Quartus

| Recurso | Usado | Porcentaje |
|:---|:---:|:---:|
| Elementos lógicos | 1 343 / 49 760 | **3 %** |
| Registros | 807 | — |
| Pines | 76 / 360 | 21 % |
| Avisos críticos | 0 | — |

<details>
<summary><b>🔍 Ver resumen de compilación</b></summary>
<br>
<img src="docs/evidencias/quartus_compilacion.png" alt="Resumen de compilación en Quartus" width="100%">
</details>

### Prototipo físico

<div align="center">
<img src="docs/evidencias/hw_tarjeta_proto.jpg" alt="DE10-Lite conectada a la protoboard" height="220">
<img src="docs/evidencias/hw_protoboard.jpg" alt="Pulsadores de hábitos" height="220">
<img src="docs/evidencias/hw_tft_shield.jpg" alt="Shield TFT" height="220">
</div>

El sistema se probó en la DE10-Lite en modo demostración: recordatorios, confirmaciones, vencimientos, recordatorios simultáneos, avance rápido hasta la noche, cierre del día y paso de Loti a la etapa de bebé.

🎥 **[Ver el video de demostración](https://youtu.be/XXXXXXXXXXX)**

---

## 🎮 Uso en la tarjeta

| Control | Función |
|:---|:---|
| `KEY0` | Reinicia todo; el reloj arranca a las 07:00:00 |
| `SW3`–`SW0` | Hora de despertar (0–15 h) |
| `SW6`–`SW4` | Horas de sueño (5 + valor, de 5 a 12 h) |
| `SW7` + `KEY1` | Ajustar la hora (`SW8`: +1 h o +10 min) |
| `SW8` (con `SW7` abajo) | Avance rápido, solo en modo demostración |
| `SW9` | Displays: hora / estadísticas (% de ayer, etapa y racha) |

| LED | Significado |
|:---|:---|
| `LEDR0`–`LEDR3` | Recordatorio pendiente (fijo) o urgente (parpadeo) |
| `LEDR5`–`LEDR4` | Ánimo: 00 triste, 01 cansado, 10 normal, 11 feliz |
| `LEDR7`–`LEDR6` | Etapa: 00 huevo, 01 bebé, 10 joven, 11 adulto |
| `LEDR8` | Loti despierta |
| `LEDR9` | Latido: parpadea a 1 Hz si el sistema funciona |

> 💡 **Horario de ejemplo:** `SW0`, `SW1`, `SW2`, `SW4` y `SW5` arriba → despertar a las 7:00 y dormir a las 23:00.

El [manual de usuario](docs/manual/HabitPet_Manual_de_Usuario.pdf) explica cada control con detalle, incluye una guía de demostración y una sección de solución de problemas.

---

## 🛠️ Cómo reproducir el proyecto

<details open>
<summary><b>1. Simulación en Active-HDL</b></summary>
<br>

1. Crea un diseño nuevo en Active-HDL y agrega los módulos de `rtl/` y el testbench que quieras probar de `tb/`.
2. Compila los archivos y elige el testbench como unidad superior.
3. Ejecuta la simulación y agrega las señales de interés al visor de formas de onda.
4. La consola debe mostrar `RESULTADO: PASS`.

Las formas de onda de nuestras simulaciones están en `sim/`: cada archivo `.asdb` guarda los resultados de un testbench, y su `.awc` correspondiente, la vista del visor de formas de onda. Se pueden abrir directamente en Active-HDL. El registro completo de la consola está en [`docs/evidencias/log_simulaciones_active_hdl.txt`](docs/evidencias/log_simulaciones_active_hdl.txt).

</details>

<details open>
<summary><b>2. Síntesis y programación en Quartus Prime Lite</b></summary>
<br>

1. Abre `quartus/HabitPet.qpf`. La entidad superior es `HabitPet` y el dispositivo, `10M50DAF484C7G`. El proyecto ya incluye los pines y el archivo de restricciones.
2. Elige el modo en `rtl/HabitPet.v` con `parameter integer MODO`: `0` = real, `1` = demostración.
3. Ejecuta **Processing → Start Compilation**.
4. En **Tools → Programmer**, selecciona *USB-Blaster* y carga el archivo `.sof` de `output_files/`.

> ⚠️ El modo `2` es solo para simulación; no lo programes en la tarjeta.

</details>

<details open>
<summary><b>3. Programa del ESP32</b></summary>
<br>

1. En Arduino IDE 2, instala la placa **esp32 by Espressif Systems** y las librerías **MCUFRIEND_kbv** y **Adafruit GFX Library**.
2. Si la compilación falla con `'GPIO' was not declared`, agrega al inicio de `MCUFRIEND_kbv/utility/mcufriend_shield.h`:
   ```cpp
   #if defined(ESP32)
   #include "soc/gpio_struct.h"
   #endif
   ```
3. Abre `esp32/HabitPet_ESP32/HabitPet_ESP32.ino`, elige **ESP32 Dev Module** y sube el programa.

Las conexiones del shield están en [`esp32/LEEME_ESP32.md`](esp32/LEEME_ESP32.md).

</details>

<details open>
<summary><b>4. Conexiones físicas</b></summary>
<br>

| DE10-Lite | Destino |
|:---|:---|
| GPIO0–GPIO3 (JP1, pines 1–4) | Pulsadores de agua, pausa, pantalla y dormir (la otra pata a GND) |
| JP1 pin 12 | GND común de los pulsadores (**no usar el pin 11: entrega 5 V**) |
| Arduino IO1 (`PIN_AB6`) | GPIO35 del ESP32 (recepción UART) |
| GND (conector Arduino) | GND del ESP32 (**obligatorio**) |

</details>

---

## 📁 Estructura del repositorio

```
HabitPet/
├── rtl/         12 módulos en Verilog (entidad superior: HabitPet.v)
├── tb/          12 testbenches autoverificables (PASS / FAIL)
├── sim/         sesiones de simulación de Active-HDL (formas de onda .asdb y vistas .awc)
├── quartus/     proyecto (.qpf/.qsf), pines (.tcl) y restricciones (.sdc)
├── esp32/       programa de la pantalla e instrucciones de instalación
└── docs/
    ├── reporte/     reporte final (LaTeX y PDF)
    ├── manual/      manual de usuario (LaTeX y PDF)
    ├── evidencias/  capturas de simulación, Quartus, fotografías y log de Active-HDL
    └── documentacion_tecnica.md   detalles técnicos del diseño
```

---

## 🚧 Limitaciones y trabajo futuro

| Limitación actual | Trabajo futuro |
|:---|:---|
| La confirmación es declarativa: el sistema confía en el usuario | Sensores: celda de carga para el agua, acelerómetro para la pausa activa |
| El estado se pierde al apagar la tarjeta | Guardar racha, ánimo y etapa en la memoria flash (UFM) de la MAX 10 y agregar un RTC con batería |
| La hora se ajusta solo con interruptores | Configuración por Wi-Fi desde el ESP32 e historial de cumplimiento |
| No se ha evaluado el efecto real en los hábitos | Estudio con usuarios frente a un grupo de control |

---

## 📚 Referencias

1. F. C. Bull *et al.*, "World Health Organization 2020 guidelines on physical activity and sedentary behaviour," *Br. J. Sports Med.*, vol. 54, no. 24, pp. 1451–1462, 2020.
2. A. L. Sheppard y J. S. Wolffsohn, "Digital eye strain: prevalence, measurement and amelioration," *BMJ Open Ophthalmol.*, vol. 3, no. 1, e000146, 2018.
3. N. F. Watson *et al.*, "Recommended amount of sleep for a healthy adult," *Sleep*, vol. 38, no. 6, pp. 843–844, 2015.
4. B. M. Popkin, K. E. D'Anci e I. H. Rosenberg, "Water, hydration, and health," *Nutr. Rev.*, vol. 68, no. 8, pp. 439–458, 2010.
5. P. Lally *et al.*, "How are habits formed: Modelling habit formation in the real world," *Eur. J. Soc. Psychol.*, vol. 40, no. 6, pp. 998–1009, 2010.
6. D. Johnson *et al.*, "Gamification for health and wellbeing: A systematic review of the literature," *Internet Interv.*, vol. 6, pp. 89–106, 2016.
7. J. J. Lin *et al.*, "Fish'n'Steps: Encouraging physical activity with an interactive computer game," en *UbiComp 2006*, LNCS 4206, pp. 261–278, 2006.

8. C. E. Cummings, "The fundamentals of efficient synthesizable finite state machine design using NC-Verilog and BuildGates," en *Proc. International Cadence User Group Conference*, 2002.

La lista completa de referencias está en el [reporte](docs/reporte/HabitPet_Reporte.pdf).

---

<div align="center">

Hecho con 💚 por el equipo HabitPet · UDLAP · 2026

</div>
