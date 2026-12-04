//==============================================================================
// Proyecto    : HabitPet - Mascota virtual "Loti"
// Archivo     : rtc.v
//------------------------------------------------------------------------------
// Descripcion:
//   Reloj de tiempo real (horas:minutos:segundos, formato 24 h).
//   Avanza un segundo cada vez que llega 'tick_seg' (pulso de clk_tick).
//   En modo DEMO/SIM basta con acelerar 'tick_seg'; este modulo no cambia.
//
//   Genera dos pulsos de 1 ciclo:
//     tick_s   : el segundo acaba de cambiar.
//     tick_min : el minuto acaba de cambiar. En el MISMO ciclo en que
//                tick_min = 1, las salidas hora/minuto ya muestran el valor
//                nuevo (ambos se registran en el mismo flanco). Los demas
//                modulos usan esta propiedad para comparar la hora.
//
//   Modo ajuste (modo_ajuste = 1):
//     - El reloj se detiene y los segundos se ponen en 0.
//     - inc_hora  : suma 1 hora (23 -> 0).
//     - inc_min10 : suma 10 minutos (50..59 -> 0..9, sin acarreo a la hora).
//     - No se generan tick_s ni tick_min (los habitos no avanzan).
//
// Parametros:
//   HORA_INI, MIN_INI : hora cargada al reset.
//
// Tamanos: hora 5 bits (0-23), minuto y segundo 6 bits (0-59).
//==============================================================================
`timescale 1ns/1ps

module rtc #(
    parameter [4:0] HORA_INI = 5'd7,
    parameter [5:0] MIN_INI  = 6'd0
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       tick_seg,      // habilitacion: 1 segundo
    input  wire       modo_ajuste,   // 1 = reloj detenido para ajustar
    input  wire       inc_hora,      // pulso: +1 hora (solo en ajuste)
    input  wire       inc_min10,     // pulso: +10 minutos (solo en ajuste)
    output reg  [4:0] hora,
    output reg  [5:0] minuto,
    output reg  [5:0] segundo,
    output reg        tick_s,        // pulso: segundo actualizado
    output reg        tick_min       // pulso: minuto actualizado
);

    always @(posedge clk) begin
        if (rst) begin
            hora     <= HORA_INI;
            minuto   <= MIN_INI;
            segundo  <= 6'd0;
            tick_s   <= 1'b0;
            tick_min <= 1'b0;
        end else begin
            tick_s   <= 1'b0;
            tick_min <= 1'b0;

            if (modo_ajuste) begin
                //------------------------ AJUSTE ------------------------
                segundo <= 6'd0;
                if (inc_hora)
                    hora <= (hora == 5'd23) ? 5'd0 : hora + 5'd1;
                if (inc_min10)
                    minuto <= (minuto >= 6'd50) ? (minuto - 6'd50) : (minuto + 6'd10);
            end else if (tick_seg) begin
                //------------------------ CONTEO ------------------------
                tick_s <= 1'b1;
                if (segundo == 6'd59) begin
                    segundo  <= 6'd0;
                    tick_min <= 1'b1;
                    if (minuto == 6'd59) begin
                        minuto <= 6'd0;
                        hora   <= (hora == 5'd23) ? 5'd0 : hora + 5'd1;
                    end else begin
                        minuto <= minuto + 6'd1;
                    end
                end else begin
                    segundo <= segundo + 6'd1;
                end
            end
        end
    end

endmodule
