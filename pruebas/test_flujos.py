"""Pruebas de punta a punta: cuentas, ingreso, vacaciones y dias progresivos.

Ejecutar (con el backend de prueba levantado, ver run_prueba.py):
  API_URL=http://127.0.0.1:8002 ENV_FILE=.env.local python -m unittest pruebas.test_flujos -v

Crean un trabajador con prefijo 'ZZ' y lo borran al terminar. Usar contra la
BD LOCAL: log_auditoria es inalterable y quedaria con filas de prueba.
"""
import os, random, unittest, datetime as dt
import requests, psycopg2
from dotenv import dotenv_values

API = os.getenv("API_URL", "http://127.0.0.1:8002")
ENVF = os.getenv("ENV_FILE", ".env.local")
ADMIN = ("admin.rrhh@accaconcagua.cl", "Aconcagua2024!")


def dv(cuerpo: int) -> str:
    s, m = 0, 2
    for d in reversed(str(cuerpo)):
        s += int(d) * m; m = 2 if m == 7 else m + 1
    r = 11 - (s % 11)
    return "0" if r == 11 else "K" if r == 10 else str(r)


def rut_nuevo() -> str:
    c = random.randint(30_000_000, 39_999_999)
    return f"{c:,}".replace(",", ".") + "-" + dv(c)


def db():
    e = dotenv_values(ENVF)
    return psycopg2.connect(host=e["DB_HOST"], port=e["DB_PORT"], dbname=e["DB_NAME"], user=e["DB_USER"],
                            password=e["DB_PASSWORD"], sslmode=e.get("DB_SSLMODE", "require"))


def post(path, body=None, tok=None):
    h = {"Authorization": f"Bearer {tok}"} if tok else {}
    return requests.post(API + path, json=body, headers=h, timeout=30).json()

def put(path, body=None, tok=None):
    return requests.put(API + path, json=body, headers={"Authorization": f"Bearer {tok}"}, timeout=30).json()

def get(path, tok):
    return requests.get(API + path, headers={"Authorization": f"Bearer {tok}"}, timeout=30).json()

def login(c, p):
    return post("/login", {"correo": c, "contrasena": p})


def proximo_habil(desde, saltos=0):
    d = desde
    n = -1
    while True:
        if d.weekday() < 5:
            n += 1
            if n >= saltos: return d
        d += dt.timedelta(days=1)


def limpiar(correo):
    con = db(); c = con.cursor()
    c.execute("SELECT cuenta_id, persona_id FROM cuenta_acceso WHERE correo_institucional=%s", (correo,))
    fila = c.fetchone()
    if fila:
        cuenta_id, persona_id = fila
        c.execute("SELECT trabajador_id FROM trabajador WHERE persona_id=%s", (persona_id,))
        t = c.fetchone()
        if t:
            for tabla in ("solicitud_vacaciones", "saldo_vacaciones", "cotizaciones_previas", "contrato",
                          "compensacion_progresiva", "prevision_trabajador", "trabajador_dato_sensible"):
                c.execute(f"DELETE FROM {tabla} WHERE trabajador_id=%s", (t[0],))
            c.execute("DELETE FROM trabajador WHERE trabajador_id=%s", (t[0],))
        c.execute("DELETE FROM auditoria_acceso WHERE cuenta_id=%s", (cuenta_id,))
        c.execute("DELETE FROM verificacion_cuenta WHERE cuenta_id=%s", (cuenta_id,))
        c.execute("DELETE FROM solicitud_cuenta WHERE cuenta_id=%s", (cuenta_id,))
        c.execute("DELETE FROM cuenta_acceso WHERE cuenta_id=%s", (cuenta_id,))
        if persona_id: c.execute("DELETE FROM persona WHERE persona_id=%s", (persona_id,))
    con.commit(); con.close()


def limpiar_liq(correo):
    con = db(); c = con.cursor()
    c.execute("DELETE FROM liquidaciones_pdf WHERE trabajador_id IN (SELECT t.trabajador_id FROM trabajador t JOIN persona p USING(persona_id) WHERE p.correo_institucional=%s)", (correo,))
    con.commit(); con.close()
    limpiar(correo)


def datos_trabajador(correo, rut, ingreso="2005-03-01"):
    return {"correo_institucional": correo, "rut": rut, "primer_nombre": "ZZPrueba", "segundo_nombre": "",
            "apellido_paterno": "Automatica", "apellido_materno": "Test", "telefono": "+56911111111",
            "direccion": "Calle Falsa 123", "tipo_salud": "Fonasa", "afp": "AFP Capital", "cargo": "Tecnico de Informatica",
            "tipo_contrato": "Indefinido", "fecha_ingreso": ingreso, "sueldo_base": 900000, "jornada_semanal_horas": 44.0,
            "fecha_nacimiento": "1985-05-05"}


class BaseAdmin(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        r = login(*ADMIN)
        assert r.get("success"), f"No se pudo entrar como admin: {r}"
        cls.admin = r["access_token"]


class TestAcceso(BaseAdmin):
    def test_01_correo_inexistente_y_clave_mala_dan_el_mismo_mensaje(self):
        a = login("nadie.existe@accaconcagua.cl", "Cualquiera123")
        b = login(ADMIN[0], "ClaveIncorrecta1")
        self.assertFalse(a["success"]); self.assertFalse(b["success"])
        self.assertEqual(a["mensaje"], b["mensaje"], "se puede averiguar que correos existen")

    def test_02_errores_no_filtran_detalles_internos(self):
        r = login("a'b@x.cl", "x")
        self.assertNotIn("psycopg", str(r).lower()); self.assertNotIn("traceback", str(r).lower())

    def test_03_login_correcto_devuelve_rol_y_token(self):
        for u, rol in (("admin.rrhh", "admin"), ("edgar.guerra", "jefe"), ("bernardita.alonso", "usuario")):
            r = login(f"{u}@accaconcagua.cl", "Aconcagua2024!")
            self.assertTrue(r["success"], r); self.assertEqual(r["rol"], rol); self.assertTrue(r["access_token"])

    def test_04_rutas_protegidas_exigen_token(self):
        self.assertEqual(requests.get(API + "/admin/solicitudes-vacaciones", timeout=20).status_code, 401)
        usr = login("bernardita.alonso@accaconcagua.cl", "Aconcagua2024!")["access_token"]
        self.assertEqual(requests.get(API + "/admin/solicitudes-vacaciones",
                                      headers={"Authorization": f"Bearer {usr}"}, timeout=20).status_code, 403)

    def test_05_cors_no_acepta_origenes_ajenos(self):
        r = requests.options(API + "/login", headers={"Origin": "https://sitio-malicioso.example",
                                                      "Access-Control-Request-Method": "POST"}, timeout=20)
        self.assertNotEqual(r.headers.get("access-control-allow-origin"), "*")
        self.assertIsNone(r.headers.get("access-control-allow-origin") if "malicioso" not in str(r.headers.get("access-control-allow-origin")) else None)


class TestCuentas(BaseAdmin):
    def setUp(self):
        self.correo = f"zz.prueba{random.randint(1000,9999)}@accaconcagua.cl"; self.rut = rut_nuevo()
        limpiar(self.correo)

    def tearDown(self):
        limpiar(self.correo)

    def test_10_admin_crea_trabajador_y_el_primer_ingreso_obliga_a_cambiar_clave(self):
        r = post("/admin/crear-trabajador", datos_trabajador(self.correo, self.rut), self.admin)
        self.assertTrue(r["success"], r)
        ini = r["contrasena_inicial"]
        self.assertNotEqual(ini, "".join(ch for ch in self.rut.split("-")[0] if ch.isdigit())[:6], "clave inicial = digitos del RUT (predecible)")
        self.assertGreaterEqual(len(ini), 10)
        l = login(self.correo, ini)
        self.assertTrue(l["success"], l); self.assertTrue(l["debe_cambiar_contrasena"])
        # politica de contrasena
        mala = post("/cambiar-contrasena", {"contrasena_actual": ini, "contrasena_nueva": "soloLetrasAqui"}, l["access_token"])
        self.assertFalse(mala["success"])
        ok = post("/cambiar-contrasena", {"contrasena_actual": ini, "contrasena_nueva": "NuevaClave2026"}, l["access_token"])
        self.assertTrue(ok["success"], ok)
        self.assertFalse(login(self.correo, ini)["success"])
        l2 = login(self.correo, "NuevaClave2026")
        self.assertTrue(l2["success"]); self.assertFalse(l2["debe_cambiar_contrasena"])

    def test_11_no_permite_correo_ni_rut_duplicado(self):
        self.assertTrue(post("/admin/crear-trabajador", datos_trabajador(self.correo, self.rut), self.admin)["success"])
        self.assertFalse(post("/admin/crear-trabajador", datos_trabajador(self.correo, rut_nuevo()), self.admin)["success"])
        otro = f"zz.otro{random.randint(1000,9999)}@accaconcagua.cl"
        self.assertFalse(post("/admin/crear-trabajador", datos_trabajador(otro, self.rut), self.admin)["success"])
        limpiar(otro)

    def test_12_rechaza_correo_ajeno_al_dominio_y_rut_invalido(self):
        self.assertFalse(post("/admin/crear-trabajador", datos_trabajador("x@gmail.com", self.rut), self.admin)["success"])
        self.assertFalse(post("/admin/crear-trabajador", datos_trabajador(self.correo, "12.345.678-0"), self.admin)["success"])

    def test_13_bloqueo_tras_5_intentos_fallidos(self):
        post("/admin/crear-trabajador", datos_trabajador(self.correo, self.rut), self.admin)
        for _ in range(5): login(self.correo, "Incorrecta123")
        con = db(); c = con.cursor()
        c.execute("SELECT bloqueada_hasta IS NOT NULL FROM cuenta_acceso WHERE correo_institucional=%s", (self.correo,))
        self.assertTrue(c.fetchone()[0]); con.close()

    def test_14_registro_publico_con_aprobacion_del_admin(self):
        r = post("/registro", {"correo": self.correo, "contrasena": "sinNumeros"})
        self.assertFalse(r["success"], "debe exigir politica de contrasena")
        r = post("/registro", {"correo": self.correo, "contrasena": "MiClave2026"})
        self.assertTrue(r["success"], r); cod = r["codigo_vinculacion"]; cuenta_id = r["cuenta_id"]
        self.assertRegex(cod, r"^\d{6}$")
        l = login(self.correo, "MiClave2026")
        self.assertFalse(l["success"]); self.assertTrue(l.get("cuenta_pendiente"))
        body = datos_trabajador(self.correo, self.rut); body.pop("correo_institucional")
        body.update({"cuenta_id": cuenta_id, "codigo": "000000"})
        self.assertFalse(post("/admin/completar-cuenta", body, self.admin)["success"], "acepto un codigo incorrecto")
        body["codigo"] = cod
        ok = post("/admin/completar-cuenta", body, self.admin); self.assertTrue(ok["success"], ok)
        self.assertTrue(login(self.correo, "MiClave2026")["success"])

    def test_15_cada_acceso_queda_registrado(self):
        post("/admin/crear-trabajador", datos_trabajador(self.correo, self.rut), self.admin)
        login(self.correo, "mala1234"); 
        con = db(); c = con.cursor()
        c.execute("SELECT evento FROM auditoria_acceso WHERE correo=%s", (self.correo,))
        ev = {r[0] for r in c.fetchall()}; con.close()
        self.assertIn("login_fallido", ev); self.assertIn("cuenta_creada_admin", ev)

    def test_16_admin_restablece_contrasena_y_obliga_a_cambiarla(self):
        r = post("/admin/crear-trabajador", datos_trabajador(self.correo, self.rut), self.admin)
        self.assertTrue(r["success"], r)
        con = db(); c = con.cursor()
        c.execute("SELECT persona_id FROM persona WHERE correo_institucional=%s", (self.correo,))
        pid = c.fetchone()[0]; con.close()
        for _ in range(5): login(self.correo, "Mala12345")          # bloquea la cuenta
        rr = post("/admin/restablecer-contrasena", {"persona_id": pid}, self.admin)
        self.assertTrue(rr["success"], rr); temp = rr["contrasena_temporal"]
        self.assertNotEqual(temp, r["contrasena_inicial"])
        l = login(self.correo, temp)
        self.assertTrue(l["success"], f"no desbloqueo la cuenta: {l}"); self.assertTrue(l["debe_cambiar_contrasena"])
        # un trabajador comun no puede restablecer claves
        usr = login("bernardita.alonso@accaconcagua.cl", "Aconcagua2024!")["access_token"]
        self.assertEqual(requests.post(API + "/admin/restablecer-contrasena", json={"persona_id": pid},
                         headers={"Authorization": f"Bearer {usr}"}, timeout=20).status_code, 403)

    def test_17_configuracion_publica_y_salud(self):
        cfg = requests.get(API + "/configuracion-publica", timeout=20).json()
        self.assertIn("registro_publico", cfg); self.assertNotIn("secret", str(cfg).lower())
        self.assertEqual(requests.get(API + "/salud", timeout=20).json()["estado"], "ok")

    def test_18_directorio_de_personas_para_el_admin(self):
        r = post("/admin/crear-trabajador", datos_trabajador(self.correo, self.rut), self.admin)
        self.assertTrue(r["success"], r)
        todos = get("/buscar-empleados?todos=true", self.admin)
        self.assertTrue(todos["success"], todos)
        mio = [e for e in todos["empleados"] if e["rut"] == self.rut]
        self.assertEqual(len(mio), 1, "el directorio no lista a todo el personal")
        self.assertEqual(mio[0]["rol"], "usuario")
        est = {p["persona_id"]: p for p in get("/admin/personas-estado", self.admin)["personas"]}
        yo = est[mio[0]["id_empleado"]]
        self.assertTrue(yo["clave_temporal"], "una cuenta nueva debe figurar con clave temporal")
        self.assertFalse(yo["bloqueada"])
        usr = login("bernardita.alonso@accaconcagua.cl", "Aconcagua2024!")["access_token"]
        self.assertEqual(requests.get(API + "/admin/personas-estado", headers={"Authorization": f"Bearer {usr}"}, timeout=20).status_code, 403)


class TestVacaciones(BaseAdmin):
    @classmethod
    def setUpClass(cls):
        super().setUpClass()
        cls.correo = f"zz.vac{random.randint(1000,9999)}@accaconcagua.cl"; cls.rut = rut_nuevo()
        limpiar(cls.correo)
        r = post("/admin/crear-trabajador", datos_trabajador(cls.correo, cls.rut, "2010-01-04"), cls.admin)
        assert r["success"], r
        t = login(cls.correo, r["contrasena_inicial"])["access_token"]
        post("/cambiar-contrasena", {"contrasena_actual": r["contrasena_inicial"], "contrasena_nueva": "ClaveVac2026"}, t)
        cls.tok = login(cls.correo, "ClaveVac2026")["access_token"]

    @classmethod
    def tearDownClass(cls):
        limpiar(cls.correo)

    def sol(self, ini, fin, tipo="normal", dias=1):
        return post("/solicitar-vacaciones", {"fecha_inicio": ini.isoformat(), "fecha_fin": fin.isoformat(),
                                              "dias_habiles": dias, "tipo_dias": tipo}, self.tok)

    def borrar_solicitudes(self):
        con = db(); c = con.cursor()
        c.execute("DELETE FROM solicitud_vacaciones WHERE trabajador_id=(SELECT t.trabajador_id FROM trabajador t JOIN persona p USING(persona_id) WHERE p.correo_institucional=%s)", (self.correo,))
        con.commit(); con.close()

    def setUp(self):
        self.borrar_solicitudes()

    def test_20_balance_calcula_dias(self):
        b = get("/mi-balance-vacaciones", self.tok)
        self.assertTrue(b["success"], b); self.assertGreater(b["dias_disponibles"], 0)

    def test_21_fechas_invalidas_se_rechazan(self):
        hoy = dt.date.today(); lu = proximo_habil(hoy + dt.timedelta(days=7))
        self.assertFalse(self.sol(lu + dt.timedelta(days=3), lu)["success"], "fin antes que inicio")
        self.assertFalse(self.sol(hoy - dt.timedelta(days=10), hoy - dt.timedelta(days=9))["success"], "fecha en el pasado")
        sabado = lu + dt.timedelta(days=(5 - lu.weekday()))
        self.assertFalse(self.sol(sabado, sabado + dt.timedelta(days=2))["success"], "inicio en fin de semana")
        r = post("/solicitar-vacaciones", {"fecha_inicio": "no-es-fecha", "fecha_fin": "x", "dias_habiles": 1, "tipo_dias": "normal"}, self.tok)
        self.assertFalse(r["success"])

    def test_22_el_servidor_calcula_los_dias_habiles(self):
        lu = proximo_habil(dt.date.today() + dt.timedelta(days=30))
        lu = lu - dt.timedelta(days=lu.weekday())             # lunes
        r = self.sol(lu, lu + dt.timedelta(days=6), dias=99)    # lun..dom (con 99 mentido)
        self.assertTrue(r["success"], r)
        self.assertEqual(r["dias_habiles"], 5, "uso el numero enviado por el cliente")

    def test_23_no_permite_solapar_solicitudes(self):
        lu = proximo_habil(dt.date.today() + dt.timedelta(days=40)); lu = lu - dt.timedelta(days=lu.weekday())
        self.assertTrue(self.sol(lu, lu + dt.timedelta(days=2))["success"])
        r = self.sol(lu + dt.timedelta(days=1), lu + dt.timedelta(days=3))
        self.assertFalse(r["success"], "permitio solicitudes que se cruzan"); self.assertIn("cruza", r["mensaje"])

    def test_24_pendientes_reservan_saldo(self):
        disp = get("/mi-balance-vacaciones", self.tok)["dias_disponibles"]
        lu = proximo_habil(dt.date.today() + dt.timedelta(days=60)); lu = lu - dt.timedelta(days=lu.weekday())
        # pide casi todo el saldo en semanas completas separadas y luego intenta pasarse
        usados, semana = 0, 0
        while usados + 5 <= disp:
            ini = lu + dt.timedelta(weeks=2 * semana)
            self.assertTrue(self.sol(ini, ini + dt.timedelta(days=4))["success"]); usados += 5; semana += 1
        extra_ini = lu + dt.timedelta(weeks=2 * semana)
        r = self.sol(extra_ini, extra_ini + dt.timedelta(days=4))
        self.assertFalse(r["success"], f"supero el saldo ({disp}) con pendientes: {r}")

    def test_25_aprobar_descuenta_saldo_y_no_se_decide_dos_veces(self):
        antes = get("/mi-balance-vacaciones", self.tok)["dias_disponibles"]
        lu = proximo_habil(dt.date.today() + dt.timedelta(days=100)); lu = lu - dt.timedelta(days=lu.weekday())
        self.assertTrue(self.sol(lu, lu + dt.timedelta(days=2))["success"])
        lista = get("/mis-solicitudes-vacaciones", self.tok)["solicitudes"]
        sid = lista[0]["id_solicitud"]
        self.assertFalse(put(f"/admin/solicitudes-vacaciones/{sid}", {"estado": "Rechazada", "observacion": "corto"}, self.admin)["success"], "rechazo sin motivo")
        ok = put(f"/admin/solicitudes-vacaciones/{sid}", {"estado": "Aprobada", "observacion": ""}, self.admin)
        self.assertTrue(ok["success"], ok)
        despues = get("/mi-balance-vacaciones", self.tok)["dias_disponibles"]
        self.assertEqual(antes - 3, despues, "no descontó 3 días")
        self.assertFalse(put(f"/admin/solicitudes-vacaciones/{sid}", {"estado": "Rechazada", "observacion": "otra decision tardia"}, self.admin)["success"])

    def test_26_dias_progresivos_se_descuentan_al_usarlos(self):
        # 10 anios de cotizaciones previas + ingreso 2010 => beneficio desde 2013, con acumulados varios
        con = db(); c = con.cursor()
        c.execute("UPDATE trabajador SET meses_cotizados_previos=120 WHERE persona_id=(SELECT persona_id FROM persona WHERE correo_institucional=%s)", (self.correo,))
        con.commit(); con.close()
        b = get("/mi-balance-vacaciones", self.tok)
        prog0 = b.get("dias_progresivos")
        self.assertIsNotNone(prog0, f"el balance no informa dias progresivos: {list(b)}")
        self.assertGreaterEqual(prog0, 2, b)
        lu = proximo_habil(dt.date.today() + dt.timedelta(days=150)); lu = lu - dt.timedelta(days=lu.weekday())
        self.assertTrue(self.sol(lu, lu + dt.timedelta(days=1), "progresivo")["success"])      # 2 dias
        sid = get("/mis-solicitudes-vacaciones", self.tok)["solicitudes"][0]["id_solicitud"]
        self.assertTrue(put(f"/admin/solicitudes-vacaciones/{sid}", {"estado": "Aprobada", "observacion": ""}, self.admin)["success"])
        b2 = get("/mi-balance-vacaciones", self.tok)
        prog1 = b2.get("dias_progresivos")
        self.assertEqual(prog0 - 2, prog1, "los dias progresivos aprobados no se descuentan del balance")
        # y no se pueden volver a pedir los mismos
        lu2 = lu + dt.timedelta(weeks=4)
        fin = proximo_habil(lu2, saltos=prog1)          # prog1 + 1 dias habiles
        r = self.sol(lu2, fin, "progresivo")
        self.assertFalse(r["success"], "permitio pedir mas progresivos de los disponibles")

    def test_27_feriados_se_consultan_y_el_admin_los_agrega(self):
        f = get("/feriados?anio=2026", self.tok)
        self.assertTrue(f["success"]); self.assertGreater(len(f["feriados"]), 5)
        self.assertEqual(requests.post(API + "/admin/feriados", json={"fecha": "2099-01-01", "descripcion": "x"},
                         headers={"Authorization": f"Bearer {self.tok}"}, timeout=20).status_code, 403)
        self.assertFalse(post("/admin/feriados", {"fecha": "31-12-2099", "descripcion": "Año nuevo"}, self.admin)["success"])
        # un feriado nuevo cambia el conteo de dias habiles del servidor
        lu = proximo_habil(dt.date.today() + dt.timedelta(days=200)); lu = lu - dt.timedelta(days=lu.weekday())
        self.assertTrue(post("/admin/feriados", {"fecha": (lu + dt.timedelta(days=2)).isoformat(), "descripcion": "Feriado de prueba"}, self.admin)["success"])
        try:
            r = self.sol(lu, lu + dt.timedelta(days=4))
            self.assertTrue(r["success"], r); self.assertEqual(r["dias_habiles"], 4, "no descontó el feriado nuevo")
        finally:
            con = db(); c = con.cursor()
            c.execute("DELETE FROM feriado WHERE descripcion='Feriado de prueba'"); con.commit(); con.close()

    def test_28_compensacion_progresiva_no_se_paga_dos_veces(self):
        con = db(); c = con.cursor()
        c.execute("UPDATE trabajador SET meses_cotizados_previos=120 WHERE persona_id=(SELECT persona_id FROM persona WHERE correo_institucional=%s)", (self.correo,))
        c.execute("DELETE FROM compensacion_progresiva WHERE trabajador_id=(SELECT t.trabajador_id FROM trabajador t JOIN persona p USING(persona_id) WHERE p.correo_institucional=%s)", (self.correo,))
        c.execute("UPDATE saldo_vacaciones SET dias_vendidos=0 WHERE trabajador_id=(SELECT t.trabajador_id FROM trabajador t JOIN persona p USING(persona_id) WHERE p.correo_institucional=%s)", (self.correo,))
        con.commit(); con.close()
        disp = get("/mi-balance-vacaciones", self.tok)["dias_progresivos"]
        self.assertGreaterEqual(disp, 3)
        body = lambda n: {"dias_a_compensar": n, "monto_calculado": 1}
        r = post("/solicitar-compensacion-progresiva", body(disp + 1), self.tok)
        self.assertFalse(r["success"], "permitio compensar mas de lo disponible")
        r = post("/solicitar-compensacion-progresiva", body(disp), self.tok)
        self.assertTrue(r["success"], r); cid = r["compensacion_id"]
        # pendiente: reserva los dias (no se puede pedir vacaciones progresivas con ellos)
        lu = proximo_habil(dt.date.today() + dt.timedelta(days=250)); lu = lu - dt.timedelta(days=lu.weekday())
        self.assertFalse(self.sol(lu, lu, "progresivo")["success"], "los dias reservados por una compensacion pendiente se pueden usar")
        ok = put(f"/aprobar-compensacion/{cid}", {"estado": "Aprobada", "observacion": ""}, self.admin)
        self.assertTrue(ok["success"], ok)
        self.assertEqual(get("/mi-balance-vacaciones", self.tok)["dias_progresivos"], 0)
        again = post("/solicitar-compensacion-progresiva", body(1), self.tok)
        self.assertFalse(again["success"], "se pudieron compensar de nuevo dias ya pagados")

    def test_29_el_trabajador_puede_cancelar_sus_solicitudes(self):
        base = get("/mi-balance-vacaciones", self.tok)["dias_disponibles"]
        lu = proximo_habil(dt.date.today() + dt.timedelta(days=300)); lu = lu - dt.timedelta(days=lu.weekday())
        # pendiente: cancelar libera la reserva
        self.assertTrue(self.sol(lu, lu + dt.timedelta(days=1))["success"])
        sid = get("/mis-solicitudes-vacaciones", self.tok)["solicitudes"][0]
        self.assertTrue(sid["puede_cancelar"])
        r = put(f"/solicitud-vacaciones/{sid['id_solicitud']}/cancelar", None, self.tok)
        self.assertTrue(r["success"], r)
        self.assertTrue(self.sol(lu, lu + dt.timedelta(days=1))["success"], "la reserva no se libero al cancelar")
        # aprobada y futura: cancelar devuelve los dias al saldo
        sid = get("/mis-solicitudes-vacaciones", self.tok)["solicitudes"][0]["id_solicitud"]
        self.assertTrue(put(f"/admin/solicitudes-vacaciones/{sid}", {"estado": "Aprobada", "observacion": ""}, self.admin)["success"])
        self.assertEqual(get("/mi-balance-vacaciones", self.tok)["dias_disponibles"], base - 2)
        self.assertTrue(put(f"/solicitud-vacaciones/{sid}/cancelar", None, self.tok)["success"])
        self.assertEqual(get("/mi-balance-vacaciones", self.tok)["dias_disponibles"], base, "no devolvio los dias")
        # no se puede cancelar dos veces, ni la de otra persona
        self.assertFalse(put(f"/solicitud-vacaciones/{sid}/cancelar", None, self.tok)["success"])
        otro = login("bernardita.alonso@accaconcagua.cl", "Aconcagua2024!")["access_token"]
        self.assertFalse(put(f"/solicitud-vacaciones/{sid}/cancelar", None, otro)["success"])

    def test_30_el_admin_ve_el_mismo_saldo_progresivo_que_el_trabajador(self):
        con = db(); c = con.cursor()
        c.execute("UPDATE trabajador SET meses_cotizados_previos=120 WHERE persona_id=(SELECT persona_id FROM persona WHERE correo_institucional=%s)", (self.correo,))
        c.execute("UPDATE saldo_vacaciones SET dias_vendidos=0, dias_progresivos=0 WHERE trabajador_id=(SELECT t.trabajador_id FROM trabajador t JOIN persona p USING(persona_id) WHERE p.correo_institucional=%s)", (self.correo,))
        c.execute("DELETE FROM compensacion_progresiva WHERE trabajador_id=(SELECT t.trabajador_id FROM trabajador t JOIN persona p USING(persona_id) WHERE p.correo_institucional=%s)", (self.correo,))
        con.commit(); con.close()
        saldo = get("/mi-balance-vacaciones", self.tok)["dias_progresivos"]
        lu = proximo_habil(dt.date.today() + dt.timedelta(days=330)); lu = lu - dt.timedelta(days=lu.weekday())
        self.assertTrue(self.sol(lu, lu, "progresivo")["success"])
        lista = get("/admin/solicitudes-vacaciones?estado=Pendiente", self.admin)["solicitudes"]
        mia = [s for s in lista if s["rut"] == self.rut][0]
        self.assertEqual(mia["saldo_actual"], saldo, "el admin ve un saldo progresivo distinto al del trabajador")
        self.assertEqual(mia["saldo_despues"], saldo - 1)


class TestLiquidaciones(BaseAdmin):
    @classmethod
    def setUpClass(cls):
        super().setUpClass()
        cls.correo = f"zz.liq{random.randint(1000,9999)}@accaconcagua.cl"; cls.rut = rut_nuevo()
        limpiar_liq(cls.correo)
        r = post("/admin/crear-trabajador", datos_trabajador(cls.correo, cls.rut, "2020-01-06"), cls.admin)
        assert r["success"], r
        t = login(cls.correo, r["contrasena_inicial"])["access_token"]
        post("/cambiar-contrasena", {"contrasena_actual": r["contrasena_inicial"], "contrasena_nueva": "ClaveLiq2026"}, t)
        cls.tok = login(cls.correo, "ClaveLiq2026")["access_token"]
        con = db(); c = con.cursor()
        c.execute("SELECT t.trabajador_id FROM trabajador t JOIN persona p USING(persona_id) WHERE p.correo_institucional=%s", (cls.correo,))
        tid = c.fetchone()[0]
        for periodo, disp, cod in (("202610", True, "ZZLIQ0000001"), ("202609", False, "ZZLIQ0000002")):
            c.execute("""INSERT INTO liquidaciones_pdf (periodo, nombre_archivo, archivo_pdf, tamano_bytes, codigo_verificacion, disponible, trabajador_id)
                         VALUES (%s, %s, %s, %s, %s, %s, %s)""", (periodo, f"liq_{periodo}.pdf", psycopg2.Binary(b"%PDF-1.4 prueba"), 15, cod, disp, tid))
        con.commit(); con.close()

    @classmethod
    def tearDownClass(cls):
        limpiar_liq(cls.correo)

    def test_40_la_lista_informa_cual_esta_disponible(self):
        r = get("/mis-liquidaciones", self.tok)
        self.assertTrue(r["success"], r)
        por = {l["periodo_codigo"]: l for l in r["liquidaciones"]}
        self.assertEqual(por["202610"]["periodo"], "Octubre 2026")
        self.assertTrue(por["202610"]["disponible"]); self.assertFalse(por["202609"]["disponible"])
        self.assertEqual([l["periodo_codigo"] for l in r["liquidaciones"]], ["202610", "202609"], "no viene ordenada de la mas nueva")

    def test_41_una_liquidacion_no_disponible_no_se_descarga_y_la_otra_si(self):
        lista = get("/mis-liquidaciones", self.tok)["liquidaciones"]
        ok_id = [l["id"] for l in lista if l["disponible"]][0]
        no_id = [l["id"] for l in lista if not l["disponible"]][0]
        a = requests.get(API + f"/descargar-liquidacion/{ok_id}", headers={"Authorization": f"Bearer {self.tok}"}, timeout=20)
        self.assertEqual(a.status_code, 200); self.assertIn("pdf", a.headers.get("content-type", ""))
        b = requests.get(API + f"/descargar-liquidacion/{no_id}", headers={"Authorization": f"Bearer {self.tok}"}, timeout=20)
        self.assertIn(b.status_code, (403, 404))

    def test_42_un_trabajador_no_descarga_la_liquidacion_de_otro(self):
        lista = get("/mis-liquidaciones", self.tok)["liquidaciones"]
        ajeno = login("bernardita.alonso@accaconcagua.cl", "Aconcagua2024!")["access_token"]
        r = requests.get(API + f"/descargar-liquidacion/{lista[0]['id']}", headers={"Authorization": f"Bearer {ajeno}"}, timeout=20)
        self.assertIn(r.status_code, (403, 404))


if __name__ == "__main__":
    unittest.main(verbosity=2)
