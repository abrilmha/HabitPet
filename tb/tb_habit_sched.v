//==============================================================================
// Testbench   : tb_habit_sched.v
// Modulos bajo prueba:
//   dutA : habit_sched periodico   (PERIODO_MIN = 5, VENTANA_MIN = 2)
//   dutB : habit_sched disparado   (PERIODICO = 0, VENTANA_MIN = 3)
//------------------------------------------------------------------------------
// Que se verifica (automaticamente):
//  A1. El recordatorio aparece exactamente al 5o minuto con restante = 2.
//  A2. Pulsar dentro de la ventana -> hecho_p (1) y pendiente = 0.
//  A3. Cadencia fija: siguiente recordatorio en el minuto 10.
//  A4. Sin respuesta -> fallo_p en el minuto 12 (ventana de 2 minutos).
//  A5. Pulsar sin recordatorio no cuenta.
//  A6. habilita = 0 con recordatorio pendiente -> se limpia sin fallo.
//  A7. Pulsar en el mismo ciclo en que vence -> cuenta como hecho.
//  B1. disparo -> pendiente con restante = 3; pulsar -> hecho.
//  B2. disparo sin respuesta -> fallo al 3er minuto.
//  B3. Nuevo disparo con uno pendiente -> fallo del anterior + nuevo pendiente.
//  Totales esperados: A hechos = 2, fallos = 1 ; B hechos = 2, fallos = 2.
// Senales a observar: tick_min, habA, bA, pendA, restA, hechoA, falloA,
//                     dispB, bB, pendB, restB, hechoB, falloB
// Tiempo de simulacion: ~3 us (run -all)
// Resultado esperado: "RESULTADO tb_habit_sched: PASS"
//==============================================================================
`timescale 1ns/1ps

module tb_habit_sched;

    reg clk = 1'b0;
    always #10 clk = ~clk;

    reg rst = 1'b1, tmin = 1'b0;
    reg habA = 1'b0, bA = 1'b0;
    reg dispB = 1'b0, bB = 1'b0;
    wire pendA, hechoA, falloA, pendB, hechoB, falloB;
    wire [7:0] restA, restB;

    habit_sched #(.PERIODICO(1), .PERIODO_MIN(5), .VENTANA_MIN(2)) dutA (
        .clk(clk), .rst(rst), .tick_min(tmin), .habilita(habA), .disparo(1'b0),
        .boton(bA), .pendiente(pendA), .hecho_p(hechoA), .fallo_p(falloA), .restante(restA));

    habit_sched #(.PERIODICO(0), .PERIODO_MIN(1), .VENTANA_MIN(3)) dutB (
        .clk(clk), .rst(rst), .tick_min(tmin), .habilita(1'b1), .disparo(dispB),
        .boton(bB), .pendiente(pendB), .hecho_p(hechoB), .fallo_p(falloB), .restante(restB));

    integer errores = 0;
    integer nhA = 0, nfA = 0, nhB = 0, nfB = 0;
    integer i;

    always @(posedge clk) begin
        if (hechoA) nhA = nhA + 1;
        if (falloA) nfA = nfA + 1;
        if (hechoB) nhB = nhB + 1;
        if (falloB) nfB = nfB + 1;
    end

    // Un minuto: pulso tick_min de 1 ciclo + 3 ciclos de espera
    task minuto;
        begin
            @(negedge clk) tmin = 1'b1;
            @(negedge clk) tmin = 1'b0;
            repeat (3) @(negedge clk);
        end
    endtask

    task pulsa_A; begin @(negedge clk) bA = 1'b1; @(negedge clk) bA = 1'b0; repeat (2) @(negedge clk); end endtask
    task pulsa_B; begin @(negedge clk) bB = 1'b1; @(negedge clk) bB = 1'b0; repeat (2) @(negedge clk); end endtask
    task dispara_B; begin @(negedge clk) dispB = 1'b1; @(negedge clk) dispB = 1'b0; repeat (2) @(negedge clk); end endtask

    task chk;
        input cond;
        input [8*40-1:0] txt;
        begin
            if (!cond) begin errores = errores + 1; $display("ERROR: %0s", txt); end
            else $display("OK   : %0s", txt);
        end
    endtask

    initial begin
        $display("=== tb_habit_sched: inicio ===");
        repeat (3) @(negedge clk);
        rst = 1'b0;
        habA = 1'b1;
        repeat (3) @(negedge clk);

        //------------------------- Habito periodico A -------------------------
        for (i = 1; i <= 4; i = i + 1) minuto;
        chk(pendA == 1'b0, "A: sin recordatorio antes del minuto 5");
        minuto;                                              // minuto 5
        chk(pendA == 1'b1 && restA == 8'd2, "A1: recordatorio en minuto 5, rest=2");
        pulsa_A;
        chk(pendA == 1'b0 && nhA == 1, "A2: confirmado -> hecho=1");
        for (i = 6; i <= 9; i = i + 1) minuto;
        chk(pendA == 1'b0, "A3: sin recordatorio en minutos 6..9");
        minuto;                                              // minuto 10
        chk(pendA == 1'b1, "A3: recordatorio en minuto 10");
        minuto;                                              // 11
        chk(pendA == 1'b1 && restA == 8'd1, "A4: minuto 11 rest=1");
        minuto;                                              // 12
        chk(pendA == 1'b0 && nfA == 1, "A4: vencido en minuto 12 -> fallo=1");
        pulsa_A;
        chk(nhA == 1, "A5: pulsar sin recordatorio no cuenta");
        minuto; minuto; minuto;                              // 13,14,15
        chk(pendA == 1'b1, "A6: recordatorio en minuto 15");
        @(negedge clk) habA = 1'b0;
        repeat (2) @(negedge clk);
        chk(pendA == 1'b0 && nfA == 1, "A6: deshabilitar limpia sin fallo");
        minuto; minuto;
        habA = 1'b1;
        repeat (2) @(negedge clk);
        for (i = 1; i <= 5; i = i + 1) minuto;
        chk(pendA == 1'b1, "A7: recordatorio 5 min tras rehabilitar");
        minuto;                                              // rest = 1
        // Pulsar en el mismo ciclo que el tick de vencimiento
        @(negedge clk) begin tmin = 1'b1; bA = 1'b1; end
        @(negedge clk) begin tmin = 1'b0; bA = 1'b0; end
        repeat (2) @(negedge clk);
        chk(nhA == 2 && nfA == 1, "A7: boton gana al vencimiento");

        //------------------------- Habito disparado B -------------------------
        dispara_B;
        chk(pendB == 1'b1 && restB == 8'd3, "B1: disparo -> pendiente rest=3");
        minuto;
        pulsa_B;
        chk(pendB == 1'b0 && nhB == 1, "B1: confirmado -> hecho=1");
        dispara_B;
        minuto; minuto;
        chk(pendB == 1'b1 && nfB == 0, "B2: aun pendiente tras 2 min");
        minuto;
        chk(pendB == 1'b0 && nfB == 1, "B2: vencido al 3er minuto");
        dispara_B;
        dispara_B;
        chk(pendB == 1'b1 && nfB == 2, "B3: redisparo -> fallo del anterior");
        pulsa_B;
        chk(pendB == 1'b0 && nhB == 2, "B3: confirmado el nuevo");

        $display("Totales A: hechos=%0d fallos=%0d | B: hechos=%0d fallos=%0d", nhA, nfA, nhB, nfB);
        if (nhA != 2 || nfA != 1 || nhB != 2 || nfB != 2) errores = errores + 1;

        if (errores == 0) $display("RESULTADO tb_habit_sched: PASS");
        else              $display("RESULTADO tb_habit_sched: FAIL (%0d errores)", errores);
        $finish;
    end

endmodule
