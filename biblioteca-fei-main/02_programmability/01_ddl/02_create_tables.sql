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
    regla NVARCHAR(550) NOT NULL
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
    codigoTipo NVARCHAR(15) NOT NULL,
    descripcion NVARCHAR(100) NOT NULL,
    maxPrestamosSimultaneos INT CHECK(maxPrestamosSimultaneos > 0) NOT NULL,
    diasPrestamo INT CHECK(diasPrestamo > 0 ) NOT NULL,
    permiteRenovacion BIT NOT NULL,
    maxRenovacion TINYINT CHECK(maxRenovacion >= 0 AND maxRenovacion <= 1),
    montoSancionDia DECIMAL (6,2) CHECK (montoSancionDia > 0.00 AND montoSancionDia < 2.00)
);

CREATE TABLE Editoriales(
    idEditorial NVARCHAR(5) PRIMARY KEY,
    codigoPostal NVARCHAR(5) NOT NULL,
    calle NVARCHAR(60) NOT NULL,
    numero TINYINT NOT NULL
);

CREATE TABLE PersonasFei(
    idPersona NVARCHAR(4) PRIMARY KEY,
    nombre NVARCHAR(50) NOT NULL,
    apPaterno NVARCHAR(30) NULL,
    apMaterno NVARCHAR(50) NULL,
    correo NVARCHAR(50) NOT NULL UNIQUE,
    idRol_FK NVARCHAR(5) NOT NULL FOREIGN KEY REFERENCES Roles(idRol)
);

CREATE TABLE Docentes(
    numPersonal NVARCHAR(5) PRIMARY KEY,
    idPersona_FK NVARCHAR(4) NOT NULL FOREIGN KEY REFERENCES PersonasFei(idPersona)
);

CREATE TABLE Administrativos(
    numPersonal NVARCHAR(5) PRIMARY KEY,
    idPersona_FK NVARCHAR(4) NOT NULL FOREIGN KEY REFERENCES PersonasFei(idPersona)
);

CREATE TABLE Bibliotecarios(
    numPersonal NVARCHAR(5) PRIMARY KEY,
    idPersona_FK NVARCHAR(4) NOT NULL FOREIGN KEY REFERENCES PersonasFei(idPersona)
);

CREATE TABLE Alumnos(
    matricula NVARCHAR(10) PRIMARY KEY,
    idPersona_FK NVARCHAR(4) NOT NULL FOREIGN KEY REFERENCES PersonasFei(idPersona)
);

CREATE TABLE TelefonosPersonas(
    idTelefono NVARCHAR(5) PRIMARY KEY,
    telefono NVARCHAR(10) NOT NULL UNIQUE,
    idPersona_FK NVARCHAR(4) NOT NULL FOREIGN KEY REFERENCES PersonasFei(idPersona)
);

CREATE TABLE Materiales(
    clasifUsbi NVARCHAR(8) PRIMARY KEY,
    titulo NVARCHAR(100) NOT NULL,
    anioPublicacion SMALLINT CHECK(anioPublicacion < 2027) NOT NULL,
    idTipoMaterial_FK NVARCHAR(5) NOT NULL FOREIGN KEY REFERENCES TiposMateriales(idTipoMaterial),
    idEditorial_FK NVARCHAR(5) NULL FOREIGN KEY REFERENCES Editoriales(idEditorial)
);

CREATE TABLE Libros(
    isbn NVARCHAR(15) PRIMARY KEY,
    clasifUsbi_FK NVARCHAR(8) NOT NULL FOREIGN KEY REFERENCES Materiales(clasifUsbi)
);

CREATE TABLE LibrosDeLiteratura(
    isbn NVARCHAR(15) PRIMARY KEY,
    clasifUsbi_FK NVARCHAR(8) NOT NULL FOREIGN KEY REFERENCES Materiales(clasifUsbi)
);

CREATE TABLE LibrosDeReferencia(
    isbn NVARCHAR(15) PRIMARY KEY,
    clasifUsbi_FK NVARCHAR(8) NOT NULL FOREIGN KEY REFERENCES Materiales(clasifUsbi)
);

CREATE TABLE Tesis(
    idTesis NVARCHAR(7) PRIMARY KEY,
    clasifUsbi_FK NVARCHAR(8) NOT NULL FOREIGN KEY REFERENCES Materiales(clasifUsbi)
);

CREATE TABLE RecursosElectronicos(
    recursoId NVARCHAR(7) PRIMARY KEY,
    clasifUsbi_FK NVARCHAR(8) NOT NULL FOREIGN KEY REFERENCES Materiales(clasifUsbi)
);

CREATE TABLE Videos(
    idVideo NVARCHAR(7) PRIMARY KEY,
    duracion INT NOT NULL CHECK(duracion > 0),
    clasifUsbi_FK NVARCHAR(8) NOT NULL FOREIGN KEY REFERENCES Materiales(clasifUsbi)
);

CREATE TABLE MaterialesComplementarios(
    idMaterial NVARCHAR(7) PRIMARY KEY,
    clasifUsbi_FK NVARCHAR(8) NOT NULL FOREIGN KEY REFERENCES Materiales(clasifUsbi)
);

CREATE TABLE Ejemplares(
    codigoBarras NVARCHAR(10) PRIMARY KEY,
    piso TINYINT CHECK(piso > 0 AND piso < 4) NOT NULL,
    area NVARCHAR(50) NOT NULL,
    estanteria NVARCHAR(50) NOT NULL,
    estado BIT NOT NULL,
    clasifUsbi_FK NVARCHAR(8) NOT NULL FOREIGN KEY REFERENCES Materiales(clasifUsbi)
);

CREATE TABLE Prestamos(
    folio NVARCHAR(5) PRIMARY KEY,
    idPersona_FK NVARCHAR(4) NOT NULL FOREIGN KEY REFERENCES PersonasFei(idPersona),
    codigoBarras_FK NVARCHAR(10) NOT NULL FOREIGN KEY REFERENCES Ejemplares(codigoBarras)
);

CREATE TABLE DetallesPrestamos(
    folio NVARCHAR(5) PRIMARY KEY REFERENCES Prestamos(folio),
    fechaSalida DATE NOT NULL,
    fechaLimite DATE NOT NULL,
    fechaEntrega DATE  NULL,
    renovacionesRealizadas BIT NOT NULL,
    estadoDetalle BIT NOT NULL
);

CREATE TABLE Reservas(
    idReserva NVARCHAR(4) PRIMARY KEY,
    fechaReserva DATE NOT NULL,
    estadoReserva BIT NOT NULL,
    idPersona_FK NVARCHAR(4) NOT NULL FOREIGN KEY REFERENCES PersonasFei(idPersona),
    codigoBarras_FK NVARCHAR(10) NOT NULL FOREIGN KEY REFERENCES Ejemplares(codigoBarras)
);

CREATE TABLE Sanciones(
    numSancion NVARCHAR(4) PRIMARY KEY,
    diasRetraso INT CHECK(diasRetraso > 0) NOT NULL,
    montoAdeudo DECIMAL(6,2) CHECK(montoAdeudo >= 0) NOT NULL,
    fechaInicio DATE DEFAULT GETDATE() NOT NULL,
    fechaFinal DATE NOT NULL,
    bloqSistema BIT NOT NULL,
    estadoPago BIT NOT NULL,
    idPersona_FK NVARCHAR(4) NOT NULL FOREIGN KEY REFERENCES PersonasFei(idPersona),
    codigoBarras_FK NVARCHAR(10) NOT NULL FOREIGN KEY REFERENCES Ejemplares(codigoBarras),
    idMotivo_FK NVARCHAR(5) NOT NULL FOREIGN KEY REFERENCES Motivos(idMotivo)
);

CREATE TABLE MaterialAutores(
    clasifUsbi_FK NVARCHAR(8) NOT NULL,
    idAutor_FK NVARCHAR(5) NOT NULL,
    CONSTRAINT PK_MaterialAutores
    PRIMARY KEY (clasifUsbi_FK, idAutor_FK),
    
    CONSTRAINT FK_MaterialAutores_Materiales
    FOREIGN KEY (clasifUsbi_FK)
    REFERENCES Materiales(clasifUsbi),
    
    CONSTRAINT FK_MaterialAutores_Autores
    FOREIGN KEY (idAutor_FK)
    REFERENCES Autores(idAutor)
);