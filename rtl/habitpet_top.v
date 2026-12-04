//==============================================================================
// Proyecto    : HabitPet - Mascota virtual "Loti"
// Archivo     : habitpet_top.v
//------------------------------------------------------------------------------
// Descripcion:
//   Nucleo del sistema. Integra todos los modulos y toda la logica de la
//   mascota (el ESP32 solo dibuja). Es independiente de la tarjeta: los
//   nombres de pines de la DE10-Lite y los displays estan en HabitPet.v.
//
//   Diagrama de bloques:
//
//   KEY0 -> [sincronizador + POR] -> rst (sincrono, para todo el diseno)
//   SW   -> [sincronizador 2FF]   -> configuracion
//   BTN  -> [debounce x4]         -> confirmaciones de habito
//   KEY1 -> [debounce]            -> ajuste de hora
//
//   clk_tick(seg) -> rtc -> tick_min, hora, minuto
//                             |
//                     sleep_scheduler -> despierto, trig_dormir, fin_dia
//                             |
//          habit_sched x4 (agua, pausa, pantalla, dormir)
//                             | hecho_p / fallo_p
//                      habit_tracker -> pct_ayer, racha, eval_p
//                        |                    |
//                    mood_fsm             growth_fsm
//                        \___________________/
//                             habitpet_uart -> TX -> ESP32
//
//   MODO (parametro):
//     0 = REAL : 1 s del RTC = 1 s real. Trama UART 10/s. Antirrebote 20 ms.
//     1 = DEMO : DEMOSTRACION. El reloj corre a velocidad REAL (los segundos
//                se leen bien) pero los habitos se miden en SEGUNDOS:
//                (mismos numeros que el modo real, cambiando minutos por
//                segundos: 1 hora del habito = 1 minuto real)
//                  pantalla cada 20 s  ventana 5 s
//                  agua     cada 30 s  ventana 10 s
//                  pausa    cada 60 s  ventana 15 s
//                  dormir   ventana 30 s (a la hora de dormir)
//                AVANCE RAPIDO: con SW8 = 1 y SW7 = 0 el reloj avanza
//                1 minuto cada 0.1 s (07:00 -> 23:00 en ~1.5 min) y los
//                habitos se congelan (no se generan ni vencen
//                recordatorios). Al bajar SW8 vuelve a velocidad real.
//     2 = SIM  : 1 s del RTC = 1 ciclo; UART a CLK/8; antirrebote 4 ciclos.
//                Solo para simulacion (un dia = 86 400 ciclos = 1.728 ms).
//
//   Interruptores (SW):
//     SW[3:0] hora de despertar (0..15 h)
//     SW[6:4] duracion del sueno = 5 + SW[6:4]  (5..12 h)
//     SW[7]   1 = modo ajuste de hora (reloj detenido)
//     SW[8]   en ajuste: 0 -> KEY1 suma 1 hora ; 1 -> KEY1 suma 10 minutos
//     SW[9]   vista de los displays (se usa en HabitPet.v)
//==============================================================================
`timescale 1ns/1ps

module habitpet_top #(
    parameter integer MODO        = 0,
    parameter integer CLK_HZ      = 50_000_000,
    // Habitos: periodo y ventana de vencimiento (minutos)
    parameter integer P_AGUA      = 30,
    parameter integer V_AGUA      = 10,
    parameter integer P_PAUSA     = 60,
    parameter integer V_PAUSA     = 15,
    parameter integer P_PANTALLA  = 20,
    parameter integer V_PANTALLA  = 5,
    parameter integer V_DORMIR    = 30,
    // Evaluacion diaria
    parameter integer EXITO_PCT   = 75,
    parameter integer SUBE_PCT    = 75,
    parameter integer BAJA_PCT    = 25,
    parameter integer DIAS_BABY   = 3,
    parameter integer DIAS_YOUNG  = 7,
    parameter integer DIAS_ADULT  = 14,
    // Hora inicial tras el reset
    parameter [4:0]   HORA_INI    = 5'd7
)(
    input  wire        clk,           // 50 MHz
    input  wire        rst_n,         // KEY0 crudo (activo en bajo)
    input  wire        key_ajuste_n,  // KEY1 crudo (activo en bajo)
    input  wire [3:0]  btn_n,         // pulsadores de habitos (activos en bajo)
    input  wire [9:0]  sw,            // interruptores crudos
    output wire        uart_txd,      // hacia RX del ESP32
    output reg  [3:0]  led_habito,    // indicadores de recordatorio
    output reg         latido,        // indicador de funcionamiento (1 Hz)
    output wire [3:0]  pendientes,
    output wire [1:0]  animo,
    output wire [1:0]  etapa,
    output wire        despierto,
    output wire [4:0]  hora,
    output wire [5:0]  minuto,
    output wire [5:0]  segundo,
    output wire [6:0]  pct_ayer,
    output wire [7:0]  racha,
    output wire [4:0]  desp_h,
    output wire [4:0]  dormir_h,
    output wire [7:0]  hechos_hoy,
    output wire [7:0]  fallos_hoy,
    output wire        eval_dia,      // pulso: dia evaluado
    output wire        uart_ocupado,
    output wire        vista          // SW[9] sincronizado
);

    //--------------------------------------------------------------------------
    // Constantes de temporizacion segun el modo
    //--------------------------------------------------------------------------
    localparam integer DIV_SEG   = (MODO == 0) ? CLK_HZ :
                                   (MODO == 1) ? CLK_HZ : 1;     // DEMO: reloj a velocidad real
    localparam integer DIV_FF    = CLK_HZ / 600;                  // avance rapido: 1 min = 0.1 s

    // Periodos y ventanas efectivos. En DEMO estan en SEGUNDOS (los habitos
    // cuentan pulsos de segundo); en REAL y SIM en minutos (parametros).
    // DEMO: los mismos valores del modo real, pero en segundos
    localparam integer PA = P_AGUA;       // 30
    localparam integer VA = V_AGUA;       // 10
    localparam integer PP = P_PAUSA;      // 60
    localparam integer VP = V_PAUSA;      // 15
    localparam integer PS = P_PANTALLA;   // 20
    localparam integer VS = V_PANTALLA;   //  5
    localparam integer VD = V_DORMIR;     // 30
    localparam integer DIV_LAT   = (MODO == 2) ? 50 : (CLK_HZ / 2);     // conmuta 2/s -> 1 Hz
    localparam integer DIV_TRAMA = (MODO == 2) ? 5000 : (CLK_HZ / 10);  // 10 tramas/s
    localparam integer DB_CICLOS = (MODO == 2) ? 4 : (CLK_HZ / 50);     // 20 ms
    localparam integer BAUD      = (MODO == 2) ? (CLK_HZ / 8) : 115_200;

    //--------------------------------------------------------------------------
    // Reset: power-on reset + sincronizacion de KEY0
    //--------------------------------------------------------------------------
    reg [1:0] rst_meta = 2'b00;
    reg [3:0] por_cnt  = 4'd0;
    reg       rst      = 1'b1;

    always @(posedge clk) begin
        rst_meta <= {rst_meta[0], rst_n};
        if (por_cnt != 4'hF) por_cnt <= por_cnt + 4'd1;
        rst <= (por_cnt != 4'hF) | ~rst_meta[1];
    end

    //--------------------------------------------------------------------------
    // Sincronizacion de interruptores (2 flip-flops)
    //--------------------------------------------------------------------------
    reg [9:0] sw_meta, sw_s;
    always @(posedge clk) begin
        sw_meta <= sw;
        sw_s    <= sw_meta;
    end

    wire       modo_ajuste = sw_s[7];
    wire       paso_10min  = sw_s[8];
    assign     vista       = sw_s[9];
    wire [4:0] cfg_desp    = {1'b0, sw_s[3:0]};
    wire [3:0] cfg_dur     = 4'd5 + {1'b0, sw_s[6:4]};

    //--------------------------------------------------------------------------
    // Pulsadores con antirrebote
    //--------------------------------------------------------------------------
    wire [3:0] btn_pulso;
    wire       ajuste_pulso;

    genvar g;
    generate
        for (g = 0; g < 4; g = g + 1) begin : g_btn
            debounce #(.ESTABLE(DB_CICLOS), .ACTIVO_BAJO(1)) u_db (
                .clk(clk), .rst(rst), .btn_in(btn_n[g]),
                .nivel(), .pulso(btn_pulso[g])
            );
        end
    endgenerate

    debounce #(.ESTABLE(DB_CICLOS), .ACTIVO_BAJO(1)) u_db_ajuste (
        .clk(clk), .rst(rst), .btn_in(key_ajuste_n), .nivel(), .pulso(ajuste_pulso)
    );

    //--------------------------------------------------------------------------
    // Bases de tiempo (pulsos de habilitacion, un solo reloj)
    //--------------------------------------------------------------------------
    wire tick_real, tick_ff, tick_lat, tick_trama;

    clk_tick #(.DIV(DIV_SEG))   u_tick_seg   (.clk(clk), .rst(rst), .en(1'b1), .tick(tick_real));
    clk_tick #(.DIV(DIV_FF))    u_tick_ff    (.clk(clk), .rst(rst), .en(1'b1), .tick(tick_ff));

    // Avance rapido (solo DEMO): SW8 arriba y SW7 abajo
    wire avance_rapido = (MODO == 1) & paso_10min & ~modo_ajuste;
    wire tick_seg      = avance_rapido ? tick_ff : tick_real;
    clk_tick #(.DIV(DIV_LAT))   u_tick_lat   (.clk(clk), .rst(rst), .en(1'b1), .tick(tick_lat));
    clk_tick #(.DIV(DIV_TRAMA)) u_tick_trama (.clk(clk), .rst(rst), .en(1'b1), .tick(tick_trama));

    // Indicador de funcionamiento: parpadea a 1 Hz en tiempo real
    always @(posedge clk) begin
        if (rst)           latido <= 1'b0;
        else if (tick_lat) latido <= ~latido;
    end

    //--------------------------------------------------------------------------
    // Reloj de tiempo real
    //--------------------------------------------------------------------------
    wire tick_s, tick_min;

    rtc #(.HORA_INI(HORA_INI), .MIN_INI(6'd0)) u_rtc (
        .clk(clk), .rst(rst), .tick_seg(tick_seg),
        .modo_ajuste(modo_ajuste),
        .inc_hora (ajuste_pulso & modo_ajuste & ~paso_10min),
        .inc_min10(ajuste_pulso & modo_ajuste &  paso_10min),
        .hora(hora), .minuto(minuto), .segundo(segundo),
        .tick_s(tick_s), .tick_min(tick_min)
    );

    //--------------------------------------------------------------------------
    // Horario de sueno
    //--------------------------------------------------------------------------
    wire trig_dormir, fin_dia;

    sleep_scheduler u_sleep (
        .clk(clk), .rst(rst), .tick_min(tick_min),
        .hora(hora), .minuto(minuto),
        .desp_h_in(cfg_desp), .dur_h_in(cfg_dur),
        .desp_h(desp_h), .dormir_h(dormir_h),
        .despierto(despierto), .trig_dormir(trig_dormir), .fin_dia(fin_dia)
    );

    //--------------------------------------------------------------------------
    // Programadores de habitos (0 agua, 1 pausa, 2 pantalla, 3 dormir)
    //--------------------------------------------------------------------------
    // Base de tiempo de los habitos: en DEMO cuentan segundos del RTC
    // (congelados durante el avance rapido); en REAL y SIM, minutos.
    wire tick_hab = (MODO == 1) ? (tick_s & ~avance_rapido) : tick_min;

    wire [3:0]  hecho_v, fallo_v;
    wire [31:0] restante_hab;
    wire [3:0]  btn_ok = btn_pulso & {4{~modo_ajuste}};

    habit_sched #(.PERIODICO(1), .PERIODO_MIN(PA), .VENTANA_MIN(VA)) u_agua (
        .clk(clk), .rst(rst), .tick_min(tick_hab), .habilita(despierto), .disparo(1'b0),
        .boton(btn_ok[0]), .pendiente(pendientes[0]), .hecho_p(hecho_v[0]),
        .fallo_p(fallo_v[0]), .restante(restante_hab[7:0]));

    habit_sched #(.PERIODICO(1), .PERIODO_MIN(PP), .VENTANA_MIN(VP)) u_pausa (
        .clk(clk), .rst(rst), .tick_min(tick_hab), .habilita(despierto), .disparo(1'b0),
        .boton(btn_ok[1]), .pendiente(pendientes[1]), .hecho_p(hecho_v[1]),
        .fallo_p(fallo_v[1]), .restante(restante_hab[15:8]));

    habit_sched #(.PERIODICO(1), .PERIODO_MIN(PS), .VENTANA_MIN(VS)) u_pantalla (
        .clk(clk), .rst(rst), .tick_min(tick_hab), .habilita(despierto), .disparo(1'b0),
        .boton(btn_ok[2]), .pendiente(pendientes[2]), .hecho_p(hecho_v[2]),
        .fallo_p(fallo_v[2]), .restante(restante_hab[23:16]));

    habit_sched #(.PERIODICO(0), .PERIODO_MIN(1), .VENTANA_MIN(VD)) u_dormir (
        .clk(clk), .rst(rst), .tick_min(tick_hab), .habilita(1'b1), .disparo(trig_dormir),
        .boton(btn_ok[3]), .pendiente(pendientes[3]), .hecho_p(hecho_v[3]),
        .fallo_p(fallo_v[3]), .restante(restante_hab[31:24]));

    //--------------------------------------------------------------------------
    // Registro de cumplimiento y evaluacion diaria
    //--------------------------------------------------------------------------
    wire [31:0] hechos_hab, fallos_hab;
    wire [7:0]  hechos_ayer, fallos_ayer;
    wire        dia_exitoso, trk_ocupado;

    habit_tracker #(.EXITO_PCT(EXITO_PCT)) u_tracker (
        .clk(clk), .rst(rst), .hecho_p(hecho_v), .fallo_p(fallo_v), .fin_dia(fin_dia),
        .hechos_hoy(hechos_hoy), .fallos_hoy(fallos_hoy),
        .hechos_hab(hechos_hab), .fallos_hab(fallos_hab),
        .hechos_ayer(hechos_ayer), .fallos_ayer(fallos_ayer),
        .pct_ayer(pct_ayer), .racha(racha), .dia_exitoso(dia_exitoso),
        .eval_p(eval_dia), .ocupado(trk_ocupado)
    );

    //--------------------------------------------------------------------------
    // Maquinas de estado de animo y crecimiento
    //--------------------------------------------------------------------------
    wire animo_cambio, evoluciono;

    mood_fsm #(.SUBE_PCT(SUBE_PCT), .BAJA_PCT(BAJA_PCT)) u_mood (
        .clk(clk), .rst(rst), .eval_p(eval_dia), .pct(pct_ayer),
        .animo(animo), .cambio(animo_cambio));

    growth_fsm #(.DIAS_BABY(DIAS_BABY), .DIAS_YOUNG(DIAS_YOUNG), .DIAS_ADULT(DIAS_ADULT)) u_growth (
        .clk(clk), .rst(rst), .eval_p(eval_dia), .racha(racha),
        .etapa(etapa), .evoluciono(evoluciono));

    //--------------------------------------------------------------------------
    // Enlace UART con el ESP32
    //--------------------------------------------------------------------------
    wire trama_fin;

    habitpet_uart #(.CLK_HZ(CLK_HZ), .BAUD(BAUD)) u_uart (
        .clk(clk), .rst(rst), .enviar(tick_trama),
        .hora(hora), .minuto(minuto), .segundo(segundo),
        .animo(animo), .etapa(etapa), .despierto(despierto), .dia_exitoso(dia_exitoso),
        .pendientes(pendientes), .pct_ayer(pct_ayer), .racha(racha),
        .hechos_hoy(hechos_hoy), .fallos_hoy(fallos_hoy),
        .desp_h(desp_h), .dormir_h(dormir_h),
        .hechos_hab(hechos_hab), .fallos_hab(fallos_hab), .restante_hab(restante_hab),
        .tx(uart_txd), .ocupado(uart_ocupado), .trama_fin(trama_fin)
    );

    //--------------------------------------------------------------------------
    // LEDs de recordatorio: encendido fijo mientras esta pendiente y
    // parpadeo (con el latido) en los 2 ultimos minutos de la ventana.
    //--------------------------------------------------------------------------
    integer i;
    always @(posedge clk) begin
        if (rst) led_habito <= 4'd0;
        else begin
            for (i = 0; i < 4; i = i + 1)
                led_habito[i] <= pendientes[i] &
                                 ((restante_hab[8*i +: 8] > 8'd2) | latido);
        end
    end

endmodule
