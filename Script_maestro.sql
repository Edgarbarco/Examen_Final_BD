/*
================================================================================
EXAMEN FINAL 
Nombre: EDGAR LEONEL BARCO CRUZ     0907-19-12485
Fecha: 09 de Noviembre 2025
================================================================================
*/

USE Academia2022;
GO

PRINT '========================================================================';
PRINT 'EXAMEN FINAL ';
PRINT '========================================================================';
PRINT 'Fecha: ' + CONVERT(VARCHAR, GETDATE(), 120);
PRINT '========================================================================';
PRINT '';
GO

-- ============================================================================
-- PUNTO 1: DISEÑO DE CONSULTAS 
-- ============================================================================
PRINT '========================================================================';
PRINT 'PUNTO 1: DISEÑO DE CONSULTAS ';
PRINT '========================================================================';
PRINT '';
GO

-- Vista 1: Estadísticas de Cursos
PRINT 'Creando Vista 1: Estadísticas de Cursos...';
GO

DROP VIEW IF EXISTS Academico.vw_EstadisticasCursos;
GO

CREATE VIEW Academico.vw_EstadisticasCursos
WITH SCHEMABINDING
AS
SELECT 
    c.CursoID,
    c.CursoNombre,
    c.CursoCreditosECTS AS Creditos,
    COUNT_BIG(*) AS TotalMatriculas,
    AVG(CAST(c.CursoCreditosECTS AS DECIMAL(5,2))) AS PromedioCreditos,
    SUM(c.CursoCreditosECTS) AS TotalCreditos,
    MIN(c.CursoCreditosECTS) AS CreditosMinimos,
    MAX(c.CursoCreditosECTS) AS CreditosMaximos
FROM Academico.Cursos c
INNER JOIN Academico.Matriculas m ON c.CursoID = m.CursoID
GROUP BY c.CursoID, c.CursoNombre, c.CursoCreditosECTS;
GO

PRINT 'Vista 1 creada: vw_EstadisticasCursos';
PRINT '  Funciones: COUNT_BIG, AVG, SUM, MIN, MAX';
PRINT '  GROUP BY: CursoID, CursoNombre, CursoCreditosECTS';
PRINT '';
GO

-- Vista 2: Resumen de Carreras
PRINT 'Creando Vista 2: Resumen de Carreras...';
GO

DROP VIEW IF EXISTS Academico.vw_ResumenCarreras;
GO

CREATE VIEW Academico.vw_ResumenCarreras
WITH SCHEMABINDING
AS
SELECT 
    car.CarreraID,
    car.CarreraNombre,
    COUNT_BIG(DISTINCT a.AlumnoID) AS TotalAlumnos,
    COUNT_BIG(m.AlumnoID) AS TotalMatriculas,
    SUM(c.CursoCreditosECTS) AS TotalCreditos
FROM Academico.Carreras car
INNER JOIN Academico.Alumnos a ON car.CarreraID = a.CarreraID
LEFT JOIN Academico.Matriculas m ON a.AlumnoID = m.AlumnoID
LEFT JOIN Academico.Cursos c ON m.CursoID = c.CursoID
WHERE a.AlumnoActivo = 1
GROUP BY car.CarreraID, car.CarreraNombre;
GO

PRINT 'Vista 2 creada: vw_ResumenCarreras';
PRINT '  Funciones: COUNT_BIG, SUM';
PRINT '  GROUP BY: CarreraID, CarreraNombre';
PRINT '';
GO

-- Verificación de SCHEMABINDING
PRINT 'Verificando SCHEMABINDING en las vistas:';
GO

SELECT 
    OBJECT_NAME(object_id) AS NombreVista,
    CASE WHEN OBJECTPROPERTY(object_id, 'IsSchemaBound') = 1 
         THEN 'SI' ELSE 'NO' END AS TieneSchemaBinding
FROM sys.views 
WHERE OBJECT_NAME(object_id) IN ('vw_EstadisticasCursos', 'vw_ResumenCarreras');
GO

PRINT '';
PRINT 'Consultando Vista 1:';
SELECT TOP 10 * FROM Academico.vw_EstadisticasCursos
ORDER BY TotalMatriculas DESC;
GO

PRINT '';
PRINT 'Consultando Vista 2:';
SELECT * FROM Academico.vw_ResumenCarreras
ORDER BY TotalAlumnos DESC;
GO

PRINT '';
PRINT 'PUNTO 1 COMPLETADO';
PRINT '';
GO

-- ============================================================================
-- PUNTO 2: PIVOT Y FUNCIONES VENTANA 
-- ============================================================================
PRINT '========================================================================';
PRINT 'PUNTO 2: PIVOT Y FUNCIONES VENTANA ';
PRINT '========================================================================';
PRINT '';
GO

-- Consulta 1: ROW_NUMBER - Ranking de estudiantes por carrera
PRINT 'Consulta 1: ROW_NUMBER - Ranking de estudiantes por carrera';
GO

SELECT 
    a.AlumnoID,
    a.NombreCompleto AS Estudiante,
    car.CarreraNombre AS Carrera,
    COUNT(*) AS TotalCursos,
    SUM(c.CursoCreditosECTS) AS TotalCreditos,
    ROW_NUMBER() OVER (
        PARTITION BY car.CarreraID 
        ORDER BY COUNT(*) DESC
    ) AS RankingEnCarrera,
    RANK() OVER (
        PARTITION BY car.CarreraID 
        ORDER BY COUNT(*) DESC
    ) AS RankConEmpates,
    DENSE_RANK() OVER (
        PARTITION BY car.CarreraID 
        ORDER BY COUNT(*) DESC
    ) AS RankDenso
FROM Academico.Alumnos a
INNER JOIN Academico.Carreras car ON a.CarreraID = car.CarreraID
INNER JOIN Academico.Matriculas m ON a.AlumnoID = m.AlumnoID
INNER JOIN Academico.Cursos c ON m.CursoID = c.CursoID
WHERE a.AlumnoActivo = 1
GROUP BY a.AlumnoID, a.NombreCompleto, car.CarreraNombre, car.CarreraID
ORDER BY car.CarreraNombre, RankingEnCarrera;
GO

PRINT '';
PRINT 'Consulta 2: PIVOT - Creditos matriculados por periodo';
GO

SELECT * FROM (
    SELECT 
        a.NombreCompleto AS Estudiante,
        m.Periodo,
        c.CursoCreditosECTS AS Creditos
    FROM Academico.Alumnos a
    INNER JOIN Academico.Matriculas m ON a.AlumnoID = m.AlumnoID
    INNER JOIN Academico.Cursos c ON m.CursoID = c.CursoID
    WHERE a.AlumnoActivo = 1
) AS SourceTable
PIVOT (
    SUM(Creditos)
    FOR Periodo IN ([2025S1], [2025S2], [2026S1])
) AS PivotTable
ORDER BY Estudiante;
GO

PRINT '';
PRINT 'Consulta 3: LAG y LEAD - Comparacion temporal de creditos';
GO

WITH CreditosPorPeriodo AS (
    SELECT 
        a.NombreCompleto AS Estudiante,
        m.Periodo,
        SUM(c.CursoCreditosECTS) AS CreditosActuales,
        LAG(SUM(c.CursoCreditosECTS), 1) 
            OVER (PARTITION BY a.AlumnoID ORDER BY m.Periodo) AS CreditosAnterior,
        LEAD(SUM(c.CursoCreditosECTS), 1) 
            OVER (PARTITION BY a.AlumnoID ORDER BY m.Periodo) AS CreditosSiguiente
    FROM Academico.Alumnos a
    INNER JOIN Academico.Matriculas m ON a.AlumnoID = m.AlumnoID
    INNER JOIN Academico.Cursos c ON m.CursoID = c.CursoID
    GROUP BY a.AlumnoID, a.NombreCompleto, m.Periodo
)
SELECT 
    Estudiante,
    Periodo,
    CreditosActuales,
    CreditosAnterior,
    CreditosSiguiente,
    CASE 
        WHEN CreditosAnterior IS NOT NULL 
        THEN CreditosActuales - CreditosAnterior 
    END AS DiferenciaConAnterior
FROM CreditosPorPeriodo
ORDER BY Estudiante, Periodo;
GO

PRINT '';
PRINT 'PUNTO 2 COMPLETADO';
PRINT '   - ROW_NUMBER, RANK, DENSE_RANK';
PRINT '   - PIVOT con creditos por periodo';
PRINT '   - LAG y LEAD para comparacion temporal';
PRINT '';
GO

-- ============================================================================
-- PUNTO 3: OPTIMIZACIÓN Y ANÁLISIS DE RENDIMIENTO 
-- ============================================================================
PRINT '========================================================================';
PRINT 'PUNTO 3: OPTIMIZACION Y ANALISIS DE RENDIMIENTO ';
PRINT '========================================================================';
PRINT '';
GO

PRINT 'Activando estadisticas de IO y TIME...';
PRINT '';
GO

SET STATISTICS IO ON;
SET STATISTICS TIME ON;
GO

PRINT '--- ANTES DE OPTIMIZACION (SIN INDICES) ---';
PRINT 'Ejecutando consulta sin indices optimizados...';
GO

SELECT 
    a.NombreCompleto AS Estudiante,
    m.Periodo,
    COUNT(*) AS CursosMatriculados,
    SUM(c.CursoCreditosECTS) AS TotalCreditos
FROM Academico.Alumnos a
INNER JOIN Academico.Matriculas m ON a.AlumnoID = m.AlumnoID
INNER JOIN Academico.Cursos c ON m.CursoID = c.CursoID
WHERE m.Periodo = '2025S1' AND a.AlumnoActivo = 1
GROUP BY a.AlumnoID, a.NombreCompleto, m.Periodo
ORDER BY TotalCreditos DESC;
GO

PRINT '';
PRINT '--- CREANDO INDICES DE OPTIMIZACION ---';
GO

-- Indice 1: Covering index en Matriculas para consultas por periodo
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Matriculas_Periodo_Cobertura')
BEGIN
    CREATE NONCLUSTERED INDEX IX_Matriculas_Periodo_Cobertura
    ON Academico.Matriculas(Periodo, AlumnoID, CursoID);
END
GO

-- Indice 2: Indice en Alumnos para filtros por estado
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Alumnos_Activo_Cobertura')
BEGIN
    CREATE NONCLUSTERED INDEX IX_Alumnos_Activo_Cobertura
    ON Academico.Alumnos(AlumnoActivo, AlumnoID)
    INCLUDE (NombreCompleto, CarreraID);
END
GO

-- Indice 3: Indice en Cursos para joins frecuentes
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Cursos_ID_Cobertura')
BEGIN
    CREATE NONCLUSTERED INDEX IX_Cursos_ID_Cobertura
    ON Academico.Cursos(CursoID)
    INCLUDE (CursoNombre, CursoCreditosECTS);
END
GO

-- Indice 4: Indice compuesto para consultas de auditoria
IF EXISTS (SELECT 1 FROM sys.tables WHERE name = 'AuditoriaAccesos' AND schema_id = SCHEMA_ID('Seguridad'))
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Auditoria_Fecha_Usuario')
    BEGIN
        CREATE NONCLUSTERED INDEX IX_Auditoria_Fecha_Usuario
        ON Seguridad.AuditoriaAccesos(FechaHora DESC, Usuario)
        INCLUDE (Accion, Tabla);
    END
END
GO

PRINT '4 indices covering creados';
PRINT '';
PRINT '--- DESPUES DE OPTIMIZACION (CON INDICES) ---';
PRINT 'Ejecutando la MISMA consulta con indices...';
GO

SELECT 
    a.NombreCompleto AS Estudiante,
    m.Periodo,
    COUNT(*) AS CursosMatriculados,
    SUM(c.CursoCreditosECTS) AS TotalCreditos
FROM Academico.Alumnos a
INNER JOIN Academico.Matriculas m ON a.AlumnoID = m.AlumnoID
INNER JOIN Academico.Cursos c ON m.CursoID = c.CursoID
WHERE m.Periodo = '2025S1' AND a.AlumnoActivo = 1
GROUP BY a.AlumnoID, a.NombreCompleto, m.Periodo
ORDER BY TotalCreditos DESC;
GO

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO

PRINT '';
PRINT 'PUNTO 3 COMPLETADO';
PRINT '   - 4 indices covering creados';
PRINT '   - Analisis ANTES/DESPUES ejecutado';
PRINT '   - Estadisticas IO y TIME mostradas';
PRINT '';
GO

-- ============================================================================
-- PUNTO 4: ROW-LEVEL SECURITY 
-- ============================================================================
PRINT '========================================================================';
PRINT 'PUNTO 4: ROW-LEVEL SECURITY ';
PRINT '========================================================================';
PRINT '';
GO

-- Crear esquema de seguridad si no existe
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'Seguridad')
BEGIN
    EXEC('CREATE SCHEMA Seguridad');
    PRINT 'Esquema Seguridad creado';
END
GO

PRINT 'Creando funcion de predicado para RLS...';
GO

-- Eliminar politica existente si existe
DROP SECURITY POLICY IF EXISTS Seguridad.pol_SeguridadAlumnos;
GO

-- Eliminar funcion existente si existe
DROP FUNCTION IF EXISTS Seguridad.fn_SeguridadAlumnos;
GO

-- Funcion de predicado con SCHEMABINDING
CREATE FUNCTION Seguridad.fn_SeguridadAlumnos(@AlumnoID INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN 
    SELECT 1 AS fn_securitypredicate_result
    WHERE 
        @AlumnoID = CAST(SESSION_CONTEXT(N'AlumnoID') AS INT)
        OR IS_MEMBER('db_owner') = 1
        OR IS_MEMBER('AppAdmin') = 1;
GO

PRINT 'Funcion Seguridad.fn_SeguridadAlumnos creada';
GO

PRINT 'Creando politica de seguridad...';
GO

CREATE SECURITY POLICY Seguridad.pol_SeguridadAlumnos
ADD FILTER PREDICATE Seguridad.fn_SeguridadAlumnos(AlumnoID) 
    ON Academico.Alumnos,
ADD BLOCK PREDICATE Seguridad.fn_SeguridadAlumnos(AlumnoID) 
    ON Academico.Alumnos AFTER INSERT
WITH (STATE = ON);
GO

PRINT 'Politica de seguridad creada y activada';
PRINT '';
GO

PRINT '--- PRUEBAS DE RLS ---';
PRINT 'Prueba 1: Sin contexto';
GO

EXEC sp_set_session_context @key = N'AlumnoID', @value = NULL;
GO

SELECT COUNT(*) AS TotalVisible 
FROM Academico.Alumnos;
GO

PRINT '';
PRINT 'Prueba 2: Con contexto AlumnoID=1';
GO

EXEC sp_set_session_context @key = N'AlumnoID', @value = 1;
GO

SELECT AlumnoID, NombreCompleto, AlumnoEmail
FROM Academico.Alumnos
WHERE AlumnoID = 1;
GO

EXEC sp_set_session_context @key = N'AlumnoID', @value = NULL;
GO

PRINT '';
PRINT 'PUNTO 4 COMPLETADO';
PRINT '';
GO

-- ============================================================================
-- PUNTO 5: ROLES Y PERMISOS 
-- ============================================================================
PRINT '========================================================================';
PRINT 'PUNTO 5: ROLES Y PERMISOS ';
PRINT '========================================================================';
PRINT '';
GO

DROP ROLE IF EXISTS AppReader;
DROP ROLE IF EXISTS AppWriter;
DROP ROLE IF EXISTS AuditorDB;
DROP ROLE IF EXISTS AppAdmin;
GO

PRINT 'Creando roles...';
GO

CREATE ROLE AppReader;
CREATE ROLE AppWriter;
CREATE ROLE AuditorDB;
CREATE ROLE AppAdmin;
GO

PRINT '4 roles creados';
PRINT '';
GO

PRINT 'Asignando permisos...';
GO

GRANT SELECT ON SCHEMA::Academico TO AppReader;
GRANT SELECT ON SCHEMA::Catalogo TO AppReader;

GRANT SELECT, INSERT, UPDATE ON SCHEMA::Academico TO AppWriter;
DENY DELETE ON SCHEMA::Academico TO AppWriter;

GRANT SELECT ON SCHEMA::Seguridad TO AuditorDB;
GRANT SELECT ON SCHEMA::Academico TO AuditorDB;

GRANT CONTROL ON SCHEMA::Academico TO AppAdmin;
GRANT CONTROL ON SCHEMA::Seguridad TO AppAdmin;
GRANT CONTROL ON SCHEMA::Catalogo TO AppAdmin;
GO

PRINT 'Permisos asignados';
PRINT '';
GO

SELECT 
    dp.name AS Rol,
    s.name AS Esquema,
    p.permission_name AS Permiso,
    p.state_desc AS Estado
FROM sys.database_permissions p
INNER JOIN sys.database_principals dp ON p.grantee_principal_id = dp.principal_id
INNER JOIN sys.schemas s ON p.major_id = s.schema_id
WHERE dp.name IN ('AppReader', 'AppWriter', 'AuditorDB', 'AppAdmin')
AND p.class_desc = 'SCHEMA'
ORDER BY dp.name, s.name, p.permission_name;
GO

PRINT '';
PRINT 'PUNTO 5 COMPLETADO';
PRINT '';
GO

-- ============================================================================
-- PUNTO 6: SISTEMA DE AUDITORIA 
-- ============================================================================
PRINT '========================================================================';
PRINT 'PUNTO 6: SISTEMA DE AUDITORIA ';
PRINT '========================================================================';
PRINT '';
GO

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'AuditoriaAccesos' AND schema_id = SCHEMA_ID('Seguridad'))
BEGIN
    CREATE TABLE Seguridad.AuditoriaAccesos (
        AuditoriaID INT IDENTITY(1,1) PRIMARY KEY,
        Usuario NVARCHAR(128) DEFAULT SUSER_SNAME(),
        Accion NVARCHAR(50) NOT NULL,
        Tabla NVARCHAR(128) NULL,
        Registro NVARCHAR(MAX) NULL,
        ValorAnterior NVARCHAR(MAX) NULL,
        ValorNuevo NVARCHAR(MAX) NULL,
        FechaHora DATETIME2 DEFAULT SYSDATETIME(),
        Detalles NVARCHAR(MAX) NULL,
        IPAddress NVARCHAR(45) NULL
    );
    
    PRINT 'Tabla Seguridad.AuditoriaAccesos creada';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Auditoria_Fecha_Usuario' 
               AND object_id = OBJECT_ID('Seguridad.AuditoriaAccesos'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_Auditoria_Fecha_Usuario
    ON Seguridad.AuditoriaAccesos(FechaHora DESC, Usuario)
    INCLUDE (Accion, Tabla);
END
GO

DROP TRIGGER IF EXISTS Academico.trg_Auditoria_Alumnos_Insert;
GO

CREATE TRIGGER Academico.trg_Auditoria_Alumnos_Insert
ON Academico.Alumnos
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    
    INSERT INTO Seguridad.AuditoriaAccesos (Usuario, Accion, Tabla, ValorNuevo)
    SELECT 
        ISNULL(SUSER_SNAME(), 'sa') AS Usuario,
        'INSERT' AS Accion,
        'Academico.Alumnos' AS Tabla,
        'AlumnoID: ' + CAST(i.AlumnoID AS NVARCHAR) + 
        ', Nombre: ' + i.NombreCompleto AS ValorNuevo
    FROM inserted i;
END;
GO

PRINT 'Trigger de auditoria creado';
PRINT '';
GO

DROP PROCEDURE IF EXISTS Seguridad.sp_ConsultarAuditoria;
GO

CREATE PROCEDURE Seguridad.sp_ConsultarAuditoria
    @Usuario NVARCHAR(128) = NULL,
    @Accion NVARCHAR(50) = NULL,
    @FechaDesde DATETIME2 = NULL,
    @FechaHasta DATETIME2 = NULL,
    @Top INT = 100
AS
BEGIN
    SET NOCOUNT ON;
    
    SELECT TOP (@Top)
        AuditoriaID,
        Usuario,
        Accion,
        Tabla,
        FechaHora,
        ValorAnterior,
        ValorNuevo
    FROM Seguridad.AuditoriaAccesos
    WHERE (@Usuario IS NULL OR Usuario = @Usuario)
      AND (@Accion IS NULL OR Accion = @Accion)
      AND (@FechaDesde IS NULL OR FechaHora >= @FechaDesde)
      AND (@FechaHasta IS NULL OR FechaHora <= @FechaHasta)
    ORDER BY FechaHora DESC;
END;
GO

PRINT 'Procedimiento sp_ConsultarAuditoria creado';
GO

PRINT '';
PRINT 'PUNTO 6 COMPLETADO';
PRINT '';
GO

-- ============================================================================
-- PUNTO 7: PROCEDIMIENTOS ALMACENADOS 
-- ============================================================================
PRINT '========================================================================';
PRINT 'PUNTO 7: PROCEDIMIENTOS ALMACENADOS ';
PRINT '========================================================================';
PRINT '';
GO

DROP PROCEDURE IF EXISTS Seguridad.sp_IniciarSesionAlumno;
GO

CREATE PROCEDURE Seguridad.sp_IniciarSesionAlumno
    @AlumnoID INT,
    @Email NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    
    IF EXISTS (
        SELECT 1 
        FROM Academico.Alumnos 
        WHERE AlumnoID = @AlumnoID 
          AND AlumnoEmail = @Email 
          AND AlumnoActivo = 1
    )
    BEGIN
        EXEC sp_set_session_context 
            @key = N'AlumnoID', 
            @value = @AlumnoID;
        
        INSERT INTO Seguridad.AuditoriaAccesos (Usuario, Accion, Tabla, ValorNuevo)
        VALUES (
            ISNULL(SUSER_SNAME(), 'sa'),
            'LOGIN', 
            'Academico.Alumnos',
            'AlumnoID: ' + CAST(@AlumnoID AS NVARCHAR) + ', Email: ' + @Email
        );
        
        SELECT 
            'Sesion iniciada correctamente' AS Mensaje,
            @AlumnoID AS AlumnoID,
            SYSDATETIME() AS FechaHoraInicio;
    END
    ELSE
    BEGIN
        SELECT 'Credenciales invalidas' AS Error;
    END
END;
GO

DROP PROCEDURE IF EXISTS Seguridad.sp_CerrarSesionAlumno;
GO

CREATE PROCEDURE Seguridad.sp_CerrarSesionAlumno
AS
BEGIN
    SET NOCOUNT ON;
    
    DECLARE @AlumnoID INT = CAST(SESSION_CONTEXT(N'AlumnoID') AS INT);
    
    IF @AlumnoID IS NOT NULL
    BEGIN
        INSERT INTO Seguridad.AuditoriaAccesos (Usuario, Accion, Tabla, ValorNuevo)
        VALUES (
            ISNULL(SUSER_SNAME(), 'sa'),
            'LOGOUT', 
            'Academico.Alumnos',
            'AlumnoID: ' + CAST(@AlumnoID AS NVARCHAR)
        );
        
        EXEC sp_set_session_context @key = N'AlumnoID', @value = NULL;
        
        SELECT 'Sesion cerrada correctamente' AS Mensaje;
    END
    ELSE
    BEGIN
        SELECT 'No hay sesion activa' AS Mensaje;
    END
END;
GO

DROP PROCEDURE IF EXISTS Seguridad.sp_ObtenerInfoSesion;
GO

CREATE PROCEDURE Seguridad.sp_ObtenerInfoSesion
AS
BEGIN
    SET NOCOUNT ON;
    
    DECLARE @AlumnoID INT = CAST(SESSION_CONTEXT(N'AlumnoID') AS INT);
    
    IF @AlumnoID IS NOT NULL
    BEGIN
        SELECT 
            @AlumnoID AS AlumnoID,
            a.NombreCompleto,
            a.AlumnoEmail,
            car.CarreraNombre,
            'Activa' AS EstadoSesion
        FROM Academico.Alumnos a
        INNER JOIN Academico.Carreras car ON a.CarreraID = car.CarreraID
        WHERE a.AlumnoID = @AlumnoID;
    END
    ELSE
    BEGIN
        SELECT 'No hay sesion activa' AS Mensaje;
    END
END;
GO

PRINT 'Procedimientos almacenados creados';
PRINT '';
PRINT 'PUNTO 7 COMPLETADO';
PRINT '';
GO

-- ============================================================================
-- PUNTO 8: BACKUP Y RESTAURACION 
-- ============================================================================
PRINT '========================================================================';
PRINT 'PUNTO 8: BACKUP Y RESTAURACION ';
PRINT '========================================================================';
PRINT '';
GO

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'RegistroBackups' AND schema_id = SCHEMA_ID('Seguridad'))
BEGIN
    CREATE TABLE Seguridad.RegistroBackups (
        BackupID INT IDENTITY(1,1) PRIMARY KEY,
        TipoBackup NVARCHAR(20) NOT NULL,
        RutaArchivo NVARCHAR(500) NOT NULL,
        TamanoMB DECIMAL(10,2) NULL,
        FechaInicio DATETIME2 DEFAULT SYSDATETIME(),
        FechaFin DATETIME2 NULL,
        Estado NVARCHAR(20) NOT NULL,
        Usuario NVARCHAR(128) DEFAULT SUSER_SNAME(),
        Observaciones NVARCHAR(MAX) NULL
    );
    
    PRINT 'Tabla Seguridad.RegistroBackups creada';
END
GO

DROP PROCEDURE IF EXISTS Seguridad.sp_BackupFull;
GO

CREATE PROCEDURE Seguridad.sp_BackupFull
    @RutaDestino NVARCHAR(500) = '/tmp/backups/'
AS
BEGIN
    SET NOCOUNT ON;
    
    DECLARE @NombreArchivo NVARCHAR(500);
    DECLARE @RutaCompleta NVARCHAR(500);
    DECLARE @FechaInicio DATETIME2 = SYSDATETIME();
    
    SET @NombreArchivo = 'Academia2022_Full_' + 
                         FORMAT(GETDATE(), 'yyyyMMdd_HHmmss') + '.bak';
    SET @RutaCompleta = @RutaDestino + @NombreArchivo;
    
    BEGIN TRY
        BACKUP DATABASE Academia2022
        TO DISK = @RutaCompleta
        WITH INIT, COMPRESSION, STATS = 10;
        
        INSERT INTO Seguridad.RegistroBackups (TipoBackup, RutaArchivo, FechaInicio, FechaFin, Estado, Usuario)
        VALUES ('FULL', @RutaCompleta, @FechaInicio, SYSDATETIME(), 'COMPLETADO', ISNULL(SUSER_SNAME(), 'sa'));
        
        SELECT 
            'Backup completado exitosamente' AS Mensaje,
            @RutaCompleta AS RutaArchivo;
    END TRY
    BEGIN CATCH
        INSERT INTO Seguridad.RegistroBackups (TipoBackup, RutaArchivo, FechaInicio, FechaFin, Estado, Usuario, Observaciones)
        VALUES ('FULL', @RutaCompleta, @FechaInicio, SYSDATETIME(), 'FALLIDO', ISNULL(SUSER_SNAME(), 'sa'), ERROR_MESSAGE());
        
        SELECT 
            'Error en backup' AS Error,
            ERROR_MESSAGE() AS Detalle;
    END CATCH
END;
GO

PRINT 'Procedimiento sp_BackupFull creado';
GO

EXEC Seguridad.sp_BackupFull @RutaDestino = '/tmp/backups/';
GO

PRINT '';
PRINT 'PUNTO 8 COMPLETADO';
PRINT '';
GO

PRINT '========================================================================';
PRINT '                   RESUMEN FINAL';
PRINT '========================================================================';
PRINT '';
PRINT 'PUNTO 1: 2 vistas con SCHEMABINDING + funciones agregacion';
PRINT 'PUNTO 2: ROW_NUMBER, RANK, PIVOT, LAG, LEAD';
PRINT 'PUNTO 3: 4 indices + analisis ANTES/DESPUES';
PRINT 'PUNTO 4: Row-Level Security completo';
PRINT 'PUNTO 5: 4 roles con permisos';
PRINT 'PUNTO 6: Sistema de auditoria';
PRINT 'PUNTO 7: Procedimientos almacenados';
PRINT 'PUNTO 8: Estrategia de backup';
PRINT '';
PRINT '========================================================================';
GO