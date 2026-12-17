"""Aplica migraciones SQL versionadas de la carpeta migraciones/.

Uso:
  python migrar.py                 # aplica las pendientes usando .env
  python migrar.py --env .env.local
  python migrar.py --estado        # lista aplicadas / pendientes
  python migrar.py --revertir 002  # ejecuta 002_*.down.sql y la desmarca

Cada migracion corre en UNA transaccion: si falla, no queda a medias.
La tabla schema_migraciones guarda cuales ya se aplicaron.
"""
import argparse, glob, os, sys
import psycopg2
from dotenv import dotenv_values

DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "migraciones")


def conectar(env_file):
    e = dotenv_values(env_file)
    return psycopg2.connect(
        host=e["DB_HOST"], port=e["DB_PORT"], dbname=e["DB_NAME"],
        user=e["DB_USER"], password=e["DB_PASSWORD"],
        sslmode=e.get("DB_SSLMODE", "require"), connect_timeout=15,
    )


def archivos_up():
    return sorted(f for f in glob.glob(os.path.join(DIR, "*.sql")) if not f.endswith(".down.sql"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--env", default=".env")
    ap.add_argument("--estado", action="store_true")
    ap.add_argument("--revertir", metavar="NNN")
    a = ap.parse_args()
    con = conectar(a.env)
    cur = con.cursor()
    cur.execute("""CREATE TABLE IF NOT EXISTS schema_migraciones (
        version VARCHAR(10) PRIMARY KEY, nombre TEXT NOT NULL,
        aplicada_en TIMESTAMPTZ NOT NULL DEFAULT NOW())""")
    # En Supabase toda tabla de public debe tener RLS (si no, la API publica la expone).
    cur.execute("ALTER TABLE schema_migraciones ENABLE ROW LEVEL SECURITY")
    con.commit()
    cur.execute("SELECT version FROM schema_migraciones")
    aplicadas = {r[0] for r in cur.fetchall()}

    if a.estado:
        for f in archivos_up():
            v = os.path.basename(f).split("_")[0]
            print(("APLICADA " if v in aplicadas else "PENDIENTE"), os.path.basename(f))
        return

    if a.revertir:
        down = glob.glob(os.path.join(DIR, f"{a.revertir}_*.down.sql"))
        if not down:
            sys.exit(f"No existe archivo .down.sql para {a.revertir}")
        try:
            cur.execute(open(down[0], encoding="utf-8").read())
            cur.execute("DELETE FROM schema_migraciones WHERE version=%s", (a.revertir,))
            con.commit(); print("REVERTIDA", a.revertir)
        except Exception as ex:
            con.rollback(); sys.exit(f"ERROR al revertir (sin cambios): {ex}")
        return

    for f in archivos_up():
        v = os.path.basename(f).split("_")[0]
        if v in aplicadas:
            continue
        try:
            cur.execute(open(f, encoding="utf-8").read())
            cur.execute("INSERT INTO schema_migraciones(version,nombre) VALUES (%s,%s)", (v, os.path.basename(f)))
            con.commit(); print("OK ", os.path.basename(f))
        except Exception as ex:
            con.rollback(); sys.exit(f"ERROR en {os.path.basename(f)} (sin cambios): {ex}")


if __name__ == "__main__":
    main()
