USE BibliotecaFEI;
GO
/* TODO: definir modelo de seguridad según enunciado.
Aclarar si usrBiblioteca, usrAlumno y usrDocente son usuarios o roles;
documentar por separado identidades, roles y membresías.
- Crear roles y usuarios (y logins si la autenticación lo requiere).
- No incluir contraseñas en el repositorio.
- Conceder EXECUTE/SELECT solo a objetos necesarios según perfil.
- Evitar db_owner y permisos globales sin justificación.
- Registrar matriz: identidad | rol | objeto | acción | permitido/denegado.
- Probar permisos efectivos con EXECUTE AS USER / REVERT cuando aplique,
  o conexiones separadas. Revertir contexto también ante errores.
- Documentar pruebas positivas y negativas de los tres perfiles.
*/

-- La matriz de roles se encuentra en el documento final

-- 1. ROLES DE BASE DE DATOS
IF DATABASE_PRINCIPAL_ID('usrBiblioteca') IS NULL
    CREATE ROLE usrBiblioteca;

IF DATABASE_PRINCIPAL_ID('usrAlumno') IS NULL
    CREATE ROLE usrAlumno;

IF DATABASE_PRINCIPAL_ID('usrDocente') IS NULL
    CREATE ROLE usrDocente;
GO

-- 2. USUARIOS DE BASE DE DATOS
IF DATABASE_PRINCIPAL_ID('user_biblioteca_app') IS NULL
    CREATE USER user_biblioteca_app WITHOUT LOGIN;

IF DATABASE_PRINCIPAL_ID('user_alumno_demo') IS NULL
    CREATE USER user_alumno_demo WITHOUT LOGIN;

IF DATABASE_PRINCIPAL_ID('user_docente_demo') IS NULL
    CREATE USER user_docente_demo WITHOUT LOGIN;

ALTER ROLE usrBiblioteca ADD MEMBER user_biblioteca_app;
ALTER ROLE usrAlumno     ADD MEMBER user_alumno_demo;
ALTER ROLE usrDocente    ADD MEMBER user_docente_demo;
GO

-- 3. PERMISOS POR ROL 
-- Perfil administrativo de biblioteca
GRANT EXECUTE ON OBJECT::dbo.spi_usuarios TO usrBiblioteca;
GRANT EXECUTE ON OBJECT::dbo.spi_libros TO usrBiblioteca;
GRANT EXECUTE ON OBJECT::dbo.spi_libros_referencia TO usrBiblioteca;
GRANT EXECUTE ON OBJECT::dbo.spi_libros_literatura TO usrBiblioteca;
GRANT EXECUTE ON OBJECT::dbo.spi_recursos_electronicos TO usrBiblioteca;
GRANT EXECUTE ON OBJECT::dbo.spi_material_complementario TO usrBiblioteca;
GRANT EXECUTE ON OBJECT::dbo.spi_videos TO usrBiblioteca;
GRANT EXECUTE ON OBJECT::dbo.spi_prestamos TO usrBiblioteca;
GRANT EXECUTE ON OBJECT::dbo.spi_sanciones TO usrBiblioteca;
GRANT EXECUTE ON OBJECT::dbo.sps_reporte_prestamos_usuario TO usrBiblioteca;
GRANT EXECUTE ON OBJECT::dbo.spi_ejemplares TO usrBiblioteca;

-- Perfil alumno y docente: solo consulta/reporte permitido
GRANT EXECUTE ON OBJECT::dbo.sps_reporte_prestamos_usuario TO usrAlumno;
GRANT EXECUTE ON OBJECT::dbo.sps_reporte_prestamos_usuario TO usrDocente;


-- Bloqueo explícito de operaciones administrativas/de escritura para alumnos y docentes
DENY EXECUTE ON OBJECT::dbo.spi_usuarios TO usrAlumno, usrDocente;
DENY EXECUTE ON OBJECT::dbo.spi_prestamos TO usrAlumno, usrDocente;
DENY EXECUTE ON OBJECT::dbo.spi_sanciones TO usrAlumno, usrDocente;
DENY EXECUTE ON OBJECT::dbo.spi_ejemplares TO usrAlumno, usrDocente;
GO

-- 4. PRUEBAS POSITIVAS Y NEGATIVAS DE LOS TRES PERFILES

-- 4.1 usrBiblioteca - Prueba positiva: ejecutar reporte
BEGIN TRY
    EXECUTE AS USER = 'user_biblioteca_app';
        DECLARE @s1 INT, @m1 NVARCHAR(MAX);
        EXEC dbo.sps_reporte_prestamos_usuario
            @soloConPrestamos = 0,
            @salida = @s1 OUTPUT,
            @mensaje = @m1 OUTPUT;
        SELECT 'usrBiblioteca_reporte_ok' AS prueba, 'POSITIVA' AS tipo, @s1 AS salida, @m1 AS mensaje;
    REVERT;
END TRY
BEGIN CATCH
    IF USER_NAME() <> 'dbo' REVERT;
    SELECT 'usrBiblioteca_reporte_error' AS prueba, 'POSITIVA' AS tipo, ERROR_NUMBER() AS errNum, ERROR_MESSAGE() AS errMsg;
END CATCH;

-- 4.2 usrBiblioteca - Prueba negativa: intentar operación no concedida (ejemplo DENY o objeto sin GRANT)
BEGIN TRY
    EXECUTE AS USER = 'user_biblioteca_app';
        -- Si no existe un objeto bloqueado, probamos con un SELECT directo a tabla base sin permiso SELECT
        EXEC(N'SELECT TOP 1 folio FROM dbo.Prestamos;');
    REVERT;
END TRY
BEGIN CATCH
    IF USER_NAME() <> 'dbo' REVERT;
    SELECT 'usrBiblioteca_select_directo_denegado' AS prueba, 'NEGATIVA' AS tipo, ERROR_NUMBER() AS errNum, ERROR_MESSAGE() AS errMsg;
END CATCH;

-- 4.3 usrAlumno - Prueba positiva: ejecutar reporte permitido
BEGIN TRY
    EXECUTE AS USER = 'user_alumno_demo';
        DECLARE @s2 INT, @m2 NVARCHAR(MAX);
        EXEC dbo.sps_reporte_prestamos_usuario
            @soloConPrestamos = 0,
            @salida = @s2 OUTPUT,
            @mensaje = @m2 OUTPUT;
        SELECT 'usrAlumno_reporte_ok' AS prueba, 'POSITIVA' AS tipo, @s2 AS salida, @m2 AS mensaje;
    REVERT;
END TRY
BEGIN CATCH
    IF USER_NAME() <> 'dbo' REVERT;
    SELECT 'usrAlumno_reporte_error' AS prueba, 'POSITIVA' AS tipo, ERROR_NUMBER() AS errNum, ERROR_MESSAGE() AS errMsg;
END CATCH;

-- 4.4 usrAlumno - Prueba negativa: intentar ejecutar spi_prestamos (debe fallar por permiso)
BEGIN TRY
    EXECUTE AS USER = 'user_alumno_demo';
        DECLARE @fLim DATE, @s3 INT, @m3 NVARCHAR(MAX);
        EXEC dbo.spi_prestamos
            @folio = 'F9999',
            @idUsuario_FK = 'S24015001',
            @codigoBarras_FK = 'CB00000001',
            @fechaSalida = '2026-11-16',
            @fechaLimite = @fLim OUTPUT,
            @salida = @s3 OUTPUT,
            @mensaje = @m3 OUTPUT;
    REVERT;
END TRY
BEGIN CATCH
    IF USER_NAME() <> 'dbo' REVERT;
    SELECT 'usrAlumno_spi_prestamos_denegado' AS prueba, 'NEGATIVA' AS tipo, ERROR_NUMBER() AS errNum, ERROR_MESSAGE() AS errMsg;
END CATCH;

-- 4.5 usrDocente - Prueba positiva: ejecutar reporte permitido
BEGIN TRY
    EXECUTE AS USER = 'user_docente_demo';
        DECLARE @s4 INT, @m4 NVARCHAR(MAX);
        EXEC dbo.sps_reporte_prestamos_usuario
            @soloConPrestamos = 0,
            @salida = @s4 OUTPUT,
            @mensaje = @m4 OUTPUT;
        SELECT 'usrDocente_reporte_ok' AS prueba, 'POSITIVA' AS tipo, @s4 AS salida, @m4 AS mensaje;
    REVERT;
END TRY
BEGIN CATCH
    IF USER_NAME() <> 'dbo' REVERT;
    SELECT 'usrDocente_reporte_error' AS prueba, 'POSITIVA' AS tipo, ERROR_NUMBER() AS errNum, ERROR_MESSAGE() AS errMsg;
END CATCH;

-- 4.6 usrDocente - Prueba negativa: intentar ejecutar spi_sanciones (debe fallar por permiso)
BEGIN TRY
    EXECUTE AS USER = 'user_docente_demo';
        DECLARE @numS INT, @diasR INT, @mto DECIMAL(8,2), @s5 INT, @m5 NVARCHAR(MAX);
        EXEC dbo.spi_sanciones
            @folio_FK = 'F0001',
            @codigoBarras_FK = 'CB00000001',
            @numSancion = @numS OUTPUT,
            @diasRetraso = @diasR OUTPUT,
            @monto = @mto OUTPUT,
            @salida = @s5 OUTPUT,
            @mensaje = @m5 OUTPUT;
    REVERT;
END TRY
BEGIN CATCH
    IF USER_NAME() <> 'dbo' REVERT;
    SELECT 'usrDocente_spi_sanciones_denegado' AS prueba, 'NEGATIVA' AS tipo, ERROR_NUMBER() AS errNum, ERROR_MESSAGE() AS errMsg;
END CATCH;
GO