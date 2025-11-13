-- ============================================
-- SCRIPT DE DATOS INICIALES - CORREGIDO DEFINITIVAMENTE
-- Sistema Odontológico Multi-Tenant - PERÚ
-- ============================================

-- Limpiar datos existentes
TRUNCATE TABLE audit_logs, notifications, payments, odontogram_records, 
             clinical_records, appointments, schedule_exceptions, schedule_config,
             treatments, treatment_categories, patients, users, 
             public_booking_settings, tenants RESTART IDENTITY CASCADE;

-- ============================================
-- 1. TENANTS
-- ============================================

INSERT INTO tenants (id, name, slug, email, phone, address, city, country, 
                     primary_color, timezone, language, dental_notation,
                     subscription_plan, status, subscription_starts_at,
                     max_users, max_patients, max_storage_mb,
                     enable_email_notifications, enable_sms_notifications,
                     smtp_from_email, created_at, updated_at)
VALUES 
('11111111-1111-1111-1111-111111111111', 'Clínica Dental San Isidro', 'dental-sanisidro', 'contacto@dentalsanisidro.pe', 
 '+51 1 421-5678', 'Av. Conquistadores 456, San Isidro', 'Lima', 'Perú', '#2196F3', 'America/Lima', 'es', 'fdi',
 'professional', 'active', CURRENT_TIMESTAMP, 10, 500, 2000, TRUE, TRUE, 'noreply@dentalsanisidro.pe', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

('22222222-2222-2222-2222-222222222222', 'Sonrisas Miraflores', 'sonrisas-miraflores', 'info@sonrisasmiraflores.pe', 
 '+51 1 445-9876', 'Av. Larco 789, Miraflores', 'Lima', 'Perú', '#4CAF50', 'America/Lima', 'es', 'fdi',
 'basic', 'trial', CURRENT_TIMESTAMP + INTERVAL '30 days', 3, 100, 500, TRUE, FALSE, 'noreply@sonrisasmiraflores.pe', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

('33333333-3333-3333-3333-333333333333', 'Centro Odontológico Los Olivos', 'dental-losolivos', 'contacto@dentallosolivos.pe', 
 '+51 1 528-3456', 'Av. Alfredo Mendiola 2100, Los Olivos', 'Lima', 'Perú', '#9C27B0', 'America/Lima', 'es', 'fdi',
 'enterprise', 'active', CURRENT_TIMESTAMP, 20, 1000, 5000, TRUE, TRUE, 'noreply@dentallosolivos.pe', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

-- ============================================
-- 2. USUARIOS
-- ============================================

INSERT INTO users (id, tenant_id, email, password_hash, first_name, last_name, phone, 
                   role, status, email_verified, professional_license, specialization, bio, created_at, updated_at)
VALUES 
-- TENANT 1
('aaaaaaaa-1111-1111-1111-111111111111', '11111111-1111-1111-1111-111111111111', 'admin@dentalsanisidro.pe', '$2a$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewY5GyYzpLaEJILy',
 'Carmen', 'Flores Mendoza', '+51 987 654 321', 'tenant_admin', 'active', TRUE, 'COP-12345', 'Administración Dental', NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

('aaaaaaaa-1111-1111-1111-111111111112', '11111111-1111-1111-1111-111111111111', 'dr.torres@dentalsanisidro.pe', '$2a$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewY5GyYzpLaEJILy',
 'Ricardo', 'Torres Vega', '+51 998 765 432', 'dentist', 'active', TRUE, 'COP-23456', 'Odontología General', 'Cirujano dentista con 12 años de experiencia', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

('aaaaaaaa-1111-1111-1111-111111111113', '11111111-1111-1111-1111-111111111111', 'dra.quispe@dentalsanisidro.pe', '$2a$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewY5GyYzpLaEJILy',
 'María', 'Quispe Huamán', '+51 987 123 456', 'dentist', 'active', TRUE, 'COP-34567', 'Endodoncia', 'Especialista en endodoncia', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

('aaaaaaaa-1111-1111-1111-111111111114', '11111111-1111-1111-1111-111111111111', 'lucia.rojas@dentalsanisidro.pe', '$2a$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewY5GyYzpLaEJILy',
 'Lucía', 'Rojas Pérez', '+51 976 543 210', 'assistant', 'active', TRUE, NULL, NULL, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

('aaaaaaaa-1111-1111-1111-111111111115', '11111111-1111-1111-1111-111111111111', 'jessica.silva@dentalsanisidro.pe', '$2a$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewY5GyYzpLaEJILy',
 'Jessica', 'Silva Ramírez', '+51 965 432 109', 'receptionist', 'active', TRUE, NULL, NULL, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

-- TENANT 2
('aaaaaaaa-2222-2222-2222-222222222221', '22222222-2222-2222-2222-222222222222', 'admin@sonrisasmiraflores.pe', '$2a$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewY5GyYzpLaEJILy',
 'Jorge', 'Paredes Castro', '+51 954 321 098', 'tenant_admin', 'active', TRUE, 'COP-45678', 'Odontología General', NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

-- TENANT 3
('aaaaaaaa-3333-3333-3333-333333333331', '33333333-3333-3333-3333-333333333333', 'admin@dentallosolivos.pe', '$2a$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewY5GyYzpLaEJILy',
 'Carlos', 'Medina Gonzáles', '+51 943 210 987', 'tenant_admin', 'active', TRUE, 'COP-56789', 'Ortodoncia', 'Especialista en ortodoncia', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

-- ============================================
-- 3. CATEGORÍAS DE TRATAMIENTOS
-- ============================================

INSERT INTO treatment_categories (id, tenant_id, name, description, color, created_at, updated_at)
VALUES 
-- TENANT 1
('bbbbbbbb-1111-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'Diagnóstico', 'Consultas y estudios', '#2196F3', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('bbbbbbbb-1111-0000-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'Prevención', 'Tratamientos preventivos', '#4CAF50', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('bbbbbbbb-1111-0000-0000-000000000003', '11111111-1111-1111-1111-111111111111', 'Operatoria', 'Restauraciones dentales', '#FF9800', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('bbbbbbbb-1111-0000-0000-000000000004', '11111111-1111-1111-1111-111111111111', 'Endodoncia', 'Tratamientos de conducto', '#F44336', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('bbbbbbbb-1111-0000-0000-000000000005', '11111111-1111-1111-1111-111111111111', 'Periodoncia', 'Tratamientos de encías', '#E91E63', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('bbbbbbbb-1111-0000-0000-000000000006', '11111111-1111-1111-1111-111111111111', 'Cirugía', 'Procedimientos quirúrgicos', '#9C27B0', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('bbbbbbbb-1111-0000-0000-000000000007', '11111111-1111-1111-1111-111111111111', 'Prótesis', 'Prótesis dentales', '#795548', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('bbbbbbbb-1111-0000-0000-000000000008', '11111111-1111-1111-1111-111111111111', 'Ortodoncia', 'Tratamientos ortodónticos', '#00BCD4', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('bbbbbbbb-1111-0000-0000-000000000009', '11111111-1111-1111-1111-111111111111', 'Estética', 'Odontología estética', '#FFEB3B', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('bbbbbbbb-1111-0000-0000-00000000000a', '11111111-1111-1111-1111-111111111111', 'Odontopediatría', 'Tratamientos infantiles', '#FF5722', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

-- TENANT 2
('bbbbbbbb-2222-0000-0000-000000000001', '22222222-2222-2222-2222-222222222222', 'Diagnóstico', 'Consultas', '#2196F3', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('bbbbbbbb-2222-0000-0000-000000000002', '22222222-2222-2222-2222-222222222222', 'Prevención', 'Preventivos', '#4CAF50', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('bbbbbbbb-2222-0000-0000-000000000003', '22222222-2222-2222-2222-222222222222', 'Operatoria', 'Restauraciones', '#FF9800', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('bbbbbbbb-2222-0000-0000-000000000004', '22222222-2222-2222-2222-222222222222', 'Estética', 'Estéticos', '#E91E63', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

-- TENANT 3
('bbbbbbbb-3333-0000-0000-000000000001', '33333333-3333-3333-3333-333333333333', 'Diagnóstico', 'Estudios', '#2196F3', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('bbbbbbbb-3333-0000-0000-000000000002', '33333333-3333-3333-3333-333333333333', 'Ortodoncia Fija', 'Brackets', '#9C27B0', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('bbbbbbbb-3333-0000-0000-000000000003', '33333333-3333-3333-3333-333333333333', 'Ortodoncia Invisible', 'Alineadores', '#00BCD4', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

-- ============================================
-- 4. TRATAMIENTOS
-- ============================================

INSERT INTO treatments (id, tenant_id, category_id, name, description, code, default_price, estimated_duration_minutes, is_active, created_at, updated_at)
VALUES 
-- TENANT 1 - Diagnóstico
('cccccccc-1111-0001-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-1111-0000-0000-000000000001', 'Consulta General', 'Revisión completa', 'DG001', 80.00, 30, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('cccccccc-1111-0001-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-1111-0000-0000-000000000001', 'Radiografía Panorámica', 'Radiografía completa', 'DG002', 120.00, 15, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

-- Prevención
('cccccccc-1111-0002-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-1111-0000-0000-000000000002', 'Limpieza Dental', 'Profilaxis completa', 'PR001', 150.00, 45, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('cccccccc-1111-0002-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-1111-0000-0000-000000000002', 'Aplicación de Flúor', 'Fluorización', 'PR002', 50.00, 15, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

-- Operatoria
('cccccccc-1111-0003-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-1111-0000-0000-000000000003', 'Resina Simple', 'Restauración simple', 'OP001', 180.00, 45, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('cccccccc-1111-0003-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-1111-0000-0000-000000000003', 'Resina Compleja', 'Restauración extensa', 'OP002', 250.00, 60, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

-- Endodoncia
('cccccccc-1111-0004-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-1111-0000-0000-000000000004', 'Endodoncia Anterior', 'Tratamiento conducto', 'EN001', 450.00, 90, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('cccccccc-1111-0004-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-1111-0000-0000-000000000004', 'Endodoncia Molar', 'Tratamiento conducto', 'EN002', 700.00, 150, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

-- Cirugía
('cccccccc-1111-0006-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-1111-0000-0000-000000000006', 'Extracción Simple', 'Extracción dental', 'CI001', 120.00, 30, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('cccccccc-1111-0006-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-1111-0000-0000-000000000006', 'Extracción Muela Juicio', 'Tercera molar', 'CI002', 450.00, 90, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

-- Prótesis
('cccccccc-1111-0007-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-1111-0000-0000-000000000007', 'Corona de Porcelana', 'Corona cerámica', 'PT001', 1200.00, 60, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

-- Ortodoncia
('cccccccc-1111-0008-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-1111-0000-0000-000000000008', 'Brackets Metálicos', 'Tratamiento completo', 'OR001', 4500.00, 60, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('cccccccc-1111-0008-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-1111-0000-0000-000000000008', 'Control Mensual', 'Revisión', 'OR002', 120.00, 30, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

-- Estética
('cccccccc-1111-0009-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-1111-0000-0000-000000000009', 'Blanqueamiento Dental', 'Blanqueamiento LED', 'ES001', 600.00, 90, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

-- Odontopediatría
('cccccccc-1111-000a-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-1111-0000-0000-00000000000a', 'Consulta Pediátrica', 'Revisión infantil', 'PED001', 60.00, 30, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

-- TENANT 2
('cccccccc-2222-0001-0000-000000000001', '22222222-2222-2222-2222-222222222222', 'bbbbbbbb-2222-0000-0000-000000000001', 'Consulta General', 'Revisión', 'SM001', 70.00, 30, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('cccccccc-2222-0002-0000-000000000001', '22222222-2222-2222-2222-222222222222', 'bbbbbbbb-2222-0000-0000-000000000002', 'Limpieza Dental', 'Profilaxis', 'SM002', 130.00, 45, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

-- TENANT 3
('cccccccc-3333-0001-0000-000000000001', '33333333-3333-3333-3333-333333333333', 'bbbbbbbb-3333-0000-0000-000000000001', 'Estudio Ortodóntico', 'Estudio completo', 'ORT001', 350.00, 90, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('cccccccc-3333-0002-0000-000000000001', '33333333-3333-3333-3333-333333333333', 'bbbbbbbb-3333-0000-0000-000000000002', 'Brackets Metálicos', 'Tratamiento completo', 'ORT002', 5000.00, 60, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

-- ============================================
-- 5. PACIENTES
-- ============================================

INSERT INTO patients (id, tenant_id, first_name, last_name, document_type, document_number, date_of_birth, gender, 
                      email, phone, address, city, blood_type, is_active, created_by, created_at, updated_at)
VALUES 
('dddddddd-1111-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'Juan Carlos', 'Rodríguez Pérez', 'DNI', '45678912', '1985-03-15', 'Masculino', 
 'jcrodriguez@gmail.com', '+51 987 654 321', 'Av. Javier Prado 2458, San Isidro', 'Lima', 'O+', TRUE, 'aaaaaaaa-1111-1111-1111-111111111111', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

('dddddddd-1111-0000-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'Ana María', 'Gonzáles Torres', 'DNI', '47123456', '1992-07-22', 'Femenino', 
 'anagonzales@hotmail.com', '+51 976 543 210', 'Calle Las Begonias 345, San Isidro', 'Lima', 'A+', TRUE, 'aaaaaaaa-1111-1111-1111-111111111115', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

('dddddddd-1111-0000-0000-000000000003', '11111111-1111-1111-1111-111111111111', 'Luis Alberto', 'Vargas Huamán', 'DNI', '42567890', '1978-11-10', 'Masculino', 
 'lvargas@outlook.com', '+51 965 432 109', 'Av. Conquistadores 890, San Isidro', 'Lima', 'B+', TRUE, 'aaaaaaaa-1111-1111-1111-111111111115', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

('dddddddd-2222-0000-0000-000000000001', '22222222-2222-2222-2222-222222222222', 'Diego', 'Morales Campos', 'DNI', '48765432', '1990-05-20', 'Masculino', 
 'dmorales@gmail.com', '+51 932 210 876', 'Av. Larco 456, Miraflores', 'Lima', 'O+', TRUE, 'aaaaaaaa-2222-2222-2222-222222222221', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

('dddddddd-3333-0000-0000-000000000001', '33333333-3333-3333-3333-333333333333', 'Isabella', 'Córdova Núñez', 'DNI', '75432109', '2008-03-10', 'Femenino', 
 'isabelcordova@gmail.com', '+51 910 876 543', 'Av. Alfredo Mendiola 3456, Los Olivos', 'Lima', 'A+', TRUE, 'aaaaaaaa-3333-3333-3333-333333333331', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

-- ============================================
-- 6. HORARIOS
-- ============================================

INSERT INTO schedule_config (id, tenant_id, user_id, day_of_week, is_working_day, 
                              morning_start_time, morning_end_time, afternoon_start_time, afternoon_end_time, 
                              appointment_duration, is_active, created_at, updated_at)
VALUES 
-- TENANT 1: Lunes a Sábado
('eeeeeeee-1111-0001-0000-000000000001', '11111111-1111-1111-1111-111111111111', NULL, 1, TRUE, '09:00', '13:00', '15:00', '20:00', 30, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('eeeeeeee-1111-0001-0000-000000000002', '11111111-1111-1111-1111-111111111111', NULL, 2, TRUE, '09:00', '13:00', '15:00', '20:00', 30, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('eeeeeeee-1111-0001-0000-000000000003', '11111111-1111-1111-1111-111111111111', NULL, 3, TRUE, '09:00', '13:00', '15:00', '20:00', 30, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('eeeeeeee-1111-0001-0000-000000000004', '11111111-1111-1111-1111-111111111111', NULL, 4, TRUE, '09:00', '13:00', '15:00', '20:00', 30, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('eeeeeeee-1111-0001-0000-000000000005', '11111111-1111-1111-1111-111111111111', NULL, 5, TRUE, '09:00', '13:00', '15:00', '20:00', 30, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('eeeeeeee-1111-0001-0000-000000000006', '11111111-1111-1111-1111-111111111111', NULL, 6, TRUE, '09:00', '14:00', NULL, NULL, 30, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('eeeeeeee-1111-0001-0000-000000000007', '11111111-1111-1111-1111-111111111111', NULL, 0, FALSE, NULL, NULL, NULL, NULL, 30, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

-- TENANT 2
('eeeeeeee-2222-0001-0000-000000000001', '22222222-2222-2222-2222-222222222222', NULL, 1, TRUE, '10:00', '14:00', '16:00', '21:00', 30, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('eeeeeeee-2222-0001-0000-000000000002', '22222222-2222-2222-2222-222222222222', NULL, 2, TRUE, '10:00', '14:00', '16:00', '21:00', 30, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('eeeeeeee-2222-0001-0000-000000000003', '22222222-2222-2222-2222-222222222222', NULL, 3, TRUE, '10:00', '14:00', '16:00', '21:00', 30, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

-- TENANT 3
('eeeeeeee-3333-0001-0000-000000000001', '33333333-3333-3333-3333-333333333333', NULL, 1, TRUE, '09:00', '13:00', '15:00', '20:00', 60, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('eeeeeeee-3333-0001-0000-000000000002', '33333333-3333-3333-3333-333333333333', NULL, 2, TRUE, '09:00', '13:00', '15:00', '20:00', 60, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

-- ============================================
-- 7. CITAS
-- ============================================

INSERT INTO appointments (id, tenant_id, patient_id, dentist_id, appointment_date, start_time, end_time, 
                          duration_minutes, reason, status, notes, created_by, created_at, updated_at)
VALUES 
('ffffffff-1111-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'dddddddd-1111-0000-0000-000000000001', 'aaaaaaaa-1111-1111-1111-111111111112', 
 CURRENT_DATE, '09:00', '09:30', 30, 'Revisión general', 'scheduled', 'Primera visita', 
 'aaaaaaaa-1111-1111-1111-111111111115', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

('ffffffff-1111-0000-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'dddddddd-1111-0000-0000-000000000002', 'aaaaaaaa-1111-1111-1111-111111111113', 
 CURRENT_DATE, '10:00', '11:30', 90, 'Endodoncia', 'confirmed', 'Confirmado', 
 'aaaaaaaa-1111-1111-1111-111111111115', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

('ffffffff-1111-0000-0000-000000000003', '11111111-1111-1111-1111-111111111111', 'dddddddd-1111-0000-0000-000000000001', 'aaaaaaaa-1111-1111-1111-111111111112', 
 CURRENT_DATE - 7, '10:00', '10:45', 45, 'Limpieza dental', 'completed', 'Exitoso', 
 'aaaaaaaa-1111-1111-1111-111111111115', CURRENT_TIMESTAMP - INTERVAL '7 days', CURRENT_TIMESTAMP - INTERVAL '7 days');

-- ============================================
-- 8. REGISTROS CLÍNICOS
-- ============================================

INSERT INTO clinical_records (id, tenant_id, patient_id, appointment_id, dentist_id, treatment_id,
                               treatment_date, diagnosis, treatment_performed, observations, teeth_treated, cost,
                               created_at, updated_at)
VALUES 
('aaaaaaaa-aaaa-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'dddddddd-1111-0000-0000-000000000001', 
 'ffffffff-1111-0000-0000-000000000003', 'aaaaaaaa-1111-1111-1111-111111111112', 'cccccccc-1111-0002-0000-000000000001',
 CURRENT_DATE - 7, 'Higiene oral regular', 
 'Profilaxis completa realizada.', 'Control en 6 meses.', '[]'::jsonb, 150.00, 
 CURRENT_TIMESTAMP - INTERVAL '7 days', CURRENT_TIMESTAMP - INTERVAL '7 days');

-- ============================================
-- 9. ODONTOGRAMA
-- ============================================

INSERT INTO odontogram_records (id, tenant_id, patient_id, clinical_record_id, tooth_number, status, 
                                 surfaces, notes, record_date, recorded_by, created_at)
VALUES 
('bbbbbbbb-aaaa-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'dddddddd-1111-0000-0000-000000000001', NULL, 18, 'missing', NULL, 'Extraído', CURRENT_DATE - 7, 'aaaaaaaa-1111-1111-1111-111111111112', CURRENT_TIMESTAMP - INTERVAL '7 days'),
('bbbbbbbb-aaaa-0000-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'dddddddd-1111-0000-0000-000000000001', NULL, 16, 'filled', '{"oclusal": true}'::jsonb, 'Resina', CURRENT_DATE - 7, 'aaaaaaaa-1111-1111-1111-111111111112', CURRENT_TIMESTAMP - INTERVAL '7 days'),
('bbbbbbbb-aaaa-0000-0000-000000000003', '11111111-1111-1111-1111-111111111111', 'dddddddd-1111-0000-0000-000000000001', NULL, 24, 'cavity', '{"oclusal": true}'::jsonb, 'Caries', CURRENT_DATE - 7, 'aaaaaaaa-1111-1111-1111-111111111112', CURRENT_TIMESTAMP - INTERVAL '7 days');

-- ============================================
-- 10. PAGOS
-- ============================================

INSERT INTO payments (id, tenant_id, patient_id, appointment_id, clinical_record_id, amount, payment_method, 
                      payment_date, status, notes, created_by, created_at, updated_at)
VALUES 
('cccccccc-aaaa-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'dddddddd-1111-0000-0000-000000000001', 
 'ffffffff-1111-0000-0000-000000000003', 'aaaaaaaa-aaaa-0000-0000-000000000001', 
 150.00, 'efectivo', CURRENT_DATE - 7, 'paid', 'Pago limpieza', 
 'aaaaaaaa-1111-1111-1111-111111111115', CURRENT_TIMESTAMP - INTERVAL '7 days', CURRENT_TIMESTAMP - INTERVAL '7 days');

-- ============================================
-- 11. CONFIGURACIÓN RESERVAS PÚBLICAS
-- ============================================

INSERT INTO public_booking_settings (id, tenant_id, is_enabled, public_url_slug, 
                                      allow_same_day_booking, min_advance_hours, max_advance_days,
                                      welcome_message, require_email, require_phone, require_reason, auto_confirm,
                                      created_at, updated_at)
VALUES 
('dddddddd-aaaa-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', TRUE, 'dental-sanisidro-booking',
 FALSE, 4, 30, '¡Bienvenido a Clínica Dental San Isidro!', TRUE, TRUE, TRUE, FALSE,
 CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

('dddddddd-aaaa-0000-0000-000000000002', '22222222-2222-2222-2222-222222222222', TRUE, 'sonrisas-booking',
 TRUE, 2, 15, 'Bienvenido a Sonrisas Miraflores', TRUE, TRUE, FALSE, TRUE,
 CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),

('dddddddd-aaaa-0000-0000-000000000003', '33333333-3333-3333-3333-333333333333', TRUE, 'losolivos-booking',
 FALSE, 24, 60, 'Centro Odontológico Los Olivos', TRUE, TRUE, TRUE, FALSE,
 CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

-- ============================================
-- VERIFICACIÓN FINAL
-- ============================================

SELECT '✅ DATOS CARGADOS EXITOSAMENTE 🇵🇪' as estado;

SELECT 
    'Tenants' as tabla, COUNT(*) as total FROM tenants
UNION ALL SELECT 'Usuarios', COUNT(*) FROM users
UNION ALL SELECT 'Pacientes', COUNT(*) FROM patients
UNION ALL SELECT 'Categorías', COUNT(*) FROM treatment_categories
UNION ALL SELECT 'Tratamientos', COUNT(*) FROM treatments
UNION ALL SELECT 'Horarios', COUNT(*) FROM schedule_config
UNION ALL SELECT 'Citas', COUNT(*) FROM appointments
UNION ALL SELECT 'Registros Clínicos', COUNT(*) FROM clinical_records
UNION ALL SELECT 'Odontograma', COUNT(*) FROM odontogram_records
UNION ALL SELECT 'Pagos', COUNT(*) FROM payments
UNION ALL SELECT 'Config. Reservas', COUNT(*) FROM public_booking_settings;