-- Revierte 002: elimina solo lo creado por esta migracion (las columnas antiguas siguen intactas)
DROP TRIGGER IF EXISTS trg_sync_solicitud_cuenta ON cuenta_acceso;
DROP TRIGGER IF EXISTS trg_sync_dato_sensible ON trabajador;
DROP TRIGGER IF EXISTS trg_sync_prevision ON contrato;
DROP FUNCTION IF EXISTS sync_solicitud_cuenta();
DROP FUNCTION IF EXISTS sync_dato_sensible();
DROP FUNCTION IF EXISTS sync_prevision();
DROP TABLE IF EXISTS auditoria_acceso;
DROP TABLE IF EXISTS prevision_trabajador;
DROP TABLE IF EXISTS trabajador_dato_sensible;
DROP TABLE IF EXISTS solicitud_cuenta;
COMMENT ON COLUMN cuenta_acceso.estado_cuenta IS NULL;
COMMENT ON COLUMN cuenta_acceso.codigo_vinculacion IS NULL;
COMMENT ON COLUMN cuenta_acceso.fecha_solicitud IS NULL;
COMMENT ON COLUMN cuenta_acceso.ip_solicitud IS NULL;
COMMENT ON COLUMN trabajador.discapacidad IS NULL;
COMMENT ON COLUMN persona.tipo_afp IS NULL;
COMMENT ON COLUMN persona.institucion_salud IS NULL;
