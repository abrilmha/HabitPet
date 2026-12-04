//==============================================================================
// Proyecto    : HabitPet - Mascota virtual "Loti"
// Archivo     : sleep_scheduler.v
//------------------------------------------------------------------------------
// Descripcion:
//   Planificador del horario de sueno.
//   A partir de la hora de despertar (desp_h_in) y de la duracion del sueno
//   (dur_h_in) calcula la hora de dormir:
//
//        hora_dormir = (hora_despertar + 24 - duracion) mod 24
//
//   y genera:
//     despierto   : 1 mientras la hora actual esta en [despertar, dormir).
//                   Habilita los recordatorios periodicos (agua, pausa,
//                   pantalla). Durante el sueno no hay recordatorios.
//     trig_dormir : pulso al llegar la hora de dormir (HH:00). Dispara el
//                   recordatorio del habito "dormir".
//     fin_dia     : pulso al llegar la hora de despertar (HH:00). Cierra el
//                   dia de HabitPet: el dia va de despertar a despertar, de
//                   modo que el habito de dormir pertenece al dia evaluado.
//
//   Logica: el calculo de la hora de dormir usa un sumador de 6 bits y una
//   resta condicional, todo registrado. 'despierto' son comparadores de 5 bits
//   (combinacional minima). Se calcula de forma combinacional a partir de la
//   hora registrada del RTC para que cambie en el MISMO ciclo que tick_min.
//
// Rangos:
//   desp_h_in : 0..23 (valores mayores se saturan a 23)
//   dur_h_in  : 1..15 horas (0 se trata como 1)
//==============================================================================
`timescale 1ns/1ps

module sleep_scheduler (
    input  wire       clk,
    input  wire       rst,
    input  wire       tick_min,      // pulso de minuto del RTC
    input  wire [4:0] hora,          // hora actual (RTC)
    input  wire [5:0] minuto,        // minuto actual (RTC)
    input  wire [4:0] desp_h_in,     // hora de despertar (interruptores)
    input  wire [3:0] dur_h_in,      // duracion del sueno en horas
    output reg  [4:0] desp_h,        // hora de despertar registrada
    output reg  [4:0] dormir_h,      // hora de dormir calculada
    output wire       despierto,     // 1 = periodo de vigilia
    output reg        trig_dormir,   // pulso: hora de dormir
    output reg        fin_dia        // pulso: hora de despertar (cierre del dia)
);

    //--------------------------------------------------------------------------
    // Normalizacion de la configuracion
    //--------------------------------------------------------------------------
    wire [4:0] desp_c = (desp_h_in > 5'd23) ? 5'd23 : desp_h_in;
    wire [3:0] dur_c  = (dur_h_in == 4'd0)  ? 4'd1  : dur_h_in;

    // desp + 24 - dur esta en [9, 46] -> 6 bits sin signo
    wire [5:0] suma     = {1'b0, desp_c} + 6'd24 - {2'b00, dur_c};
    wire [5:0] suma_m24 = suma - 6'd24;
    wire [4:0] dormir_c = (suma >= 6'd24) ? suma_m24[4:0] : suma[4:0];

    //--------------------------------------------------------------------------
    // Registros de configuracion y pulsos
    //--------------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            desp_h      <= 5'd7;
            dormir_h    <= 5'd23;
            trig_dormir <= 1'b0;
            fin_dia     <= 1'b0;
        end else begin
            desp_h      <= desp_c;
            dormir_h    <= dormir_c;
            trig_dormir <= tick_min && (hora == dormir_h) && (minuto == 6'd0);
            fin_dia     <= tick_min && (hora == desp_h)   && (minuto == 6'd0);
        end
    end

    //--------------------------------------------------------------------------
    // Ventana de vigilia (contempla el caso en que cruza la medianoche)
    //   desp < dormir : despierto si desp <= hora < dormir
    //   desp > dormir : despierto si hora >= desp  o  hora < dormir
    //--------------------------------------------------------------------------
    assign despierto = (desp_h < dormir_h) ?
                       ((hora >= desp_h) && (hora < dormir_h)) :
                       ((hora >= desp_h) || (hora < dormir_h));

endmodule
