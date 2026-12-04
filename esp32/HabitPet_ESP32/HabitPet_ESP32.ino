/*==============================================================================
  Proyecto : HabitPet - Mascota virtual "Loti"
  Archivo  : HabitPet_ESP32.ino
  Placa    : ESP32 DevKit (ESP32-WROOM-32), nucleo "esp32 by Espressif" 2.x o 3.x
  Pantalla : TFT 2.4" "LCD SHIELD" para Arduino UNO, bus PARALELO de 8 bits,
             320 x 240 (controlador ILI9341, ST7789, ILI9325... se detecta solo)
  Librerias: MCUFRIEND_kbv y Adafruit GFX Library (Gestor de librerias)
--------------------------------------------------------------------------------
  Funcion del ESP32: UNICAMENTE representar graficamente a Loti.
  Toda la logica (habitos, porcentajes, racha, animo y crecimiento) vive en la
  FPGA. El ESP32 recibe por UART (115200 baud, 8N1) una trama de 26 bytes
  10 veces por segundo, la valida y dibuja.

  TRAMA (generada por habitpet_uart.v):
    [0]  0xA5 inicio            [1..3] hora, minuto, segundo
    [4]  b1:0 animo  b3:2 etapa  b4 despierto  b5 ayer exitoso
    [5]  b3:0 pendientes (agua, pausa, pantalla, dormir)
    [6]  % ultimo dia           [7] racha
    [8]  cumplidos hoy          [9] no cumplidos hoy
    [10] hora despertar         [11] hora dormir
    [12..15] cumplidos por habito   [16..19] no cumplidos por habito
    [20..23] minutos restantes de cada recordatorio
    [24] XOR bytes 1..23        [25] 0x5A fin

  CONEXIONES (mapa de pines de MCUFRIEND_kbv para ESP32; NO cambiarlo)
    LCD_RD  -> GPIO 2      LCD_D0 -> GPIO 12     LCD_D4 -> GPIO 17 (TX2)
    LCD_WR  -> GPIO 4      LCD_D1 -> GPIO 13     LCD_D5 -> GPIO 16 (RX2)
    LCD_RS  -> GPIO 15     LCD_D2 -> GPIO 26     LCD_D6 -> GPIO 27
    LCD_CS  -> GPIO 33     LCD_D3 -> GPIO 25     LCD_D7 -> GPIO 14
    LCD_RST -> GPIO 32
    5V -> VIN del ESP32    GND -> GND            3.3V, SD_*, F_CS: sin conectar
    FPGA UART_TXD (DE10-Lite ARDUINO_IO[1], PIN_AB6) -> GPIO 35 (solo entrada)
    GND de la DE10-Lite -> GND del ESP32   (OBLIGATORIO)

  MODO_PRUEBA = 1 permite probar la pantalla sin la FPGA (datos simulados).
==============================================================================*/
#include <Adafruit_GFX.h>
#include <MCUFRIEND_kbv.h>
#include <math.h>

#define MODO_PRUEBA 0          // 1 = animacion de prueba sin FPGA

// Controlador de la pantalla. Muchos shields de 2.4" no permiten leer su ID
// (devuelven basura como 0xB3B3 o 0xD3D3), por eso se fija aqui a mano.
// Si la pantalla queda en blanco o se ve mal, probar en este orden:
//   0x9341 (ILI9341)  0x7789 (ST7789)  0x9325 (ILI9325)  0x9328 (ILI9328)
//   0x5408 (SPFD5408) 0x4535 (LGDP4535) 0x9595 (HX8347)
// Con 0 se usa el ID leido de la pantalla.
#define ID_FORZADO 0x9341

//------------------------------ Pines ---------------------------------------
// Los pines de la pantalla los fija la libreria MCUFRIEND_kbv (ver arriba).
static const int PIN_RX_FPGA = 35;     // recibe de la FPGA (GPIO16 lo usa LCD_D5)
static const int PIN_TX_NC   = 21;     // TX libre, sin conectar (17 lo usa LCD_D4)
static const uint32_t BAUD_FPGA = 115200;
static const uint32_t TIMEOUT_SENAL_MS = 1500;

MCUFRIEND_kbv tft;                     // bus paralelo de 8 bits

//------------------------------ Colores -------------------------------------
#define RGB565(r, g, b) (uint16_t)((((r) & 0xF8) << 8) | (((g) & 0xFC) << 3) | ((b) >> 3))
const uint16_t COL_FONDO    = RGB565(16, 20, 34);
const uint16_t COL_BARRA    = RGB565(32, 40, 64);
const uint16_t COL_PANEL    = RGB565(36, 46, 72);
const uint16_t COL_ALERTA   = RGB565(230, 120, 30);
const uint16_t COL_URGENTE  = RGB565(210, 40, 40);
const uint16_t COL_TEXTO    = RGB565(235, 240, 250);
const uint16_t COL_TENUE    = RGB565(140, 150, 175);
const uint16_t COL_VERDE    = RGB565(90, 210, 110);
const uint16_t COL_ROJO     = RGB565(240, 80, 80);
const uint16_t COL_CIELO    = RGB565(150, 205, 240);
const uint16_t COL_NOCHE    = RGB565(20, 24, 60);
const uint16_t COL_PASTO    = RGB565(80, 170, 90);
const uint16_t COL_SOMBRA   = RGB565(50, 120, 60);
const uint16_t COL_NEGRO    = RGB565(20, 20, 30);
const uint16_t COL_BLANCO   = RGB565(255, 255, 255);
const uint16_t COL_ROSA     = RGB565(250, 150, 170);
const uint16_t COL_HOJA     = RGB565(60, 170, 70);
const uint16_t COL_HUEVO    = RGB565(250, 240, 215);
const uint16_t COL_MANCHA   = RGB565(140, 200, 190);
const uint16_t COL_AMARILLO = RGB565(250, 220, 80);
const uint16_t COL_LAGRIMA  = RGB565(90, 160, 255);

// Color del cuerpo segun el animo: SAD, TIRED, NORMAL, HAPPY
const uint16_t COL_CUERPO[4] = { RGB565(120, 135, 175), RGB565(175, 160, 195),
                                 RGB565(105, 200, 195), RGB565(120, 220, 140) };
const uint16_t COL_OSCURO[4] = { RGB565(80, 90, 130),   RGB565(125, 110, 145),
                                 RGB565(60, 150, 145),  RGB565(70, 165, 90) };
const uint16_t COL_PANZA[4]  = { RGB565(185, 195, 220), RGB565(220, 210, 230),
                                 RGB565(190, 240, 230), RGB565(205, 245, 205) };

const char *NOM_ANIMO[4] = { "TRISTE", "CANSADO", "NORMAL", "FELIZ" };
const char *NOM_ETAPA[4] = { "HUEVO", "BEBE", "JOVEN", "ADULTO" };
const char *NOM_HAB[4]   = { "Agua", "Pausa", "Pantalla", "Dormir" };

//------------------------------ Estado recibido -----------------------------
struct Estado {
  uint8_t hora, minuto, segundo;
  uint8_t animo, etapa;
  bool    despierto, ayer_ok;
  uint8_t pend;
  uint8_t pct, racha, hechos, fallos, desp_h, dorm_h;
  uint8_t h_hab[4], f_hab[4], rest[4];
};

Estado est;                     // ultimo estado valido
uint32_t ultimaTramaMs = 0;
uint32_t tramasOk = 0, tramasMal = 0;

//------------------------------ Lienzo de la mascota ------------------------
const int PET_X = 0, PET_Y = 26, PET_W = 184, PET_H = 174;
GFXcanvas16 lienzo(PET_W, PET_H);      // dibujo sin parpadeo (~63 KB de RAM)

//==============================================================================
// Recepcion de tramas
//==============================================================================
uint8_t buf[26];
int idxBuf = 0;

void decodificar(Estado &e) {
  e.hora      = buf[1];
  e.minuto    = buf[2];
  e.segundo   = buf[3];
  e.animo     = buf[4] & 0x03;
  e.etapa     = (buf[4] >> 2) & 0x03;
  e.despierto = (buf[4] & 0x10) != 0;
  e.ayer_ok   = (buf[4] & 0x20) != 0;
  e.pend      = buf[5] & 0x0F;
  e.pct       = buf[6];
  e.racha     = buf[7];
  e.hechos    = buf[8];
  e.fallos    = buf[9];
  e.desp_h    = buf[10];
  e.dorm_h    = buf[11];
  for (int i = 0; i < 4; i++) {
    e.h_hab[i] = buf[12 + i];
    e.f_hab[i] = buf[16 + i];
    e.rest[i]  = buf[20 + i];
  }
}

// Devuelve true cuando se completa una trama valida
bool leerTrama() {
  while (Serial2.available()) {
    uint8_t b = (uint8_t)Serial2.read();
    if (idxBuf == 0) {                       // buscando el inicio 0xA5
      if (b == 0xA5) { buf[0] = b; idxBuf = 1; }
      continue;
    }
    buf[idxBuf++] = b;
    if (idxBuf == 26) {
      idxBuf = 0;
      uint8_t x = 0;
      for (int i = 1; i <= 23; i++) x ^= buf[i];
      if (x == buf[24] && buf[25] == 0x5A && buf[1] < 24) {
        decodificar(est);
        tramasOk++;
        return true;
      }
      tramasMal++;                           // se resincroniza con el siguiente 0xA5
    }
  }
  return false;
}

#if MODO_PRUEBA
// Datos simulados: recorre etapas, animos, dia/noche y recordatorios
void simular(uint32_t t) {
  uint32_t paso = t / 100;                  // 1 minuto simulado cada 100 ms
  uint32_t m = (7 * 60 + paso) % 1440;
  est.hora = m / 60; est.minuto = m % 60; est.segundo = (t / 10) % 60;
  est.desp_h = 7; est.dorm_h = 23;
  est.despierto = (est.hora >= 7 && est.hora < 23);
  est.animo = (t / 4000) % 4;
  est.etapa = (t / 16000) % 4;
  est.pend = 0;
  for (int i = 0; i < 4; i++) {
    bool p = ((paso / (10 + 7 * i)) % 3) == 0 && est.despierto;
    est.pend |= p << i;
    est.rest[i] = p ? (uint8_t)(10 - (paso % 10)) : 0;
    est.h_hab[i] = (paso / 30 + i * 3) % 40;
    est.f_hab[i] = (paso / 90 + i) % 9;
  }
  est.hechos = est.h_hab[0] + est.h_hab[1] + est.h_hab[2] + est.h_hab[3];
  est.fallos = est.f_hab[0] + est.f_hab[1] + est.f_hab[2] + est.f_hab[3];
  est.pct = 75; est.racha = est.etapa * 4; est.ayer_ok = true;
  ultimaTramaMs = t;
}
#endif

//==============================================================================
// Primitivas de dibujo (Adafruit GFX no trae elipses rellenas)
//==============================================================================
void elipse(Adafruit_GFX &g, int cx, int cy, int rx, int ry, uint16_t col) {
  if (rx < 1 || ry < 1) return;
  for (int dy = -ry; dy <= ry; dy++) {
    float k = 1.0f - (float)(dy * dy) / (float)(ry * ry);
    int dx = (int)(rx * sqrtf(k > 0 ? k : 0));
    g.drawFastHLine(cx - dx, cy + dy, 2 * dx + 1, col);
  }
}

// Arco grueso de a0 a a1 (radianes; 0 = derecha, PI/2 = abajo)
void arco(Adafruit_GFX &g, int cx, int cy, int r, float a0, float a1, uint16_t col, int grosor) {
  for (float a = a0; a <= a1; a += 0.07f) {
    int x = cx + (int)(r * cosf(a));
    int y = cy + (int)(r * sinf(a));
    g.fillCircle(x, y, grosor, col);
  }
}

void lineaGruesa(Adafruit_GFX &g, int x0, int y0, int x1, int y1, uint16_t col) {
  g.drawLine(x0, y0, x1, y1, col);
  g.drawLine(x0 + 1, y0, x1 + 1, y1, col);
  g.drawLine(x0, y0 + 1, x1, y1 + 1, col);
}

//==============================================================================
// Loti
//==============================================================================
void dibujarHuevo(GFXcanvas16 &g, const Estado &e, float tt) {
  int cx = PET_W / 2, base = PET_H - 26;
  int w = e.despierto ? (int)(3 * sinf(tt * 5)) : 0;     // balanceo
  elipse(g, cx, base + 2, 30, 6, COL_SOMBRA);
  int ey = base - 42;
  elipse(g, cx + w, ey, 32, 42, COL_HUEVO);
  g.fillCircle(cx + w - 13, ey - 14, 6, COL_MANCHA);
  g.fillCircle(cx + w + 11, ey + 4, 8, COL_MANCHA);
  g.fillCircle(cx + w - 6, ey + 24, 5, COL_MANCHA);
  // Grietas segun la racha (anuncian que pronto nacera)
  if (e.racha >= 1) {
    lineaGruesa(g, cx + w - 16, ey - 22, cx + w - 8, ey - 14, COL_NEGRO);
    lineaGruesa(g, cx + w - 8, ey - 14, cx + w - 2, ey - 24, COL_NEGRO);
  }
  if (e.racha >= 2) {
    lineaGruesa(g, cx + w - 2, ey - 24, cx + w + 6, ey - 15, COL_NEGRO);
    lineaGruesa(g, cx + w + 6, ey - 15, cx + w + 14, ey - 24, COL_NEGRO);
  }
  if (e.despierto) {                                       // ojitos asomando
    g.fillCircle(cx + w - 9, ey - 2, 3, COL_NEGRO);
    g.fillCircle(cx + w + 9, ey - 2, 3, COL_NEGRO);
  } else {
    g.setTextColor(COL_BLANCO); g.setTextSize(2);
    g.setCursor(cx + 30, ey - 50 - (int)(fmodf(tt * 8, 10))); g.print("z");
  }
}

void dibujarCriatura(GFXcanvas16 &g, const Estado &e, uint32_t t, float tt) {
  static const int RADIO[4] = { 0, 30, 40, 50 };
  int r = RADIO[e.etapa];
  int a = e.animo;
  uint16_t cuerpo = COL_CUERPO[a], oscuro = COL_OSCURO[a], panza = COL_PANZA[a];

  float amp = !e.despierto ? 0 : (a == 3 ? 8 : a == 2 ? 4 : a == 1 ? 2 : 1);
  float vel = (a == 3) ? 8.0f : 4.0f;
  int salto = (int)(fabsf(sinf(tt * vel / 2)) * amp);
  int cx = PET_W / 2, base = PET_H - 26;
  int cy = base - r - salto;

  elipse(g, cx, base + 2, (int)(r * 0.8f) - salto, 6, COL_SOMBRA);      // sombra
  elipse(g, cx - r / 2, base - 3, r / 4 + 2, r / 8 + 2, oscuro);          // pies
  elipse(g, cx + r / 2, base - 3, r / 4 + 2, r / 8 + 2, oscuro);

  if (e.etapa >= 2) {                                                   // brazos
    int by = (a == 3 && e.despierto) ? cy - r / 3 : cy + r / 4;
    elipse(g, cx - r + 2, by, r / 6 + 1, r / 4, oscuro);
    elipse(g, cx + r - 2, by, r / 6 + 1, r / 4, oscuro);
  }

  g.fillCircle(cx, cy, r, cuerpo);                                      // cuerpo
  elipse(g, cx, cy + (int)(r * 0.45f), (int)(r * 0.6f), (int)(r * 0.4f), panza);
  g.fillCircle(cx - r / 2, cy - r / 2, r / 7 + 1, COL_BLANCO);          // brillo

  // Brote en la cabeza (crece con la etapa; cae si esta triste o cansado)
  int tallo = 8 + e.etapa * 4;
  int top = cy - r - tallo;
  lineaGruesa(g, cx, cy - r + 2, cx, top, COL_HOJA);
  int s = 5 + e.etapa * 2;
  int caida = (a <= 1) ? 4 : 0;
  elipse(g, cx - s, top + caida, s, s / 2 + 1, COL_HOJA);
  elipse(g, cx + s, top + caida, s, s / 2 + 1, COL_HOJA);
  if (e.etapa == 3) {                                                   // flor adulta
    for (int k = 0; k < 5; k++) {
      float ang = k * 2 * PI / 5 + tt;
      g.fillCircle(cx + (int)(5 * cosf(ang)), top - 6 + (int)(5 * sinf(ang)), 4, COL_ROSA);
    }
    g.fillCircle(cx, top - 6, 3, COL_AMARILLO);
  }

  // Cara
  int ex = (int)(r * 0.38f);
  int eyY = cy - (int)(r * 0.12f);
  int er = max(3, r / 8);
  int bocaY = cy + (int)(r * 0.28f);

  if (a >= 2 || !e.despierto) {                                         // mejillas
    g.fillCircle(cx - ex - er, bocaY - 2, er, COL_ROSA);
    g.fillCircle(cx + ex + er, bocaY - 2, er, COL_ROSA);
  }

  if (!e.despierto) {                                                   // dormido
    arco(g, cx - ex, eyY - er / 2, er, 0.15f * PI, 0.85f * PI, COL_NEGRO, 1);
    arco(g, cx + ex, eyY - er / 2, er, 0.15f * PI, 0.85f * PI, COL_NEGRO, 1);
    g.fillCircle(cx, bocaY, 2, COL_NEGRO);
    g.setTextColor(COL_BLANCO);
    int dz = (int)fmodf(tt * 8, 12);
    g.setTextSize(1); g.setCursor(cx + r - 4, cy - r - dz);      g.print("z");
    g.setTextSize(2); g.setCursor(cx + r + 6, cy - r - 14 - dz); g.print("Z");
    return;
  }

  bool parpadeo = (t % 3200) < 140;
  switch (a) {
    case 3:  // FELIZ: ojos ^ ^ y sonrisa abierta
      arco(g, cx - ex, eyY + er / 2, er, 1.15f * PI, 1.85f * PI, COL_NEGRO, 1);
      arco(g, cx + ex, eyY + er / 2, er, 1.15f * PI, 1.85f * PI, COL_NEGRO, 1);
      g.fillCircle(cx, bocaY, r / 6 + 1, COL_NEGRO);
      g.fillRect(cx - r / 6 - 2, bocaY - r / 6 - 2, r / 3 + 5, r / 6 + 2, panza);
      g.fillCircle(cx, bocaY + r / 10, r / 12 + 1, COL_ROSA);
      for (int k = 0; k < 3; k++) {                                       // destellos
        float ang = tt * 2 + k * 2.1f;
        int sx = cx + (int)((r + 18) * cosf(ang)), sy = cy + (int)((r + 10) * sinf(ang)) - 10;
        g.drawFastHLine(sx - 3, sy, 7, COL_AMARILLO);
        g.drawFastVLine(sx, sy - 3, 7, COL_AMARILLO);
      }
      break;

    case 2:  // NORMAL: ojos redondos con parpadeo y sonrisa
      if (parpadeo) {
        g.drawFastHLine(cx - ex - er, eyY, 2 * er, COL_NEGRO);
        g.drawFastHLine(cx + ex - er, eyY, 2 * er, COL_NEGRO);
      } else {
        g.fillCircle(cx - ex, eyY, er + 1, COL_BLANCO);
        g.fillCircle(cx + ex, eyY, er + 1, COL_BLANCO);
        g.fillCircle(cx - ex + 1, eyY, er - 1, COL_NEGRO);
        g.fillCircle(cx + ex + 1, eyY, er - 1, COL_NEGRO);
      }
      arco(g, cx, bocaY - r / 10, r / 6, 0.2f * PI, 0.8f * PI, COL_NEGRO, 1);
      break;

    case 1:  // CANSADO: parpados a media asta, ojeras, boca plana
      g.fillCircle(cx - ex, eyY, er + 1, COL_BLANCO);
      g.fillCircle(cx + ex, eyY, er + 1, COL_BLANCO);
      g.fillCircle(cx - ex, eyY + 1, er - 1, COL_NEGRO);
      g.fillCircle(cx + ex, eyY + 1, er - 1, COL_NEGRO);
      g.fillRect(cx - ex - er - 2, eyY - er - 2, 2 * er + 5, er + 2, cuerpo);
      g.fillRect(cx + ex - er - 2, eyY - er - 2, 2 * er + 5, er + 2, cuerpo);
      arco(g, cx - ex, eyY + er, er, 0.25f * PI, 0.75f * PI, oscuro, 0);
      arco(g, cx + ex, eyY + er, er, 0.25f * PI, 0.75f * PI, oscuro, 0);
      g.fillRect(cx - r / 8, bocaY, r / 4, 2, COL_NEGRO);
      break;

    default: // TRISTE: cejas caidas, boca hacia abajo y lagrima
      g.fillCircle(cx - ex, eyY, er + 1, COL_BLANCO);
      g.fillCircle(cx + ex, eyY, er + 1, COL_BLANCO);
      g.fillCircle(cx - ex, eyY + 2, er - 1, COL_NEGRO);
      g.fillCircle(cx + ex, eyY + 2, er - 1, COL_NEGRO);
      lineaGruesa(g, cx - ex - er, eyY - er - 2, cx - ex + er, eyY - er - 6, COL_NEGRO);
      lineaGruesa(g, cx + ex + er, eyY - er - 2, cx + ex - er, eyY - er - 6, COL_NEGRO);
      arco(g, cx, bocaY + r / 6, r / 6, 1.2f * PI, 1.8f * PI, COL_NEGRO, 1);
      {
        int ty = eyY + er + (int)((t / 40) % (uint32_t)(r / 2 + 1));
        g.fillCircle(cx - ex, ty, 2, COL_LAGRIMA);
        g.fillTriangle(cx - ex - 2, ty, cx - ex + 2, ty, cx - ex, ty - 4, COL_LAGRIMA);
      }
      break;
  }
}

void dibujarLoti(const Estado &e, uint32_t t) {
  GFXcanvas16 &g = lienzo;
  float tt = t / 1000.0f;

  // Cielo de dia o de noche
  g.fillScreen(e.despierto ? COL_CIELO : COL_NOCHE);
  if (e.despierto) {
    g.fillCircle(PET_W - 24, 22, 12, COL_AMARILLO);                     // sol
  } else {
    for (int i = 0; i < 14; i++) {                                      // estrellas
      int sx = (i * 53 + 17) % PET_W, sy = (i * 37 + 11) % 80;
      if (((t / 400) + i) % 5) g.drawPixel(sx, sy, COL_BLANCO);
    }
    g.fillCircle(PET_W - 26, 24, 12, COL_AMARILLO);                     // luna
    g.fillCircle(PET_W - 20, 19, 11, COL_NOCHE);
  }
  g.fillRect(0, PET_H - 24, PET_W, 24, COL_PASTO);                      // suelo

  if (e.etapa == 0) dibujarHuevo(g, e, tt);
  else              dibujarCriatura(g, e, t, tt);

  // Globo de dialogo con el primer recordatorio pendiente
  if (e.despierto || (e.pend & 0x08)) {
    for (int i = 0; i < 4; i++) {
      if (e.pend & (1 << i)) {
        const char *msg = (i == 3) ? "Sueno" : NOM_HAB[i];
        int anchoGlobo = (int)strlen(msg) * 12 + 22;       // texto tamano 2 + "!"
        g.fillRoundRect(4, 4, anchoGlobo, 22, 6, COL_BLANCO);
        g.fillTriangle(30, 25, 42, 25, 40, 34, COL_BLANCO);
        g.setTextColor(COL_NEGRO); g.setTextSize(2);
        g.setCursor(9, 8);
        g.print(msg); g.print("!");
        break;
      }
    }
  }

  // Envio rapido del lienzo por el bus paralelo
  tft.setAddrWindow(PET_X, PET_Y, PET_X + PET_W - 1, PET_Y + PET_H - 1);
  tft.pushColors(g.getBuffer(), PET_W * PET_H, true);
  tft.setAddrWindow(0, 0, tft.width() - 1, tft.height() - 1);
}

//==============================================================================
// Paneles de texto (se redibujan solo cuando cambian)
//==============================================================================
void dibujarBarraSuperior(const Estado &e, bool senal) {
  static int ultimo = -1;
  int clave = ((e.hora * 60 + e.minuto) * 60 + e.segundo) * 8 + e.despierto * 4 + senal * 2;
  if (clave == ultimo) return;
  ultimo = clave;
  char txt[24];
  tft.setTextSize(2);
  tft.setTextColor(COL_TEXTO, COL_BARRA);
  snprintf(txt, sizeof(txt), "%02u:%02u:%02u", e.hora, e.minuto, e.segundo);
  tft.setCursor(6, 5); tft.print(txt);
  tft.setTextSize(1);
  tft.setTextColor(e.despierto ? COL_AMARILLO : COL_TENUE, COL_BARRA);
  tft.setCursor(118, 4);  tft.print(e.despierto ? "Despierta " : "Durmiendo ");
  tft.setTextColor(COL_TENUE, COL_BARRA);
  snprintf(txt, sizeof(txt), "%02u:00-%02u:00", e.desp_h, e.dorm_h);
  tft.setCursor(118, 15); tft.print(txt);
  tft.setTextColor(senal ? COL_VERDE : COL_ROJO, COL_BARRA);
  tft.setCursor(250, 9);  tft.print(senal ? " FPGA OK " : "SIN SENAL");
}

void dibujarHabito(int i, const Estado &e, uint32_t t) {
  static uint64_t ultimo[4] = { ~0ULL, ~0ULL, ~0ULL, ~0ULL };
  bool pend = e.pend & (1 << i);
  bool urgente = pend && e.rest[i] <= 2;
  bool fase = urgente && ((t / 400) & 1);
  uint64_t clave = ((uint64_t)pend << 40) | ((uint64_t)fase << 39) | ((uint64_t)e.despierto << 38) |
                   ((uint64_t)e.dorm_h << 32) | ((uint64_t)e.rest[i] << 16) |
                   ((uint64_t)e.h_hab[i] << 8) | e.f_hab[i];
  if (clave == ultimo[i]) return;
  ultimo[i] = clave;

  const int x = 186, w = 132, h = 41;
  int y = 28 + i * 43;
  uint16_t fondo = !pend ? COL_PANEL : (fase ? COL_URGENTE : COL_ALERTA);
  tft.fillRoundRect(x, y, w, h, 6, fondo);
  tft.setTextColor(COL_TEXTO);
  tft.setTextSize(2);
  tft.setCursor(x + 6, y + 5); tft.print(NOM_HAB[i]);

  char txt[24];
  tft.setTextSize(1);
  tft.setCursor(x + 6, y + 28);
  if (pend) {
    snprintf(txt, sizeof(txt), "AHORA! quedan %u min", e.rest[i]);
    tft.print(txt);
  } else if (i == 3) {
    snprintf(txt, sizeof(txt), "a las %02u:00", e.dorm_h);
    tft.setTextColor(COL_TENUE); tft.print(txt);
  } else {
    tft.setTextColor(COL_TENUE); tft.print(e.despierto ? "en espera" : "pausado");
  }
  // Contadores del dia: cumplidos (verde) y vencidos (rojo)
  tft.setTextColor(pend ? COL_TEXTO : COL_VERDE);
  snprintf(txt, sizeof(txt), "+%u", e.h_hab[i]);
  tft.setCursor(x + w - 24, y + 6);  tft.print(txt);
  tft.setTextColor(pend ? COL_TEXTO : COL_ROJO);
  snprintf(txt, sizeof(txt), "-%u", e.f_hab[i]);
  tft.setCursor(x + w - 24, y + 17); tft.print(txt);
}

void dibujarBarraInferior(const Estado &e) {
  static uint64_t ultimo = ~0ULL;
  uint64_t clave = (uint64_t)e.animo | ((uint64_t)e.etapa << 2) | ((uint64_t)e.ayer_ok << 4) |
                   ((uint64_t)e.pct << 8) | ((uint64_t)e.racha << 16) |
                   ((uint64_t)e.hechos << 24) | ((uint64_t)e.fallos << 32);
  if (clave == ultimo) return;
  ultimo = clave;

  const int y = 202;
  tft.fillRect(0, y, 320, 38, COL_BARRA);
  char txt[40];
  tft.setTextSize(1);
  tft.setTextColor(COL_TEXTO);
  snprintf(txt, sizeof(txt), "Loti: %s | %s", NOM_ANIMO[e.animo], NOM_ETAPA[e.etapa]);
  tft.setCursor(6, y + 5); tft.print(txt);
  tft.setTextColor(e.ayer_ok ? COL_VERDE : COL_TENUE);
  snprintf(txt, sizeof(txt), "Ayer: %u%%   Racha: %u dias", e.pct, e.racha);
  tft.setCursor(6, y + 22); tft.print(txt);

  // Progreso de hoy: cumplidos / (cumplidos + vencidos)
  int total = e.hechos + e.fallos;
  int hoy = total ? (e.hechos * 100) / total : 0;
  const int bx = 196, bw = 118, by = y + 20, bh = 12;
  tft.setTextColor(COL_TEXTO);
  snprintf(txt, sizeof(txt), "Hoy %d%% (%u/%d)", hoy, e.hechos, total);
  tft.setCursor(bx, y + 6); tft.print(txt);
  tft.drawRect(bx, by, bw, bh, COL_TEXTO);
  uint16_t c = hoy >= 75 ? COL_VERDE : (hoy <= 25 ? COL_ROJO : COL_AMARILLO);
  tft.fillRect(bx + 1, by + 1, ((bw - 2) * hoy) / 100, bh - 2, c);
}

//==============================================================================
void setup() {
  Serial.begin(115200);
  Serial2.setRxBufferSize(1024);
  Serial2.begin(BAUD_FPGA, SERIAL_8N1, PIN_RX_FPGA, PIN_TX_NC);

  uint16_t id = tft.readID();              // identifica el controlador
  Serial.printf("ID de la pantalla: 0x%04X\n", id);
#if ID_FORZADO
  id = ID_FORZADO;
#else
  if ((id >> 8) == (id & 0xFF) || id == 0x0000) id = 0x9341;  // lectura invalida
#endif
  Serial.printf("ID usado: 0x%04X\n", id);
  tft.begin(id);
  tft.setRotation(1);                      // horizontal 320 x 240
  tft.fillScreen(COL_FONDO);
  tft.fillRect(0, 0, 320, 26, COL_BARRA);

  if (lienzo.getBuffer() == nullptr) {     // sin memoria para el lienzo
    tft.setTextColor(COL_ROJO); tft.setTextSize(2);
    tft.setCursor(10, 100); tft.print("Sin RAM para lienzo");
    while (true) delay(1000);
  }

  tft.setTextColor(COL_TEXTO); tft.setTextSize(3);
  tft.setCursor(60, 90);  tft.print("HabitPet");
  tft.setTextSize(2);
  tft.setCursor(80, 130); tft.print("Hola, soy Loti");
  delay(1500);
  tft.fillScreen(COL_FONDO);
  tft.fillRect(0, 0, 320, 26, COL_BARRA);

  memset(&est, 0, sizeof(est));
  est.animo = 2; est.despierto = true; est.desp_h = 7; est.dorm_h = 23;
  Serial.println("HabitPet ESP32 listo. Esperando tramas de la FPGA en GPIO35...");
}

void loop() {
  uint32_t ahora = millis();

#if MODO_PRUEBA
  simular(ahora);
#else
  while (leerTrama()) ultimaTramaMs = ahora;
#endif
  bool senal = (ahora - ultimaTramaMs) < TIMEOUT_SENAL_MS && (ultimaTramaMs != 0 || MODO_PRUEBA);

  static uint32_t tMascota = 0;
  if (ahora - tMascota >= 80) {            // ~12 cuadros por segundo
    tMascota = ahora;
    dibujarLoti(est, ahora);
  }
  dibujarBarraSuperior(est, senal);
  for (int i = 0; i < 4; i++) dibujarHabito(i, est, ahora);
  dibujarBarraInferior(est);

  static uint32_t tLog = 0;
  if (ahora - tLog >= 5000) {               // diagnostico por el monitor serie
    tLog = ahora;
    Serial.printf("Tramas OK=%lu  con error=%lu  %02u:%02u:%02u animo=%u etapa=%u\n",
                  (unsigned long)tramasOk, (unsigned long)tramasMal,
                  est.hora, est.minuto, est.segundo, est.animo, est.etapa);
  }
}
