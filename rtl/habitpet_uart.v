//==============================================================================
// Proyecto    : HabitPet - Mascota virtual "Loti"
// Archivo     : habitpet_uart.v
//------------------------------------------------------------------------------
// Descripcion:
//   Empaquetador de tramas FPGA -> ESP32. Con cada pulso 'enviar' (si no hay
//   una trama en curso) toma una FOTO de todas las entradas y la transmite
//   byte a byte con uart_tx (115 200 baud, 8N1). La foto evita que la trama
//   mezcle datos de instantes distintos.
//
//   TRAMA (26 bytes):
//   Byte | Contenido
//   -----+----------------------------------------------------------------
//     0  | 0xA5  inicio de trama (SOF)
//     1  | hora (0-23)
//     2  | minuto (0-59)
//     3  | segundo (0-59)
//     4  | estado: [1:0] animo  [3:2] etapa  [4] despierto  [5] ayer exitoso
//     5  | pendientes: [0] agua [1] pausa [2] pantalla [3] dormir
//     6  | porcentaje del ultimo dia (0-100)
//     7  | racha de dias exitosos
//     8  | habitos cumplidos hoy (total)
//     9  | habitos no cumplidos hoy (total)
//    10  | hora de despertar
//    11  | hora de dormir
//  12-15 | cumplidos hoy por habito   (agua, pausa, pantalla, dormir)
//  16-19 | no cumplidos hoy por habito
//  20-23 | minutos restantes de cada recordatorio (0 = sin recordatorio)
//    24  | checksum = XOR de los bytes 1..23
//    25  | 0x5A  fin de trama (EOF)
//
//   Duracion: 26 bytes * 10 bits / 115 200 = 2.26 ms (se envian 10 tramas/s).
//
//   Implementacion: los 23 bytes de datos se cargan en un registro de 184 bits
//   que se desplaza 8 bits por byte enviado: no hace falta un multiplexor
//   ancho de 26 entradas (menos logica y mejor temporizacion).
//==============================================================================
`timescale 1ns/1ps

module habitpet_uart #(
    parameter integer CLK_HZ = 50_000_000,
    parameter integer BAUD   = 115_200
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        enviar,        // pulso: enviar una trama
    input  wire [4:0]  hora,
    input  wire [5:0]  minuto,
    input  wire [5:0]  segundo,
    input  wire [1:0]  animo,
    input  wire [1:0]  etapa,
    input  wire        despierto,
    input  wire        dia_exitoso,
    input  wire [3:0]  pendientes,
    input  wire [6:0]  pct_ayer,
    input  wire [7:0]  racha,
    input  wire [7:0]  hechos_hoy,
    input  wire [7:0]  fallos_hoy,
    input  wire [4:0]  desp_h,
    input  wire [4:0]  dormir_h,
    input  wire [31:0] hechos_hab,
    input  wire [31:0] fallos_hab,
    input  wire [31:0] restante_hab,
    output wire        tx,            // linea serie
    output reg         ocupado,       // 1 = trama en curso
    output reg         trama_fin      // pulso: trama completa enviada
);

    localparam [7:0] SOF = 8'hA5;
    localparam [7:0] EOF = 8'h5A;
    localparam [4:0] IDX_CHK = 5'd24;
    localparam [4:0] IDX_EOF = 5'd25;

    //--------------------------------------------------------------------------
    // Carga util: byte 1 en los bits [7:0], byte 23 en los bits [183:176]
    //--------------------------------------------------------------------------
    wire [183:0] carga = {
        restante_hab,                                   // bytes 20..23
        fallos_hab,                                     // bytes 16..19
        hechos_hab,                                     // bytes 12..15
        {3'b000, dormir_h},                             // byte 11
        {3'b000, desp_h},                               // byte 10
        fallos_hoy,                                     // byte 9
        hechos_hoy,                                     // byte 8
        racha,                                          // byte 7
        {1'b0, pct_ayer},                               // byte 6
        {4'b0000, pendientes},                          // byte 5
        {2'b00, dia_exitoso, despierto, etapa, animo},  // byte 4
        {2'b00, segundo},                               // byte 3
        {2'b00, minuto},                                // byte 2
        {3'b000, hora}                                  // byte 1
    };

    localparam [1:0] S_REPOSO = 2'd0,
                     S_CARGA  = 2'd1,
                     S_INICIO = 2'd2,
                     S_ESPERA = 2'd3;

    reg [1:0]   estado;
    reg [183:0] foto;          // foto de los datos (registro de desplazamiento)
    reg [4:0]   idx;           // indice del byte 0..25
    reg [7:0]   byte_act;      // byte en transmision
    reg [7:0]   chk;           // checksum acumulado
    reg         tx_ini;        // pulso de inicio hacia uart_tx
    wire        tx_ocupado, tx_fin;

    uart_tx #(.CLK_HZ(CLK_HZ), .BAUD(BAUD)) u_tx (
        .clk(clk), .rst(rst), .inicio(tx_ini), .dato(byte_act),
        .tx(tx), .ocupado(tx_ocupado), .fin(tx_fin)
    );

    always @(posedge clk) begin
        if (rst) begin
            estado    <= S_REPOSO;
            foto      <= 184'd0;
            idx       <= 5'd0;
            byte_act  <= 8'd0;
            chk       <= 8'd0;
            tx_ini    <= 1'b0;
            ocupado   <= 1'b0;
            trama_fin <= 1'b0;
        end else begin
            tx_ini    <= 1'b0;
            trama_fin <= 1'b0;
            case (estado)
                S_REPOSO: begin
                    if (enviar) begin
                        foto    <= carga;          // foto coherente
                        chk     <= 8'd0;
                        idx     <= 5'd0;
                        ocupado <= 1'b1;
                        estado  <= S_CARGA;
                    end
                end

                S_CARGA: begin                     // seleccionar el byte
                    if (idx == 5'd0)           byte_act <= SOF;
                    else if (idx == IDX_CHK)   byte_act <= chk;
                    else if (idx == IDX_EOF)   byte_act <= EOF;
                    else                       byte_act <= foto[7:0];
                    estado <= S_INICIO;
                end

                S_INICIO: begin                    // pulso de inicio (1 ciclo)
                    tx_ini <= 1'b1;
                    estado <= S_ESPERA;
                end

                S_ESPERA: begin                    // esperar fin del byte
                    if (tx_fin) begin
                        if (idx != 5'd0 && idx < IDX_CHK) begin
                            chk  <= chk ^ byte_act;
                            foto <= {8'h00, foto[183:8]};
                        end
                        if (idx == IDX_EOF) begin
                            ocupado   <= 1'b0;
                            trama_fin <= 1'b1;
                            estado    <= S_REPOSO;
                        end else begin
                            idx    <= idx + 5'd1;
                            estado <= S_CARGA;
                        end
                    end
                end

                default: estado <= S_REPOSO;
            endcase
        end
    end

endmodule
