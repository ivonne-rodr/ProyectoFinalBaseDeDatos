USE BibliotecaFEI;
GO
/* Procedimiento: dbo.spi_ejemplares
Objetivo: Alta de ejemplares físicos asociados a un material existente del catálogo.
Autor: Lia Huerta Viveros | Requerimientos/RN: RF-13, RF-19 / RN-05, RN-06, RN-10
Parámetros, tipos y valores permitidos:
@codigoBarras NVARCHAR(10) código único del ejemplar, obligatorio, llave primaria
@idMaterial_FK INT identificador del material en catálogo, obligatorio, debe existir en Materiales
@piso TINYINT piso de ubicación (entre 1 y 3), obligatorio
@area NVARCHAR(50) área o sección física de ubicación, obligatoria
@estado BIT disponibilidad inicial (1 = disponible, 0 = no disponible), opcional (por defecto 1)
Resultado/columnas o identificador de salida:
@salida: 200 = éxito, 400 = validación, 500 = error interno
@mensaje: descripción del resultado
Validaciones, errores y permisos requeridos:
Campos obligatorios vacíos, piso fuera de rango (1-3), código de barras duplicado, material inexistente.
Permiso EXECUTE solo para usrBiblioteca.
Prueba válida, frontera e inválida:
Válida: ejemplar con código de barras nuevo, material existente, piso 2 y área válida.
Frontera: piso 1 o piso 3 con estado por defecto (1).
Inválida: código de barras repetido, piso 4 o idMaterial_FK inexistente.
*/

CREATE OR ALTER PROCEDURE dbo.spi_ejemplares
    @codigoBarras NVARCHAR(10),
    @idMaterial_FK INT,
    @piso TINYINT,
    @area NVARCHAR(50),
    @estado BIT = 1,
    @salida INT OUTPUT,
    @mensaje NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    SET @codigoBarras = LTRIM(RTRIM(@codigoBarras));
    SET @area         = LTRIM(RTRIM(@area));

    -- 1. Validar campos obligatorios
    IF NULLIF(@codigoBarras, '') IS NULL
       OR @idMaterial_FK IS NULL
       OR @piso IS NULL
       OR NULLIF(@area, '') IS NULL
       OR @estado IS NULL
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'Faltan datos obligatorios';
        RETURN;
    END

    -- 2. Validar rango de piso (CHECK BETWEEN 1 AND 3)
    IF @piso NOT BETWEEN 1 AND 3
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El piso debe estar entre 1 y 3';
        RETURN;
    END

    -- 3. Validar que no exista el código de barras
    IF EXISTS (SELECT 1 FROM Ejemplares WHERE codigoBarras = @codigoBarras)
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El código de barras ya está registrado';
        RETURN;
    END

    -- 4. Validar que el material exista en el catálogo
    IF NOT EXISTS (SELECT 1 FROM Materiales WHERE idMaterial = @idMaterial_FK)
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El material indicado no existe';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO Ejemplares (codigoBarras, idMaterial_FK, piso, area, estado)
        VALUES (@codigoBarras, @idMaterial_FK, @piso, @area, @estado);

        COMMIT TRANSACTION;
        SET @salida = 200;
        SET @mensaje = 'Ejemplar registrado correctamente';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @salida = 500;
        SET @mensaje = ERROR_MESSAGE();
    END CATCH
END;
GO