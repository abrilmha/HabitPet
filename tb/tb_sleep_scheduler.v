//==============================================================================
// Testbench   : tb_sleep_scheduler.v
// Modulo bajo prueba: sleep_scheduler
//------------------------------------------------------------------------------
// Metodo: el testbench hace de RTC. Para cada configuracion recorre los 1 440
// minutos del dia (00:01 ... 24:00) emitiendo tick_min con la hora ya
// actualizada, igual que rtc.v.
// Que se verifica en cada configuracion (automaticamente):
//   1. dormir_h = (despertar + 24 - duracion) mod 24.
//   2. Exactamente 1 pulso trig_dormir, a las dormir_h:00.
//   3. Exactamente 1 pulso fin_dia, a las despertar:00.
//   4. Minutos despierto = (24 - duracion) * 60.
// Configuraciones: (7,8) (6,9) (2,5) (10,12) (0,8) (15,12) (20,6) (12,0->1)
// Senales a observar: hora, minuto, tick_min, despierto, trig_dormir, fin_dia
// Tiempo de simulacion: ~0.95 ms (run -all)
// Resultado esperado: "RESULTADO tb_sleep_scheduler: PASS"
//==============================================================================
`timescale 1ns/1ps

module tb_sleep_scheduler;

    reg clk = 1'b0;
    always #10 clk = ~clk;

    reg        rst = 1'b1;
    reg        tmin = 1'b0;
    reg  [4:0] hora = 5'd0;
    reg  [5:0] minuto = 6'd0;
    reg  [4:0] desp_in = 5'd7;
    reg  [3:0] dur_in  = 4'd8;
    wire [4:0] desp_h, dormir_h;
    wire       despierto, trig_dormir, fin_dia;

    sleep_scheduler dut (
        .clk(clk), .rst(rst), .tick_min(tmin), .hora(hora), .minuto(minuto),
        .desp_h_in(desp_in), .dur_h_in(dur_in),
        .desp_h(desp_h), .dormir_h(dormir_h), .despierto(despierto),
        .trig_dormir(trig_dormir), .fin_dia(fin_dia)
    );

    integer errores = 0;

    task prueba_dia;
        input [4:0] w;          // hora de despertar
        input [3:0] d;          // duracion (0 -> 1)
        integer t, n_bed, n_fin, n_desp, d_ef, bed_esp;
        integer h_bed, m_bed, h_fin, m_fin;
        begin
            desp_in = w; dur_in = d;
            d_ef    = (d == 0) ? 1 : d;
            bed_esp = (w + 24 - d_ef) % 24;
            repeat (4) @(negedge clk);              // se registran los valores
            n_bed = 0; n_fin = 0; n_desp = 0;
            h_bed = -1; m_bed = -1; h_fin = -1; m_fin = -1;
            for (t = 1; t <= 1440; t = t + 1) begin
                @(negedge clk);
                hora   = (t % 1440) / 60;
                minuto = (t % 1440) % 60;
                tmin   = 1'b1;
                #1;
                if (despierto) n_desp = n_desp + 1;
                @(negedge clk);
                tmin = 1'b0;
                if (trig_dormir) begin n_bed = n_bed + 1; h_bed = hora; m_bed = minuto; end
                if (fin_dia)     begin n_fin = n_fin + 1; h_fin = hora; m_fin = minuto; end
            end
            if (dormir_h != bed_esp) begin
                errores = errores + 1;
                $display("ERROR cfg(%0d,%0d): dormir_h=%0d esperado %0d", w, d, dormir_h, bed_esp);
            end
            if (n_bed != 1 || h_bed != bed_esp || m_bed != 0) begin
                errores = errores + 1;
                $display("ERROR cfg(%0d,%0d): trig_dormir n=%0d a %0d:%0d", w, d, n_bed, h_bed, m_bed);
            end
            if (n_fin != 1 || h_fin != w || m_fin != 0) begin
                errores = errores + 1;
                $display("ERROR cfg(%0d,%0d): fin_dia n=%0d a %0d:%0d", w, d, n_fin, h_fin, m_fin);
            end
            if (n_desp != (24 - d_ef) * 60) begin
                errores = errores + 1;
                $display("ERROR cfg(%0d,%0d): minutos despierto=%0d esperado %0d", w, d, n_desp, (24-d_ef)*60);
            end
            $display("cfg despertar=%0d dur=%0d -> dormir=%0d | despierto=%0d min | trig %0d:%0d | fin %0d:%0d",
                     w, d_ef, dormir_h, n_desp, h_bed, m_bed, h_fin, m_fin);
        end
    endtask

    initial begin
        $display("=== tb_sleep_scheduler: inicio ===");
        repeat (3) @(negedge clk);
        rst = 1'b0;
        prueba_dia(5'd7,  4'd8);    // dormir 23
        prueba_dia(5'd6,  4'd9);    // dormir 21
        prueba_dia(5'd2,  4'd5);    // dormir 21
        prueba_dia(5'd10, 4'd12);   // dormir 22
        prueba_dia(5'd0,  4'd8);    // dormir 16
        prueba_dia(5'd15, 4'd12);   // dormir 3 (vigilia cruza medianoche)
        prueba_dia(5'd20, 4'd6);    // dormir 14 (vigilia cruza medianoche)
        prueba_dia(5'd12, 4'd0);    // duracion 0 -> 1, dormir 11
        if (errores == 0) $display("RESULTADO tb_sleep_scheduler: PASS");
        else              $display("RESULTADO tb_sleep_scheduler: FAIL (%0d errores)", errores);
        $finish;
    end

endmodule
