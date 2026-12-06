USE BibliotecaFEI;
GO
/* Procedimiento: datos_base.sql
Objetivo: Crear los menus de los datos correspondientes a el tipo de material, y
usuarios existentes.
Autor: Lia Huerta Viveros | Requerimientos/RN: RT-03, RT-04, RF-05, RF-06, RF-07, RF16
Parámetros, tipos y valores permitidos:
Sin parámetros. Inserta valores fijos en:
Roles (idRol, nombreRol): R1 Alumno, R2 Docente, R3 Bibliotecario.
TiposMateriales: T1 Libro (límite 4, 7 días, renueva 1x7), T2 Tesis (límite 3, 7 días, renueva 1x7),
-T3 Recurso electrónico (límite 3, 7 días, renueva 1x7), 
-T4 Material complementario (límite 4, 7 días, renueva 1x7),
-T5 Video (límite 2, 7 días, sin renovación), 
-T6 Libro de referencia (límite 2, 7 días, sin renovación),
-T7 Libro de literatura (límite 3, 45 días, sin renovación).
Monto de sanción diaria: $1.00 en todos los tipos.
Resultado/columnas o identificador de salida: Sin salida.
Validaciones, errores y permisos requeridos:
Debe ejecutarse una vez sobre la base de datos inicializada.
Prueba válida, frontera e inválida:
Válida: SELECT COUNT(*) devuelve 3 en Roles y 7 en TiposMateriales tras la primera ejecución.
Frontera: Video y Libro de referencia (límite 2, sin renovación) y Libro de literatura (45 días, sin renovación).
Inválida: ejecutar el script por segunda vez
*/
USE BibliotecaFEI;
GO

-- Tipos de Roles 
IF NOT EXISTS (SELECT 1 FROM Roles WHERE idRol = 'R1')
    INSERT INTO Roles (idRol, nombreRol) VALUES ('R1', 'Alumno');

IF NOT EXISTS (SELECT 1 FROM Roles WHERE idRol = 'R2')
    INSERT INTO Roles (idRol, nombreRol) VALUES ('R2', 'Docente');

IF NOT EXISTS (SELECT 1 FROM Roles WHERE idRol = 'R3')
    INSERT INTO Roles (idRol, nombreRol) VALUES ('R3', 'Bibliotecario');
GO

-- Tipos de materiales 
INSERT INTO TiposMateriales (
    idTipoMaterial, nombreTipo, maxPrestamosSimultaneos, diasPrestamo,
    permiteRenovacion, maxRenovacion, diasRenovacion, montoSancionDia
)
VALUES
    ('T1', 'Libro',                  4,  7, 1, 1, 7, 1.00),
    ('T2', 'Tesis',                  3,  7, 1, 1, 7, 1.00),
    ('T3', 'Recurso electrónico',    3,  7, 1, 1, 7, 1.00),
    ('T4', 'Material complementario',4,  7, 1, 1, 7, 1.00),
    ('T5', 'Video',                  2,  7, 0, 0, 0, 1.00),
    ('T6', 'Libro de referencia',    2,  7, 0, 0, 0, 1.00),
    ('T7', 'Libro de literatura',    3, 45, 0, 0, 0, 1.00);
GO