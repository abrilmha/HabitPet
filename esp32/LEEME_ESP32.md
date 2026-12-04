# HabitPet: programa del ESP32 (pantalla de Loti)

## Material
- ESP32 DevKit (ESP32-WROOM-32, 30 o 38 pines)
- TFT de 2.4" tipo "LCD SHIELD" para Arduino UNO: bus paralelo de 8 bits, 320×240. La librería detecta sola el controlador.

## Conexiones (shield → ESP32)

| Shield | ESP32 | | Shield | ESP32 |
|---|---|---|---|---|
| LCD_RD | D2 | | LCD_D0 | D12 |
| LCD_WR | D4 | | LCD_D1 | D13 |
| LCD_RS | D15 | | LCD_D2 | D26 |
| LCD_CS | D33 | | LCD_D3 | D25 |
| LCD_RST | D32 | | LCD_D4 | TX2 (GPIO17) |
| 5V | VIN | | LCD_D5 | RX2 (GPIO16) |
| GND | GND | | LCD_D6 | D27 |
| | | | LCD_D7 | D14 |

Los pines 3.3V, SD_SCK, SD_DO, SD_DI, SD_SS y F_CS del shield no se conectan.

| FPGA DE10-Lite | ESP32 |
|---|---|
| UART_TXD = ARDUINO_IO[1] (header Arduino, pin IO1) | D35 |
| GND | GND |

## Instalación (Arduino IDE 2.x)
1. En *Archivo → Preferencias → URLs adicionales*, agrega `https://espressif.github.io/arduino-esp32/package_esp32_index.json`.
2. En el *Gestor de placas*, instala **esp32 by Espressif Systems**. Si al compilar MCUFRIEND da errores, instala la versión 2.0.17.
3. En el *Gestor de librerías*, instala **MCUFRIEND_kbv** y **Adafruit GFX Library**.
4. Elige la placa **ESP32 Dev Module** y sube el programa. Si se queda en "Connecting...", mantén presionado BOOT. Si aun así falla, desconecta el cable de D12 mientras sube y vuelve a ponerlo.

## Prueba sin la FPGA
Cambia `#define MODO_PRUEBA 0` a `1` y sube el programa. Loti recorrerá todas las etapas, ánimos, el día y la noche, y los recordatorios con datos simulados. Así compruebas la pantalla antes de conectar la FPGA. Después regresa el valor a `0`.

## Pantalla
- **Barra superior:** hora, despierta o durmiendo, horario de sueño y estado del enlace ("FPGA OK" o "SIN SENAL").
- **Izquierda:** Loti, con un cielo de día o de noche.
  - Su tamaño y el brote de la cabeza crecen con la etapa: HUEVO, BEBE, JOVEN y ADULTO (el adulto tiene flor).
  - La cara y el color cambian con el ánimo: FELIZ (salta, con destellos), NORMAL (parpadea), CANSADO (párpados caídos) y TRISTE (lágrima).
  - El huevo se agrieta conforme crece la racha.
  - Un globo de diálogo avisa del recordatorio pendiente.
- **Derecha:** los 4 hábitos. El recuadro se pone naranja si el recordatorio está pendiente y rojo intermitente en sus 2 últimos minutos. También muestra los minutos restantes y los contadores del día: +cumplidos y −vencidos.
- **Abajo:** ánimo y etapa, el % y la racha de ayer, y una barra con el progreso de hoy.

## Diagnóstico
En el Monitor serie, a 115200 baud, cada 5 s aparecen las tramas válidas y las que llegaron con error.
- Si "Tramas OK" no sube, revisa el cable de D35 (GPIO35) y la tierra común, y confirma que la FPGA esté programada.
- Si suben las tramas con error, revisa que la FPGA use `MODO` 0 o 1; nunca 2, que es solo para simulación.
