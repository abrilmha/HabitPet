//==============================================================================
// Testbench   : tb_habitpet_top.v
// Modulo bajo prueba: habitpet_top con MODO = 2 (SIM)
//   1 s del RTC = 1 ciclo -> 1 dia = 86 400 ciclos = 1.728 ms de simulacion
//------------------------------------------------------------------------------
// Configuracion: despertar 07:00 (SW[3:0]=7), sueno 8 h (SW[6:4]=3) -> dormir
// 23:00. Un "usuario automatico" (modulo tb_usuario, uno por habito) pulsa el
// boton cuando aparece el recordatorio, si su bit de 'mascara' esta activo.
//
// Recordatorios por dia (despierto 07:00-23:00):
//   agua 31 (07:30..22:30) + pausa 15 (08:00..22:00) + pantalla 47
//   (07:20..22:40) + dormir 1 (23:00)  = 94
//
// Escenario de 7 dias y resultados esperados al cierre de cada dia (07:00):
//   Dia | mascara | hechos/fallos | pct | racha | animo   | etapa
//    1  |  1111   |    94 / 0     | 100 |   1   | HAPPY   | EGG
//    2  |  0000   |     0 / 94    |   0 |   0   | NORMAL  | EGG
//    3  |  1001   |    32 / 62    |  34 |   0   | NORMAL  | EGG
//    4  |  1111   |    94 / 0     | 100 |   1   | HAPPY   | EGG
//    5  |  1111   |    94 / 0     | 100 |   2   | HAPPY   | EGG
//    6  |  1111   |    94 / 0     | 100 |   3   | HAPPY   | BABY
//    7  |  0000   |     0 / 94    |   0 |   0   | NORMAL  | BABY (sin regresion)
// Ademas: receptor UART que valida SOF, checksum y EOF de todas las tramas,
// y conteo de conmutaciones del latido.
// Senales a observar: hora, minuto, despierto, pendientes, btn_n, led_habito,
//   hechos_hoy, fallos_hoy, eval_dia, pct_ayer, racha, animo, etapa,
//   uart_txd, latido
// Tiempo de simulacion: ~12.2 ms (run -all; termina con $finish)
// Resultado esperado: "RESULTADO tb_habitpet_top: PASS"
//==============================================================================
`timescale 1ns/1ps

//------------------------------------------------------------------------------
// Usuario automatico: pulsa su boton (activo en bajo) poco despues de que
// aparece el recordatorio, solo si 'activo' = 1.
//------------------------------------------------------------------------------
module tb_usuario (
    input  wire clk,
    input  wire activo,
    input  wire pendiente,
    output reg  btn_n
);
    initial btn_n = 1'b1;
    always begin
        @(negedge clk);
        if (activo && pendiente) begin
            repeat (10) @(negedge clk);
            btn_n = 1'b0;                      // presionar
            repeat (12) @(negedge clk);
            btn_n = 1'b1;                      // soltar
            wait (!pendiente);
            repeat (12) @(negedge clk);
        end
    end
endmodule

module tb_habitpet_top;

    localparam integer CPB = 8;                // UART en MODO SIM: CLK/8

    reg clk = 1'b0;
    always #10 clk = ~clk;

    reg        rst_n = 1'b0;
    reg        key_n = 1'b1;
    reg  [9:0] sw    = 10'b0;
    reg  [3:0] mascara = 4'b0000;
    wire [3:0] btn_n;

    wire        uart_txd, latido, despierto, eval_dia, uart_ocupado, vista;
    wire [3:0]  led_habito, pendientes;
    wire [1:0]  animo, etapa;
    wire [4:0]  hora, desp_h, dormir_h;
    wire [5:0]  minuto, segundo;
    wire [6:0]  pct_ayer;
    wire [7:0]  racha, hechos_hoy, fallos_hoy;

    habitpet_top #(.MODO(2)) dut (
        .clk(clk), .rst_n(rst_n), .key_ajuste_n(key_n), .btn_n(btn_n), .sw(sw),
        .uart_txd(uart_txd), .led_habito(led_habito), .latido(latido),
        .pendientes(pendientes), .animo(animo), .etapa(etapa), .despierto(despierto),
        .hora(hora), .minuto(minuto), .segundo(segundo),
        .pct_ayer(pct_ayer), .racha(racha), .desp_h(desp_h), .dormir_h(dormir_h),
        .hechos_hoy(hechos_hoy), .fallos_hoy(fallos_hoy),
        .eval_dia(eval_dia), .uart_ocupado(uart_ocupado), .vista(vista)
    );

    tb_usuario u0 (.clk(clk), .activo(mascara[0]), .pendiente(pendientes[0]), .btn_n(btn_n[0]));
    tb_usuario u1 (.clk(clk), .activo(mascara[1]), .pendiente(pendientes[1]), .btn_n(btn_n[1]));
    tb_usuario u2 (.clk(clk), .activo(mascara[2]), .pendiente(pendientes[2]), .btn_n(btn_n[2]));
    tb_usuario u3 (.clk(clk), .activo(mascara[3]), .pendiente(pendientes[3]), .btn_n(btn_n[3]));

    localparam [1:0] SAD = 2'd0, TIRED = 2'd1, NORMAL = 2'd2, HAPPY = 2'd3;
    localparam [1:0] EGG = 2'd0, BABY = 2'd1, YOUNG = 2'd2, ADULT = 2'd3;

    integer errores = 0;

    //---------------------- Conteo del latido ----------------------
    integer n_latido = 0;
    reg     latido_d = 1'b0;
    always @(posedge clk) begin
        if (latido !== latido_d) n_latido = n_latido + 1;
        latido_d = latido;
    end

    //---------------------- Receptor y validador UART ----------------------
    integer tramas_ok = 0, tramas_mal = 0, idx = 0;
    reg [7:0] rb, cx;
    task rx_uart;
        integer b;
        begin
            @(negedge uart_txd);
            repeat (CPB/2) @(posedge clk);
            for (b = 0; b < 8; b = b + 1) begin
                repeat (CPB) @(posedge clk);
                rb[b] = uart_txd;
            end
            repeat (CPB) @(posedge clk);
            if (uart_txd !== 1'b1) tramas_mal = tramas_mal + 1;   // error de parada
        end
    endtask

    initial begin
        wait (rst_n == 1'b1);
        forever begin
            rx_uart;
            if (idx == 0) begin
                if (rb == 8'hA5) begin idx = 1; cx = 8'h00; end
                else tramas_mal = tramas_mal + 1;
            end else if (idx <= 23) begin
                if (idx == 1 && rb > 8'd23) tramas_mal = tramas_mal + 1;   // hora valida
                cx  = cx ^ rb;
                idx = idx + 1;
            end else if (idx == 24) begin
                if (rb == cx) idx = 25;
                else begin tramas_mal = tramas_mal + 1; idx = 0; end
            end else begin
                if (rb == 8'h5A) tramas_ok = tramas_ok + 1;
                else             tramas_mal = tramas_mal + 1;
                idx = 0;
            end
        end
    end

    //---------------------- Verificacion de un dia ----------------------
    task verifica_dia;
        input integer dia;
        input integer h_esp, f_esp, pct_esp, racha_esp;
        input [1:0]   animo_esp, etapa_esp;
        begin
            @(posedge eval_dia);
            // mood_fsm y growth_fsm son registrados: actualizan su estado en
            // el flanco de subida SIGUIENTE al de eval_dia. Se esperan 2
            // flancos de bajada antes de comparar.
            repeat (2) @(negedge clk);
            if (dut.u_tracker.hechos_ayer != h_esp || dut.u_tracker.fallos_ayer != f_esp ||
                pct_ayer != pct_esp || racha != racha_esp ||
                animo !== animo_esp || etapa !== etapa_esp || hora != 7 || minuto != 0) begin
                errores = errores + 1;
                $display("ERROR dia %0d: %0d/%0d pct=%0d racha=%0d animo=%0d etapa=%0d (%0d:%0d)",
                         dia, dut.u_tracker.hechos_ayer, dut.u_tracker.fallos_ayer,
                         pct_ayer, racha, animo, etapa, hora, minuto);
                $display("          esperado %0d/%0d pct=%0d racha=%0d animo=%0d etapa=%0d",
                         h_esp, f_esp, pct_esp, racha_esp, animo_esp, etapa_esp);
            end else
                $display("OK dia %0d (t=%0t): %0d hechos / %0d fallos -> %0d %% racha=%0d animo=%0d etapa=%0d",
                         dia, $time, h_esp, f_esp, pct_ayer, racha, animo, etapa);
        end
    endtask

    // Perro guardian: evita simulaciones colgadas
    initial begin
        #20_000_000;
        $display("ERROR: tiempo limite alcanzado");
        $display("RESULTADO tb_habitpet_top: FAIL (timeout)");
        $finish;
    end

    initial begin
        $display("=== tb_habitpet_top: inicio (MODO SIM) ===");
        sw[3:0] = 4'd7;        // despertar 07:00
        sw[6:4] = 3'd3;        // 5 + 3 = 8 h de sueno -> dormir 23:00
        repeat (20) @(negedge clk);
        rst_n = 1'b1;
        repeat (30) @(negedge clk);
        if (hora != 7 || minuto != 0 || dormir_h != 23 || desp_h != 7 || !despierto ||
            animo !== NORMAL || etapa !== EGG) begin
            errores = errores + 1;
            $display("ERROR: estado inicial %0d:%0d dormir=%0d animo=%0d etapa=%0d",
                     hora, minuto, dormir_h, animo, etapa);
        end else $display("OK: estado inicial 07:00, dormir 23:00, NORMAL, EGG");

        mascara = 4'b1111; verifica_dia(1, 94,  0, 100, 1, HAPPY,  EGG);
        mascara = 4'b0000; verifica_dia(2,  0, 94,   0, 0, NORMAL, EGG);
        mascara = 4'b1001; verifica_dia(3, 32, 62,  34, 0, NORMAL, EGG);
        mascara = 4'b1111; verifica_dia(4, 94,  0, 100, 1, HAPPY,  EGG);
                           verifica_dia(5, 94,  0, 100, 2, HAPPY,  EGG);
                           verifica_dia(6, 94,  0, 100, 3, HAPPY,  BABY);
        mascara = 4'b0000; verifica_dia(7,  0, 94,   0, 0, NORMAL, BABY);

        $display("Tramas UART validas: %0d, invalidas: %0d", tramas_ok, tramas_mal);
        if (tramas_ok < 100 || tramas_mal != 0) begin
            errores = errores + 1;
            $display("ERROR: enlace UART");
        end
        $display("Conmutaciones del latido: %0d", n_latido);
        if (n_latido < 1000) begin errores = errores + 1; $display("ERROR: latido detenido"); end

        if (errores == 0) $display("RESULTADO tb_habitpet_top: PASS");
        else              $display("RESULTADO tb_habitpet_top: FAIL (%0d errores)", errores);
        $finish;
    end

endmodule
