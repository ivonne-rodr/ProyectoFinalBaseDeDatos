USE BibliotecaFEI;
GO
/* Procedimiento: dbo.spi_videos
Objetivo: Alta de un video, con autor y editorial opcionales.
Autor: Abdias Arcos Sanchez | Requerimientos/RN: RF-13, RF-19 / RN-05, RN-06, RN-07, RN-10
Parámetros, tipos y valores permitidos:
  @clasifUsbi NVARCHAR(8) obligatoria
  @titulo NVARCHAR(200) obligatorio
  @anioPublicacion INT entre 1500 y 2026
  @duracion INT obligatoria, mayor a 0 (en minutos)
  @autor NVARCHAR(150) opcional (productor o director); si no existe se crea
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
CREATE OR ALTER PROCEDURE dbo.spi_videos
    @clasifUsbi NVARCHAR(8),
    @titulo NVARCHAR(200),
    @anioPublicacion INT,
    @duracion INT,
    @autor NVARCHAR(150) = NULL,
    @idMaterial INT OUTPUT,
    @salida INT OUTPUT,
    @mensaje NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET @idMaterial = NULL;

    SET @clasifUsbi = NULLIF(LTRIM(RTRIM(@clasifUsbi)), '');
    SET @titulo     = NULLIF(LTRIM(RTRIM(@titulo)), '');
    SET @autor      = NULLIF(LTRIM(RTRIM(@autor)), '');

    IF @clasifUsbi IS NULL
       OR @titulo IS NULL
       OR @anioPublicacion IS NULL
       OR @duracion IS NULL
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'Faltan datos obligatorios';
        RETURN;
    END

    IF @anioPublicacion NOT BETWEEN 1500 AND 2026
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El año de publicación está fuera de rango';
        RETURN;
    END

    IF @duracion <= 0
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'La duración debe ser mayor a 0 minutos';
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM TiposMateriales WHERE idTipoMaterial = 'T5')
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El tipo de material T5 no existe en el catálogo';
        RETURN;
    END

    IF EXISTS (
        SELECT 1
        FROM Materiales
        WHERE idTipoMaterial_FK = 'T5'
          AND titulo = @titulo
          AND clasifUsbi = @clasifUsbi
    )
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'Ya existe un video con el mismo título y clasificación';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @idAutor NVARCHAR(5) = NULL,
                @ultimoNumero INT;

        IF @autor IS NOT NULL
        BEGIN
            SELECT @idAutor = idAutor
            FROM Autores
            WHERE nombre = @autor;

            IF @idAutor IS NULL
            BEGIN
                SELECT @ultimoNumero = ISNULL(MAX(CAST(SUBSTRING(idAutor, 2, 4) AS INT)), 0)
                FROM Autores;

                SET @idAutor = 'A' + CAST(@ultimoNumero + 1 AS NVARCHAR(4));

                INSERT INTO Autores (idAutor, nombre)
                VALUES (@idAutor, @autor);
            END
        END

        INSERT INTO Materiales (idTipoMaterial_FK, titulo, anioPublicacion, clasifUsbi)
        VALUES ('T5', @titulo, @anioPublicacion, @clasifUsbi);

        SET @idMaterial = SCOPE_IDENTITY();

        INSERT INTO Videos (idMaterial_FK, duracion)
        VALUES (@idMaterial, @duracion);

        IF @idAutor IS NOT NULL
        BEGIN
            INSERT INTO MaterialesAutores (idMaterial_FK, idAutor_FK)
            VALUES (@idMaterial, @idAutor);
        END

        COMMIT TRANSACTION;
        SET @salida = 200;
        SET @mensaje = 'Video registrado correctamente';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @idMaterial = NULL;
        SET @salida = 500;
        SET @mensaje = ERROR_MESSAGE();
    END CATCH
END;
GO