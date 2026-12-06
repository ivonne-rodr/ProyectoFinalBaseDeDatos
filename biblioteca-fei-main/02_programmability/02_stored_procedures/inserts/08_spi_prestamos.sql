USE BibliotecaFEI;
GO

/* Función auxiliar: adeudo total de un usuario (RN-04 / RN-12).
   Adeudo = multas calculadas de sus sanciones - pagos realizados. No se guarda en ninguna tabla. */
CREATE OR ALTER FUNCTION dbo.fn_adeudoUsuario (@idUsuario NVARCHAR(10))
RETURNS DECIMAL(8,2)
AS
BEGIN
    DECLARE @multas DECIMAL(8,2), @pagos DECIMAL(8,2);

    SELECT @multas = ISNULL(SUM(
        CASE WHEN DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, CAST(GETDATE() AS DATE))) > 0
             THEN DATEDIFF(DAY, d.fechaLimite, ISNULL(d.fechaEntrega, CAST(GETDATE() AS DATE))) * t.montoSancionDia
             ELSE 0 END), 0)
    FROM Sanciones s
    JOIN DetallesPrestamo d ON d.folio_FK = s.folio_FK AND d.codigoBarras_FK = s.codigoBarras_FK
    JOIN Prestamos p ON p.folio = d.folio_FK
    JOIN Ejemplares e ON e.codigoBarras = d.codigoBarras_FK
    JOIN Materiales m ON m.idMaterial = e.idMaterial_FK
    JOIN TiposMateriales t ON t.idTipoMaterial = m.idTipoMaterial_FK
    WHERE p.idUsuario_FK = @idUsuario;

    SELECT @pagos = ISNULL(SUM(pg.montoPago), 0)
    FROM Pagos pg
    JOIN Sanciones s ON s.numSancion = pg.numSancion_FK
    JOIN Prestamos p ON p.folio = s.folio_FK
    WHERE p.idUsuario_FK = @idUsuario;

    RETURN CASE WHEN @multas - @pagos < 0 THEN 0 ELSE @multas - @pagos END;
END;
GO


/* Procedimiento: dbo.spi_prestamos
Objetivo: Alta de préstamos; validar elegibilidad, disponibilidad, límites, adeudos y plazos.
Autor: Ivonne Irais Rodriguez Jimenez | Requerimientos/RN: RF-01, RF-04, RF-05, RF-06, RF-08, RF-09 / RN-01, RN-04, RN-05, RN-06, RN-08, RN-09, RN-12
Parámetros, tipos y valores permitidos:
  @folio NVARCHAR(5)         folio del préstamo; si no existe se crea, si existe se agrega el ejemplar a ese folio
  @idUsuario_FK NVARCHAR(10) matrícula o número de personal, debe existir
  @codigoBarras_FK NVARCHAR(10) ejemplar disponible
  @fechaSalida DATE          entre 2026-11-15 y 2026-12-15
Resultado/columnas o identificador de salida:
  @fechaLimite DATE: fecha límite calculada (NULL si falla)
  @salida: 200 = éxito, 400 = validación, 500 = error interno
  @mensaje: descripción del resultado
Validaciones, errores y permisos requeridos:
  Usuario inexistente, folio de otro usuario, ejemplar inexistente o no disponible,
  adeudo mayor a $50, límite por tipo excedido, mismo título ya prestado, fecha fuera de rango.
  Permiso EXECUTE solo para usrBiblioteca.
Prueba válida, frontera e inválida:
  Válida: usuario sin adeudo, ejemplar disponible.
  Frontera: quinto libro (límite 4) rechazado; cuarto libro aceptado.
  Inválida: usuario inexistente, ejemplar ya prestado, adeudo mayor a $50.
*/
CREATE OR ALTER PROCEDURE dbo.spi_prestamos
    @folio NVARCHAR(5),
    @idUsuario_FK NVARCHAR(10),
    @codigoBarras_FK NVARCHAR(10),
    @fechaSalida DATE,
    @fechaLimite DATE OUTPUT,
    @salida INT OUTPUT,
    @mensaje NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET @fechaLimite = NULL;

    SET @folio           = NULLIF(LTRIM(RTRIM(@folio)), '');
    SET @idUsuario_FK    = NULLIF(LTRIM(RTRIM(@idUsuario_FK)), '');
    SET @codigoBarras_FK = NULLIF(LTRIM(RTRIM(@codigoBarras_FK)), '');

    IF @folio IS NULL OR @idUsuario_FK IS NULL OR @codigoBarras_FK IS NULL OR @fechaSalida IS NULL
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'Faltan datos obligatorios';
        RETURN;
    END

    IF @fechaSalida NOT BETWEEN '2026-11-15' AND '2026-12-15'
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'La fecha de salida debe estar entre el 15/11/2026 y el 15/12/2026';
        RETURN;
    END

    -- RN-01 / RN-09: usuario registrado
    IF NOT EXISTS (SELECT 1 FROM Usuarios WHERE idUsuario = @idUsuario_FK)
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El usuario no está registrado';
        RETURN;
    END

    -- El folio, si ya existe, debe pertenecer al mismo usuario
    IF EXISTS (SELECT 1 FROM Prestamos WHERE folio = @folio AND idUsuario_FK <> @idUsuario_FK)
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El folio pertenece a otro usuario';
        RETURN;
    END

    -- Ejemplar existente
    DECLARE @idMaterial INT, @idTipo NVARCHAR(5), @estado BIT;
    SELECT @idMaterial = e.idMaterial_FK,
           @estado = e.estado,
           @idTipo = m.idTipoMaterial_FK
    FROM Ejemplares e
    JOIN Materiales m ON m.idMaterial = e.idMaterial_FK
    WHERE e.codigoBarras = @codigoBarras_FK;

    IF @idMaterial IS NULL
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El ejemplar no existe';
        RETURN;
    END

    -- Disponibilidad: estado = 1 y sin detalle activo
    IF @estado = 0 OR EXISTS (
        SELECT 1
        FROM DetallesPrestamo
        WHERE codigoBarras_FK = @codigoBarras_FK AND fechaEntrega IS NULL
    )
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El ejemplar no está disponible';
        RETURN;
    END

    -- RN-04 / RN-12: adeudo mayor a $50
    IF dbo.fn_adeudoUsuario(@idUsuario_FK) > 50
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El usuario tiene un adeudo mayor a $50';
        RETURN;
    END

    -- RN-08: no tener ya prestado el mismo título
    IF EXISTS (
        SELECT 1
        FROM DetallesPrestamo d
        JOIN Prestamos p ON p.folio = d.folio_FK
        JOIN Ejemplares e ON e.codigoBarras = d.codigoBarras_FK
        WHERE p.idUsuario_FK = @idUsuario_FK
          AND d.fechaEntrega IS NULL
          AND e.idMaterial_FK = @idMaterial
    )
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El usuario ya tiene prestado este título';
        RETURN;
    END

    -- RN-05: límite por tipo de material
    DECLARE @limite INT, @dias INT, @activos INT;
    SELECT @limite = maxPrestamosSimultaneos,
           @dias = diasPrestamo
    FROM TiposMateriales
    WHERE idTipoMaterial = @idTipo;

    SELECT @activos = COUNT(*)
    FROM DetallesPrestamo d
    JOIN Prestamos p ON p.folio = d.folio_FK
    JOIN Ejemplares e ON e.codigoBarras = d.codigoBarras_FK
    JOIN Materiales m ON m.idMaterial = e.idMaterial_FK
    WHERE p.idUsuario_FK = @idUsuario_FK
      AND d.fechaEntrega IS NULL
      AND m.idTipoMaterial_FK = @idTipo;

    IF @activos >= @limite
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'Se alcanzó el límite de préstamos simultáneos para este tipo de material';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM Prestamos WHERE folio = @folio)
        BEGIN
            INSERT INTO Prestamos (folio, fechaSolicitud, idUsuario_FK)
            VALUES (@folio, @fechaSalida, @idUsuario_FK);
        END

        -- RN-06: fecha límite según el tipo de material
        SET @fechaLimite = DATEADD(DAY, @dias, @fechaSalida);

        INSERT INTO DetallesPrestamo
            (folio_FK, codigoBarras_FK, fechaSalida, fechaLimite, fechaEntrega, renovacionesRealizadas, estadoDetalle)
        VALUES (@folio, @codigoBarras_FK, @fechaSalida, @fechaLimite, NULL, 0, 0);

        UPDATE Ejemplares
        SET estado = 0
        WHERE codigoBarras = @codigoBarras_FK;

        COMMIT TRANSACTION;
        SET @salida = 200;
        SET @mensaje = 'Préstamo registrado correctamente';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @fechaLimite = NULL;
        SET @salida = 500;
        SET @mensaje = ERROR_MESSAGE();
    END CATCH
END;
GO