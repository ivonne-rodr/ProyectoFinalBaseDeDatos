USE BibliotecaFEI;
GO
/* Procedimiento: dbo.sps_reporte_adeudos_alumnos
Objetivo: Reporte 3 (DQL). Auditoría y adeudos totales por multas de los alumnos: sanciones
registradas, liquidadas y con saldo, multa calculada, total pagado y saldo pendiente,
con su estatus respecto al límite de $50.
Autor: Axel Yair Chavarria Ortiz | Requerimientos/RN: RF-15, RF-20 / RN-03, RN-04, RN-11, RN-12, RN-13
Parámetros, tipos y valores permitidos:
 @idUsuario NVARCHAR(10) = NULL   opcional; si se indica, debe existir y ser alumno (rol R1). NULL = todos
@fechaCorte DATE = NULL  fecha hasta la cual corre la multa y se consideran los pagos;
NULL = fecha actual (GETDATE())
@soloConAdeudo BIT = 0 ,  1 = solo alumnos con saldo pendiente; 0 = todos los alumnos
Resultado/columnas o identificador de salida:
Filas por alumno: idUsuario, nombreCompleto, rol, totalSanciones, sancionesLiquidadas,
sancionesConSaldo, multaTotalCalculada, totalPagado, saldoPendiente, estatusAdeudo
@salida: 200 = éxito, 400 = validación, 500 = error interno
mensaje: descripción del resultado
Validaciones, errores y permisos requeridos:
Usuario inexistente o que no es alumno.
La multa no se guarda: días de retraso por montoSancionDia, hasta la entrega o la fecha de corte.
Saldo = multa calculada - pagos hasta el corte, nunca menor a 0 (RN-12, RN-13).
Solo suman multa los detalles con sanción registrada. Los pagos no se duplican porque
Sanciones es 1:1 con el detalle (UNIQUE folio_FK, codigoBarras_FK).
Permiso EXECUTE para usrBiblioteca.
Prueba válida, frontera e inválida:
Válida: alumno con una sanción vencida y sin pagos (saldo = multa).
Frontera: pago parcial; saldo exactamente $50 ('Con adeudo') y $51 ('Bloqueado');
alumno sin sanciones con @soloConAdeudo = 0 (aparece 'Al corriente') y = 1 (no aparece).
Inválida: usuario inexistente o que es docente o bibliotecario.
*/
CREATE OR ALTER PROCEDURE dbo.sps_reporte_adeudos_alumnos
    @idUsuario NVARCHAR(10) = NULL,
    @fechaCorte DATE = NULL,
    @soloConAdeudo BIT = 0,
    @salida INT OUTPUT,
    @mensaje NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    SET @idUsuario = NULLIF(LTRIM(RTRIM(@idUsuario)), '');
    SET @fechaCorte = ISNULL(@fechaCorte, CAST(GETDATE() AS DATE));
    SET @soloConAdeudo = ISNULL(@soloConAdeudo, 0);

    IF @idUsuario IS NOT NULL
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM Usuarios WHERE idUsuario = @idUsuario)
        BEGIN
            SET @salida = 400;
            SET @mensaje = 'El usuario especificado no existe';
            RETURN;
        END

        IF NOT EXISTS (
            SELECT 1
            FROM Usuarios u
            WHERE u.idUsuario = @idUsuario
              AND u.idRol_FK = 'R1'
        )
        BEGIN
            SET @salida = 400;
            SET @mensaje = 'El usuario especificado no corresponde a un alumno';
            RETURN;
        END
    END

    BEGIN TRY
        SELECT
            u.idUsuario,
            LTRIM(CONCAT(u.nombre, ' ' + u.apPaterno, ' ' + u.apMaterno)) AS nombreCompleto,
            r.nombreRol AS rol,
            COUNT(s.numSancion) AS totalSanciones,
            ISNULL(SUM(
                CASE
                    WHEN s.numSancion IS NOT NULL
                         AND ISNULL(ps.totalPagadoSancion, 0) >=
                             CASE
                                 WHEN DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, @fechaCorte)) > 0
                                 THEN DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, @fechaCorte)) * t.montoSancionDia
                                 ELSE 0
                             END
                    THEN 1 ELSE 0
                END
            ), 0) AS sancionesLiquidadas,
            ISNULL(SUM(
                CASE
                    WHEN s.numSancion IS NOT NULL
                         AND ISNULL(ps.totalPagadoSancion, 0) <
                             CASE
                                 WHEN DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, @fechaCorte)) > 0
                                 THEN DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, @fechaCorte)) * t.montoSancionDia
                                 ELSE 0
                             END
                    THEN 1 ELSE 0
                END
            ), 0) AS sancionesConSaldo,
            CAST(ISNULL(SUM(
                CASE
                    WHEN s.numSancion IS NOT NULL
                         AND DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, @fechaCorte)) > 0
                    THEN DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, @fechaCorte)) * t.montoSancionDia
                    ELSE 0
                END
            ), 0) AS DECIMAL(10,2)) AS multaTotalCalculada,
            CAST(ISNULL(SUM(ISNULL(ps.totalPagadoSancion, 0)), 0) AS DECIMAL(10,2)) AS totalPagado,
            CAST(
                CASE
                    WHEN ISNULL(SUM(
                        CASE
                            WHEN s.numSancion IS NOT NULL
                                 AND DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, @fechaCorte)) > 0
                            THEN DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, @fechaCorte)) * t.montoSancionDia
                            ELSE 0
                        END
                    ), 0) - ISNULL(SUM(ISNULL(ps.totalPagadoSancion, 0)), 0) < 0
                    THEN 0
                    ELSE ISNULL(SUM(
                        CASE
                            WHEN s.numSancion IS NOT NULL
                                 AND DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, @fechaCorte)) > 0
                            THEN DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, @fechaCorte)) * t.montoSancionDia
                            ELSE 0
                        END
                    ), 0) - ISNULL(SUM(ISNULL(ps.totalPagadoSancion, 0)), 0)
                END
                AS DECIMAL(10,2)
            ) AS saldoPendiente,
            CASE
                WHEN ISNULL(SUM(
                    CASE
                        WHEN s.numSancion IS NOT NULL
                             AND DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, @fechaCorte)) > 0
                        THEN DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, @fechaCorte)) * t.montoSancionDia
                        ELSE 0
                    END
                ), 0) - ISNULL(SUM(ISNULL(ps.totalPagadoSancion, 0)), 0) > 50 THEN 'Bloqueado (> $50)'
                WHEN ISNULL(SUM(
                    CASE
                        WHEN s.numSancion IS NOT NULL
                             AND DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, @fechaCorte)) > 0
                        THEN DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, @fechaCorte)) * t.montoSancionDia
                        ELSE 0
                    END
                ), 0) - ISNULL(SUM(ISNULL(ps.totalPagadoSancion, 0)), 0) > 0  THEN 'Con adeudo (<= $50)'
                ELSE 'Al corriente'
            END AS estatusAdeudo
        FROM Usuarios u
        JOIN Roles r
            ON r.idRol = u.idRol_FK
        LEFT JOIN Prestamos p
            ON p.idUsuario_FK = u.idUsuario
        LEFT JOIN DetallesPrestamo d
            ON d.folio_FK = p.folio
        LEFT JOIN Ejemplares e
            ON e.codigoBarras = d.codigoBarras_FK
        LEFT JOIN Materiales m
            ON m.idMaterial = e.idMaterial_FK
        LEFT JOIN TiposMateriales t
            ON t.idTipoMaterial = m.idTipoMaterial_FK
        LEFT JOIN Sanciones s
            ON s.folio_FK = d.folio_FK
           AND s.codigoBarras_FK = d.codigoBarras_FK
        LEFT JOIN (
            SELECT
                numSancion_FK,
                SUM(montoPago) AS totalPagadoSancion
            FROM Pagos
            WHERE fechaPago <= @fechaCorte
            GROUP BY numSancion_FK
        ) ps
            ON ps.numSancion_FK = s.numSancion
        WHERE r.idRol = 'R1'
          AND (@idUsuario IS NULL OR u.idUsuario = @idUsuario)
        GROUP BY
            u.idUsuario,
            u.nombre,
            u.apPaterno,
            u.apMaterno,
            r.nombreRol
        HAVING (
            @soloConAdeudo = 0
            OR (
                ISNULL(SUM(
                    CASE
                        WHEN s.numSancion IS NOT NULL
                             AND DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, @fechaCorte)) > 0
                        THEN DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, @fechaCorte)) * t.montoSancionDia
                        ELSE 0
                    END
                ), 0) - ISNULL(SUM(ISNULL(ps.totalPagadoSancion, 0)), 0)
            ) > 0
        )
        ORDER BY
            saldoPendiente DESC,
            nombreCompleto ASC;

        SET @salida = 200;
        SET @mensaje = 'Reporte de adeudos de alumnos generado correctamente';
    END TRY
    BEGIN CATCH
        SET @salida = 500;
        SET @mensaje = ERROR_MESSAGE();
    END CATCH
END;
GO
