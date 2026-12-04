//==============================================================================
// Proyecto    : HabitPet - Mascota virtual "Loti"
// Archivo     : HabitPet.v   (ENTIDAD DE NIVEL SUPERIOR EN QUARTUS)
// Plataforma  : Terasic DE10-Lite, Intel MAX 10 10M50DAF484C7G
//------------------------------------------------------------------------------
// Descripcion:
//   Envoltura de la tarjeta. Conecta habitpet_top con los pines fisicos y
//   genera la informacion de los displays de 7 segmentos y LEDs.
//
//   Displays (activos en bajo, HEXn[6:0] = g..a, HEXn[7] = punto decimal):
//     SW[9] = 0 : HH.MM.SS   (los puntos de HEX4 y HEX2 parpadean a 1 Hz)
//     SW[9] = 1 : PPP E RR   PPP = % del ultimo dia (sin ceros a la izquierda)
//                            E   = etapa: 'E' EGG, 'b' BABY, 'y' YOUNG, 'A' ADULT
//                            RR  = racha de dias exitosos (satura en 99)
//
//   LEDs:
//     LEDR[0] agua  LEDR[1] pausa  LEDR[2] pantalla  LEDR[3] dormir
//             (fijo = recordatorio pendiente; parpadeo = ultimos 2 minutos)
//     LEDR[5:4] animo  (00 SAD, 01 TIRED, 10 NORMAL, 11 HAPPY)
//     LEDR[7:6] etapa  (00 EGG, 01 BABY, 10 YOUNG, 11 ADULT)
//     LEDR[8]   despierto
//     LEDR[9]   LATIDO: indicador visible de funcionamiento (1 Hz)
//
//   Entradas:
//     KEY[0]       reset general (activo en bajo)
//     KEY[1]       ajuste de hora (con SW[7] = 1)
//     BTN_HAB_N[3:0] pulsadores externos en GPIO[3:0] (pull-up, activos en bajo)
//     SW[9:0]      configuracion (ver habitpet_top.v)
//   Salida:
//     UART_TXD     Arduino IO1 (ARDUINO_IO[1]) -> RX del ESP32 (3.3 V)
//
//   La conversion binario -> BCD (double dabble de 8 bits) y la decodificacion
//   de 7 segmentos estan segmentadas en 2 etapas de registros para no alargar
//   la ruta critica.
//
//   Parametro MODO: 0 = REAL, 1 = DEMO (1 min/s), 2 = SIM. Se puede cambiar en
//   Quartus con: set_parameter -name MODO 1  (archivo .qsf).
//==============================================================================
`timescale 1ns/1ps

module HabitPet #(
    parameter integer MODO = 1   // 0 = REAL, 1 = DEMO (presentacion), 2 = SIM
)(
    input  wire       MAX10_CLK1_50,
    input  wire [1:0] KEY,
    input  wire [9:0] SW,
    input  wire [3:0] BTN_HAB_N,
    output wire [9:0] LEDR,
    output reg  [7:0] HEX0,
    output reg  [7:0] HEX1,
    output reg  [7:0] HEX2,
    output reg  [7:0] HEX3,
    output reg  [7:0] HEX4,
    output reg  [7:0] HEX5,
    output wire       UART_TXD
);

    wire clk = MAX10_CLK1_50;

    //--------------------------------------------------------------------------
    // Nucleo HabitPet
    //--------------------------------------------------------------------------
    wire [3:0] led_habito, pendientes;
    wire       latido, despierto, eval_dia, uart_ocupado, vista;
    wire [1:0] animo, etapa;
    wire [4:0] hora, desp_h, dormir_h;
    wire [5:0] minuto, segundo;
    wire [6:0] pct_ayer;
    wire [7:0] racha, hechos_hoy, fallos_hoy;

    habitpet_top #(.MODO(MODO)) u_core (
        .clk(clk), .rst_n(KEY[0]), .key_ajuste_n(KEY[1]), .btn_n(BTN_HAB_N), .sw(SW),
        .uart_txd(UART_TXD), .led_habito(led_habito), .latido(latido),
        .pendientes(pendientes), .animo(animo), .etapa(etapa), .despierto(despierto),
        .hora(hora), .minuto(minuto), .segundo(segundo),
        .pct_ayer(pct_ayer), .racha(racha), .desp_h(desp_h), .dormir_h(dormir_h),
        .hechos_hoy(hechos_hoy), .fallos_hoy(fallos_hoy),
        .eval_dia(eval_dia), .uart_ocupado(uart_ocupado), .vista(vista)
    );

    assign LEDR = {latido, despierto, etapa, animo, led_habito};

    //--------------------------------------------------------------------------
    // Funciones auxiliares
    //--------------------------------------------------------------------------
    // Binario (0..255) -> 3 digitos BCD {centenas, decenas, unidades}
    function [11:0] bin_bcd;
        input [7:0] b;
        integer k;
        reg [19:0] s;
        begin
            s = {12'd0, b};
            for (k = 0; k < 8; k = k + 1) begin
                if (s[11:8]  >= 4'd5) s[11:8]  = s[11:8]  + 4'd3;
                if (s[15:12] >= 4'd5) s[15:12] = s[15:12] + 4'd3;
                if (s[19:16] >= 4'd5) s[19:16] = s[19:16] + 4'd3;
                s = s << 1;
            end
            bin_bcd = s[19:8];
        end
    endfunction

    // Digito -> segmentos {g,f,e,d,c,b,a}, activos en bajo
    function [6:0] seg7;
        input [3:0] d;
        begin
            case (d)
                4'd0: seg7 = 7'b1000000;
                4'd1: seg7 = 7'b1111001;
                4'd2: seg7 = 7'b0100100;
                4'd3: seg7 = 7'b0110000;
                4'd4: seg7 = 7'b0011001;
                4'd5: seg7 = 7'b0010010;
                4'd6: seg7 = 7'b0000010;
                4'd7: seg7 = 7'b1111000;
                4'd8: seg7 = 7'b0000000;
                4'd9: seg7 = 7'b0010000;
                default: seg7 = 7'b0111111;   // '-'
            endcase
        end
    endfunction

    // Letra de la etapa de crecimiento
    function [6:0] letra_etapa;
        input [1:0] e;
        begin
            case (e)
                2'd0: letra_etapa = 7'b0000110;   // E (EGG)
                2'd1: letra_etapa = 7'b0000011;   // b (BABY)
                2'd2: letra_etapa = 7'b0010001;   // y (YOUNG)
                default: letra_etapa = 7'b0001000; // A (ADULT)
            endcase
        end
    endfunction

    localparam [6:0] APAGADO = 7'b1111111;

    //--------------------------------------------------------------------------
    // Etapa 1: conversion a BCD (registrada)
    //--------------------------------------------------------------------------
    reg [11:0] bcd_h, bcd_m, bcd_s, bcd_p, bcd_r;
    reg        vista_r, latido_r;
    reg [1:0]  etapa_r;

    always @(posedge clk) begin
        bcd_h    <= bin_bcd({3'b000, hora});
        bcd_m    <= bin_bcd({2'b00, minuto});
        bcd_s    <= bin_bcd({2'b00, segundo});
        bcd_p    <= bin_bcd({1'b0, pct_ayer});
        bcd_r    <= bin_bcd((racha > 8'd99) ? 8'd99 : racha);
        vista_r  <= vista;
        latido_r <= latido;
        etapa_r  <= etapa;
    end

    //--------------------------------------------------------------------------
    // Etapa 2: patrones de 7 segmentos (registrados)
    //--------------------------------------------------------------------------
    always @(posedge clk) begin
        if (!vista_r) begin
            // Vista de hora HH.MM.SS
            HEX5 <= {1'b1,      seg7(bcd_h[7:4])};
            HEX4 <= {~latido_r, seg7(bcd_h[3:0])};
            HEX3 <= {1'b1,      seg7(bcd_m[7:4])};
            HEX2 <= {~latido_r, seg7(bcd_m[3:0])};
            HEX1 <= {1'b1,      seg7(bcd_s[7:4])};
            HEX0 <= {1'b1,      seg7(bcd_s[3:0])};
        end else begin
            // Vista de estadisticas: PPP E RR
            HEX5 <= {1'b1, (bcd_p[11:8] == 4'd0) ? APAGADO : seg7(bcd_p[11:8])};
            HEX4 <= {1'b1, (bcd_p[11:4] == 8'd0) ? APAGADO : seg7(bcd_p[7:4])};
            HEX3 <= {1'b1, seg7(bcd_p[3:0])};
            HEX2 <= {1'b1, letra_etapa(etapa_r)};
            HEX1 <= {1'b1, seg7(bcd_r[7:4])};
            HEX0 <= {1'b1, seg7(bcd_r[3:0])};
        end
    end

endmodule
