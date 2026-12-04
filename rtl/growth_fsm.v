//==============================================================================
// Proyecto    : HabitPet - Mascota virtual "Loti"
// Archivo     : growth_fsm.v
//------------------------------------------------------------------------------
// Descripcion:
//   Maquina de estados del CRECIMIENTO de Loti, independiente de la de animo.
//
//        EGG(0) --racha>=3--> BABY(1) --racha>=7--> YOUNG(2) --racha>=14--> ADULT(3)
//
//   - Se evalua con eval_p (una vez por dia) usando la racha de dias
//     exitosos consecutivos calculada por habit_tracker.
//   - Sin regresiones: si la racha se rompe, la etapa se conserva; para
//     llegar a la siguiente hace falta una nueva racha del tamano indicado.
//   - Avanza como maximo una etapa por evaluacion (la racha crece de uno en
//     uno, asi que nunca hace falta saltar etapas).
//   Estado inicial: EGG.
//==============================================================================
`timescale 1ns/1ps

module growth_fsm #(
    parameter integer DIAS_BABY  = 3,
    parameter integer DIAS_YOUNG = 7,
    parameter integer DIAS_ADULT = 14
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       eval_p,      // pulso: dia evaluado
    input  wire [7:0] racha,       // dias exitosos consecutivos
    output reg  [1:0] etapa,       // etapa actual
    output reg        evoluciono   // pulso: cambio de etapa
);

    localparam [1:0] EGG   = 2'd0,
                     BABY  = 2'd1,
                     YOUNG = 2'd2,
                     ADULT = 2'd3;

    reg [1:0] sig;

    // Logica de estado siguiente (solo transiciones hacia adelante)
    always @(*) begin
        sig = etapa;
        if (eval_p) begin
            case (etapa)
                EGG:     if (racha >= DIAS_BABY)  sig = BABY;
                BABY:    if (racha >= DIAS_YOUNG) sig = YOUNG;
                YOUNG:   if (racha >= DIAS_ADULT) sig = ADULT;
                default: sig = ADULT;             // ADULT es estado final
            endcase
        end
    end

    // Registro de estado
    always @(posedge clk) begin
        if (rst) begin
            etapa      <= EGG;
            evoluciono <= 1'b0;
        end else begin
            etapa      <= sig;
            evoluciono <= (sig != etapa);
        end
    end

endmodule
