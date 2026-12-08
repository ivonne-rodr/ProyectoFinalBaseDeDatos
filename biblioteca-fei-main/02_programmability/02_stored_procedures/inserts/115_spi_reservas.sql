USE BibliotecaFEI;
GO

CREATE OR ALTER PROCEDURE dbo.spi_reservas
    @idUsuario_FK NVARCHAR(10),
    @idMaterial_FK INT,
    @idReserva INT OUTPUT,
    @salida INT OUTPUT,
    @mensaje NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET @idReserva = NULL;
    SET @idUsuario_FK = LTRIM(RTRIM(@idUsuario_FK));

    -- 1. Validar que el usuario exista
    IF NOT EXISTS (SELECT 1 FROM Usuarios WHERE idUsuario = @idUsuario_FK)
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El usuario no existe';
        RETURN;
    END

    -- 2. Validar que el material exista
    IF NOT EXISTS (SELECT 1 FROM Materiales WHERE idMaterial = @idMaterial_FK)
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El material no existe';
        RETURN;
    END

    -- 3. AQUÍ SE CALCULA EL ADEUDO DIRECTAMENTE (sin función auxiliar)
    DECLARE @adeudoTotal DECIMAL(8,2) = 0;

    SELECT @adeudoTotal = ISNULL(SUM(
        (DATEDIFF(DAY, s.fechaInicio, ISNULL(s.fechaFinal, CAST(GETDATE() AS DATE))) * tm.montoSancionDia)
        - ISNULL(p.totalPagado, 0)
    ), 0)
    FROM Sanciones s
    JOIN DetallesPrestamo dp ON dp.folio_FK = s.folio_FK AND dp.codigoBarras_FK = s.codigoBarras_FK
    JOIN Prestamos pr        ON pr.folio = dp.folio_FK
    JOIN Ejemplares ej       ON ej.codigoBarras = dp.codigoBarras_FK
    JOIN Materiales m        ON m.idMaterial = ej.idMaterial_FK
    JOIN TiposMateriales tm  ON tm.idTipoMaterial = m.idTipoMaterial_FK
    OUTER APPLY (
        SELECT SUM(montoPago) AS totalPagado
        FROM Pagos
        WHERE numSancion_FK = s.numSancion
    ) p
    WHERE pr.idUsuario_FK = @idUsuario_FK;

    IF @adeudoTotal > 50.00
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El usuario tiene un adeudo mayor a $50 ($' + CAST(@adeudoTotal AS NVARCHAR(20)) + ')';
        RETURN;
    END

    -- 4. Validar que no haya ejemplares disponibles (todos deben estar prestados)
    IF EXISTS (SELECT 1 FROM Ejemplares WHERE idMaterial_FK = @idMaterial_FK AND estado = 1)
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'Hay ejemplares disponibles; solicite un préstamo directo';
        RETURN;
    END

    -- 5. Validar que no tenga ya una reserva activa del mismo material
    IF EXISTS (SELECT 1 FROM Reservas WHERE idUsuario_FK = @idUsuario_FK AND idMaterial_FK = @idMaterial_FK AND estadoReserva = 0)
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El usuario ya tiene una reserva activa para este material';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO Reservas (idUsuario_FK, idMaterial_FK, fechaReserva, estadoReserva)
        VALUES (@idUsuario_FK, @idMaterial_FK, CAST(GETDATE() AS DATE), 0);

        SET @idReserva = SCOPE_IDENTITY();

        COMMIT TRANSACTION;
        SET @salida = 200;
        SET @mensaje = 'Reserva registrada en lista de espera';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @idReserva = NULL;
        SET @salida = 500;
        SET @mensaje = ERROR_MESSAGE();
    END CATCH
END;
GO