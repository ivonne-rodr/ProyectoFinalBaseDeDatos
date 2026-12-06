USE BibliotecaFEI;
GO
/* Procedimiento: dbo.spi_usuarios
Objetivo: Alta de usuarios.
Autor: Ivonne Irais Rodriguez Jimenez | Requerimientos/RN: RF-09, RF-10, RF-16 / RN-01,  RN-09, RN-14
Parámetros, tipos y valores permitidos: 
@idUsuario NVARCHAR(10)  matrícula o número de personal, llave primaria
@nombre NVARCHAR(50)     obligatorio
@apPaterno NVARCHAR(30)  opcional 
@apMaterno NVARCHAR(30)  opcional
@correo NVARCHAR(50)     obligatorio, único
@idRol_FK NVARCHAR(5)    debe existir en Roles
 @telefono NVARCHAR(15)   opcional, único
Resultado/columnas o identificador de salida: 
@salida: 200 = éxito, 400 = validación, 500 = error interno
@mensaje: descripción del resultado
Validaciones, errores y permisos requeridos: 
Campos vacíos, usuario/correo/teléfono duplicados, rol inexistente.
Permiso EXECUTE solo para usrBiblioteca.
Prueba válida, frontera e inválida: 
Válida: usuario nuevo con rol existente.
Frontera: sin apellidos ni teléfono.
Inválida: idUsuario repetido o rol inexistente.
*/
CREATE OR ALTER PROCEDURE dbo.spi_usuarios
    @idUsuario NVARCHAR(10),
    @nombre NVARCHAR(50),
    @apPaterno NVARCHAR(30) = NULL,
    @apMaterno NVARCHAR(30) = NULL,
    @correo NVARCHAR(50),
    @idRol_FK NVARCHAR(5),
    @telefono NVARCHAR(15) = NULL,
    @salida INT OUTPUT,
    @mensaje NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    SET @idUsuario = NULLIF(LTRIM(RTRIM(@idUsuario)), '');
    SET @nombre    = NULLIF(LTRIM(RTRIM(@nombre)), '');
    SET @apPaterno = NULLIF(LTRIM(RTRIM(@apPaterno)), '');
    SET @apMaterno = NULLIF(LTRIM(RTRIM(@apMaterno)), '');
    SET @correo    = NULLIF(LTRIM(RTRIM(@correo)), '');
    SET @idRol_FK  = NULLIF(LTRIM(RTRIM(@idRol_FK)), '');
    SET @telefono  = NULLIF(LTRIM(RTRIM(@telefono)), '');

    -- Campos obligatorios
    IF @idUsuario IS NULL
       OR @nombre IS NULL
       OR @correo IS NULL
       OR @idRol_FK IS NULL
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'Faltan datos obligatorios';
        RETURN;
    END

    IF @correo NOT LIKE '%_@_%._%'
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El correo no tiene un formato válido';
        RETURN;
    END

    IF EXISTS (SELECT 1 FROM Usuarios WHERE idUsuario = @idUsuario)
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El usuario ya existe';
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM Roles WHERE idRol = @idRol_FK)
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El rol indicado no existe';
        RETURN;
    END

    IF EXISTS (SELECT 1 FROM Usuarios WHERE correo = @correo)
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El correo ya está registrado';
        RETURN;
    END

    IF @telefono IS NOT NULL
       AND EXISTS (SELECT 1 FROM TelefonosUsuarios WHERE telefono = @telefono)
    BEGIN
        SET @salida = 400;
        SET @mensaje = 'El teléfono ya está registrado';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO Usuarios (idUsuario, nombre, apPaterno, apMaterno, correo, idRol_FK)
        VALUES (@idUsuario, @nombre, @apPaterno, @apMaterno, @correo, @idRol_FK);

        IF @telefono IS NOT NULL
        BEGIN
            INSERT INTO TelefonosUsuarios (telefono, idUsuario_FK)
            VALUES (@telefono, @idUsuario);
        END

        COMMIT TRANSACTION;

        SET @salida = 200;
        SET @mensaje = 'Usuario registrado correctamente';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @salida = 500;
        SET @mensaje = ERROR_MESSAGE();
    END CATCH
END;
GO
