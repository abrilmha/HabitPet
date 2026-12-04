//==============================================================================
// Testbench   : tb_habitpet_uart.v
// Modulo bajo prueba: habitpet_uart (+ uart_tx) con CPB = 8 ciclos por bit
//------------------------------------------------------------------------------
// Que se verifica (automaticamente):
//   1. Se reciben 26 bytes que coinciden con la trama esperada construida en
//      el testbench a partir de los mismos datos (SOF, campos, checksum, EOF).
//   2. El checksum es el XOR de los bytes 1..23.
//   3. La foto: los datos se cambian a mitad de trama y la trama enviada no
//      cambia.
//   4. Pulsos 'enviar' durante una trama se ignoran (solo 1 trama_fin).
//   5. Una segunda trama con otros datos tambien es correcta.
// Senales a observar: enviar, tx, ocupado, trama_fin, dut.estado, dut.idx,
//   dut.byte_act, dut.chk
// Tiempo de simulacion: ~90 us (run -all)
// Resultado esperado: "RESULTADO tb_habitpet_uart: PASS"
//==============================================================================
`timescale 1ns/1ps

module tb_habitpet_uart;

    localparam integer CPB = 8;

    reg clk = 1'b0;
    always #10 clk = ~clk;

    reg         rst = 1'b1, enviar = 1'b0;
    reg  [4:0]  hora = 0;   reg [5:0] minuto = 0, segundo = 0;
    reg  [1:0]  animo = 0, etapa = 0;
    reg         despierto = 0, exitoso = 0;
    reg  [3:0]  pend = 0;
    reg  [6:0]  pct = 0;
    reg  [7:0]  racha = 0, hhoy = 0, fhoy = 0;
    reg  [4:0]  desp = 0, dorm = 0;
    reg  [31:0] hhab = 0, fhab = 0, rhab = 0;
    wire        tx, ocupado, trama_fin;

    habitpet_uart #(.CLK_HZ(800), .BAUD(100)) dut (
        .clk(clk), .rst(rst), .enviar(enviar),
        .hora(hora), .minuto(minuto), .segundo(segundo),
        .animo(animo), .etapa(etapa), .despierto(despierto), .dia_exitoso(exitoso),
        .pendientes(pend), .pct_ayer(pct), .racha(racha),
        .hechos_hoy(hhoy), .fallos_hoy(fhoy), .desp_h(desp), .dormir_h(dorm),
        .hechos_hab(hhab), .fallos_hab(fhab), .restante_hab(rhab),
        .tx(tx), .ocupado(ocupado), .trama_fin(trama_fin));

    integer errores = 0;
    integer n_tramas = 0;
    always @(posedge clk) if (trama_fin) n_tramas = n_tramas + 1;

    reg [7:0] esp [0:25];       // trama esperada
    reg [7:0] rx  [0:25];       // trama recibida
    reg [7:0] rb;
    integer k;

    task construye_esperada;
        integer n; reg [7:0] x;
        begin
            esp[0]  = 8'hA5;
            esp[1]  = {3'b0, hora};
            esp[2]  = {2'b0, minuto};
            esp[3]  = {2'b0, segundo};
            esp[4]  = {2'b0, exitoso, despierto, etapa, animo};
            esp[5]  = {4'b0, pend};
            esp[6]  = {1'b0, pct};
            esp[7]  = racha;
            esp[8]  = hhoy;
            esp[9]  = fhoy;
            esp[10] = {3'b0, desp};
            esp[11] = {3'b0, dorm};
            for (n = 0; n < 4; n = n + 1) begin
                esp[12+n] = hhab[8*n +: 8];
                esp[16+n] = fhab[8*n +: 8];
                esp[20+n] = rhab[8*n +: 8];
            end
            x = 8'h00;
            for (n = 1; n <= 23; n = n + 1) x = x ^ esp[n];
            esp[24] = x;
            esp[25] = 8'h5A;
        end
    endtask

    task rx_uart;
        integer b;
        begin
            @(negedge tx);
            repeat (CPB/2) @(posedge clk);
            if (tx !== 1'b0) begin errores = errores + 1; $display("ERROR: bit de inicio"); end
            for (b = 0; b < 8; b = b + 1) begin
                repeat (CPB) @(posedge clk);
                rb[b] = tx;
            end
            repeat (CPB) @(posedge clk);
            if (tx !== 1'b1) begin errores = errores + 1; $display("ERROR: bit de parada"); end
        end
    endtask

    task recibe_y_compara;
        input integer num;
        integer n, malos;
        begin
            malos = 0;
            for (n = 0; n < 26; n = n + 1) begin
                rx_uart;
                rx[n] = rb;
                if (rb !== esp[n]) begin
                    malos = malos + 1;
                    $display("ERROR trama %0d byte %0d: 0x%02h esperado 0x%02h", num, n, rb, esp[n]);
                end
            end
            errores = errores + malos;
            if (malos == 0) $display("OK: trama %0d (26 bytes, checksum 0x%02h) correcta", num, rx[24]);
        end
    endtask

    task pulso_enviar;
        begin @(negedge clk) enviar = 1'b1; @(negedge clk) enviar = 1'b0; end
    endtask

    initial begin
        $display("=== tb_habitpet_uart: inicio ===");
        // Datos de la trama 1
        hora = 5'd21; minuto = 6'd47; segundo = 6'd5;
        animo = 2'd3; etapa = 2'd1; despierto = 1'b1; exitoso = 1'b1;
        pend = 4'b0101; pct = 7'd88; racha = 8'd4; hhoy = 8'd60; fhoy = 8'd9;
        desp = 5'd7; dorm = 5'd23;
        hhab = {8'd1, 8'd30, 8'd10, 8'd19};
        fhab = {8'd0, 8'd5, 8'd2, 8'd2};
        rhab = {8'd0, 8'd3, 8'd0, 8'd9};
        construye_esperada;

        repeat (3) @(negedge clk);
        rst = 1'b0;
        repeat (3) @(negedge clk);

        fork
            recibe_y_compara(1);
            begin
                pulso_enviar;
                repeat (200) @(negedge clk);
                // Cambiar datos a mitad de trama: no debe afectar (foto)
                hora = 5'd0; animo = 2'd0; hhab = 32'hFFFFFFFF;
                // Pulsos extra durante la trama: deben ignorarse
                pulso_enviar;
                repeat (100) @(negedge clk);
                pulso_enviar;
            end
        join
        @(negedge ocupado);
        repeat (5) @(negedge clk);
        if (n_tramas != 1) begin
            errores = errores + 1;
            $display("ERROR: %0d tramas (los pulsos durante la trama no se ignoraron)", n_tramas);
        end else $display("OK: pulsos de 'enviar' durante la trama ignorados");

        // Trama 2 con los datos nuevos
        segundo = 6'd59; etapa = 2'd3; pend = 4'b1000; pct = 7'd100; racha = 8'd14;
        rhab = {8'd30, 8'd0, 8'd0, 8'd0};
        construye_esperada;
        fork
            recibe_y_compara(2);
            pulso_enviar;
        join
        @(negedge ocupado);
        repeat (5) @(negedge clk);
        if (n_tramas != 2) begin errores = errores + 1; $display("ERROR: n_tramas=%0d", n_tramas); end

        if (errores == 0) $display("RESULTADO tb_habitpet_uart: PASS");
        else              $display("RESULTADO tb_habitpet_uart: FAIL (%0d errores)", errores);
        $finish;
    end

endmodule
