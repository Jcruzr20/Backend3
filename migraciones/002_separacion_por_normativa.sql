-- 002: separacion de datos por finalidad y normativa (fase "expandir")
--
-- Normativa de referencia:
--  * Ley 19.628 (y Ley 21.719, nueva ley de proteccion de datos personales):
--    los datos SENSIBLES (salud, discapacidad) se tratan aparte y con acceso
--    restringido; los datos de acceso/registro no se mezclan con la ficha.
--  * Codigo del Trabajo / seguridad social: la prevision (AFP, salud) es un dato
--    laboral con vigencia en el tiempo, no un atributo fijo de la persona.
--  * ISO/IEC 27001 A.8.15 (registro de eventos) y A.5.34 (privacidad).
--
-- Estrategia segura: se CREAN tablas nuevas, se cargan con los datos actuales y
-- triggers las mantienen sincronizadas desde las columnas antiguas. No se borra
-- ni se cambia nada existente, asi el backend actual sigue funcionando.
-- La fase "contraer" (quitar las columnas antiguas) queda en el plan de mejora.

-- 1) Solicitud de cuenta (registro/activacion) separada de las credenciales ---
CREATE TABLE IF NOT EXISTS solicitud_cuenta (
    solicitud_cuenta_id  SERIAL PRIMARY KEY,
    cuenta_id            INT NOT NULL UNIQUE REFERENCES cuenta_acceso(cuenta_id) ON DELETE CASCADE,
    estado               VARCHAR(20) NOT NULL DEFAULT 'activa'
                         CHECK (estado IN ('pendiente','activa','rechazada')),
    codigo_vinculacion   VARCHAR(6),
    fecha_solicitud      TIMESTAMPTZ,
    ip_solicitud         VARCHAR(45),
    fecha_resolucion     TIMESTAMPTZ,
    resuelta_por         INT REFERENCES administrador(administrador_id)
);
CREATE INDEX IF NOT EXISTS idx_solicitud_cuenta_estado ON solicitud_cuenta (estado);

INSERT INTO solicitud_cuenta (cuenta_id, estado, codigo_vinculacion, fecha_solicitud, ip_solicitud)
SELECT cuenta_id, estado_cuenta, codigo_vinculacion, fecha_solicitud, ip_solicitud
FROM cuenta_acceso
ON CONFLICT (cuenta_id) DO NOTHING;

CREATE OR REPLACE FUNCTION sync_solicitud_cuenta() RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO solicitud_cuenta (cuenta_id, estado, codigo_vinculacion, fecha_solicitud, ip_solicitud)
    VALUES (NEW.cuenta_id, NEW.estado_cuenta, NEW.codigo_vinculacion, NEW.fecha_solicitud, NEW.ip_solicitud)
    ON CONFLICT (cuenta_id) DO UPDATE SET
        estado = EXCLUDED.estado,
        codigo_vinculacion = EXCLUDED.codigo_vinculacion,
        fecha_solicitud = EXCLUDED.fecha_solicitud,
        ip_solicitud = EXCLUDED.ip_solicitud,
        fecha_resolucion = CASE WHEN EXCLUDED.estado <> solicitud_cuenta.estado
                                     AND EXCLUDED.estado IN ('activa','rechazada')
                                THEN NOW() ELSE solicitud_cuenta.fecha_resolucion END;
    RETURN NEW;
END; $$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_sync_solicitud_cuenta ON cuenta_acceso;
CREATE TRIGGER trg_sync_solicitud_cuenta
    AFTER INSERT OR UPDATE OF estado_cuenta, codigo_vinculacion, fecha_solicitud, ip_solicitud
    ON cuenta_acceso FOR EACH ROW EXECUTE FUNCTION sync_solicitud_cuenta();

-- 2) Dato sensible (salud/discapacidad) aparte de la ficha laboral ------------
CREATE TABLE IF NOT EXISTS trabajador_dato_sensible (
    trabajador_id   INT PRIMARY KEY REFERENCES trabajador(trabajador_id) ON DELETE CASCADE,
    discapacidad    TEXT,
    actualizado_en  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE trabajador_dato_sensible IS
  'Dato sensible (Ley 19.628 art. 2 g). Acceso solo para RRHH; no incluir en listados ni reportes.';

INSERT INTO trabajador_dato_sensible (trabajador_id, discapacidad)
SELECT trabajador_id, discapacidad FROM trabajador
WHERE discapacidad IS NOT NULL AND btrim(discapacidad) <> ''
ON CONFLICT (trabajador_id) DO NOTHING;

CREATE OR REPLACE FUNCTION sync_dato_sensible() RETURNS TRIGGER AS $$
BEGIN
    IF NEW.discapacidad IS NULL OR btrim(NEW.discapacidad) = '' THEN
        DELETE FROM trabajador_dato_sensible WHERE trabajador_id = NEW.trabajador_id;
    ELSE
        INSERT INTO trabajador_dato_sensible (trabajador_id, discapacidad)
        VALUES (NEW.trabajador_id, NEW.discapacidad)
        ON CONFLICT (trabajador_id) DO UPDATE
            SET discapacidad = EXCLUDED.discapacidad, actualizado_en = NOW();
    END IF;
    RETURN NEW;
END; $$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_sync_dato_sensible ON trabajador;
CREATE TRIGGER trg_sync_dato_sensible
    AFTER INSERT OR UPDATE OF discapacidad ON trabajador
    FOR EACH ROW EXECUTE FUNCTION sync_dato_sensible();

-- 3) Prevision (AFP / salud) como dato laboral con historial de vigencia -------
CREATE TABLE IF NOT EXISTS prevision_trabajador (
    prevision_id       SERIAL PRIMARY KEY,
    trabajador_id      INT NOT NULL REFERENCES trabajador(trabajador_id) ON DELETE CASCADE,
    tipo_afp           VARCHAR(50),
    institucion_salud  VARCHAR(20),
    vigente_desde      DATE NOT NULL DEFAULT CURRENT_DATE,
    vigente_hasta      DATE,
    CHECK (vigente_hasta IS NULL OR vigente_hasta >= vigente_desde)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_prevision_vigente
    ON prevision_trabajador (trabajador_id) WHERE vigente_hasta IS NULL;

INSERT INTO prevision_trabajador (trabajador_id, tipo_afp, institucion_salud, vigente_desde)
SELECT t.trabajador_id,
       COALESCE(c.tipo_afp, p.tipo_afp), COALESCE(c.institucion_salud, p.institucion_salud),
       COALESCE(c.fecha_ingreso, p.fecha_ingreso, CURRENT_DATE)
FROM trabajador t
JOIN persona p ON p.persona_id = t.persona_id
LEFT JOIN LATERAL (SELECT * FROM contrato c WHERE c.trabajador_id = t.trabajador_id
                   ORDER BY (c.estado = 'activo') DESC, c.fecha_ingreso DESC LIMIT 1) c ON TRUE
WHERE COALESCE(c.tipo_afp, p.tipo_afp, c.institucion_salud, p.institucion_salud) IS NOT NULL
ON CONFLICT DO NOTHING;

CREATE OR REPLACE FUNCTION sync_prevision() RETURNS TRIGGER AS $$
DECLARE actual prevision_trabajador%ROWTYPE;
BEGIN
    IF NEW.estado IS DISTINCT FROM 'activo' THEN RETURN NEW; END IF;
    SELECT * INTO actual FROM prevision_trabajador
     WHERE trabajador_id = NEW.trabajador_id AND vigente_hasta IS NULL;
    IF FOUND AND actual.tipo_afp IS NOT DISTINCT FROM NEW.tipo_afp
              AND actual.institucion_salud IS NOT DISTINCT FROM NEW.institucion_salud THEN
        RETURN NEW;
    END IF;
    IF FOUND THEN
        UPDATE prevision_trabajador SET vigente_hasta = GREATEST(CURRENT_DATE, vigente_desde)
         WHERE prevision_id = actual.prevision_id;
    END IF;
    INSERT INTO prevision_trabajador (trabajador_id, tipo_afp, institucion_salud, vigente_desde)
    VALUES (NEW.trabajador_id, NEW.tipo_afp, NEW.institucion_salud, CURRENT_DATE);
    RETURN NEW;
END; $$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_sync_prevision ON contrato;
CREATE TRIGGER trg_sync_prevision
    AFTER INSERT OR UPDATE OF tipo_afp, institucion_salud, estado ON contrato
    FOR EACH ROW EXECUTE FUNCTION sync_prevision();

-- 4) Registro de accesos (ISO 27001 A.8.15) -----------------------------------
CREATE TABLE IF NOT EXISTS auditoria_acceso (
    acceso_id    BIGSERIAL PRIMARY KEY,
    cuenta_id    INT REFERENCES cuenta_acceso(cuenta_id) ON DELETE SET NULL,
    correo       VARCHAR(100),
    evento       VARCHAR(30) NOT NULL
                 CHECK (evento IN ('login_ok','login_fallido','cuenta_bloqueada','cuenta_pendiente',
                                   'cambio_contrasena','logout','registro','cuenta_creada_admin')),
    ip           VARCHAR(45),
    detalle      TEXT,
    creado_en    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_auditoria_acceso_cuenta ON auditoria_acceso (cuenta_id, creado_en DESC);
CREATE INDEX IF NOT EXISTS idx_auditoria_acceso_fecha  ON auditoria_acceso (creado_en DESC);

-- Marca las columnas antiguas como obsoletas (se eliminaran en la fase "contraer")
COMMENT ON COLUMN cuenta_acceso.estado_cuenta     IS 'OBSOLETA: usar solicitud_cuenta.estado';
COMMENT ON COLUMN cuenta_acceso.codigo_vinculacion IS 'OBSOLETA: usar solicitud_cuenta.codigo_vinculacion';
COMMENT ON COLUMN cuenta_acceso.fecha_solicitud   IS 'OBSOLETA: usar solicitud_cuenta.fecha_solicitud';
COMMENT ON COLUMN cuenta_acceso.ip_solicitud      IS 'OBSOLETA: usar solicitud_cuenta.ip_solicitud';
COMMENT ON COLUMN trabajador.discapacidad         IS 'OBSOLETA: usar trabajador_dato_sensible.discapacidad';
COMMENT ON COLUMN persona.tipo_afp                IS 'OBSOLETA: usar prevision_trabajador';
COMMENT ON COLUMN persona.institucion_salud       IS 'OBSOLETA: usar prevision_trabajador';
