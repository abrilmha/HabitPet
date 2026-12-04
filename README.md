<div align="center">

<img src="docs/evidencias/banner.svg" alt="HabitPet: mascota virtual para la formación de hábitos saludables implementada en una FPGA Intel MAX 10" width="100%">

<br><br>

![FPGA](https://img.shields.io/badge/FPGA-Intel%20MAX%2010-0071C5?style=flat-square) 
![Tarjeta](https://img.shields.io/badge/Tarjeta-Terasic%20DE10--Lite-34495E?style=flat-square)
![HDL](https://img.shields.io/badge/HDL-Verilog%20IEEE%201364--2005-6F42C1?style=flat-square)
![Verificación](https://img.shields.io/badge/testbenches-12%2F12%20PASS-2EA44F?style=flat-square)
![Recursos](https://img.shields.io/badge/elementos%20l%C3%B3gicos-3%25-E67E22?style=flat-square)

**Universidad de las Américas Puebla (UDLAP)** · Sistemas Embebidos · Dr. Gerardo Díaz

Anellisse Herrera Maldonado · Abril Morales Huerta · José Manuel Daniel Morales

<br>

<a href="docs/reporte/HabitPet_ProyectoFinal.pdf"><b>Reporte final</b></a> &nbsp;|&nbsp;
<a href="docs/manual/HabitPet_Manual_de_Usuario.pdf"><b>Manual de usuario</b></a> &nbsp;|&nbsp;
<a href="docs/documentacion_tecnica.md"><b>Documentación técnica</b></a> &nbsp;|&nbsp;
<a href="https://youtu.be/aRKNN2mRgys?si=QL9f3MGaEijI5lHL"><b>Video de demostración</b></a>

</div>

---

## Resumen

Este trabajo presenta **HabitPet**, un sistema embebido que fomenta hábitos saludables a través de **Loti**, una mascota virtual cuyo ánimo y crecimiento dependen del cumplimiento de cuatro hábitos: hidratación, pausas activas, descanso visual y sueño. Toda la lógica del sistema (reloj, recordatorios, evaluación diaria y máquinas de estados) se implementó en Verilog sobre una FPGA Intel MAX 10 (tarjeta DE10-Lite) a 50 MHz, mientras que un ESP32, conectado por UART, se encarga únicamente de representar a Loti en una pantalla TFT. Los 12 módulos del diseño se verificaron con testbenches autoverificables en Active-HDL, incluida una simulación de integración de siete días de uso. La implementación ocupa el 3 % de los elementos lógicos del dispositivo y funcionó correctamente en hardware en modo demostración. Estos resultados muestran que una FPGA accesible es una plataforma viable para aplicaciones de bienestar personal.

**Palabras clave:** FPGA, Verilog, máquina de estados finitos, UART, hábitos saludables, mascota virtual, gamificación.

<br>

<table align="center">
<tr>
<td align="center" width="150"><h2>4</h2><sub>hábitos con recordatorios independientes</sub></td>
<td align="center" width="150"><h2>12 / 12</h2><sub>testbenches aprobados</sub></td>
<td align="center" width="150"><h2>7 días</h2><sub>simulados en 12.1 ms</sub></td>
<td align="center" width="150"><h2>3 %</h2><sub>de los elementos lógicos</sub></td>
<td align="center" width="150"><h2>120 / 120</h2><sub>tramas UART válidas</sub></td>
</tr>
</table>

---

## Contenido

<table>
<tr>
<td valign="top" width="50%">

1. [Introducción](#1-introducción)
2. [Objetivos](#2-objetivos)
3. [Alcance](#3-alcance)
4. [Estado del arte](#4-estado-del-arte)
5. [Metodología](#5-metodología)
6. [Casos de estudio](#6-casos-de-estudio)
7. [Resultados](#7-resultados)

</td>
<td valign="top" width="50%">

8. [Análisis comparativo](#8-análisis-comparativo)
9. [Limitaciones](#9-limitaciones)
10. [Conclusiones y trabajo futuro](#10-conclusiones-y-trabajo-futuro)
11. [Reproducibilidad](#11-reproducibilidad)
12. [Estructura del repositorio](#12-estructura-del-repositorio)
13. [Referencias](#13-referencias)

</td>
</tr>
</table>

---

## 1. Introducción

### 1.1 Planteamiento del problema

Las recomendaciones de salud pública coinciden en que muchos riesgos se reducen con conductas simples y repetidas. La Organización Mundial de la Salud recomienda reducir el tiempo sedentario en todos los grupos de edad, además de realizar entre 150 y 300 minutos semanales de actividad física moderada [1]. El uso intensivo de pantallas produce fatiga visual digital, con prevalencias estimadas de 50 % o más entre usuarios de computadora, y entre las medidas recomendadas están las pausas regulares [2]. Para un adulto se recomienda dormir 7 horas o más de forma regular [3], y una hidratación adecuada se relaciona con el rendimiento físico y cognitivo [4].

El problema no es conocer estas recomendaciones, sino sostenerlas como hábitos. En un estudio sobre formación de hábitos en la vida real, una conducta tardó en promedio 66 días en volverse automática, con un rango de 18 a 254 días [5]. Durante ese periodo, la persona necesita recordatorios y motivación.

### 1.2 Motivación y propuesta

La gamificación y las mascotas virtuales han mostrado efectos positivos sobre conductas de salud [6], [8], [9]. Sin embargo, la mayoría de las soluciones existentes dependen de un teléfono o un reloj inteligente, cuyos recordatorios compiten con muchas otras notificaciones, y suelen enfocarse en un solo hábito.

> [!IMPORTANT]
> **Propuesta.** HabitPet es un **dispositivo dedicado**: una mascota virtual física, pensada como dispositivo portátil, cuyo bienestar depende del cumplimiento de cuatro hábitos. El usuario confirma cada hábito con un pulsador y observa cómo Loti se alegra, se cansa o crece según su constancia. Todo el procesamiento se realiza en una FPGA, lo que permite gestionar en paralelo y de forma determinista los temporizadores, las entradas y las máquinas de estados.

---

## 2. Objetivos

**Objetivo general.** Diseñar, implementar y verificar sobre una FPGA Intel MAX 10 un sistema embebido que fomente cuatro hábitos saludables mediante una mascota virtual cuyo ánimo y crecimiento dependan de su cumplimiento diario, con toda la lógica del sistema ejecutada en la FPGA.

**Objetivos específicos.**

1. Implementar en Verilog un reloj de tiempo real y un planificador de sueño que calcule la hora de dormir a partir de la hora de despertar y de la duración del sueño.
2. Implementar recordatorios independientes para cada hábito, con confirmación por pulsador físico e indicador LED.
3. Registrar los hábitos cumplidos y no cumplidos, calcular el porcentaje de cumplimiento diario mediante una división secuencial, sin divisores combinacionales, y llevar la racha de días exitosos.
4. Diseñar dos máquinas de estados independientes:
   - **Ánimo** (`SAD`, `TIRED`, `NORMAL`, `HAPPY`): sube un nivel con un cumplimiento mayor o igual a 75 % y baja uno con un cumplimiento menor o igual a 25 %.
   - **Crecimiento** (`EGG`, `BABY`, `YOUNG`, `ADULT`): avanza al alcanzar rachas de 3, 7 y 14 días exitosos, sin retroceder nunca de etapa.
5. Verificar cada módulo individualmente con simulaciones automáticas antes de integrarlo, y validar el sistema completo en la tarjeta DE10-Lite.
6. Transmitir el estado completo a un ESP32 por UART a 115 200 baud, 8N1, para su representación gráfica en una pantalla TFT.

---

## 3. Alcance

> [!NOTE]
> El sistema abarca la lógica completa de la mascota, la interfaz local (pulsadores, interruptores, LEDs y displays de 7 segmentos) y el enlace UART con el ESP32. La confirmación de los hábitos es **declarativa**: el usuario indica cada cumplimiento con un pulsador, sin que el sistema mida automáticamente la ingesta de agua, la actividad física o el sueño; la incorporación de sensores se plantea como trabajo futuro. El estado de la mascota no se almacena en memoria no volátil, por lo que se pierde al apagar la tarjeta. Se definieron tres modos de operación: real, demostración y simulación (Sección [5.8](#58-modos-de-operación)).

---

## 4. Estado del arte

### 4.1 Gamificación para la salud

La gamificación introduce elementos de juego, como progreso, retroalimentación y recompensas, en tareas cotidianas. Hamari *et al.* encontraron que sus efectos son en general positivos, pero muy dependientes del contexto y de los usuarios [7]. En el área de salud, la revisión sistemática de Johnson *et al.* identificó 19 trabajos con evidencia empírica: el 59 % reportó efectos positivos y el 41 % efectos mixtos, con resultados más claros para conductas de salud que para resultados cognitivos [6].

### 4.2 Mascotas virtuales

Las mascotas virtuales se basan en un vínculo afectivo: el usuario cuida a un personaje que reacciona a su atención. En *Fish'n'Steps*, Lin *et al.* vincularon el conteo diario de pasos con el crecimiento y el estado emocional de un pez virtual; en un estudio de catorce semanas con diecinueve participantes, el juego funcionó como catalizador para promover el ejercicio [8]. Byrne *et al.* mostraron que adolescentes que cuidaban una mascota en el teléfono, la cual reaccionaba a sus elecciones de desayuno, tenían mayor probabilidad de desayunar [9]. Ahn *et al.* compararon a niños que fijaban metas de actividad física con ayuda de un perro virtual contra un grupo que usaba el mismo sistema sin la mascota; el grupo con mascota realizó 1.09 horas más de actividad física al día [10]. La evidencia, sin embargo, no es uniforme: un estudio de seis semanas con la aplicación *FitPet* no encontró un aumento significativo de la actividad [11].

En conjunto, estos trabajos muestran que el ánimo y el crecimiento de un personaje son una retroalimentación eficaz, aunque no garantizan el cambio de conducta, y comparten dos limitaciones: casi todos se enfocan en un solo hábito y dependen de un teléfono o una computadora.

### 4.3 Recordatorios y dispositivos de monitoreo

Swartz *et al.* enviaron cada hora a trabajadores de oficina un aviso para ponerse de pie, en la computadora y en una pulsera; los participantes redujeron su tiempo sentado total en 6.6 % y acortaron en 29 % su periodo sentado más largo [12]. Los dispositivos vestibles comerciales ofrecen avisos parecidos y miden la actividad de forma automática, pero funcionan como facilitadores y no como impulsores del cambio de conducta [13]: en el ensayo IDEA, quienes usaron un dispositivo vestible junto con un programa para bajar de peso perdieron menos peso a los 24 meses que quienes siguieron solo el programa (3.5 frente a 5.9 kg) [14]. Además, los recordatorios favorecen la repetición, pero por sí solos no generan conductas automáticas [15]. Por ello, un sistema de recordatorios se beneficia de una retroalimentación que mantenga la motivación durante semanas, que es justamente lo que aporta una mascota virtual.

### 4.4 Plataforma de implementación: microcontrolador frente a FPGA

En un microcontrolador o un teléfono, un solo procesador ejecuta todas las tareas por turnos, mediante interrupciones o a través del sistema operativo. En una FPGA, cada temporizador, filtro antirrebote y máquina de estados es un circuito independiente que opera en paralelo, por lo que el comportamiento temporal es determinista y puede verificarse en simulación antes de programar la tarjeta. El diseño se apoya en prácticas establecidas de diseño digital síncrono: sincronizadores de dos flip-flops [16], antirrebote por muestreo estable [17], máquinas de estados en dos bloques [18] y periféricos controlados por pulsos de habilitación [19].

Para un producto portátil final, un microcontrolador probablemente consumiría menos energía. La FPGA se eligió porque permite simular cada módulo con exactitud de ciclo, es una plataforma ampliamente usada para prototipos digitales, ya que puede reprogramarse sin modificar el hardware, y fue accesible para implementar el proyecto, ya que la DE10-Lite incluye interruptores, botones, LEDs y displays listos para usar.

### 4.5 Comparación y originalidad

| Característica | Fish'n'Steps [8] | Mascota móvil [9] | Avisos en pulsera [12] | **HabitPet** |
|:---|:---|:---|:---|:---|
| Plataforma | PC + podómetro | Teléfono | Reloj o pulsera | **FPGA dedicada + pantalla** |
| Hábitos | 1 (pasos) | 1 (desayuno) | 1 (ponerse de pie) | **4 simultáneos** |
| Retroalimentación | Pez: ánimo y crecimiento | Mascota: ánimo | Vibración | **Ánimo (4) y crecimiento (4)** |
| Ventana de vencimiento | No | No | No | **Sí, por hábito** |
| Porcentaje y racha diaria | No | No | Parcial | **Sí** |
| Horario de sueño | No | No | No | **Calculado** |
| Ejecución determinista en hardware | No | No | No | **Sí** |
| Medición automática | Sí (pasos) | No | Sí (movimiento) | No (pulsador) |

> [!IMPORTANT]
> **Originalidad.** La propuesta combina en un solo dispositivo dedicado: (i) cuatro hábitos con recordatorios independientes y ventanas de vencimiento; (ii) un modelo de cumplimiento diario que se traduce en dos máquinas de estados separadas, una reversible (ánimo) y otra monotónica (crecimiento); y (iii) una implementación íntegramente en hardware digital, en la que el microcontrolador externo solo dibuja.

---

## 5. Metodología

### 5.1 Requisitos

Los **requisitos funcionales** (RF) describen qué hace el sistema; los **requisitos no funcionales** (RNF) establecen las condiciones de calidad y diseño que debe cumplir.

| ID | Requisito |
|:---|:---|
| RF1 | Recordatorio de agua cada 30 min, con 10 min para confirmar |
| RF2 | Recordatorio de pausa activa cada 60 min, con 15 min para confirmar |
| RF3 | Recordatorio de descanso visual cada 20 min, con 5 min para confirmar |
| RF4 | Recordatorio de dormir a la hora calculada, con 30 min para confirmar |
| RF5 | Hora de dormir calculada a partir de la hora de despertar y la duración del sueño, configurables con interruptores |
| RF6 | Conteo de cumplidos y no cumplidos, porcentaje diario y racha de días exitosos (≥ 75 %) |
| RF7 | Máquinas de estados de ánimo y de crecimiento independientes |
| RF8 | Transmisión del estado al ESP32 por UART a 115 200 baud, 8N1 |
| RNF1 | La FPGA ejecuta al menos el 80 % de la función principal; el ESP32 solo representa |
| RNF2 | Lógica síncrona con un único reloj de 50 MHz y señales de habilitación |
| RNF3 | Entradas externas sincronizadas y con antirrebote |
| RNF4 | Sin operaciones combinacionales costosas que impidan cerrar tiempos a 50 MHz |
| RNF5 | Parámetros configurables para simulación, demostración y operación real |
| RNF6 | Cada módulo verificado con simulación automática antes de integrarse |

### 5.2 Arquitectura general

La arquitectura se organiza como un flujo de señales: las entradas se sincronizan y filtran, el reloj de tiempo real alimenta al planificador de sueño y a los cuatro programadores de hábitos, el registro de hábitos evalúa cada día y entrega el resultado a las dos máquinas de estados, y finalmente el estado completo se empaqueta y se transmite al ESP32.

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#E6F4F1','primaryBorderColor':'#2E8B7A','primaryTextColor':'#1B2B3A','lineColor':'#4A6378','clusterBkg':'#F5F9FC','clusterBorder':'#9BB3C7','fontFamily':'Helvetica, Arial, sans-serif'}}}%%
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
        TRK -->|porcentaje y racha| UART
    end
    BTN(["4 pulsadores"]) --> DB
    UART -->|"UART 115 200 baud, 8N1"| ESP(["ESP32 + pantalla TFT"])
```

**Reparto de funciones entre dispositivos.** La FPGA realiza siete de las ocho funciones del sistema, incluido todo el procesamiento. El ESP32 no toma ninguna decisión sobre la mascota: si se desconecta, la FPGA sigue funcionando y muestra el estado en sus LEDs y displays.

| Función | FPGA | ESP32 |
|:---|:---:|:---:|
| Sincronización y antirrebote de entradas | ✓ | |
| Reloj de tiempo real y horario de sueño | ✓ | |
| Recordatorios, ventanas de vencimiento y confirmación (×4) | ✓ | |
| Conteo, porcentaje diario (división) y racha | ✓ | |
| Máquinas de estados de ánimo y de crecimiento | ✓ | |
| Indicadores locales (10 LEDs, 6 displays) | ✓ | |
| Empaquetado de trama, suma de verificación y transmisión UART | ✓ | |
| Recepción, validación de trama y dibujo en la TFT | | ✓ |

### 5.3 Herramientas y materiales

| Elemento | Descripción |
|:---|:---|
| Tarjeta | Terasic DE10-Lite con FPGA Intel MAX 10 10M50DAF484C7G (49 760 elementos lógicos) y oscilador de 50 MHz [20] |
| Lenguaje | Verilog HDL (IEEE 1364-2005) |
| Simulación | Aldec Active-HDL Student Edition |
| Síntesis | Intel Quartus Prime Lite |
| Pantalla | ESP32 DevKit (ESP32-WROOM-32) y shield TFT de 2.4 in con bus paralelo de 8 bits (320 × 240) |
| Entradas externas | 4 pulsadores táctiles en protoboard conectados a GPIO[3:0] |

### 5.4 Principios de diseño

- **Un solo dominio de reloj.** Todo el diseño opera con el reloj de 50 MHz. En lugar de generar relojes divididos, `clk_tick` produce pulsos de habilitación de un ciclo, lo que permite analizar todas las rutas con una sola restricción.
- **Sincronización y antirrebote.** Las entradas asíncronas pasan por dos flip-flops en serie para reducir la probabilidad de metaestabilidad [16]. Como los rebotes mecánicos duran típicamente entre 1.6 y 6.2 ms [17], se exige que la entrada permanezca estable 20 ms.
- **Aritmética de bajo costo.** El producto $100H$ se obtiene con desplazamientos y sumas ($100H = 64H + 32H + 4H$), y la división se realiza con un divisor restaurador secuencial.
- **Salidas registradas.** Los LEDs, displays y la línea de transmisión salen de registros, sin glitches.
- **Parametrización.** Periodos, ventanas, umbrales y velocidades son parámetros de Verilog.

### 5.5 Descripción de los módulos

| Módulo | Función | Detalle relevante |
|:---|:---|:---|
| [`clk_tick`](rtl/clk_tick.v) | Pulsos de habilitación | $T_{tick} = \mathrm{DIV}/f_{clk}$; con $\mathrm{DIV} = 50 \times 10^6$, un pulso por segundo |
| [`debounce`](rtl/debounce.v) | Sincronizador y antirrebote | Latencia $t_{db} = (2 + \mathrm{ESTABLE})/f_{clk} \approx 20$ ms |
| [`rtc`](rtl/rtc.v) | Reloj de tiempo real | Contadores en cascada de 6, 6 y 5 bits; ajuste manual con `SW7` y `KEY1` |
| [`sleep_scheduler`](rtl/sleep_scheduler.v) | Horario de sueño | Hora de dormir con un sumador de 6 bits y una resta condicional |
| [`habit_sched`](rtl/habit_sched.v) | Programador de un hábito | Módulo parametrizable instanciado cuatro veces |
| [`habit_tracker`](rtl/habit_tracker.v) | Registro y evaluación diaria | Contadores saturados en 255 y divisor restaurador de 15 iteraciones |
| [`mood_fsm`](rtl/mood_fsm.v) | Máquina de ánimo | Moore, reversible |
| [`growth_fsm`](rtl/growth_fsm.v) | Máquina de crecimiento | Moore, monotónica |
| [`uart_tx`](rtl/uart_tx.v) | Transmisor UART 8N1 | 434 ciclos por bit |
| [`habitpet_uart`](rtl/habitpet_uart.v) | Generación de tramas | Captura simultánea y registro de desplazamiento de 184 bits |
| [`habitpet_top`](rtl/habitpet_top.v) | Integración | Conecta todos los módulos y selecciona las constantes según el modo |
| [`HabitPet`](rtl/HabitPet.v) | Entidad superior en Quartus | Conversión binario a BCD (*double dabble*) y control de displays y LEDs |

**Horario de sueño.** La hora de despertar $h_{desp}$ se configura con `SW[3:0]` y la duración del sueño con $d = 5 + \texttt{SW[6:4]}$, lo que permite entre 5 y 12 horas. La hora de dormir es

$$h_{dormir} = (h_{desp} + 24 - d) \bmod 24.$$

El día de HabitPet comienza y termina a la hora de despertar, en lugar de la medianoche, para que el hábito de sueño se incluya en el periodo de evaluación al que corresponde.

**Evaluación diaria.** Al recibir `fin_dia`, `habit_tracker` calcula el porcentaje de cumplimiento

$$p = \left\lfloor \frac{100\,H}{H+F} \right\rfloor, \qquad p = 0 \text{ si } H + F = 0,$$

donde $H$ es el número de hábitos cumplidos y $F$ el de no cumplidos. El proceso se organiza en cuatro estados (`S_MUL`, `S_DIV`, `S_UPD` y `S_OUT`) y requiere 18 ciclos de reloj, es decir, 360 ns. Un día es exitoso si $p \geq 75$; en ese caso la racha aumenta en uno, y en caso contrario se reinicia a cero.

**Reglas de los recordatorios.** La confirmación tiene prioridad cuando coincide con el vencimiento; las pulsaciones sin un recordatorio pendiente no se registran; y durante el horario de sueño los recordatorios periódicos se deshabilitan y los pendientes se eliminan sin penalización.

### 5.6 Máquinas de estados

Ambas máquinas son de tipo **Moore**: la salida es el estado actual, codificado en 2 bits, lo que la mantiene estable durante todo el día. Se implementaron con el estilo de **dos bloques** (lógica combinacional de estado siguiente y registro de estado) [18] y solo pueden cambiar de estado con el pulso `eval_p`, una vez al día.

<table>
<tr>
<td width="50%" valign="top">

**Ánimo (`mood_fsm`).** Máquina reversible: sube o baja un nivel según el desempeño del día.

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#E6F4F1','primaryBorderColor':'#2E8B7A','primaryTextColor':'#1B2B3A','lineColor':'#4A6378','fontFamily':'Helvetica, Arial, sans-serif'}}}%%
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

**Crecimiento (`growth_fsm`).** Máquina monotónica: solo avanza y nunca retrocede.

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#E6F4F1','primaryBorderColor':'#2E8B7A','primaryTextColor':'#1B2B3A','lineColor':'#4A6378','fontFamily':'Helvetica, Arial, sans-serif'}}}%%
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

Con $25 < p < 75$, o en ausencia de `eval_p`, el estado de ánimo se mantiene.

> [!TIP]
> **Decisión de diseño.** La separación entre ambas máquinas es deliberada: el ánimo refleja el desempeño reciente y puede empeorar, mientras que el crecimiento recompensa la constancia y nunca se pierde. Esta decisión es coherente con la observación de que omitir una oportunidad aislada no afecta de forma significativa la formación de un hábito [5].

### 5.7 Protocolo de comunicación FPGA–ESP32

La FPGA envía al ESP32 una trama de 26 bytes diez veces por segundo. Los bytes de inicio (`0xA5`) y de fin (`0x5A`) delimitan la trama, y el byte 24 contiene una suma de verificación:

$$\mathrm{CHK} = b_1 \oplus b_2 \oplus \cdots \oplus b_{23}.$$

| Byte | Campo | Descripción |
|:---:|:---|:---|
| 0 | Inicio | `0xA5` |
| 1–3 | Hora actual | Hora, minuto y segundo |
| 4 | Estado | Bits [1:0]: ánimo; [3:2]: etapa; [4]: despierto; [5]: día anterior exitoso |
| 5 | Recordatorios | Bits [3:0]: recordatorio pendiente de cada hábito |
| 6 | Porcentaje | Cumplimiento del último día evaluado |
| 7 | Racha | Días exitosos consecutivos |
| 8–9 | Totales del día | Hábitos cumplidos y no cumplidos |
| 10–11 | Horario | Hora de despertar y hora de dormir |
| 12–19 | Por hábito | Cumplidos y no cumplidos de cada hábito |
| 20–23 | Tiempo restante | Minutos restantes de cada recordatorio |
| 24 | Verificación | CHK |
| 25 | Fin | `0x5A` |

El ESP32 busca el byte de inicio, lee los 25 bytes siguientes y solo actualiza la pantalla si la suma de verificación y el byte de fin son correctos; en caso contrario descarta la trama. Si no recibe tramas válidas durante 1.5 s (unas 15 tramas perdidas), muestra el aviso "SIN SEÑAL".

### 5.8 Modos de operación

El parámetro `MODO` selecciona las constantes de tiempo sin modificar la lógica del diseño.

| Modo | Reloj | Hábitos | Uso |
|:---|:---|:---|:---|
| 0, real | 1 s real = 1 s | Periodos y ventanas en minutos | Uso diario |
| 1, demostración | 1 s real = 1 s; avance rápido de 1 min cada 0.1 s | Mismos valores, en segundos | Presentación |
| 2, simulación | 1 ciclo = 1 s (un día = 86 400 ciclos) | Minutos | Testbenches |

En el modo demostración, el avance rápido (`SW8` arriba y `SW7` abajo) congela los hábitos, de modo que un día completo transcurre en unos 2.4 minutos. En el modo simulación, un día ocupa 1.7 ms de tiempo simulado a 50 MHz.

### 5.9 Restricciones de tiempo

El archivo [`HabitPet.sdc`](quartus/HabitPet.sdc) declara el reloj de 50 MHz (periodo de 20 ns), agrega la incertidumbre del reloj y declara como *false paths* las entradas y salidas que no guardan relación temporal con él:

```tcl
create_clock -name CLK50 -period 20.000 [get_ports {MAX10_CLK1_50}]
derive_clock_uncertainty
set_false_path -from [get_ports {KEY[*]}]
set_false_path -from [get_ports {SW[*]}]
set_false_path -from [get_ports {BTN_HAB_N[*]}]
set_false_path -to   [get_ports {LEDR[*]}]
set_false_path -to   [get_ports {HEX0[*] HEX1[*] HEX2[*] HEX3[*] HEX4[*] HEX5[*]}]
set_false_path -to   [get_ports {UART_TXD}]
```

Las entradas son asíncronas y ya están resueltas por los sincronizadores; las salidas cambian mucho más lento que el reloj (un bit UART dura 8.68 µs, más de 400 veces el periodo de 20 ns).

### 5.10 Estrategia de verificación

La verificación se realizó en tres niveles, cada uno después de completar el anterior:

1. **Unitaria.** Cada módulo tiene un testbench autoverificable que aplica estímulos, compara las salidas con los valores esperados, cuenta los errores e imprime `RESULTADO: PASS` o `FAIL`. Ningún módulo se integró sin haber pasado su prueba.
2. **Integración.** `tb_habitpet_top` simula siete días completos en `MODO = 2`, con un usuario automático por hábito y un receptor UART que valida cada trama; `tb_HabitPet` verifica displays, LEDs y UART a nivel de tarjeta.
3. **Física.** El sistema se probó en la DE10-Lite en modo demostración.

---

## 6. Casos de estudio

Se definieron cuatro casos de estudio que recorren las transiciones principales de ambas máquinas de estados. En simulación se usó como hora de despertar las 7:00 y 8 horas de sueño, con lo que un día completo genera 94 recordatorios: 31 de hidratación, 15 de pausa activa, 47 de descanso visual y 1 de sueño.

| Caso | Condición | Resultado esperado |
|:---|:---|:---|
| CE1. Cumplimiento total | Se confirman todos los recordatorios | $p = 100$ %, racha 1, el ánimo sube de `NORMAL` a `HAPPY` |
| CE2. Sin cumplimiento | No se confirma ningún recordatorio | $p = 0$ %, la racha se reinicia, el ánimo baja un nivel |
| CE3. Cumplimiento parcial | Solo hidratación y sueño ($H = 32$, $F = 62$) | $p = \lfloor 3200/94 \rfloor = 34$ %, el ánimo no cambia |
| CE4. Crecimiento sin regresión | Tres días exitosos seguidos y luego uno no exitoso | `EGG` → `BABY`; la racha vuelve a 0 sin regresar a `EGG` |

Los casos se verificaron con valores exactos en simulación. En la tarjeta, las pruebas alternaron el reloj en velocidad normal con el avance rápido, por lo que el número de recordatorios varió entre pruebas; como el porcentaje se calcula con los recordatorios efectivamente generados, el comportamiento de la mascota pudo comprobarse de forma cualitativa.

---

## 7. Resultados

### 7.1 Simulación

Los 12 testbenches terminaron con `PASS`. Además de las funciones normales, cubren los casos límite del diseño, como los umbrales de 74 % y 75 %, la saturación de los contadores, los rebotes de los pulsadores y la prioridad del botón sobre el vencimiento de un recordatorio.

| Testbench | Qué verifica | Tiempo simulado | Resultado |
|:---|:---|---:|:---:|
| `tb_clk_tick` | Pulso cada 5 ciclos exactos, ancho de 1 ciclo | 4.5 µs | PASS |
| `tb_debounce` | Glitch: 0 pulsos; rebotes: 1; liberación: 0 | 4.1 µs | PASS |
| `tb_rtc` | 1 440 `tick_min` por día, ajuste, paso por medianoche | 1.76 ms | PASS |
| `tb_sleep_scheduler` | 8 horarios distintos | 0.95 ms | PASS |
| `tb_habit_sched` | 18 verificaciones, incluida la prioridad del botón | 3.6 µs | PASS |
| `tb_habit_tracker` | 9 días, límites de 74 % y 75 %, saturación | 27.8 µs | PASS |
| `tb_mood_fsm` | 13 evaluaciones y 8 cambios de ánimo | 1.06 µs | PASS |
| `tb_growth_fsm` | `EGG` → `BABY` → `YOUNG` → `ADULT`, sin regresión | 2.26 µs | PASS |
| `tb_uart_tx` | 6 bytes recibidos por un receptor modelo; 434 ciclos por bit | 0.15 ms | PASS |
| `tb_habitpet_uart` | 2 tramas de 26 bytes, captura coherente | 87.7 µs | PASS |
| `tb_habitpet_top` | 7 días completos con usuario automático | 12.10 ms | PASS |
| `tb_HabitPet` | Displays, LEDs, latido y UART a nivel de tarjeta | 263 µs | PASS |

**Simulación de integración de siete días** (`tb_habitpet_top`):

| Día | Hábitos confirmados | $H$ | $F$ | $p$ (%) | Racha | Ánimo | Etapa |
|:---:|:---|:---:|:---:|:---:|:---:|:---:|:---:|
| 1 | Todos | 94 | 0 | 100 | 1 | `HAPPY` | `EGG` |
| 2 | Ninguno | 0 | 94 | 0 | 0 | `NORMAL` | `EGG` |
| 3 | Agua y dormir | 32 | 62 | 34 | 0 | `NORMAL` | `EGG` |
| 4 | Todos | 94 | 0 | 100 | 1 | `HAPPY` | `EGG` |
| 5 | Todos | 94 | 0 | 100 | 2 | `HAPPY` | `EGG` |
| 6 | Todos | 94 | 0 | 100 | 3 | `HAPPY` | **`BABY`** |
| 7 | Ninguno | 0 | 94 | 0 | 0 | `NORMAL` | **`BABY`** |

Los resultados coinciden con lo esperado en los cuatro casos de estudio: CE1 en los días 1 y 4, CE2 en los días 2 y 7, CE3 en el día 3 y CE4 en los días 6 y 7. Durante los siete días, el receptor UART del testbench validó 120 de 120 tramas.

<details>
<summary><b>Formas de onda de la simulación de siete días (tb_habitpet_top)</b></summary>
<br>
<img src="docs/evidencias/sim_top_ondas.png" alt="Formas de onda de la simulación de siete días" width="100%">
</details>

<details>
<summary><b>Formas de onda de la evaluación diaria (tb_habit_tracker)</b></summary>
<br>
<img src="docs/evidencias/sim_tracker.png" alt="Formas de onda de habit_tracker" width="100%">
</details>

Las sesiones de simulación completas se encuentran en [`sim/`](sim/) y el registro de la consola de Active-HDL en [`docs/evidencias/log_simulaciones_active_hdl.txt`](docs/evidencias/log_simulaciones_active_hdl.txt).

### 7.2 Implementación en Quartus

El diseño se sintetizó e implementó con Quartus Prime para el dispositivo 10M50DAF484C7G. La compilación final terminó sin avisos críticos.

| Recurso | Usado | Porcentaje |
|:---|:---:|:---:|
| Elementos lógicos | 1 343 / 49 760 | 3 % |
| Registros | 807 | — |
| Pines | 76 / 360 | 21 % |

<details>
<summary><b>Resumen de compilación en Quartus</b></summary>
<br>
<img src="docs/evidencias/quartus_compilacion.png" alt="Resumen de compilación en Quartus" width="100%">
</details>

### 7.3 Pruebas físicas

El sistema se programó en la DE10-Lite en modo demostración. Se comprobaron la aparición y confirmación de recordatorios, el vencimiento de un recordatorio no atendido, la atención independiente de recordatorios simultáneos, el avance rápido hasta la noche, la confirmación del hábito de sueño, el cierre del día con el cambio de ánimo y el paso de Loti a la etapa `BABY` al tercer día exitoso.

<table>
<tr>
<td align="center" width="40%"><img src="docs/evidencias/hw_tarjeta_proto.jpg" alt="DE10-Lite conectada a la protoboard" width="100%"></td>
<td align="center" width="30%"><img src="docs/evidencias/hw_protoboard.jpg" alt="Pulsadores de hábitos" width="100%"></td>
<td align="center" width="30%"><img src="docs/evidencias/hw_tft_shield.jpg" alt="Shield TFT de 2.4 in" width="100%"></td>
</tr>
<tr>
<td align="center"><sub><b>(a)</b> DE10-Lite conectada a la protoboard</sub></td>
<td align="center"><sub><b>(b)</b> Pulsadores de hábitos</sub></td>
<td align="center"><sub><b>(c)</b> Pantalla TFT de 2.4 in</sub></td>
</tr>
</table>

<br>

El funcionamiento del prototipo puede consultarse en el [video de demostración](https://youtu.be/XXXXXXXXXXX).

### 7.4 Enlace UART y pantalla

El ESP32 recibe la trama por el GPIO35 y dibuja a Loti en una pantalla con controlador compatible con ILI9341. Durante la integración se resolvieron tres problemas: la incompatibilidad de la librería MCUFRIEND_kbv con versiones recientes del núcleo del ESP32, corregida al incluir `soc/gpio_struct.h`; el conflicto del pin GPIO16, usado por el bus de datos del shield, que obligó a mover la recepción al GPIO35; y la lectura inválida del identificador del controlador (`0xD3D3`), resuelta fijando el controlador `0x9341`.

<div align="center">
<img src="docs/evidencias/HabitPet_todas.png" alt="Interfaz de HabitPet en distintos estados" width="85%">
<br>
<sub><b>Interfaz de HabitPet</b> generada con el código de dibujo del ESP32 a partir de datos de prueba: Loti en sus cuatro etapas de crecimiento y en distintos estados de ánimo, con los recordatorios pendientes, los contadores del día y el progreso diario.</sub>
</div>

---

## 8. Análisis comparativo

### 8.1 Análisis cualitativo

Frente a las soluciones revisadas, HabitPet ofrece un modelo de cumplimiento más completo (cuatro hábitos con ventanas de vencimiento, porcentaje diario y racha) y una retroalimentación de dos dimensiones. Frente a una implementación en microcontrolador, la FPGA aporta **paralelismo real**, ya que todos los temporizadores, filtros y máquinas de estados operan simultáneamente; **determinismo**, porque cada evento ocurre en un ciclo de reloj conocido; y **verificabilidad**, porque cada módulo puede probarse de forma aislada y con exactitud de ciclo. La principal desventaja es el mayor esfuerzo de diseño: operaciones triviales en software, como una división, requieren un circuito dedicado.

### 8.2 Análisis cuantitativo

| Métrica | Cálculo | Valor |
|:---|:---|:---|
| Ocupación de la FPGA | 1 343 / 49 760 | 2.7 % |
| Funciones del sistema en la FPGA | Tabla de reparto de funciones | 7 de 8 |
| Latencia del antirrebote | $(2 + 10^6)/(50 \times 10^6)$ | 20 ms |
| Latencia de la evaluación diaria | 18 ciclos × 20 ns | 360 ns |
| Error de velocidad UART | \|115 207 − 115 200\| / 115 200 | 0.0064 % |
| Duración de una trama | 26 × 10 / 115 207 | 2.26 ms |
| Ocupación del enlace | 10 × 260 / 115 207 | 2.26 % |
| Tramas válidas en simulación | Receptor modelo, 7 días | 120 / 120 |
| Testbenches aprobados | Resultado `PASS` | 12 / 12 |
| Recordatorios por día | 31 + 15 + 47 + 1 | 94 |
| Aceleración de la simulación | 1 s = 1 ciclo | $5 \times 10^7$ veces |

**Margen de la UART.** El receptor muestrea cada bit a la mitad de su duración, por lo que el error acumulado hasta el bit de parada, 9.5 bits después del flanco de inicio, debe ser menor que medio bit. Esto permite una diferencia total de velocidades de hasta $0.5/9.5 \approx 5.3$ %. El error del transmisor, de 0.0064 %, es unas 800 veces menor.

**Divisor secuencial frente a combinacional.** Un divisor combinacional para un dividendo de 15 bits y un divisor de 9 bits requeriría encadenar 15 etapas de resta y comparación en un solo ciclo de 20 ns, con una ruta crítica unas 15 veces más larga que la de una sola etapa. El divisor secuencial reutiliza una sola etapa durante 15 ciclos; como la evaluación ocurre una vez al día, sus 360 ns de latencia no tienen efecto práctico.

**Tiempo de verificación.** Simular un día real a 50 MHz requeriría $86\,400 \times 5 \times 10^7 = 4.32 \times 10^{12}$ ciclos. En el modo de simulación, un día equivale a 86 400 ciclos, lo que permitió simular siete días completos en 12.1 ms de tiempo simulado.

---

## 9. Limitaciones

- **Confirmación declarativa.** El sistema confía en que el usuario presione el pulsador; no mide si realmente realizó el hábito.
- **Sin memoria permanente.** La racha, el ánimo, la etapa y la hora se pierden al apagar la tarjeta, y el horario depende de la posición actual de los interruptores.
- **Precisión del reloj.** La exactitud de la hora depende del oscilador de la tarjeta, sin sincronización con una referencia externa.
- **Configuración limitada.** La hora de despertar va de 0 a 15 h y la duración del sueño de 5 a 12 h.
- **Pruebas físicas parciales.** En la tarjeta no se observó un día real completo ni se recorrieron todas las etapas de crecimiento, ya que llegar a `ADULT` requiere 14 días exitosos consecutivos; la progresión completa se verificó en simulación.
- **Sin validación con usuarios.** Los resultados validan el funcionamiento técnico, no el efecto sobre los hábitos.

---

## 10. Conclusiones y trabajo futuro

Se diseñó, verificó e implementó HabitPet, una mascota virtual cuyo ánimo y crecimiento dependen del cumplimiento de cuatro hábitos saludables, con toda la lógica ejecutada en una FPGA Intel MAX 10. Respecto a los objetivos planteados:

1. **Reloj y horario.** El reloj de tiempo real y el planificador de sueño funcionan para cualquier configuración, incluso cuando el periodo de vigilia cruza la medianoche, lo que se comprobó con ocho horarios distintos.
2. **Recordatorios.** Cada hábito tiene su propio recordatorio, confirmación, LED y ventana de vencimiento; se verificaron 18 escenarios, incluida la prioridad de la confirmación.
3. **Evaluación diaria.** El porcentaje se calcula con un divisor secuencial exacto en los límites críticos (74 % y 75 %), que evita la división entre cero y satura los contadores en 255.
4. **Máquinas de estados.** En siete días simulados, el ánimo respondió como se esperaba a cumplimientos de 100, 0 y 34 %, y Loti pasó a `BABY` al tercer día exitoso sin retroceder después.
5. **Comunicación.** El enlace UART transmite 10 tramas por segundo con un error de velocidad de 0.0064 %; las 120 tramas simuladas fueron válidas.
6. **Verificación e implementación.** Los 12 módulos pasaron su verificación automática y el sistema funcionó en la tarjeta usando el 3 % de los elementos lógicos.

El proyecto demuestra que una FPGA accesible puede ejecutar de forma paralela, determinista y verificable toda la lógica de una aplicación de bienestar, dejando al microcontrolador solo la representación gráfica.

**Trabajo futuro.**

- **Confirmación automática:** celda de carga para el agua, acelerómetro para la pausa activa y sensor de luz o de presencia para el descanso visual.
- **Memoria permanente:** almacenamiento de la racha, el ánimo y la etapa en la memoria flash de usuario (UFM) de la MAX 10, y un RTC con batería.
- **Configuración y conectividad:** ajuste del horario desde el ESP32 por Wi-Fi e historial de cumplimiento.
- **Hábitos adaptativos:** periodos ajustados al desempeño del usuario.
- **Circuito integrado:** implementación del núcleo lógico con el flujo OpenLane y la tecnología SKY130.
- **Estudio con usuarios:** evaluación durante varias semanas frente a un grupo de control con recordatorios simples.

---

## 11. Reproducibilidad

### 11.1 Simulación en Active-HDL

1. Crear un diseño en Active-HDL y agregar los módulos de [`rtl/`](rtl/) y el testbench correspondiente de [`tb/`](tb/).
2. Compilar los archivos y seleccionar el testbench como unidad superior.
3. Ejecutar la simulación y agregar las señales de interés al visor de formas de onda.
4. Verificar que la consola muestre `RESULTADO: PASS`.

Las sesiones de simulación del proyecto están en [`sim/`](sim/): cada archivo `.asdb` contiene los resultados y formas de onda de un testbench, y su archivo `.awc` la configuración del visor.

### 11.2 Síntesis y programación en Quartus Prime Lite

1. Abrir [`quartus/HabitPet.qpf`](quartus/HabitPet.qpf). El proyecto incluye el dispositivo, la asignación de pines y las restricciones de tiempo.
2. Elegir el modo de operación en [`rtl/HabitPet.v`](rtl/HabitPet.v) mediante `parameter integer MODO` (0 = real, 1 = demostración).
3. Ejecutar *Processing → Start Compilation*.
4. En *Tools → Programmer*, seleccionar *USB-Blaster* y cargar el archivo `.sof` generado.

> [!WARNING]
> El modo 2 es exclusivo para simulación y no debe programarse en la tarjeta.

### 11.3 Programa del ESP32

1. En Arduino IDE 2, instalar la placa *esp32 by Espressif Systems* y las librerías *MCUFRIEND_kbv* y *Adafruit GFX Library*.
2. Si la compilación falla con `'GPIO' was not declared`, agregar al inicio de `MCUFRIEND_kbv/utility/mcufriend_shield.h`:
   ```cpp
   #if defined(ESP32)
   #include "soc/gpio_struct.h"
   #endif
   ```
3. Abrir [`esp32/HabitPet_ESP32/HabitPet_ESP32.ino`](esp32/HabitPet_ESP32/HabitPet_ESP32.ino), seleccionar *ESP32 Dev Module* y cargar el programa.

Las conexiones del shield se describen en [`esp32/LEEME_ESP32.md`](esp32/LEEME_ESP32.md).

### 11.4 Conexiones e interfaz de usuario

| Conexión | Origen | Destino |
|:---|:---|:---|
| Pulsadores de hábitos | GPIO0–GPIO3 (JP1, pines 1–4) | Pulsadores de agua, pausa, pantalla y dormir; la otra pata a GND (JP1, pin 12) |
| Enlace UART | Arduino IO1 (`PIN_AB6`) | GPIO35 del ESP32 |
| Tierra común | GND de la DE10-Lite | GND del ESP32 (obligatoria) |

| Control | Función |
|:---|:---|
| `KEY0` | Reinicio general; el reloj arranca a las 07:00:00 |
| `SW3`–`SW0` | Hora de despertar (0–15 h) |
| `SW6`–`SW4` | Horas de sueño (5 + valor, de 5 a 12 h) |
| `SW7` + `KEY1` | Ajuste de la hora (`SW8` abajo: +1 h; arriba: +10 min) |
| `SW8` con `SW7` abajo | Avance rápido (solo en modo demostración) |
| `SW9` | Displays: hora o estadísticas (porcentaje, etapa y racha) |
| `LEDR0`–`LEDR3` | Recordatorio pendiente (fijo) o urgente (intermitente) |
| `LEDR5`–`LEDR4` | Ánimo en binario (00 triste, 01 cansado, 10 normal, 11 feliz) |
| `LEDR7`–`LEDR6` | Etapa en binario (00 huevo, 01 bebé, 10 joven, 11 adulto) |
| `LEDR8` / `LEDR9` | Loti despierta / latido de 1 Hz |

> [!CAUTION]
> La tierra común entre la DE10-Lite y el ESP32 es obligatoria. El pin 11 del conector JP1 entrega 5 V: no debe conectarse a ninguna entrada de la FPGA.

El [manual de usuario](docs/manual/HabitPet_Manual_de_Usuario.pdf) describe con detalle el armado, la configuración, el uso diario, una guía de demostración y la solución de problemas.

---

## 12. Estructura del repositorio

```
HabitPet/
├── rtl/          Módulos en Verilog (12); entidad superior: HabitPet.v
├── tb/           Testbenches autoverificables (12)
├── sim/          Sesiones de simulación de Active-HDL (.asdb y .awc)
├── quartus/      Proyecto (.qpf, .qsf), asignación de pines (.tcl) y restricciones (.sdc)
├── esp32/        Programa de la pantalla e instrucciones de instalación
└── docs/
    ├── reporte/                 Reporte final (LaTeX, bibliografía y PDF)
    ├── manual/                  Manual de usuario (LaTeX y PDF)
    ├── evidencias/              Capturas de simulación, Quartus, fotografías y log de Active-HDL
    └── documentacion_tecnica.md Documentación técnica del diseño
```

---

## 13. Referencias

<details>
<summary><b>Ver las 20 referencias (formato IEEE)</b></summary>
<br>

[1] F. C. Bull *et al.*, "World Health Organization 2020 guidelines on physical activity and sedentary behaviour," *British Journal of Sports Medicine*, vol. 54, no. 24, pp. 1451–1462, 2020, doi: 10.1136/bjsports-2020-102955.

[2] A. L. Sheppard and J. S. Wolffsohn, "Digital eye strain: prevalence, measurement and amelioration," *BMJ Open Ophthalmology*, vol. 3, no. 1, e000146, 2018, doi: 10.1136/bmjophth-2018-000146.

[3] N. F. Watson *et al.*, "Recommended amount of sleep for a healthy adult: a joint consensus statement of the American Academy of Sleep Medicine and Sleep Research Society," *Sleep*, vol. 38, no. 6, pp. 843–844, 2015, doi: 10.5665/sleep.4716.

[4] B. M. Popkin, K. E. D'Anci, and I. H. Rosenberg, "Water, hydration, and health," *Nutrition Reviews*, vol. 68, no. 8, pp. 439–458, 2010, doi: 10.1111/j.1753-4887.2010.00304.x.

[5] P. Lally, C. H. M. van Jaarsveld, H. W. W. Potts, and J. Wardle, "How are habits formed: Modelling habit formation in the real world," *European Journal of Social Psychology*, vol. 40, no. 6, pp. 998–1009, 2010, doi: 10.1002/ejsp.674.

[6] D. Johnson *et al.*, "Gamification for health and wellbeing: A systematic review of the literature," *Internet Interventions*, vol. 6, pp. 89–106, 2016, doi: 10.1016/j.invent.2016.10.002.

[7] J. Hamari, J. Koivisto, and H. Sarsa, "Does gamification work? A literature review of empirical studies on gamification," in *Proc. 47th Hawaii International Conference on System Sciences*, 2014, pp. 3025–3034, doi: 10.1109/HICSS.2014.377.

[8] J. J. Lin, L. Mamykina, S. Lindtner, G. Delajoux, and H. B. Strub, "Fish'n'Steps: Encouraging physical activity with an interactive computer game," in *UbiComp 2006*, LNCS, vol. 4206, Springer, 2006, pp. 261–278, doi: 10.1007/11853565_16.

[9] S. Byrne *et al.*, "Caring for mobile phone-based virtual pets can influence youth eating behaviors," *Journal of Children and Media*, vol. 6, no. 1, pp. 83–99, 2012.

[10] S. J. Ahn *et al.*, "Using virtual pets to promote physical activity in children: An application of the youth physical activity promotion model," *Journal of Health Communication*, vol. 20, no. 7, pp. 807–815, 2015, doi: 10.1080/10810730.2015.1018597.

[11] X. Tong, D. Gromala, C. Shaw, and W. Jin, "Encouraging physical activity with a game-based mobile application: FitPet," in *Proc. IEEE Games Entertainment Media Conference*, 2015, pp. 1–2, doi: 10.1109/GEM.2015.7377251.

[12] A. M. Swartz *et al.*, "Prompts to disrupt sitting time and increase physical activity at work, 2011–2012," *Preventing Chronic Disease*, vol. 11, E73, 2014, doi: 10.5888/pcd11.130318.

[13] M. S. Patel, D. A. Asch, and K. G. Volpp, "Wearable devices as facilitators, not drivers, of health behavior change," *JAMA*, vol. 313, no. 5, pp. 459–460, 2015, doi: 10.1001/jama.2014.14781.

[14] J. M. Jakicic *et al.*, "Effect of wearable technology combined with a lifestyle intervention on long-term weight loss: The IDEA randomized clinical trial," *JAMA*, vol. 316, no. 11, pp. 1161–1171, 2016, doi: 10.1001/jama.2016.12858.

[15] K. Stawarz, A. L. Cox, and A. Blandford, "Beyond self-tracking and reminders: Designing smartphone apps that support habit formation," in *Proc. ACM CHI*, 2015, pp. 2653–2662, doi: 10.1145/2702123.2702230.

[16] R. Ginosar, "Metastability and synchronizers: A tutorial," *IEEE Design & Test of Computers*, vol. 28, no. 5, pp. 23–35, 2011, doi: 10.1109/MDT.2011.113.

[17] J. G. Ganssle, "A guide to debouncing," The Ganssle Group, rev. 3, 2008. [Online]. Available: https://www.ganssle.com/debouncing.htm

[18] C. E. Cummings, "The fundamentals of efficient synthesizable finite state machine design using NC-Verilog and BuildGates," in *Proc. International Cadence User Group Conference*, San Jose, CA, USA, 2002.

[19] P. P. Chu, *FPGA Prototyping by Verilog Examples: Xilinx Spartan-3 Version*. Hoboken, NJ, USA: Wiley, 2008.

[20] Terasic Inc., *DE10-Lite User Manual*, Hsinchu, Taiwan, 2020. [Online]. Available: http://de10-lite.terasic.com

</details>

---

<div align="center">
<sub>HabitPet · Sistemas Embebidos · Universidad de las Américas Puebla · 2026</sub>
<br>
<sub><a href="#resumen">Volver al inicio</a></sub>
</div>
