-- ============================================
-- FUNCIONES Y PROCEDURES PARA SISTEMA ODONTOLÓGICO
-- Sistema de Agendamiento Odontológico Multi-Tenant
-- ============================================

-- ============================================
-- 1. FUNCIONES DE UTILIDAD GENERAL
-- ============================================

-- Función para generar slug único
CREATE OR REPLACE FUNCTION generate_unique_slug(base_slug VARCHAR)
RETURNS VARCHAR AS $$
DECLARE
    new_slug VARCHAR;
    counter INTEGER := 1;
BEGIN
    new_slug := base_slug;
    
    WHILE EXISTS (SELECT 1 FROM tenants WHERE slug = new_slug) LOOP
        new_slug := base_slug || '-' || counter;
        counter := counter + 1;
    END LOOP;
    
    RETURN new_slug;
END;
$$ LANGUAGE plpgsql;

-- Función para validar email
CREATE OR REPLACE FUNCTION is_valid_email(email_address VARCHAR)
RETURNS BOOLEAN AS $$
BEGIN
    RETURN email_address ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}$';
END;
$$ LANGUAGE plpgsql;

-- Función para calcular edad
CREATE OR REPLACE FUNCTION calculate_age(birth_date DATE)
RETURNS INTEGER AS $$
BEGIN
    RETURN DATE_PART('year', AGE(birth_date));
END;
$$ LANGUAGE plpgsql;

-- Función para validar rango de fechas
CREATE OR REPLACE FUNCTION is_date_in_range(check_date DATE, start_date DATE, end_date DATE)
RETURNS BOOLEAN AS $$
BEGIN
    RETURN check_date >= start_date AND check_date <= end_date;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- 2. FUNCIONES PARA MANEJO DE TENANTS
-- ============================================

-- Verificar si un tenant está activo
CREATE OR REPLACE FUNCTION is_tenant_active(tenant_uuid UUID)
RETURNS BOOLEAN AS $$
DECLARE
    tenant_status_value tenant_status;
BEGIN
    SELECT status INTO tenant_status_value
    FROM tenants
    WHERE id = tenant_uuid AND deleted_at IS NULL;
    
    RETURN tenant_status_value = 'active';
END;
$$ LANGUAGE plpgsql;

-- Verificar límites del tenant
CREATE OR REPLACE FUNCTION check_tenant_limit(
    tenant_uuid UUID,
    limit_type VARCHAR -- 'users', 'patients', 'storage'
)
RETURNS BOOLEAN AS $$
DECLARE
    current_count INTEGER;
    max_limit INTEGER;
BEGIN
    CASE limit_type
        WHEN 'users' THEN
            SELECT COUNT(*), t.max_users INTO current_count, max_limit
            FROM users u
            INNER JOIN tenants t ON u.tenant_id = t.id
            WHERE u.tenant_id = tenant_uuid AND u.deleted_at IS NULL
            GROUP BY t.max_users;
            
        WHEN 'patients' THEN
            SELECT COUNT(*), t.max_patients INTO current_count, max_limit
            FROM patients p
            INNER JOIN tenants t ON p.tenant_id = t.id
            WHERE p.tenant_id = tenant_uuid AND p.deleted_at IS NULL
            GROUP BY t.max_patients;
            
        ELSE
            RETURN TRUE;
    END CASE;
    
    RETURN COALESCE(current_count, 0) < max_limit;
END;
$$ LANGUAGE plpgsql;

-- Obtener configuración del tenant
CREATE OR REPLACE FUNCTION get_tenant_config(tenant_uuid UUID)
RETURNS TABLE(
    tenant_name VARCHAR,
    timezone VARCHAR,
    language VARCHAR,
    dental_notation dental_notation,
    primary_color VARCHAR
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        t.name,
        t.timezone,
        t.language,
        t.dental_notation,
        t.primary_color
    FROM tenants t
    WHERE t.id = tenant_uuid AND t.deleted_at IS NULL;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- 3. FUNCIONES PARA GESTIÓN DE USUARIOS
-- ============================================

-- Verificar credenciales de usuario
CREATE OR REPLACE FUNCTION verify_user_credentials(
    user_email VARCHAR,
    tenant_uuid UUID
)
RETURNS TABLE(
    user_id UUID,
    password_hash VARCHAR,
    role user_role,
    status user_status,
    tenant_id UUID,
    tenant_status tenant_status
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        u.id,
        u.password_hash,
        u.role,
        u.status,
        u.tenant_id,
        t.status
    FROM users u
    INNER JOIN tenants t ON u.tenant_id = t.id
    WHERE u.email = user_email 
        AND u.tenant_id = tenant_uuid
        AND u.deleted_at IS NULL
        AND t.deleted_at IS NULL;
END;
$$ LANGUAGE plpgsql;

-- Registrar intento de login fallido
CREATE OR REPLACE FUNCTION record_failed_login(user_uuid UUID)
RETURNS VOID AS $$
DECLARE
    failed_attempts INTEGER;
BEGIN
    UPDATE users 
    SET failed_login_attempts = failed_login_attempts + 1
    WHERE id = user_uuid;
    
    SELECT failed_login_attempts INTO failed_attempts
    FROM users
    WHERE id = user_uuid;
    
    -- Bloquear usuario después de 5 intentos fallidos
    IF failed_attempts >= 5 THEN
        UPDATE users
        SET locked_until = CURRENT_TIMESTAMP + INTERVAL '30 minutes'
        WHERE id = user_uuid;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- Resetear intentos de login
CREATE OR REPLACE FUNCTION reset_login_attempts(user_uuid UUID)
RETURNS VOID AS $$
BEGIN
    UPDATE users 
    SET failed_login_attempts = 0,
        locked_until = NULL,
        last_login_at = CURRENT_TIMESTAMP
    WHERE id = user_uuid;
END;
$$ LANGUAGE plpgsql;

-- Verificar si usuario está bloqueado
CREATE OR REPLACE FUNCTION is_user_locked(user_uuid UUID)
RETURNS BOOLEAN AS $$
DECLARE
    lock_time TIMESTAMP;
BEGIN
    SELECT locked_until INTO lock_time
    FROM users
    WHERE id = user_uuid;
    
    RETURN lock_time IS NOT NULL AND lock_time > CURRENT_TIMESTAMP;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- 4. FUNCIONES PARA GESTIÓN DE PACIENTES
-- ============================================

-- Buscar pacientes por criterios
CREATE OR REPLACE FUNCTION search_patients(
    tenant_uuid UUID,
    search_term VARCHAR DEFAULT NULL,
    include_inactive BOOLEAN DEFAULT FALSE
)
RETURNS TABLE(
    patient_id UUID,
    full_name VARCHAR,
    document_number VARCHAR,
    phone VARCHAR,
    email VARCHAR,
    age INTEGER,
    is_active BOOLEAN
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        p.id,
        p.first_name || ' ' || p.last_name,
        p.document_number,
        p.phone,
        p.email,
        DATE_PART('year', AGE(p.date_of_birth))::INTEGER,
        p.is_active
    FROM patients p
    WHERE p.tenant_id = tenant_uuid
        AND p.deleted_at IS NULL
        AND (include_inactive OR p.is_active = TRUE)
        AND (
            search_term IS NULL OR
            p.first_name ILIKE '%' || search_term || '%' OR
            p.last_name ILIKE '%' || search_term || '%' OR
            p.document_number ILIKE '%' || search_term || '%' OR
            p.phone ILIKE '%' || search_term || '%' OR
            p.email ILIKE '%' || search_term || '%'
        )
    ORDER BY p.last_name, p.first_name;
END;
$$ LANGUAGE plpgsql;

-- Obtener historial completo del paciente
CREATE OR REPLACE FUNCTION get_patient_history(patient_uuid UUID)
RETURNS TABLE(
    record_type VARCHAR,
    record_date DATE,
    description TEXT,
    cost DECIMAL,
    dentist_name VARCHAR
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        'Tratamiento'::VARCHAR as record_type,
        cr.treatment_date,
        COALESCE(t.name, cr.treatment_performed),
        cr.cost,
        u.first_name || ' ' || u.last_name
    FROM clinical_records cr
    LEFT JOIN treatments t ON cr.treatment_id = t.id
    INNER JOIN users u ON cr.dentist_id = u.id
    WHERE cr.patient_id = patient_uuid
    
    UNION ALL
    
    SELECT 
        'Cita'::VARCHAR,
        a.appointment_date,
        a.reason,
        NULL,
        u.first_name || ' ' || u.last_name
    FROM appointments a
    INNER JOIN users u ON a.dentist_id = u.id
    WHERE a.patient_id = patient_uuid
        AND a.deleted_at IS NULL
    
    ORDER BY record_date DESC;
END;
$$ LANGUAGE plpgsql;

-- Verificar si paciente tiene citas pendientes
CREATE OR REPLACE FUNCTION has_pending_appointments(patient_uuid UUID)
RETURNS BOOLEAN AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 
        FROM appointments 
        WHERE patient_id = patient_uuid 
            AND appointment_date >= CURRENT_DATE
            AND status IN ('scheduled', 'confirmed')
            AND deleted_at IS NULL
    );
END;
$$ LANGUAGE plpgsql;

-- Obtener próxima cita del paciente
CREATE OR REPLACE FUNCTION get_next_appointment(patient_uuid UUID)
RETURNS TABLE(
    appointment_id UUID,
    appointment_date DATE,
    start_time TIME,
    dentist_name VARCHAR,
    reason TEXT,
    status appointment_status
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        a.id,
        a.appointment_date,
        a.start_time,
        u.first_name || ' ' || u.last_name,
        a.reason,
        a.status
    FROM appointments a
    INNER JOIN users u ON a.dentist_id = u.id
    WHERE a.patient_id = patient_uuid
        AND a.appointment_date >= CURRENT_DATE
        AND a.status IN ('scheduled', 'confirmed')
        AND a.deleted_at IS NULL
    ORDER BY a.appointment_date, a.start_time
    LIMIT 1;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- 5. FUNCIONES PARA GESTIÓN DE AGENDA
-- ============================================

-- Verificar disponibilidad de horario
CREATE OR REPLACE FUNCTION is_time_slot_available(
    tenant_uuid UUID,
    dentist_uuid UUID,
    appointment_date DATE,
    start_time TIME,
    end_time TIME,
    exclude_appointment_id UUID DEFAULT NULL
)
RETURNS BOOLEAN AS $$
BEGIN
    RETURN NOT EXISTS (
        SELECT 1 
        FROM appointments
        WHERE tenant_id = tenant_uuid
            AND dentist_id = dentist_uuid
            AND appointment_date = appointment_date
            AND status NOT IN ('cancelled', 'no_show')
            AND deleted_at IS NULL
            AND (exclude_appointment_id IS NULL OR id != exclude_appointment_id)
            AND (start_time, end_time) OVERLAPS (start_time, end_time)
    );
END;
$$ LANGUAGE plpgsql;

-- Obtener horarios disponibles para un día
CREATE OR REPLACE FUNCTION get_available_time_slots(
    tenant_uuid UUID,
    dentist_uuid UUID,
    appointment_date DATE,
    duration_minutes INTEGER DEFAULT 30
)
RETURNS TABLE(
    start_time TIME,
    end_time TIME
) AS $$
DECLARE
    day_of_week_num INTEGER;
    morning_start TIME;
    morning_end TIME;
    afternoon_start TIME;
    afternoon_end TIME;
    slot_start TIME;
    slot_end TIME;
    is_working BOOLEAN;
    is_exception BOOLEAN;
    exception_available BOOLEAN;
BEGIN
    -- Obtener día de la semana (0=domingo, 6=sábado)
    day_of_week_num := EXTRACT(DOW FROM appointment_date);
    
    -- Verificar si hay excepción para este día
    SELECT 
        TRUE, 
        se.is_available 
    INTO 
        is_exception, 
        exception_available
    FROM schedule_exceptions se
    WHERE se.tenant_id = tenant_uuid
        AND (se.user_id = dentist_uuid OR se.user_id IS NULL)
        AND se.exception_date = appointment_date
    LIMIT 1;
    
    -- Si hay excepción y no está disponible, no retornar slots
    IF is_exception AND NOT exception_available THEN
        RETURN;
    END IF;
    
    -- Obtener configuración de horario
    SELECT 
        sc.is_working_day,
        sc.morning_start_time,
        sc.morning_end_time,
        sc.afternoon_start_time,
        sc.afternoon_end_time
    INTO 
        is_working,
        morning_start,
        morning_end,
        afternoon_start,
        afternoon_end
    FROM schedule_config sc
    WHERE sc.tenant_id = tenant_uuid
        AND (sc.user_id = dentist_uuid OR sc.user_id IS NULL)
        AND sc.day_of_week = day_of_week_num
        AND sc.is_active = TRUE
    ORDER BY sc.user_id NULLS LAST
    LIMIT 1;
    
    -- Si no es día laboral, no retornar slots
    IF NOT COALESCE(is_working, FALSE) THEN
        RETURN;
    END IF;
    
    -- Generar slots para la mañana
    IF morning_start IS NOT NULL AND morning_end IS NOT NULL THEN
        slot_start := morning_start;
        WHILE slot_start < morning_end LOOP
            slot_end := slot_start + (duration_minutes || ' minutes')::INTERVAL;
            IF slot_end <= morning_end THEN
                -- Verificar si el slot está disponible
                IF is_time_slot_available(tenant_uuid, dentist_uuid, appointment_date, slot_start, slot_end) THEN
                    RETURN QUERY SELECT slot_start, slot_end;
                END IF;
            END IF;
            slot_start := slot_end;
        END LOOP;
    END IF;
    
    -- Generar slots para la tarde
    IF afternoon_start IS NOT NULL AND afternoon_end IS NOT NULL THEN
        slot_start := afternoon_start;
        WHILE slot_start < afternoon_end LOOP
            slot_end := slot_start + (duration_minutes || ' minutes')::INTERVAL;
            IF slot_end <= afternoon_end THEN
                -- Verificar si el slot está disponible
                IF is_time_slot_available(tenant_uuid, dentist_uuid, appointment_date, slot_start, slot_end) THEN
                    RETURN QUERY SELECT slot_start, slot_end;
                END IF;
            END IF;
            slot_start := slot_end;
        END LOOP;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- Obtener agenda del día para un dentista
CREATE OR REPLACE FUNCTION get_daily_schedule(
    dentist_uuid UUID,
    schedule_date DATE
)
RETURNS TABLE(
    appointment_id UUID,
    start_time TIME,
    end_time TIME,
    patient_name VARCHAR,
    patient_phone VARCHAR,
    reason TEXT,
    status appointment_status,
    notes TEXT
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        a.id,
        a.start_time,
        a.end_time,
        p.first_name || ' ' || p.last_name,
        p.phone,
        a.reason,
        a.status,
        a.notes
    FROM appointments a
    INNER JOIN patients p ON a.patient_id = p.id
    WHERE a.dentist_id = dentist_uuid
        AND a.appointment_date = schedule_date
        AND a.deleted_at IS NULL
    ORDER BY a.start_time;
END;
$$ LANGUAGE plpgsql;

-- Obtener citas pendientes de confirmación
CREATE OR REPLACE FUNCTION get_unconfirmed_appointments(
    tenant_uuid UUID,
    days_ahead INTEGER DEFAULT 7
)
RETURNS TABLE(
    appointment_id UUID,
    appointment_date DATE,
    start_time TIME,
    patient_name VARCHAR,
    patient_email VARCHAR,
    patient_phone VARCHAR,
    dentist_name VARCHAR
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        a.id,
        a.appointment_date,
        a.start_time,
        p.first_name || ' ' || p.last_name,
        p.email,
        p.phone,
        u.first_name || ' ' || u.last_name
    FROM appointments a
    INNER JOIN patients p ON a.patient_id = p.id
    INNER JOIN users u ON a.dentist_id = u.id
    WHERE a.tenant_id = tenant_uuid
        AND a.status = 'scheduled'
        AND a.appointment_date BETWEEN CURRENT_DATE AND CURRENT_DATE + days_ahead
        AND a.deleted_at IS NULL
    ORDER BY a.appointment_date, a.start_time;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- 6. FUNCIONES PARA ODONTOGRAMA
-- ============================================

-- Obtener estado actual del odontograma
CREATE OR REPLACE FUNCTION get_current_odontogram(patient_uuid UUID)
RETURNS TABLE(
    tooth_number INTEGER,
    status tooth_status,
    surfaces JSONB,
    notes TEXT,
    last_update DATE,
    updated_by_name VARCHAR
) AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT ON (o.tooth_number)
        o.tooth_number,
        o.status,
        o.surfaces,
        o.notes,
        o.record_date,
        u.first_name || ' ' || u.last_name
    FROM odontogram_records o
    INNER JOIN users u ON o.recorded_by = u.id
    WHERE o.patient_id = patient_uuid
    ORDER BY o.tooth_number, o.record_date DESC, o.created_at DESC;
END;
$$ LANGUAGE plpgsql;

-- Obtener historial de un diente específico
CREATE OR REPLACE FUNCTION get_tooth_history(
    patient_uuid UUID,
    tooth_num INTEGER
)
RETURNS TABLE(
    record_date DATE,
    status tooth_status,
    surfaces JSONB,
    notes TEXT,
    recorded_by_name VARCHAR,
    clinical_record_id UUID
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        o.record_date,
        o.status,
        o.surfaces,
        o.notes,
        u.first_name || ' ' || u.last_name,
        o.clinical_record_id
    FROM odontogram_records o
    INNER JOIN users u ON o.recorded_by = u.id
    WHERE o.patient_id = patient_uuid
        AND o.tooth_number = tooth_num
    ORDER BY o.record_date DESC, o.created_at DESC;
END;
$$ LANGUAGE plpgsql;

-- Contar dientes por estado
CREATE OR REPLACE FUNCTION count_teeth_by_status(patient_uuid UUID)
RETURNS TABLE(
    status tooth_status,
    count BIGINT
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        o.status,
        COUNT(*)
    FROM (
        SELECT DISTINCT ON (tooth_number) 
            tooth_number,
            status
        FROM odontogram_records
        WHERE patient_id = patient_uuid
        ORDER BY tooth_number, record_date DESC, created_at DESC
    ) o
    GROUP BY o.status
    ORDER BY o.status;
END;
$$ LANGUAGE plpgsql;

-- Obtener dientes que requieren tratamiento
CREATE OR REPLACE FUNCTION get_teeth_requiring_treatment(patient_uuid UUID)
RETURNS TABLE(
    tooth_number INTEGER,
    status tooth_status,
    notes TEXT,
    days_since_detection INTEGER
) AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT ON (o.tooth_number)
        o.tooth_number,
        o.status,
        o.notes,
        (CURRENT_DATE - o.record_date)::INTEGER
    FROM odontogram_records o
    WHERE o.patient_id = patient_uuid
        AND o.status IN ('cavity', 'fractured', 'to_extract', 'in_treatment')
    ORDER BY o.tooth_number, o.record_date DESC;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- 7. FUNCIONES PARA TRATAMIENTOS
-- ============================================

-- Obtener tratamientos realizados en un período
CREATE OR REPLACE FUNCTION get_treatments_by_period(
    tenant_uuid UUID,
    start_date DATE,
    end_date DATE,
    dentist_uuid UUID DEFAULT NULL,
    patient_uuid UUID DEFAULT NULL
)
RETURNS TABLE(
    treatment_date DATE,
    patient_name VARCHAR,
    treatment_name VARCHAR,
    dentist_name VARCHAR,
    cost DECIMAL,
    teeth_treated JSONB
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        cr.treatment_date,
        p.first_name || ' ' || p.last_name,
        COALESCE(t.name, cr.treatment_performed),
        d.first_name || ' ' || d.last_name,
        cr.cost,
        cr.teeth_treated
    FROM clinical_records cr
    INNER JOIN patients p ON cr.patient_id = p.id
    INNER JOIN users d ON cr.dentist_id = d.id
    LEFT JOIN treatments t ON cr.treatment_id = t.id
    WHERE cr.tenant_id = tenant_uuid
        AND cr.treatment_date BETWEEN start_date AND end_date
        AND (dentist_uuid IS NULL OR cr.dentist_id = dentist_uuid)
        AND (patient_uuid IS NULL OR cr.patient_id = patient_uuid)
    ORDER BY cr.treatment_date DESC;
END;
$$ LANGUAGE plpgsql;

-- Obtener tratamientos más comunes
CREATE OR REPLACE FUNCTION get_most_common_treatments(
    tenant_uuid UUID,
    limit_count INTEGER DEFAULT 10
)
RETURNS TABLE(
    treatment_name VARCHAR,
    times_performed BIGINT,
    total_revenue DECIMAL,
    average_cost DECIMAL
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        COALESCE(t.name, cr.treatment_performed),
        COUNT(*),
        SUM(cr.cost),
        AVG(cr.cost)
    FROM clinical_records cr
    LEFT JOIN treatments t ON cr.treatment_id = t.id
    WHERE cr.tenant_id = tenant_uuid
    GROUP BY COALESCE(t.name, cr.treatment_performed)
    ORDER BY COUNT(*) DESC
    LIMIT limit_count;
END;
$$ LANGUAGE plpgsql;

-- Calcular ingresos por período
CREATE OR REPLACE FUNCTION calculate_revenue_by_period(
    tenant_uuid UUID,
    start_date DATE,
    end_date DATE,
    group_by_period VARCHAR DEFAULT 'day' -- 'day', 'week', 'month'
)
RETURNS TABLE(
    period TEXT,
    total_revenue DECIMAL,
    total_treatments BIGINT,
    total_patients BIGINT
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        CASE 
            WHEN group_by_period = 'day' THEN TO_CHAR(cr.treatment_date, 'YYYY-MM-DD')
            WHEN group_by_period = 'week' THEN TO_CHAR(cr.treatment_date, 'IYYY-IW')
            WHEN group_by_period = 'month' THEN TO_CHAR(cr.treatment_date, 'YYYY-MM')
            ELSE TO_CHAR(cr.treatment_date, 'YYYY-MM-DD')
        END,
        SUM(cr.cost),
        COUNT(*),
        COUNT(DISTINCT cr.patient_id)
    FROM clinical_records cr
    WHERE cr.tenant_id = tenant_uuid
        AND cr.treatment_date BETWEEN start_date AND end_date
    GROUP BY 
        CASE 
            WHEN group_by_period = 'day' THEN TO_CHAR(cr.treatment_date, 'YYYY-MM-DD')
            WHEN group_by_period = 'week' THEN TO_CHAR(cr.treatment_date, 'IYYY-IW')
            WHEN group_by_period = 'month' THEN TO_CHAR(cr.treatment_date, 'YYYY-MM')
            ELSE TO_CHAR(cr.treatment_date, 'YYYY-MM-DD')
        END
    ORDER BY period;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- 8. FUNCIONES PARA PAGOS
-- ============================================

-- Obtener balance de pagos del paciente
CREATE OR REPLACE FUNCTION get_patient_payment_balance(patient_uuid UUID)
RETURNS TABLE(
    total_treatments DECIMAL,
    total_paid DECIMAL,
    balance DECIMAL,
    pending_payments BIGINT
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        COALESCE(SUM(cr.cost), 0),
        COALESCE(SUM(CASE WHEN p.status = 'paid' THEN p.amount ELSE 0 END), 0),
        COALESCE(SUM(cr.cost), 0) - COALESCE(SUM(CASE WHEN p.status = 'paid' THEN p.amount ELSE 0 END), 0),
        COUNT(DISTINCT p.id) FILTER (WHERE p.status IN ('pending', 'partial'))
    FROM clinical_records cr
    LEFT JOIN payments p ON cr.id = p.clinical_record_id
    WHERE cr.patient_id = patient_uuid;
END;
$$ LANGUAGE plpgsql;

-- Registrar pago y actualizar estado
CREATE OR REPLACE FUNCTION register_payment(
    p_tenant_id UUID,
    p_patient_id UUID,
    p_clinical_record_id UUID,
    p_amount DECIMAL,
    p_payment_method VARCHAR,
    p_transaction_reference VARCHAR DEFAULT NULL,
    p_notes TEXT DEFAULT NULL,
    p_created_by UUID DEFAULT NULL
)
RETURNS UUID AS $$
DECLARE
    new_payment_id UUID;
    treatment_cost DECIMAL;
    total_paid DECIMAL;
BEGIN
    -- Obtener costo del tratamiento
    SELECT cost INTO treatment_cost
    FROM clinical_records
    WHERE id = p_clinical_record_id;
    
    -- Calcular total pagado
    SELECT COALESCE(SUM(amount), 0) INTO total_paid
    FROM payments
    WHERE clinical_record_id = p_clinical_record_id
        AND status IN ('paid', 'partial');
    
    -- Crear el pago
    INSERT INTO payments (
        tenant_id, patient_id, clinical_record_id, amount, 
        payment_method, payment_date, status, transaction_reference, 
        notes, created_by
    ) VALUES (
        p_tenant_id, p_patient_id, p_clinical_record_id, p_amount,
        p_payment_method, CURRENT_DATE, 
        CASE 
            WHEN (total_paid + p_amount) >= treatment_cost THEN 'paid'::payment_status
            WHEN (total_paid + p_amount) > 0 THEN 'partial'::payment_status
            ELSE 'pending'::payment_status
        END,
        p_transaction_reference, p_notes, p_created_by
    )
    RETURNING id INTO new_payment_id;
    
    RETURN new_payment_id;
END;
$$ LANGUAGE plpgsql;

-- Obtener pagos pendientes
CREATE OR REPLACE FUNCTION get_pending_payments(
    tenant_uuid UUID,
    days_overdue INTEGER DEFAULT 30
)
RETURNS TABLE(
    patient_name VARCHAR,
    patient_phone VARCHAR,
    treatment_date DATE,
    treatment_name VARCHAR,
    amount_due DECIMAL,
    days_pending INTEGER
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        p.first_name || ' ' || p.last_name,
        p.phone,
        cr.treatment_date,
        COALESCE(t.name, cr.treatment_performed),
        cr.cost - COALESCE(SUM(py.amount), 0),
        (CURRENT_DATE - cr.treatment_date)::INTEGER
    FROM clinical_records cr
    INNER JOIN patients p ON cr.patient_id = p.id
    LEFT JOIN treatments t ON cr.treatment_id = t.id
    LEFT JOIN payments py ON cr.id = py.clinical_record_id AND py.status = 'paid'
    WHERE cr.tenant_id = tenant_uuid
        AND (CURRENT_DATE - cr.treatment_date) >= days_overdue
    GROUP BY p.id, p.first_name, p.last_name, p.phone, cr.treatment_date, t.name, cr.treatment_performed, cr.cost
    HAVING cr.cost > COALESCE(SUM(py.amount), 0)
    ORDER BY cr.treatment_date;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- 9. FUNCIONES PARA REPORTES Y ESTADÍSTICAS
-- ============================================

-- Dashboard general del consultorio
CREATE OR REPLACE FUNCTION get_dashboard_stats(
    tenant_uuid UUID,
    start_date DATE DEFAULT NULL,
    end_date DATE DEFAULT NULL
)
RETURNS TABLE(
    total_patients BIGINT,
    active_patients BIGINT,
    total_appointments BIGINT,
    completed_appointments BIGINT,
    cancelled_appointments BIGINT,
    total_revenue DECIMAL,
    pending_revenue DECIMAL,
    treatments_performed BIGINT
) AS $$
BEGIN
    IF start_date IS NULL THEN
        start_date := DATE_TRUNC('month', CURRENT_DATE);
    END IF;
    
    IF end_date IS NULL THEN
        end_date := CURRENT_DATE;
    END IF;
    
    RETURN QUERY
    SELECT 
        (SELECT COUNT(*) FROM patients WHERE tenant_id = tenant_uuid AND deleted_at IS NULL),
        (SELECT COUNT(*) FROM patients WHERE tenant_id = tenant_uuid AND is_active = TRUE AND deleted_at IS NULL),
        (SELECT COUNT(*) FROM appointments WHERE tenant_id = tenant_uuid AND appointment_date BETWEEN start_date AND end_date AND deleted_at IS NULL),
        (SELECT COUNT(*) FROM appointments WHERE tenant_id = tenant_uuid AND status = 'completed' AND appointment_date BETWEEN start_date AND end_date AND deleted_at IS NULL),
        (SELECT COUNT(*) FROM appointments WHERE tenant_id = tenant_uuid AND status = 'cancelled' AND appointment_date BETWEEN start_date AND end_date AND deleted_at IS NULL),
        (SELECT COALESCE(SUM(amount), 0) FROM payments WHERE tenant_id = tenant_uuid AND status = 'paid' AND payment_date BETWEEN start_date AND end_date),
        (SELECT COALESCE(SUM(cr.cost - COALESCE(SUM(py.amount), 0)), 0) 
         FROM clinical_records cr
         LEFT JOIN payments py ON cr.id = py.clinical_record_id AND py.status = 'paid'
         WHERE cr.tenant_id = tenant_uuid AND cr.treatment_date BETWEEN start_date AND end_date
         GROUP BY cr.id, cr.cost),
        (SELECT COUNT(*) FROM clinical_records WHERE tenant_id = tenant_uuid AND treatment_date BETWEEN start_date AND end_date);
END;
$$ LANGUAGE plpgsql;

-- Estadísticas por dentista
CREATE OR REPLACE FUNCTION get_dentist_stats(
    dentist_uuid UUID,
    start_date DATE,
    end_date DATE
)
RETURNS TABLE(
    dentist_name VARCHAR,
    total_appointments BIGINT,
    completed_appointments BIGINT,
    total_treatments BIGINT,
    total_revenue DECIMAL,
    average_appointment_duration NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        u.first_name || ' ' || u.last_name,
        COUNT(DISTINCT a.id),
        COUNT(DISTINCT a.id) FILTER (WHERE a.status = 'completed'),
        COUNT(DISTINCT cr.id),
        COALESCE(SUM(cr.cost), 0),
        AVG(a.duration_minutes)
    FROM users u
    LEFT JOIN appointments a ON u.id = a.dentist_id AND a.appointment_date BETWEEN start_date AND end_date AND a.deleted_at IS NULL
    LEFT JOIN clinical_records cr ON u.id = cr.dentist_id AND cr.treatment_date BETWEEN start_date AND end_date
    WHERE u.id = dentist_uuid
    GROUP BY u.id, u.first_name, u.last_name;
END;
$$ LANGUAGE plpgsql;

-- Top pacientes por gastos
CREATE OR REPLACE FUNCTION get_top_patients_by_revenue(
    tenant_uuid UUID,
    limit_count INTEGER DEFAULT 10
)
RETURNS TABLE(
    patient_name VARCHAR,
    total_spent DECIMAL,
    total_visits BIGINT,
    last_visit DATE
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        p.first_name || ' ' || p.last_name,
        COALESCE(SUM(py.amount), 0),
        COUNT(DISTINCT a.id),
        MAX(a.appointment_date)
    FROM patients p
    LEFT JOIN payments py ON p.id = py.patient_id AND py.status = 'paid'
    LEFT JOIN appointments a ON p.id = a.patient_id AND a.status = 'completed' AND a.deleted_at IS NULL
    WHERE p.tenant_id = tenant_uuid AND p.deleted_at IS NULL
    GROUP BY p.id, p.first_name, p.last_name
    HAVING COALESCE(SUM(py.amount), 0) > 0
    ORDER BY COALESCE(SUM(py.amount), 0) DESC
    LIMIT limit_count;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- 10. PROCEDURES PARA OPERACIONES COMPLEJAS
-- ============================================

-- Procedure para inicializar un nuevo tenant
CREATE OR REPLACE PROCEDURE initialize_tenant(
    tenant_uuid UUID,
    admin_user_id UUID
)
LANGUAGE plpgsql
AS $$
BEGIN
    -- Crear categorías de tratamiento por defecto
    INSERT INTO treatment_categories (tenant_id, name, description, color)
    VALUES 
        (tenant_uuid, 'Diagnóstico', 'Consultas y estudios diagnósticos', '#2196F3'),
        (tenant_uuid, 'Prevención', 'Tratamientos preventivos', '#4CAF50'),
        (tenant_uuid, 'Operatoria', 'Restauraciones dentales', '#FF9800'),
        (tenant_uuid, 'Endodoncia', 'Tratamientos de conducto', '#F44336'),
        (tenant_uuid, 'Periodoncia', 'Tratamientos de encías', '#E91E63'),
        (tenant_uuid, 'Cirugía', 'Procedimientos quirúrgicos', '#9C27B0'),
        (tenant_uuid, 'Prótesis', 'Prótesis dentales', '#795548'),
        (tenant_uuid, 'Ortodoncia', 'Tratamientos ortodónticos', '#00BCD4'),
        (tenant_uuid, 'Estética', 'Odontología estética', '#FFEB3B');
    
    -- Crear configuración de horario por defecto (Lunes a Viernes)
    INSERT INTO schedule_config (tenant_id, user_id, day_of_week, is_working_day, 
                                  morning_start_time, morning_end_time, 
                                  afternoon_start_time, afternoon_end_time, 
                                  appointment_duration)
    VALUES 
        (tenant_uuid, NULL, 1, TRUE, '09:00', '14:00', '16:00', '20:00', 30),
        (tenant_uuid, NULL, 2, TRUE, '09:00', '14:00', '16:00', '20:00', 30),
        (tenant_uuid, NULL, 3, TRUE, '09:00', '14:00', '16:00', '20:00', 30),
        (tenant_uuid, NULL, 4, TRUE, '09:00', '14:00', '16:00', '20:00', 30),
        (tenant_uuid, NULL, 5, TRUE, '09:00', '14:00', '16:00', '19:00', 30),
        (tenant_uuid, NULL, 6, FALSE, NULL, NULL, NULL, NULL, 30),
        (tenant_uuid, NULL, 0, FALSE, NULL, NULL, NULL, NULL, 30);
    
    -- Crear configuración de reservas públicas
    INSERT INTO public_booking_settings (tenant_id, is_enabled, public_url_slug, 
                                          allow_same_day_booking, min_advance_hours, max_advance_days,
                                          require_email, require_phone, require_reason)
    SELECT tenant_uuid, TRUE, t.slug || '-booking', FALSE, 4, 30, TRUE, TRUE, TRUE
    FROM tenants t WHERE t.id = tenant_uuid;
    
    -- Registrar en audit log
    INSERT INTO audit_logs (tenant_id, user_id, action, entity_type, entity_id, new_values)
    VALUES (tenant_uuid, admin_user_id, 'initialize', 'tenant', tenant_uuid, 
            '{"message": "Tenant initialized with default configuration"}'::jsonb);
    
    COMMIT;
END;
$$;

-- Procedure para cancelar cita
CREATE OR REPLACE PROCEDURE cancel_appointment(
    appointment_uuid UUID,
    cancellation_reason TEXT,
    cancelled_by_user UUID
)
LANGUAGE plpgsql
AS $$
DECLARE
    tenant_uuid UUID;
    patient_uuid UUID;
BEGIN
    -- Obtener información de la cita
    SELECT tenant_id, patient_id INTO tenant_uuid, patient_uuid
    FROM appointments
    WHERE id = appointment_uuid;
    
    -- Actualizar estado de la cita
    UPDATE appointments
    SET status = 'cancelled',
        cancellation_reason = cancel_appointment.cancellation_reason,
        cancelled_at = CURRENT_TIMESTAMP,
        cancelled_by = cancelled_by_user,
        updated_at = CURRENT_TIMESTAMP
    WHERE id = appointment_uuid;
    
    -- Registrar en audit log
    INSERT INTO audit_logs (tenant_id, user_id, action, entity_type, entity_id, 
                            old_values, new_values)
    VALUES (tenant_uuid, cancelled_by_user, 'cancel', 'appointment', appointment_uuid,
            '{"status": "scheduled"}'::jsonb,
            jsonb_build_object('status', 'cancelled', 'reason', cancellation_reason));
    
    COMMIT;
END;
$$;

-- Procedure para completar cita con tratamiento
CREATE OR REPLACE PROCEDURE complete_appointment_with_treatment(
    appointment_uuid UUID,
    treatment_uuid UUID,
    diagnosis TEXT,
    treatment_performed TEXT,
    observations TEXT,
    teeth_treated JSONB,
    cost DECIMAL,
    dentist_uuid UUID
)
LANGUAGE plpgsql
AS $$
DECLARE
    tenant_uuid UUID;
    patient_uuid UUID;
    clinical_record_uuid UUID;
BEGIN
    -- Obtener información de la cita
    SELECT tenant_id, patient_id INTO tenant_uuid, patient_uuid
    FROM appointments
    WHERE id = appointment_uuid;
    
    -- Actualizar estado de la cita
    UPDATE appointments
    SET status = 'completed',
        updated_at = CURRENT_TIMESTAMP
    WHERE id = appointment_uuid;
    
    -- Crear registro clínico
    INSERT INTO clinical_records (
        tenant_id, patient_id, appointment_id, dentist_id, treatment_id,
        treatment_date, diagnosis, treatment_performed, observations, 
        teeth_treated, cost
    ) VALUES (
        tenant_uuid, patient_uuid, appointment_uuid, dentist_uuid, treatment_uuid,
        CURRENT_DATE, diagnosis, treatment_performed, observations,
        teeth_treated, cost
    )
    RETURNING id INTO clinical_record_uuid;
    
    -- Actualizar odontograma si hay dientes tratados
    IF teeth_treated IS NOT NULL AND jsonb_array_length(teeth_treated) > 0 THEN
        -- Esta lógica debe implementarse según los dientes tratados
        -- y el tipo de tratamiento
        NULL;
    END IF;
    
    -- Registrar en audit log
    INSERT INTO audit_logs (tenant_id, user_id, action, entity_type, entity_id, new_values)
    VALUES (tenant_uuid, dentist_uuid, 'complete', 'appointment', appointment_uuid,
            jsonb_build_object('clinical_record_id', clinical_record_uuid));
    
    COMMIT;
END;
$$;

-- Procedure para enviar recordatorios de citas
CREATE OR REPLACE PROCEDURE send_appointment_reminders(
    tenant_uuid UUID,
    hours_before INTEGER DEFAULT 24
)
LANGUAGE plpgsql
AS $$
DECLARE
    appointment_record RECORD;
    reminder_time TIMESTAMP;
BEGIN
    reminder_time := CURRENT_TIMESTAMP + (hours_before || ' hours')::INTERVAL;
    
    FOR appointment_record IN
        SELECT 
            a.id as appointment_id,
            a.appointment_date,
            a.start_time,
            p.id as patient_id,
            p.first_name || ' ' || p.last_name as patient_name,
            p.email,
            p.phone,
            u.first_name || ' ' || u.last_name as dentist_name,
            t.name as tenant_name
        FROM appointments a
        INNER JOIN patients p ON a.patient_id = p.id
        INNER JOIN users u ON a.dentist_id = u.id
        INNER JOIN tenants t ON a.tenant_id = t.id
        WHERE a.tenant_id = tenant_uuid
            AND a.status IN ('scheduled', 'confirmed')
            AND a.reminder_sent = FALSE
            AND a.deleted_at IS NULL
            AND (a.appointment_date + a.start_time) BETWEEN CURRENT_TIMESTAMP AND reminder_time
    LOOP
        -- Crear notificación
        INSERT INTO notifications (
            tenant_id, patient_id, appointment_id, notification_type,
            subject, message, recipient_email, recipient_phone
        ) VALUES (
            tenant_uuid,
            appointment_record.patient_id,
            appointment_record.appointment_id,
            'email',
            'Recordatorio de cita - ' || appointment_record.tenant_name,
            'Estimado/a ' || appointment_record.patient_name || ', le recordamos que tiene una cita programada para el ' || 
            TO_CHAR(appointment_record.appointment_date, 'DD/MM/YYYY') || ' a las ' || 
            TO_CHAR(appointment_record.start_time, 'HH24:MI') || ' con ' || appointment_record.dentist_name || '.',
            appointment_record.email,
            appointment_record.phone
        );
        
        -- Marcar como recordatorio enviado
        UPDATE appointments
        SET reminder_sent = TRUE
        WHERE id = appointment_record.appointment_id;
    END LOOP;
    
    COMMIT;
END;
$$;

-- ============================================
-- COMENTARIOS
-- ============================================

COMMENT ON FUNCTION generate_unique_slug IS 'Genera un slug único para tenants';
COMMENT ON FUNCTION is_valid_email IS 'Valida formato de email';
COMMENT ON FUNCTION calculate_age IS 'Calcula edad a partir de fecha de nacimiento';
COMMENT ON FUNCTION is_tenant_active IS 'Verifica si un tenant está activo';
COMMENT ON FUNCTION check_tenant_limit IS 'Verifica límites del plan del tenant';
COMMENT ON FUNCTION search_patients IS 'Búsqueda avanzada de pacientes';
COMMENT ON FUNCTION get_patient_history IS 'Obtiene historial completo del paciente';
COMMENT ON FUNCTION is_time_slot_available IS 'Verifica disponibilidad de horario';
COMMENT ON FUNCTION get_available_time_slots IS 'Obtiene horarios disponibles para agendar';
COMMENT ON FUNCTION get_current_odontogram IS 'Obtiene estado actual del odontograma';
COMMENT ON FUNCTION get_tooth_history IS 'Obtiene historial de un diente específico';
COMMENT ON FUNCTION register_payment IS 'Registra un pago y actualiza estado';
COMMENT ON FUNCTION get_dashboard_stats IS 'Obtiene estadísticas del dashboard';
COMMENT ON PROCEDURE initialize_tenant IS 'Inicializa configuración de nuevo tenant';
COMMENT ON PROCEDURE cancel_appointment IS 'Cancela una cita';
COMMENT ON PROCEDURE complete_appointment_with_treatment IS 'Completa cita registrando tratamiento';
COMMENT ON PROCEDURE send_appointment_reminders IS 'Envía recordatorios de citas programadas';

-- Verificación final
SELECT 'FUNCIONES Y PROCEDURES CREADOS EXITOSAMENTE' as mensaje;