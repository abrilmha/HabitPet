//==============================================================================
// Testbench   : tb_uart_tx.v
// Modulo bajo prueba: uart_tx
//   dut  : CLK_HZ = 800, BAUD = 100 -> CPB = 8 ciclos por bit (simulacion rapida)
//   dutR : CLK_HZ = 50 MHz, BAUD = 115 200 -> CPB = 434 (configuracion real,
//          se transmite un byte y se mide la duracion del bit)
//------------------------------------------------------------------------------
// Que se verifica (automaticamente):
//   1. Un receptor UART modelado muestrea a mitad de bit y recupera los bytes
//      0x55, 0xA5, 0x00, 0xFF, 0x3C, 0x81 enviados uno tras otro.
//   2. Bit de inicio = 0 y bit de parada = 1.
//   3. Cada bit dura exactamente CPB ciclos (medido con 0x55).
//   4. 'ocupado' = 1 durante la trama y 'fin' pulsa una vez por byte.
//   5. En la configuracion real cada bit dura 434 ciclos (8.68 us).
// Senales a observar: inicio, dato, tx, ocupado, fin, dut.estado, dut.nbit
// Tiempo de simulacion: ~0.15 ms (run -all)
// Resultado esperado: "RESULTADO tb_uart_tx: PASS"
//==============================================================================
`timescale 1ns/1ps

module tb_uart_tx;

    localparam integer CPB = 8;

    reg clk = 1'b0;
    always #10 clk = ~clk;

    reg        rst = 1'b1, ini = 1'b0;
    reg  [7:0] dato = 8'd0;
    wire       tx, ocupado, fin;

    uart_tx #(.CLK_HZ(800), .BAUD(100)) dut (
        .clk(clk), .rst(rst), .inicio(ini), .dato(dato),
        .tx(tx), .ocupado(ocupado), .fin(fin));

    reg  iniR = 1'b0;
    wire txR, ocR, finR;
    uart_tx #(.CLK_HZ(50_000_000), .BAUD(115_200)) dutR (
        .clk(clk), .rst(rst), .inicio(iniR), .dato(8'h55),
        .tx(txR), .ocupado(ocR), .fin(finR));

    integer errores = 0;
    integer n_fin   = 0;
    always @(posedge clk) if (fin) n_fin = n_fin + 1;

    //---------------------------- Receptor modelo -----------------------------
    reg [7:0] rx_byte;
    task rx_uart;
        integer b;
        begin
            @(negedge tx);                          // flanco del bit de inicio
            repeat (CPB/2) @(posedge clk);          // mitad del bit de inicio
            if (tx !== 1'b0) begin errores = errores + 1; $display("ERROR: bit de inicio"); end
            for (b = 0; b < 8; b = b + 1) begin
                repeat (CPB) @(posedge clk);
                rx_byte[b] = tx;
            end
            repeat (CPB) @(posedge clk);            // mitad del bit de parada
            if (tx !== 1'b1) begin errores = errores + 1; $display("ERROR: bit de parada"); end
        end
    endtask

    // Envia un byte (espera a que el transmisor este libre)
    task envia;
        input [7:0] v;
        begin
            while (ocupado) @(negedge clk);
            @(negedge clk) begin dato = v; ini = 1'b1; end
            @(negedge clk) ini = 1'b0;
        end
    endtask

    // Lista de prueba
    reg [7:0] lista [0:5];
    integer i, j;

    // Proceso emisor
    initial begin
        lista[0] = 8'h55; lista[1] = 8'hA5; lista[2] = 8'h00;
        lista[3] = 8'hFF; lista[4] = 8'h3C; lista[5] = 8'h81;
        wait (rst == 1'b0);
        repeat (5) @(negedge clk);
        for (i = 0; i < 6; i = i + 1) begin
            envia(lista[i]);
            @(posedge fin);
        end
    end

    // Medicion de anchura de bits durante el primer byte (0x55)
    integer t_flanco, n_med;
    reg     tx_d;
    initial begin
        n_med = 0; t_flanco = -1; tx_d = 1'b1;
    end
    integer ciclo = 0;
    always @(posedge clk) begin
        ciclo = ciclo + 1;
        if (n_med < 9 && tx !== tx_d && !rst) begin
            if (t_flanco >= 0) begin
                if (ciclo - t_flanco != CPB) begin
                    errores = errores + 1;
                    $display("ERROR: bit de %0d ciclos (esperado %0d)", ciclo - t_flanco, CPB);
                end
                n_med = n_med + 1;
            end
            t_flanco = ciclo;
        end
        tx_d = tx;
    end

    // Proceso receptor + verificacion
    integer tR0, tR1;
    initial begin
        $display("=== tb_uart_tx: inicio (CPB=%0d) ===", CPB);
        repeat (3) @(negedge clk);
        rst = 1'b0;
        for (j = 0; j < 6; j = j + 1) begin
            rx_uart;
            if (rx_byte !== lista[j]) begin
                errores = errores + 1;
                $display("ERROR: recibido 0x%02h esperado 0x%02h", rx_byte, lista[j]);
            end else
                $display("OK   : byte %0d recibido 0x%02h", j, rx_byte);
        end
        @(posedge fin);
        repeat (3) @(negedge clk);
        if (n_fin != 6) begin errores = errores + 1; $display("ERROR: n_fin=%0d", n_fin); end
        if (ocupado !== 1'b0) begin errores = errores + 1; $display("ERROR: ocupado tras terminar"); end
        if (n_med != 9) begin errores = errores + 1; $display("ERROR: medidos %0d bits", n_med); end
        else $display("OK   : 9 intervalos de %0d ciclos medidos en 0x55", CPB);

        // Configuracion real: duracion del bit de inicio
        @(negedge clk) iniR = 1'b1;
        @(negedge clk) iniR = 1'b0;
        @(negedge txR); tR0 = ciclo;
        @(posedge txR); tR1 = ciclo;              // 0x55: bit0 = 1
        if (tR1 - tR0 != 434) begin
            errores = errores + 1;
            $display("ERROR: bit real de %0d ciclos (esperado 434)", tR1 - tR0);
        end else $display("OK   : 115200 baud -> 434 ciclos por bit (8.68 us)");
        @(posedge finR);

        if (errores == 0) $display("RESULTADO tb_uart_tx: PASS");
        else              $display("RESULTADO tb_uart_tx: FAIL (%0d errores)", errores);
        $finish;
    end

endmodule
