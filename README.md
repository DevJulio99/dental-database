# Sistema Dental - Base de Datos

## Configuración Inicial

### 1. Crear la Base de Datos

La base de datos debe llamarse: **`dental_system`**

### 2. Crear el Usuario en pgAdmin

Antes de ejecutar los scripts, es necesario crear el usuario de la aplicación en pgAdmin:

- **Usuario:** `dental_app_user`
- **Contraseña:** `1234`

#### Pasos para crear el usuario en pgAdmin:

1. Abrir pgAdmin
2. Conectarse al servidor PostgreSQL
3. Expandir el servidor y hacer clic derecho en **Login/Group Roles**
4. Seleccionar **Create** → **Login/Group Role**
5. En la pestaña **General**, ingresar el nombre: `dental_app_user`
6. En la pestaña **Definition**, ingresar la contraseña: `1234`
7. En la pestaña **Privileges**, marcar las opciones necesarias (si es requerido)
8. Hacer clic en **Save**

### 3. Ejecutar los Scripts

Ejecutar los scripts SQL en el siguiente orden:

1. **01. CREACIÓN TABLAS SISTEMA DENTAL.sql** - Crea las tablas y estructura base
2. **02. CREAR FUNCIONES Y PROCEDURES.sql** - Crea las funciones y procedimientos almacenados
3. **03. DATA SEED.sql** - Inserta los datos iniciales
4. **04. PERMISOS AL USUARIO dental_app_user.sql** - Otorga los permisos necesarios al usuario

**Nota:** El script de permisos (04) debe ejecutarse como superusuario (postgres) para otorgar los permisos correctamente al usuario `dental_app_user`.

