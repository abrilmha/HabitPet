//==============================================================================
// Proyecto    : HabitPet - Mascota virtual "Loti"
// Archivo     : clk_tick.v
// Plataforma  : Terasic DE10-Lite (Intel MAX 10 10M50DAF484C7G), clk = 50 MHz
// Herramientas: Active-HDL Student Edition / Quartus Prime Lite 21.1.1
//------------------------------------------------------------------------------
// Descripcion:
//   Generador de pulsos de habilitacion ("ticks").
//   IMPORTANTE: este modulo NO crea un reloj nuevo. Produce una senal 'tick'
//   que vale 1 durante UN solo ciclo de clk cada DIV ciclos. Todo el diseno
//   trabaja con el unico reloj de 50 MHz y usa estos pulsos como senales de
//   habilitacion (clock enable). Asi se evitan relojes derivados, se
//   simplifican las restricciones de temporizacion y no hay cruces de dominio.
//
//   Ejemplos de uso en HabitPet:
//     DIV = 50_000_000 -> 1 tick por segundo real          (modo REAL)
//     DIV =    833_333 -> 60 ticks por segundo (1 min/s)   (modo DEMO)
//     DIV =          1 -> 1 tick por ciclo                  (modo SIM)
//
// Parametros:
//   DIV : numero de ciclos de reloj entre dos ticks (DIV >= 1).
//
// Puertos:
//   clk  : reloj principal (50 MHz).
//   rst  : reset sincrono, activo en alto.
//   en   : habilitacion. Con en=0 el contador se congela y no hay ticks.
//   tick : pulso de 1 ciclo cada DIV ciclos (registrado, sin glitches).
//
// Temporizacion: la unica logica es un contador de W bits y un comparador de
// igualdad con una constante; es trivialmente rapido para 50 MHz.
//==============================================================================
`timescale 1ns/1ps

module clk_tick #(
    parameter integer DIV = 50_000_000      // ciclos por tick
)(
    input  wire clk,
    input  wire rst,
    input  wire en,
    output reg  tick
);

    // Ancho minimo del contador para representar 0 .. DIV-1.
    // Si DIV = 1 se usa 1 bit (el contador queda siempre en 0).
    localparam integer W = (DIV > 1) ? $clog2(DIV) : 1;

    reg [W-1:0] cnt;    // contador de ciclos

    always @(posedge clk) begin
        if (rst) begin
            cnt  <= {W{1'b0}};
            tick <= 1'b0;
        end else if (!en) begin
            // Pausa: se conserva la cuenta y no se generan pulsos
            tick <= 1'b0;
        end else if (cnt == DIV-1) begin
            // Fin del periodo: reinicia la cuenta y emite el pulso
            cnt  <= {W{1'b0}};
            tick <= 1'b1;
        end else begin
            cnt  <= cnt + 1'b1;
            tick <= 1'b0;
        end
    end

endmodule
