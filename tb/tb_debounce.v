//==============================================================================
// Testbench   : tb_debounce.v
// Modulo bajo prueba: debounce (ESTABLE = 8, ACTIVO_BAJO = 1)
//------------------------------------------------------------------------------
// Que se verifica (automaticamente):
//   1. Un glitch corto (5 ciclos < 8) NO genera pulso.
//   2. Una pulsacion con rebotes genera EXACTAMENTE un pulso y nivel = 1.
//   3. Al soltar con rebotes no se genera pulso y nivel vuelve a 0.
//   4. Una segunda pulsacion limpia genera el segundo pulso.
//   5. El pulso dura un solo ciclo.
// Senales a observar: btn_n, dut.s1, dut.cnt, nivel, pulso
// Tiempo de simulacion: ~8 us (run -all)
// Resultado esperado: "RESULTADO tb_debounce: PASS"
//==============================================================================
`timescale 1ns/1ps

module tb_debounce;

    reg clk = 1'b0;
    always #10 clk = ~clk;

    reg  rst   = 1'b1;
    reg  btn_n = 1'b1;          // pulsador activo en bajo (reposo = 1)
    wire nivel, pulso;

    debounce #(.ESTABLE(8), .ACTIVO_BAJO(1)) dut (
        .clk(clk), .rst(rst), .btn_in(btn_n), .nivel(nivel), .pulso(pulso)
    );

    integer errores = 0;
    integer pulsos  = 0;
    reg     pulso_d = 1'b0;

    // Contador de pulsos y verificacion de ancho = 1 ciclo
    always @(posedge clk) begin
        if (pulso) pulsos = pulsos + 1;
        if (pulso && pulso_d) begin
            errores = errores + 1;
            $display("ERROR t=%0t: pulso de mas de un ciclo", $time);
        end
        pulso_d = pulso;
    end

    // Aplica 'n' ciclos con un valor en el pin
    task pin;
        input       v;
        input [7:0] n;
        begin
            btn_n = v;
            repeat (n) @(negedge clk);
        end
    endtask

    task esperar_pulsos;
        input integer esperado;
        input [8*24-1:0] nombre;
        begin
            if (pulsos !== esperado) begin
                errores = errores + 1;
                $display("ERROR (%0s): pulsos=%0d esperado=%0d", nombre, pulsos, esperado);
            end else
                $display("OK    (%0s): pulsos=%0d", nombre, pulsos);
        end
    endtask

    initial begin
        $display("=== tb_debounce: inicio ===");
        repeat (4) @(negedge clk);
        rst = 1'b0;
        repeat (5) @(negedge clk);

        // 1) Glitch de 5 ciclos
        pin(0, 5); pin(1, 30);
        esperar_pulsos(0, "glitch corto");
        if (nivel !== 1'b0) begin errores = errores + 1; $display("ERROR: nivel cambio con glitch"); end

        // 2) Pulsacion con rebotes y luego estable
        pin(0, 3); pin(1, 2); pin(0, 4); pin(1, 1); pin(0, 40);
        esperar_pulsos(1, "pulsacion con rebotes");
        if (nivel !== 1'b1) begin errores = errores + 1; $display("ERROR: nivel no subio"); end

        // 3) Liberacion con rebotes
        pin(1, 3); pin(0, 2); pin(1, 5); pin(0, 1); pin(1, 40);
        esperar_pulsos(1, "liberacion");
        if (nivel !== 1'b0) begin errores = errores + 1; $display("ERROR: nivel no bajo"); end

        // 4) Segunda pulsacion limpia
        pin(0, 30); pin(1, 30);
        esperar_pulsos(2, "segunda pulsacion");

        if (errores == 0) $display("RESULTADO tb_debounce: PASS");
        else              $display("RESULTADO tb_debounce: FAIL (%0d errores)", errores);
        $finish;
    end

endmodule
