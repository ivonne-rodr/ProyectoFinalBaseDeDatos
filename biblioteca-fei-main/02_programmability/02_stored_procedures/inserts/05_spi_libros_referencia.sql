USE BibliotecaFEI;
GO
/* Procedimiento: dbo.spi_libros_referencia
Objetivo: Alta de un libro de referencia (Materiales + Libros + LibrosDeReferencia).
Autor: Ivonne Irais Rodriguez Jimenez | Requerimientos/RN: RF-13, RF-19 / RN-05, RN-06, RN-07, RN-10
Parámetros, tipos y valores permitidos:
  @clasifUsbi NVARCHAR(8)   obligatoria
  @titulo NVARCHAR(200)     obligatorio
  @anioPublicacion INT      entre 1500 y 2026
  @isbn NVARCHAR(15)        obligatorio, único
  @editorial NVARCHAR(100)  opcional; si no existe se crea
  @autor NVARCHAR(150)      opcional; si no existe se crea
Resultado/columnas o identificador de salida:
  @idMaterial: id generado (NULL si falla)
  @salida: 200 = éxito, 400 = validación, 500 = error interno
  @mensaje: descripción del resultado
Validaciones, errores y permisos requeridos:
  Campos obligatorios, año fuera de rango, ISBN duplicado.
  Permiso EXECUTE solo para usrBiblioteca.
Prueba válida, frontera e inválida:
  Válida: con autor y editorial.
  Frontera: sin autor ni editorial.
  Inválida: ISBN repetido o sin clasificación.
*/
CREATE OR ALTER PROCEDURE dbo.spi_libros_referencia
    @clasifUsbi NVARCHAR(8),
    @titulo NVARCHAR(200),
    @anioPublicacion INT,
    @isbn NVARCHAR(15),
    @editorial NVARCHAR(100) = NULL,
    @autor NVARCHAR(150) = NULL,
    @idMaterial INT OUTPUT,
    @salida INT OUTPUT,
    @mensaje NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET @idMaterial = NULL;

    SET @clasifUsbi = LTRIM(RTRIM(@clasifUsbi));
    SET @titulo     = LTRIM(RTRIM(@titulo));
    SET @isbn       = LTRIM(RTRIM(@isbn));
    SET @editorial  = NULLIF(LTRIM(RTRIM(@editorial)), '');
    SET @autor      = NULLIF(LTRIM(RTRIM(@autor)), '');

    IF NULLIF(@clasifUsbi, '') IS NULL
       OR NULLIF(@titulo, '') IS NULL
       OR NULLIF(@isbn, '') IS NULL
       OR @anioPublicacion IS NULL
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

    IF EXISTS (SELECT 1 FROM Libros WHERE isbn = @isbn)
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El ISBN ya está registrado';
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM TiposMateriales WHERE idTipoMaterial = 'T6')
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El tipo de material T6 no existe en el catálogo';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @idEditorial NVARCHAR(5) = NULL,
                @idAutor NVARCHAR(5) = NULL,
                @ultimoNumero INT;

        -- Editorial: buscar o crear
        IF @editorial IS NOT NULL
        BEGIN
            SELECT @idEditorial = idEditorial
            FROM Editoriales
            WHERE nombre = @editorial;

            IF @idEditorial IS NULL
            BEGIN
                SELECT @ultimoNumero = ISNULL(MAX(CAST(SUBSTRING(idEditorial, 2, 4) AS INT)), 0)
                FROM Editoriales;

                SET @idEditorial = 'E' + CAST(@ultimoNumero + 1 AS NVARCHAR(4));

                INSERT INTO Editoriales (idEditorial, nombre)
                VALUES (@idEditorial, @editorial);
            END
        END

        -- Autor: buscar o crear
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

        INSERT INTO Materiales (clasifUsbi, titulo, anioPublicacion, idTipoMaterial_FK)
        VALUES (@clasifUsbi, @titulo, @anioPublicacion, 'T6');

        SET @idMaterial = SCOPE_IDENTITY();

        INSERT INTO Libros (idMaterial_FK, isbn, idEditorial_FK)
        VALUES (@idMaterial, @isbn, @idEditorial);

        IF @idAutor IS NOT NULL
        BEGIN
            INSERT INTO MaterialesAutores (idMaterial_FK, idAutor_FK)
            VALUES (@idMaterial, @idAutor);
        END

        COMMIT TRANSACTION;
        SET @salida = 200;
        SET @mensaje = 'Libro de referencia registrado correctamente';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @idMaterial = NULL;
        SET @salida = 500;
        SET @mensaje = ERROR_MESSAGE();
    END CATCH
END;
GO
