--
-- PostgreSQL database dump
--

\restrict N3w9FYZRhsCfyiNRCBrovwRBjseNvnIUNf8dxplIikkwRjHd9sKP1nWokIFdTWK

-- Dumped from database version 18.3
-- Dumped by pg_dump version 18.3

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: public; Type: SCHEMA; Schema: -; Owner: -
--



--
-- Name: SCHEMA public; Type: COMMENT; Schema: -; Owner: -
--



--
-- Name: bloquear_modificacion_log(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.bloquear_modificacion_log() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    RAISE EXCEPTION 'Los registros de auditoria son inalterables: no se permite % en esta tabla', TG_OP;
END;
$$;


--
-- Name: sync_dato_sensible(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.sync_dato_sensible() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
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
END; $$;


--
-- Name: sync_prevision(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.sync_prevision() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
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
END; $$;


--
-- Name: sync_solicitud_cuenta(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.sync_solicitud_cuenta() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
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
END; $$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: administrador; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.administrador (
    administrador_id integer NOT NULL,
    persona_id integer NOT NULL
);


--
-- Name: administrador_administrador_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.administrador_administrador_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: administrador_administrador_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.administrador_administrador_id_seq OWNED BY public.administrador.administrador_id;


--
-- Name: anticipo_sueldo; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.anticipo_sueldo (
    anticipo_id integer NOT NULL,
    monto_clp numeric(12,2) NOT NULL,
    periodo character varying(7),
    folio_autorizacion character varying(50),
    estado character varying(20) DEFAULT 'pendiente'::character varying,
    tipo_anticipo character varying(20) NOT NULL,
    trabajador_id integer NOT NULL,
    liquidacion_id integer,
    aprobado_por integer,
    CONSTRAINT anticipo_sueldo_tipo_anticipo_check CHECK (((tipo_anticipo)::text = ANY (ARRAY[('ordinario'::character varying)::text, ('excepcional'::character varying)::text])))
);


--
-- Name: anticipo_sueldo_anticipo_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.anticipo_sueldo_anticipo_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: anticipo_sueldo_anticipo_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.anticipo_sueldo_anticipo_id_seq OWNED BY public.anticipo_sueldo.anticipo_id;


--
-- Name: aplicacion_bono_regla; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.aplicacion_bono_regla (
    aplicacion_id integer NOT NULL,
    bono_id integer NOT NULL,
    trabajador_id integer NOT NULL,
    periodo character varying(7) NOT NULL,
    cumple_condicion boolean NOT NULL,
    monto_aplicado numeric(12,2) DEFAULT 0 NOT NULL,
    fecha_registro timestamp without time zone DEFAULT now(),
    registrado_por integer
);


--
-- Name: aplicacion_bono_regla_aplicacion_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.aplicacion_bono_regla_aplicacion_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: aplicacion_bono_regla_aplicacion_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.aplicacion_bono_regla_aplicacion_id_seq OWNED BY public.aplicacion_bono_regla.aplicacion_id;


--
-- Name: asignacion_no_imponible; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.asignacion_no_imponible (
    asignacion_id integer NOT NULL,
    trabajador_id integer NOT NULL,
    concepto character varying(30) NOT NULL,
    monto_total_mensual numeric(12,2) NOT NULL,
    dias_periodo integer NOT NULL,
    monto_exento numeric(12,2) NOT NULL,
    monto_excedente numeric(12,2) DEFAULT 0 NOT NULL,
    periodo character varying(7) NOT NULL,
    fecha_registro timestamp without time zone DEFAULT now(),
    registrado_por integer,
    CONSTRAINT asignacion_no_imponible_concepto_check CHECK (((concepto)::text = ANY (ARRAY[('Movilizacion'::character varying)::text, ('Colacion'::character varying)::text]))),
    CONSTRAINT asignacion_no_imponible_dias_periodo_check CHECK (((dias_periodo >= 1) AND (dias_periodo <= 31))),
    CONSTRAINT asignacion_no_imponible_monto_total_mensual_check CHECK ((monto_total_mensual > (0)::numeric))
);


--
-- Name: asignacion_no_imponible_asignacion_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.asignacion_no_imponible_asignacion_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: asignacion_no_imponible_asignacion_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.asignacion_no_imponible_asignacion_id_seq OWNED BY public.asignacion_no_imponible.asignacion_id;


--
-- Name: asistencia; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.asistencia (
    asistencia_id integer NOT NULL,
    fecha date NOT NULL,
    estado_dia character varying(30),
    hora_entrada time without time zone,
    hora_salida time without time zone,
    dias_inasistencia integer DEFAULT 0,
    periodo character varying(7),
    semana_corrida boolean DEFAULT false,
    trabajador_id integer NOT NULL,
    feriado_id integer
);


--
-- Name: asistencia_asistencia_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.asistencia_asistencia_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: asistencia_asistencia_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.asistencia_asistencia_id_seq OWNED BY public.asistencia.asistencia_id;


--
-- Name: auditoria_acceso; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.auditoria_acceso (
    acceso_id bigint NOT NULL,
    cuenta_id integer,
    correo character varying(100),
    evento character varying(30) NOT NULL,
    ip character varying(45),
    detalle text,
    creado_en timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT auditoria_acceso_evento_check CHECK (((evento)::text = ANY (ARRAY[('login_ok'::character varying)::text, ('login_fallido'::character varying)::text, ('cuenta_bloqueada'::character varying)::text, ('cuenta_pendiente'::character varying)::text, ('cambio_contrasena'::character varying)::text, ('logout'::character varying)::text, ('registro'::character varying)::text, ('cuenta_creada_admin'::character varying)::text])))
);


--
-- Name: auditoria_acceso_acceso_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.auditoria_acceso_acceso_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: auditoria_acceso_acceso_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.auditoria_acceso_acceso_id_seq OWNED BY public.auditoria_acceso.acceso_id;


--
-- Name: auditoria_bono_descuento; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.auditoria_bono_descuento (
    auditoria_id integer NOT NULL,
    administrador_id integer NOT NULL,
    nombre_administrador_historico character varying(120) CONSTRAINT auditoria_bono_descuento_nombre_administrador_historic_not_null NOT NULL,
    rut_administrador_historico character varying(12) NOT NULL,
    fecha_hora timestamp without time zone DEFAULT now(),
    trabajador_id integer NOT NULL,
    rut_trabajador_historico character varying(12) NOT NULL,
    tipo_ajuste character varying(20) NOT NULL,
    concepto character varying(100) NOT NULL,
    monto_clp integer NOT NULL,
    CONSTRAINT auditoria_bono_descuento_tipo_ajuste_check CHECK (((tipo_ajuste)::text = ANY (ARRAY[('Bono'::character varying)::text, ('Descuento'::character varying)::text])))
);


--
-- Name: auditoria_bono_descuento_auditoria_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.auditoria_bono_descuento_auditoria_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: auditoria_bono_descuento_auditoria_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.auditoria_bono_descuento_auditoria_id_seq OWNED BY public.auditoria_bono_descuento.auditoria_id;


--
-- Name: bono_excepcional; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bono_excepcional (
    bono_id integer NOT NULL,
    trabajador_id integer NOT NULL,
    concepto character varying(100) NOT NULL,
    monto_clp numeric(12,2) NOT NULL,
    clasificacion character varying(30) NOT NULL,
    periodo character varying(7) NOT NULL,
    fecha_registro timestamp without time zone DEFAULT now(),
    registrado_por integer,
    CONSTRAINT bono_excepcional_clasificacion_check CHECK (((clasificacion)::text = ANY (ARRAY[('Imponible'::character varying)::text, ('No imponible'::character varying)::text]))),
    CONSTRAINT bono_excepcional_monto_clp_check CHECK ((monto_clp > (0)::numeric))
);


--
-- Name: bono_excepcional_bono_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.bono_excepcional_bono_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: bono_excepcional_bono_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.bono_excepcional_bono_id_seq OWNED BY public.bono_excepcional.bono_id;


--
-- Name: bono_imponible; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bono_imponible (
    bono_id integer NOT NULL,
    trabajador_id integer NOT NULL,
    tipo_bono character varying(50) NOT NULL,
    concepto_otros character varying(100),
    monto_clp numeric(12,2) NOT NULL,
    periodo character varying(7) NOT NULL,
    fecha_registro timestamp without time zone DEFAULT now(),
    registrado_por integer,
    CONSTRAINT bono_imponible_monto_clp_check CHECK ((monto_clp > (0)::numeric)),
    CONSTRAINT bono_imponible_tipo_bono_check CHECK (((tipo_bono)::text = ANY (ARRAY[('Bonificacion'::character varying)::text, ('Bonificacion de Produccion'::character varying)::text, ('Bonificacion por Turno'::character varying)::text, ('Otros'::character varying)::text])))
);


--
-- Name: bono_imponible_bono_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.bono_imponible_bono_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: bono_imponible_bono_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.bono_imponible_bono_id_seq OWNED BY public.bono_imponible.bono_id;


--
-- Name: bono_regla; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bono_regla (
    bono_id integer NOT NULL,
    nombre_concepto character varying(100),
    condicion_texto text,
    monto_fijo_clp numeric(12,2),
    porcentaje_base numeric(5,2),
    clasificacion character varying(30),
    activo boolean DEFAULT true,
    concepto_id integer,
    CONSTRAINT bono_regla_clasificacion_check CHECK (((clasificacion)::text = ANY (ARRAY[('Imponible'::character varying)::text, ('No imponible'::character varying)::text]))),
    CONSTRAINT chk_monto_o_porcentaje CHECK ((((monto_fijo_clp IS NOT NULL) AND (monto_fijo_clp > (0)::numeric) AND (porcentaje_base IS NULL)) OR ((porcentaje_base IS NOT NULL) AND (porcentaje_base >= 0.01) AND (porcentaje_base <= (100)::numeric) AND (monto_fijo_clp IS NULL))))
);


--
-- Name: bono_regla_bono_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.bono_regla_bono_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: bono_regla_bono_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.bono_regla_bono_id_seq OWNED BY public.bono_regla.bono_id;


--
-- Name: calculo_atraso; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.calculo_atraso (
    calculo_atraso_id integer NOT NULL,
    minutos_atraso integer DEFAULT 0,
    asistencia_id integer NOT NULL
);


--
-- Name: calculo_atraso_calculo_atraso_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.calculo_atraso_calculo_atraso_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: calculo_atraso_calculo_atraso_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.calculo_atraso_calculo_atraso_id_seq OWNED BY public.calculo_atraso.calculo_atraso_id;


--
-- Name: calculo_horas; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.calculo_horas (
    calculo_id integer NOT NULL,
    monto_clp numeric(12,2) NOT NULL,
    horas_id integer NOT NULL
);


--
-- Name: calculo_horas_calculo_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.calculo_horas_calculo_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: calculo_horas_calculo_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.calculo_horas_calculo_id_seq OWNED BY public.calculo_horas.calculo_id;


--
-- Name: calculo_monto_honorario; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.calculo_monto_honorario (
    calculo_monto_id integer NOT NULL,
    monto_retencion numeric(12,2) NOT NULL,
    honorario_liquido numeric(12,2) NOT NULL,
    liquidacion_honorario_id integer NOT NULL
);


--
-- Name: calculo_monto_honorario_calculo_monto_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.calculo_monto_honorario_calculo_monto_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: calculo_monto_honorario_calculo_monto_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.calculo_monto_honorario_calculo_monto_id_seq OWNED BY public.calculo_monto_honorario.calculo_monto_id;


--
-- Name: calculo_monto_no_imponible; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.calculo_monto_no_imponible (
    calculo_monto_id integer NOT NULL,
    monto_exento numeric(12,2) NOT NULL,
    monto_excedente numeric(12,2) DEFAULT 0 NOT NULL,
    asignacion_id integer NOT NULL
);


--
-- Name: calculo_monto_no_imponible_calculo_monto_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.calculo_monto_no_imponible_calculo_monto_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: calculo_monto_no_imponible_calculo_monto_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.calculo_monto_no_imponible_calculo_monto_id_seq OWNED BY public.calculo_monto_no_imponible.calculo_monto_id;


--
-- Name: calculo_monto_proporcional; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.calculo_monto_proporcional (
    calculo_monto_id integer NOT NULL,
    monto_proporcional numeric(12,2) NOT NULL,
    calculo_id integer NOT NULL
);


--
-- Name: calculo_monto_proporcional_calculo_monto_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.calculo_monto_proporcional_calculo_monto_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: calculo_monto_proporcional_calculo_monto_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.calculo_monto_proporcional_calculo_monto_id_seq OWNED BY public.calculo_monto_proporcional.calculo_monto_id;


--
-- Name: calculo_proporcional; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.calculo_proporcional (
    calculo_id integer NOT NULL,
    trabajador_id integer NOT NULL,
    dias_trabajados integer NOT NULL,
    sueldo_diario numeric(12,4) NOT NULL,
    monto_proporcional numeric(12,2) NOT NULL,
    colacion_proporcional numeric(10,2),
    locomocion_proporcional numeric(10,2),
    periodo character varying(7) NOT NULL,
    motivo character varying(20) NOT NULL,
    fecha_registro timestamp without time zone DEFAULT now(),
    registrado_por integer,
    CONSTRAINT calculo_proporcional_dias_trabajados_check CHECK (((dias_trabajados >= 1) AND (dias_trabajados <= 30))),
    CONSTRAINT calculo_proporcional_motivo_check CHECK (((motivo)::text = ANY (ARRAY[('Ingreso'::character varying)::text, ('Egreso'::character varying)::text])))
);


--
-- Name: calculo_proporcional_calculo_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.calculo_proporcional_calculo_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: calculo_proporcional_calculo_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.calculo_proporcional_calculo_id_seq OWNED BY public.calculo_proporcional.calculo_id;


--
-- Name: certificados_afp; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.certificados_afp (
    id integer NOT NULL,
    nombre_archivo character varying(100),
    archivo_pdf bytea NOT NULL,
    tamano_bytes integer,
    fecha_subida timestamp without time zone DEFAULT now(),
    trabajador_id integer,
    subido_por integer
);


--
-- Name: certificados_afp_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.certificados_afp_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: certificados_afp_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.certificados_afp_id_seq OWNED BY public.certificados_afp.id;


--
-- Name: compensacion_progresiva; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.compensacion_progresiva (
    compensacion_id integer NOT NULL,
    trabajador_id integer NOT NULL,
    dias_compensados integer NOT NULL,
    monto_clp numeric(12,2) NOT NULL,
    estado character varying(20) DEFAULT 'pendiente'::character varying NOT NULL,
    fecha_solicitud timestamp without time zone DEFAULT now(),
    fecha_decision timestamp without time zone,
    observacion text,
    aprobado_por integer,
    CONSTRAINT compensacion_progresiva_dias_compensados_check CHECK ((dias_compensados >= 1)),
    CONSTRAINT compensacion_progresiva_estado_check CHECK (((estado)::text = ANY (ARRAY[('pendiente'::character varying)::text, ('aprobado'::character varying)::text, ('rechazado'::character varying)::text]))),
    CONSTRAINT compensacion_progresiva_monto_clp_check CHECK ((monto_clp > (0)::numeric))
);


--
-- Name: compensacion_progresiva_compensacion_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.compensacion_progresiva_compensacion_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: compensacion_progresiva_compensacion_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.compensacion_progresiva_compensacion_id_seq OWNED BY public.compensacion_progresiva.compensacion_id;


--
-- Name: concepto_remuneracion; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.concepto_remuneracion (
    concepto_id integer NOT NULL,
    nombre character varying(100) NOT NULL,
    tipo character varying(30),
    clasificacion character varying(30),
    descripcion text,
    activo boolean DEFAULT true,
    es_base boolean DEFAULT false,
    fecha_modificacion timestamp without time zone DEFAULT now(),
    modificado_por integer,
    CONSTRAINT concepto_remuneracion_clasificacion_check CHECK (((clasificacion)::text = ANY (ARRAY[('Imponible'::character varying)::text, ('No imponible'::character varying)::text]))),
    CONSTRAINT concepto_remuneracion_tipo_check CHECK (((tipo)::text = ANY (ARRAY[('Fijo'::character varying)::text, ('Variable'::character varying)::text])))
);


--
-- Name: concepto_remuneracion_concepto_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.concepto_remuneracion_concepto_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: concepto_remuneracion_concepto_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.concepto_remuneracion_concepto_id_seq OWNED BY public.concepto_remuneracion.concepto_id;


--
-- Name: config_aportes_empleador; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.config_aportes_empleador (
    aporte_id integer NOT NULL,
    concepto character varying(30) NOT NULL,
    tasa_porcentaje numeric(5,2) NOT NULL,
    fecha_modificacion timestamp without time zone DEFAULT now(),
    modificado_por integer,
    CONSTRAINT config_aportes_empleador_tasa_porcentaje_check CHECK ((tasa_porcentaje >= (0)::numeric))
);


--
-- Name: config_aportes_empleador_aporte_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.config_aportes_empleador_aporte_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: config_aportes_empleador_aporte_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.config_aportes_empleador_aporte_id_seq OWNED BY public.config_aportes_empleador.aporte_id;


--
-- Name: config_gratificacion; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.config_gratificacion (
    config_id integer NOT NULL,
    modalidad character varying(30) NOT NULL,
    porcentaje_anual numeric(5,2),
    limite_imm_anual numeric(12,2),
    porcentaje_mensual numeric(5,2),
    fecha_modificacion timestamp without time zone DEFAULT now(),
    modificado_por integer
);


--
-- Name: config_gratificacion_config_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.config_gratificacion_config_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: config_gratificacion_config_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.config_gratificacion_config_id_seq OWNED BY public.config_gratificacion.config_id;


--
-- Name: config_retencion_honorario; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.config_retencion_honorario (
    retencion_id integer NOT NULL,
    tasa_retencion numeric(5,2) NOT NULL,
    anio integer NOT NULL,
    fecha_ingreso timestamp without time zone DEFAULT now(),
    ingresado_por integer,
    CONSTRAINT config_retencion_honorario_tasa_retencion_check CHECK ((tasa_retencion > (0)::numeric))
);


--
-- Name: config_retencion_honorario_retencion_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.config_retencion_honorario_retencion_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: config_retencion_honorario_retencion_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.config_retencion_honorario_retencion_id_seq OWNED BY public.config_retencion_honorario.retencion_id;


--
-- Name: config_tasas_afp; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.config_tasas_afp (
    afp_id integer NOT NULL,
    nombre_afp character varying(50) NOT NULL,
    tasa_total_porcentaje numeric(5,2) NOT NULL,
    fecha_modificacion timestamp without time zone DEFAULT now(),
    modificado_por integer,
    CONSTRAINT config_tasas_afp_tasa_total_porcentaje_check CHECK ((tasa_total_porcentaje > (0)::numeric))
);


--
-- Name: config_tasas_afp_afp_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.config_tasas_afp_afp_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: config_tasas_afp_afp_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.config_tasas_afp_afp_id_seq OWNED BY public.config_tasas_afp.afp_id;


--
-- Name: config_tasas_salud; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.config_tasas_salud (
    salud_id integer NOT NULL,
    institucion character varying(50) NOT NULL,
    tasa_porcentaje numeric(5,2) NOT NULL,
    fecha_modificacion timestamp without time zone DEFAULT now(),
    modificado_por integer,
    CONSTRAINT config_tasas_salud_tasa_porcentaje_check CHECK ((tasa_porcentaje > (0)::numeric))
);


--
-- Name: config_tasas_salud_salud_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.config_tasas_salud_salud_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: config_tasas_salud_salud_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.config_tasas_salud_salud_id_seq OWNED BY public.config_tasas_salud.salud_id;


--
-- Name: config_topes_no_imponibles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.config_topes_no_imponibles (
    config_id integer NOT NULL,
    concepto character varying(30) NOT NULL,
    monto_exento_diario numeric(10,2) NOT NULL,
    fecha_modificacion timestamp without time zone DEFAULT now(),
    modificado_por integer,
    CONSTRAINT config_topes_no_imponibles_concepto_check CHECK (((concepto)::text = ANY (ARRAY[('Movilizacion'::character varying)::text, ('Colacion'::character varying)::text]))),
    CONSTRAINT config_topes_no_imponibles_monto_exento_diario_check CHECK ((monto_exento_diario > (0)::numeric))
);


--
-- Name: config_topes_no_imponibles_config_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.config_topes_no_imponibles_config_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: config_topes_no_imponibles_config_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.config_topes_no_imponibles_config_id_seq OWNED BY public.config_topes_no_imponibles.config_id;


--
-- Name: config_valor_imm; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.config_valor_imm (
    imm_id integer NOT NULL,
    valor_clp numeric(12,2) NOT NULL,
    mes integer NOT NULL,
    anio integer NOT NULL,
    fecha_ingreso timestamp without time zone DEFAULT now(),
    ingresado_por integer,
    CONSTRAINT config_valor_imm_valor_clp_check CHECK ((valor_clp > (0)::numeric))
);


--
-- Name: config_valor_imm_imm_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.config_valor_imm_imm_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: config_valor_imm_imm_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.config_valor_imm_imm_id_seq OWNED BY public.config_valor_imm.imm_id;


--
-- Name: config_valor_uf; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.config_valor_uf (
    uf_id integer NOT NULL,
    valor_uf numeric(12,2) NOT NULL,
    tope_afp_salud numeric(12,2) NOT NULL,
    tope_afc numeric(12,2) NOT NULL,
    mes integer NOT NULL,
    anio integer NOT NULL,
    fecha_ingreso timestamp without time zone DEFAULT now(),
    ingresado_por integer,
    CONSTRAINT config_valor_uf_tope_afc_check CHECK ((tope_afc > (0)::numeric)),
    CONSTRAINT config_valor_uf_tope_afp_salud_check CHECK ((tope_afp_salud > (0)::numeric)),
    CONSTRAINT config_valor_uf_valor_uf_check CHECK ((valor_uf > (0)::numeric))
);


--
-- Name: config_valor_uf_uf_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.config_valor_uf_uf_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: config_valor_uf_uf_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.config_valor_uf_uf_id_seq OWNED BY public.config_valor_uf.uf_id;


--
-- Name: confirmacion_movilizacion_colacion; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.confirmacion_movilizacion_colacion (
    confirmacion_id integer NOT NULL,
    periodo character varying(7) NOT NULL,
    monto_movilizacion numeric(10,2) NOT NULL,
    monto_colacion numeric(10,2) NOT NULL,
    administrador_id integer,
    fecha_confirmacion timestamp without time zone DEFAULT now()
);


--
-- Name: confirmacion_movilizacion_colacion_confirmacion_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.confirmacion_movilizacion_colacion_confirmacion_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: confirmacion_movilizacion_colacion_confirmacion_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.confirmacion_movilizacion_colacion_confirmacion_id_seq OWNED BY public.confirmacion_movilizacion_colacion.confirmacion_id;


--
-- Name: contrato; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.contrato (
    contrato_id integer NOT NULL,
    tipo_contrato character varying(30) NOT NULL,
    fecha_ingreso date NOT NULL,
    fecha_vencimiento date,
    tipo_afp character varying(50),
    institucion_salud character varying(20),
    cargo character varying(100),
    sueldo_base numeric(12,2),
    jornada_semanal_horas numeric(5,2),
    turno character varying(30) DEFAULT 'Turno Fijo'::character varying NOT NULL,
    renovado boolean DEFAULT false,
    estado character varying(20) DEFAULT 'activo'::character varying,
    trabajador_id integer NOT NULL,
    CONSTRAINT contrato_turno_check CHECK (((turno)::text = ANY (ARRAY[('Turno Rotativo 1'::character varying)::text, ('Turno Rotativo 2'::character varying)::text, ('Turno Rotativo 3'::character varying)::text, ('Turno Fijo'::character varying)::text])))
);


--
-- Name: contrato_contrato_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.contrato_contrato_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: contrato_contrato_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.contrato_contrato_id_seq OWNED BY public.contrato.contrato_id;


--
-- Name: cotizaciones_previas; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cotizaciones_previas (
    cotiz_id integer NOT NULL,
    meses_cotizados_previos integer DEFAULT 0,
    meses_cotizados_total integer DEFAULT 0,
    fecha_presentacion_certificado date,
    ruta_archivo character varying(255),
    trabajador_id integer NOT NULL,
    administrador_id integer
);


--
-- Name: cotizaciones_previas_cotiz_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.cotizaciones_previas_cotiz_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: cotizaciones_previas_cotiz_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.cotizaciones_previas_cotiz_id_seq OWNED BY public.cotizaciones_previas.cotiz_id;


--
-- Name: cuenta_acceso; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cuenta_acceso (
    cuenta_id integer NOT NULL,
    correo_institucional character varying(100) NOT NULL,
    contrasena character varying(255) NOT NULL,
    rol character varying(20) NOT NULL,
    bloqueada boolean DEFAULT false,
    intentos_fallidos integer DEFAULT 0,
    bloqueada_hasta timestamp without time zone,
    activo boolean DEFAULT true,
    cuenta_verificada boolean DEFAULT false,
    persona_id integer,
    estado_cuenta character varying(20) DEFAULT 'activa'::character varying NOT NULL,
    codigo_vinculacion character varying(6),
    fecha_solicitud timestamp without time zone,
    ip_solicitud character varying(45),
    debe_cambiar_contrasena boolean DEFAULT false NOT NULL,
    CONSTRAINT cuenta_acceso_estado_cuenta_check CHECK (((estado_cuenta)::text = ANY (ARRAY[('pendiente'::character varying)::text, ('activa'::character varying)::text, ('rechazada'::character varying)::text]))),
    CONSTRAINT cuenta_acceso_rol_check CHECK (((rol)::text = ANY (ARRAY[('admin'::character varying)::text, ('jefe'::character varying)::text, ('usuario'::character varying)::text])))
);


--
-- Name: COLUMN cuenta_acceso.estado_cuenta; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.cuenta_acceso.estado_cuenta IS 'OBSOLETA: usar solicitud_cuenta.estado';


--
-- Name: COLUMN cuenta_acceso.codigo_vinculacion; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.cuenta_acceso.codigo_vinculacion IS 'OBSOLETA: usar solicitud_cuenta.codigo_vinculacion';


--
-- Name: COLUMN cuenta_acceso.fecha_solicitud; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.cuenta_acceso.fecha_solicitud IS 'OBSOLETA: usar solicitud_cuenta.fecha_solicitud';


--
-- Name: COLUMN cuenta_acceso.ip_solicitud; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.cuenta_acceso.ip_solicitud IS 'OBSOLETA: usar solicitud_cuenta.ip_solicitud';


--
-- Name: cuenta_acceso_cuenta_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.cuenta_acceso_cuenta_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: cuenta_acceso_cuenta_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.cuenta_acceso_cuenta_id_seq OWNED BY public.cuenta_acceso.cuenta_id;


--
-- Name: departamento; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.departamento (
    departamento_id integer NOT NULL,
    nombre character varying(100) NOT NULL,
    codigo character varying(10),
    descripcion text
);


--
-- Name: departamento_departamento_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.departamento_departamento_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: departamento_departamento_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.departamento_departamento_id_seq OWNED BY public.departamento.departamento_id;


--
-- Name: descuento; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.descuento (
    descuento_id integer NOT NULL,
    tipo_descuento character varying(50) NOT NULL,
    monto_clp numeric(12,2) NOT NULL,
    dias_evento numeric(5,2),
    saldo_pendiente numeric(12,2) DEFAULT 0,
    fecha_evento date,
    periodo character varying(7),
    subtipo_prestamo character varying(30),
    monto_prestamo_total numeric(12,2),
    numero_cuota integer,
    total_cuotas integer,
    trabajador_id integer,
    liquidacion_id integer,
    registrado_por integer,
    CONSTRAINT descuento_subtipo_prestamo_check CHECK (((subtipo_prestamo IS NULL) OR ((subtipo_prestamo)::text = ANY (ARRAY[('Interno'::character varying)::text, ('CajaCompensacion'::character varying)::text])))),
    CONSTRAINT descuento_tipo_descuento_check CHECK (((tipo_descuento)::text = ANY (ARRAY[('Inasistencia'::character varying)::text, ('Retraso'::character varying)::text, ('Prestamo'::character varying)::text])))
);


--
-- Name: descuento_descuento_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.descuento_descuento_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: descuento_descuento_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.descuento_descuento_id_seq OWNED BY public.descuento.descuento_id;


--
-- Name: detalle_calculo_liquidacion; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.detalle_calculo_liquidacion (
    detalle_id integer NOT NULL,
    liquidacion_id integer NOT NULL,
    concepto character varying(100) NOT NULL,
    valores_entrada text NOT NULL,
    formula_regla text NOT NULL,
    referencia_legal character varying(100),
    resultado_clp integer NOT NULL,
    fecha_registro timestamp without time zone DEFAULT now()
);


--
-- Name: detalle_calculo_liquidacion_detalle_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.detalle_calculo_liquidacion_detalle_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: detalle_calculo_liquidacion_detalle_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.detalle_calculo_liquidacion_detalle_id_seq OWNED BY public.detalle_calculo_liquidacion.detalle_id;


--
-- Name: documento; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.documento (
    documento_id integer NOT NULL,
    tipo_documento character varying(50) NOT NULL,
    periodo character varying(7),
    fecha_carga timestamp without time zone DEFAULT now(),
    codigo_verificacion character varying(100),
    comprobante_pdf bytea,
    cargado_por integer,
    trabajador_id integer NOT NULL
);


--
-- Name: documento_documento_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.documento_documento_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: documento_documento_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.documento_documento_id_seq OWNED BY public.documento.documento_id;


--
-- Name: feriado; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.feriado (
    feriado_id integer NOT NULL,
    fecha date NOT NULL,
    descripcion character varying(100) NOT NULL
);


--
-- Name: feriado_feriado_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.feriado_feriado_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: feriado_feriado_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.feriado_feriado_id_seq OWNED BY public.feriado.feriado_id;


--
-- Name: finiquito; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.finiquito (
    finiquito_id integer NOT NULL,
    fecha_termino date NOT NULL,
    causal_desvinculacion character varying(100),
    vacaciones_proporcionales_clp numeric(12,2) DEFAULT 0,
    vacaciones_progresivas_clp numeric(12,2) DEFAULT 0,
    indemnizacion numeric(12,2) DEFAULT 0,
    anios_de_servicio integer DEFAULT 0,
    total_finiquito numeric(12,2) DEFAULT 0,
    ruta_pdf character varying(255),
    trabajador_id integer NOT NULL,
    contrato_id integer
);


--
-- Name: finiquito_finiquito_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.finiquito_finiquito_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: finiquito_finiquito_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.finiquito_finiquito_id_seq OWNED BY public.finiquito.finiquito_id;


--
-- Name: horas_extras; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.horas_extras (
    horas_id integer NOT NULL,
    cantidad_horas numeric(4,1) NOT NULL,
    valor_hora_ordinaria numeric(10,2) NOT NULL,
    estado character varying(20) DEFAULT 'Aprobada'::character varying,
    periodo character varying(7),
    fecha_aprobacion date,
    trabajador_id integer NOT NULL,
    revisado_por integer
);


--
-- Name: horas_extras_horas_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.horas_extras_horas_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: horas_extras_horas_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.horas_extras_horas_id_seq OWNED BY public.horas_extras.horas_id;


--
-- Name: jefe; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.jefe (
    jefe_id integer NOT NULL,
    area character varying(100),
    trabajador_id integer NOT NULL,
    persona_id integer NOT NULL,
    departamento_id integer
);


--
-- Name: jefe_jefe_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.jefe_jefe_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: jefe_jefe_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.jefe_jefe_id_seq OWNED BY public.jefe.jefe_id;


--
-- Name: licencia_medica; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.licencia_medica (
    licencia_id integer NOT NULL,
    tipo_de_licencia character varying(50) NOT NULL,
    fecha_inicio date NOT NULL,
    fecha_fin date NOT NULL,
    entidad_emisora character varying(100),
    descuento_proporcional numeric(12,2) DEFAULT 0,
    periodo character varying(7),
    trabajador_id integer NOT NULL,
    ingresado_por integer
);


--
-- Name: licencia_medica_licencia_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.licencia_medica_licencia_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: licencia_medica_licencia_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.licencia_medica_licencia_id_seq OWNED BY public.licencia_medica.licencia_id;


--
-- Name: liquidacion; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.liquidacion (
    liquidacion_id integer NOT NULL,
    mes integer NOT NULL,
    anio integer NOT NULL,
    periodo character varying(7),
    tipo_liquidacion character varying(20) DEFAULT 'normal'::character varying NOT NULL,
    observacion_complementaria text,
    liquido_a_pagar numeric(12,2),
    sueldo_base numeric(12,2),
    total_haberes_imponible numeric(12,2) DEFAULT 0,
    total_haberes_no_imponible numeric(12,2) DEFAULT 0,
    descuento_afp numeric(12,2) DEFAULT 0,
    descuento_salud numeric(12,2) DEFAULT 0,
    descuento_afc_trabajador numeric(12,2) DEFAULT 0,
    aporte_afc_empleador numeric(12,2) DEFAULT 0,
    impuesto_unico numeric(12,2) DEFAULT 0,
    utm_valor_clp numeric(12,2),
    gratificacion numeric(12,2) DEFAULT 0,
    horas_extras numeric(12,2) DEFAULT 0,
    sueldo_proporcional numeric(12,2),
    dias_trabajados integer,
    total_descuento numeric(12,2) DEFAULT 0,
    costo_total_empleador numeric(12,2),
    estado character varying(20) DEFAULT 'borrador'::character varying,
    fecha_cierre timestamp without time zone,
    trabajador_id integer NOT NULL,
    contrato_id integer,
    cerrada_por integer,
    config_id integer,
    utm_id integer,
    CONSTRAINT liquidacion_tipo_liquidacion_check CHECK (((tipo_liquidacion)::text = ANY (ARRAY[('normal'::character varying)::text, ('complementaria'::character varying)::text])))
);


--
-- Name: liquidacion_honorario; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.liquidacion_honorario (
    liquidacion_honorario_id integer NOT NULL,
    trabajador_id integer NOT NULL,
    periodo character varying(7) NOT NULL,
    numero_boleta character varying(30),
    fecha_emision date,
    periodo_prestacion character varying(100),
    descripcion_trabajo character varying(200) NOT NULL,
    honorario_bruto numeric(12,2) NOT NULL,
    tasa_retencion_aplicada numeric(5,2) NOT NULL,
    fecha_registro timestamp without time zone DEFAULT now(),
    registrado_por integer,
    CONSTRAINT liquidacion_honorario_honorario_bruto_check CHECK ((honorario_bruto > (0)::numeric))
);


--
-- Name: liquidacion_honorario_liquidacion_honorario_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.liquidacion_honorario_liquidacion_honorario_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: liquidacion_honorario_liquidacion_honorario_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.liquidacion_honorario_liquidacion_honorario_id_seq OWNED BY public.liquidacion_honorario.liquidacion_honorario_id;


--
-- Name: liquidacion_liquidacion_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.liquidacion_liquidacion_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: liquidacion_liquidacion_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.liquidacion_liquidacion_id_seq OWNED BY public.liquidacion.liquidacion_id;


--
-- Name: liquidaciones_pdf; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.liquidaciones_pdf (
    liquidacion_pdf_id integer NOT NULL,
    periodo character varying(6) NOT NULL,
    nombre_archivo character varying(50) NOT NULL,
    archivo_pdf bytea NOT NULL,
    tamano_bytes integer NOT NULL,
    codigo_verificacion character varying(12),
    disponible boolean DEFAULT true,
    fecha_subida timestamp without time zone DEFAULT now(),
    trabajador_id integer,
    subido_por integer
);


--
-- Name: liquidaciones_pdf_liquidacion_pdf_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.liquidaciones_pdf_liquidacion_pdf_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: liquidaciones_pdf_liquidacion_pdf_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.liquidaciones_pdf_liquidacion_pdf_id_seq OWNED BY public.liquidaciones_pdf.liquidacion_pdf_id;


--
-- Name: log_auditoria; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.log_auditoria (
    log_id integer NOT NULL,
    tabla_afectada character varying(50),
    registro_identificador character varying(50),
    tipo_de_operacion character varying(20),
    campo_modificado character varying(100),
    modulo character varying(50),
    nombre_completo character varying(120),
    informacion_personal text,
    fecha_hora timestamp without time zone DEFAULT now(),
    valor_anterior text,
    valor_nuevo text,
    rut_administrador character varying(12),
    nombre_trabajador_afectado character varying(120),
    administrador_id integer
);


--
-- Name: log_auditoria_log_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.log_auditoria_log_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: log_auditoria_log_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.log_auditoria_log_id_seq OWNED BY public.log_auditoria.log_id;


--
-- Name: log_errores_tecnicos; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.log_errores_tecnicos (
    error_id integer NOT NULL,
    modulo character varying(100) NOT NULL,
    descripcion_tecnica text NOT NULL,
    nivel_criticidad character varying(20) NOT NULL,
    fecha_hora timestamp without time zone DEFAULT now(),
    administrador_id integer,
    CONSTRAINT log_errores_tecnicos_nivel_criticidad_check CHECK (((nivel_criticidad)::text = ANY (ARRAY[('Informativo'::character varying)::text, ('Advertencia'::character varying)::text, ('Critico'::character varying)::text])))
);


--
-- Name: log_errores_tecnicos_error_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.log_errores_tecnicos_error_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: log_errores_tecnicos_error_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.log_errores_tecnicos_error_id_seq OWNED BY public.log_errores_tecnicos.error_id;


--
-- Name: notificacion; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notificacion (
    notificacion_id integer NOT NULL,
    tipo character varying(50) NOT NULL,
    mensaje text,
    fecha_envio timestamp without time zone DEFAULT now(),
    urgente boolean DEFAULT false,
    canal character varying(30),
    dias_restantes integer,
    trabajador_id integer,
    solicitud_id integer,
    contrato_id integer
);


--
-- Name: notificacion_notificacion_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.notificacion_notificacion_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: notificacion_notificacion_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.notificacion_notificacion_id_seq OWNED BY public.notificacion.notificacion_id;


--
-- Name: persona; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.persona (
    persona_id integer NOT NULL,
    rut character varying(12) NOT NULL,
    primer_nombre character varying(30) NOT NULL,
    segundo_nombre character varying(30),
    apellido_paterno character varying(30) NOT NULL,
    apellido_materno character varying(30) NOT NULL,
    correo_institucional character varying(100) NOT NULL,
    telefono character varying(20),
    direccion character varying(255),
    fecha_nacimiento date,
    activo boolean DEFAULT true,
    cargo character varying(100),
    fecha_ingreso date,
    tipo_afp character varying(50),
    institucion_salud character varying(20),
    CONSTRAINT persona_rut_check CHECK (((rut)::text = upper((rut)::text)))
);


--
-- Name: COLUMN persona.tipo_afp; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.persona.tipo_afp IS 'OBSOLETA: usar prevision_trabajador';


--
-- Name: COLUMN persona.institucion_salud; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.persona.institucion_salud IS 'OBSOLETA: usar prevision_trabajador';


--
-- Name: persona_persona_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.persona_persona_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: persona_persona_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.persona_persona_id_seq OWNED BY public.persona.persona_id;


--
-- Name: prevision_trabajador; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.prevision_trabajador (
    prevision_id integer NOT NULL,
    trabajador_id integer NOT NULL,
    tipo_afp character varying(50),
    institucion_salud character varying(20),
    vigente_desde date DEFAULT CURRENT_DATE NOT NULL,
    vigente_hasta date,
    CONSTRAINT prevision_trabajador_check CHECK (((vigente_hasta IS NULL) OR (vigente_hasta >= vigente_desde)))
);


--
-- Name: prevision_trabajador_prevision_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.prevision_trabajador_prevision_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: prevision_trabajador_prevision_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.prevision_trabajador_prevision_id_seq OWNED BY public.prevision_trabajador.prevision_id;


--
-- Name: progreso_liquidacion_wizard; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.progreso_liquidacion_wizard (
    progreso_id integer NOT NULL,
    trabajador_id integer NOT NULL,
    periodo character varying(7) NOT NULL,
    paso_actual integer DEFAULT 0 NOT NULL,
    administrador_id integer,
    fecha_actualizacion timestamp without time zone DEFAULT now()
);


--
-- Name: progreso_liquidacion_wizard_progreso_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.progreso_liquidacion_wizard_progreso_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: progreso_liquidacion_wizard_progreso_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.progreso_liquidacion_wizard_progreso_id_seq OWNED BY public.progreso_liquidacion_wizard.progreso_id;


--
-- Name: saldo_vacaciones; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.saldo_vacaciones (
    saldo_id integer NOT NULL,
    dias_disponibles integer DEFAULT 15,
    dias_progresivos integer DEFAULT 0,
    dias_utilizados integer DEFAULT 0,
    dias_acumulados numeric(9,4) DEFAULT 0,
    dias_vendidos integer DEFAULT 0,
    periodo_sin_uso integer DEFAULT 0,
    ultimo_incremento_anual date,
    ultima_actualizacion timestamp without time zone DEFAULT now(),
    trabajador_id integer NOT NULL
);


--
-- Name: saldo_vacaciones_saldo_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.saldo_vacaciones_saldo_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: saldo_vacaciones_saldo_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.saldo_vacaciones_saldo_id_seq OWNED BY public.saldo_vacaciones.saldo_id;


--
-- Name: schema_migraciones; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.schema_migraciones (
    version character varying(10) NOT NULL,
    nombre text NOT NULL,
    aplicada_en timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: solicitud_cuenta; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solicitud_cuenta (
    solicitud_cuenta_id integer NOT NULL,
    cuenta_id integer NOT NULL,
    estado character varying(20) DEFAULT 'activa'::character varying NOT NULL,
    codigo_vinculacion character varying(6),
    fecha_solicitud timestamp with time zone,
    ip_solicitud character varying(45),
    fecha_resolucion timestamp with time zone,
    resuelta_por integer,
    CONSTRAINT solicitud_cuenta_estado_check CHECK (((estado)::text = ANY (ARRAY[('pendiente'::character varying)::text, ('activa'::character varying)::text, ('rechazada'::character varying)::text])))
);


--
-- Name: solicitud_cuenta_solicitud_cuenta_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solicitud_cuenta_solicitud_cuenta_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solicitud_cuenta_solicitud_cuenta_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solicitud_cuenta_solicitud_cuenta_id_seq OWNED BY public.solicitud_cuenta.solicitud_cuenta_id;


--
-- Name: solicitud_datos_personales; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solicitud_datos_personales (
    solicitud_datos_id integer NOT NULL,
    persona_id integer NOT NULL,
    tipo_solicitud character varying(20) NOT NULL,
    campo_afectado character varying(50),
    detalle text NOT NULL,
    estado character varying(20) DEFAULT 'Pendiente'::character varying NOT NULL,
    respuesta_admin text,
    fecha_solicitud timestamp without time zone DEFAULT now(),
    fecha_respuesta timestamp without time zone,
    resuelta_por integer,
    CONSTRAINT solicitud_datos_personales_estado_check CHECK (((estado)::text = ANY (ARRAY[('Pendiente'::character varying)::text, ('Aprobada'::character varying)::text, ('Rechazada'::character varying)::text]))),
    CONSTRAINT solicitud_datos_personales_tipo_solicitud_check CHECK (((tipo_solicitud)::text = ANY (ARRAY[('Correccion'::character varying)::text, ('Eliminacion'::character varying)::text])))
);


--
-- Name: solicitud_datos_personales_solicitud_datos_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solicitud_datos_personales_solicitud_datos_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solicitud_datos_personales_solicitud_datos_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solicitud_datos_personales_solicitud_datos_id_seq OWNED BY public.solicitud_datos_personales.solicitud_datos_id;


--
-- Name: solicitud_horas_extras; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solicitud_horas_extras (
    solicitud_id integer NOT NULL,
    trabajador_id integer NOT NULL,
    periodo character varying(7) NOT NULL,
    cantidad_horas numeric(4,1) NOT NULL,
    estado character varying(20) DEFAULT 'pendiente'::character varying NOT NULL,
    observacion text,
    fecha_solicitud timestamp without time zone DEFAULT now(),
    fecha_decision timestamp without time zone,
    aprobado_por integer,
    CONSTRAINT solicitud_horas_extras_cantidad_horas_check CHECK ((cantidad_horas > (0)::numeric)),
    CONSTRAINT solicitud_horas_extras_estado_check CHECK (((estado)::text = ANY (ARRAY[('pendiente'::character varying)::text, ('aprobada'::character varying)::text, ('rechazada'::character varying)::text])))
);


--
-- Name: solicitud_horas_extras_solicitud_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solicitud_horas_extras_solicitud_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solicitud_horas_extras_solicitud_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solicitud_horas_extras_solicitud_id_seq OWNED BY public.solicitud_horas_extras.solicitud_id;


--
-- Name: solicitud_vacaciones; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solicitud_vacaciones (
    solicitud_id integer NOT NULL,
    fecha_inicio date NOT NULL,
    fecha_fin date NOT NULL,
    dias_habiles integer NOT NULL,
    estado character varying(20) DEFAULT 'Pendiente'::character varying,
    tipo_dias character varying(20) DEFAULT 'normal'::character varying NOT NULL,
    observacion text,
    fecha_decision timestamp without time zone,
    saldo_actualizado integer,
    comprobante_pdf bytea,
    fecha_solicitud timestamp without time zone DEFAULT now(),
    trabajador_id integer NOT NULL,
    revisado_por integer,
    CONSTRAINT solicitud_vacaciones_tipo_dias_check CHECK (((tipo_dias)::text = ANY (ARRAY[('normal'::character varying)::text, ('progresivo'::character varying)::text])))
);


--
-- Name: solicitud_vacaciones_solicitud_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.solicitud_vacaciones_solicitud_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: solicitud_vacaciones_solicitud_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.solicitud_vacaciones_solicitud_id_seq OWNED BY public.solicitud_vacaciones.solicitud_id;


--
-- Name: supervision; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.supervision (
    administrador_id integer NOT NULL,
    trabajador_id integer NOT NULL,
    area_supervision character varying(100),
    tipo_supervision character varying(50)
);


--
-- Name: tabla_tramos_impuesto; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tabla_tramos_impuesto (
    tramo_id integer NOT NULL,
    tramo_numero integer NOT NULL,
    desde_utm numeric(8,2) NOT NULL,
    hasta_utm numeric(8,2),
    factor numeric(5,4) NOT NULL,
    rebaja_utm numeric(8,2) NOT NULL,
    fecha_modificacion timestamp without time zone DEFAULT now(),
    modificado_por integer
);


--
-- Name: tabla_tramos_impuesto_tramo_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.tabla_tramos_impuesto_tramo_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: tabla_tramos_impuesto_tramo_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.tabla_tramos_impuesto_tramo_id_seq OWNED BY public.tabla_tramos_impuesto.tramo_id;


--
-- Name: trabajador; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.trabajador (
    trabajador_id integer NOT NULL,
    discapacidad text,
    meses_cotizados_previos integer DEFAULT 0,
    persona_id integer NOT NULL,
    departamento_id integer
);


--
-- Name: COLUMN trabajador.discapacidad; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.trabajador.discapacidad IS 'OBSOLETA: usar trabajador_dato_sensible.discapacidad';


--
-- Name: trabajador_dato_sensible; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.trabajador_dato_sensible (
    trabajador_id integer NOT NULL,
    discapacidad text,
    actualizado_en timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: TABLE trabajador_dato_sensible; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.trabajador_dato_sensible IS 'Dato sensible (Ley 19.628 art. 2 g). Acceso solo para RRHH; no incluir en listados ni reportes.';


--
-- Name: trabajador_trabajador_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.trabajador_trabajador_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: trabajador_trabajador_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.trabajador_trabajador_id_seq OWNED BY public.trabajador.trabajador_id;


--
-- Name: v_login; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_login AS
 SELECT ca.cuenta_id,
    ca.correo_institucional,
    ca.contrasena,
    ca.rol,
    ca.bloqueada,
    ca.intentos_fallidos,
    ca.bloqueada_hasta,
    ca.cuenta_verificada,
    p.persona_id,
    p.rut,
    p.primer_nombre,
    p.apellido_paterno,
    p.apellido_materno,
    p.cargo,
    p.activo
   FROM (public.cuenta_acceso ca
     LEFT JOIN public.persona p ON ((p.persona_id = ca.persona_id)));


--
-- Name: v_resumen_empleados; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_resumen_empleados AS
 SELECT p.persona_id,
    p.rut,
    p.primer_nombre,
    p.apellido_paterno,
    p.apellido_materno,
    p.cargo,
    p.fecha_ingreso,
    p.correo_institucional,
    c.tipo_contrato,
    c.sueldo_base,
    c.fecha_vencimiento,
    d.nombre AS departamento,
    d.codigo AS codigo_depto,
    sv.dias_disponibles AS saldo_vacaciones,
    ca.rol
   FROM (((((public.persona p
     JOIN public.trabajador t ON ((t.persona_id = p.persona_id)))
     JOIN public.cuenta_acceso ca ON ((ca.persona_id = p.persona_id)))
     LEFT JOIN public.contrato c ON (((c.trabajador_id = t.trabajador_id) AND ((c.estado)::text = 'activo'::text))))
     LEFT JOIN public.departamento d ON ((d.departamento_id = t.departamento_id)))
     LEFT JOIN public.saldo_vacaciones sv ON ((sv.trabajador_id = t.trabajador_id)));


--
-- Name: v_ultima_liquidacion; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_ultima_liquidacion AS
 SELECT DISTINCT ON (p.rut) lp.liquidacion_pdf_id AS id,
    p.rut,
    lp.periodo,
    lp.nombre_archivo,
    lp.fecha_subida,
    lp.tamano_bytes,
    p.primer_nombre,
    p.apellido_paterno
   FROM ((public.liquidaciones_pdf lp
     JOIN public.trabajador t ON ((t.trabajador_id = lp.trabajador_id)))
     JOIN public.persona p ON ((p.persona_id = t.persona_id)))
  ORDER BY p.rut, lp.periodo DESC;


--
-- Name: valor_utm; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.valor_utm (
    utm_id integer NOT NULL,
    valor_clp numeric(12,2) NOT NULL,
    mes integer NOT NULL,
    anio integer NOT NULL,
    fecha_ingreso timestamp without time zone DEFAULT now(),
    ingresado_por integer
);


--
-- Name: valor_utm_utm_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.valor_utm_utm_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: valor_utm_utm_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.valor_utm_utm_id_seq OWNED BY public.valor_utm.utm_id;


--
-- Name: verificacion_cuenta; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.verificacion_cuenta (
    verificacion_id integer NOT NULL,
    cuenta_id integer NOT NULL,
    token character varying(100) NOT NULL,
    fecha_creacion timestamp without time zone DEFAULT now(),
    fecha_expiracion timestamp without time zone NOT NULL,
    usado boolean DEFAULT false
);


--
-- Name: verificacion_cuenta_verificacion_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.verificacion_cuenta_verificacion_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: verificacion_cuenta_verificacion_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.verificacion_cuenta_verificacion_id_seq OWNED BY public.verificacion_cuenta.verificacion_id;


--
-- Name: administrador administrador_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.administrador ALTER COLUMN administrador_id SET DEFAULT nextval('public.administrador_administrador_id_seq'::regclass);


--
-- Name: anticipo_sueldo anticipo_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.anticipo_sueldo ALTER COLUMN anticipo_id SET DEFAULT nextval('public.anticipo_sueldo_anticipo_id_seq'::regclass);


--
-- Name: aplicacion_bono_regla aplicacion_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.aplicacion_bono_regla ALTER COLUMN aplicacion_id SET DEFAULT nextval('public.aplicacion_bono_regla_aplicacion_id_seq'::regclass);


--
-- Name: asignacion_no_imponible asignacion_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asignacion_no_imponible ALTER COLUMN asignacion_id SET DEFAULT nextval('public.asignacion_no_imponible_asignacion_id_seq'::regclass);


--
-- Name: asistencia asistencia_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asistencia ALTER COLUMN asistencia_id SET DEFAULT nextval('public.asistencia_asistencia_id_seq'::regclass);


--
-- Name: auditoria_acceso acceso_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.auditoria_acceso ALTER COLUMN acceso_id SET DEFAULT nextval('public.auditoria_acceso_acceso_id_seq'::regclass);


--
-- Name: auditoria_bono_descuento auditoria_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.auditoria_bono_descuento ALTER COLUMN auditoria_id SET DEFAULT nextval('public.auditoria_bono_descuento_auditoria_id_seq'::regclass);


--
-- Name: bono_excepcional bono_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bono_excepcional ALTER COLUMN bono_id SET DEFAULT nextval('public.bono_excepcional_bono_id_seq'::regclass);


--
-- Name: bono_imponible bono_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bono_imponible ALTER COLUMN bono_id SET DEFAULT nextval('public.bono_imponible_bono_id_seq'::regclass);


--
-- Name: bono_regla bono_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bono_regla ALTER COLUMN bono_id SET DEFAULT nextval('public.bono_regla_bono_id_seq'::regclass);


--
-- Name: calculo_atraso calculo_atraso_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_atraso ALTER COLUMN calculo_atraso_id SET DEFAULT nextval('public.calculo_atraso_calculo_atraso_id_seq'::regclass);


--
-- Name: calculo_horas calculo_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_horas ALTER COLUMN calculo_id SET DEFAULT nextval('public.calculo_horas_calculo_id_seq'::regclass);


--
-- Name: calculo_monto_honorario calculo_monto_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_monto_honorario ALTER COLUMN calculo_monto_id SET DEFAULT nextval('public.calculo_monto_honorario_calculo_monto_id_seq'::regclass);


--
-- Name: calculo_monto_no_imponible calculo_monto_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_monto_no_imponible ALTER COLUMN calculo_monto_id SET DEFAULT nextval('public.calculo_monto_no_imponible_calculo_monto_id_seq'::regclass);


--
-- Name: calculo_monto_proporcional calculo_monto_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_monto_proporcional ALTER COLUMN calculo_monto_id SET DEFAULT nextval('public.calculo_monto_proporcional_calculo_monto_id_seq'::regclass);


--
-- Name: calculo_proporcional calculo_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_proporcional ALTER COLUMN calculo_id SET DEFAULT nextval('public.calculo_proporcional_calculo_id_seq'::regclass);


--
-- Name: certificados_afp id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.certificados_afp ALTER COLUMN id SET DEFAULT nextval('public.certificados_afp_id_seq'::regclass);


--
-- Name: compensacion_progresiva compensacion_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.compensacion_progresiva ALTER COLUMN compensacion_id SET DEFAULT nextval('public.compensacion_progresiva_compensacion_id_seq'::regclass);


--
-- Name: concepto_remuneracion concepto_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.concepto_remuneracion ALTER COLUMN concepto_id SET DEFAULT nextval('public.concepto_remuneracion_concepto_id_seq'::regclass);


--
-- Name: config_aportes_empleador aporte_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_aportes_empleador ALTER COLUMN aporte_id SET DEFAULT nextval('public.config_aportes_empleador_aporte_id_seq'::regclass);


--
-- Name: config_gratificacion config_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_gratificacion ALTER COLUMN config_id SET DEFAULT nextval('public.config_gratificacion_config_id_seq'::regclass);


--
-- Name: config_retencion_honorario retencion_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_retencion_honorario ALTER COLUMN retencion_id SET DEFAULT nextval('public.config_retencion_honorario_retencion_id_seq'::regclass);


--
-- Name: config_tasas_afp afp_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_tasas_afp ALTER COLUMN afp_id SET DEFAULT nextval('public.config_tasas_afp_afp_id_seq'::regclass);


--
-- Name: config_tasas_salud salud_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_tasas_salud ALTER COLUMN salud_id SET DEFAULT nextval('public.config_tasas_salud_salud_id_seq'::regclass);


--
-- Name: config_topes_no_imponibles config_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_topes_no_imponibles ALTER COLUMN config_id SET DEFAULT nextval('public.config_topes_no_imponibles_config_id_seq'::regclass);


--
-- Name: config_valor_imm imm_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_valor_imm ALTER COLUMN imm_id SET DEFAULT nextval('public.config_valor_imm_imm_id_seq'::regclass);


--
-- Name: config_valor_uf uf_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_valor_uf ALTER COLUMN uf_id SET DEFAULT nextval('public.config_valor_uf_uf_id_seq'::regclass);


--
-- Name: confirmacion_movilizacion_colacion confirmacion_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.confirmacion_movilizacion_colacion ALTER COLUMN confirmacion_id SET DEFAULT nextval('public.confirmacion_movilizacion_colacion_confirmacion_id_seq'::regclass);


--
-- Name: contrato contrato_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contrato ALTER COLUMN contrato_id SET DEFAULT nextval('public.contrato_contrato_id_seq'::regclass);


--
-- Name: cotizaciones_previas cotiz_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cotizaciones_previas ALTER COLUMN cotiz_id SET DEFAULT nextval('public.cotizaciones_previas_cotiz_id_seq'::regclass);


--
-- Name: cuenta_acceso cuenta_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cuenta_acceso ALTER COLUMN cuenta_id SET DEFAULT nextval('public.cuenta_acceso_cuenta_id_seq'::regclass);


--
-- Name: departamento departamento_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.departamento ALTER COLUMN departamento_id SET DEFAULT nextval('public.departamento_departamento_id_seq'::regclass);


--
-- Name: descuento descuento_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.descuento ALTER COLUMN descuento_id SET DEFAULT nextval('public.descuento_descuento_id_seq'::regclass);


--
-- Name: detalle_calculo_liquidacion detalle_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.detalle_calculo_liquidacion ALTER COLUMN detalle_id SET DEFAULT nextval('public.detalle_calculo_liquidacion_detalle_id_seq'::regclass);


--
-- Name: documento documento_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.documento ALTER COLUMN documento_id SET DEFAULT nextval('public.documento_documento_id_seq'::regclass);


--
-- Name: feriado feriado_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.feriado ALTER COLUMN feriado_id SET DEFAULT nextval('public.feriado_feriado_id_seq'::regclass);


--
-- Name: finiquito finiquito_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.finiquito ALTER COLUMN finiquito_id SET DEFAULT nextval('public.finiquito_finiquito_id_seq'::regclass);


--
-- Name: horas_extras horas_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.horas_extras ALTER COLUMN horas_id SET DEFAULT nextval('public.horas_extras_horas_id_seq'::regclass);


--
-- Name: jefe jefe_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.jefe ALTER COLUMN jefe_id SET DEFAULT nextval('public.jefe_jefe_id_seq'::regclass);


--
-- Name: licencia_medica licencia_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.licencia_medica ALTER COLUMN licencia_id SET DEFAULT nextval('public.licencia_medica_licencia_id_seq'::regclass);


--
-- Name: liquidacion liquidacion_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidacion ALTER COLUMN liquidacion_id SET DEFAULT nextval('public.liquidacion_liquidacion_id_seq'::regclass);


--
-- Name: liquidacion_honorario liquidacion_honorario_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidacion_honorario ALTER COLUMN liquidacion_honorario_id SET DEFAULT nextval('public.liquidacion_honorario_liquidacion_honorario_id_seq'::regclass);


--
-- Name: liquidaciones_pdf liquidacion_pdf_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidaciones_pdf ALTER COLUMN liquidacion_pdf_id SET DEFAULT nextval('public.liquidaciones_pdf_liquidacion_pdf_id_seq'::regclass);


--
-- Name: log_auditoria log_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.log_auditoria ALTER COLUMN log_id SET DEFAULT nextval('public.log_auditoria_log_id_seq'::regclass);


--
-- Name: log_errores_tecnicos error_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.log_errores_tecnicos ALTER COLUMN error_id SET DEFAULT nextval('public.log_errores_tecnicos_error_id_seq'::regclass);


--
-- Name: notificacion notificacion_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notificacion ALTER COLUMN notificacion_id SET DEFAULT nextval('public.notificacion_notificacion_id_seq'::regclass);


--
-- Name: persona persona_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.persona ALTER COLUMN persona_id SET DEFAULT nextval('public.persona_persona_id_seq'::regclass);


--
-- Name: prevision_trabajador prevision_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.prevision_trabajador ALTER COLUMN prevision_id SET DEFAULT nextval('public.prevision_trabajador_prevision_id_seq'::regclass);


--
-- Name: progreso_liquidacion_wizard progreso_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.progreso_liquidacion_wizard ALTER COLUMN progreso_id SET DEFAULT nextval('public.progreso_liquidacion_wizard_progreso_id_seq'::regclass);


--
-- Name: saldo_vacaciones saldo_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.saldo_vacaciones ALTER COLUMN saldo_id SET DEFAULT nextval('public.saldo_vacaciones_saldo_id_seq'::regclass);


--
-- Name: solicitud_cuenta solicitud_cuenta_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_cuenta ALTER COLUMN solicitud_cuenta_id SET DEFAULT nextval('public.solicitud_cuenta_solicitud_cuenta_id_seq'::regclass);


--
-- Name: solicitud_datos_personales solicitud_datos_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_datos_personales ALTER COLUMN solicitud_datos_id SET DEFAULT nextval('public.solicitud_datos_personales_solicitud_datos_id_seq'::regclass);


--
-- Name: solicitud_horas_extras solicitud_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_horas_extras ALTER COLUMN solicitud_id SET DEFAULT nextval('public.solicitud_horas_extras_solicitud_id_seq'::regclass);


--
-- Name: solicitud_vacaciones solicitud_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_vacaciones ALTER COLUMN solicitud_id SET DEFAULT nextval('public.solicitud_vacaciones_solicitud_id_seq'::regclass);


--
-- Name: tabla_tramos_impuesto tramo_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tabla_tramos_impuesto ALTER COLUMN tramo_id SET DEFAULT nextval('public.tabla_tramos_impuesto_tramo_id_seq'::regclass);


--
-- Name: trabajador trabajador_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trabajador ALTER COLUMN trabajador_id SET DEFAULT nextval('public.trabajador_trabajador_id_seq'::regclass);


--
-- Name: valor_utm utm_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.valor_utm ALTER COLUMN utm_id SET DEFAULT nextval('public.valor_utm_utm_id_seq'::regclass);


--
-- Name: verificacion_cuenta verificacion_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.verificacion_cuenta ALTER COLUMN verificacion_id SET DEFAULT nextval('public.verificacion_cuenta_verificacion_id_seq'::regclass);


--
-- Data for Name: administrador; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.administrador (administrador_id, persona_id) FROM stdin;
1	1
\.


--
-- Data for Name: anticipo_sueldo; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.anticipo_sueldo (anticipo_id, monto_clp, periodo, folio_autorizacion, estado, tipo_anticipo, trabajador_id, liquidacion_id, aprobado_por) FROM stdin;
\.


--
-- Data for Name: aplicacion_bono_regla; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.aplicacion_bono_regla (aplicacion_id, bono_id, trabajador_id, periodo, cumple_condicion, monto_aplicado, fecha_registro, registrado_por) FROM stdin;
\.


--
-- Data for Name: asignacion_no_imponible; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.asignacion_no_imponible (asignacion_id, trabajador_id, concepto, monto_total_mensual, dias_periodo, monto_exento, monto_excedente, periodo, fecha_registro, registrado_por) FROM stdin;
\.


--
-- Data for Name: asistencia; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.asistencia (asistencia_id, fecha, estado_dia, hora_entrada, hora_salida, dias_inasistencia, periodo, semana_corrida, trabajador_id, feriado_id) FROM stdin;
\.


--
-- Data for Name: auditoria_bono_descuento; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.auditoria_bono_descuento (auditoria_id, administrador_id, nombre_administrador_historico, rut_administrador_historico, fecha_hora, trabajador_id, rut_trabajador_historico, tipo_ajuste, concepto, monto_clp) FROM stdin;
\.


--
-- Data for Name: bono_excepcional; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.bono_excepcional (bono_id, trabajador_id, concepto, monto_clp, clasificacion, periodo, fecha_registro, registrado_por) FROM stdin;
\.


--
-- Data for Name: bono_imponible; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.bono_imponible (bono_id, trabajador_id, tipo_bono, concepto_otros, monto_clp, periodo, fecha_registro, registrado_por) FROM stdin;
\.


--
-- Data for Name: bono_regla; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.bono_regla (bono_id, nombre_concepto, condicion_texto, monto_fijo_clp, porcentaje_base, clasificacion, activo, concepto_id) FROM stdin;
\.


--
-- Data for Name: calculo_atraso; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.calculo_atraso (calculo_atraso_id, minutos_atraso, asistencia_id) FROM stdin;
\.


--
-- Data for Name: calculo_horas; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.calculo_horas (calculo_id, monto_clp, horas_id) FROM stdin;
\.


--
-- Data for Name: calculo_monto_honorario; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.calculo_monto_honorario (calculo_monto_id, monto_retencion, honorario_liquido, liquidacion_honorario_id) FROM stdin;
\.


--
-- Data for Name: calculo_monto_no_imponible; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.calculo_monto_no_imponible (calculo_monto_id, monto_exento, monto_excedente, asignacion_id) FROM stdin;
\.


--
-- Data for Name: calculo_monto_proporcional; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.calculo_monto_proporcional (calculo_monto_id, monto_proporcional, calculo_id) FROM stdin;
\.


--
-- Data for Name: calculo_proporcional; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.calculo_proporcional (calculo_id, trabajador_id, dias_trabajados, sueldo_diario, monto_proporcional, colacion_proporcional, locomocion_proporcional, periodo, motivo, fecha_registro, registrado_por) FROM stdin;
\.


--
-- Data for Name: certificados_afp; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.certificados_afp (id, nombre_archivo, archivo_pdf, tamano_bytes, fecha_subida, trabajador_id, subido_por) FROM stdin;
\.


--
-- Data for Name: compensacion_progresiva; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.compensacion_progresiva (compensacion_id, trabajador_id, dias_compensados, monto_clp, estado, fecha_solicitud, fecha_decision, observacion, aprobado_por) FROM stdin;
\.


--
-- Data for Name: concepto_remuneracion; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.concepto_remuneracion (concepto_id, nombre, tipo, clasificacion, descripcion, activo, es_base, fecha_modificacion, modificado_por) FROM stdin;
1	Sueldo base	Fijo	Imponible	Remuneracion base mensual pactada en el contrato de trabajo.	t	t	2026-12-08 15:18:15.152567	\N
2	Horas extras	Variable	Imponible	Recargo del 50% sobre la hora ordinaria por horas trabajadas fuera de la jornada (Art. 32).	t	t	2026-12-08 15:18:15.152567	\N
3	AFP	Fijo	No imponible	Cotizacion previsional obligatoria descontada segun la AFP del trabajador.	t	t	2026-12-08 15:18:15.152567	\N
4	Institucion de salud	Fijo	No imponible	Cotizacion de salud (Fonasa o Isapre) descontada mensualmente.	t	t	2026-12-08 15:18:15.152567	\N
\.


--
-- Data for Name: config_aportes_empleador; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.config_aportes_empleador (aporte_id, concepto, tasa_porcentaje, fecha_modificacion, modificado_por) FROM stdin;
1	Seguro_Cesantia_Empresa	2.40	2026-12-08 15:18:15.152567	\N
2	SIS	1.88	2026-12-08 15:18:15.152567	\N
3	Expectativa_Vida	0.90	2026-12-08 15:18:15.152567	\N
4	Aporte_Capitalizacion	0.10	2026-12-08 15:18:15.152567	\N
\.


--
-- Data for Name: config_gratificacion; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.config_gratificacion (config_id, modalidad, porcentaje_anual, limite_imm_anual, porcentaje_mensual, fecha_modificacion, modificado_por) FROM stdin;
1	Proporcional	30.00	4.75	25.00	2026-12-08 15:18:15.152567	\N
\.


--
-- Data for Name: config_retencion_honorario; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.config_retencion_honorario (retencion_id, tasa_retencion, anio, fecha_ingreso, ingresado_por) FROM stdin;
\.


--
-- Data for Name: config_tasas_afp; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.config_tasas_afp (afp_id, nombre_afp, tasa_total_porcentaje, fecha_modificacion, modificado_por) FROM stdin;
1	AFP Uno	10.46	2026-12-08 15:18:15.152567	\N
2	AFP Modelo	10.58	2026-12-08 15:18:15.152567	\N
3	AFP PlanVital	11.16	2026-12-08 15:18:15.152567	\N
4	AFP Habitat	11.27	2026-12-08 15:18:15.152567	\N
5	AFP Capital	11.44	2026-12-08 15:18:15.152567	\N
6	AFP Cuprum	11.44	2026-12-08 15:18:15.152567	\N
7	AFP ProVida	11.45	2026-12-08 15:18:15.152567	\N
\.


--
-- Data for Name: config_tasas_salud; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.config_tasas_salud (salud_id, institucion, tasa_porcentaje, fecha_modificacion, modificado_por) FROM stdin;
1	Fonasa	7.00	2026-12-08 15:18:15.152567	\N
2	Isapre	7.00	2026-12-08 15:18:15.152567	\N
\.


--
-- Data for Name: config_topes_no_imponibles; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.config_topes_no_imponibles (config_id, concepto, monto_exento_diario, fecha_modificacion, modificado_por) FROM stdin;
1	Movilizacion	60000.00	2026-12-08 15:18:15.152567	\N
2	Colacion	60000.00	2026-12-08 15:18:15.152567	\N
\.


--
-- Data for Name: config_valor_imm; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.config_valor_imm (imm_id, valor_clp, mes, anio, fecha_ingreso, ingresado_por) FROM stdin;
\.


--
-- Data for Name: config_valor_uf; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.config_valor_uf (uf_id, valor_uf, tope_afp_salud, tope_afc, mes, anio, fecha_ingreso, ingresado_por) FROM stdin;
\.


--
-- Data for Name: confirmacion_movilizacion_colacion; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.confirmacion_movilizacion_colacion (confirmacion_id, periodo, monto_movilizacion, monto_colacion, administrador_id, fecha_confirmacion) FROM stdin;
\.


--
-- Data for Name: contrato; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.contrato (contrato_id, tipo_contrato, fecha_ingreso, fecha_vencimiento, tipo_afp, institucion_salud, cargo, sueldo_base, jornada_semanal_horas, turno, renovado, estado, trabajador_id) FROM stdin;
1	Indefinido	2016-03-01	\N	Habitat	Isapre	Enfermera jefa	1850000.00	42.00	Turno Fijo	f	activo	1
2	Indefinido	2021-08-02	\N	Modelo	Fonasa	Técnico en enfermería	780000.00	42.00	Turno Fijo	f	activo	2
3	Indefinido	2019-05-06	\N	Provida	Isapre	Enfermera clínica	1350000.00	42.00	Turno Fijo	f	activo	3
4	Indefinido	2023-01-09	\N	Uno	Fonasa	Técnico en enfermería	720000.00	42.00	Turno Fijo	f	activo	4
5	Indefinido	2018-10-15	\N	Capital	Isapre	Matrona	1520000.00	42.00	Turno Fijo	f	activo	5
6	Indefinido	2015-07-01	\N	Cuprum	Isapre	Tecnólogo médico	1690000.00	42.00	Turno Fijo	f	activo	6
7	Indefinido	2022-04-04	\N	Planvital	Fonasa	Técnico de laboratorio	760000.00	42.00	Turno Fijo	f	activo	7
8	Indefinido	2024-06-03	\N	Modelo	Fonasa	Auxiliar de laboratorio	620000.00	42.00	Turno Fijo	f	activo	8
9	Indefinido	2020-02-17	\N	Habitat	Fonasa	Recepcionista	680000.00	42.00	Turno Fijo	f	activo	9
10	Indefinido	2017-09-11	\N	Provida	Isapre	Ejecutivo de admisión	890000.00	42.00	Turno Fijo	f	activo	10
11	Plazo Fijo	2025-03-03	\N	Uno	Fonasa	Encargada de agenda	700000.00	42.00	Turno Fijo	f	activo	11
12	Plazo Fijo	2026-11-02	\N	Modelo	Fonasa	Recepcionista	650000.00	42.00	Turno Fijo	f	activo	12
\.


--
-- Data for Name: cotizaciones_previas; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.cotizaciones_previas (cotiz_id, meses_cotizados_previos, meses_cotizados_total, fecha_presentacion_certificado, ruta_archivo, trabajador_id, administrador_id) FROM stdin;
\.


--
-- Data for Name: cuenta_acceso; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.cuenta_acceso (cuenta_id, correo_institucional, contrasena, rol, bloqueada, intentos_fallidos, bloqueada_hasta, activo, cuenta_verificada, persona_id, estado_cuenta, codigo_vinculacion, fecha_solicitud, ip_solicitud, debe_cambiar_contrasena) FROM stdin;
4	demo.fernanda.soto@accaconcagua.cl	$2b$12$b2EL5klSXGVqAlBAt60weOn2.7LQ/0219XNRt.Xou9fJvQiqmHfnW	usuario	f	0	\N	t	t	4	activa	\N	\N	\N	f
5	demo.diego.araya@accaconcagua.cl	$2b$12$WmbkG9Q41yGsJVz60BMoMOnE/BfvkWBtR4u69DUQL.7mb/Z.MLe5e	usuario	f	0	\N	t	t	5	activa	\N	\N	\N	t
6	demo.javiera.reyes@accaconcagua.cl	$2b$12$nKVx7kQQuIpPJfkmmq2kYOZjE3K/0evHOx05LK4ocq20whpoFQ9Ke	usuario	f	0	\N	t	t	6	activa	\N	\N	\N	f
7	demo.sebastian.vera@accaconcagua.cl	$2b$12$VG/9esvFxH7DAICLmwwVD.5w.5Yan9aohIgF/agDmWOHZAJp1JfgC	jefe	f	0	\N	t	t	7	activa	\N	\N	\N	f
8	demo.camila.rojas@accaconcagua.cl	$2b$12$5Ry69bkV/Uxn2F6i4iv5J.xFvX1VhCf57yEzau3RbiSze5PSqTojS	usuario	f	0	\N	t	t	8	activa	\N	\N	\N	f
9	demo.tomas.fuentes@accaconcagua.cl	$2b$12$191w7yfkv/UAhTZ2KHccUO6yqgCyVLwbiC.gcYjqlwFyKV6iHESUq	usuario	f	5	2099-01-01 00:00:00	t	t	9	activa	\N	\N	\N	f
10	demo.valentina.diaz@accaconcagua.cl	$2b$12$d2azfwNUSbyqEmtMbo0Wn.9dfZDwnymiDfcV9bWfBN0yLykrRK/g.	usuario	f	0	\N	t	t	10	activa	\N	\N	\N	f
11	demo.nicolas.castro@accaconcagua.cl	$2b$12$ZNY/CCGNAOv1rQZZqfAtVeCK9V1EydIfOkfGzAZArhT0z5cf8ROjK	usuario	f	0	\N	t	t	11	activa	\N	\N	\N	f
12	demo.antonia.silva@accaconcagua.cl	$2b$12$op8giq92CnFa5640X82jXe13f2HMoTwEp0kPV4P2vd8FQqCwwoEgK	usuario	f	0	\N	t	t	12	activa	\N	\N	\N	t
13	demo.benjamin.lagos@accaconcagua.cl	$2b$12$0F9Vb3wyj8tgqDR/CqNuguNirmIyyPu0CrlRlk4Fv7BZ.mZL8o9J6	usuario	f	0	\N	t	t	13	pendiente	199363	2026-12-17 02:18:16.414195	\N	f
2	demo.jefe@accaconcagua.cl	$2b$12$1ZvQxx3KObj.95ORmAj.NuFSkw1uBCl2QNOhnJls2EFEnvu9EPUt.	jefe	f	0	\N	t	t	2	activa	\N	\N	\N	f
3	demo.trabajador@accaconcagua.cl	$2b$12$1ZvQxx3KObj.95ORmAj.NuFSkw1uBCl2QNOhnJls2EFEnvu9EPUt.	usuario	f	0	\N	t	t	3	activa	\N	\N	\N	f
1	demo.admin@accaconcagua.cl	$2b$12$1ZvQxx3KObj.95ORmAj.NuFSkw1uBCl2QNOhnJls2EFEnvu9EPUt.	admin	f	0	\N	t	t	1	activa	\N	\N	\N	f
\.


--
-- Data for Name: departamento; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.departamento (departamento_id, nombre, codigo, descripcion) FROM stdin;
1	Informatica	TI	Departamento de Informatica
2	Administracion	ADM	Departamento de Administracion
3	Atención de pacientes	SC	Admisión, agenda y recepción
4	Enfermería	ENF	Equipo de enfermería y TENS
5	Laboratorio clínico	LAB	Toma de muestras y análisis
\.


--
-- Data for Name: descuento; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.descuento (descuento_id, tipo_descuento, monto_clp, dias_evento, saldo_pendiente, fecha_evento, periodo, subtipo_prestamo, monto_prestamo_total, numero_cuota, total_cuotas, trabajador_id, liquidacion_id, registrado_por) FROM stdin;
\.


--
-- Data for Name: detalle_calculo_liquidacion; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.detalle_calculo_liquidacion (detalle_id, liquidacion_id, concepto, valores_entrada, formula_regla, referencia_legal, resultado_clp, fecha_registro) FROM stdin;
\.


--
-- Data for Name: documento; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.documento (documento_id, tipo_documento, periodo, fecha_carga, codigo_verificacion, comprobante_pdf, cargado_por, trabajador_id) FROM stdin;
\.


--
-- Data for Name: feriado; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.feriado (feriado_id, fecha, descripcion) FROM stdin;
1	2025-01-01	Año Nuevo
2	2025-04-18	Viernes Santo
3	2025-04-19	Sabado Santo
4	2025-05-01	Dia del Trabajo
5	2025-05-21	Glorias Navales
6	2025-06-20	Dia Pueblos Indigenas
7	2025-06-29	San Pedro y San Pablo
8	2025-07-16	Virgen del Carmen
9	2025-08-15	Asuncion de la Virgen
10	2025-09-18	Independencia Nacional
11	2025-09-19	Glorias del Ejercito
12	2025-10-12	Encuentro Dos Mundos
13	2025-10-31	Dia Iglesias Evangelicas
14	2025-11-01	Dia Todos los Santos
15	2025-11-16	Elecciones
16	2025-12-08	Inmaculada Concepcion
17	2025-12-25	Navidad
18	2026-01-01	Año Nuevo
19	2026-04-03	Viernes Santo
20	2026-04-04	Sabado Santo
21	2026-05-01	Dia del Trabajo
22	2026-05-21	Glorias Navales
23	2026-06-22	Dia Pueblos Indigenas
24	2026-06-29	San Pedro y San Pablo
25	2026-07-16	Virgen del Carmen
26	2026-08-15	Asuncion de la Virgen
27	2026-09-18	Independencia Nacional
28	2026-09-19	Glorias del Ejercito
29	2026-10-12	Encuentro Dos Mundos
30	2026-10-31	Dia Iglesias Evangelicas
31	2026-11-01	Dia Todos los Santos
32	2026-12-08	Inmaculada Concepcion
33	2026-12-25	Navidad
\.


--
-- Data for Name: finiquito; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.finiquito (finiquito_id, fecha_termino, causal_desvinculacion, vacaciones_proporcionales_clp, vacaciones_progresivas_clp, indemnizacion, anios_de_servicio, total_finiquito, ruta_pdf, trabajador_id, contrato_id) FROM stdin;
\.


--
-- Data for Name: horas_extras; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.horas_extras (horas_id, cantidad_horas, valor_hora_ordinaria, estado, periodo, fecha_aprobacion, trabajador_id, revisado_por) FROM stdin;
\.


--
-- Data for Name: jefe; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.jefe (jefe_id, area, trabajador_id, persona_id, departamento_id) FROM stdin;
1	Enfermería	1	2	4
2	Laboratorio clínico	6	7	5
\.


--
-- Data for Name: licencia_medica; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.licencia_medica (licencia_id, tipo_de_licencia, fecha_inicio, fecha_fin, entidad_emisora, descuento_proporcional, periodo, trabajador_id, ingresado_por) FROM stdin;
\.


--
-- Data for Name: liquidacion; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.liquidacion (liquidacion_id, mes, anio, periodo, tipo_liquidacion, observacion_complementaria, liquido_a_pagar, sueldo_base, total_haberes_imponible, total_haberes_no_imponible, descuento_afp, descuento_salud, descuento_afc_trabajador, aporte_afc_empleador, impuesto_unico, utm_valor_clp, gratificacion, horas_extras, sueldo_proporcional, dias_trabajados, total_descuento, costo_total_empleador, estado, fecha_cierre, trabajador_id, contrato_id, cerrada_por, config_id, utm_id) FROM stdin;
\.


--
-- Data for Name: liquidacion_honorario; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.liquidacion_honorario (liquidacion_honorario_id, trabajador_id, periodo, numero_boleta, fecha_emision, periodo_prestacion, descripcion_trabajo, honorario_bruto, tasa_retencion_aplicada, fecha_registro, registrado_por) FROM stdin;
\.


--
-- Data for Name: liquidaciones_pdf; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.liquidaciones_pdf (liquidacion_pdf_id, periodo, nombre_archivo, archivo_pdf, tamano_bytes, codigo_verificacion, disponible, fecha_subida, trabajador_id, subido_por) FROM stdin;
\.


--
-- Data for Name: notificacion; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.notificacion (notificacion_id, tipo, mensaje, fecha_envio, urgente, canal, dias_restantes, trabajador_id, solicitud_id, contrato_id) FROM stdin;
\.


--
-- Data for Name: persona; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.persona (persona_id, rut, primer_nombre, segundo_nombre, apellido_paterno, apellido_materno, correo_institucional, telefono, direccion, fecha_nacimiento, activo, cargo, fecha_ingreso, tipo_afp, institucion_salud) FROM stdin;
1	21.546.026-6	Daniela	Ignacia	Fernández	Ríos	demo.admin@accaconcagua.cl	+56 9 7026 1026	Calle Ficticia 126, Los Andes	1982-06-14	t	Encargada de RR. HH.	2014-04-01	Habitat	Isapre
2	21.683.937-4	Carolina	Andrea	Muñoz	Saavedra	demo.jefe@accaconcagua.cl	+56 9 8937 3937	Calle Ficticia 337, Los Andes	1976-01-05	t	Enfermera jefa	2016-03-01	Habitat	Isapre
3	21.821.848-2	Matías	Ignacio	Pérez	Contreras	demo.trabajador@accaconcagua.cl	+56 9 6848 6848	Calle Ficticia 548, Los Andes	1978-02-06	t	Técnico en enfermería	2021-08-02	Modelo	Fonasa
4	21.959.759-2	Fernanda	\N	Soto	Villalobos	demo.fernanda.soto@accaconcagua.cl	+56 9 8759 9759	Calle Ficticia 759, Los Andes	1980-03-07	t	Enfermera clínica	2019-05-06	Provida	Isapre
5	22.097.670-K	Diego	Alonso	Araya	Tapia	demo.diego.araya@accaconcagua.cl	+56 9 6670 3670	Calle Ficticia 970, Los Andes	1982-04-08	t	Técnico en enfermería	2023-01-09	Uno	Fonasa
6	22.235.581-8	Javiera	Paz	Reyes	Molina	demo.javiera.reyes@accaconcagua.cl	+56 9 8581 6581	Calle Ficticia 281, Los Andes	1984-05-09	t	Matrona	2018-10-15	Capital	Isapre
7	22.373.492-8	Sebastián	\N	Vera	Gallardo	demo.sebastian.vera@accaconcagua.cl	+56 9 6492 9492	Calle Ficticia 492, Los Andes	1986-06-10	t	Tecnólogo médico	2015-07-01	Cuprum	Isapre
8	22.511.403-K	Camila	Belén	Rojas	Espinoza	demo.camila.rojas@accaconcagua.cl	+56 9 8403 3403	Calle Ficticia 703, Los Andes	1988-07-11	t	Técnico de laboratorio	2022-04-04	Planvital	Fonasa
9	22.649.314-K	Tomás	\N	Fuentes	Herrera	demo.tomas.fuentes@accaconcagua.cl	+56 9 6314 6314	Calle Ficticia 914, Los Andes	1990-08-12	t	Auxiliar de laboratorio	2024-06-03	Modelo	Fonasa
10	22.787.225-K	Valentina	Sofía	Díaz	Núñez	demo.valentina.diaz@accaconcagua.cl	+56 9 8225 9225	Calle Ficticia 225, Los Andes	1992-09-13	t	Recepcionista	2020-02-17	Habitat	Fonasa
11	22.925.136-8	Nicolás	Andrés	Castro	Pizarro	demo.nicolas.castro@accaconcagua.cl	+56 9 6136 3136	Calle Ficticia 436, Los Andes	1994-10-14	t	Ejecutivo de admisión	2017-09-11	Provida	Isapre
12	23.063.047-K	Antonia	\N	Silva	Cortés	demo.antonia.silva@accaconcagua.cl	+56 9 8047 6047	Calle Ficticia 647, Los Andes	1996-11-15	t	Encargada de agenda	2025-03-03	Uno	Fonasa
13	23.200.958-6	Benjamín	\N	Lagos	Morales	demo.benjamin.lagos@accaconcagua.cl	+56 9 5958 8958	Calle Ficticia 858, Los Andes	1998-12-16	t	Recepcionista	2026-11-02	Modelo	Fonasa
\.


--
-- Data for Name: prevision_trabajador; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.prevision_trabajador (prevision_id, trabajador_id, tipo_afp, institucion_salud, vigente_desde, vigente_hasta) FROM stdin;
1	1	Habitat	Isapre	2026-12-16	\N
2	2	Modelo	Fonasa	2026-12-16	\N
3	3	Provida	Isapre	2026-12-16	\N
4	4	Uno	Fonasa	2026-12-16	\N
5	5	Capital	Isapre	2026-12-16	\N
6	6	Cuprum	Isapre	2026-12-16	\N
7	7	Planvital	Fonasa	2026-12-16	\N
8	8	Modelo	Fonasa	2026-12-16	\N
9	9	Habitat	Fonasa	2026-12-16	\N
10	10	Provida	Isapre	2026-12-16	\N
11	11	Uno	Fonasa	2026-12-16	\N
12	12	Modelo	Fonasa	2026-12-16	\N
\.


--
-- Data for Name: progreso_liquidacion_wizard; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.progreso_liquidacion_wizard (progreso_id, trabajador_id, periodo, paso_actual, administrador_id, fecha_actualizacion) FROM stdin;
\.


--
-- Data for Name: saldo_vacaciones; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.saldo_vacaciones (saldo_id, dias_disponibles, dias_progresivos, dias_utilizados, dias_acumulados, dias_vendidos, periodo_sin_uso, ultimo_incremento_anual, ultima_actualizacion, trabajador_id) FROM stdin;
1	14	0	147	161.0000	0	0	\N	2026-12-16 23:18:14.36142	1
3	9	0	105	114.0000	0	0	\N	2026-12-16 23:18:14.36142	3
4	21	0	38	59.0000	0	0	\N	2026-12-16 23:18:14.36142	4
5	26	0	96	122.0000	0	0	\N	2026-12-16 23:18:14.36142	5
6	12	0	159	171.0000	0	0	\N	2026-12-16 23:18:14.36142	6
7	7	0	63	70.0000	0	0	\N	2026-12-16 23:18:14.36142	7
8	10	0	28	38.0000	0	0	\N	2026-12-16 23:18:14.36142	8
9	16	0	85	101.0000	0	0	\N	2026-12-16 23:18:14.36142	9
10	22	0	117	139.0000	0	0	\N	2026-12-16 23:18:14.36142	10
11	11	0	15	26.0000	0	0	\N	2026-12-16 23:18:14.36142	11
12	1	0	0	1.0000	0	0	\N	2026-12-16 23:18:14.36142	12
2	18	0	62	80.0000	0	0	\N	2026-12-16 23:18:14.36142	2
\.


--
-- Data for Name: schema_migraciones; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.schema_migraciones (version, nombre, aplicada_en) FROM stdin;
001	001_indices_llaves_foraneas.sql	2026-12-12 02:43:47.706961-03
002	002_separacion_por_normativa.sql	2026-12-12 02:44:39.501887-03
003	003_rls_tablas_nuevas.sql	2026-12-12 03:02:45.417808-03
\.


--
-- Data for Name: solicitud_cuenta; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.solicitud_cuenta (solicitud_cuenta_id, cuenta_id, estado, codigo_vinculacion, fecha_solicitud, ip_solicitud, fecha_resolucion, resuelta_por) FROM stdin;
1	1	activa	\N	\N	\N	\N	\N
2	2	activa	\N	\N	\N	\N	\N
3	3	activa	\N	\N	\N	\N	\N
4	4	activa	\N	\N	\N	\N	\N
5	5	activa	\N	\N	\N	\N	\N
6	6	activa	\N	\N	\N	\N	\N
7	7	activa	\N	\N	\N	\N	\N
8	8	activa	\N	\N	\N	\N	\N
9	9	activa	\N	\N	\N	\N	\N
10	10	activa	\N	\N	\N	\N	\N
11	11	activa	\N	\N	\N	\N	\N
12	12	activa	\N	\N	\N	\N	\N
13	13	pendiente	199363	2026-12-17 02:18:16.414195-03	\N	\N	\N
\.


--
-- Data for Name: solicitud_datos_personales; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.solicitud_datos_personales (solicitud_datos_id, persona_id, tipo_solicitud, campo_afectado, detalle, estado, respuesta_admin, fecha_solicitud, fecha_respuesta, resuelta_por) FROM stdin;
\.


--
-- Data for Name: solicitud_horas_extras; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.solicitud_horas_extras (solicitud_id, trabajador_id, periodo, cantidad_horas, estado, observacion, fecha_solicitud, fecha_decision, aprobado_por) FROM stdin;
\.


--
-- Data for Name: solicitud_vacaciones; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.solicitud_vacaciones (solicitud_id, fecha_inicio, fecha_fin, dias_habiles, estado, tipo_dias, observacion, fecha_decision, saldo_actualizado, comprobante_pdf, fecha_solicitud, trabajador_id, revisado_por) FROM stdin;
1	2026-12-28	2027-01-08	9	Pendiente	normal	\N	\N	\N	\N	2026-12-08 00:00:00	2	\N
2	2027-01-18	2027-01-29	10	Pendiente	normal	\N	\N	\N	\N	2026-12-29 00:00:00	3	\N
3	2027-02-01	2027-02-05	5	Pendiente	normal	\N	\N	\N	\N	2027-01-12 00:00:00	7	\N
4	2026-09-14	2026-09-25	8	Aprobada	normal	Buen descanso	2026-08-27 00:00:00	\N	\N	2026-08-25 00:00:00	2	1
5	2026-07-06	2026-07-17	10	Aprobada	normal	Aprobado	2026-06-18 00:00:00	\N	\N	2026-06-16 00:00:00	5	1
6	2026-10-05	2026-10-09	5	Rechazada	normal	Coincide con el cierre de mes; reprogramar por favor	2026-09-17 00:00:00	\N	\N	2026-09-15 00:00:00	10	1
\.


--
-- Data for Name: supervision; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.supervision (administrador_id, trabajador_id, area_supervision, tipo_supervision) FROM stdin;
\.


--
-- Data for Name: tabla_tramos_impuesto; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.tabla_tramos_impuesto (tramo_id, tramo_numero, desde_utm, hasta_utm, factor, rebaja_utm, fecha_modificacion, modificado_por) FROM stdin;
1	1	0.00	13.50	0.0000	0.00	2026-12-08 15:18:15.152567	\N
2	2	13.50	30.00	0.0400	0.54	2026-12-08 15:18:15.152567	\N
3	3	30.00	50.00	0.0800	1.74	2026-12-08 15:18:15.152567	\N
4	4	50.00	70.00	0.1350	4.49	2026-12-08 15:18:15.152567	\N
5	5	70.00	90.00	0.2300	11.14	2026-12-08 15:18:15.152567	\N
6	6	90.00	120.00	0.3040	17.80	2026-12-08 15:18:15.152567	\N
7	7	120.00	310.00	0.3500	23.32	2026-12-08 15:18:15.152567	\N
8	8	310.00	\N	0.4000	38.82	2026-12-08 15:18:15.152567	\N
\.


--
-- Data for Name: trabajador; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.trabajador (trabajador_id, discapacidad, meses_cotizados_previos, persona_id, departamento_id) FROM stdin;
1	\N	60	2	4
2	\N	0	3	4
3	\N	0	4	4
4	\N	60	5	4
5	\N	0	6	4
6	\N	0	7	5
7	\N	60	8	5
8	\N	0	9	5
9	\N	0	10	3
10	\N	60	11	3
11	\N	0	12	3
12	\N	0	13	3
\.


--
-- Data for Name: trabajador_dato_sensible; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.trabajador_dato_sensible (trabajador_id, discapacidad, actualizado_en) FROM stdin;
\.


--
-- Data for Name: valor_utm; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.valor_utm (utm_id, valor_clp, mes, anio, fecha_ingreso, ingresado_por) FROM stdin;
\.


--
-- Data for Name: verificacion_cuenta; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.verificacion_cuenta (verificacion_id, cuenta_id, token, fecha_creacion, fecha_expiracion, usado) FROM stdin;
\.


--
-- Name: administrador_administrador_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.administrador_administrador_id_seq', 1, true);


--
-- Name: anticipo_sueldo_anticipo_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.anticipo_sueldo_anticipo_id_seq', 1, false);


--
-- Name: aplicacion_bono_regla_aplicacion_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.aplicacion_bono_regla_aplicacion_id_seq', 1, false);


--
-- Name: asignacion_no_imponible_asignacion_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.asignacion_no_imponible_asignacion_id_seq', 1, false);


--
-- Name: asistencia_asistencia_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.asistencia_asistencia_id_seq', 1, false);


--
-- Name: auditoria_acceso_acceso_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.auditoria_acceso_acceso_id_seq', 5, true);


--
-- Name: auditoria_bono_descuento_auditoria_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.auditoria_bono_descuento_auditoria_id_seq', 1, false);


--
-- Name: bono_excepcional_bono_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.bono_excepcional_bono_id_seq', 1, false);


--
-- Name: bono_imponible_bono_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.bono_imponible_bono_id_seq', 1, false);


--
-- Name: bono_regla_bono_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.bono_regla_bono_id_seq', 1, false);


--
-- Name: calculo_atraso_calculo_atraso_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.calculo_atraso_calculo_atraso_id_seq', 1, false);


--
-- Name: calculo_horas_calculo_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.calculo_horas_calculo_id_seq', 1, false);


--
-- Name: calculo_monto_honorario_calculo_monto_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.calculo_monto_honorario_calculo_monto_id_seq', 1, false);


--
-- Name: calculo_monto_no_imponible_calculo_monto_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.calculo_monto_no_imponible_calculo_monto_id_seq', 1, false);


--
-- Name: calculo_monto_proporcional_calculo_monto_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.calculo_monto_proporcional_calculo_monto_id_seq', 1, false);


--
-- Name: calculo_proporcional_calculo_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.calculo_proporcional_calculo_id_seq', 1, false);


--
-- Name: certificados_afp_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.certificados_afp_id_seq', 1, false);


--
-- Name: compensacion_progresiva_compensacion_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.compensacion_progresiva_compensacion_id_seq', 1, false);


--
-- Name: concepto_remuneracion_concepto_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.concepto_remuneracion_concepto_id_seq', 4, true);


--
-- Name: config_aportes_empleador_aporte_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.config_aportes_empleador_aporte_id_seq', 4, true);


--
-- Name: config_gratificacion_config_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.config_gratificacion_config_id_seq', 1, true);


--
-- Name: config_retencion_honorario_retencion_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.config_retencion_honorario_retencion_id_seq', 1, false);


--
-- Name: config_tasas_afp_afp_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.config_tasas_afp_afp_id_seq', 7, true);


--
-- Name: config_tasas_salud_salud_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.config_tasas_salud_salud_id_seq', 2, true);


--
-- Name: config_topes_no_imponibles_config_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.config_topes_no_imponibles_config_id_seq', 2, true);


--
-- Name: config_valor_imm_imm_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.config_valor_imm_imm_id_seq', 1, false);


--
-- Name: config_valor_uf_uf_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.config_valor_uf_uf_id_seq', 1, false);


--
-- Name: confirmacion_movilizacion_colacion_confirmacion_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.confirmacion_movilizacion_colacion_confirmacion_id_seq', 1, false);


--
-- Name: contrato_contrato_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.contrato_contrato_id_seq', 12, true);


--
-- Name: cotizaciones_previas_cotiz_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.cotizaciones_previas_cotiz_id_seq', 1, false);


--
-- Name: cuenta_acceso_cuenta_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.cuenta_acceso_cuenta_id_seq', 13, true);


--
-- Name: departamento_departamento_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.departamento_departamento_id_seq', 5, true);


--
-- Name: descuento_descuento_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.descuento_descuento_id_seq', 1, false);


--
-- Name: detalle_calculo_liquidacion_detalle_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.detalle_calculo_liquidacion_detalle_id_seq', 1, false);


--
-- Name: documento_documento_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.documento_documento_id_seq', 1, false);


--
-- Name: feriado_feriado_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.feriado_feriado_id_seq', 33, true);


--
-- Name: finiquito_finiquito_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.finiquito_finiquito_id_seq', 1, false);


--
-- Name: horas_extras_horas_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.horas_extras_horas_id_seq', 1, false);


--
-- Name: jefe_jefe_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.jefe_jefe_id_seq', 2, true);


--
-- Name: licencia_medica_licencia_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.licencia_medica_licencia_id_seq', 1, false);


--
-- Name: liquidacion_honorario_liquidacion_honorario_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.liquidacion_honorario_liquidacion_honorario_id_seq', 1, false);


--
-- Name: liquidacion_liquidacion_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.liquidacion_liquidacion_id_seq', 1, false);


--
-- Name: liquidaciones_pdf_liquidacion_pdf_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.liquidaciones_pdf_liquidacion_pdf_id_seq', 1, false);


--
-- Name: log_auditoria_log_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.log_auditoria_log_id_seq', 1, false);


--
-- Name: log_errores_tecnicos_error_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.log_errores_tecnicos_error_id_seq', 1, false);


--
-- Name: notificacion_notificacion_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.notificacion_notificacion_id_seq', 1, false);


--
-- Name: persona_persona_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.persona_persona_id_seq', 13, true);


--
-- Name: prevision_trabajador_prevision_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.prevision_trabajador_prevision_id_seq', 12, true);


--
-- Name: progreso_liquidacion_wizard_progreso_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.progreso_liquidacion_wizard_progreso_id_seq', 1, false);


--
-- Name: saldo_vacaciones_saldo_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.saldo_vacaciones_saldo_id_seq', 12, true);


--
-- Name: solicitud_cuenta_solicitud_cuenta_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.solicitud_cuenta_solicitud_cuenta_id_seq', 13, true);


--
-- Name: solicitud_datos_personales_solicitud_datos_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.solicitud_datos_personales_solicitud_datos_id_seq', 1, false);


--
-- Name: solicitud_horas_extras_solicitud_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.solicitud_horas_extras_solicitud_id_seq', 1, false);


--
-- Name: solicitud_vacaciones_solicitud_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.solicitud_vacaciones_solicitud_id_seq', 6, true);


--
-- Name: tabla_tramos_impuesto_tramo_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.tabla_tramos_impuesto_tramo_id_seq', 8, true);


--
-- Name: trabajador_trabajador_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.trabajador_trabajador_id_seq', 12, true);


--
-- Name: valor_utm_utm_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.valor_utm_utm_id_seq', 1, false);


--
-- Name: verificacion_cuenta_verificacion_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.verificacion_cuenta_verificacion_id_seq', 1, false);


--
-- Name: administrador administrador_persona_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.administrador
    ADD CONSTRAINT administrador_persona_id_key UNIQUE (persona_id);


--
-- Name: administrador administrador_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.administrador
    ADD CONSTRAINT administrador_pkey PRIMARY KEY (administrador_id);


--
-- Name: anticipo_sueldo anticipo_sueldo_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.anticipo_sueldo
    ADD CONSTRAINT anticipo_sueldo_pkey PRIMARY KEY (anticipo_id);


--
-- Name: aplicacion_bono_regla aplicacion_bono_regla_bono_id_trabajador_id_periodo_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.aplicacion_bono_regla
    ADD CONSTRAINT aplicacion_bono_regla_bono_id_trabajador_id_periodo_key UNIQUE (bono_id, trabajador_id, periodo);


--
-- Name: aplicacion_bono_regla aplicacion_bono_regla_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.aplicacion_bono_regla
    ADD CONSTRAINT aplicacion_bono_regla_pkey PRIMARY KEY (aplicacion_id);


--
-- Name: asignacion_no_imponible asignacion_no_imponible_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asignacion_no_imponible
    ADD CONSTRAINT asignacion_no_imponible_pkey PRIMARY KEY (asignacion_id);


--
-- Name: asignacion_no_imponible asignacion_no_imponible_trabajador_id_periodo_concepto_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asignacion_no_imponible
    ADD CONSTRAINT asignacion_no_imponible_trabajador_id_periodo_concepto_key UNIQUE (trabajador_id, periodo, concepto);


--
-- Name: asistencia asistencia_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asistencia
    ADD CONSTRAINT asistencia_pkey PRIMARY KEY (asistencia_id);


--
-- Name: asistencia asistencia_trabajador_fecha_unique; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asistencia
    ADD CONSTRAINT asistencia_trabajador_fecha_unique UNIQUE (trabajador_id, fecha);


--
-- Name: auditoria_acceso auditoria_acceso_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.auditoria_acceso
    ADD CONSTRAINT auditoria_acceso_pkey PRIMARY KEY (acceso_id);


--
-- Name: auditoria_bono_descuento auditoria_bono_descuento_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.auditoria_bono_descuento
    ADD CONSTRAINT auditoria_bono_descuento_pkey PRIMARY KEY (auditoria_id);


--
-- Name: bono_excepcional bono_excepcional_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bono_excepcional
    ADD CONSTRAINT bono_excepcional_pkey PRIMARY KEY (bono_id);


--
-- Name: bono_imponible bono_imponible_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bono_imponible
    ADD CONSTRAINT bono_imponible_pkey PRIMARY KEY (bono_id);


--
-- Name: bono_regla bono_regla_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bono_regla
    ADD CONSTRAINT bono_regla_pkey PRIMARY KEY (bono_id);


--
-- Name: calculo_atraso calculo_atraso_asistencia_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_atraso
    ADD CONSTRAINT calculo_atraso_asistencia_id_key UNIQUE (asistencia_id);


--
-- Name: calculo_atraso calculo_atraso_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_atraso
    ADD CONSTRAINT calculo_atraso_pkey PRIMARY KEY (calculo_atraso_id);


--
-- Name: calculo_horas calculo_horas_horas_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_horas
    ADD CONSTRAINT calculo_horas_horas_id_key UNIQUE (horas_id);


--
-- Name: calculo_horas calculo_horas_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_horas
    ADD CONSTRAINT calculo_horas_pkey PRIMARY KEY (calculo_id);


--
-- Name: calculo_monto_honorario calculo_monto_honorario_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_monto_honorario
    ADD CONSTRAINT calculo_monto_honorario_pkey PRIMARY KEY (calculo_monto_id);


--
-- Name: calculo_monto_no_imponible calculo_monto_no_imponible_asignacion_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_monto_no_imponible
    ADD CONSTRAINT calculo_monto_no_imponible_asignacion_id_key UNIQUE (asignacion_id);


--
-- Name: calculo_monto_no_imponible calculo_monto_no_imponible_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_monto_no_imponible
    ADD CONSTRAINT calculo_monto_no_imponible_pkey PRIMARY KEY (calculo_monto_id);


--
-- Name: calculo_monto_proporcional calculo_monto_proporcional_calculo_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_monto_proporcional
    ADD CONSTRAINT calculo_monto_proporcional_calculo_id_key UNIQUE (calculo_id);


--
-- Name: calculo_monto_proporcional calculo_monto_proporcional_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_monto_proporcional
    ADD CONSTRAINT calculo_monto_proporcional_pkey PRIMARY KEY (calculo_monto_id);


--
-- Name: calculo_proporcional calculo_proporcional_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_proporcional
    ADD CONSTRAINT calculo_proporcional_pkey PRIMARY KEY (calculo_id);


--
-- Name: calculo_proporcional calculo_proporcional_trabajador_id_periodo_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_proporcional
    ADD CONSTRAINT calculo_proporcional_trabajador_id_periodo_key UNIQUE (trabajador_id, periodo);


--
-- Name: certificados_afp certificados_afp_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.certificados_afp
    ADD CONSTRAINT certificados_afp_pkey PRIMARY KEY (id);


--
-- Name: certificados_afp certificados_afp_trabajador_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.certificados_afp
    ADD CONSTRAINT certificados_afp_trabajador_id_key UNIQUE (trabajador_id);


--
-- Name: compensacion_progresiva compensacion_progresiva_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.compensacion_progresiva
    ADD CONSTRAINT compensacion_progresiva_pkey PRIMARY KEY (compensacion_id);


--
-- Name: concepto_remuneracion concepto_remuneracion_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.concepto_remuneracion
    ADD CONSTRAINT concepto_remuneracion_pkey PRIMARY KEY (concepto_id);


--
-- Name: config_aportes_empleador config_aportes_empleador_concepto_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_aportes_empleador
    ADD CONSTRAINT config_aportes_empleador_concepto_key UNIQUE (concepto);


--
-- Name: config_aportes_empleador config_aportes_empleador_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_aportes_empleador
    ADD CONSTRAINT config_aportes_empleador_pkey PRIMARY KEY (aporte_id);


--
-- Name: config_gratificacion config_gratificacion_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_gratificacion
    ADD CONSTRAINT config_gratificacion_pkey PRIMARY KEY (config_id);


--
-- Name: config_retencion_honorario config_retencion_honorario_anio_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_retencion_honorario
    ADD CONSTRAINT config_retencion_honorario_anio_key UNIQUE (anio);


--
-- Name: config_retencion_honorario config_retencion_honorario_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_retencion_honorario
    ADD CONSTRAINT config_retencion_honorario_pkey PRIMARY KEY (retencion_id);


--
-- Name: config_tasas_afp config_tasas_afp_nombre_afp_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_tasas_afp
    ADD CONSTRAINT config_tasas_afp_nombre_afp_key UNIQUE (nombre_afp);


--
-- Name: config_tasas_afp config_tasas_afp_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_tasas_afp
    ADD CONSTRAINT config_tasas_afp_pkey PRIMARY KEY (afp_id);


--
-- Name: config_tasas_salud config_tasas_salud_institucion_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_tasas_salud
    ADD CONSTRAINT config_tasas_salud_institucion_key UNIQUE (institucion);


--
-- Name: config_tasas_salud config_tasas_salud_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_tasas_salud
    ADD CONSTRAINT config_tasas_salud_pkey PRIMARY KEY (salud_id);


--
-- Name: config_topes_no_imponibles config_topes_no_imponibles_concepto_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_topes_no_imponibles
    ADD CONSTRAINT config_topes_no_imponibles_concepto_key UNIQUE (concepto);


--
-- Name: config_topes_no_imponibles config_topes_no_imponibles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_topes_no_imponibles
    ADD CONSTRAINT config_topes_no_imponibles_pkey PRIMARY KEY (config_id);


--
-- Name: config_valor_imm config_valor_imm_mes_anio_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_valor_imm
    ADD CONSTRAINT config_valor_imm_mes_anio_key UNIQUE (mes, anio);


--
-- Name: config_valor_imm config_valor_imm_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_valor_imm
    ADD CONSTRAINT config_valor_imm_pkey PRIMARY KEY (imm_id);


--
-- Name: config_valor_uf config_valor_uf_mes_anio_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_valor_uf
    ADD CONSTRAINT config_valor_uf_mes_anio_key UNIQUE (mes, anio);


--
-- Name: config_valor_uf config_valor_uf_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_valor_uf
    ADD CONSTRAINT config_valor_uf_pkey PRIMARY KEY (uf_id);


--
-- Name: confirmacion_movilizacion_colacion confirmacion_movilizacion_colacion_periodo_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.confirmacion_movilizacion_colacion
    ADD CONSTRAINT confirmacion_movilizacion_colacion_periodo_key UNIQUE (periodo);


--
-- Name: confirmacion_movilizacion_colacion confirmacion_movilizacion_colacion_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.confirmacion_movilizacion_colacion
    ADD CONSTRAINT confirmacion_movilizacion_colacion_pkey PRIMARY KEY (confirmacion_id);


--
-- Name: contrato contrato_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contrato
    ADD CONSTRAINT contrato_pkey PRIMARY KEY (contrato_id);


--
-- Name: cotizaciones_previas cotizaciones_previas_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cotizaciones_previas
    ADD CONSTRAINT cotizaciones_previas_pkey PRIMARY KEY (cotiz_id);


--
-- Name: cuenta_acceso cuenta_acceso_correo_institucional_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cuenta_acceso
    ADD CONSTRAINT cuenta_acceso_correo_institucional_key UNIQUE (correo_institucional);


--
-- Name: cuenta_acceso cuenta_acceso_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cuenta_acceso
    ADD CONSTRAINT cuenta_acceso_pkey PRIMARY KEY (cuenta_id);


--
-- Name: departamento departamento_codigo_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.departamento
    ADD CONSTRAINT departamento_codigo_key UNIQUE (codigo);


--
-- Name: departamento departamento_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.departamento
    ADD CONSTRAINT departamento_pkey PRIMARY KEY (departamento_id);


--
-- Name: descuento descuento_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.descuento
    ADD CONSTRAINT descuento_pkey PRIMARY KEY (descuento_id);


--
-- Name: detalle_calculo_liquidacion detalle_calculo_liquidacion_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.detalle_calculo_liquidacion
    ADD CONSTRAINT detalle_calculo_liquidacion_pkey PRIMARY KEY (detalle_id);


--
-- Name: documento documento_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.documento
    ADD CONSTRAINT documento_pkey PRIMARY KEY (documento_id);


--
-- Name: feriado feriado_fecha_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.feriado
    ADD CONSTRAINT feriado_fecha_key UNIQUE (fecha);


--
-- Name: feriado feriado_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.feriado
    ADD CONSTRAINT feriado_pkey PRIMARY KEY (feriado_id);


--
-- Name: finiquito finiquito_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.finiquito
    ADD CONSTRAINT finiquito_pkey PRIMARY KEY (finiquito_id);


--
-- Name: horas_extras horas_extras_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.horas_extras
    ADD CONSTRAINT horas_extras_pkey PRIMARY KEY (horas_id);


--
-- Name: horas_extras horas_extras_trabajador_id_periodo_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.horas_extras
    ADD CONSTRAINT horas_extras_trabajador_id_periodo_key UNIQUE (trabajador_id, periodo);


--
-- Name: jefe jefe_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.jefe
    ADD CONSTRAINT jefe_pkey PRIMARY KEY (jefe_id);


--
-- Name: jefe jefe_trabajador_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.jefe
    ADD CONSTRAINT jefe_trabajador_id_key UNIQUE (trabajador_id);


--
-- Name: licencia_medica licencia_medica_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.licencia_medica
    ADD CONSTRAINT licencia_medica_pkey PRIMARY KEY (licencia_id);


--
-- Name: liquidacion_honorario liquidacion_honorario_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidacion_honorario
    ADD CONSTRAINT liquidacion_honorario_pkey PRIMARY KEY (liquidacion_honorario_id);


--
-- Name: liquidacion liquidacion_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidacion
    ADD CONSTRAINT liquidacion_pkey PRIMARY KEY (liquidacion_id);


--
-- Name: liquidaciones_pdf liquidaciones_pdf_codigo_verificacion_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidaciones_pdf
    ADD CONSTRAINT liquidaciones_pdf_codigo_verificacion_key UNIQUE (codigo_verificacion);


--
-- Name: liquidaciones_pdf liquidaciones_pdf_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidaciones_pdf
    ADD CONSTRAINT liquidaciones_pdf_pkey PRIMARY KEY (liquidacion_pdf_id);


--
-- Name: liquidaciones_pdf liquidaciones_pdf_trabajador_id_periodo_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidaciones_pdf
    ADD CONSTRAINT liquidaciones_pdf_trabajador_id_periodo_key UNIQUE (trabajador_id, periodo);


--
-- Name: log_auditoria log_auditoria_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.log_auditoria
    ADD CONSTRAINT log_auditoria_pkey PRIMARY KEY (log_id);


--
-- Name: log_errores_tecnicos log_errores_tecnicos_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.log_errores_tecnicos
    ADD CONSTRAINT log_errores_tecnicos_pkey PRIMARY KEY (error_id);


--
-- Name: notificacion notificacion_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notificacion
    ADD CONSTRAINT notificacion_pkey PRIMARY KEY (notificacion_id);


--
-- Name: persona persona_correo_institucional_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.persona
    ADD CONSTRAINT persona_correo_institucional_key UNIQUE (correo_institucional);


--
-- Name: persona persona_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.persona
    ADD CONSTRAINT persona_pkey PRIMARY KEY (persona_id);


--
-- Name: persona persona_rut_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.persona
    ADD CONSTRAINT persona_rut_key UNIQUE (rut);


--
-- Name: prevision_trabajador prevision_trabajador_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.prevision_trabajador
    ADD CONSTRAINT prevision_trabajador_pkey PRIMARY KEY (prevision_id);


--
-- Name: progreso_liquidacion_wizard progreso_liquidacion_wizard_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.progreso_liquidacion_wizard
    ADD CONSTRAINT progreso_liquidacion_wizard_pkey PRIMARY KEY (progreso_id);


--
-- Name: progreso_liquidacion_wizard progreso_liquidacion_wizard_trabajador_id_periodo_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.progreso_liquidacion_wizard
    ADD CONSTRAINT progreso_liquidacion_wizard_trabajador_id_periodo_key UNIQUE (trabajador_id, periodo);


--
-- Name: saldo_vacaciones saldo_vacaciones_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.saldo_vacaciones
    ADD CONSTRAINT saldo_vacaciones_pkey PRIMARY KEY (saldo_id);


--
-- Name: saldo_vacaciones saldo_vacaciones_trabajador_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.saldo_vacaciones
    ADD CONSTRAINT saldo_vacaciones_trabajador_id_key UNIQUE (trabajador_id);


--
-- Name: schema_migraciones schema_migraciones_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.schema_migraciones
    ADD CONSTRAINT schema_migraciones_pkey PRIMARY KEY (version);


--
-- Name: solicitud_cuenta solicitud_cuenta_cuenta_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_cuenta
    ADD CONSTRAINT solicitud_cuenta_cuenta_id_key UNIQUE (cuenta_id);


--
-- Name: solicitud_cuenta solicitud_cuenta_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_cuenta
    ADD CONSTRAINT solicitud_cuenta_pkey PRIMARY KEY (solicitud_cuenta_id);


--
-- Name: solicitud_datos_personales solicitud_datos_personales_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_datos_personales
    ADD CONSTRAINT solicitud_datos_personales_pkey PRIMARY KEY (solicitud_datos_id);


--
-- Name: solicitud_horas_extras solicitud_horas_extras_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_horas_extras
    ADD CONSTRAINT solicitud_horas_extras_pkey PRIMARY KEY (solicitud_id);


--
-- Name: solicitud_vacaciones solicitud_vacaciones_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_vacaciones
    ADD CONSTRAINT solicitud_vacaciones_pkey PRIMARY KEY (solicitud_id);


--
-- Name: supervision supervision_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.supervision
    ADD CONSTRAINT supervision_pkey PRIMARY KEY (administrador_id, trabajador_id);


--
-- Name: tabla_tramos_impuesto tabla_tramos_impuesto_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tabla_tramos_impuesto
    ADD CONSTRAINT tabla_tramos_impuesto_pkey PRIMARY KEY (tramo_id);


--
-- Name: tabla_tramos_impuesto tabla_tramos_impuesto_tramo_numero_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tabla_tramos_impuesto
    ADD CONSTRAINT tabla_tramos_impuesto_tramo_numero_key UNIQUE (tramo_numero);


--
-- Name: trabajador_dato_sensible trabajador_dato_sensible_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trabajador_dato_sensible
    ADD CONSTRAINT trabajador_dato_sensible_pkey PRIMARY KEY (trabajador_id);


--
-- Name: trabajador trabajador_persona_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trabajador
    ADD CONSTRAINT trabajador_persona_id_key UNIQUE (persona_id);


--
-- Name: trabajador trabajador_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trabajador
    ADD CONSTRAINT trabajador_pkey PRIMARY KEY (trabajador_id);


--
-- Name: valor_utm valor_utm_mes_anio_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.valor_utm
    ADD CONSTRAINT valor_utm_mes_anio_key UNIQUE (mes, anio);


--
-- Name: valor_utm valor_utm_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.valor_utm
    ADD CONSTRAINT valor_utm_pkey PRIMARY KEY (utm_id);


--
-- Name: verificacion_cuenta verificacion_cuenta_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.verificacion_cuenta
    ADD CONSTRAINT verificacion_cuenta_pkey PRIMARY KEY (verificacion_id);


--
-- Name: verificacion_cuenta verificacion_cuenta_token_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.verificacion_cuenta
    ADD CONSTRAINT verificacion_cuenta_token_key UNIQUE (token);


--
-- Name: idx_anticipo_sueldo_aprobado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_anticipo_sueldo_aprobado_por ON public.anticipo_sueldo USING btree (aprobado_por);


--
-- Name: idx_anticipo_sueldo_liquidacion_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_anticipo_sueldo_liquidacion_id ON public.anticipo_sueldo USING btree (liquidacion_id);


--
-- Name: idx_anticipo_sueldo_trab_periodo; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_anticipo_sueldo_trab_periodo ON public.anticipo_sueldo USING btree (trabajador_id, periodo);


--
-- Name: idx_aplicacion_bono_regla_registrado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_aplicacion_bono_regla_registrado_por ON public.aplicacion_bono_regla USING btree (registrado_por);


--
-- Name: idx_aplicacion_bono_regla_trab_periodo; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_aplicacion_bono_regla_trab_periodo ON public.aplicacion_bono_regla USING btree (trabajador_id, periodo);


--
-- Name: idx_aplicacion_bono_regla_trabajador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_aplicacion_bono_regla_trabajador_id ON public.aplicacion_bono_regla USING btree (trabajador_id);


--
-- Name: idx_asignacion_no_imponible_registrado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_asignacion_no_imponible_registrado_por ON public.asignacion_no_imponible USING btree (registrado_por);


--
-- Name: idx_asignacion_no_imponible_trab_periodo; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_asignacion_no_imponible_trab_periodo ON public.asignacion_no_imponible USING btree (trabajador_id, periodo);


--
-- Name: idx_asistencia_feriado_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_asistencia_feriado_id ON public.asistencia USING btree (feriado_id);


--
-- Name: idx_asistencia_trab_periodo; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_asistencia_trab_periodo ON public.asistencia USING btree (trabajador_id, periodo);


--
-- Name: idx_auditoria_acceso_cuenta; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_auditoria_acceso_cuenta ON public.auditoria_acceso USING btree (cuenta_id, creado_en DESC);


--
-- Name: idx_auditoria_acceso_fecha; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_auditoria_acceso_fecha ON public.auditoria_acceso USING btree (creado_en DESC);


--
-- Name: idx_auditoria_bono_descuento_administrador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_auditoria_bono_descuento_administrador_id ON public.auditoria_bono_descuento USING btree (administrador_id);


--
-- Name: idx_auditoria_bono_descuento_trabajador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_auditoria_bono_descuento_trabajador_id ON public.auditoria_bono_descuento USING btree (trabajador_id);


--
-- Name: idx_bono_excepcional_registrado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bono_excepcional_registrado_por ON public.bono_excepcional USING btree (registrado_por);


--
-- Name: idx_bono_excepcional_trab_periodo; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bono_excepcional_trab_periodo ON public.bono_excepcional USING btree (trabajador_id, periodo);


--
-- Name: idx_bono_excepcional_trabajador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bono_excepcional_trabajador_id ON public.bono_excepcional USING btree (trabajador_id);


--
-- Name: idx_bono_imponible_registrado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bono_imponible_registrado_por ON public.bono_imponible USING btree (registrado_por);


--
-- Name: idx_bono_imponible_trab_periodo; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bono_imponible_trab_periodo ON public.bono_imponible USING btree (trabajador_id, periodo);


--
-- Name: idx_bono_imponible_trabajador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bono_imponible_trabajador_id ON public.bono_imponible USING btree (trabajador_id);


--
-- Name: idx_bono_regla_concepto_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bono_regla_concepto_id ON public.bono_regla USING btree (concepto_id);


--
-- Name: idx_calculo_monto_honorario_liquidacion_honorario_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_calculo_monto_honorario_liquidacion_honorario_id ON public.calculo_monto_honorario USING btree (liquidacion_honorario_id);


--
-- Name: idx_calculo_proporcional_registrado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_calculo_proporcional_registrado_por ON public.calculo_proporcional USING btree (registrado_por);


--
-- Name: idx_certificados_afp_subido_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_certificados_afp_subido_por ON public.certificados_afp USING btree (subido_por);


--
-- Name: idx_compensacion_progresiva_aprobado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_compensacion_progresiva_aprobado_por ON public.compensacion_progresiva USING btree (aprobado_por);


--
-- Name: idx_compensacion_progresiva_trabajador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_compensacion_progresiva_trabajador_id ON public.compensacion_progresiva USING btree (trabajador_id);


--
-- Name: idx_concepto_remuneracion_modificado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_concepto_remuneracion_modificado_por ON public.concepto_remuneracion USING btree (modificado_por);


--
-- Name: idx_config_aportes_empleador_modificado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_config_aportes_empleador_modificado_por ON public.config_aportes_empleador USING btree (modificado_por);


--
-- Name: idx_config_gratificacion_modificado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_config_gratificacion_modificado_por ON public.config_gratificacion USING btree (modificado_por);


--
-- Name: idx_config_retencion_honorario_ingresado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_config_retencion_honorario_ingresado_por ON public.config_retencion_honorario USING btree (ingresado_por);


--
-- Name: idx_config_tasas_afp_modificado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_config_tasas_afp_modificado_por ON public.config_tasas_afp USING btree (modificado_por);


--
-- Name: idx_config_tasas_salud_modificado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_config_tasas_salud_modificado_por ON public.config_tasas_salud USING btree (modificado_por);


--
-- Name: idx_config_topes_no_imponibles_modificado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_config_topes_no_imponibles_modificado_por ON public.config_topes_no_imponibles USING btree (modificado_por);


--
-- Name: idx_config_valor_imm_ingresado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_config_valor_imm_ingresado_por ON public.config_valor_imm USING btree (ingresado_por);


--
-- Name: idx_config_valor_uf_ingresado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_config_valor_uf_ingresado_por ON public.config_valor_uf USING btree (ingresado_por);


--
-- Name: idx_confirmacion_movilizacion_colacion_administrador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_confirmacion_movilizacion_colacion_administrador_id ON public.confirmacion_movilizacion_colacion USING btree (administrador_id);


--
-- Name: idx_contrato_trabajador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_contrato_trabajador_id ON public.contrato USING btree (trabajador_id);


--
-- Name: idx_cotizaciones_previas_administrador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_cotizaciones_previas_administrador_id ON public.cotizaciones_previas USING btree (administrador_id);


--
-- Name: idx_cotizaciones_previas_trabajador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_cotizaciones_previas_trabajador_id ON public.cotizaciones_previas USING btree (trabajador_id);


--
-- Name: idx_cuenta_acceso_persona_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_cuenta_acceso_persona_id ON public.cuenta_acceso USING btree (persona_id);


--
-- Name: idx_cuenta_ip_fecha; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_cuenta_ip_fecha ON public.cuenta_acceso USING btree (ip_solicitud, fecha_solicitud);


--
-- Name: idx_cuenta_pendiente; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_cuenta_pendiente ON public.cuenta_acceso USING btree (estado_cuenta) WHERE ((estado_cuenta)::text = 'pendiente'::text);


--
-- Name: idx_descuento_liquidacion_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_descuento_liquidacion_id ON public.descuento USING btree (liquidacion_id);


--
-- Name: idx_descuento_registrado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_descuento_registrado_por ON public.descuento USING btree (registrado_por);


--
-- Name: idx_descuento_trab_periodo; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_descuento_trab_periodo ON public.descuento USING btree (trabajador_id, periodo);


--
-- Name: idx_descuento_trabajador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_descuento_trabajador_id ON public.descuento USING btree (trabajador_id);


--
-- Name: idx_detalle_calculo_liquidacion_liquidacion_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_detalle_calculo_liquidacion_liquidacion_id ON public.detalle_calculo_liquidacion USING btree (liquidacion_id);


--
-- Name: idx_documento_cargado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_documento_cargado_por ON public.documento USING btree (cargado_por);


--
-- Name: idx_documento_trab_periodo; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_documento_trab_periodo ON public.documento USING btree (trabajador_id, periodo);


--
-- Name: idx_documento_trabajador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_documento_trabajador_id ON public.documento USING btree (trabajador_id);


--
-- Name: idx_finiquito_contrato_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_finiquito_contrato_id ON public.finiquito USING btree (contrato_id);


--
-- Name: idx_finiquito_trabajador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_finiquito_trabajador_id ON public.finiquito USING btree (trabajador_id);


--
-- Name: idx_horas_extras_revisado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_horas_extras_revisado_por ON public.horas_extras USING btree (revisado_por);


--
-- Name: idx_jefe_departamento_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_jefe_departamento_id ON public.jefe USING btree (departamento_id);


--
-- Name: idx_jefe_persona_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_jefe_persona_id ON public.jefe USING btree (persona_id);


--
-- Name: idx_licencia_medica_ingresado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_licencia_medica_ingresado_por ON public.licencia_medica USING btree (ingresado_por);


--
-- Name: idx_licencia_medica_trab_periodo; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_licencia_medica_trab_periodo ON public.licencia_medica USING btree (trabajador_id, periodo);


--
-- Name: idx_licencia_medica_trabajador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_licencia_medica_trabajador_id ON public.licencia_medica USING btree (trabajador_id);


--
-- Name: idx_liquidacion_cerrada_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_liquidacion_cerrada_por ON public.liquidacion USING btree (cerrada_por);


--
-- Name: idx_liquidacion_config_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_liquidacion_config_id ON public.liquidacion USING btree (config_id);


--
-- Name: idx_liquidacion_contrato_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_liquidacion_contrato_id ON public.liquidacion USING btree (contrato_id);


--
-- Name: idx_liquidacion_honorario_registrado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_liquidacion_honorario_registrado_por ON public.liquidacion_honorario USING btree (registrado_por);


--
-- Name: idx_liquidacion_honorario_trab_periodo; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_liquidacion_honorario_trab_periodo ON public.liquidacion_honorario USING btree (trabajador_id, periodo);


--
-- Name: idx_liquidacion_honorario_trabajador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_liquidacion_honorario_trabajador_id ON public.liquidacion_honorario USING btree (trabajador_id);


--
-- Name: idx_liquidacion_utm_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_liquidacion_utm_id ON public.liquidacion USING btree (utm_id);


--
-- Name: idx_liquidaciones_pdf_subido_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_liquidaciones_pdf_subido_por ON public.liquidaciones_pdf USING btree (subido_por);


--
-- Name: idx_log_auditoria_administrador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_log_auditoria_administrador_id ON public.log_auditoria USING btree (administrador_id);


--
-- Name: idx_log_errores_tecnicos_administrador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_log_errores_tecnicos_administrador_id ON public.log_errores_tecnicos USING btree (administrador_id);


--
-- Name: idx_notificacion_contrato_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_notificacion_contrato_id ON public.notificacion USING btree (contrato_id);


--
-- Name: idx_notificacion_solicitud_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_notificacion_solicitud_id ON public.notificacion USING btree (solicitud_id);


--
-- Name: idx_notificacion_trabajador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_notificacion_trabajador_id ON public.notificacion USING btree (trabajador_id);


--
-- Name: idx_progreso_liquidacion_wizard_administrador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_progreso_liquidacion_wizard_administrador_id ON public.progreso_liquidacion_wizard USING btree (administrador_id);


--
-- Name: idx_solicitud_cuenta_estado; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_solicitud_cuenta_estado ON public.solicitud_cuenta USING btree (estado);


--
-- Name: idx_solicitud_datos_personales_persona_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_solicitud_datos_personales_persona_id ON public.solicitud_datos_personales USING btree (persona_id);


--
-- Name: idx_solicitud_datos_personales_resuelta_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_solicitud_datos_personales_resuelta_por ON public.solicitud_datos_personales USING btree (resuelta_por);


--
-- Name: idx_solicitud_horas_extras_aprobado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_solicitud_horas_extras_aprobado_por ON public.solicitud_horas_extras USING btree (aprobado_por);


--
-- Name: idx_solicitud_horas_extras_trab_periodo; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_solicitud_horas_extras_trab_periodo ON public.solicitud_horas_extras USING btree (trabajador_id, periodo);


--
-- Name: idx_solicitud_horas_extras_trabajador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_solicitud_horas_extras_trabajador_id ON public.solicitud_horas_extras USING btree (trabajador_id);


--
-- Name: idx_solicitud_vacaciones_revisado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_solicitud_vacaciones_revisado_por ON public.solicitud_vacaciones USING btree (revisado_por);


--
-- Name: idx_solicitud_vacaciones_trabajador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_solicitud_vacaciones_trabajador_id ON public.solicitud_vacaciones USING btree (trabajador_id);


--
-- Name: idx_supervision_trabajador_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_supervision_trabajador_id ON public.supervision USING btree (trabajador_id);


--
-- Name: idx_tabla_tramos_impuesto_modificado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_tabla_tramos_impuesto_modificado_por ON public.tabla_tramos_impuesto USING btree (modificado_por);


--
-- Name: idx_trabajador_departamento_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_trabajador_departamento_id ON public.trabajador USING btree (departamento_id);


--
-- Name: idx_valor_utm_ingresado_por; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_valor_utm_ingresado_por ON public.valor_utm USING btree (ingresado_por);


--
-- Name: idx_verificacion_cuenta_cuenta_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_verificacion_cuenta_cuenta_id ON public.verificacion_cuenta USING btree (cuenta_id);


--
-- Name: uq_anticipo_activo_periodo; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_anticipo_activo_periodo ON public.anticipo_sueldo USING btree (trabajador_id, periodo, tipo_anticipo) WHERE ((estado)::text = ANY (ARRAY[('pendiente'::character varying)::text, ('aprobado'::character varying)::text]));


--
-- Name: uq_liquidacion_normal_periodo; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_liquidacion_normal_periodo ON public.liquidacion USING btree (trabajador_id, periodo) WHERE ((tipo_liquidacion)::text = 'normal'::text);


--
-- Name: uq_prevision_vigente; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_prevision_vigente ON public.prevision_trabajador USING btree (trabajador_id) WHERE (vigente_hasta IS NULL);


--
-- Name: log_auditoria trg_bloquear_truncate_log_auditoria; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_bloquear_truncate_log_auditoria BEFORE TRUNCATE ON public.log_auditoria FOR EACH STATEMENT EXECUTE FUNCTION public.bloquear_modificacion_log();


--
-- Name: log_errores_tecnicos trg_bloquear_truncate_log_errores; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_bloquear_truncate_log_errores BEFORE TRUNCATE ON public.log_errores_tecnicos FOR EACH STATEMENT EXECUTE FUNCTION public.bloquear_modificacion_log();


--
-- Name: log_auditoria trg_bloquear_update_log_auditoria; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_bloquear_update_log_auditoria BEFORE DELETE OR UPDATE ON public.log_auditoria FOR EACH ROW EXECUTE FUNCTION public.bloquear_modificacion_log();


--
-- Name: log_errores_tecnicos trg_bloquear_update_log_errores; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_bloquear_update_log_errores BEFORE DELETE OR UPDATE ON public.log_errores_tecnicos FOR EACH ROW EXECUTE FUNCTION public.bloquear_modificacion_log();


--
-- Name: trabajador trg_sync_dato_sensible; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_sync_dato_sensible AFTER INSERT OR UPDATE OF discapacidad ON public.trabajador FOR EACH ROW EXECUTE FUNCTION public.sync_dato_sensible();


--
-- Name: contrato trg_sync_prevision; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_sync_prevision AFTER INSERT OR UPDATE OF tipo_afp, institucion_salud, estado ON public.contrato FOR EACH ROW EXECUTE FUNCTION public.sync_prevision();


--
-- Name: cuenta_acceso trg_sync_solicitud_cuenta; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_sync_solicitud_cuenta AFTER INSERT OR UPDATE OF estado_cuenta, codigo_vinculacion, fecha_solicitud, ip_solicitud ON public.cuenta_acceso FOR EACH ROW EXECUTE FUNCTION public.sync_solicitud_cuenta();


--
-- Name: administrador administrador_persona_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.administrador
    ADD CONSTRAINT administrador_persona_id_fkey FOREIGN KEY (persona_id) REFERENCES public.persona(persona_id);


--
-- Name: anticipo_sueldo anticipo_sueldo_aprobado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.anticipo_sueldo
    ADD CONSTRAINT anticipo_sueldo_aprobado_por_fkey FOREIGN KEY (aprobado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: anticipo_sueldo anticipo_sueldo_liquidacion_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.anticipo_sueldo
    ADD CONSTRAINT anticipo_sueldo_liquidacion_id_fkey FOREIGN KEY (liquidacion_id) REFERENCES public.liquidacion(liquidacion_id);


--
-- Name: anticipo_sueldo anticipo_sueldo_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.anticipo_sueldo
    ADD CONSTRAINT anticipo_sueldo_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: aplicacion_bono_regla aplicacion_bono_regla_bono_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.aplicacion_bono_regla
    ADD CONSTRAINT aplicacion_bono_regla_bono_id_fkey FOREIGN KEY (bono_id) REFERENCES public.bono_regla(bono_id);


--
-- Name: aplicacion_bono_regla aplicacion_bono_regla_registrado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.aplicacion_bono_regla
    ADD CONSTRAINT aplicacion_bono_regla_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: aplicacion_bono_regla aplicacion_bono_regla_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.aplicacion_bono_regla
    ADD CONSTRAINT aplicacion_bono_regla_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: asignacion_no_imponible asignacion_no_imponible_registrado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asignacion_no_imponible
    ADD CONSTRAINT asignacion_no_imponible_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: asignacion_no_imponible asignacion_no_imponible_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asignacion_no_imponible
    ADD CONSTRAINT asignacion_no_imponible_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: asistencia asistencia_feriado_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asistencia
    ADD CONSTRAINT asistencia_feriado_id_fkey FOREIGN KEY (feriado_id) REFERENCES public.feriado(feriado_id);


--
-- Name: asistencia asistencia_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asistencia
    ADD CONSTRAINT asistencia_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: auditoria_acceso auditoria_acceso_cuenta_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.auditoria_acceso
    ADD CONSTRAINT auditoria_acceso_cuenta_id_fkey FOREIGN KEY (cuenta_id) REFERENCES public.cuenta_acceso(cuenta_id) ON DELETE SET NULL;


--
-- Name: auditoria_bono_descuento auditoria_bono_descuento_administrador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.auditoria_bono_descuento
    ADD CONSTRAINT auditoria_bono_descuento_administrador_id_fkey FOREIGN KEY (administrador_id) REFERENCES public.administrador(administrador_id);


--
-- Name: auditoria_bono_descuento auditoria_bono_descuento_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.auditoria_bono_descuento
    ADD CONSTRAINT auditoria_bono_descuento_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: bono_excepcional bono_excepcional_registrado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bono_excepcional
    ADD CONSTRAINT bono_excepcional_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: bono_excepcional bono_excepcional_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bono_excepcional
    ADD CONSTRAINT bono_excepcional_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: bono_imponible bono_imponible_registrado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bono_imponible
    ADD CONSTRAINT bono_imponible_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: bono_imponible bono_imponible_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bono_imponible
    ADD CONSTRAINT bono_imponible_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: bono_regla bono_regla_concepto_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bono_regla
    ADD CONSTRAINT bono_regla_concepto_id_fkey FOREIGN KEY (concepto_id) REFERENCES public.concepto_remuneracion(concepto_id);


--
-- Name: calculo_atraso calculo_atraso_asistencia_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_atraso
    ADD CONSTRAINT calculo_atraso_asistencia_id_fkey FOREIGN KEY (asistencia_id) REFERENCES public.asistencia(asistencia_id);


--
-- Name: calculo_horas calculo_horas_horas_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_horas
    ADD CONSTRAINT calculo_horas_horas_id_fkey FOREIGN KEY (horas_id) REFERENCES public.horas_extras(horas_id);


--
-- Name: calculo_monto_honorario calculo_monto_honorario_liquidacion_honorario_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_monto_honorario
    ADD CONSTRAINT calculo_monto_honorario_liquidacion_honorario_id_fkey FOREIGN KEY (liquidacion_honorario_id) REFERENCES public.liquidacion_honorario(liquidacion_honorario_id);


--
-- Name: calculo_monto_no_imponible calculo_monto_no_imponible_asignacion_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_monto_no_imponible
    ADD CONSTRAINT calculo_monto_no_imponible_asignacion_id_fkey FOREIGN KEY (asignacion_id) REFERENCES public.asignacion_no_imponible(asignacion_id);


--
-- Name: calculo_monto_proporcional calculo_monto_proporcional_calculo_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_monto_proporcional
    ADD CONSTRAINT calculo_monto_proporcional_calculo_id_fkey FOREIGN KEY (calculo_id) REFERENCES public.calculo_proporcional(calculo_id);


--
-- Name: calculo_proporcional calculo_proporcional_registrado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_proporcional
    ADD CONSTRAINT calculo_proporcional_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: calculo_proporcional calculo_proporcional_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.calculo_proporcional
    ADD CONSTRAINT calculo_proporcional_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: certificados_afp certificados_afp_subido_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.certificados_afp
    ADD CONSTRAINT certificados_afp_subido_por_fkey FOREIGN KEY (subido_por) REFERENCES public.administrador(administrador_id);


--
-- Name: certificados_afp certificados_afp_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.certificados_afp
    ADD CONSTRAINT certificados_afp_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: compensacion_progresiva compensacion_progresiva_aprobado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.compensacion_progresiva
    ADD CONSTRAINT compensacion_progresiva_aprobado_por_fkey FOREIGN KEY (aprobado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: compensacion_progresiva compensacion_progresiva_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.compensacion_progresiva
    ADD CONSTRAINT compensacion_progresiva_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: concepto_remuneracion concepto_remuneracion_modificado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.concepto_remuneracion
    ADD CONSTRAINT concepto_remuneracion_modificado_por_fkey FOREIGN KEY (modificado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: config_aportes_empleador config_aportes_empleador_modificado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_aportes_empleador
    ADD CONSTRAINT config_aportes_empleador_modificado_por_fkey FOREIGN KEY (modificado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: config_gratificacion config_gratificacion_modificado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_gratificacion
    ADD CONSTRAINT config_gratificacion_modificado_por_fkey FOREIGN KEY (modificado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: config_retencion_honorario config_retencion_honorario_ingresado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_retencion_honorario
    ADD CONSTRAINT config_retencion_honorario_ingresado_por_fkey FOREIGN KEY (ingresado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: config_tasas_afp config_tasas_afp_modificado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_tasas_afp
    ADD CONSTRAINT config_tasas_afp_modificado_por_fkey FOREIGN KEY (modificado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: config_tasas_salud config_tasas_salud_modificado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_tasas_salud
    ADD CONSTRAINT config_tasas_salud_modificado_por_fkey FOREIGN KEY (modificado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: config_topes_no_imponibles config_topes_no_imponibles_modificado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_topes_no_imponibles
    ADD CONSTRAINT config_topes_no_imponibles_modificado_por_fkey FOREIGN KEY (modificado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: config_valor_imm config_valor_imm_ingresado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_valor_imm
    ADD CONSTRAINT config_valor_imm_ingresado_por_fkey FOREIGN KEY (ingresado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: config_valor_uf config_valor_uf_ingresado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.config_valor_uf
    ADD CONSTRAINT config_valor_uf_ingresado_por_fkey FOREIGN KEY (ingresado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: confirmacion_movilizacion_colacion confirmacion_movilizacion_colacion_administrador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.confirmacion_movilizacion_colacion
    ADD CONSTRAINT confirmacion_movilizacion_colacion_administrador_id_fkey FOREIGN KEY (administrador_id) REFERENCES public.administrador(administrador_id);


--
-- Name: contrato contrato_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contrato
    ADD CONSTRAINT contrato_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: cotizaciones_previas cotizaciones_previas_administrador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cotizaciones_previas
    ADD CONSTRAINT cotizaciones_previas_administrador_id_fkey FOREIGN KEY (administrador_id) REFERENCES public.administrador(administrador_id);


--
-- Name: cotizaciones_previas cotizaciones_previas_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cotizaciones_previas
    ADD CONSTRAINT cotizaciones_previas_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: cuenta_acceso cuenta_acceso_persona_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cuenta_acceso
    ADD CONSTRAINT cuenta_acceso_persona_id_fkey FOREIGN KEY (persona_id) REFERENCES public.persona(persona_id);


--
-- Name: descuento descuento_liquidacion_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.descuento
    ADD CONSTRAINT descuento_liquidacion_id_fkey FOREIGN KEY (liquidacion_id) REFERENCES public.liquidacion(liquidacion_id);


--
-- Name: descuento descuento_registrado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.descuento
    ADD CONSTRAINT descuento_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: descuento descuento_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.descuento
    ADD CONSTRAINT descuento_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: detalle_calculo_liquidacion detalle_calculo_liquidacion_liquidacion_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.detalle_calculo_liquidacion
    ADD CONSTRAINT detalle_calculo_liquidacion_liquidacion_id_fkey FOREIGN KEY (liquidacion_id) REFERENCES public.liquidacion(liquidacion_id);


--
-- Name: documento documento_cargado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.documento
    ADD CONSTRAINT documento_cargado_por_fkey FOREIGN KEY (cargado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: documento documento_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.documento
    ADD CONSTRAINT documento_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: finiquito finiquito_contrato_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.finiquito
    ADD CONSTRAINT finiquito_contrato_id_fkey FOREIGN KEY (contrato_id) REFERENCES public.contrato(contrato_id);


--
-- Name: finiquito finiquito_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.finiquito
    ADD CONSTRAINT finiquito_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: horas_extras horas_extras_revisado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.horas_extras
    ADD CONSTRAINT horas_extras_revisado_por_fkey FOREIGN KEY (revisado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: horas_extras horas_extras_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.horas_extras
    ADD CONSTRAINT horas_extras_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: jefe jefe_departamento_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.jefe
    ADD CONSTRAINT jefe_departamento_id_fkey FOREIGN KEY (departamento_id) REFERENCES public.departamento(departamento_id);


--
-- Name: jefe jefe_persona_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.jefe
    ADD CONSTRAINT jefe_persona_id_fkey FOREIGN KEY (persona_id) REFERENCES public.persona(persona_id);


--
-- Name: jefe jefe_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.jefe
    ADD CONSTRAINT jefe_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: licencia_medica licencia_medica_ingresado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.licencia_medica
    ADD CONSTRAINT licencia_medica_ingresado_por_fkey FOREIGN KEY (ingresado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: licencia_medica licencia_medica_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.licencia_medica
    ADD CONSTRAINT licencia_medica_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: liquidacion liquidacion_cerrada_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidacion
    ADD CONSTRAINT liquidacion_cerrada_por_fkey FOREIGN KEY (cerrada_por) REFERENCES public.administrador(administrador_id);


--
-- Name: liquidacion liquidacion_config_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidacion
    ADD CONSTRAINT liquidacion_config_id_fkey FOREIGN KEY (config_id) REFERENCES public.config_gratificacion(config_id);


--
-- Name: liquidacion liquidacion_contrato_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidacion
    ADD CONSTRAINT liquidacion_contrato_id_fkey FOREIGN KEY (contrato_id) REFERENCES public.contrato(contrato_id);


--
-- Name: liquidacion_honorario liquidacion_honorario_registrado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidacion_honorario
    ADD CONSTRAINT liquidacion_honorario_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: liquidacion_honorario liquidacion_honorario_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidacion_honorario
    ADD CONSTRAINT liquidacion_honorario_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: liquidacion liquidacion_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidacion
    ADD CONSTRAINT liquidacion_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: liquidacion liquidacion_utm_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidacion
    ADD CONSTRAINT liquidacion_utm_id_fkey FOREIGN KEY (utm_id) REFERENCES public.valor_utm(utm_id);


--
-- Name: liquidaciones_pdf liquidaciones_pdf_subido_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidaciones_pdf
    ADD CONSTRAINT liquidaciones_pdf_subido_por_fkey FOREIGN KEY (subido_por) REFERENCES public.administrador(administrador_id);


--
-- Name: liquidaciones_pdf liquidaciones_pdf_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.liquidaciones_pdf
    ADD CONSTRAINT liquidaciones_pdf_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: log_auditoria log_auditoria_administrador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.log_auditoria
    ADD CONSTRAINT log_auditoria_administrador_id_fkey FOREIGN KEY (administrador_id) REFERENCES public.administrador(administrador_id);


--
-- Name: log_errores_tecnicos log_errores_tecnicos_administrador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.log_errores_tecnicos
    ADD CONSTRAINT log_errores_tecnicos_administrador_id_fkey FOREIGN KEY (administrador_id) REFERENCES public.administrador(administrador_id);


--
-- Name: notificacion notificacion_contrato_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notificacion
    ADD CONSTRAINT notificacion_contrato_id_fkey FOREIGN KEY (contrato_id) REFERENCES public.contrato(contrato_id);


--
-- Name: notificacion notificacion_solicitud_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notificacion
    ADD CONSTRAINT notificacion_solicitud_id_fkey FOREIGN KEY (solicitud_id) REFERENCES public.solicitud_vacaciones(solicitud_id);


--
-- Name: notificacion notificacion_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notificacion
    ADD CONSTRAINT notificacion_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: prevision_trabajador prevision_trabajador_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.prevision_trabajador
    ADD CONSTRAINT prevision_trabajador_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id) ON DELETE CASCADE;


--
-- Name: progreso_liquidacion_wizard progreso_liquidacion_wizard_administrador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.progreso_liquidacion_wizard
    ADD CONSTRAINT progreso_liquidacion_wizard_administrador_id_fkey FOREIGN KEY (administrador_id) REFERENCES public.administrador(administrador_id);


--
-- Name: progreso_liquidacion_wizard progreso_liquidacion_wizard_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.progreso_liquidacion_wizard
    ADD CONSTRAINT progreso_liquidacion_wizard_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: saldo_vacaciones saldo_vacaciones_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.saldo_vacaciones
    ADD CONSTRAINT saldo_vacaciones_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: solicitud_cuenta solicitud_cuenta_cuenta_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_cuenta
    ADD CONSTRAINT solicitud_cuenta_cuenta_id_fkey FOREIGN KEY (cuenta_id) REFERENCES public.cuenta_acceso(cuenta_id) ON DELETE CASCADE;


--
-- Name: solicitud_cuenta solicitud_cuenta_resuelta_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_cuenta
    ADD CONSTRAINT solicitud_cuenta_resuelta_por_fkey FOREIGN KEY (resuelta_por) REFERENCES public.administrador(administrador_id);


--
-- Name: solicitud_datos_personales solicitud_datos_personales_persona_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_datos_personales
    ADD CONSTRAINT solicitud_datos_personales_persona_id_fkey FOREIGN KEY (persona_id) REFERENCES public.persona(persona_id);


--
-- Name: solicitud_datos_personales solicitud_datos_personales_resuelta_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_datos_personales
    ADD CONSTRAINT solicitud_datos_personales_resuelta_por_fkey FOREIGN KEY (resuelta_por) REFERENCES public.administrador(administrador_id);


--
-- Name: solicitud_horas_extras solicitud_horas_extras_aprobado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_horas_extras
    ADD CONSTRAINT solicitud_horas_extras_aprobado_por_fkey FOREIGN KEY (aprobado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: solicitud_horas_extras solicitud_horas_extras_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_horas_extras
    ADD CONSTRAINT solicitud_horas_extras_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: solicitud_vacaciones solicitud_vacaciones_revisado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_vacaciones
    ADD CONSTRAINT solicitud_vacaciones_revisado_por_fkey FOREIGN KEY (revisado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: solicitud_vacaciones solicitud_vacaciones_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitud_vacaciones
    ADD CONSTRAINT solicitud_vacaciones_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: supervision supervision_administrador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.supervision
    ADD CONSTRAINT supervision_administrador_id_fkey FOREIGN KEY (administrador_id) REFERENCES public.administrador(administrador_id);


--
-- Name: supervision supervision_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.supervision
    ADD CONSTRAINT supervision_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id);


--
-- Name: tabla_tramos_impuesto tabla_tramos_impuesto_modificado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tabla_tramos_impuesto
    ADD CONSTRAINT tabla_tramos_impuesto_modificado_por_fkey FOREIGN KEY (modificado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: trabajador_dato_sensible trabajador_dato_sensible_trabajador_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trabajador_dato_sensible
    ADD CONSTRAINT trabajador_dato_sensible_trabajador_id_fkey FOREIGN KEY (trabajador_id) REFERENCES public.trabajador(trabajador_id) ON DELETE CASCADE;


--
-- Name: trabajador trabajador_departamento_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trabajador
    ADD CONSTRAINT trabajador_departamento_id_fkey FOREIGN KEY (departamento_id) REFERENCES public.departamento(departamento_id);


--
-- Name: trabajador trabajador_persona_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trabajador
    ADD CONSTRAINT trabajador_persona_id_fkey FOREIGN KEY (persona_id) REFERENCES public.persona(persona_id);


--
-- Name: valor_utm valor_utm_ingresado_por_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.valor_utm
    ADD CONSTRAINT valor_utm_ingresado_por_fkey FOREIGN KEY (ingresado_por) REFERENCES public.administrador(administrador_id);


--
-- Name: verificacion_cuenta verificacion_cuenta_cuenta_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.verificacion_cuenta
    ADD CONSTRAINT verificacion_cuenta_cuenta_id_fkey FOREIGN KEY (cuenta_id) REFERENCES public.cuenta_acceso(cuenta_id);


--
-- Name: administrador; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.administrador ENABLE ROW LEVEL SECURITY;

--
-- Name: anticipo_sueldo; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.anticipo_sueldo ENABLE ROW LEVEL SECURITY;

--
-- Name: aplicacion_bono_regla; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.aplicacion_bono_regla ENABLE ROW LEVEL SECURITY;

--
-- Name: asignacion_no_imponible; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.asignacion_no_imponible ENABLE ROW LEVEL SECURITY;

--
-- Name: asistencia; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.asistencia ENABLE ROW LEVEL SECURITY;

--
-- Name: auditoria_acceso; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.auditoria_acceso ENABLE ROW LEVEL SECURITY;

--
-- Name: auditoria_bono_descuento; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.auditoria_bono_descuento ENABLE ROW LEVEL SECURITY;

--
-- Name: bono_excepcional; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.bono_excepcional ENABLE ROW LEVEL SECURITY;

--
-- Name: bono_imponible; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.bono_imponible ENABLE ROW LEVEL SECURITY;

--
-- Name: bono_regla; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.bono_regla ENABLE ROW LEVEL SECURITY;

--
-- Name: calculo_atraso; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.calculo_atraso ENABLE ROW LEVEL SECURITY;

--
-- Name: calculo_horas; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.calculo_horas ENABLE ROW LEVEL SECURITY;

--
-- Name: calculo_monto_honorario; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.calculo_monto_honorario ENABLE ROW LEVEL SECURITY;

--
-- Name: calculo_monto_no_imponible; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.calculo_monto_no_imponible ENABLE ROW LEVEL SECURITY;

--
-- Name: calculo_monto_proporcional; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.calculo_monto_proporcional ENABLE ROW LEVEL SECURITY;

--
-- Name: calculo_proporcional; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.calculo_proporcional ENABLE ROW LEVEL SECURITY;

--
-- Name: certificados_afp; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.certificados_afp ENABLE ROW LEVEL SECURITY;

--
-- Name: compensacion_progresiva; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.compensacion_progresiva ENABLE ROW LEVEL SECURITY;

--
-- Name: concepto_remuneracion; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.concepto_remuneracion ENABLE ROW LEVEL SECURITY;

--
-- Name: config_aportes_empleador; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.config_aportes_empleador ENABLE ROW LEVEL SECURITY;

--
-- Name: config_gratificacion; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.config_gratificacion ENABLE ROW LEVEL SECURITY;

--
-- Name: config_retencion_honorario; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.config_retencion_honorario ENABLE ROW LEVEL SECURITY;

--
-- Name: config_tasas_afp; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.config_tasas_afp ENABLE ROW LEVEL SECURITY;

--
-- Name: config_tasas_salud; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.config_tasas_salud ENABLE ROW LEVEL SECURITY;

--
-- Name: config_topes_no_imponibles; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.config_topes_no_imponibles ENABLE ROW LEVEL SECURITY;

--
-- Name: config_valor_imm; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.config_valor_imm ENABLE ROW LEVEL SECURITY;

--
-- Name: config_valor_uf; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.config_valor_uf ENABLE ROW LEVEL SECURITY;

--
-- Name: confirmacion_movilizacion_colacion; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.confirmacion_movilizacion_colacion ENABLE ROW LEVEL SECURITY;

--
-- Name: contrato; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.contrato ENABLE ROW LEVEL SECURITY;

--
-- Name: cotizaciones_previas; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.cotizaciones_previas ENABLE ROW LEVEL SECURITY;

--
-- Name: cuenta_acceso; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.cuenta_acceso ENABLE ROW LEVEL SECURITY;

--
-- Name: departamento; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.departamento ENABLE ROW LEVEL SECURITY;

--
-- Name: descuento; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.descuento ENABLE ROW LEVEL SECURITY;

--
-- Name: detalle_calculo_liquidacion; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.detalle_calculo_liquidacion ENABLE ROW LEVEL SECURITY;

--
-- Name: documento; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.documento ENABLE ROW LEVEL SECURITY;

--
-- Name: feriado; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.feriado ENABLE ROW LEVEL SECURITY;

--
-- Name: finiquito; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.finiquito ENABLE ROW LEVEL SECURITY;

--
-- Name: horas_extras; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.horas_extras ENABLE ROW LEVEL SECURITY;

--
-- Name: jefe; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.jefe ENABLE ROW LEVEL SECURITY;

--
-- Name: licencia_medica; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.licencia_medica ENABLE ROW LEVEL SECURITY;

--
-- Name: liquidacion; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.liquidacion ENABLE ROW LEVEL SECURITY;

--
-- Name: liquidacion_honorario; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.liquidacion_honorario ENABLE ROW LEVEL SECURITY;

--
-- Name: liquidaciones_pdf; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.liquidaciones_pdf ENABLE ROW LEVEL SECURITY;

--
-- Name: log_auditoria; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.log_auditoria ENABLE ROW LEVEL SECURITY;

--
-- Name: log_errores_tecnicos; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.log_errores_tecnicos ENABLE ROW LEVEL SECURITY;

--
-- Name: notificacion; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.notificacion ENABLE ROW LEVEL SECURITY;

--
-- Name: persona; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.persona ENABLE ROW LEVEL SECURITY;

--
-- Name: prevision_trabajador; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.prevision_trabajador ENABLE ROW LEVEL SECURITY;

--
-- Name: progreso_liquidacion_wizard; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.progreso_liquidacion_wizard ENABLE ROW LEVEL SECURITY;

--
-- Name: saldo_vacaciones; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.saldo_vacaciones ENABLE ROW LEVEL SECURITY;

--
-- Name: schema_migraciones; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.schema_migraciones ENABLE ROW LEVEL SECURITY;

--
-- Name: solicitud_cuenta; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.solicitud_cuenta ENABLE ROW LEVEL SECURITY;

--
-- Name: solicitud_datos_personales; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.solicitud_datos_personales ENABLE ROW LEVEL SECURITY;

--
-- Name: solicitud_horas_extras; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.solicitud_horas_extras ENABLE ROW LEVEL SECURITY;

--
-- Name: solicitud_vacaciones; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.solicitud_vacaciones ENABLE ROW LEVEL SECURITY;

--
-- Name: supervision; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.supervision ENABLE ROW LEVEL SECURITY;

--
-- Name: tabla_tramos_impuesto; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.tabla_tramos_impuesto ENABLE ROW LEVEL SECURITY;

--
-- Name: trabajador; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.trabajador ENABLE ROW LEVEL SECURITY;

--
-- Name: trabajador_dato_sensible; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.trabajador_dato_sensible ENABLE ROW LEVEL SECURITY;

--
-- Name: valor_utm; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.valor_utm ENABLE ROW LEVEL SECURITY;

--
-- Name: verificacion_cuenta; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.verificacion_cuenta ENABLE ROW LEVEL SECURITY;

--
-- PostgreSQL database dump complete
--

\unrestrict N3w9FYZRhsCfyiNRCBrovwRBjseNvnIUNf8dxplIikkwRjHd9sKP1nWokIFdTWK

