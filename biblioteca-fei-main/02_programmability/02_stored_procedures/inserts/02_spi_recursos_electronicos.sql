USE BibliotecaFEI;
GO
/* Procedimiento: dbo.spi_recursos_electronicos
Objetivo: Alta de un recurso electrónico (Materiales + RecursosElectronicos), con autor y editorial opcionales.
Autor: [tu nombre] | Requerimientos/RN: RF-13, RF-19 / RN-05, RN-06, RN-07, RN-10
Parámetros, tipos y valores permitidos:
  @clasifUsbi NVARCHAR(8)   clasificación USBI, obligatoria
  @titulo NVARCHAR(200)     obligatorio
  @anioPublicacion INT      entre 1500 y 2026
  @editorial NVARCHAR(100)  opcional; si no existe se crea
  @autor NVARCHAR(150)      opcional; si no existe se crea
Resultado/columnas o identificador de salida:
  @idMaterial: id generado (NULL si falla)
  @salida: 200 = éxito, 400 = validación, 500 = error interno
  @mensaje: descripción del resultado
Validaciones, errores y permisos requeridos:
  Campos obligatorios, año fuera de rango, título duplicado con la misma clasificación.
  Permiso EXECUTE solo para usrBiblioteca.
Prueba válida, frontera e inválida:
  Válida: recurso con autor y editorial.
  Frontera: sin autor ni editorial.
  Inválida: sin clasificación o año fuera de rango.
*/
USE BibliotecaFEI;
GO

CREATE OR ALTER PROCEDURE dbo.spi_recursos_electronicos
    @clasifUsbi NVARCHAR(8),
    @titulo NVARCHAR(200),
    @anioPublicacion INT,
    @editoria
    END

    IF NOT EXISTS (SELECT 1 FROM TiposMateriales WHERE idTipoMaterial = 'T3')
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El tipo de material T3 no existe en el catálogo';
        RETURN;
    END

    -- Evita duplicar el mismo recurso electrónico
    IF EXISTS (
        SELECT 1
        FROM Materiales
        WHERE titulo = @titulo
          AND clasifUsbi = @clasifUsbi
          AND idTipoMaterial_FK = 'T3'
    )
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El recurso electrónico ya está registrado';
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
        VALUES (@clasifUsbi, @titulo, @anioPublicacion, 'T3');

        SET @idMaterial = SCOPE_IDENTITY();

        IF @idAutor IS NOT NULL
        BEGIN
            INSERT INTO MaterialesAutores (idMaterial_FK, idAutor_FK)
            VALUES (@idMaterial, @idAutor);
        END

        COMMIT TRANSACTION;
        SET @salida = 200;
        SET @mensaje = 'Recurso electrónico registrado correctamente';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @idMaterial = NULL;
        SET @salida = 500;
        SET @mensaje = ERROR_MESSAGE();
    END CATCH
END;
GO