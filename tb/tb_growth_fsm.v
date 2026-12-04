//==============================================================================
// Testbench   : tb_growth_fsm.v
// Modulo bajo prueba: growth_fsm (3, 7, 14 dias)
//------------------------------------------------------------------------------
// Secuencia (racha en cada evaluacion -> etapa esperada):
//   1,2 -> EGG | 3 -> BABY | 4,5,6 -> BABY | 0 -> BABY (sin regresion)
//   1..6 -> BABY | 7 -> YOUNG | 0 -> YOUNG | 1..13 -> YOUNG | 14 -> ADULT
//   0 -> ADULT | 50 -> ADULT
//   Prueba aparte tras reset: racha = 20 de golpe -> una etapa por evaluacion
//   (BABY, YOUNG, ADULT).
//   Pulsos 'evoluciono' esperados: 3 + 3 = 6.
// Senales a observar: eval_p, racha, etapa, evoluciono
// Tiempo de simulacion: ~4 us (run -all)
// Resultado esperado: "RESULTADO tb_growth_fsm: PASS"
//==============================================================================
`timescale 1ns/1ps

module tb_growth_fsm;

    reg clk = 1'b0;
    always #10 clk = ~clk;

    reg        rst = 1'b1, ev = 1'b0;
    reg  [7:0] racha = 8'd0;
    wire [1:0] etapa;
    wire       evol;

    growth_fsm #(.DIAS_BABY(3), .DIAS_YOUNG(7), .DIAS_ADULT(14)) dut (
        .clk(clk), .rst(rst), .eval_p(ev), .racha(racha), .etapa(etapa), .evoluciono(evol));

    localparam [1:0] EGG = 2'd0, BABY = 2'd1, YOUNG = 2'd2, ADULT = 2'd3;

    integer errores = 0;
    integer n_evol  = 0;
    integer k;
    always @(posedge clk) if (evol) n_evol = n_evol + 1;

    task evalua;
        input [7:0] r;
        input [1:0] esp;
        begin
            @(negedge clk) begin racha = r; ev = 1'b1; end
            @(negedge clk) ev = 1'b0;
            @(negedge clk);
            if (etapa !== esp) begin
                errores = errores + 1;
                $display("ERROR: racha=%0d -> etapa=%0d esperada %0d", r, etapa, esp);
            end
        end
    endtask

    initial begin
        $display("=== tb_growth_fsm: inicio ===");
        repeat (3) @(negedge clk);
        rst = 1'b0;
        @(negedge clk);
        if (etapa !== EGG) begin errores = errores + 1; $display("ERROR: etapa inicial"); end

        evalua(1, EGG);  evalua(2, EGG);
        evalua(3, BABY); $display("Etapa BABY alcanzada con racha 3");
        evalua(4, BABY); evalua(5, BABY); evalua(6, BABY);
        evalua(0, BABY); $display("Racha rota: se conserva BABY");
        for (k = 1; k <= 6; k = k + 1) evalua(k, BABY);
        evalua(7, YOUNG); $display("Etapa YOUNG alcanzada con racha 7");
        evalua(0, YOUNG);
        for (k = 1; k <= 13; k = k + 1) evalua(k, YOUNG);
        evalua(14, ADULT); $display("Etapa ADULT alcanzada con racha 14");
        evalua(0, ADULT); evalua(50, ADULT);

        // racha alta sin eval_p no hace nada
        @(negedge clk) rst = 1'b1;
        @(negedge clk) rst = 1'b0;
        racha = 8'd20;
        repeat (5) @(negedge clk);
        if (etapa !== EGG) begin errores = errores + 1; $display("ERROR: avance sin eval_p"); end
        evalua(20, BABY); evalua(20, YOUNG); evalua(20, ADULT);
        $display("Racha 20: una etapa por evaluacion -> OK si no hay errores arriba");

        if (n_evol != 6) begin
            errores = errores + 1;
            $display("ERROR: pulsos evoluciono=%0d (esperado 6)", n_evol);
        end

        if (errores == 0) $display("RESULTADO tb_growth_fsm: PASS");
        else              $display("RESULTADO tb_growth_fsm: FAIL (%0d errores)", errores);
        $finish;
    end

endmodule
