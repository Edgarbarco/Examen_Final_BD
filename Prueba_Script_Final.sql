/*
================================================================================
SCRIPT DE PRUEBAS PASO A PASO - EXAMEN SERIE II
================================================================================
Ejecuta cada sección UNA POR UNA y captura pantallas de los resultados.
*/

USE Academia2022;
GO

-- ============================================================================
-- PUNTO 1: VISTAS CON SCHEMABINDING
-- ============================================================================
PRINT '========================================================================';
PRINT 'PRUEBA PUNTO 1: VISTAS CON SCHEMABINDING';
PRINT '========================================================================';
GO

-- Verificar que las vistas tienen SCHEMABINDING
SELECT 
    OBJECT_NAME(object_id) AS NombreVista,
    CASE WHEN OBJECTPROPERTY(object_id, 'IsSchemaBound') = 1 
         THEN 'SI' ELSE 'NO' END AS TieneSchemaBinding
FROM sys.views 
WHERE OBJECT_NAME(object_id) IN ('vw_EstadisticasCursos', 'vw_ResumenCarreras');
GO

-- Consultar Vista 1: Estadísticas de Cursos
SELECT * FROM Academico.vw_EstadisticasCursos
ORDER BY TotalMatriculas DESC;
GO

-- Consultar Vista 2: Resumen de Carreras
SELECT * FROM Academico.vw_ResumenCarreras
ORDER BY TotalAlumnos DESC;
GO

PRINT '';
PRINT 'CAPTURAS NECESARIAS PUNTO 1:';
PRINT '1. Verificacion de SCHEMABINDING (tabla con SI/NO)';
PRINT '2. Resultado de Vista 1 (estadisticas de cursos)';
PRINT '3. Resultado de Vista 2 (resumen de carreras)';
PRINT '';
GO

-- ============================================================================
-- PUNTO 2: PIVOT Y FUNCIONES VENTANA
-- ============================================================================
PRINT '========================================================================';
PRINT 'PRUEBA PUNTO 2: PIVOT Y FUNCIONES VENTANA';
PRINT '========================================================================';
GO

-- Consulta 1: ROW_NUMBER, RANK, DENSE_RANK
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

-- Consulta 2: PIVOT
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

-- Consulta 3: LAG y LEAD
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
PRINT 'CAPTURAS NECESARIAS PUNTO 2:';
PRINT '1. Resultado de ROW_NUMBER/RANK/DENSE_RANK';
PRINT '2. Resultado de PIVOT (matriz de creditos por periodo)';
PRINT '3. Resultado de LAG/LEAD (comparacion temporal)';
PRINT '';
GO

-- ============================================================================
-- PUNTO 3: OPTIMIZACION - ANTES/DESPUES
-- ============================================================================
PRINT '========================================================================';
PRINT 'PRUEBA PUNTO 3: OPTIMIZACION Y ANALISIS DE RENDIMIENTO';
PRINT '========================================================================';
GO

-- IMPORTANTE: Activa el plan de ejecución primero
PRINT 'IMPORTANTE: Antes de ejecutar, activa el plan de ejecucion:';
PRINT '  - En Azure Data Studio: Command+M (Mac) o Ctrl+M (Windows)';
PRINT '  - O: View -> Command Palette -> "Include Actual Execution Plan"';
PRINT '';
GO

-- Activar estadísticas
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
GO

PRINT '--- PASO 1: SIN INDICES (ANTES) ---';
GO

-- Consulta de prueba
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
PRINT 'CAPTURA: Estadisticas IO/TIME (pestaña Messages) y Plan de Ejecucion';
PRINT '';
GO

PRINT '--- PASO 2: Verificar indices creados ---';
GO

-- Ver índices creados en Matriculas
SELECT 
    i.name AS NombreIndice,
    i.type_desc AS TipoIndice,
    STUFF((
        SELECT ', ' + c.name
        FROM sys.index_columns ic
        INNER JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
        WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        ORDER BY ic.key_ordinal
        FOR XML PATH('')
    ), 1, 2, '') AS ColumnasLlave
FROM sys.indexes i
WHERE i.object_id = OBJECT_ID('Academico.Matriculas')
AND i.name LIKE 'IX_%';
GO

-- Ver índices en Alumnos
SELECT 
    i.name AS NombreIndice,
    i.type_desc AS TipoIndice
FROM sys.indexes i
WHERE i.object_id = OBJECT_ID('Academico.Alumnos')
AND i.name LIKE 'IX_%';
GO

-- Ver índices en Cursos
SELECT 
    i.name AS NombreIndice,
    i.type_desc AS TipoIndice
FROM sys.indexes i
WHERE i.object_id = OBJECT_ID('Academico.Cursos')
AND i.name LIKE 'IX_%';
GO

PRINT '';
PRINT 'CAPTURA: Lista de indices creados';
PRINT '';
GO

PRINT '--- PASO 3: CON INDICES (DESPUES) ---';
GO

-- MISMA consulta con índices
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

-- Desactivar estadísticas
SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO

PRINT '';
PRINT 'CAPTURAS NECESARIAS PUNTO 3:';
PRINT '1. Estadisticas ANTES (IO/TIME + Plan de Ejecucion)';
PRINT '2. Lista de indices creados';
PRINT '3. Estadisticas DESPUES (IO/TIME + Plan de Ejecucion)';
PRINT '4. Comparacion: Debe mostrar mejora en logical reads y tiempo';
PRINT '';
GO

-- ============================================================================
-- PUNTO 4: ROW-LEVEL SECURITY (RLS)
-- ============================================================================
PRINT '========================================================================';
PRINT 'PRUEBA PUNTO 4: ROW-LEVEL SECURITY';
PRINT '========================================================================';
GO

-- Verificar que la política existe y está activa
SELECT 
    sp.name AS NombrePolitica,
    OBJECT_NAME(sp.object_id) AS TablaProtegida,
    sp.is_enabled AS EstaActiva
FROM sys.security_policies sp;
GO

-- Verificar la función de seguridad
SELECT 
    OBJECT_NAME(object_id) AS NombreFuncion,
    type_desc AS Tipo
FROM sys.objects
WHERE name = 'fn_SeguridadAlumnos';
GO

PRINT '';
PRINT '--- Prueba 1: Sin contexto de sesion (admin ve todo) ---';
GO

EXEC sp_set_session_context @key = N'AlumnoID', @value = NULL;
GO

SELECT COUNT(*) AS TotalVisible 
FROM Academico.Alumnos;
GO

SELECT TOP 3 AlumnoID, NombreCompleto, AlumnoEmail
FROM Academico.Alumnos
ORDER BY AlumnoID;
GO

PRINT '';
PRINT '--- Prueba 2: Con contexto AlumnoID=1 (solo ve ese alumno) ---';
GO

EXEC sp_set_session_context @key = N'AlumnoID', @value = 1;
GO

SELECT COUNT(*) AS TotalVisible 
FROM Academico.Alumnos;
GO

SELECT AlumnoID, NombreCompleto, AlumnoEmail
FROM Academico.Alumnos;
GO

PRINT '';
PRINT '--- Prueba 3: Cambiar a AlumnoID=2 ---';
GO

EXEC sp_set_session_context @key = N'AlumnoID', @value = 2;
GO

SELECT AlumnoID, NombreCompleto, AlumnoEmail
FROM Academico.Alumnos;
GO

-- Limpiar contexto
EXEC sp_set_session_context @key = N'AlumnoID', @value = NULL;
GO

PRINT '';
PRINT 'CAPTURAS NECESARIAS PUNTO 4:';
PRINT '1. Politica de seguridad activa (is_enabled = 1)';
PRINT '2. Prueba sin contexto (debe mostrar todos los alumnos)';
PRINT '3. Prueba con AlumnoID=1 (debe mostrar SOLO 1 alumno)';
PRINT '4. Prueba con AlumnoID=2 (debe mostrar SOLO otro alumno)';
PRINT '';
GO

-- ============================================================================
-- PUNTO 5: ROLES Y PERMISOS
-- ============================================================================
PRINT '========================================================================';
PRINT 'PRUEBA PUNTO 5: ROLES Y PERMISOS';
PRINT '========================================================================';
GO

-- Ver roles creados
SELECT name AS NombreRol, type_desc AS Tipo
FROM sys.database_principals
WHERE name IN ('AppReader', 'AppWriter', 'AuditorDB', 'AppAdmin')
ORDER BY name;
GO

-- Ver permisos por rol y esquema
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
PRINT 'CAPTURAS NECESARIAS PUNTO 5:';
PRINT '1. Lista de 4 roles creados';
PRINT '2. Tabla de permisos por rol (debe mostrar CONTROL, SELECT, INSERT, UPDATE, DELETE)';
PRINT '';
GO

-- ============================================================================
-- PUNTO 6: SISTEMA DE AUDITORIA
-- ============================================================================
PRINT '========================================================================';
PRINT 'PRUEBA PUNTO 6: SISTEMA DE AUDITORIA';
PRINT '========================================================================';
GO

-- Ver triggers de auditoría
SELECT 
    OBJECT_NAME(parent_id) AS Tabla,
    name AS NombreTrigger,
    type_desc AS Tipo,
    is_disabled AS Deshabilitado
FROM sys.triggers
WHERE name LIKE '%Auditoria%';
GO

-- Hacer una operación para generar auditoría
INSERT INTO Academico.Alumnos (
    AlumnoNombre, 
    AlumnoApellido, 
    AlumnoEmail, 
    AlumnoEdad, 
    AlumnoActivo, 
    CarreraID,
    ContactoID
)
VALUES (
    'Prueba',
    'Auditoria',
    'prueba.auditoria@test.com',
    25,
    1,
    1,
    1
);
GO

-- Ver registros de auditoría
SELECT TOP 10
    AuditoriaID,
    Usuario,
    Accion,
    Tabla,
    FechaHora,
    ValorNuevo
FROM Seguridad.AuditoriaAccesos
ORDER BY FechaHora DESC;
GO

-- Usar el procedimiento almacenado
EXEC Seguridad.sp_ConsultarAuditoria @Top = 10;
GO

-- Limpiar el registro de prueba
DELETE FROM Academico.Alumnos 
WHERE AlumnoEmail = 'prueba.auditoria@test.com';
GO

-- Ver auditoría del DELETE también
SELECT TOP 5
    Usuario,
    Accion,
    Tabla,
    FechaHora
FROM Seguridad.AuditoriaAccesos
ORDER BY FechaHora DESC;
GO

PRINT '';
PRINT 'CAPTURAS NECESARIAS PUNTO 6:';
PRINT '1. Trigger de auditoria activo';
PRINT '2. Registros de auditoria (INSERT y DELETE del alumno de prueba)';
PRINT '3. Resultado del procedimiento sp_ConsultarAuditoria';
PRINT '';
GO

-- ============================================================================
-- PUNTO 7: PROCEDIMIENTOS ALMACENADOS
-- ============================================================================
PRINT '========================================================================';
PRINT 'PRUEBA PUNTO 7: PROCEDIMIENTOS ALMACENADOS';
PRINT '========================================================================';
GO

-- Ver procedimientos creados
SELECT 
    name AS NombreProcedimiento,
    type_desc AS Tipo,
    create_date AS FechaCreacion
FROM sys.procedures
WHERE name LIKE 'sp_%Sesion%'
ORDER BY name;
GO

-- Obtener email de un alumno real para la prueba
DECLARE @Email NVARCHAR(100);
SELECT TOP 1 @Email = AlumnoEmail FROM Academico.Alumnos WHERE AlumnoID = 1;
PRINT 'Usando email: ' + @Email;
GO

-- Prueba 1: Iniciar sesión
DECLARE @Email NVARCHAR(100);
SELECT TOP 1 @Email = AlumnoEmail FROM Academico.Alumnos WHERE AlumnoID = 1;

EXEC Seguridad.sp_IniciarSesionAlumno 
    @AlumnoID = 1, 
    @Email = @Email;
GO

-- Prueba 2: Obtener información de sesión
EXEC Seguridad.sp_ObtenerInfoSesion;
GO

-- Prueba 3: Verificar que RLS funciona con la sesión activa
SELECT AlumnoID, NombreCompleto, AlumnoEmail
FROM Academico.Alumnos;
GO

-- Prueba 4: Cerrar sesión
EXEC Seguridad.sp_CerrarSesionAlumno;
GO

-- Prueba 5: Verificar que la sesión se cerró
EXEC Seguridad.sp_ObtenerInfoSesion;
GO

-- Ver auditoría de LOGIN/LOGOUT
SELECT TOP 5
    Usuario,
    Accion,
    Tabla,
    FechaHora,
    ValorNuevo
FROM Seguridad.AuditoriaAccesos
WHERE Accion IN ('LOGIN', 'LOGOUT')
ORDER BY FechaHora DESC;
GO

PRINT '';
PRINT 'CAPTURAS NECESARIAS PUNTO 7:';
PRINT '1. Lista de procedimientos almacenados (sp_IniciarSesionAlumno, sp_CerrarSesionAlumno, sp_ObtenerInfoSesion)';
PRINT '2. Resultado de iniciar sesion (mensaje exitoso)';
PRINT '3. Resultado de obtener info de sesion (datos del alumno)';
PRINT '4. Resultado de cerrar sesion (mensaje exitoso)';
PRINT '5. Auditoria de LOGIN/LOGOUT';
PRINT '';
GO

-- ============================================================================
-- PUNTO 8: BACKUP Y RESTAURACION
-- ============================================================================
PRINT '========================================================================';
PRINT 'PRUEBA PUNTO 8: BACKUP Y RESTAURACION';
PRINT '========================================================================';
GO

-- Ver procedimientos de backup
SELECT 
    name AS NombreProcedimiento,
    type_desc AS Tipo,
    create_date AS FechaCreacion
FROM sys.procedures
WHERE name LIKE 'sp_Backup%'
ORDER BY name;
GO

-- Ejecutar backup
EXEC Seguridad.sp_BackupFull @RutaDestino = '/tmp/backups/';
GO

-- Ver historial de backups
SELECT 
    BackupID,
    TipoBackup,
    RutaArchivo,
    FechaInicio,
    FechaFin,
    Estado,
    Usuario
FROM Seguridad.RegistroBackups
ORDER BY FechaInicio DESC;
GO

PRINT '';
PRINT 'CAPTURAS NECESARIAS PUNTO 8:';
PRINT '1. Procedimiento sp_BackupFull creado';
PRINT '2. Ejecucion de backup (mensaje de exito con ruta del archivo)';
PRINT '3. Historial de backups en la tabla RegistroBackups';
PRINT '';
GO

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================
PRINT '========================================================================';
PRINT '                    RESUMEN DE CAPTURAS NECESARIAS';
PRINT '========================================================================';
PRINT '';
PRINT 'PUNTO 1 (3 capturas):';
PRINT '  - Verificacion SCHEMABINDING';
PRINT '  - Vista 1: Estadisticas de cursos';
PRINT '  - Vista 2: Resumen de carreras';
PRINT '';
PRINT 'PUNTO 2 (3 capturas):';
PRINT '  - ROW_NUMBER/RANK/DENSE_RANK';
PRINT '  - PIVOT (matriz de creditos)';
PRINT '  - LAG/LEAD (comparacion temporal)';
PRINT '';
PRINT 'PUNTO 3 (4 capturas):';
PRINT '  - Estadisticas ANTES (IO/TIME + Plan)';
PRINT '  - Lista de indices';
PRINT '  - Estadisticas DESPUES (IO/TIME + Plan)';
PRINT '  - Comparacion de mejora';
PRINT '';
PRINT 'PUNTO 4 (4 capturas):';
PRINT '  - Politica RLS activa';
PRINT '  - Prueba sin contexto';
PRINT '  - Prueba con AlumnoID=1';
PRINT '  - Prueba con AlumnoID=2';
PRINT '';
PRINT 'PUNTO 5 (2 capturas):';
PRINT '  - Lista de roles';
PRINT '  - Permisos por rol';
PRINT '';
PRINT 'PUNTO 6 (3 capturas):';
PRINT '  - Trigger activo';
PRINT '  - Registros de auditoria';
PRINT '  - sp_ConsultarAuditoria';
PRINT '';
PRINT 'PUNTO 7 (5 capturas):';
PRINT '  - Procedimientos creados';
PRINT '  - Inicio de sesion';
PRINT '  - Info de sesion';
PRINT '  - Cierre de sesion';
PRINT '  - Auditoria LOGIN/LOGOUT';
PRINT '';
PRINT 'PUNTO 8 (3 capturas):';
PRINT '  - Procedimiento creado';
PRINT '  - Ejecucion de backup';
PRINT '  - Historial de backups';
PRINT '';
PRINT 'TOTAL: ~27 capturas necesarias para los 8 puntos';
PRINT '========================================================================';
GO