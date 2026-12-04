//==============================================================================
// Testbench   : tb_HabitPet.v
// Modulo bajo prueba: HabitPet (nivel tarjeta) con MODO = 2 (SIM)
//------------------------------------------------------------------------------
// Que se verifica (automaticamente):
//   1. Con SW[7] = 1 (ajuste) el reloj queda en 07:00:00 y los displays
//      muestran "07 00 00"  (HEX[6:0]: 40 78 40 40 40 40).
//   2. KEY1 con SW[8] = 0 -> 08:00:00 (HEX4 = '8').
//   3. KEY1 con SW[8] = 1 -> 08:10:00 (HEX3 = '1').
//   4. SW[9] = 1 -> vista de estadisticas "  0 E 00":
//      HEX5 = HEX4 = apagado, HEX3 = '0', HEX2 = 'E', HEX1 = HEX0 = '0'.
//   5. LEDs: animo NORMAL (LEDR[5:4] = 10), etapa EGG (LEDR[7:6] = 00),
//      despierto (LEDR[8] = 1, despertar 0 h, dormir 19 h), sin
//      recordatorios (LEDR[3:0] = 0) y latido LEDR[9] parpadeando.
//   6. Al salir del ajuste el reloj avanza y UART_TXD transmite (hay flancos).
// Senales a observar: KEY, SW, HEX0..HEX5, LEDR, UART_TXD
// Tiempo de simulacion: ~0.3 ms (run -all)
// Resultado esperado: "RESULTADO tb_HabitPet: PASS"
//==============================================================================
`timescale 1ns/1ps

module tb_HabitPet;

    reg clk = 1'b0;
    always #10 clk = ~clk;

    reg  [1:0] KEY = 2'b10;           // KEY0 = 0 (reset), KEY1 = 1
    reg  [9:0] SW  = 10'b0;
    reg  [3:0] BTN = 4'b1111;
    wire [9:0] LEDR;
    wire [7:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5;
    wire       UART_TXD;

    HabitPet #(.MODO(2)) dut (
        .MAX10_CLK1_50(clk), .KEY(KEY), .SW(SW), .BTN_HAB_N(BTN),
        .LEDR(LEDR), .HEX0(HEX0), .HEX1(HEX1), .HEX2(HEX2),
        .HEX3(HEX3), .HEX4(HEX4), .HEX5(HEX5), .UART_TXD(UART_TXD));

    integer errores = 0;

    task verifica_hex;
        input [6:0] e5, e4, e3, e2, e1, e0;
        input [8*24-1:0] txt;
        begin
            if (HEX5[6:0] !== e5 || HEX4[6:0] !== e4 || HEX3[6:0] !== e3 ||
                HEX2[6:0] !== e2 || HEX1[6:0] !== e1 || HEX0[6:0] !== e0) begin
                errores = errores + 1;
                $display("ERROR (%0s): HEX = %h %h %h %h %h %h  esperado %h %h %h %h %h %h", txt,
                         HEX5[6:0], HEX4[6:0], HEX3[6:0], HEX2[6:0], HEX1[6:0], HEX0[6:0],
                         e5, e4, e3, e2, e1, e0);
            end else
                $display("OK   (%0s)", txt);
        end
    endtask

    task pulsa_key1;
        begin
            @(negedge clk) KEY[1] = 1'b0;
            repeat (20) @(negedge clk);
            KEY[1] = 1'b1;
            repeat (30) @(negedge clk);
        end
    endtask

    // Patrones de 7 segmentos (activos en bajo)
    localparam [6:0] D0 = 7'h40, D1 = 7'h79, D7 = 7'h78, D8 = 7'h00,
                     LE = 7'h06, OFF = 7'h7F;

    integer n_lat = 0, n_tx = 0;
    reg lat_d = 1'b0, tx_d = 1'b1;
    always @(posedge clk) begin
        if (LEDR[9] !== lat_d) n_lat = n_lat + 1;
        if (UART_TXD === 1'b0 && tx_d === 1'b1) n_tx = n_tx + 1;
        lat_d = LEDR[9];
        tx_d  = UART_TXD;
    end

    initial begin
        $display("=== tb_HabitPet: inicio ===");
        SW[7] = 1'b1;                       // modo ajuste desde el inicio
        repeat (20) @(negedge clk);
        KEY[0] = 1'b1;                      // soltar reset
        repeat (40) @(negedge clk);
        verifica_hex(D0, D7, D0, D0, D0, D0, "07:00:00 en ajuste");

        SW[8] = 1'b0; pulsa_key1;
        verifica_hex(D0, D8, D0, D0, D0, D0, "+1 h -> 08:00:00");

        SW[8] = 1'b1; pulsa_key1;
        verifica_hex(D0, D8, D1, D0, D0, D0, "+10 min -> 08:10:00");

        SW[9] = 1'b1; repeat (10) @(negedge clk);
        verifica_hex(OFF, OFF, D0, LE, D0, D0, "vista estadisticas");

        if (LEDR[5:4] !== 2'b10 || LEDR[7:6] !== 2'b00 || LEDR[8] !== 1'b1 || LEDR[3:0] !== 4'b0000) begin
            errores = errores + 1;
            $display("ERROR: LEDR = %b", LEDR);
        end else $display("OK   (LEDs animo/etapa/despierto)");

        repeat (1000) @(negedge clk);
        if (n_lat < 10) begin errores = errores + 1; $display("ERROR: latido (%0d)", n_lat); end
        else $display("OK   (latido: %0d conmutaciones)", n_lat);

        // Salir del ajuste: el reloj corre y la UART transmite
        SW[9] = 1'b0; SW[7] = 1'b0;
        repeat (12000) @(negedge clk);
        if (n_tx < 20) begin errores = errores + 1; $display("ERROR: UART sin actividad (%0d)", n_tx); end
        else $display("OK   (UART_TXD activo: %0d bits de inicio)", n_tx);
        if (HEX4[6:0] === D8 && HEX3[6:0] === D1 && HEX2[6:0] === D0) begin
            errores = errores + 1;
            $display("ERROR: el reloj no avanzo");
        end else $display("OK   (el reloj avanza fuera del ajuste)");

        if (errores == 0) $display("RESULTADO tb_HabitPet: PASS");
        else              $display("RESULTADO tb_HabitPet: FAIL (%0d errores)", errores);
        $finish;
    end

endmodule
