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
CREATE TABLE Roles(
    idRol NVARCHAR(5) PRIMARY KEY,
    nombreRol NVARCHAR(30) NOT NULL UNIQUE
);

CREATE TABLE Motivos(
    idMotivo NVARCHAR(5) PRIMARY KEY,
    motivo NVARCHAR(150) NOT NULL
);

CREATE TABLE Autores(
    idAutor NVARCHAR(5) PRIMARY KEY,
    nombre NVARCHAR(150) NOT NULL
);

CREATE TABLE TiposMateriales(
    idTipoMaterial NVARCHAR(5) PRIMARY KEY,
    nombreTipo NVARCHAR(30) NOT NULL UNIQUE,
    maxPrestamosSimultaneos INT CHECK(maxPrestamosSimultaneos > 0) NOT NULL,
    diasPrestamo INT CHECK(diasPrestamo > 0 ) NOT NULL,
    permiteRenovacion BIT NOT NULL,
    maxRenovacion TINYINT CHECK(maxRenovacion BETWEEN 0 AND 1),
    diasRenovacion TINYINT CHECK (diasRenovacion >= 0),
    montoSancionDia DECIMAL (6,2) CHECK (montoSancionDia BETWEEN 0 AND 1) NOT NULL
);

CREATE TABLE Editoriales(
    idEditorial NVARCHAR(5) PRIMARY KEY,
    nombre NVARCHAR(100) NOT NULL,
    codigoPostal NVARCHAR(5) NULL,
    calle NVARCHAR(60) NULL,
    numero INT NULL
);

CREATE TABLE Usuarios(
    idUsuario NVARCHAR(10) PRIMARY KEY,
    nombre NVARCHAR(50) NOT NULL,
    apPaterno NVARCHAR(30) NULL,
    apMaterno NVARCHAR(50) NULL,
    correo NVARCHAR(50) NOT NULL UNIQUE,
    idRol_FK NVARCHAR(5) NOT NULL,
    
    CONSTRAINT FK_Usuarios_Roles
    FOREIGN KEY (idRol_FK)
    REFERENCES Roles(idRol)
);

CREATE TABLE Materiales(
    idMaterial INT IDENTITY(1,1) PRIMARY KEY,
    titulo NVARCHAR(200) NOT NULL,
    anioPublicacion INT CHECK(anioPublicacion BETWEEN 1500 AND 2027) NOT NULL,
    clasifUsbi NVARCHAR(15) NOT NULL,
    idTipoMaterial_FK NVARCHAR(5) NOT NULL,
    idEditorial_FK NVARCHAR(5) NULL,

    CONSTRAINT FK_Materiales_TiposMateriales
    FOREIGN KEY (idTipoMaterial_FK)
    REFERENCES TiposMateriales(idTipoMaterial),

    CONSTRAINT FK_Materiales_Editoriales
    FOREIGN KEY (idEditorial_FK)
    REFERENCES Editoriales(idEditorial)
);

CREATE TABLE TelefonosUsuarios(
    idTelefono INT IDENTITY(1,1) PRIMARY KEY,
    telefono NVARCHAR(15) NOT NULL UNIQUE,
    idUsuario_FK NVARCHAR(10) NOT NULL,
    
    CONSTRAINT FK_TelefonosUsuarios_Usuarios
    FOREIGN KEY(idUsuario_FK)
    REFERENCES Usuarios(idUsuario)
);

CREATE TABLE MaterialesAutores(
    idMaterial_FK INT NOT NULL,
    idAutor_FK NVARCHAR(5) NOT NULL,
    CONSTRAINT PK_MaterialesAutores
    PRIMARY KEY (idMaterial_FK, idAutor_FK),
    
    CONSTRAINT FK_MaterialAutores_Materiales
    FOREIGN KEY (idMaterial_FK)
    REFERENCES Materiales(idMaterial),
    
    CONSTRAINT FK_MaterialAutores_Autores
    FOREIGN KEY (idAutor_FK)
    REFERENCES Autores(idAutor)
);

CREATE TABLE Ejemplares(
    codigoBarras NVARCHAR(10) PRIMARY KEY,
    piso TINYINT CHECK(piso BETWEEN 1 AND 3) NOT NULL,
    area NVARCHAR(50) NOT NULL,
    estanteria NVARCHAR(50)  NULL,
    estado BIT NOT NULL, -- 0= NO DISPONIBLE , 1=DISPONIBLE
    idMaterial_FK INT NOT NULL, 
    CONSTRAINT FK_Ejemplares_Materiales
    FOREIGN KEY (idMaterial_FK) 
    REFERENCES Materiales(idMaterial)
);


CREATE TABLE Prestamos(
    folio NVARCHAR(5) PRIMARY KEY,
    fechaSolicitud DATE DEFAULT GETDATE() NOT NULL,
    idUsuario_FK NVARCHAR(10) NOT NULL,

    CONSTRAINT FK_Prestamos_Usuarios
    FOREIGN KEY (idUsuario_FK)
    REFERENCES Usuarios(idUsuario)
);

CREATE TABLE Reservas(
    idReserva INT IDENTITY(1,1) PRIMARY KEY,
    fechaReserva DATE NOT NULL,
    estadoReserva BIT NOT NULL, --0= En espera, 1 = asignada
    idUsuario_FK NVARCHAR(10) NOT NULL,
    idMaterial_FK INT NOT NULL,

    CONSTRAINT FK_Reservas_Usuarios
    FOREIGN KEY (idUsuario_FK)
    REFERENCES Usuarios(idUsuario),

    CONSTRAINT FK_Reservas_Materiales
    FOREIGN KEY (idMaterial_FK) 
    REFERENCES Materiales(idMaterial)
);

CREATE TABLE Libros(
    idMaterial_FK INT PRIMARY KEY,
    isbn NVARCHAR(15) NOT NULL UNIQUE,
    CONSTRAINT FK_Libros_Materiales 
    FOREIGN KEY (idMaterial_FK) 
    REFERENCES Materiales(idMaterial)
);

CREATE TABLE Tesis(
     idMaterial_FK INT PRIMARY KEY,

    CONSTRAINT FK_Tesis_Materiales
    FOREIGN KEY (idMaterial_FK)
    REFERENCES Materiales(idMaterial)

);

CREATE TABLE Videos(
    idMaterial_FK INT PRIMARY KEY,
    duracion INT NOT NULL CHECK(duracion > 0),
    CONSTRAINT FK_Videos_Materiales 
    FOREIGN KEY (idMaterial_FK) 
    REFERENCES Materiales(idMaterial)
);

CREATE TABLE RecursosElectronicos(
    idMaterial_FK INT PRIMARY KEY,
    CONSTRAINT FK_RecursosElectronicos_Materiales 
    FOREIGN KEY (idMaterial_FK) 
    REFERENCES Materiales(idMaterial)
);

CREATE TABLE MaterialesComplementarios(
    idMaterial_FK INT PRIMARY KEY,
    CONSTRAINT FK_MaterialesComplementarios_Materiales 
    FOREIGN KEY (idMaterial_FK) 
    REFERENCES Materiales(idMaterial)
);

CREATE TABLE LibrosDeLiteratura(
    idMaterial_FK INT PRIMARY KEY,
    CONSTRAINT FK_LibrosDeLiteratura_Libros 
    FOREIGN KEY (idMaterial_FK) 
    REFERENCES Libros(idMaterial_FK)
);

CREATE TABLE LibrosDeReferencia(
    idMaterial_FK INT PRIMARY KEY,
    CONSTRAINT FK_LibrosDeReferencia_Libros 
    FOREIGN KEY (idMaterial_FK) 
    REFERENCES Libros(idMaterial_FK)
);

CREATE TABLE DetallesPrestamo(
    folio_FK NVARCHAR(5) NOT NULL,
    codigoBarras_FK NVARCHAR(10) NOT NULL,

    CONSTRAINT PK_DetallesPrestamo
    PRIMARY KEY(folio_FK, codigoBarras_FK),

    fechaSalida DATE NOT NULL,
    fechaLimite DATE NOT NULL,
    fechaEntrega DATE NULL,
    renovacionesRealizadas TINYINT NOT NULL DEFAULT 0,
    estadoDetalle BIT NOT NULL,

    CONSTRAINT CK_DetallesPrestamo_FechaLimite
    CHECK (fechaLimite >= fechaSalida),

    CONSTRAINT CK_DetallesPrestamo_FechaEntrega
    CHECK(fechaEntrega IS NULL OR fechaEntrega >= fechaSalida),

    CONSTRAINT FK_DetallesPrestamo_Prestamos
    FOREIGN KEY (folio_FK)
    REFERENCES Prestamos(folio),

    CONSTRAINT FK_DetallesPrestamo_Ejemplares
    FOREIGN KEY (codigoBarras_FK)
    REFERENCES Ejemplares(codigoBarras)

);

CREATE TABLE Sanciones(
    numSancion INT IDENTITY(1,1) PRIMARY KEY,
    diasRetraso INT CHECK(diasRetraso > 0) NOT NULL,
    fechaInicio DATE DEFAULT GETDATE() NOT NULL,
    fechaFinal DATE NULL,
    folio_FK NVARCHAR(5) NOT NULL,
    codigoBarras_FK NVARCHAR(10) NOT NULL,
    idMotivo_FK NVARCHAR(5) NOT NULL,

    CONSTRAINT FK_Sancion_DetallePrestamo
    FOREIGN KEY (folio_FK,codigoBarras_FK)
    REFERENCES DetallesPrestamo(folio_FK,codigoBarras_FK),

    CONSTRAINT FK_Sanciones_Motivos
    FOREIGN KEY (idMotivo_FK)
    REFERENCES Motivos(idMotivo),

    CONSTRAINT CK_Sanciones_Fechas
    CHECK(fechaFinal IS NULL OR fechaFinal >= fechaInicio)
);

CREATE TABLE Pagos(
    idPago INT IDENTITY(1,1) PRIMARY KEY,
    fechaPago DATE NOT NULL DEFAULT GETDATE(),
    montoPago DECIMAL(6,2) NOT NULL CHECK (montoPago>0),
    numSancion_FK INT NOT NULL,
    CONSTRAINT FK_Pagos_Sanciones
    FOREIGN KEY (numSancion_FK) 
    REFERENCES Sanciones(numSancion)
);

