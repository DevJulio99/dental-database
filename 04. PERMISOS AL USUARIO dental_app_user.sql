-- Script para otorgar permisos al usuario de la aplicación
-- Ejecutar este script como superusuario (postgres)

-- Otorgar permisos en el esquema público
GRANT USAGE ON SCHEMA public TO dental_app_user;

-- Otorgar permisos en todas las tablas existentes
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO dental_app_user;

-- Otorgar permisos en todas las secuencias existentes
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO dental_app_user;

-- Otorgar permisos de ejecución en todas las funciones y procedimientos existentes
-- Nota: En PostgreSQL, los procedimientos también se otorgan con ALL FUNCTIONS
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO dental_app_user;

-- Otorgar permisos en tablas futuras (para nuevas migraciones)
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO dental_app_user;

-- Otorgar permisos en secuencias futuras (para nuevas migraciones)
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO dental_app_user;

-- Otorgar permisos de ejecución en funciones y procedimientos futuros (para nuevas migraciones)
-- Nota: En PostgreSQL, los procedimientos también se incluyen con FUNCTIONS
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT EXECUTE ON FUNCTIONS TO dental_app_user;

-- Nota sobre triggers:
-- Los triggers se ejecutan automáticamente cuando el usuario tiene permisos en las tablas.
-- No se requieren permisos adicionales para triggers, siempre que el usuario tenga
-- los permisos necesarios (INSERT, UPDATE, DELETE) en las tablas relacionadas.

-- Verificar permisos en tablas (opcional)
SELECT 
    grantee, 
    table_schema, 
    table_name, 
    privilege_type 
FROM information_schema.table_privileges 
WHERE grantee = 'dental_app_user' 
ORDER BY table_name;

-- Verificar permisos en funciones y procedimientos (opcional)
SELECT 
    grantee, 
    routine_schema, 
    routine_name, 
    privilege_type 
FROM information_schema.routine_privileges 
WHERE grantee = 'dental_app_user' 
AND routine_schema = 'public'
ORDER BY routine_name;

