USE BibliotecaFEI;
GO
/* Procedimiento: dbo.sps_reporte_circulacion
Objetivo: Reporte 2 (DQL). Análisis de circulación e inventario de ejemplares por clasificación
USBI y tipo de material: títulos, ejemplares totales, disponibles y no disponibles (prestados),
préstamos del periodo (activos y devueltos) y renovaciones.
Autor: Ivonne Irais Rodrigueez Jimenez | Requerimientos/RN: RF-14, RF-22 / RN-05, RN-06, RN-10
Parámetros, tipos y valores permitidos:
@clasifUsbi NVARCHAR(8) = NULL   opcional; NULL = todas las clasificaciones
@soloConMovimiento BIT = 0 , 1 = solo clasificaciones con préstamos en el periodo, 0 = incluye también las que no tuvieron préstamos
@fechaInicio DATE = NULL 
@fechaFin DATE = NULL           
Resultado/columnas o identificador de salida:
Filas por clasificación y tipo: clasifUsbi, tipoMaterial, totalTitulos, totalEjemplares,
ejemplaresDisponibles, ejemplaresNoDisponibles, totalPrestamosPeriodo,
prestamosActivosPeriodo, prestamosDevueltosPeriodo, renovacionesPeriodo, prestamosPorEjemplar.
@salida: 200 = éxito, 400 = validación, 500 = error interno
@mensaje: descripción del resultado
Validaciones, errores y permisos requeridos:
Fecha de inicio mayor que la de fin.
Los ejemplares y títulos se cuentan con COUNT(DISTINCT) para evitar duplicados por el JOIN
con los detalles de préstamo. Las clasificaciones iguales de distintos títulos se agrupan.
Usa JOIN, LEFT JOIN, COUNT, SUM, GROUP BY y HAVING.
Permiso EXECUTE para usrBiblioteca.
Prueba válida, frontera e inválida:
Válida: sin filtros, devuelve todas las clasificaciones con su inventario.
Frontera: clasificación sin préstamos con @soloConMovimiento = 0 (aparece en 0) y = 1 (no aparece);
rango de fechas sin resultados.
Inválida: @fechaInicio > @fechaFin.
*/
CREATE OR ALTER PROCEDURE dbo.sps_reporte_circulacion
    @clasifUsbi NVARCHAR(8) = NULL,
    @soloConMovimiento BIT = 0,
    @fechaInicio DATE = NULL,
    @fechaFin DATE = NULL,
    @salida INT OUTPUT,
    @mensaje NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    SET @clasifUsbi = NULLIF(LTRIM(RTRIM(@clasifUsbi)), '');
    SET @soloConMovimiento = ISNULL(@soloConMovimiento, 0);

    IF @fechaInicio IS NOT NULL AND @fechaFin IS NOT NULL AND @fechaInicio > @fechaFin
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'La fecha de inicio no puede ser mayor que la fecha de fin';
        RETURN;
    END

    BEGIN TRY
        SELECT
            m.clasifUsbi,
            t.nombreTipo AS tipoMaterial,
            COUNT(DISTINCT m.idMaterial) AS totalTitulos,
            COUNT(DISTINCT e.codigoBarras) AS totalEjemplares,
            COUNT(DISTINCT CASE WHEN e.estado = 1 THEN e.codigoBarras END) AS ejemplaresDisponibles,
            COUNT(DISTINCT CASE WHEN e.estado = 0 THEN e.codigoBarras END) AS ejemplaresNoDisponibles,
            COUNT(d.codigoBarras_FK) AS totalPrestamosPeriodo,
            ISNULL(SUM(CASE WHEN d.codigoBarras_FK IS NOT NULL AND d.fechaEntrega IS NULL THEN 1 ELSE 0 END), 0) AS prestamosActivosPeriodo,
            ISNULL(SUM(CASE WHEN d.codigoBarras_FK IS NOT NULL AND d.fechaEntrega IS NOT NULL THEN 1 ELSE 0 END), 0) AS prestamosDevueltosPeriodo,
            ISNULL(SUM(CASE WHEN d.codigoBarras_FK IS NOT NULL THEN ISNULL(d.renovacionesRealizadas, 0) ELSE 0 END), 0) AS renovacionesPeriodo,
            CAST(
                CAST(COUNT(d.codigoBarras_FK) AS DECIMAL(8,2))
                / NULLIF(COUNT(DISTINCT e.codigoBarras), 0)
                AS DECIMAL(8,2)
            ) AS prestamosPorEjemplar
        FROM Materiales m
        JOIN TiposMateriales t
            ON t.idTipoMaterial = m.idTipoMaterial_FK
        LEFT JOIN Ejemplares e
            ON e.idMaterial_FK = m.idMaterial
        LEFT JOIN DetallesPrestamo d
            ON d.codigoBarras_FK = e.codigoBarras
           AND (@fechaInicio IS NULL OR d.fechaSalida >= @fechaInicio)
           AND (@fechaFin IS NULL OR d.fechaSalida <= @fechaFin)
        WHERE (@clasifUsbi IS NULL OR m.clasifUsbi = @clasifUsbi)
        GROUP BY
            m.clasifUsbi,
            t.nombreTipo
        HAVING (@soloConMovimiento = 0 OR COUNT(d.codigoBarras_FK) > 0)
        ORDER BY
            totalPrestamosPeriodo DESC,
            m.clasifUsbi ASC;

        SET @salida = 200;
        SET @mensaje = 'Reporte de circulación generado correctamente';
    END TRY
    BEGIN CATCH
        SET @salida = 500;
        SET @mensaje = ERROR_MESSAGE();
    END CATCH
END;
GO
