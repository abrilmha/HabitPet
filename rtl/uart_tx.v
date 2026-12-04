//==============================================================================
// Proyecto    : HabitPet - Mascota virtual "Loti"
// Archivo     : uart_tx.v
//------------------------------------------------------------------------------
// Descripcion:
//   Transmisor UART, formato 8N1 (1 bit de inicio, 8 de datos LSB primero,
//   sin paridad, 1 bit de parada). Linea en reposo = 1.
//
//   Ciclos por bit: CPB = round(CLK_HZ / BAUD)
//     50 MHz / 115 200 = 434.03 -> CPB = 434 -> 115 207 baud (error 0.006 %)
//
//   Protocolo de uso:
//     - Con ocupado = 0 se coloca 'dato' y se da un pulso en 'inicio'.
//     - 'ocupado' se mantiene en 1 durante la trama.
//     - 'fin' pulsa 1 ciclo al terminar el bit de parada.
//
//   Maquina de estados: REPOSO -> INICIO -> DATOS (x8) -> PARADA -> REPOSO
//   Salida 'tx' registrada (sin glitches).
//==============================================================================
`timescale 1ns/1ps

module uart_tx #(
    parameter integer CLK_HZ = 50_000_000,
    parameter integer BAUD   = 115_200
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       inicio,      // pulso: iniciar transmision
    input  wire [7:0] dato,        // byte a transmitir
    output reg        tx,          // linea serie (hacia RX del ESP32)
    output reg        ocupado,     // 1 = transmitiendo
    output reg        fin          // pulso: byte terminado
);

    localparam integer CPB = (CLK_HZ + BAUD/2) / BAUD;          // ciclos por bit
    localparam integer WC  = (CPB > 1) ? $clog2(CPB) : 1;

    localparam [1:0] S_REPOSO = 2'd0,
                     S_INICIO = 2'd1,
                     S_DATOS  = 2'd2,
                     S_PARADA = 2'd3;

    reg [1:0]    estado;
    reg [WC-1:0] cnt;              // contador de ciclos dentro del bit
    reg [2:0]    nbit;             // indice del bit de datos
    reg [7:0]    sh;               // registro de desplazamiento

    wire fin_bit = (cnt == CPB-1);

    always @(posedge clk) begin
        if (rst) begin
            estado  <= S_REPOSO;
            tx      <= 1'b1;
            ocupado <= 1'b0;
            fin     <= 1'b0;
            cnt     <= {WC{1'b0}};
            nbit    <= 3'd0;
            sh      <= 8'd0;
        end else begin
            fin <= 1'b0;
            case (estado)
                S_REPOSO: begin
                    tx   <= 1'b1;
                    cnt  <= {WC{1'b0}};
                    nbit <= 3'd0;
                    if (inicio) begin
                        sh      <= dato;
                        tx      <= 1'b0;           // bit de inicio
                        ocupado <= 1'b1;
                        estado  <= S_INICIO;
                    end else begin
                        ocupado <= 1'b0;
                    end
                end

                S_INICIO: begin
                    if (fin_bit) begin
                        cnt    <= {WC{1'b0}};
                        tx     <= sh[0];           // primer bit de datos (LSB)
                        estado <= S_DATOS;
                    end else cnt <= cnt + 1'b1;
                end

                S_DATOS: begin
                    if (fin_bit) begin
                        cnt <= {WC{1'b0}};
                        if (nbit == 3'd7) begin
                            tx     <= 1'b1;        // bit de parada
                            estado <= S_PARADA;
                        end else begin
                            nbit <= nbit + 3'd1;
                            sh   <= {1'b0, sh[7:1]};
                            tx   <= sh[1];         // siguiente bit
                        end
                    end else cnt <= cnt + 1'b1;
                end

                S_PARADA: begin
                    if (fin_bit) begin
                        cnt     <= {WC{1'b0}};
                        ocupado <= 1'b0;
                        fin     <= 1'b1;
                        estado  <= S_REPOSO;
                    end else cnt <= cnt + 1'b1;
                end

                default: estado <= S_REPOSO;
            endcase
        end
    end

endmodule
