//==============================================================================
// Proyecto    : HabitPet - Mascota virtual "Loti"
// Archivo     : mood_fsm.v
//------------------------------------------------------------------------------
// Descripcion:
//   Maquina de estados (Moore) del ANIMO de Loti. Independiente de la de
//   crecimiento. Se evalua una vez por dia, con el pulso eval_p de
//   habit_tracker, usando el porcentaje de cumplimiento del dia:
//
//        SAD(0) <-> TIRED(1) <-> NORMAL(2) <-> HAPPY(3)
//
//     pct >= SUBE_PCT (75 %)  -> sube un nivel   (HAPPY se mantiene)
//     pct <= BAJA_PCT (25 %)  -> baja un nivel   (SAD se mantiene)
//     25 % < pct < 75 %       -> se mantiene
//
//   Estado inicial (reset): NORMAL.
//   Codificacion binaria de 2 bits; es la misma que se envia por UART.
//   Estructura clasica: logica de estado siguiente (combinacional) + registro.
//==============================================================================
`timescale 1ns/1ps

module mood_fsm #(
    parameter integer SUBE_PCT = 75,
    parameter integer BAJA_PCT = 25
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       eval_p,      // pulso: dia evaluado
    input  wire [6:0] pct,         // porcentaje del dia (0..100)
    output reg  [1:0] animo,       // estado actual
    output reg        cambio       // pulso: el animo cambio
);

    localparam [1:0] SAD    = 2'd0,
                     TIRED  = 2'd1,
                     NORMAL = 2'd2,
                     HAPPY  = 2'd3;

    reg [1:0] sig;                 // estado siguiente

    //--------------------------------------------------------------------------
    // Logica de estado siguiente
    //--------------------------------------------------------------------------
    always @(*) begin
        sig = animo;
        if (eval_p) begin
            if (pct >= SUBE_PCT) begin
                case (animo)
                    SAD:     sig = TIRED;
                    TIRED:   sig = NORMAL;
                    NORMAL:  sig = HAPPY;
                    default: sig = HAPPY;
                endcase
            end else if (pct <= BAJA_PCT) begin
                case (animo)
                    HAPPY:   sig = NORMAL;
                    NORMAL:  sig = TIRED;
                    TIRED:   sig = SAD;
                    default: sig = SAD;
                endcase
            end
        end
    end

    //--------------------------------------------------------------------------
    // Registro de estado
    //--------------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            animo  <= NORMAL;
            cambio <= 1'b0;
        end else begin
            animo  <= sig;
            cambio <= (sig != animo);
        end
    end

endmodule
