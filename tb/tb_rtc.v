//==============================================================================
// Testbench   : tb_rtc.v
// Modulo bajo prueba: rtc (HORA_INI = 7, MIN_INI = 0)
//------------------------------------------------------------------------------
// Metodo: un modelo de referencia (segundos del dia) avanza con cada tick y
// se compara con la hora del DUT en cada flanco de bajada.
// Que se verifica (automaticamente):
//   1. Reset -> 07:00:00.
//   2. Un dia completo (86 400 ticks continuos): 1 440 pulsos tick_min,
//      tick_min siempre con segundo = 0 y vuelta a 07:00:00.
//   3. Ticks espaciados (1 de cada 3 ciclos).
//   4. Ajuste: +20 h (07 -> 03) y +10 min x 6 (03 -> 13 -> ... -> 03, prueba
//      del modulo 60), segundos a 0 y ausencia de tick_min durante el ajuste.
//   5. Paso por medianoche 23:50:00 -> 00:00:00 -> 00:10:00.
// Senales a observar: tick_seg, modo_ajuste, hora, minuto, segundo, tick_min
// Tiempo de simulacion: ~1.8 ms (run -all)
// Resultado esperado: "RESULTADO tb_rtc: PASS"
//==============================================================================
`timescale 1ns/1ps

module tb_rtc;

    reg clk = 1'b0;
    always #10 clk = ~clk;

    reg rst = 1'b1, tick = 1'b0, adj = 1'b0, ih = 1'b0, im = 1'b0;
    wire [4:0] hora;
    wire [5:0] minuto, segundo;
    wire       ts, tm;

    rtc #(.HORA_INI(5'd7), .MIN_INI(6'd0)) dut (
        .clk(clk), .rst(rst), .tick_seg(tick), .modo_ajuste(adj),
        .inc_hora(ih), .inc_min10(im),
        .hora(hora), .minuto(minuto), .segundo(segundo),
        .tick_s(ts), .tick_min(tm)
    );

    integer errores = 0;
    integer ref_s   = 7*3600;    // modelo de referencia: segundos del dia
    integer n_min   = 0;         // pulsos tick_min contados
    reg     chequeo = 1'b0;      // habilita la comparacion continua
    integer i;

    // Modelo: avanza igual que el DUT
    always @(posedge clk) begin
        if (rst)               ref_s = 7*3600;
        else if (!adj && tick) ref_s = (ref_s + 1) % 86400;
    end

    // Comparacion continua en flanco de bajada
    always @(negedge clk) begin
        if (!rst && chequeo) begin
            if ((hora*3600 + minuto*60 + segundo) != ref_s) begin
                errores = errores + 1;
                if (errores < 10)
                    $display("ERROR t=%0t: DUT %0d:%0d:%0d  ref=%0d s", $time, hora, minuto, segundo, ref_s);
            end
        end
        if (tm) begin
            n_min = n_min + 1;
            if (segundo != 0) begin
                errores = errores + 1;
                $display("ERROR: tick_min con segundo=%0d", segundo);
            end
            if (adj) begin
                errores = errores + 1;
                $display("ERROR: tick_min durante el ajuste");
            end
        end
    end

    task verifica_hora;
        input [4:0] h; input [5:0] m; input [5:0] s;
        begin
            if (hora !== h || minuto !== m || segundo !== s) begin
                errores = errores + 1;
                $display("ERROR: hora %0d:%0d:%0d esperada %0d:%0d:%0d", hora, minuto, segundo, h, m, s);
            end else
                $display("OK: %02d:%02d:%02d", hora, minuto, segundo);
        end
    endtask

    // Pulso de 1 ciclo en una senal de ajuste
    task pulso_h; begin ih = 1'b1; @(negedge clk); ih = 1'b0; @(negedge clk); end endtask
    task pulso_m; begin im = 1'b1; @(negedge clk); im = 1'b0; @(negedge clk); end endtask

    initial begin
        $display("=== tb_rtc: inicio ===");
        repeat (3) @(negedge clk);
        rst = 1'b0;
        @(negedge clk);
        verifica_hora(7, 0, 0);

        // 2) Dia completo con tick continuo
        chequeo = 1'b1;
        n_min   = 0;
        tick    = 1'b1;
        repeat (86400) @(negedge clk);
        tick    = 1'b0;
        @(negedge clk);
        if (n_min != 1440) begin
            errores = errores + 1;
            $display("ERROR: n_min=%0d (esperado 1440)", n_min);
        end else $display("OK: 1440 pulsos tick_min en un dia");
        verifica_hora(7, 0, 0);

        // 3) Ticks espaciados: 200 segundos
        for (i = 0; i < 200; i = i + 1) begin
            tick = 1'b1; @(negedge clk);
            tick = 1'b0; @(negedge clk); @(negedge clk);
        end
        verifica_hora(7, 3, 20);

        // 4) Ajuste de hora
        chequeo = 1'b0;
        adj = 1'b1;
        @(negedge clk);
        for (i = 0; i < 20; i = i + 1) pulso_h;          // 07 + 20 = 27 -> 03
        verifica_hora(3, 3, 0);
        for (i = 0; i < 6; i = i + 1) pulso_m;           // 03,13,23,33,43,53 -> 03
        verifica_hora(3, 3, 0);
        pulso_m;                                          // 13
        verifica_hora(3, 13, 0);
        // tick durante ajuste no debe avanzar
        tick = 1'b1; repeat (10) @(negedge clk); tick = 1'b0;
        verifica_hora(3, 13, 0);

        // 5) Medianoche: ajustar a 23:53 (el ajuste es en pasos de 10 min)
        for (i = 0; i < 20; i = i + 1) pulso_h;          // 03 + 20 = 23
        for (i = 0; i < 4; i = i + 1)  pulso_m;          // 13->23->33->43->53
        verifica_hora(23, 53, 0);
        adj = 1'b0;
        @(negedge clk);
        ref_s = 23*3600 + 53*60;
        chequeo = 1'b1;
        tick = 1'b1;
        repeat (7*60) @(negedge clk);                    // 23:53 + 7 min = 00:00
        tick = 1'b0;
        @(negedge clk);
        verifica_hora(0, 0, 0);
        tick = 1'b1;
        repeat (10*60) @(negedge clk);
        tick = 1'b0;
        @(negedge clk);
        verifica_hora(0, 10, 0);

        if (errores == 0) $display("RESULTADO tb_rtc: PASS");
        else              $display("RESULTADO tb_rtc: FAIL (%0d errores)", errores);
        $finish;
    end

endmodule
