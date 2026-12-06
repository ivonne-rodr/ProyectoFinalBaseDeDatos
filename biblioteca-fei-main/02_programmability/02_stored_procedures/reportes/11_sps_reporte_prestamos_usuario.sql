USE BibliotecaFEI;
GO
/* Procedimiento: dbo.sps_reporte_prestamos_usuario
Objetivo: Reporte 1 (DQL). Historial y conteo de préstamos por usuario: folios, ejemplares
prestados, activos (vigentes y vencidos), devueltos y fechas del primer y último préstamo.
Autor: Abdias Arcos Sanchez | Requerimientos/RN: RF-12 / RN-09, RN-06
Parámetros, tipos y valores permitidos:
@idUsuario NVARCHAR(10) = NULL opcional; si se indica, debe existir. NULL = todos los usuarios
@soloConPrestamos BIT = 0, 1 = omite usuarios sin préstamos; 0 = los incluye con conteo en 0
@fechaInicio DATE = NULL opcional; filtra por fechaSalida >= @fechaInicio
@fechaFin DATE = NULL  opcional; filtra por fechaSalida <= @fechaFin
Resultado/columnas o identificador de salida:
Filas por usuario: idUsuario, nombreCompleto, rol, totalFolios, totalEjemplaresPrestados,
prestamosActivos, prestamosVigentes, prestamosVencidos, prestamosDevueltos,
primerPrestamo, ultimoPrestamo.
@salida: 200 = éxito, 400 = validación, 500 = error interno
@mensaje: descripción del resultado
Validaciones, errores y permisos requeridos:
Fecha de inicio mayor que la de fin; usuario inexistente.
Vigente/vencido se calcula contra GETDATE(), no se guarda.
Usa JOIN, LEFT JOIN, COUNT, SUM, MIN, MAX, GROUP BY y HAVING.
Permiso EXECUTE para usrBiblioteca; usrAlumno y usrDocente solo con su propio idUsuario.
Prueba válida, frontera e inválida:
Válida: usuario con préstamos activos y devueltos.
Frontera: usuario sin préstamos con @soloConPrestamos = 0 (aparece en 0) y = 1 (no aparece);
rango de fechas sin resultados.
Inválida: @fechaInicio > @fechaFin o usuario inexistente.
*/

CREATE OR ALTER PROCEDURE dbo.sps_reporte_prestamos_usuario
    @idUsuario NVARCHAR(10) = NULL,
    @soloConPrestamos BIT = 0,
    @fechaInicio DATE = NULL,
    @fechaFin DATE = NULL,
    @salida INT OUTPUT,
    @mensaje NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    SET @idUsuario = NULLIF(LTRIM(RTRIM(@idUsuario)), '');
    SET @soloConPrestamos = ISNULL(@soloConPrestamos, 0);

    IF @fechaInicio IS NOT NULL AND @fechaFin IS NOT NULL AND @fechaInicio > @fechaFin
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'La fecha de inicio no puede ser mayor que la fecha de fin';
        RETURN;
    END

    IF @idUsuario IS NOT NULL AND NOT EXISTS (SELECT 1 FROM Usuarios WHERE idUsuario = @idUsuario)
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El usuario especificado no existe';
        RETURN;
    END

    BEGIN TRY
        SELECT
            u.idUsuario,
            LTRIM(CONCAT(u.nombre, ' ' + u.apPaterno, ' ' + u.apMaterno)) AS nombreCompleto,
            r.nombreRol AS rol,
            COUNT(DISTINCT p.folio) AS totalFolios,
            COUNT(d.codigoBarras_FK) AS totalEjemplaresPrestados,
            ISNULL(SUM(CASE WHEN d.codigoBarras_FK IS NOT NULL AND d.fechaEntrega IS NULL THEN 1 ELSE 0 END), 0) AS prestamosActivos,
            ISNULL(SUM(CASE WHEN d.codigoBarras_FK IS NOT NULL AND d.fechaEntrega IS NULL AND d.fechaLimite >= CAST(GETDATE() AS DATE) THEN 1 ELSE 0 END), 0) AS prestamosVigentes,
            ISNULL(SUM(CASE WHEN d.codigoBarras_FK IS NOT NULL AND d.fechaEntrega IS NULL AND d.fechaLimite < CAST(GETDATE() AS DATE) THEN 1 ELSE 0 END), 0) AS prestamosVencidos,
            ISNULL(SUM(CASE WHEN d.codigoBarras_FK IS NOT NULL AND d.fechaEntrega IS NOT NULL THEN 1 ELSE 0 END), 0) AS prestamosDevueltos,
            MIN(d.fechaSalida) AS primerPrestamo,
            MAX(d.fechaSalida) AS ultimoPrestamo
        FROM Usuarios u
        JOIN Roles r
            ON r.idRol = u.idRol_FK
        LEFT JOIN Prestamos p
            ON p.idUsuario_FK = u.idUsuario
        LEFT JOIN DetallesPrestamo d
            ON d.folio_FK = p.folio
           AND (@fechaInicio IS NULL OR d.fechaSalida >= @fechaInicio)
           AND (@fechaFin IS NULL OR d.fechaSalida <= @fechaFin)
        WHERE (@idUsuario IS NULL OR u.idUsuario = @idUsuario)
        GROUP BY
            u.idUsuario,
            u.nombre,
            u.apPaterno,
            u.apMaterno,
            r.nombreRol
        HAVING (@soloConPrestamos = 0 OR COUNT(d.codigoBarras_FK) > 0)
        ORDER BY
            totalEjemplaresPrestados DESC,
            u.apPaterno ASC,
            u.nombre ASC;

        SET @salida = 200;
        SET @mensaje = 'Reporte de préstamos por usuario generado correctamente';
    END TRY
    BEGIN CATCH
        SET @salida = 500;
        SET @mensaje = ERROR_MESSAGE();
    END CATCH
END;
GO
