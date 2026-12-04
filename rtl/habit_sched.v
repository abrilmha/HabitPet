//==============================================================================
// Proyecto    : HabitPet - Mascota virtual "Loti"
// Archivo     : habit_sched.v
//------------------------------------------------------------------------------
// Descripcion:
//   Programador generico de UN habito. Se instancia 4 veces en habitpet_top:
//
//     Habito          PERIODICO  PERIODO_MIN  VENTANA_MIN  Disparo
//     0 Agua              1          30           10       interno
//     1 Pausa activa      1          60           15       interno
//     2 Descanso pantalla 1          20            5       interno
//     3 Dormir            0          --           30       trig_dormir
//
//   Funcionamiento:
//   - Modo periodico: mientras 'habilita' = 1 se cuentan minutos; cada
//     PERIODO_MIN minutos se activa un recordatorio (cadencia fija, la
//     respuesta del usuario no desplaza el siguiente recordatorio).
//   - Modo disparado: el recordatorio se activa con el pulso 'disparo'.
//   - Al activarse: pendiente = 1 y 'restante' = VENTANA_MIN (minutos).
//   - Si el usuario pulsa el boton mientras esta pendiente -> hecho_p (1 ciclo).
//   - Si se agota la ventana (o llega un nuevo recordatorio sin atender el
//     anterior) -> fallo_p (1 ciclo).
//   - Pulsar sin recordatorio pendiente no tiene efecto.
//   - Con habilita = 0 (Loti dormida) todo se limpia SIN penalizacion.
//
//   Detalle de temporizacion: el primer minuto tras activarse 'habilita' no
//   se cuenta (registro hab_prev). Asi, si se despierta a las 07:00 el primer
//   recordatorio de agua es exactamente a las 07:30.
//
// Parametros: PERIODO_MIN y VENTANA_MIN en minutos (1..255, VENTANA < PERIODO).
//==============================================================================
`timescale 1ns/1ps

module habit_sched #(
    parameter integer PERIODICO   = 1,
    parameter integer PERIODO_MIN = 30,
    parameter integer VENTANA_MIN = 10
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       tick_min,     // pulso de minuto
    input  wire       habilita,     // 1 = el habito esta activo (despierto)
    input  wire       disparo,      // inicio externo (solo modo no periodico)
    input  wire       boton,        // pulso de confirmacion (antirrebote)
    output reg        pendiente,    // recordatorio activo
    output reg        hecho_p,      // pulso: habito cumplido
    output reg        fallo_p,      // pulso: habito vencido
    output reg  [7:0] restante      // minutos que quedan de la ventana
);

    localparam [7:0] PER_M1 = PERIODO_MIN - 1;
    localparam [7:0] VENT   = VENTANA_MIN;

    reg [7:0] cnt_per;              // minutos transcurridos del periodo
    reg       hab_prev;             // habilita del ciclo anterior

    // Eventos (logica combinacional pequena)
    wire cuenta   = habilita & hab_prev & tick_min;
    wire fin_per  = cuenta & (cnt_per == PER_M1);
    wire inicio   = (PERIODICO != 0) ? fin_per : (habilita & disparo);
    wire vence    = pendiente & tick_min & (restante <= 8'd1);
    wire ok_ahora = pendiente & boton;
    wire falla    = pendiente & ~boton & (vence | inicio);

    always @(posedge clk) begin
        if (rst) begin
            cnt_per   <= 8'd0;
            hab_prev  <= 1'b0;
            pendiente <= 1'b0;
            hecho_p   <= 1'b0;
            fallo_p   <= 1'b0;
            restante  <= 8'd0;
        end else begin
            hab_prev <= habilita;
            hecho_p  <= 1'b0;
            fallo_p  <= 1'b0;

            if (!habilita) begin
                // Habito inactivo: limpiar sin penalizar
                cnt_per   <= 8'd0;
                pendiente <= 1'b0;
                restante  <= 8'd0;
            end else begin
                // Contador del periodo (solo modo periodico)
                if ((PERIODICO != 0) && cuenta)
                    cnt_per <= fin_per ? 8'd0 : cnt_per + 8'd1;

                // Resultado del recordatorio anterior
                hecho_p <= ok_ahora;
                fallo_p <= falla;

                // Estado del recordatorio
                if (inicio) begin
                    pendiente <= 1'b1;
                    restante  <= VENT;
                end else if (ok_ahora | falla) begin
                    pendiente <= 1'b0;
                    restante  <= 8'd0;
                end else if (pendiente & tick_min) begin
                    restante  <= restante - 8'd1;
                end
            end
        end
    end

endmodule
