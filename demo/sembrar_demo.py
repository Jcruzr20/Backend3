"""Siembra la base de DEMOSTRACION con personas ficticias.

Uso:
    venv/bin/python -I demo/sembrar_demo.py <archivo .env de la base demo>

Requisitos: la base ya debe tener el esquema (demo/esquema.sql) y los datos
normativos (demo/normativa.sql). El script se niega a correr si encuentra
personas cargadas, para no tocar nunca una base con datos reales.

Todas las personas, RUT, telefonos y direcciones son inventados. Las tres
cuentas de acceso publicas usan la misma contrasena de demostracion; el resto
de las cuentas recibe una contrasena aleatoria que nadie conoce.
"""
import datetime as dt
import secrets
import sys

import psycopg2
from dotenv import dotenv_values
from passlib.context import CryptContext

CONTRASENA_DEMO = "Demo2026"
DOMINIO = "accaconcagua.cl"
HOY = dt.date.today()

pwd = CryptContext(schemes=["bcrypt"], bcrypt__rounds=12)

DEPARTAMENTOS = [
    ("Atención de pacientes", "SC", "Admisión, agenda y recepción"),
    ("Enfermería", "ENF", "Equipo de enfermería y TENS"),
    ("Laboratorio clínico", "LAB", "Toma de muestras y análisis"),
]

# (usuario correo, nombres, apellidos, cargo, depto, rol, fecha ingreso, sueldo,
#  afp, salud, saldo objetivo, estado de cuenta)
# estado de cuenta: activa | temporal (debe cambiar clave) | bloqueada | pendiente
PERSONAS = [
    ("demo.jefe", ("Carolina", "Andrea"), ("Muñoz", "Saavedra"), "Enfermera jefa", "ENF", "jefe",
     dt.date(2016, 3, 1), 1_850_000, "Habitat", "Isapre", 14, "activa"),
    ("demo.trabajador", ("Matías", "Ignacio"), ("Pérez", "Contreras"), "Técnico en enfermería", "ENF", "usuario",
     dt.date(2021, 8, 2), 780_000, "Modelo", "Fonasa", 18, "activa"),
    ("demo.fernanda.soto", ("Fernanda", None), ("Soto", "Villalobos"), "Enfermera clínica", "ENF", "usuario",
     dt.date(2019, 5, 6), 1_350_000, "Provida", "Isapre", 9, "activa"),
    ("demo.diego.araya", ("Diego", "Alonso"), ("Araya", "Tapia"), "Técnico en enfermería", "ENF", "usuario",
     dt.date(2023, 1, 9), 720_000, "Uno", "Fonasa", 21, "temporal"),
    ("demo.javiera.reyes", ("Javiera", "Paz"), ("Reyes", "Molina"), "Matrona", "ENF", "usuario",
     dt.date(2018, 10, 15), 1_520_000, "Capital", "Isapre", 26, "activa"),
    ("demo.sebastian.vera", ("Sebastián", None), ("Vera", "Gallardo"), "Tecnólogo médico", "LAB", "jefe",
     dt.date(2015, 7, 1), 1_690_000, "Cuprum", "Isapre", 12, "activa"),
    ("demo.camila.rojas", ("Camila", "Belén"), ("Rojas", "Espinoza"), "Técnico de laboratorio", "LAB", "usuario",
     dt.date(2022, 4, 4), 760_000, "Planvital", "Fonasa", 7, "activa"),
    ("demo.tomas.fuentes", ("Tomás", None), ("Fuentes", "Herrera"), "Auxiliar de laboratorio", "LAB", "usuario",
     dt.date(2024, 6, 3), 620_000, "Modelo", "Fonasa", 10, "bloqueada"),
    ("demo.valentina.diaz", ("Valentina", "Sofía"), ("Díaz", "Núñez"), "Recepcionista", "SC", "usuario",
     dt.date(2020, 2, 17), 680_000, "Habitat", "Fonasa", 16, "activa"),
    ("demo.nicolas.castro", ("Nicolás", "Andrés"), ("Castro", "Pizarro"), "Ejecutivo de admisión", "SC", "usuario",
     dt.date(2017, 9, 11), 890_000, "Provida", "Isapre", 22, "activa"),
    ("demo.antonia.silva", ("Antonia", None), ("Silva", "Cortés"), "Encargada de agenda", "SC", "usuario",
     dt.date(2025, 3, 3), 700_000, "Uno", "Fonasa", 11, "temporal"),
    ("demo.benjamin.lagos", ("Benjamín", None), ("Lagos", "Morales"), "Recepcionista", "SC", "usuario",
     dt.date(2026, 11, 2), 650_000, "Modelo", "Fonasa", 1, "pendiente"),
]

ADMIN = ("demo.admin", ("Daniela", "Ignacia"), ("Fernández", "Ríos"), "Encargada de RR. HH.")


def dv(cuerpo: int) -> str:
    suma, mult = 0, 2
    for ch in reversed(str(cuerpo)):
        suma += int(ch) * mult
        mult = 2 if mult == 7 else mult + 1
    r = 11 - suma % 11
    return "0" if r == 11 else ("K" if r == 10 else str(r))


def rut(cuerpo: int) -> str:
    s = f"{cuerpo:,}".replace(",", ".")
    return f"{s}-{dv(cuerpo)}"


def meses_entre(desde: dt.date, hasta: dt.date) -> int:
    m = (hasta.year - desde.year) * 12 + (hasta.month - desde.month)
    if hasta.day < desde.day:
        m -= 1
    return max(0, m)


def main(env_path: str) -> None:
    c = dotenv_values(env_path)
    con = psycopg2.connect(
        host=c["DB_HOST"], port=c.get("DB_PORT", "5432"), dbname=c["DB_NAME"],
        user=c["DB_USER"], password=c["DB_PASSWORD"], sslmode=c.get("DB_SSLMODE", "prefer"),
    )
    cur = con.cursor()
    cur.execute("SELECT count(*) FROM persona")
    if cur.fetchone()[0] > 0:
        sys.exit("La base ya tiene personas: no se siembra nada (protección contra datos reales).")

    hash_demo = pwd.hash(CONTRASENA_DEMO)
    deptos = {}
    for nombre, codigo, desc in DEPARTAMENTOS:
        cur.execute("SELECT departamento_id FROM departamento WHERE codigo=%s", (codigo,))
        fila = cur.fetchone()
        if not fila:
            cur.execute("SELECT setval(pg_get_serial_sequence('departamento','departamento_id'),"
                        " (SELECT COALESCE(MAX(departamento_id),1) FROM departamento))")
            cur.execute("INSERT INTO departamento (nombre, codigo, descripcion) VALUES (%s,%s,%s)"
                        " RETURNING departamento_id", (nombre, codigo, desc))
            fila = cur.fetchone()
        deptos[codigo] = fila[0]

    cuerpo = 21_408_115  # RUT ficticios correlativos con su digito verificador

    def nueva_persona(usuario, nombres, apellidos, cargo, ingreso, afp, salud, nacimiento):
        nonlocal cuerpo
        cuerpo += 137_911
        correo = f"{usuario}@{DOMINIO}"
        cur.execute(
            """INSERT INTO persona (rut, primer_nombre, segundo_nombre, apellido_paterno, apellido_materno,
                   correo_institucional, telefono, direccion, fecha_nacimiento, cargo, fecha_ingreso,
                   tipo_afp, institucion_salud, activo)
               VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,TRUE) RETURNING persona_id""",
            (rut(cuerpo), nombres[0], nombres[1], apellidos[0], apellidos[1], correo,
             f"+56 9 {5000 + cuerpo % 4000} {1000 + cuerpo % 9000:04d}"[:20],
             f"Calle Ficticia {100 + cuerpo % 900}, Los Andes", nacimiento, cargo, ingreso, afp, salud))
        return cur.fetchone()[0], correo

    # Administradora
    pid, correo = nueva_persona(ADMIN[0], ADMIN[1], ADMIN[2], ADMIN[3], dt.date(2014, 4, 1),
                                "Habitat", "Isapre", dt.date(1982, 6, 14))
    cur.execute("""INSERT INTO cuenta_acceso (correo_institucional, contrasena, rol, persona_id,
                       cuenta_verificada, estado_cuenta, debe_cambiar_contrasena)
                   VALUES (%s,%s,'admin',%s,TRUE,'activa',FALSE)""", (correo, hash_demo, pid))
    cur.execute("INSERT INTO administrador (persona_id) VALUES (%s) RETURNING administrador_id", (pid,))
    admin_id = cur.fetchone()[0]

    trabajadores = {}
    for i, (usuario, nombres, apellidos, cargo, depto, rol, ingreso, sueldo, afp, salud,
            saldo, estado) in enumerate(PERSONAS):
        nacimiento = dt.date(1976 + i * 2, 1 + i % 12, 5 + i)
        pid, correo = nueva_persona(usuario, nombres, apellidos, cargo, ingreso, afp, salud, nacimiento)
        publica = usuario in ("demo.jefe", "demo.trabajador")
        clave = hash_demo if publica else pwd.hash(secrets.token_urlsafe(18))
        cur.execute(
            """INSERT INTO cuenta_acceso (correo_institucional, contrasena, rol, persona_id, cuenta_verificada,
                   estado_cuenta, debe_cambiar_contrasena, bloqueada_hasta, intentos_fallidos,
                   codigo_vinculacion, fecha_solicitud)
               VALUES (%s,%s,%s,%s,TRUE,%s,%s,%s,%s,%s,%s)""",
            (correo, clave, rol, pid,
             "pendiente" if estado == "pendiente" else "activa",
             estado == "temporal",
             dt.datetime(2099, 1, 1) if estado == "bloqueada" else None,
             5 if estado == "bloqueada" else 0,
             f"{secrets.randbelow(900000) + 100000}" if estado == "pendiente" else None,
             dt.datetime.utcnow() if estado == "pendiente" else None))
        cur.execute("""INSERT INTO trabajador (persona_id, departamento_id, meses_cotizados_previos)
                       VALUES (%s,%s,%s) RETURNING trabajador_id""",
                    (pid, deptos[depto], 0 if i % 3 else 60))
        tid = cur.fetchone()[0]
        trabajadores[usuario] = tid
        cur.execute(
            """INSERT INTO contrato (trabajador_id, tipo_contrato, fecha_ingreso, sueldo_base, cargo,
                   tipo_afp, institucion_salud, jornada_semanal_horas, estado)
               VALUES (%s,%s,%s,%s,%s,%s,%s,%s,'activo')""",
            (tid, "Plazo Fijo" if ingreso.year >= 2025 else "Indefinido", ingreso, sueldo, cargo,
             afp, salud, 42))
        acumulado = round(meses_entre(ingreso, HOY) * 1.25)
        saldo = min(saldo, acumulado)
        cur.execute("""INSERT INTO saldo_vacaciones (trabajador_id, dias_disponibles, dias_progresivos,
                           dias_utilizados, dias_acumulados)
                       VALUES (%s,%s,0,%s,%s)""", (tid, saldo, acumulado - saldo, acumulado))
        if rol == "jefe":
            cur.execute("""INSERT INTO jefe (persona_id, trabajador_id, departamento_id, area)
                           VALUES (%s,%s,%s,%s)""",
                        (pid, tid, deptos[depto], dict((d[1], d[0]) for d in DEPARTAMENTOS)[depto]))

    # Solicitudes de vacaciones de ejemplo (ya descontadas de dias_utilizados)
    solicitudes = [
        ("demo.trabajador", dt.date(2026, 12, 28), dt.date(2027, 1, 8), 9, "Pendiente", None),
        ("demo.fernanda.soto", dt.date(2027, 1, 18), dt.date(2027, 1, 29), 10, "Pendiente", None),
        ("demo.camila.rojas", dt.date(2027, 2, 1), dt.date(2027, 2, 5), 5, "Pendiente", None),
        ("demo.trabajador", dt.date(2026, 9, 14), dt.date(2026, 9, 25), 8, "Aprobada", "Buen descanso"),
        ("demo.javiera.reyes", dt.date(2026, 7, 6), dt.date(2026, 7, 17), 10, "Aprobada", "Aprobado"),
        ("demo.nicolas.castro", dt.date(2026, 10, 5), dt.date(2026, 10, 9), 5, "Rechazada",
         "Coincide con el cierre de mes; reprogramar por favor"),
    ]
    for usuario, ini, fin, dias, estado, obs in solicitudes:
        tid = trabajadores[usuario]
        cur.execute("SELECT %s::date - interval '20 days'", (ini,))
        pedida = cur.fetchone()[0]
        cur.execute(
            """INSERT INTO solicitud_vacaciones (fecha_inicio, fecha_fin, dias_habiles, estado, tipo_dias,
                   observacion, fecha_decision, fecha_solicitud, trabajador_id, revisado_por)
               VALUES (%s,%s,%s,%s,'normal',%s,%s,%s,%s,%s)""",
            (ini, fin, dias, estado, obs,
             None if estado == "Pendiente" else pedida + dt.timedelta(days=2),
             pedida, tid, None if estado == "Pendiente" else admin_id))

    con.commit()
    cur.execute("SELECT count(*) FROM persona"); n = cur.fetchone()[0]
    cur.close(); con.close()
    print(f"Listo: {n} personas ficticias. Cuentas públicas: demo.admin, demo.jefe y "
          f"demo.trabajador @{DOMINIO}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
