USE BibliotecaFEI;
GO
/* Procedimiento: dbo.spi_videos
Objetivo: Alta de un video, con autor y editorial opcionales.
Autor: Abdias Arcos Sanchez | Requerimientos/RN: RF-13, RF-19 / RN-05, RN-06, RN-07, RN-10
Parámetros, tipos y valores permitidos:
  @clasifUsbi NVARCHAR(8)   obligatoria
  @titulo NVARCHAR(200)     obligatorio
  @anioPublicacion INT      entre 1500 y 2026
  @duracion INT             obligatoria, mayor a 0 (en minutos)
  @editorial NVARCHAR(100)  opcional; si no existe se crea
  @autor NVARCHAR(150)      opcional (productor o director); si no existe se crea
Resultado/columnas o identificador de salida:
  @idMaterial: id generado (NULL si falla)
  @salida: 200 = éxito, 400 = validación, 500 = error interno
  @mensaje: descripción del resultado
Validaciones, errores y permisos requeridos:
  Campos obligatorios, año fuera de rango, duración no positiva, duplicado (mismo título y clasificación).
  Permiso EXECUTE solo para usrBiblioteca.
Prueba válida, frontera e inválida:
  Válida: con autor y editorial.
  Frontera: sin autor ni editorial, duración de 1 minuto.
  Inválida: duración 0 o sin clasificación.
*/
CREATE OR ALTER PROCEDURE dbo.spi_sanciones
    @folio_FK NVARCHAR(5),
    @codigoBarras_FK NVARCHAR(10),
    @motivo NVARCHAR(50) = 'Retraso',
    @numSancion INT OUTPUT,
    @diasRetraso INT OUTPUT,
    @monto DECIMAL(8,2) OUTPUT,
    @salida INT OUTPUT,
    @mensaje NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET @numSancion = NULL;
    SET @diasRetraso = NULL;
    SET @monto = NULL;

    SET @folio_FK        = NULLIF(LTRIM(RTRIM(@folio_FK)), '');
    SET @codigoBarras_FK = NULLIF(LTRIM(RTRIM(@codigoBarras_FK)), '');
    SET @motivo          = NULLIF(LTRIM(RTRIM(@motivo)), '');

    IF @folio_FK IS NULL
       OR @codigoBarras_FK IS NULL
       OR @motivo IS NULL
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'Faltan datos obligatorios';
        RETURN;
    END

    DECLARE @fechaLimite DATE,
            @fechaEntrega DATE,
            @montoDia DECIMAL(6,2),
            @encontrado INT = 0;

    SELECT @encontrado = 1,
           @fechaLimite = d.fechaLimite,
           @fechaEntrega = d.fechaEntrega,
           @montoDia = t.montoSancionDia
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

    IF EXISTS (
        SELECT 1
        FROM Sanciones
        WHERE folio_FK = @folio_FK
          AND codigoBarras_FK = @codigoBarras_FK
    )
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'Este préstamo ya tiene una sanción registrada';
        RETURN;
    END

    -- RN-03 / RN-11: días naturales después de la fecha límite, hasta la entrega o hasta hoy
    DECLARE @dias INT = DATEDIFF(DAY, @fechaLimite, ISNULL(@fechaEntrega, CAST(GETDATE() AS DATE)));

    IF @dias <= 0
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El préstamo no tiene retraso, no genera sanción';
        RETURN;
    END

    BEGIN TRY
        INSERT INTO Sanciones (folio_FK, codigoBarras_FK, motivo, fechaInicio, fechaFinal)
        VALUES (@folio_FK, @codigoBarras_FK, @motivo, DATEADD(DAY, 1, @fechaLimite), @fechaEntrega);

        SET @numSancion = SCOPE_IDENTITY();
        SET @diasRetraso = @dias;
        SET @monto = @dias * @montoDia;

        SET @salida = 200;
        SET @mensaje = 'Sanción registrada correctamente';
    END TRY
    BEGIN CATCH
        SET @numSancion = NULL;
        SET @diasRetraso = NULL;
        SET @monto = NULL;
        SET @salida = 500;
        SET @mensaje = ERROR_MESSAGE();
    END CATCH
END;
GO