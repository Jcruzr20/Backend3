"""Carga los feriados de un año en la plataforma usando POST /admin/feriados.

SIN --aplicar solo MUESTRA la lista (revisala contra el calendario oficial:
un feriado mal cargado altera los dias de vacaciones que se descuentan).

  python cargar_feriados.py --anio 2027                       # solo muestra
  FERIADOS_CLAVE='...' python cargar_feriados.py --anio 2027 --aplicar \
        --api http://127.0.0.1:8001 --correo admin.rrhh@accaconcagua.cl

Fuente por defecto: https://api.boostr.cl/holidays/<anio>.json (tercero, sin
clave). La API del gobierno apis.digital.gob.cl/fl/ ya no responde.
"""
import argparse, os, sys
import requests

ap = argparse.ArgumentParser()
ap.add_argument("--anio", type=int, required=True)
ap.add_argument("--fuente", default="https://api.boostr.cl/holidays/{anio}.json")
ap.add_argument("--aplicar", action="store_true")
ap.add_argument("--api", default="http://127.0.0.1:8001")
ap.add_argument("--correo", default="")
a = ap.parse_args()

r = requests.get(a.fuente.format(anio=a.anio), timeout=20)
r.raise_for_status()
datos = r.json().get("data", [])
if not datos:
    sys.exit("La fuente no devolvio feriados.")
print(f"Feriados {a.anio} segun la fuente ({len(datos)}):")
for d in datos:
    print(f"  {d['date']}  {d['title']}" + ("  (irrenunciable)" if d.get("inalienable") else ""))

if not a.aplicar:
    print("\nNo se aplico nada. Verifica la lista y vuelve a correr con --aplicar.")
    sys.exit(0)

clave = os.getenv("FERIADOS_CLAVE")
if not (a.correo and clave):
    sys.exit("Para --aplicar indica --correo y la variable de entorno FERIADOS_CLAVE (clave del admin).")
tok = requests.post(f"{a.api}/login", json={"correo": a.correo, "contrasena": clave}, timeout=20).json()
if not tok.get("success"):
    sys.exit("No se pudo iniciar sesion como admin.")
h = {"Authorization": f"Bearer {tok['access_token']}"}
ok = 0
for d in datos:
    res = requests.post(f"{a.api}/admin/feriados", json={"fecha": d["date"], "descripcion": d["title"]}, headers=h, timeout=20).json()
    ok += bool(res.get("success"))
    if not res.get("success"):
        print("  ERROR", d["date"], res.get("mensaje"))
print(f"Aplicados {ok} de {len(datos)}.")
