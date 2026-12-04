//==============================================================================
// Testbench   : tb_habit_tracker.v
// Modulo bajo prueba: habit_tracker (EXITO_PCT = 75)
//------------------------------------------------------------------------------
// Que se verifica (automaticamente):
//   Dia | hechos | fallos | pct esperado | exitoso | racha
//    1  |   3    |   1    |     75       |   si    |  1
//    2  |   1    |   3    |     25       |   no    |  0
//    3  |   0    |   0    |      0       |   no    |  0
//    4  |   2    |   1    |     66       |   no    |  0
//    5  |  40 (4 pulsos simultaneos x10) | 0 | 100 | si | 1
//    6  |  94    |   0    |    100       |   si    |  2
//    7  |  70    |  24    |     74       |   no    |  0   (limite inferior)
//    8  |  71    |  23    |     75       |   si    |  1   (limite exacto)
//    9  | 300 pulsos -> satura en 255    |  0 | 100 | si | 2
//   Ademas: contadores por habito, hechos_ayer/fallos_ayer, eval_p de 1 ciclo
//   y que un pulso coincidente con fin_dia cuenta en el dia nuevo.
// Senales a observar: hecho_p, fallo_p, fin_dia, hechos_hoy, fallos_hoy,
//   dut.estado, dut.iter, dut.dvd, pct_ayer, racha, dia_exitoso, eval_p
// Tiempo de simulacion: ~40 us (run -all)
// Resultado esperado: "RESULTADO tb_habit_tracker: PASS"
//==============================================================================
`timescale 1ns/1ps

module tb_habit_tracker;

    reg clk = 1'b0;
    always #10 clk = ~clk;

    reg        rst = 1'b1;
    reg  [3:0] hp = 4'd0, fp = 4'd0;
    reg        fin = 1'b0;
    wire [7:0] hechos_hoy, fallos_hoy, hechos_ayer, fallos_ayer, racha;
    wire [31:0] hechos_hab, fallos_hab;
    wire [6:0] pct_ayer;
    wire       dia_exitoso, eval_p, ocupado;

    habit_tracker #(.EXITO_PCT(75)) dut (
        .clk(clk), .rst(rst), .hecho_p(hp), .fallo_p(fp), .fin_dia(fin),
        .hechos_hoy(hechos_hoy), .fallos_hoy(fallos_hoy),
        .hechos_hab(hechos_hab), .fallos_hab(fallos_hab),
        .hechos_ayer(hechos_ayer), .fallos_ayer(fallos_ayer),
        .pct_ayer(pct_ayer), .racha(racha), .dia_exitoso(dia_exitoso),
        .eval_p(eval_p), .ocupado(ocupado)
    );

    integer errores = 0;
    integer n_eval  = 0;
    reg     eval_d  = 1'b0;

    always @(posedge clk) begin
        if (eval_p) n_eval = n_eval + 1;
        if (eval_p && eval_d) begin errores = errores + 1; $display("ERROR: eval_p de mas de 1 ciclo"); end
        eval_d = eval_p;
    end

    // n pulsos con la mascara dada (1 ciclo cada uno, separados 1 ciclo)
    task pulsos;
        input [3:0] mh;
        input [3:0] mf;
        input integer n;
        integer k;
        begin
            for (k = 0; k < n; k = k + 1) begin
                @(negedge clk) begin hp = mh; fp = mf; end
                @(negedge clk) begin hp = 4'd0; fp = 4'd0; end
            end
        end
    endtask

    // Cierra el dia y verifica el resultado
    task cierra_dia;
        input integer dia;
        input integer h_esp, f_esp, pct_esp, ex_esp, racha_esp;
        integer ne;
        begin
            ne = n_eval;
            if (hechos_hoy != h_esp || fallos_hoy != f_esp) begin
                errores = errores + 1;
                $display("ERROR dia %0d: contadores hoy %0d/%0d esperado %0d/%0d",
                         dia, hechos_hoy, fallos_hoy, h_esp, f_esp);
            end
            @(negedge clk) fin = 1'b1;
            @(negedge clk) fin = 1'b0;
            @(posedge eval_p);
            // Esperar 2 flancos de bajada: el contador n_eval del testbench
            // se incrementa en el flanco de subida SIGUIENTE al de eval_p.
            repeat (2) @(negedge clk);
            if (pct_ayer != pct_esp || dia_exitoso != ex_esp || racha != racha_esp ||
                hechos_ayer != h_esp || fallos_ayer != f_esp || n_eval != ne + 1 ||
                hechos_hoy != 0 || fallos_hoy != 0) begin
                errores = errores + 1;
                $display("ERROR dia %0d: pct=%0d ex=%0d racha=%0d ayer=%0d/%0d (esp %0d %0d %0d %0d/%0d)",
                         dia, pct_ayer, dia_exitoso, racha, hechos_ayer, fallos_ayer,
                         pct_esp, ex_esp, racha_esp, h_esp, f_esp);
            end else
                $display("OK dia %0d: %0d hechos / %0d fallos -> %0d %% exitoso=%0d racha=%0d",
                         dia, h_esp, f_esp, pct_ayer, dia_exitoso, racha);
        end
    endtask

    initial begin
        $display("=== tb_habit_tracker: inicio ===");
        repeat (3) @(negedge clk);
        rst = 1'b0;
        repeat (2) @(negedge clk);

        // Dia 1: 3 hechos de agua, 1 fallo de pausa
        pulsos(4'b0001, 4'b0000, 3);
        pulsos(4'b0000, 4'b0010, 1);
        if (hechos_hab[7:0] != 3 || fallos_hab[15:8] != 1 || hechos_hab[31:8] != 0) begin
            errores = errores + 1; $display("ERROR: contadores por habito");
        end else $display("OK: contadores por habito (agua=3 hechos, pausa=1 fallo)");
        cierra_dia(1, 3, 1, 75, 1, 1);

        pulsos(4'b0100, 4'b0000, 1);  pulsos(4'b0000, 4'b1000, 3);
        cierra_dia(2, 1, 3, 25, 0, 0);

        cierra_dia(3, 0, 0, 0, 0, 0);

        pulsos(4'b0010, 4'b0000, 2);  pulsos(4'b0000, 4'b0001, 1);
        cierra_dia(4, 2, 1, 66, 0, 0);

        pulsos(4'b1111, 4'b0000, 10);                       // 4 simultaneos
        if (hechos_hab[7:0] != 10 || hechos_hab[31:24] != 10) begin
            errores = errores + 1; $display("ERROR: pulsos simultaneos por habito");
        end
        cierra_dia(5, 40, 0, 100, 1, 1);

        pulsos(4'b0001, 4'b0000, 94);
        cierra_dia(6, 94, 0, 100, 1, 2);

        pulsos(4'b0001, 4'b0000, 70); pulsos(4'b0000, 4'b0100, 24);
        cierra_dia(7, 70, 24, 74, 0, 0);

        pulsos(4'b0001, 4'b0000, 71); pulsos(4'b0000, 4'b0100, 23);
        cierra_dia(8, 71, 23, 75, 1, 1);

        pulsos(4'b0001, 4'b0000, 300);                      // saturacion
        cierra_dia(9, 255, 0, 100, 1, 2);

        // Pulso coincidente con fin_dia: cuenta en el dia nuevo
        @(negedge clk) begin fin = 1'b1; hp = 4'b0001; end
        @(negedge clk) begin fin = 1'b0; hp = 4'b0000; end
        @(posedge eval_p);
        @(negedge clk);
        if (hechos_hoy != 1 || hechos_hab[7:0] != 1 || pct_ayer != 0) begin
            errores = errores + 1;
            $display("ERROR: pulso coincidente con fin_dia (hoy=%0d pct=%0d)", hechos_hoy, pct_ayer);
        end else $display("OK: pulso coincidente con fin_dia cuenta en el dia nuevo");

        if (errores == 0) $display("RESULTADO tb_habit_tracker: PASS");
        else              $display("RESULTADO tb_habit_tracker: FAIL (%0d errores)", errores);
        $finish;
    end

endmodule
