-- ============================================
-- SISTEMA DE AGENDAMIENTO ODONTOLÓGICO MULTI-TENANT
-- Base de Datos PostgreSQL
-- ============================================

-- Eliminar base de datos si existe (solo para desarrollo)
-- DROP DATABASE IF EXISTS dental_system;

-- Crear base de datos
-- CREATE DATABASE dental_system WITH ENCODING 'UTF8';

-- Conectar a la base de datos
-- \c dental_system;

-- ============================================
-- EXTENSIONES
-- ============================================
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================
-- TIPOS ENUMERADOS
-- ============================================

-- Estado de tenants
CREATE TYPE tenant_status AS ENUM ('active', 'suspended', 'inactive', 'trial');

-- Planes de suscripción
CREATE TYPE subscription_plan AS ENUM ('basic', 'professional', 'enterprise');

-- Roles de usuario
CREATE TYPE user_role AS ENUM ('super_admin', 'tenant_admin', 'dentist', 'assistant', 'receptionist');

-- Estado de usuario
CREATE TYPE user_status AS ENUM ('active', 'inactive', 'suspended');

-- Estado de citas
CREATE TYPE appointment_status AS ENUM ('scheduled', 'confirmed', 'in_progress', 'completed', 'cancelled', 'no_show');

-- Estado de dientes en odontograma
CREATE TYPE tooth_status AS ENUM (
    'healthy',           -- Sano
    'cavity',            -- Caries
    'filled',            -- Obturado/Curado
    'root_canal',        -- Endodoncia
    'crown',             -- Corona
    'bridge',            -- Puente
    'implant',           -- Implante
    'missing',           -- Ausente/Extraído
    'fractured',         -- Fracturado
    'to_extract',        -- Por extraer
    'in_treatment'       -- En tratamiento
);

-- Notación dental
CREATE TYPE dental_notation AS ENUM ('fdi', 'universal', 'palmer');

-- Tipo de notificación
CREATE TYPE notification_type AS ENUM ('email', 'sms', 'both');

-- Estado de pago
CREATE TYPE payment_status AS ENUM ('pending', 'paid', 'partial', 'overdue', 'cancelled');

-- ============================================
-- TABLA: tenants (Clientes/Consultorios)
-- ============================================
CREATE TABLE tenants (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(255) NOT NULL,
    slug VARCHAR(100) UNIQUE NOT NULL, -- subdominio o identificador único
    email VARCHAR(255) NOT NULL,
    phone VARCHAR(50),
    address TEXT,
    city VARCHAR(100),
    country VARCHAR(100),
    
    -- Configuración
    logo_url TEXT,
    primary_color VARCHAR(7) DEFAULT '#1976d2',
    timezone VARCHAR(50) DEFAULT 'UTC',
    language VARCHAR(10) DEFAULT 'es',
    dental_notation dental_notation DEFAULT 'fdi',
    
    -- Suscripción
    subscription_plan subscription_plan DEFAULT 'basic',
    status tenant_status DEFAULT 'trial',
    trial_ends_at TIMESTAMP,
    subscription_starts_at TIMESTAMP,
    subscription_ends_at TIMESTAMP,
    
    -- Límites según plan
    max_users INTEGER DEFAULT 3,
    max_patients INTEGER DEFAULT 100,
    max_storage_mb INTEGER DEFAULT 500,
    
    -- Configuración de notificaciones
    enable_email_notifications BOOLEAN DEFAULT TRUE,
    enable_sms_notifications BOOLEAN DEFAULT FALSE,
    smtp_host VARCHAR(255),
    smtp_port INTEGER,
    smtp_username VARCHAR(255),
    smtp_password VARCHAR(255),
    smtp_from_email VARCHAR(255),
    sms_api_key VARCHAR(255),
    
    -- Auditoría
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP
);

-- ============================================
-- TABLA: users (Usuarios del sistema)
-- ============================================
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID REFERENCES tenants(id) ON DELETE CASCADE,
    
    -- Datos personales
    email VARCHAR(255) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    phone VARCHAR(50),
    avatar_url TEXT,
    
    -- Rol y permisos
    role user_role NOT NULL,
    status user_status DEFAULT 'active',
    
    -- Configuración profesional (para dentistas)
    professional_license VARCHAR(100),
    specialization VARCHAR(255),
    bio TEXT,
    
    -- Seguridad
    email_verified BOOLEAN DEFAULT FALSE,
    email_verification_token VARCHAR(255),
    password_reset_token VARCHAR(255),
    password_reset_expires TIMESTAMP,
    last_login_at TIMESTAMP,
    failed_login_attempts INTEGER DEFAULT 0,
    locked_until TIMESTAMP,
    
    -- Auditoría
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP,
    
    UNIQUE(tenant_id, email)
);

-- ============================================
-- TABLA: patients (Pacientes)
-- ============================================
CREATE TABLE patients (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    
    -- Datos personales
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    document_type VARCHAR(50) NOT NULL DEFAULT 'DNI',
    document_number VARCHAR(50) NOT NULL,
    date_of_birth DATE NOT NULL,
    gender VARCHAR(20),
    
    -- Contacto
    email VARCHAR(255),
    phone VARCHAR(50) NOT NULL,
    alternate_phone VARCHAR(50),
    address TEXT,
    city VARCHAR(100),
    
    -- Información médica general
    blood_type VARCHAR(10),
    allergies TEXT,
    medical_conditions TEXT,
    current_medications TEXT,
    emergency_contact_name VARCHAR(255),
    emergency_contact_phone VARCHAR(50),
    
    -- Información dental
    dental_insurance VARCHAR(255),
    insurance_number VARCHAR(100),
    
    -- Foto del paciente
    photo_url TEXT,
    
    -- Notas
    notes TEXT,
    
    -- Estado
    is_active BOOLEAN DEFAULT TRUE,
    
    -- Auditoría
    created_by UUID REFERENCES users(id),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP,
    
    UNIQUE(tenant_id, document_number)
);

-- ============================================
-- TABLA: schedule_config (Configuración de horarios)
-- ============================================
CREATE TABLE schedule_config (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    user_id UUID REFERENCES users(id) ON DELETE CASCADE, -- NULL = horario general del consultorio
    
    day_of_week INTEGER NOT NULL CHECK (day_of_week BETWEEN 0 AND 6), -- 0=Domingo, 6=Sábado
    is_working_day BOOLEAN DEFAULT TRUE,
    
    -- Horario matutino
    morning_start_time TIME,
    morning_end_time TIME,
    
    -- Horario vespertino
    afternoon_start_time TIME,
    afternoon_end_time TIME,
    
    -- Duración de citas (en minutos)
    appointment_duration INTEGER DEFAULT 30,
    
    -- Estado
    is_active BOOLEAN DEFAULT TRUE,
    
    -- Auditoría
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    UNIQUE(tenant_id, user_id, day_of_week)
);

-- ============================================
-- TABLA: schedule_exceptions (Excepciones de horario)
-- ============================================
CREATE TABLE schedule_exceptions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    user_id UUID REFERENCES users(id) ON DELETE CASCADE, -- NULL = aplica a todo el consultorio
    
    exception_date DATE NOT NULL,
    is_available BOOLEAN DEFAULT FALSE, -- FALSE = día bloqueado
    reason VARCHAR(255),
    
    -- Si is_available = TRUE, horarios especiales para ese día
    start_time TIME,
    end_time TIME,
    
    -- Auditoría
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================
-- TABLA: appointments (Citas)
-- ============================================
CREATE TABLE appointments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    
    patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE CASCADE,
    dentist_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    
    -- Fecha y hora
    appointment_date DATE NOT NULL,
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    duration_minutes INTEGER NOT NULL DEFAULT 30,
    
    -- Detalles de la cita
    reason TEXT NOT NULL,
    status appointment_status DEFAULT 'scheduled',
    
    -- Notificaciones
    notification_sent BOOLEAN DEFAULT FALSE,
    reminder_sent BOOLEAN DEFAULT FALSE,
    
    -- Notas
    notes TEXT,
    cancellation_reason TEXT,
    
    -- Auditoría
    created_by UUID REFERENCES users(id),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    cancelled_at TIMESTAMP,
    cancelled_by UUID REFERENCES users(id),
	deleted_at TIMESTAMP
);

-- ============================================
-- TABLA: treatment_categories (Categorías de tratamientos)
-- ============================================
CREATE TABLE treatment_categories (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    
    name VARCHAR(255) NOT NULL,
    description TEXT,
    color VARCHAR(7) DEFAULT '#1976d2',
    
    -- Auditoría
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    UNIQUE(tenant_id, name)
);

-- ============================================
-- TABLA: treatments (Tratamientos disponibles)
-- ============================================
CREATE TABLE treatments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    category_id UUID REFERENCES treatment_categories(id) ON DELETE SET NULL,
    
    name VARCHAR(255) NOT NULL,
    description TEXT,
    code VARCHAR(50), -- Código interno o de seguro
    
    -- Precio y duración
    default_price DECIMAL(10, 2),
    estimated_duration_minutes INTEGER,
    
    -- Estado
    is_active BOOLEAN DEFAULT TRUE,
    
    -- Auditoría
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    UNIQUE(tenant_id, code)
);

-- ============================================
-- TABLA: clinical_records (Registros clínicos / Tratamientos realizados)
-- ============================================
CREATE TABLE clinical_records (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    
    patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE CASCADE,
    appointment_id UUID REFERENCES appointments(id) ON DELETE SET NULL,
    dentist_id UUID NOT NULL REFERENCES users(id),
    treatment_id UUID REFERENCES treatments(id) ON DELETE SET NULL,
    
    -- Fecha del tratamiento
    treatment_date DATE NOT NULL,
    
    -- Detalles
    diagnosis TEXT,
    treatment_performed TEXT NOT NULL,
    observations TEXT,
    
    -- Información de dientes tratados (JSON array de números de dientes)
    teeth_treated JSONB, -- Ej: [11, 12, 21] según notación FDI
    
    -- Archivos adjuntos (rayos X, fotos, etc.)
    attachments JSONB, -- Array de URLs
    
    -- Costo
    cost DECIMAL(10, 2),
    
    -- Auditoría
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================
-- TABLA: odontogram_records (Historial de odontograma)
-- ============================================
CREATE TABLE odontogram_records (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    
    patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE CASCADE,
    clinical_record_id UUID REFERENCES clinical_records(id) ON DELETE SET NULL,
    
    -- Identificación del diente
    tooth_number INTEGER NOT NULL, -- Según notación configurada (FDI, Universal, Palmer)
    
    -- Estado del diente
    status tooth_status NOT NULL,
    
    -- Superficies afectadas (para detalles específicos)
    surfaces JSONB, -- Ej: {"mesial": true, "distal": false, "oclusal": true}
    
    -- Notas específicas del diente
    notes TEXT,
    
    -- Fecha del registro
    record_date DATE NOT NULL,
    recorded_by UUID NOT NULL REFERENCES users(id),
    
    -- Auditoría
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================
-- TABLA: payments (Pagos)
-- ============================================
CREATE TABLE payments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    
    patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE CASCADE,
    appointment_id UUID REFERENCES appointments(id) ON DELETE SET NULL,
    clinical_record_id UUID REFERENCES clinical_records(id) ON DELETE SET NULL,
    
    -- Detalles del pago
    amount DECIMAL(10, 2) NOT NULL,
    payment_method VARCHAR(50) NOT NULL, -- efectivo, tarjeta, transferencia
    payment_date DATE NOT NULL,
    
    status payment_status DEFAULT 'paid',
    
    -- Referencia
    transaction_reference VARCHAR(255),
    
    -- Notas
    notes TEXT,
    
    -- Auditoría
    created_by UUID REFERENCES users(id),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================
-- TABLA: notifications (Notificaciones)
-- ============================================
CREATE TABLE notifications (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    
    patient_id UUID REFERENCES patients(id) ON DELETE CASCADE,
    appointment_id UUID REFERENCES appointments(id) ON DELETE CASCADE,
    
    -- Tipo y contenido
    notification_type notification_type NOT NULL,
    subject VARCHAR(255),
    message TEXT NOT NULL,
    
    -- Destinatario
    recipient_email VARCHAR(255),
    recipient_phone VARCHAR(50),
    
    -- Estado de envío
    sent BOOLEAN DEFAULT FALSE,
    sent_at TIMESTAMP,
    error_message TEXT,
    
    -- Auditoría
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================
-- TABLA: audit_logs (Logs de auditoría)
-- ============================================
CREATE TABLE audit_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID REFERENCES tenants(id) ON DELETE CASCADE,
    
    user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    action VARCHAR(100) NOT NULL, -- create, update, delete, login, etc.
    entity_type VARCHAR(100) NOT NULL, -- patient, appointment, user, etc.
    entity_id UUID,
    
    -- Datos del cambio
    old_values JSONB,
    new_values JSONB,
    
    -- Información adicional
    ip_address INET,
    user_agent TEXT,
    
    -- Auditoría
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================
-- TABLA: public_booking_settings (Configuración de reservas públicas)
-- ============================================
CREATE TABLE public_booking_settings (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL UNIQUE REFERENCES tenants(id) ON DELETE CASCADE,
    
    -- Configuración
    is_enabled BOOLEAN DEFAULT TRUE,
    public_url_slug VARCHAR(100) UNIQUE NOT NULL,
    
    -- Restricciones
    allow_same_day_booking BOOLEAN DEFAULT TRUE,
    min_advance_hours INTEGER DEFAULT 2, -- Mínimo de horas de anticipación
    max_advance_days INTEGER DEFAULT 30, -- Máximo de días adelante para reservar
    
    -- Mensaje de bienvenida
    welcome_message TEXT,
    booking_instructions TEXT,
    
    -- Campos requeridos
    require_email BOOLEAN DEFAULT TRUE,
    require_phone BOOLEAN DEFAULT TRUE,
    require_reason BOOLEAN DEFAULT TRUE,
    
    -- Confirmación
    auto_confirm BOOLEAN DEFAULT FALSE,
    confirmation_message TEXT,
    
    -- Auditoría
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================
-- ÍNDICES PARA OPTIMIZACIÓN
-- ============================================

-- Tenants
CREATE INDEX idx_tenants_slug ON tenants(slug);
CREATE INDEX idx_tenants_status ON tenants(status);

-- Users
CREATE INDEX idx_users_tenant_id ON users(tenant_id);
CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_users_role ON users(role);
CREATE INDEX idx_users_status ON users(status);

-- Patients
CREATE INDEX idx_patients_tenant_id ON patients(tenant_id);
CREATE INDEX idx_patients_document ON patients(tenant_id, document_number);
CREATE INDEX idx_patients_name ON patients(tenant_id, last_name, first_name);
CREATE INDEX idx_patients_email ON patients(email);
CREATE INDEX idx_patients_phone ON patients(phone);

-- Appointments
CREATE INDEX idx_appointments_tenant_id ON appointments(tenant_id);
CREATE INDEX idx_appointments_patient_id ON appointments(patient_id);
CREATE INDEX idx_appointments_dentist_id ON appointments(dentist_id);
CREATE INDEX idx_appointments_date ON appointments(tenant_id, appointment_date);
CREATE INDEX idx_appointments_status ON appointments(status);
CREATE INDEX idx_appointments_date_time ON appointments(appointment_date, start_time);

-- Schedule Config
CREATE INDEX idx_schedule_config_tenant ON schedule_config(tenant_id);
CREATE INDEX idx_schedule_config_user ON schedule_config(user_id);

-- Clinical Records
CREATE INDEX idx_clinical_records_tenant ON clinical_records(tenant_id);
CREATE INDEX idx_clinical_records_patient ON clinical_records(patient_id);
CREATE INDEX idx_clinical_records_dentist ON clinical_records(dentist_id);
CREATE INDEX idx_clinical_records_date ON clinical_records(treatment_date);

-- Odontogram Records
CREATE INDEX idx_odontogram_tenant ON odontogram_records(tenant_id);
CREATE INDEX idx_odontogram_patient ON odontogram_records(patient_id);
CREATE INDEX idx_odontogram_tooth ON odontogram_records(patient_id, tooth_number);

-- Payments
CREATE INDEX idx_payments_tenant ON payments(tenant_id);
CREATE INDEX idx_payments_patient ON payments(patient_id);
CREATE INDEX idx_payments_date ON payments(payment_date);
CREATE INDEX idx_payments_status ON payments(status);

-- Notifications
CREATE INDEX idx_notifications_tenant ON notifications(tenant_id);
CREATE INDEX idx_notifications_patient ON notifications(patient_id);
CREATE INDEX idx_notifications_sent ON notifications(sent);

-- Audit Logs
CREATE INDEX idx_audit_logs_tenant ON audit_logs(tenant_id);
CREATE INDEX idx_audit_logs_user ON audit_logs(user_id);
CREATE INDEX idx_audit_logs_entity ON audit_logs(entity_type, entity_id);
CREATE INDEX idx_audit_logs_created ON audit_logs(created_at);

-- ============================================
-- TRIGGERS PARA UPDATED_AT
-- ============================================

CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Aplicar trigger a todas las tablas con updated_at
CREATE TRIGGER update_tenants_updated_at BEFORE UPDATE ON tenants
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_patients_updated_at BEFORE UPDATE ON patients
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_schedule_config_updated_at BEFORE UPDATE ON schedule_config
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_schedule_exceptions_updated_at BEFORE UPDATE ON schedule_exceptions
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_appointments_updated_at BEFORE UPDATE ON appointments
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_treatment_categories_updated_at BEFORE UPDATE ON treatment_categories
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_treatments_updated_at BEFORE UPDATE ON treatments
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_clinical_records_updated_at BEFORE UPDATE ON clinical_records
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_payments_updated_at BEFORE UPDATE ON payments
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_public_booking_settings_updated_at BEFORE UPDATE ON public_booking_settings
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================
-- FUNCIÓN PARA VALIDAR CONFLICTOS DE CITAS
-- ============================================

CREATE OR REPLACE FUNCTION check_appointment_conflict()
RETURNS TRIGGER AS $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM appointments
        WHERE tenant_id = NEW.tenant_id
        AND dentist_id = NEW.dentist_id
        AND appointment_date = NEW.appointment_date
        AND status NOT IN ('cancelled', 'no_show')
        AND id != COALESCE(NEW.id, '00000000-0000-0000-0000-000000000000'::UUID)
        AND (
            (start_time, end_time) OVERLAPS (NEW.start_time, NEW.end_time)
        )
    ) THEN
        RAISE EXCEPTION 'Conflicto de horario: ya existe una cita en este horario';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER check_appointment_conflict_trigger
    BEFORE INSERT OR UPDATE ON appointments
    FOR EACH ROW EXECUTE FUNCTION check_appointment_conflict();

-- ============================================
-- FUNCIÓN PARA SOFT DELETE
-- ============================================

CREATE OR REPLACE FUNCTION soft_delete()
RETURNS TRIGGER AS $$
BEGIN
    IF OLD.deleted_at IS NULL AND NEW.deleted_at IS NOT NULL THEN
        NEW.updated_at = CURRENT_TIMESTAMP;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Aplicar a tablas con soft delete
CREATE TRIGGER soft_delete_tenants BEFORE UPDATE ON tenants
    FOR EACH ROW EXECUTE FUNCTION soft_delete();

CREATE TRIGGER soft_delete_users BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION soft_delete();

CREATE TRIGGER soft_delete_patients BEFORE UPDATE ON patients
    FOR EACH ROW EXECUTE FUNCTION soft_delete();

CREATE TRIGGER soft_delete_appointments BEFORE UPDATE ON appointments
    FOR EACH ROW EXECUTE FUNCTION soft_delete();

-- ============================================
-- VISTAS ÚTILES
-- ============================================

-- Vista de citas con información completa
CREATE VIEW vw_appointments_detailed AS
SELECT 
    a.id,
    a.tenant_id,
    t.name as tenant_name,
    a.appointment_date,
    a.start_time,
    a.end_time,
    a.status,
    a.reason,
    a.notes,
    -- Paciente
    p.id as patient_id,
    p.first_name || ' ' || p.last_name as patient_name,
    p.document_number as patient_document,
    p.phone as patient_phone,
    p.email as patient_email,
    -- Dentista
    d.id as dentist_id,
    d.first_name || ' ' || d.last_name as dentist_name,
    d.specialization as dentist_specialization,
    -- Auditoría
    a.created_at,
    a.updated_at
FROM appointments a
INNER JOIN patients p ON a.patient_id = p.id
INNER JOIN users d ON a.dentist_id = d.id
INNER JOIN tenants t ON a.tenant_id = t.id
WHERE a.deleted_at IS NULL;

-- Vista de estado actual del odontograma por paciente
CREATE VIEW vw_current_odontogram AS
SELECT DISTINCT ON (patient_id, tooth_number)
    patient_id,
    tooth_number,
    status,
    surfaces,
    notes,
    record_date,
    recorded_by
FROM odontogram_records
ORDER BY patient_id, tooth_number, record_date DESC, created_at DESC;

-- Vista de tratamientos por paciente
CREATE VIEW vw_patient_treatments AS
SELECT 
    cr.patient_id,
    p.first_name || ' ' || p.last_name as patient_name,
    cr.treatment_date,
    t.name as treatment_name,
    tc.name as category_name,
    cr.diagnosis,
    cr.treatment_performed,
    cr.cost,
    d.first_name || ' ' || d.last_name as dentist_name
FROM clinical_records cr
INNER JOIN patients p ON cr.patient_id = p.id
LEFT JOIN treatments t ON cr.treatment_id = t.id
LEFT JOIN treatment_categories tc ON t.category_id = tc.id
INNER JOIN users d ON cr.dentist_id = d.id
ORDER BY cr.treatment_date DESC;

-- ============================================
-- DATOS INICIALES (SEED DATA)
-- ============================================

-- Categorías de tratamientos comunes (se crearán automáticamente por tenant)
-- Estos son ejemplos que puedes usar en tu lógica de seeding en backend

-- Tratamientos dentales comunes por categoría:
-- 
-- Diagnóstico:
--   - Consulta general
--   - Radiografía panorámica
--   - Radiografía periapical
--
-- Prevención:
--   - Limpieza dental (profilaxis)
--   - Aplicación de flúor
--   - Sellantes dentales
--
-- Operatoria:
--   - Obturación (resina/amalgama)
--   - Reconstrucción dental
--
-- Endodoncia:
--   - Tratamiento de conducto
--   - Retratamiento de conducto
--
-- Periodoncia:
--   - Tratamiento periodontal
--   - Curetaje
--
-- Cirugía:
--   - Extracción simple
--   - Extracción compleja
--   - Extracción de cordales
--
-- Prótesis:
--   - Corona de porcelana
--   - Puente fijo
--   - Prótesis removible
--
-- Ortodoncia:
--   - Brackets metálicos
--   - Brackets estéticos
--   - Alineadores transparentes
--
-- Estética:
--   - Blanqueamiento dental
--   - Carillas dentales
--
-- Odontopediatría:
--   - Consulta pediátrica
--   - Aplicación de flúor infantil

-- ============================================
-- COMENTARIOS EN TABLAS Y COLUMNAS
-- ============================================

COMMENT ON TABLE tenants IS 'Consultorios dentales (clientes del sistema multi-tenant)';
COMMENT ON TABLE users IS 'Usuarios del sistema (admins, dentistas, asistentes)';
COMMENT ON TABLE patients IS 'Pacientes de los consultorios';
COMMENT ON TABLE appointments IS 'Citas agendadas';
COMMENT ON TABLE schedule_config IS 'Configuración de horarios de trabajo';
COMMENT ON TABLE schedule_exceptions IS 'Días especiales, vacaciones, bloqueos';
COMMENT ON TABLE treatments IS 'Catálogo de tratamientos disponibles';
COMMENT ON TABLE clinical_records IS 'Historial clínico y tratamientos realizados';
COMMENT ON TABLE odontogram_records IS 'Historial del estado de cada diente';
COMMENT ON TABLE payments IS 'Registro de pagos';
COMMENT ON TABLE notifications IS 'Notificaciones enviadas por email/SMS';
COMMENT ON TABLE audit_logs IS 'Registro de auditoría de todas las acciones';

-- ============================================
-- PERMISOS (Ajustar según tu configuración)
-- ============================================

-- Crear rol para la aplicación
-- CREATE ROLE dental_app_user WITH LOGIN PASSWORD 'your_secure_password';
-- GRANT CONNECT ON DATABASE dental_system TO dental_app_user;
-- GRANT USAGE ON SCHEMA public TO dental_app_user;
-- GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO dental_app_user;
-- GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO dental_app_user;

-- ============================================
-- FIN DEL SCRIPT
-- ============================================