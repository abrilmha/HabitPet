//==============================================================================
// Proyecto    : HabitPet - Mascota virtual "Loti"
// Archivo     : debounce.v
//------------------------------------------------------------------------------
// Descripcion:
//   Acondicionador de pulsador fisico:
//     1) Sincronizador de 2 flip-flops: la entrada externa es asincrona respecto
//        a clk; los dos registros reducen la probabilidad de metaestabilidad.
//     2) Filtro anti-rebote por contador: el nuevo nivel solo se acepta cuando
//        la entrada sincronizada se mantiene distinta del nivel actual durante
//        ESTABLE ciclos consecutivos. Cualquier rebote reinicia la cuenta.
//     3) Detector de flanco: genera 'pulso' (1 ciclo) al confirmarse la
//        pulsacion. Al soltar no se genera pulso.
//
// Parametros:
//   ESTABLE    : ciclos estables requeridos.
//                50 MHz * 20 ms = 1_000_000 (hardware) ; 4..8 (simulacion)
//   ACTIVO_BAJO: 1 si el pulsador da 0 al presionarse (KEY de la DE10-Lite y
//                pulsadores externos con pull-up). 0 si es activo en alto.
//
// Puertos:
//   btn_in : entrada cruda del pin (asincrona, con rebotes)
//   nivel  : 1 = pulsador presionado (limpio y sincronizado)
//   pulso  : pulso de 1 ciclo en el instante en que se confirma la pulsacion
//
// Latencia: 2 ciclos (sincronizador) + ESTABLE ciclos.
//==============================================================================
`timescale 1ns/1ps

module debounce #(
    parameter integer ESTABLE     = 1_000_000,
    parameter integer ACTIVO_BAJO = 1
)(
    input  wire clk,
    input  wire rst,
    input  wire btn_in,
    output reg  nivel,
    output reg  pulso
);

    localparam integer W = (ESTABLE > 1) ? $clog2(ESTABLE) : 1;
    localparam         REPOSO = (ACTIVO_BAJO != 0) ? 1'b1 : 1'b0; // nivel del pin sin presionar

    reg         s0, s1;         // sincronizador de 2 etapas
    reg [W-1:0] cnt;            // contador de estabilidad

    // Entrada sincronizada normalizada: 1 = presionado
    wire crudo = (ACTIVO_BAJO != 0) ? ~s1 : s1;

    always @(posedge clk) begin
        if (rst) begin
            s0    <= REPOSO;
            s1    <= REPOSO;
            cnt   <= {W{1'b0}};
            nivel <= 1'b0;
            pulso <= 1'b0;
        end else begin
            // Etapas del sincronizador
            s0 <= btn_in;
            s1 <= s0;

            pulso <= 1'b0;                      // por defecto no hay pulso

            if (crudo != nivel) begin
                // La entrada difiere del nivel aceptado: contar estabilidad
                if (cnt == ESTABLE-1) begin
                    cnt   <= {W{1'b0}};
                    nivel <= crudo;             // se acepta el nuevo nivel
                    pulso <= crudo;             // pulso solo al presionar
                end else begin
                    cnt <= cnt + 1'b1;
                end
            end else begin
                cnt <= {W{1'b0}};               // rebote o reposo: reiniciar
            end
        end
    end

endmodule
