"""Auditoria automatizada de calidad de datos (ISO/IEC 25012) y controles de
seguridad (ISO/IEC 27001:2022 Anexo A). SOLO LECTURA: no modifica datos.

  python pruebas/auditoria_iso.py --env .env --api http://127.0.0.1:8001 --salida informe.json
"""
import argparse, json, re, sys, os, datetime as dt
import requests, psycopg2
from dotenv import dotenv_values

ap = argparse.ArgumentParser()
ap.add_argument("--env", default=".env"); ap.add_argument("--api", default="http://127.0.0.1:8001")
ap.add_argument("--salida", default=None)
a = ap.parse_args()
e = dotenv_values(a.env)
con = psycopg2.connect(host=e["DB_HOST"], port=e["DB_PORT"], dbname=e["DB_NAME"], user=e["DB_USER"],
                       password=e["DB_PASSWORD"], sslmode=e.get("DB_SSLMODE", "require"))
con.set_session(readonly=True); cur = con.cursor()
R = []   # (norma, id, control, estado, detalle)

def ok(norma, i, ctl, cond, detalle="", nivel="FALLA"):
    R.append((norma, i, ctl, "CUMPLE" if cond else nivel, detalle))

def q(sql, *p):
    cur.execute(sql, p) if p else cur.execute(sql)
    return cur.fetchall()

def dv(cuerpo):
    s, m = 0, 2
    for d in reversed(str(cuerpo)):
        s += int(d) * m; m = 2 if m == 7 else m + 1
    r = 11 - s % 11
    return "0" if r == 11 else "K" if r == 10 else str(r)

# ── ISO/IEC 25012: calidad de datos ──────────────────────────────────────────
ruts = q("select persona_id, rut from persona")
malos = [r for pid, r in ruts if not re.fullmatch(r"\d{1,2}\.\d{3}\.\d{3}-[\dK]", r or "")
         or dv(int(r.split("-")[0].replace(".", ""))) != r.split("-")[1]]
ok("25012", "DQ-01", "Exactitud: todos los RUT tienen formato y digito verificador validos", not malos, f"{len(malos)} invalidos de {len(ruts)}")
d = q("select count(*) from (select rut from persona group by rut having count(*)>1) x")[0][0]
ok("25012", "DQ-02", "Unicidad: no hay RUT duplicados", d == 0, f"{d} duplicados")
d = q("select count(*) from persona where correo_institucional !~* '^[a-z0-9.\\-]+@accaconcagua\\.cl$'")[0][0]
ok("25012", "DQ-03", "Consistencia: correos con dominio institucional", d == 0, f"{d} fuera de formato")
d = q("select count(*) from cuenta_acceso c left join persona p using(persona_id) where c.persona_id is not null and p.persona_id is null")[0][0]
ok("25012", "DQ-04", "Integridad referencial: cuentas sin persona huerfana", d == 0, f"{d} huerfanas")
d = q("select count(*) from trabajador t where not exists (select 1 from contrato c where c.trabajador_id=t.trabajador_id and c.estado='activo')")[0][0]
ok("25012", "DQ-05", "Completitud: todo trabajador tiene contrato activo", d == 0, f"{d} sin contrato activo", "ADVERTENCIA")
d = q("select count(*) from trabajador t where not exists (select 1 from saldo_vacaciones s where s.trabajador_id=t.trabajador_id)")[0][0]
ok("25012", "DQ-06", "Completitud: todo trabajador tiene saldo de vacaciones", d == 0, f"{d} sin saldo")
d = q("select count(*) from contrato where sueldo_base is not null and sueldo_base < 539000")[0][0]
ok("25012", "DQ-07", "Exactitud: sueldos base no inferiores al minimo legal", d == 0, f"{d} bajo el minimo", "ADVERTENCIA")
d = q("select count(*) from solicitud_vacaciones where fecha_fin < fecha_inicio")[0][0]
ok("25012", "DQ-08", "Credibilidad: solicitudes de vacaciones con fechas coherentes", d == 0, f"{d} incoherentes")
d = q("select count(*) from solicitud_vacaciones where estado in ('Aprobada','Rechazada') and fecha_decision is null")[0][0]
ok("25012", "DQ-09", "Trazabilidad: toda solicitud resuelta tiene fecha de decision", d == 0, f"{d} sin fecha")
mx = q("select max(fecha) from feriado")[0][0]
ok("25012", "DQ-10", "Actualidad: feriados cargados al menos hasta fin del proximo año", mx and mx.year > dt.date.today().year,
   f"ultimo feriado cargado: {mx}")
d = q("select count(*) from (select trabajador_id, count(*) from contrato where estado='activo' group by 1 having count(*)>1) x")[0][0]
ok("25012", "DQ-11", "Consistencia: un solo contrato activo por trabajador", d == 0, f"{d} con mas de uno")
d = q("select count(*) from persona p join trabajador t using(persona_id) left join prevision_trabajador v on v.trabajador_id=t.trabajador_id and v.vigente_hasta is null where v.prevision_id is null")[0][0]
ok("25012", "DQ-12", "Normalizacion: toda persona trabajadora tiene prevision vigente (tabla separada)", d == 0, f"{d} sin prevision", "ADVERTENCIA")

# ── ISO/IEC 27001:2022 Anexo A (controles tecnicos verificables) ─────────────
hashes = q("select count(*) from cuenta_acceso where contrasena !~ '^\\$2[aby]\\$'")[0][0]
ok("27001", "A.8.24", "Cifrado: contraseñas almacenadas con bcrypt (ninguna en claro)", hashes == 0, f"{hashes} sin hash bcrypt")
rls = q("select count(*) from pg_class where relnamespace='public'::regnamespace and relkind='r' and not relrowsecurity")[0][0]
ok("27001", "A.8.3", "Restriccion de acceso: RLS activo en todas las tablas (API de Supabase cerrada)", rls == 0, f"{rls} tablas sin RLS")
trg = q("select count(*) from pg_trigger where tgname like 'trg_bloquear%'")[0][0]
ok("27001", "A.8.15", "Registro: logs de auditoria inalterables (triggers anti-UPDATE/DELETE/TRUNCATE)", trg >= 4, f"{trg} triggers")
ok("27001", "A.8.15b", "Registro: existe auditoria de accesos (login/bloqueos)", bool(q("select to_regclass('public.auditoria_acceso')")[0][0]))
ok("27001", "A.5.34", "Privacidad: dato sensible (discapacidad) en tabla separada", bool(q("select to_regclass('public.trabajador_dato_sensible')")[0][0]))
ssl = q("select count(*) from pg_stat_ssl s join pg_stat_activity a using(pid) where a.usename=current_user and s.ssl")[0][0]
ok("27001", "A.8.20", "Redes: la conexion a la base usa TLS", ssl > 0 or e.get("DB_SSLMODE", "require") == "require")

src = open("main.py", encoding="utf-8").read()
ok("27001", "A.8.24b", "Cifrado: la clave de firma de tokens no esta en el codigo", 'SECRET_KEY = "' not in src and 'os.getenv("SECRET_KEY")' in src)
ok("27001", "A.8.28", "Codigo seguro: no se concatena SQL con datos del usuario (f-string en execute con variables de request)",
   len(re.findall(r'execute\(\s*f"""[^"]*\{data\.', src)) == 0, "", "ADVERTENCIA")
ok("27001", "A.8.5", "Autenticacion: tokens con vencimiento", "ACCESS_TOKEN_EXPIRE_MINUTES" in src and '"exp"' in src)
ok("27001", "A.8.9", "Configuracion: variables sensibles fuera del repositorio (.env ignorado)",
   ".env" in open(".gitignore").read())

H = {}
def api(m, path, **k):
    return requests.request(m, a.api + path, timeout=30, **k)

r = api("OPTIONS", "/login", headers={"Origin": "https://sitio-ajeno.example", "Access-Control-Request-Method": "POST"})
ok("27001", "A.8.26", "Aplicacion: CORS rechaza origenes ajenos", r.headers.get("access-control-allow-origin") in (None, ""))
r1 = api("POST", "/login", json={"correo": "no.existe.zz@accaconcagua.cl", "contrasena": "Zzzzzzzz1"}).json()
r2 = api("POST", "/login", json={"correo": "admin.rrhh@accaconcagua.cl", "contrasena": "Zzzzzzzz1x"}).json()
ok("27001", "A.8.5b", "Autenticacion: no revela si un correo existe", r1.get("mensaje") == r2.get("mensaje"))
r3 = api("POST", "/login", json={"correo": "x'; DROP TABLE persona;--@a.cl", "contrasena": "x"}).json()
ok("27001", "A.8.26b", "Aplicacion: entrada con inyeccion SQL no filtra errores internos",
   not re.search(r"psycopg|syntax|traceback|DROP", str(r3.get("mensaje", "")), re.I))
tok_u = api("POST", "/login", json={"correo": "bernardita.alonso@accaconcagua.cl", "contrasena": "Aconcagua2024!"}).json().get("access_token")
paths = sorted(set(re.findall(r'@app\.get\("(/admin/[^"{]+)"\)', src)))
sin_token = [p for p in paths if api("GET", p).status_code != 401]
def entrega_datos(p):
    r = api("GET", p, headers={"Authorization": f"Bearer {tok_u}"})
    try: j = r.json()
    except Exception: return False
    return r.status_code == 200 and isinstance(j, dict) and j.get("success") is True
con_user = [p for p in paths if entrega_datos(p)]
sin_403 = [p for p in paths if api("GET", p, headers={"Authorization": f"Bearer {tok_u}"}).status_code not in (403, 422)]
ok("27001", "A.8.3b", f"Control de acceso: {len(paths)} rutas /admin exigen sesion (401 sin token)", not sin_token, f"abiertas: {sin_token[:5]}")
ok("27001", "A.8.3c", f"Control de acceso: ninguna de {len(paths)} rutas /admin entrega datos a un trabajador comun", not con_user, f"entregan datos: {con_user[:5]}")
ok("27001", "A.8.3d", "Control de acceso: el rechazo usa codigo HTTP 403 (no 200 con mensaje)", len(sin_403) == 0,
   f"{len(sin_403)} de {len(paths)} rutas responden 200 con 'sin permisos' en vez de 403", "ADVERTENCIA")
cfg = api("GET", "/configuracion-publica").text
ok("27001", "A.8.12", "Fuga de datos: la configuracion publica no expone secretos", not re.search(r"secret|password|token|key", cfg, re.I))

# ── Brechas conocidas (no automatizables o aun no implementadas) ─────────────
for i, ctl in [("A.8.5c", "Autenticacion multifactor (MFA) para administradores"),
               ("A.8.6", "Limite de peticiones por IP (rate limiting) en el login"),
               ("A.8.24c", "Cabeceras de seguridad HTTP y HTTPS obligatorio (a nivel de despliegue)"),
               ("A.5.15", "Revocacion de tokens al cerrar sesion / cambiar contraseña"),
               ("A.8.13", "Respaldos automaticos y prueba de restauracion"),
               ("A.5.24", "Plan de respuesta a incidentes documentado")]:
    R.append(("27001", i, ctl, "BRECHA", "ver PLAN_MEJORA"))

res = {"fecha": dt.datetime.now().isoformat(timespec="seconds"), "resultados": R}
if a.salida: json.dump(res, open(a.salida, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
cuenta = {}
for r_ in R: cuenta[r_[3]] = cuenta.get(r_[3], 0) + 1
for n, i, c, s, d in R: print(f"[{s:11}] {n} {i:8} {c}" + (f"  -> {d}" if d and s != "CUMPLE" else ""))
print("\nResumen:", cuenta)
