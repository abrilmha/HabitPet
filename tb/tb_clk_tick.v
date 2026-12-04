//==============================================================================
// Testbench   : tb_clk_tick.v
// Modulo bajo prueba: clk_tick
//------------------------------------------------------------------------------
// Que se verifica (automaticamente):
//   1. Con DIV=5 el intervalo entre ticks es exactamente 5 ciclos.
//   2. Con DIV=1 hay un tick en cada ciclo.
//   3. El tick dura un solo ciclo.
//   4. Con en=0 no aparece ningun tick (pausa) y la cuenta se reanuda.
//   5. El reset sincrono apaga el tick.
// Senales a observar en la forma de onda:
//   clk, rst, en, tick5, tick1
// Tiempo de simulacion: ~6 us  (usar "run -all"; el TB termina con $finish)
// Resultado esperado en consola: "RESULTADO tb_clk_tick: PASS"
//==============================================================================
`timescale 1ns/1ps

module tb_clk_tick;

    reg clk = 1'b0;
    always #10 clk = ~clk;          // 50 MHz (periodo 20 ns)

    reg rst = 1'b1;
    reg en  = 1'b1;
    wire tick5, tick1;

    clk_tick #(.DIV(5)) dut5 (.clk(clk), .rst(rst), .en(en), .tick(tick5));
    clk_tick #(.DIV(1)) dut1 (.clk(clk), .rst(rst), .en(en), .tick(tick1));

    integer errores = 0;
    integer ciclo   = 0;
    integer ultimo  = -1;   // ciclo del ultimo tick5 (para medir intervalos)
    integer n5      = 0;    // ticks contados de dut5
    integer n1      = 0;    // ticks contados de dut1
    reg     en_d    = 1'b0; // en retrasado un ciclo
    reg     tick5_d = 1'b0; // para detectar ticks de mas de un ciclo

    // Monitor: se ejecuta en cada flanco de subida y lee el valor de las
    // salidas anterior al flanco (las salidas del DUT cambian por NBA).
    always @(posedge clk) begin
        ciclo = ciclo + 1;
        if (rst || !en) begin
            ultimo = -1;
        end else begin
            if (tick5) begin
                n5 = n5 + 1;
                if (ultimo != -1 && (ciclo - ultimo) != 5) begin
                    errores = errores + 1;
                    $display("ERROR t=%0t: intervalo tick5 = %0d (esperado 5)", $time, ciclo-ultimo);
                end
                ultimo = ciclo;
            end
            if (tick1) n1 = n1 + 1;
            if (!tick1 && en_d) begin
                errores = errores + 1;
                $display("ERROR t=%0t: con DIV=1 debe haber tick en cada ciclo", $time);
            end
        end
        // Durante la pausa (en=0 desde el ciclo anterior) no debe haber ticks
        if (!en_d && !rst && (tick5 || tick1)) begin
            errores = errores + 1;
            $display("ERROR t=%0t: tick durante en=0", $time);
        end
        // El tick debe durar un solo ciclo (DIV=5)
        if (tick5 && tick5_d) begin
            errores = errores + 1;
            $display("ERROR t=%0t: tick5 dura mas de un ciclo", $time);
        end
        tick5_d = tick5;
        en_d    = en & ~rst;
    end

    initial begin
        $display("=== tb_clk_tick: inicio ===");
        repeat (3) @(negedge clk);
        rst = 1'b0;

        // Fase 1: 100 ciclos con en=1
        repeat (100) @(negedge clk);
        if (n5 < 19 || n5 > 20) begin
            errores = errores + 1;
            $display("ERROR: n5=%0d en 100 ciclos (esperado 19..20)", n5);
        end
        if (n1 < 99) begin
            errores = errores + 1;
            $display("ERROR: n1=%0d en 100 ciclos (esperado >=99)", n1);
        end
        $display("Fase 1 OK? ticks DIV=5: %0d, ticks DIV=1: %0d", n5, n1);

        // Fase 2: pausa de 50 ciclos
        en = 1'b0;
        repeat (50) @(negedge clk);

        // Fase 3: se reanuda
        en = 1'b1;
        n5 = 0;
        repeat (50) @(negedge clk);
        if (n5 < 9 || n5 > 10) begin
            errores = errores + 1;
            $display("ERROR: tras reanudar n5=%0d en 50 ciclos (esperado 9..10)", n5);
        end

        // Fase 4: reset a mitad de la cuenta
        rst = 1'b1;
        @(negedge clk);
        @(negedge clk);
        if (tick5 !== 1'b0 || tick1 !== 1'b0) begin
            errores = errores + 1;
            $display("ERROR: el reset no apago los ticks");
        end
        rst = 1'b0;
        repeat (20) @(negedge clk);

        if (errores == 0) $display("RESULTADO tb_clk_tick: PASS");
        else              $display("RESULTADO tb_clk_tick: FAIL (%0d errores)", errores);
        $finish;
    end

endmodule
