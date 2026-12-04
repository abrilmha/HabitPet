//==============================================================================
// Testbench   : tb_mood_fsm.v
// Modulo bajo prueba: mood_fsm (SUBE = 75 %, BAJA = 25 %)
//------------------------------------------------------------------------------
// Secuencia aplicada y estado esperado tras cada evaluacion:
//   inicio NORMAL
//   80 -> HAPPY | 100 -> HAPPY (satura) | 50 -> HAPPY | 25 -> NORMAL
//   10 -> TIRED | 0 -> SAD | 0 -> SAD (satura) | 75 -> TIRED | 74 -> TIRED
//   26 -> TIRED | 76 -> NORMAL | 24 -> TIRED | 100 -> NORMAL
//   Ademas: cambiar pct sin eval_p no modifica el estado; 'cambio' pulsa
//   solo cuando hay transicion.
// Senales a observar: eval_p, pct, animo, cambio
// Tiempo de simulacion: ~2 us (run -all)
// Resultado esperado: "RESULTADO tb_mood_fsm: PASS"
//==============================================================================
`timescale 1ns/1ps

module tb_mood_fsm;

    reg clk = 1'b0;
    always #10 clk = ~clk;

    reg        rst = 1'b1, ev = 1'b0;
    reg  [6:0] pct = 7'd0;
    wire [1:0] animo;
    wire       cambio;

    mood_fsm #(.SUBE_PCT(75), .BAJA_PCT(25)) dut (
        .clk(clk), .rst(rst), .eval_p(ev), .pct(pct), .animo(animo), .cambio(cambio));

    localparam [1:0] SAD = 2'd0, TIRED = 2'd1, NORMAL = 2'd2, HAPPY = 2'd3;

    integer errores = 0;
    integer n_cambios = 0;
    always @(posedge clk) if (cambio) n_cambios = n_cambios + 1;

    task evalua;
        input [6:0] p;
        input [1:0] esp;
        begin
            @(negedge clk) begin pct = p; ev = 1'b1; end
            @(negedge clk) ev = 1'b0;
            @(negedge clk);
            if (animo !== esp) begin
                errores = errores + 1;
                $display("ERROR: pct=%0d -> animo=%0d esperado %0d", p, animo, esp);
            end else
                $display("OK   : pct=%3d -> animo=%0d", p, animo);
        end
    endtask

    initial begin
        $display("=== tb_mood_fsm: inicio ===");
        repeat (3) @(negedge clk);
        rst = 1'b0;
        @(negedge clk);
        if (animo !== NORMAL) begin errores = errores + 1; $display("ERROR: estado inicial"); end

        // pct cambia sin eval_p: no debe haber transicion
        pct = 7'd100; repeat (5) @(negedge clk);
        pct = 7'd0;   repeat (5) @(negedge clk);
        if (animo !== NORMAL) begin errores = errores + 1; $display("ERROR: cambio sin eval_p"); end

        evalua(80,  HAPPY);
        evalua(100, HAPPY);
        evalua(50,  HAPPY);
        evalua(25,  NORMAL);
        evalua(10,  TIRED);
        evalua(0,   SAD);
        evalua(0,   SAD);
        evalua(75,  TIRED);
        evalua(74,  TIRED);
        evalua(26,  TIRED);
        evalua(76,  NORMAL);
        evalua(24,  TIRED);
        evalua(100, NORMAL);

        // Transiciones reales: N->H, H->N, N->T, T->S, S->T, T->N, N->T, T->N = 8
        if (n_cambios != 8) begin
            errores = errores + 1;
            $display("ERROR: pulsos de cambio=%0d (esperado 8)", n_cambios);
        end else $display("OK   : 8 pulsos de cambio");

        if (errores == 0) $display("RESULTADO tb_mood_fsm: PASS");
        else              $display("RESULTADO tb_mood_fsm: FAIL (%0d errores)", errores);
        $finish;
    end

endmodule
