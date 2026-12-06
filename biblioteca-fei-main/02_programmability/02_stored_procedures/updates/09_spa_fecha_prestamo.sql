USE BibliotecaFEI;
GO
/* Procedimiento: dbo.spa_fecha_prestamo
Objetivo: Actualizar la fecha de salida de un préstamo activo y recalcular su fecha límite
según el tipo de material; informa si queda vigente o vencido respecto a GETDATE().
Autor: Ivonne Irais Rodriguez Jimenez | Requerimientos/RN: RF-06, RF-21 / RN-06, RT-05
Parámetros, tipos y valores permitidos:
@folio_FK NVARCHAR(5) folio del préstamo, debe existir
@codigoBarras_FK NVARCHAR(10) ejemplar del detalle, debe existir en ese folio
@nuevaFechaSalida DATE  entre 2026-11-15 y 2026-12-15
Resultado/columnas o identificador de salida:
@nuevaFechaLimite DATE: nueva fecha límite = salida + diasPrestamo del tipo (NULL si falla)
@situacion NVARCHAR(10): 'Vigente' o 'Vencido' según GETDATE(); no se guarda
@salida: 200 = éxito, 400 = validación, 500 = error interno
@mensaje: descripción del resultado
Validaciones, errores y permisos requeridos:
Datos vacíos, fecha fuera de rango, detalle inexistente,
préstamo ya devuelto, préstamo que ya tiene sanción.
También actualiza Prestamos.fechaSolicitud a la salida más temprana del folio.
Permiso EXECUTE solo para usrBiblioteca.
Prueba válida, frontera e inválida:
Válida: préstamo activo sin sanción, nueva salida dentro del rango.
Frontera: nueva salida 2026-11-15 o 2026-12-15; literatura (45 días) frente a libro (7 días).
Inválida: préstamo devuelto, con sanción, detalle inexistente o fecha fuera de rango.
*/
CREATE OR ALTER PROCEDURE dbo.spa_fecha_prestamo
    @folio_FK NVARCHAR(5),
    @codigoBarras_FK NVARCHAR(10),
    @nuevaFechaSalida DATE,
    @nuevaFechaLimite DATE OUTPUT,
    @estatusPlazo NVARCHAR(10) OUTPUT,
    @salida INT OUTPUT,
    @mensaje NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET @nuevaFechaLimite = NULL;
    SET @estatusPlazo = NULL;

    SET @folio_FK = NULLIF(LTRIM(RTRIM(@folio_FK)), '');
    SET @codigoBarras_FK = NULLIF(LTRIM(RTRIM(@codigoBarras_FK)), '');

    IF @folio_FK IS NULL
       OR @codigoBarras_FK IS NULL
       OR @nuevaFechaSalida IS NULL
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'Faltan datos obligatorios';
        RETURN;
    END

    IF @nuevaFechaSalida NOT BETWEEN '2026-11-15' AND '2026-12-15'
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'La nueva fecha de salida debe estar entre el 15/11/2026 y el 15/12/2026';
        RETURN;
    END

    -- Verificar existencia del detalle y obtener días de préstamo por tipo de material
    DECLARE @fechaEntrega DATE,
            @diasPrestamo INT,
            @encontrado INT = 0;

    SELECT @encontrado = 1,
           @fechaEntrega = d.fechaEntrega,
           @diasPrestamo = t.diasPrestamo
    FROM DetallesPrestamo d
    JOIN Ejemplares e ON e.codigoBarras = d.codigoBarras_FK
    JOIN Materiales m ON m.idMaterial = e.idMaterial_FK
    JOIN TiposMateriales t ON t.idTipoMaterial = m.idTipoMaterial_FK
    WHERE d.folio_FK = @folio_FK
      AND d.codigoBarras_FK = @codigoBarras_FK;

    IF @encontrado = 0
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El detalle de préstamo no existe';
        RETURN;
    END

    IF @fechaEntrega IS NOT NULL
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'No se puede modificar la fecha de un préstamo ya devuelto';
        RETURN;
    END

    IF EXISTS (
        SELECT 1
        FROM Sanciones
        WHERE folio_FK = @folio_FK
          AND codigoBarras_FK = @codigoBarras_FK
    )
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'No se puede modificar la fecha de un préstamo que ya tiene sanción registrada';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        --  recalcular fecha límite 
        SET @nuevaFechaLimite = DATEADD(DAY, @diasPrestamo, @nuevaFechaSalida);

        SET @estatusPlazo = CASE
            WHEN @nuevaFechaLimite < CAST(GETDATE() AS DATE) THEN 'Vencido'
            ELSE 'Vigente'
        END;

        UPDATE DetallesPrestamo
        SET fechaSalida = @nuevaFechaSalida,
            fechaLimite = @nuevaFechaLimite,
            estadoDetalle = 0
        WHERE folio_FK = @folio_FK
          AND codigoBarras_FK = @codigoBarras_FK;

        UPDATE Prestamos
        SET fechaSolicitud = (
            SELECT MIN(fechaSalida)
            FROM DetallesPrestamo
            WHERE folio_FK = @folio_FK
        )
        WHERE folio = @folio_FK;

        COMMIT TRANSACTION;

        SET @salida = 200;
        SET @mensaje = 'Fecha de préstamo recalculada correctamente (' + @estatusPlazo + ')';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @nuevaFechaLimite = NULL;
        SET @estatusPlazo = NULL;
        SET @salida = 500;
        SET @mensaje = ERROR_MESSAGE();
    END CATCH
END;
GO