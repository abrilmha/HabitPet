//==============================================================================
// Proyecto    : HabitPet - Mascota virtual "Loti"
// Archivo     : habit_tracker.v
//------------------------------------------------------------------------------
// Descripcion:
//   Registro de cumplimiento de habitos y evaluacion diaria.
//
//   1) Contadores del dia en curso (saturan en 255):
//        hechos_hoy / fallos_hoy           : totales
//        hechos_hab / fallos_hab [8*i+:8]  : por habito (0 agua, 1 pausa,
//                                            2 pantalla, 3 dormir)
//      Varios pulsos en el mismo ciclo se suman correctamente (contador de
//      unos de 4 bits).
//
//   2) Al recibir 'fin_dia' (hora de despertar):
//        - Se guardan los totales en hechos_ayer / fallos_ayer y los
//          contadores del dia arrancan en 0 (un pulso que llegue en ese mismo
//          ciclo ya cuenta para el dia nuevo).
//        - Se calcula   pct = floor(hechos * 100 / (hechos + fallos))
//          con un DIVISOR SECUENCIAL restaurador de 15 iteraciones (1 bit por
//          ciclo). No se usa el operador '/' combinacional, que generaria una
//          ruta critica larga e impediria cerrar timing a 50 MHz.
//          hechos*100 se calcula con desplazamientos: x*64 + x*32 + x*4.
//        - Dia exitoso si pct >= EXITO_PCT. La racha sube 1 (satura en 255)
//          o vuelve a 0.
//        - Se emite 'eval_p' (1 ciclo) cuando pct_ayer, racha y dia_exitoso
//          ya estan actualizados: mood_fsm y growth_fsm lo usan.
//      Si no hubo ningun habito evaluado (0/0) el porcentaje es 0.
//
//   Latencia de la evaluacion: 1 (MUL) + 15 (DIV) + 1 (UPD) + 1 (OUT) ciclos.
//==============================================================================
`timescale 1ns/1ps

module habit_tracker #(
    parameter integer EXITO_PCT = 75
)(
    input  wire        clk,
    input  wire        rst,
    input  wire [3:0]  hecho_p,      // pulsos de habito cumplido (uno por habito)
    input  wire [3:0]  fallo_p,      // pulsos de habito vencido
    input  wire        fin_dia,      // pulso de cierre de dia
    output reg  [7:0]  hechos_hoy,
    output reg  [7:0]  fallos_hoy,
    output reg  [31:0] hechos_hab,
    output reg  [31:0] fallos_hab,
    output reg  [7:0]  hechos_ayer,
    output reg  [7:0]  fallos_ayer,
    output reg  [6:0]  pct_ayer,     // 0..100 %
    output reg  [7:0]  racha,        // dias exitosos consecutivos
    output reg         dia_exitoso,  // resultado del ultimo dia evaluado
    output reg         eval_p,       // pulso: evaluacion lista
    output wire        ocupado       // 1 mientras se calcula
);

    //--------------------------------------------------------------------------
    // Suma saturada de 8 bits + 3 bits
    //--------------------------------------------------------------------------
    function [7:0] suma_sat;
        input [7:0] a;
        input [2:0] b;
        reg   [8:0] s;
        begin
            s = {1'b0, a} + {6'b000000, b};
            suma_sat = s[8] ? 8'hFF : s[7:0];
        end
    endfunction

    // Numero de pulsos simultaneos (0..4)
    wire [2:0] n_hechos = {2'b00, hecho_p[0]} + {2'b00, hecho_p[1]} +
                          {2'b00, hecho_p[2]} + {2'b00, hecho_p[3]};
    wire [2:0] n_fallos = {2'b00, fallo_p[0]} + {2'b00, fallo_p[1]} +
                          {2'b00, fallo_p[2]} + {2'b00, fallo_p[3]};

    //--------------------------------------------------------------------------
    // Contadores del dia
    //--------------------------------------------------------------------------
    integer i;
    always @(posedge clk) begin
        if (rst) begin
            hechos_hoy <= 8'd0;
            fallos_hoy <= 8'd0;
            hechos_hab <= 32'd0;
            fallos_hab <= 32'd0;
        end else if (fin_dia) begin
            // Nuevo dia: se arranca con los pulsos de este mismo ciclo
            hechos_hoy <= {5'd0, n_hechos};
            fallos_hoy <= {5'd0, n_fallos};
            for (i = 0; i < 4; i = i + 1) begin
                hechos_hab[8*i +: 8] <= {7'd0, hecho_p[i]};
                fallos_hab[8*i +: 8] <= {7'd0, fallo_p[i]};
            end
        end else begin
            hechos_hoy <= suma_sat(hechos_hoy, n_hechos);
            fallos_hoy <= suma_sat(fallos_hoy, n_fallos);
            for (i = 0; i < 4; i = i + 1) begin
                hechos_hab[8*i +: 8] <= suma_sat(hechos_hab[8*i +: 8], {2'b00, hecho_p[i]});
                fallos_hab[8*i +: 8] <= suma_sat(fallos_hab[8*i +: 8], {2'b00, fallo_p[i]});
            end
        end
    end

    //--------------------------------------------------------------------------
    // Maquina de evaluacion diaria con divisor secuencial
    //--------------------------------------------------------------------------
    localparam [2:0] S_IDLE = 3'd0,
                     S_MUL  = 3'd1,
                     S_DIV  = 3'd2,
                     S_UPD  = 3'd3,
                     S_OUT  = 3'd4;

    reg [2:0]  estado;
    reg [7:0]  h_lat, f_lat;     // totales congelados del dia evaluado
    reg [14:0] dvd;              // dividendo / cociente (hechos*100 <= 25500)
    reg [8:0]  dvs;              // divisor (hechos+fallos <= 510)
    reg [9:0]  resto;            // resto parcial
    reg [3:0]  iter;             // iteracion 0..14

    // Paso del divisor restaurador: desplazar y restar si cabe
    wire [9:0] resto_sh = {resto[8:0], dvd[14]};
    wire       cabe     = (resto_sh >= {1'b0, dvs});
    wire [9:0] resto_rs = resto_sh - {1'b0, dvs};

    assign ocupado = (estado != S_IDLE);

    always @(posedge clk) begin
        if (rst) begin
            estado      <= S_IDLE;
            h_lat       <= 8'd0;
            f_lat       <= 8'd0;
            dvd         <= 15'd0;
            dvs         <= 9'd0;
            resto       <= 10'd0;
            iter        <= 4'd0;
            hechos_ayer <= 8'd0;
            fallos_ayer <= 8'd0;
            pct_ayer    <= 7'd0;
            racha       <= 8'd0;
            dia_exitoso <= 1'b0;
            eval_p      <= 1'b0;
        end else begin
            eval_p <= 1'b0;
            case (estado)
                S_IDLE: begin
                    if (fin_dia) begin
                        h_lat       <= hechos_hoy;
                        f_lat       <= fallos_hoy;
                        hechos_ayer <= hechos_hoy;
                        fallos_ayer <= fallos_hoy;
                        estado      <= S_MUL;
                    end
                end

                S_MUL: begin
                    // hechos * 100 = hechos*64 + hechos*32 + hechos*4
                    dvd   <= ({7'd0, h_lat} << 6) + ({7'd0, h_lat} << 5) + ({7'd0, h_lat} << 2);
                    dvs   <= {1'b0, h_lat} + {1'b0, f_lat};
                    resto <= 10'd0;
                    iter  <= 4'd0;
                    if (h_lat == 8'd0) begin
                        dvd    <= 15'd0;      // 0 % (incluye el caso 0/0)
                        estado <= S_UPD;
                    end else begin
                        estado <= S_DIV;
                    end
                end

                S_DIV: begin
                    if (cabe) begin
                        resto <= resto_rs;
                        dvd   <= {dvd[13:0], 1'b1};
                    end else begin
                        resto <= resto_sh;
                        dvd   <= {dvd[13:0], 1'b0};
                    end
                    iter <= iter + 4'd1;
                    if (iter == 4'd14) estado <= S_UPD;
                end

                S_UPD: begin
                    pct_ayer <= dvd[6:0];                     // cociente <= 100
                    if (dvd[6:0] >= EXITO_PCT) begin
                        dia_exitoso <= 1'b1;
                        racha       <= (racha == 8'hFF) ? 8'hFF : racha + 8'd1;
                    end else begin
                        dia_exitoso <= 1'b0;
                        racha       <= 8'd0;
                    end
                    estado <= S_OUT;
                end

                S_OUT: begin
                    eval_p <= 1'b1;
                    estado <= S_IDLE;
                end

                default: estado <= S_IDLE;
            endcase
        end
    end

endmodule
