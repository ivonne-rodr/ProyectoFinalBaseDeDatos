USE BibliotecaFEI;
GO
/* TODO: crear tablas según el modelo normalizado y el diccionario.
1. Crear catálogos independientes antes que tablas con FK.
2. Tablas: plural PascalCase. Referencias: sufijo _FK.
3. Declarar PK, FK nombradas, NOT NULL, UNIQUE y CHECK pertinentes.
4. Justificar tipos, longitudes, precisión, valores predeterminados e índices.
5. Crear tablas puente para las relaciones que correspondan.
6. Verificar coincidencia con diagramas y probar cada restricción.
No se incluyen entidades resueltas: el diseño corresponde al equipo.
*/

-- Obligatorio: atributos camelCase, iniciando con minúscula.

/*DROP TABLE IF EXISTS Pagos;
DROP TABLE IF EXISTS Sanciones;
DROP TABLE IF EXISTS DetallesPrestamo;
DROP TABLE IF EXISTS Videos;
DROP TABLE IF EXISTS Libros;
DROP TABLE IF EXISTS Reservas;
DROP TABLE IF EXISTS Prestamos;
DROP TABLE IF EXISTS Ejemplares;
DROP TABLE IF EXISTS MaterialesAutores;
DROP TABLE IF EXISTS TelefonosUsuarios;
DROP TABLE IF EXISTS Materiales;
DROP TABLE IF EXISTS Usuarios;
DROP TABLE IF EXISTS Editoriales;
DROP TABLE IF EXISTS TiposMateriales;
DROP TABLE IF EXISTS Autores;
DROP TABLE IF EXISTS Roles;
GO*/

CREATE TABLE Roles (
    idRol NVARCHAR(5) NOT NULL PRIMARY KEY,
    nombreRol NVARCHAR(30) NOT NULL UNIQUE
);

CREATE TABLE Autores (
    idAutor NVARCHAR(5) NOT NULL PRIMARY KEY,
    nombre NVARCHAR(150) NOT NULL
);

CREATE TABLE TiposMateriales (
    idTipoMaterial NVARCHAR(5) PRIMARY KEY,
    nombreTipo NVARCHAR(50) NOT NULL UNIQUE,
    maxPrestamosSimultaneos INT CHECK (maxPrestamosSimultaneos > 0) NOT NULL,
    diasPrestamo INT CHECK (diasPrestamo > 0) NOT NULL,
    permiteRenovacion BIT NOT NULL,
    maxRenovacion TINYINT CHECK (maxRenovacion BETWEEN 0 AND 1) NOT NULL,
    diasRenovacion TINYINT NOT NULL CHECK (diasRenovacion >= 0),
    montoSancionDia DECIMAL(6,2) CHECK (montoSancionDia >= 0) NOT NULL
);

CREATE TABLE Editoriales (
    idEditorial NVARCHAR(5) PRIMARY KEY,
    nombre NVARCHAR(100) NOT NULL,
    codigoPostal NVARCHAR(5) NULL,
    calle NVARCHAR(60) NULL,
    numero INT NULL
);

CREATE TABLE Usuarios (
    idUsuario NVARCHAR(10) PRIMARY KEY,
    nombre NVARCHAR(50) NOT NULL,
    apPaterno NVARCHAR(30) NULL,
    apMaterno NVARCHAR(30) NULL,
    correo NVARCHAR(50) NOT NULL UNIQUE,
    idRol_FK NVARCHAR(5) NOT NULL,
    CONSTRAINT FK_Usuarios_Roles
    FOREIGN KEY (idRol_FK) REFERENCES Roles(idRol)
);

CREATE TABLE Materiales (
    idMaterial INT IDENTITY(1,1) PRIMARY KEY,
    idTipoMaterial_FK NVARCHAR(5) NOT NULL,
    titulo NVARCHAR(200) NOT NULL,
    anioPublicacion INT CHECK (anioPublicacion BETWEEN 1500 AND 2026) NOT NULL,
    clasifUsbi NVARCHAR(8) NOT NULL,
    CONSTRAINT FK_Materiales_TiposMateriales
    FOREIGN KEY (idTipoMaterial_FK) REFERENCES TiposMateriales(idTipoMaterial)
);

CREATE TABLE TelefonosUsuarios (
    idTelefono INT IDENTITY(1,1) PRIMARY KEY,
    idUsuario_FK NVARCHAR(10) NOT NULL,
    telefono NVARCHAR(15) NOT NULL UNIQUE,
    CONSTRAINT FK_TelefonosUsuarios_Usuarios
    FOREIGN KEY (idUsuario_FK) REFERENCES Usuarios(idUsuario)
);

CREATE TABLE MaterialesAutores (
    idMaterial_FK INT NOT NULL,
    idAutor_FK NVARCHAR(5) NOT NULL,
    CONSTRAINT PK_MaterialesAutores PRIMARY KEY (idMaterial_FK, idAutor_FK),
    CONSTRAINT FK_MaterialesAutores_Materiales
    FOREIGN KEY (idMaterial_FK) REFERENCES Materiales(idMaterial),
    CONSTRAINT FK_MaterialesAutores_Autores
    FOREIGN KEY (idAutor_FK) REFERENCES Autores(idAutor)
);

CREATE TABLE Ejemplares (
    codigoBarras NVARCHAR(10) PRIMARY KEY,
    idMaterial_FK INT NOT NULL,
    piso TINYINT CHECK (piso BETWEEN 1 AND 3) NOT NULL,
    area NVARCHAR(50) NOT NULL,
    estanteria NVARCHAR(50) NULL,
    estado BIT NOT NULL, -- 0 = no disponible, 1 = disponible
    CONSTRAINT FK_Ejemplares_Materiales
    FOREIGN KEY (idMaterial_FK) REFERENCES Materiales(idMaterial)
);

CREATE TABLE Prestamos (
    folio NVARCHAR(5) PRIMARY KEY,
    fechaSolicitud DATE NOT NULL,
    idUsuario_FK NVARCHAR(10) NOT NULL,
    CONSTRAINT FK_Prestamos_Usuarios
    FOREIGN KEY (idUsuario_FK) REFERENCES Usuarios(idUsuario)
);

CREATE TABLE Reservas (
    idReserva INT IDENTITY(1,1) PRIMARY KEY,
    idUsuario_FK NVARCHAR(10) NOT NULL,
    idMaterial_FK INT NOT NULL,
    fechaReserva DATE NOT NULL,
    estadoReserva BIT NOT NULL, -- 0 = en espera, 1 = asignada
    CONSTRAINT FK_Reservas_Usuarios
    FOREIGN KEY (idUsuario_FK) REFERENCES Usuarios(idUsuario),
    CONSTRAINT FK_Reservas_Materiales
    FOREIGN KEY (idMaterial_FK) REFERENCES Materiales(idMaterial)
);

CREATE TABLE Libros (
    idMaterial_FK INT NOT NULL,
    isbn NVARCHAR(15) NOT NULL UNIQUE,
    idEditorial_FK NVARCHAR(5) NULL,
    CONSTRAINT PK_Libros PRIMARY KEY (idMaterial_FK),
    CONSTRAINT FK_Libros_Materiales
    FOREIGN KEY (idMaterial_FK) REFERENCES Materiales(idMaterial),
    CONSTRAINT FK_Libros_Editoriales
    FOREIGN KEY (idEditorial_FK) REFERENCES Editoriales(idEditorial)
);

CREATE TABLE Videos (
    idMaterial_FK INT NOT NULL,
    duracion INT CHECK (duracion > 0) NOT NULL,
    CONSTRAINT PK_Videos PRIMARY KEY (idMaterial_FK),
    CONSTRAINT FK_Videos_Materiales
    FOREIGN KEY (idMaterial_FK) REFERENCES Materiales(idMaterial)
);

CREATE TABLE DetallesPrestamo (
    folio_FK NVARCHAR(5) NOT NULL,
    codigoBarras_FK NVARCHAR(10) NOT NULL,
    fechaSalida DATE NOT NULL,
    fechaLimite DATE NOT NULL,
    fechaEntrega DATE NULL,
    renovacionesRealizadas TINYINT NOT NULL DEFAULT 0,
    estadoDetalle BIT NOT NULL, -- 0 = prestado, 1 = entregado
    CONSTRAINT PK_DetallesPrestamo PRIMARY KEY (folio_FK, codigoBarras_FK),
    CONSTRAINT CK_DetallesPrestamo_fechaLimite CHECK (fechaLimite >= fechaSalida),
    CONSTRAINT CK_DetallesPrestamo_fechaEntrega CHECK (fechaEntrega IS NULL OR fechaEntrega >= fechaSalida),
    CONSTRAINT FK_DetallesPrestamo_Prestamos
    FOREIGN KEY (folio_FK) REFERENCES Prestamos(folio),
    CONSTRAINT FK_DetallesPrestamo_Ejemplares
    FOREIGN KEY (codigoBarras_FK) REFERENCES Ejemplares(codigoBarras)
);

CREATE TABLE Sanciones (
    numSancion INT IDENTITY(1,1) PRIMARY KEY,
    folio_FK NVARCHAR(5) NOT NULL,
    codigoBarras_FK NVARCHAR(10) NOT NULL,
    fechaInicio DATE NOT NULL,
    fechaFinal DATE NULL,
    motivo NVARCHAR(50) NOT NULL,
    CONSTRAINT CK_Sanciones_fechaFinal CHECK (fechaFinal IS NULL OR fechaFinal >= fechaInicio),
    CONSTRAINT FK_Sanciones_DetallesPrestamo
    FOREIGN KEY (folio_FK, codigoBarras_FK)
    REFERENCES DetallesPrestamo(folio_FK, codigoBarras_FK)
);

CREATE TABLE Pagos (
    idPago INT IDENTITY(1,1) PRIMARY KEY,
    numSancion_FK INT NOT NULL,
    montoPago DECIMAL(6,2) NOT NULL CHECK (montoPago > 0),
    fechaPago DATE NOT NULL,
    CONSTRAINT FK_Pagos_Sanciones
    FOREIGN KEY (numSancion_FK) REFERENCES Sanciones(numSancion)
);
GO