-- 003: activa Row Level Security en las tablas creadas por las migraciones 002
-- (y en schema_migraciones). En Supabase toda tabla del esquema public queda
-- expuesta por la API REST con la clave "anon" si no tiene RLS. Sin politicas,
-- RLS bloquea esa via; el backend se conecta como rol postgres (salta RLS), por
-- lo que no se ve afectado. Hallazgo de la auditoria ISO 27001 A.8.3.
ALTER TABLE IF EXISTS solicitud_cuenta           ENABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS trabajador_dato_sensible   ENABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS prevision_trabajador       ENABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS auditoria_acceso           ENABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS schema_migraciones         ENABLE ROW LEVEL SECURITY;
