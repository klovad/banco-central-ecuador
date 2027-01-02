-- Línea base: resultado de las migraciones 01 a 17.
--
-- Solo se usa en una base nueva, en lugar de esas 17 migraciones: la 10 leía la
-- correspondencia rama-CIIU de `ref`, donde ya no está. Una base ya instalada no la aplica.
-- Generado con pg_dump y nucleo_ecuador.linea_base; este bloque y el de permisos del final
-- se agregaron a mano.

DO $$
DECLARE
    v_cargado BOOLEAN := false;
BEGIN
    IF to_regclass('ref.dim_actividad') IS NOT NULL THEN
        EXECUTE 'SELECT EXISTS (SELECT FROM ref.dim_actividad WHERE nivel = 1)' INTO v_cargado;
    END IF;
    IF NOT v_cargado THEN
        RAISE EXCEPTION 'Faltan las dimensiones comunes: instala y carga primero ref-ecuador';
    END IF;
END $$;

--
-- PostgreSQL database dump
--

-- Dumped from database version 17.5
-- Dumped by pg_dump version 17.5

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
-- Name: banco_central; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA IF NOT EXISTS banco_central;


--
-- Name: SCHEMA banco_central; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON SCHEMA banco_central IS 'Esquema estrella del dominio Banco Central (dim_*, fact_*, vw_*): el BCE como agente (reservas, panoramas, oferta monetaria) y el país frente al resto del mundo (balanza de pagos, deuda externa, inversión directa). Fecha, CIIU y país en ref.';


--
-- Name: meta_banco_central; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA IF NOT EXISTS meta_banco_central;


--
-- Name: SCHEMA meta_banco_central; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON SCHEMA meta_banco_central IS 'Control de ingesta, corridas, migraciones y calidad del dominio banco_central. Sin datos de negocio.';


--
-- Name: staging_banco_central; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA IF NOT EXISTS staging_banco_central;


--
-- Name: SCHEMA staging_banco_central; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON SCHEMA staging_banco_central IS 'Datos de cada fuente del BCE tipados y con llaves resueltas, uno por archivo lógico. No consumir directo.';


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: dim_concepto_deuda; Type: TABLE; Schema: banco_central; Owner: -
--

CREATE TABLE banco_central.dim_concepto_deuda (
    concepto_deuda_id integer NOT NULL,
    concepto text NOT NULL,
    nombre text NOT NULL
);


--
-- Name: TABLE dim_concepto_deuda; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON TABLE banco_central.dim_concepto_deuda IS 'Columnas del movimiento de la deuda (saldo inicial, desembolsos, amortizaciones, costos financieros, ajustes, saldo final, atrasos). El encabezado del BCE cambió entre 2016 y 2020: las variantes son conceptos distintos (p. ej. DES_BYS, bienes y servicios, hasta 2020-II; DES_REF, refinanciados, desde 2020-III), no se asume que equivalgan.';


--
-- Name: COLUMN dim_concepto_deuda.concepto_deuda_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_concepto_deuda.concepto_deuda_id IS 'Llave sustituta.';


--
-- Name: COLUMN dim_concepto_deuda.concepto; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_concepto_deuda.concepto IS 'Código del concepto (SALDO_INICIAL, DES_TOT, AMO_TOT, CF_TOT, AJUSTES, SALDO_FINAL…).';


--
-- Name: COLUMN dim_concepto_deuda.nombre; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_concepto_deuda.nombre IS 'Nombre del concepto.';


--
-- Name: dim_concepto_deuda_concepto_deuda_id_seq; Type: SEQUENCE; Schema: banco_central; Owner: -
--

CREATE SEQUENCE banco_central.dim_concepto_deuda_concepto_deuda_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: dim_concepto_deuda_concepto_deuda_id_seq; Type: SEQUENCE OWNED BY; Schema: banco_central; Owner: -
--

ALTER SEQUENCE banco_central.dim_concepto_deuda_concepto_deuda_id_seq OWNED BY banco_central.dim_concepto_deuda.concepto_deuda_id;


--
-- Name: dim_cuadro; Type: TABLE; Schema: banco_central; Owner: -
--

CREATE TABLE banco_central.dim_cuadro (
    cuadro_id integer NOT NULL,
    codigo_cuadro text NOT NULL,
    titulo text NOT NULL,
    fuente text NOT NULL,
    archivo text NOT NULL,
    hoja text NOT NULL,
    metodologia text,
    unidad_origen text NOT NULL,
    frecuencias text NOT NULL,
    naturaleza text NOT NULL,
    nota text,
    CONSTRAINT dim_cuadro_naturaleza_check CHECK ((naturaleza = ANY (ARRAY['SALDO'::text, 'FLUJO'::text])))
);


--
-- Name: TABLE dim_cuadro; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON TABLE banco_central.dim_cuadro IS 'Cuadros publicados por el BCE que se cargan en fact_cuadro_periodo. Uno por reporte lógico; cada fuente registra los suyos en su migración.';


--
-- Name: COLUMN dim_cuadro.codigo_cuadro; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_cuadro.codigo_cuadro IS 'Código estable del cuadro (p. ej. RESERVAS_INTERNACIONALES).';


--
-- Name: COLUMN dim_cuadro.titulo; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_cuadro.titulo IS 'Título del cuadro tal como lo publica el BCE.';


--
-- Name: COLUMN dim_cuadro.fuente; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_cuadro.fuente IS 'Fuente de este repo que lo carga (meta_banco_central.source_files.fuente).';


--
-- Name: COLUMN dim_cuadro.archivo; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_cuadro.archivo IS 'Nombre del archivo publicado.';


--
-- Name: COLUMN dim_cuadro.hoja; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_cuadro.hoja IS 'Hoja u hojas del archivo de donde sale.';


--
-- Name: COLUMN dim_cuadro.metodologia; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_cuadro.metodologia IS 'Metodología o norma que declara la fuente.';


--
-- Name: COLUMN dim_cuadro.unidad_origen; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_cuadro.unidad_origen IS 'Unidad publicada por la fuente; en el hecho todo queda en millones de USD (BC4).';


--
-- Name: COLUMN dim_cuadro.frecuencias; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_cuadro.frecuencias IS 'Periodicidades publicadas (MENSUAL, TRIMESTRAL, ANUAL).';


--
-- Name: COLUMN dim_cuadro.naturaleza; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_cuadro.naturaleza IS 'SALDO (fin de periodo) o FLUJO (acumulado en el periodo). Define cómo cuadran anual y subperiodos (regla BCE_T1).';


--
-- Name: COLUMN dim_cuadro.nota; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_cuadro.nota IS 'Notas metodológicas de la fuente, resumidas.';


--
-- Name: dim_cuadro_cuadro_id_seq; Type: SEQUENCE; Schema: banco_central; Owner: -
--

CREATE SEQUENCE banco_central.dim_cuadro_cuadro_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: dim_cuadro_cuadro_id_seq; Type: SEQUENCE OWNED BY; Schema: banco_central; Owner: -
--

ALTER SEQUENCE banco_central.dim_cuadro_cuadro_id_seq OWNED BY banco_central.dim_cuadro.cuadro_id;


--
-- Name: dim_indice_externo; Type: TABLE; Schema: banco_central; Owner: -
--

CREATE TABLE banco_central.dim_indice_externo (
    indice_externo_id integer NOT NULL,
    codigo_indice text NOT NULL,
    nombre text NOT NULL,
    base text NOT NULL,
    fuente text NOT NULL,
    archivo text NOT NULL,
    nota text
);


--
-- Name: TABLE dim_indice_externo; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON TABLE banco_central.dim_indice_externo IS 'Índices externos que publica el BCE: tipo de cambio real efectivo y bilateral (ITCER) y precios de comercio exterior (IPX, IPM, ITI). Una fila por índice.';


--
-- Name: COLUMN dim_indice_externo.indice_externo_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_indice_externo.indice_externo_id IS 'Llave sustituta.';


--
-- Name: COLUMN dim_indice_externo.codigo_indice; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_indice_externo.codigo_indice IS 'ITCER_EFECTIVO, ITCER_BILATERAL, IPX, IPM o ITI.';


--
-- Name: COLUMN dim_indice_externo.nombre; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_indice_externo.nombre IS 'Nombre del índice.';


--
-- Name: COLUMN dim_indice_externo.base; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_indice_externo.base IS 'Periodo base = 100 que publica la fuente. Un cambio de base es una serie nueva: el parser falla si la hoja trae otra.';


--
-- Name: COLUMN dim_indice_externo.fuente; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_indice_externo.fuente IS 'Fuente del repo que lo carga (fuentes/<nombre>).';


--
-- Name: COLUMN dim_indice_externo.archivo; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_indice_externo.archivo IS 'Archivo y hoja de origen.';


--
-- Name: COLUMN dim_indice_externo.nota; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_indice_externo.nota IS 'Lectura del índice.';


--
-- Name: dim_indice_externo_indice_externo_id_seq; Type: SEQUENCE; Schema: banco_central; Owner: -
--

CREATE SEQUENCE banco_central.dim_indice_externo_indice_externo_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: dim_indice_externo_indice_externo_id_seq; Type: SEQUENCE OWNED BY; Schema: banco_central; Owner: -
--

ALTER SEQUENCE banco_central.dim_indice_externo_indice_externo_id_seq OWNED BY banco_central.dim_indice_externo.indice_externo_id;


--
-- Name: dim_instrumento_deuda; Type: TABLE; Schema: banco_central; Owner: -
--

CREATE TABLE banco_central.dim_instrumento_deuda (
    instrumento_deuda_id integer NOT NULL,
    seccion text NOT NULL,
    agrupacion text NOT NULL,
    instrumento text NOT NULL,
    nivel text NOT NULL,
    CONSTRAINT dim_instrumento_deuda_nivel_check CHECK ((nivel = ANY (ARRAY['INSTRUMENTO'::text, 'SUBTOTAL'::text, 'TOTAL_SECCION'::text, 'TOTAL'::text])))
);


--
-- Name: TABLE dim_instrumento_deuda; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON TABLE banco_central.dim_instrumento_deuda IS 'Instrumentos y deudores de la deuda externa pública como los publica el BCE en el movimiento de la deuda (bonos, créditos comerciales, préstamos por deudor), con sus subtotales y totales. Los instrumentos cambian entre periodos (bonos que se emiten y se cancelan): se descubren en la carga, no se declaran.';


--
-- Name: COLUMN dim_instrumento_deuda.instrumento_deuda_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_instrumento_deuda.instrumento_deuda_id IS 'Llave sustituta.';


--
-- Name: COLUMN dim_instrumento_deuda.seccion; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_instrumento_deuda.seccion IS 'Inversión de cartera, Créditos comerciales o Préstamos; TOTAL para el total general.';


--
-- Name: COLUMN dim_instrumento_deuda.agrupacion; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_instrumento_deuda.agrupacion IS 'Sector del subtotal que cierra el grupo en la hoja (Gobierno, Autoridades monetarias, Bancos, Otros sectores…). Para un subtotal, la sección; para los totales, TOTAL. Una fila sin subtotal propio toma su nombre si es un sector, o la sección.';


--
-- Name: COLUMN dim_instrumento_deuda.instrumento; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_instrumento_deuda.instrumento IS 'Nombre como lo publica el BCE, sin las notas al pie (p. ej. Bonos Soberanos, PETROECUADOR, FMI). El mismo nombre puede repetirse en otra sección o agrupación (Gobierno es deudor en créditos comerciales y en préstamos).';


--
-- Name: COLUMN dim_instrumento_deuda.nivel; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_instrumento_deuda.nivel IS 'INSTRUMENTO (fila de detalle), SUBTOTAL (sector), TOTAL_SECCION o TOTAL (I + II + III). Para no sumar dos veces, sumar un solo nivel.';


--
-- Name: dim_instrumento_deuda_instrumento_deuda_id_seq; Type: SEQUENCE; Schema: banco_central; Owner: -
--

CREATE SEQUENCE banco_central.dim_instrumento_deuda_instrumento_deuda_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: dim_instrumento_deuda_instrumento_deuda_id_seq; Type: SEQUENCE OWNED BY; Schema: banco_central; Owner: -
--

ALTER SEQUENCE banco_central.dim_instrumento_deuda_instrumento_deuda_id_seq OWNED BY banco_central.dim_instrumento_deuda.instrumento_deuda_id;


--
-- Name: dim_moneda; Type: TABLE; Schema: banco_central; Owner: -
--

CREATE TABLE banco_central.dim_moneda (
    moneda_id integer NOT NULL,
    codigo_iso text NOT NULL,
    nombre text NOT NULL
);


--
-- Name: TABLE dim_moneda; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON TABLE banco_central.dim_moneda IS 'Monedas extranjeras negociadas, por su código ISO 4217 tal como lo trae la etiqueta del BCE (EURO (EUR)); TOTAL para la fila de total en USD.';


--
-- Name: COLUMN dim_moneda.moneda_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_moneda.moneda_id IS 'Llave sustituta.';


--
-- Name: COLUMN dim_moneda.codigo_iso; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_moneda.codigo_iso IS 'Código ISO 4217 (EUR, COP, JPY…) o TOTAL.';


--
-- Name: COLUMN dim_moneda.nombre; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_moneda.nombre IS 'Nombre como lo publica el BCE en el periodo más reciente (EURO, PESO COLOMBIANO…).';


--
-- Name: dim_moneda_moneda_id_seq; Type: SEQUENCE; Schema: banco_central; Owner: -
--

CREATE SEQUENCE banco_central.dim_moneda_moneda_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: dim_moneda_moneda_id_seq; Type: SEQUENCE OWNED BY; Schema: banco_central; Owner: -
--

ALTER SEQUENCE banco_central.dim_moneda_moneda_id_seq OWNED BY banco_central.dim_moneda.moneda_id;


--
-- Name: dim_pais_reportado; Type: TABLE; Schema: banco_central; Owner: -
--

CREATE TABLE banco_central.dim_pais_reportado (
    pais_reportado_id integer NOT NULL,
    nombre_reportado text NOT NULL,
    tipo text NOT NULL,
    pais_id integer,
    estado_resolucion text NOT NULL,
    nombre_norm text,
    alfa3_fuente text,
    CONSTRAINT dim_pais_reportado_estado_resolucion_check CHECK ((estado_resolucion = ANY (ARRAY['RESUELTA'::text, 'PENDIENTE_REF'::text, 'NO_RESUELTA'::text, 'NO_APLICA'::text]))),
    CONSTRAINT dim_pais_reportado_tipo_check CHECK ((tipo = ANY (ARRAY['PAIS'::text, 'REGION'::text, 'AGREGADO'::text])))
);


--
-- Name: TABLE dim_pais_reportado; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON TABLE banco_central.dim_pais_reportado IS 'País, región o agregado tal como lo nombra el BCE (patrón G12): la llave del hecho nunca es NULL aunque el país no esté resuelto contra ref.dim_pais.';


--
-- Name: COLUMN dim_pais_reportado.pais_reportado_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_pais_reportado.pais_reportado_id IS 'Llave sustituta.';


--
-- Name: COLUMN dim_pais_reportado.nombre_reportado; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_pais_reportado.nombre_reportado IS 'Nombre como lo publica el BCE, con la ortografía corregida (el archivo trae U+FFFD en lugar de tildes). TODOS = el índice no es por socio.';


--
-- Name: COLUMN dim_pais_reportado.tipo; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_pais_reportado.tipo IS 'PAIS, REGION o AGREGADO, según la estructura del cuadro (no se infiere del nombre).';


--
-- Name: COLUMN dim_pais_reportado.pais_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_pais_reportado.pais_id IS 'País en ref.dim_pais, resuelto por ref.alias_pais. NULL en regiones y agregados, o si el nombre no tiene alias (NO_RESUELTA: pedir el alias a empresas-ecuador).';


--
-- Name: COLUMN dim_pais_reportado.estado_resolucion; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_pais_reportado.estado_resolucion IS 'RESUELTA (tiene pais_id), NO_RESUELTA (país sin alias en ref.alias_pais), NO_APLICA (regiones y agregados). PENDIENTE_REF quedó de antes de que existiera ref.dim_pais y ya no se asigna.';


--
-- Name: COLUMN dim_pais_reportado.nombre_norm; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_pais_reportado.nombre_norm IS 'Nombre normalizado como ref.alias_pais.nombre_norm; llave de la resolución.';


--
-- Name: COLUMN dim_pais_reportado.alfa3_fuente; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_pais_reportado.alfa3_fuente IS 'Código ISO 3166-1 alfa-3 cuando la fuente lo publica (balanza comercial por países). Si está, la resolución usa ref.dim_pais.alfa3; si no, ref.alias_pais por nombre.';


--
-- Name: dim_pais_reportado_pais_reportado_id_seq; Type: SEQUENCE; Schema: banco_central; Owner: -
--

CREATE SEQUENCE banco_central.dim_pais_reportado_pais_reportado_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: dim_pais_reportado_pais_reportado_id_seq; Type: SEQUENCE OWNED BY; Schema: banco_central; Owner: -
--

ALTER SEQUENCE banco_central.dim_pais_reportado_pais_reportado_id_seq OWNED BY banco_central.dim_pais_reportado.pais_reportado_id;


--
-- Name: dim_rama_bce; Type: TABLE; Schema: banco_central; Owner: -
--

CREATE TABLE banco_central.dim_rama_bce (
    rama_bce_id integer NOT NULL,
    rama_bce text NOT NULL,
    rama_bce_norm text NOT NULL,
    tipo text NOT NULL,
    CONSTRAINT dim_rama_bce_tipo_check CHECK ((tipo = ANY (ARRAY['RAMA'::text, 'AGREGADO'::text])))
);


--
-- Name: TABLE dim_rama_bce; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON TABLE banco_central.dim_rama_bce IS 'Ramas de actividad propias del BCE en la inversión directa (9 ramas y TOTAL). No son CIIU: la correspondencia con secciones CIIU 4 está en puente_rama_bce_ciiu, unida por rama_bce_norm.';


--
-- Name: COLUMN dim_rama_bce.rama_bce_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_rama_bce.rama_bce_id IS 'Llave sustituta.';


--
-- Name: COLUMN dim_rama_bce.rama_bce; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_rama_bce.rama_bce IS 'Rama como la publica el BCE, con la ortografía corregida (el archivo trae U+FFFD).';


--
-- Name: COLUMN dim_rama_bce.rama_bce_norm; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_rama_bce.rama_bce_norm IS 'Nombre normalizado (nucleo_ecuador.texto.normalizar_nombre), llave de puente_rama_bce_ciiu.';


--
-- Name: COLUMN dim_rama_bce.tipo; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_rama_bce.tipo IS 'RAMA o AGREGADO (TOTAL).';


--
-- Name: dim_rama_bce_rama_bce_id_seq; Type: SEQUENCE; Schema: banco_central; Owner: -
--

CREATE SEQUENCE banco_central.dim_rama_bce_rama_bce_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: dim_rama_bce_rama_bce_id_seq; Type: SEQUENCE OWNED BY; Schema: banco_central; Owner: -
--

ALTER SEQUENCE banco_central.dim_rama_bce_rama_bce_id_seq OWNED BY banco_central.dim_rama_bce.rama_bce_id;


--
-- Name: dim_rubro; Type: TABLE; Schema: banco_central; Owner: -
--

CREATE TABLE banco_central.dim_rubro (
    rubro_id integer NOT NULL,
    cuadro_id integer NOT NULL,
    codigo_rubro text NOT NULL,
    etiqueta text NOT NULL,
    etiqueta_original text NOT NULL,
    nivel smallint NOT NULL,
    rubro_padre_id integer,
    orden integer NOT NULL,
    signo smallint DEFAULT 1 NOT NULL,
    notas_pie text,
    cuadra_con_hijos boolean DEFAULT true NOT NULL,
    CONSTRAINT dim_rubro_nivel_check CHECK ((nivel >= 0)),
    CONSTRAINT dim_rubro_signo_check CHECK ((signo = ANY (ARRAY['-1'::integer, 1])))
);


--
-- Name: TABLE dim_rubro; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON TABLE banco_central.dim_rubro IS 'Líneas de cada cuadro del BCE con su jerarquía. Se registran desde el archivo; un rubro nuevo aparece en la siguiente carga.';


--
-- Name: COLUMN dim_rubro.cuadro_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_rubro.cuadro_id IS 'Cuadro al que pertenece (dim_cuadro).';


--
-- Name: COLUMN dim_rubro.codigo_rubro; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_rubro.codigo_rubro IS 'Código reconstruido del prefijo de la etiqueta (1, 1.1, I.c.1.2) o asignado por el parser para totales y columnas (RI, RMI).';


--
-- Name: COLUMN dim_rubro.etiqueta; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_rubro.etiqueta IS 'Etiqueta limpia: sin prefijo numérico, fórmula ni notas al pie.';


--
-- Name: COLUMN dim_rubro.etiqueta_original; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_rubro.etiqueta_original IS 'Etiqueta literal de la fuente (sin espacios sobrantes).';


--
-- Name: COLUMN dim_rubro.nivel; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_rubro.nivel IS '0 = total del cuadro; 1, 2, ... = profundidad en el árbol.';


--
-- Name: COLUMN dim_rubro.rubro_padre_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_rubro.rubro_padre_id IS 'Rubro del que es componente; NULL solo en el total del cuadro (atributo de dimensión, no llave de hecho).';


--
-- Name: COLUMN dim_rubro.orden; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_rubro.orden IS 'Posición en el cuadro publicado.';


--
-- Name: COLUMN dim_rubro.signo; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_rubro.signo IS '+1 o -1: cómo suma a su padre (p. ej. los pasivos restan de la reserva monetaria neta).';


--
-- Name: COLUMN dim_rubro.notas_pie; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_rubro.notas_pie IS 'Marcas de nota al pie separadas de la etiqueta, p. ej. (***).';


--
-- Name: COLUMN dim_rubro.cuadra_con_hijos; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.dim_rubro.cuadra_con_hijos IS 'true si el rubro es la suma (con signo) de sus componentes en dim_rubro; false cuando la fuente lo define con componentes que cuelgan de otro rubro (p. ej. la base monetaria). La regla BCE_J1 solo revisa los true.';


--
-- Name: dim_rubro_rubro_id_seq; Type: SEQUENCE; Schema: banco_central; Owner: -
--

CREATE SEQUENCE banco_central.dim_rubro_rubro_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: dim_rubro_rubro_id_seq; Type: SEQUENCE OWNED BY; Schema: banco_central; Owner: -
--

ALTER SEQUENCE banco_central.dim_rubro_rubro_id_seq OWNED BY banco_central.dim_rubro.rubro_id;


--
-- Name: fact_comercio_pais; Type: TABLE; Schema: banco_central; Owner: -
--

CREATE TABLE banco_central.fact_comercio_pais (
    fecha_id integer NOT NULL,
    flujo text NOT NULL,
    grupo text NOT NULL,
    pais_reportado_id integer NOT NULL,
    fob_acum_musd numeric(18,6) NOT NULL,
    fecha_publicacion date NOT NULL,
    numero_publicacion text NOT NULL,
    source_file text NOT NULL,
    fecha_carga timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT fact_comercio_pais_flujo_check CHECK ((flujo = ANY (ARRAY['EXPORTACION'::text, 'IMPORTACION'::text]))),
    CONSTRAINT fact_comercio_pais_grupo_check CHECK ((grupo = ANY (ARRAY['TOTAL'::text, 'PETROLERA'::text, 'NO_PETROLERA'::text])))
);


--
-- Name: TABLE fact_comercio_pais; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON TABLE banco_central.fact_comercio_pais IS 'Exportaciones (por destino) e importaciones (por origen) de bienes por país, FOB en millones de USD ACUMULADO DEL AÑO hasta el mes del corte (enero–mes), como lo publican los mapas del informe de balanza comercial por países. No se resta para obtener el mes (BC5). Desde los informes HTML (2025-11 en adelante).';


--
-- Name: COLUMN fact_comercio_pais.fecha_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_comercio_pais.fecha_id IS 'Corte: fin del último mes del acumulado (AAAAMMDD).';


--
-- Name: COLUMN fact_comercio_pais.flujo; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_comercio_pais.flujo IS 'EXPORTACION (país de destino) o IMPORTACION (país de origen).';


--
-- Name: COLUMN fact_comercio_pais.grupo; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_comercio_pais.grupo IS 'TOTAL, PETROLERA o NO_PETROLERA; petroleras + no petroleras = total (regla COM_J1).';


--
-- Name: COLUMN fact_comercio_pais.pais_reportado_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_comercio_pais.pais_reportado_id IS 'País (dim_pais_reportado), resuelto por el código alfa-3 que trae la fuente o por alias. Aguas internacionales, no definido y sin estadísticas son AGREGADO.';


--
-- Name: COLUMN fact_comercio_pais.fob_acum_musd; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_comercio_pais.fob_acum_musd IS 'Valor FOB acumulado del año, millones de USD.';


--
-- Name: COLUMN fact_comercio_pais.fecha_publicacion; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_comercio_pais.fecha_publicacion IS 'Fecha de publicación del informe (Last-Modified del servidor).';


--
-- Name: COLUMN fact_comercio_pais.numero_publicacion; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_comercio_pais.numero_publicacion IS 'Informe de origen (ebcaAAAAMM: año y mes de publicación, no del corte). Si dos informes traen el mismo corte, queda el más reciente.';


--
-- Name: COLUMN fact_comercio_pais.source_file; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_comercio_pais.source_file IS 'Archivo de origen en data/raw.';


--
-- Name: COLUMN fact_comercio_pais.fecha_carga; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_comercio_pais.fecha_carga IS 'Momento de la carga.';


--
-- Name: fact_cuadro_periodo; Type: TABLE; Schema: banco_central; Owner: -
--

CREATE TABLE banco_central.fact_cuadro_periodo (
    fecha_id integer NOT NULL,
    rubro_id integer NOT NULL,
    periodicidad text NOT NULL,
    valor_musd numeric(20,6) NOT NULL,
    estado_cifra text NOT NULL,
    fecha_publicacion date NOT NULL,
    numero_publicacion text,
    source_file text NOT NULL,
    fecha_carga timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT fact_cuadro_periodo_estado_cifra_check CHECK ((estado_cifra = ANY (ARRAY['provisional'::text, 'semidefinitiva'::text, 'definitiva'::text]))),
    CONSTRAINT fact_cuadro_periodo_periodicidad_check CHECK ((periodicidad = ANY (ARRAY['MENSUAL'::text, 'TRIMESTRAL'::text, 'ANUAL'::text])))
);


--
-- Name: TABLE fact_cuadro_periodo; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON TABLE banco_central.fact_cuadro_periodo IS 'Valor de cada rubro de los cuadros del BCE por periodo, en millones de USD. Guarda todas las periodicidades que publica la fuente. Último valor publicado (las revisiones quedan en staging por el CDC).';


--
-- Name: COLUMN fact_cuadro_periodo.fecha_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_cuadro_periodo.fecha_id IS 'Último día del periodo (AAAAMMDD): fin de mes, de trimestre o 31-dic.';


--
-- Name: COLUMN fact_cuadro_periodo.rubro_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_cuadro_periodo.rubro_id IS 'Rubro (dim_rubro), que determina el cuadro.';


--
-- Name: COLUMN fact_cuadro_periodo.periodicidad; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_cuadro_periodo.periodicidad IS 'MENSUAL, TRIMESTRAL o ANUAL, según la columna publicada.';


--
-- Name: COLUMN fact_cuadro_periodo.valor_musd; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_cuadro_periodo.valor_musd IS 'Millones de USD. Las celdas que la fuente deja vacías o con "-" no generan fila.';


--
-- Name: COLUMN fact_cuadro_periodo.estado_cifra; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_cuadro_periodo.estado_cifra IS 'provisional cuando la fuente lo marca; si no, definitiva.';


--
-- Name: COLUMN fact_cuadro_periodo.fecha_publicacion; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_cuadro_periodo.fecha_publicacion IS 'Fecha de publicación del archivo (Last-Modified del servidor).';


--
-- Name: COLUMN fact_cuadro_periodo.numero_publicacion; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_cuadro_periodo.numero_publicacion IS 'Número de boletín o fecha del reporte semanal, cuando la fuente lo trae.';


--
-- Name: COLUMN fact_cuadro_periodo.source_file; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_cuadro_periodo.source_file IS 'Archivo de origen, relativo a data/raw/.';


--
-- Name: COLUMN fact_cuadro_periodo.fecha_carga; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_cuadro_periodo.fecha_carga IS 'Momento de la carga.';


--
-- Name: fact_deuda_instrumento; Type: TABLE; Schema: banco_central; Owner: -
--

CREATE TABLE banco_central.fact_deuda_instrumento (
    fecha_id integer NOT NULL,
    periodicidad text NOT NULL,
    instrumento_deuda_id integer NOT NULL,
    concepto_deuda_id integer NOT NULL,
    valor_musd numeric(20,6) NOT NULL,
    fecha_publicacion date NOT NULL,
    numero_publicacion text,
    source_file text NOT NULL,
    fecha_carga timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT fact_deuda_instrumento_periodicidad_check CHECK ((periodicidad = ANY (ARRAY['TRIMESTRAL'::text, 'ANUAL'::text])))
);


--
-- Name: TABLE fact_deuda_instrumento; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON TABLE banco_central.fact_deuda_instrumento IS 'Movimiento de la deuda externa pública por instrumento y deudor, por trimestre y año, en millones de USD (la fuente publica miles: valor / 1000). Los flujos son del periodo (el trimestre o el año), no acumulados. Último boletín publicado.';


--
-- Name: COLUMN fact_deuda_instrumento.fecha_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_deuda_instrumento.fecha_id IS 'Fin del trimestre, o 31-dic para el anual (AAAAMMDD). El saldo inicial es al cierre del periodo anterior.';


--
-- Name: COLUMN fact_deuda_instrumento.periodicidad; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_deuda_instrumento.periodicidad IS 'TRIMESTRAL o ANUAL, según la hoja.';


--
-- Name: COLUMN fact_deuda_instrumento.instrumento_deuda_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_deuda_instrumento.instrumento_deuda_id IS 'Instrumento, subtotal o total (dim_instrumento_deuda).';


--
-- Name: COLUMN fact_deuda_instrumento.concepto_deuda_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_deuda_instrumento.concepto_deuda_id IS 'Columna del movimiento (dim_concepto_deuda).';


--
-- Name: COLUMN fact_deuda_instrumento.valor_musd; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_deuda_instrumento.valor_musd IS 'Valor en millones de USD.';


--
-- Name: COLUMN fact_deuda_instrumento.fecha_publicacion; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_deuda_instrumento.fecha_publicacion IS 'Fecha de publicación del archivo (Last-Modified del servidor).';


--
-- Name: COLUMN fact_deuda_instrumento.numero_publicacion; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_deuda_instrumento.numero_publicacion IS 'Boletín de balanza de pagos.';


--
-- Name: COLUMN fact_deuda_instrumento.source_file; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_deuda_instrumento.source_file IS 'Archivo de origen en data/raw.';


--
-- Name: COLUMN fact_deuda_instrumento.fecha_carga; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_deuda_instrumento.fecha_carga IS 'Momento de la carga.';


--
-- Name: fact_divisas_negociadas; Type: TABLE; Schema: banco_central; Owner: -
--

CREATE TABLE banco_central.fact_divisas_negociadas (
    fecha_id integer NOT NULL,
    periodicidad text NOT NULL,
    moneda_id integer NOT NULL,
    operacion text NOT NULL,
    valor_moneda numeric(24,2),
    valor_usd numeric(20,2) NOT NULL,
    fecha_publicacion date NOT NULL,
    source_file text NOT NULL,
    fecha_carga timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT fact_divisas_negociadas_operacion_check CHECK ((operacion = ANY (ARRAY['COMPRA'::text, 'VENTA'::text]))),
    CONSTRAINT fact_divisas_negociadas_periodicidad_check CHECK ((periodicidad = ANY (ARRAY['MENSUAL'::text, 'TRIMESTRAL'::text, 'ANUAL'::text])))
);


--
-- Name: TABLE fact_divisas_negociadas; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON TABLE banco_central.fact_divisas_negociadas IS 'Compras y ventas de divisas de las entidades financieras privadas, por moneda, mes, trimestre y año. Agregado del sistema (sin detalle por entidad). La cotización implícita (valor_usd / valor_moneda) no se guarda (derivada).';


--
-- Name: COLUMN fact_divisas_negociadas.fecha_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_divisas_negociadas.fecha_id IS 'Fin del mes, del trimestre o 31-dic (AAAAMMDD).';


--
-- Name: COLUMN fact_divisas_negociadas.periodicidad; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_divisas_negociadas.periodicidad IS 'MENSUAL, TRIMESTRAL o ANUAL, según la página publicada (el BCE publica las tres por separado).';


--
-- Name: COLUMN fact_divisas_negociadas.moneda_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_divisas_negociadas.moneda_id IS 'Moneda (dim_moneda); TOTAL = total en USD de la página.';


--
-- Name: COLUMN fact_divisas_negociadas.operacion; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_divisas_negociadas.operacion IS 'COMPRA o VENTA de la divisa por las entidades financieras.';


--
-- Name: COLUMN fact_divisas_negociadas.valor_moneda; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_divisas_negociadas.valor_moneda IS 'Monto en la moneda extranjera (unidades, no millones). NULL en TOTAL.';


--
-- Name: COLUMN fact_divisas_negociadas.valor_usd; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_divisas_negociadas.valor_usd IS 'Monto en USD (unidades, no millones).';


--
-- Name: COLUMN fact_divisas_negociadas.fecha_publicacion; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_divisas_negociadas.fecha_publicacion IS 'Fecha del archivo descargado.';


--
-- Name: COLUMN fact_divisas_negociadas.source_file; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_divisas_negociadas.source_file IS 'Archivo de origen en data/raw.';


--
-- Name: COLUMN fact_divisas_negociadas.fecha_carga; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_divisas_negociadas.fecha_carga IS 'Momento de la carga.';


--
-- Name: fact_indice_externo; Type: TABLE; Schema: banco_central; Owner: -
--

CREATE TABLE banco_central.fact_indice_externo (
    fecha_id integer NOT NULL,
    indice_externo_id integer NOT NULL,
    pais_reportado_id integer NOT NULL,
    periodicidad text NOT NULL,
    valor_indice numeric(14,6) NOT NULL,
    fecha_publicacion date NOT NULL,
    source_file text NOT NULL,
    fecha_carga timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT fact_indice_externo_periodicidad_check CHECK ((periodicidad = ANY (ARRAY['MENSUAL'::text, 'ANUAL'::text])))
);


--
-- Name: TABLE fact_indice_externo; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON TABLE banco_central.fact_indice_externo IS 'Valor de cada índice externo por periodo y país reportado. Guarda el anual que publica la fuente: en el ITCER no es el promedio de los meses (BC12). Último valor publicado; las revisiones quedan en staging.';


--
-- Name: COLUMN fact_indice_externo.fecha_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_indice_externo.fecha_id IS 'Fin de mes, o 31-dic para el anual (AAAAMMDD).';


--
-- Name: COLUMN fact_indice_externo.indice_externo_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_indice_externo.indice_externo_id IS 'Índice (dim_indice_externo).';


--
-- Name: COLUMN fact_indice_externo.pais_reportado_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_indice_externo.pais_reportado_id IS 'Socio del ITCER bilateral, o TODOS (dim_pais_reportado).';


--
-- Name: COLUMN fact_indice_externo.periodicidad; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_indice_externo.periodicidad IS 'MENSUAL o ANUAL, según la fila publicada.';


--
-- Name: COLUMN fact_indice_externo.valor_indice; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_indice_externo.valor_indice IS 'Valor del índice en la base de dim_indice_externo.base.';


--
-- Name: COLUMN fact_indice_externo.fecha_publicacion; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_indice_externo.fecha_publicacion IS 'Fecha de publicación del archivo (Last-Modified del servidor).';


--
-- Name: COLUMN fact_indice_externo.source_file; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_indice_externo.source_file IS 'Archivo de origen en data/raw.';


--
-- Name: COLUMN fact_indice_externo.fecha_carga; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_indice_externo.fecha_carga IS 'Momento de la carga.';


--
-- Name: fact_inversion_directa_pais; Type: TABLE; Schema: banco_central; Owner: -
--

CREATE TABLE banco_central.fact_inversion_directa_pais (
    fecha_id integer NOT NULL,
    periodicidad text NOT NULL,
    pais_reportado_id integer NOT NULL,
    agrupacion_id integer NOT NULL,
    flujo_neto_musd numeric(18,6) NOT NULL,
    fecha_publicacion date NOT NULL,
    source_file text NOT NULL,
    fecha_carga timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT fact_inversion_directa_pais_periodicidad_check CHECK ((periodicidad = ANY (ARRAY['TRIMESTRAL'::text, 'ANUAL'::text])))
);


--
-- Name: TABLE fact_inversion_directa_pais; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON TABLE banco_central.fact_inversion_directa_pais IS 'Flujo neto de inversión directa en el Ecuador por país de origen, por trimestre y año, en millones de USD (la fuente publica miles). Mezcla países, regiones y agregados: para no sumar dos veces, sumar solo las filas sin miembros (vw_inversion_directa_pais.es_hoja) o los miembros de una agrupación.';


--
-- Name: COLUMN fact_inversion_directa_pais.fecha_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_inversion_directa_pais.fecha_id IS 'Fin de trimestre, o 31-dic para el anual (AAAAMMDD).';


--
-- Name: COLUMN fact_inversion_directa_pais.periodicidad; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_inversion_directa_pais.periodicidad IS 'TRIMESTRAL o ANUAL.';


--
-- Name: COLUMN fact_inversion_directa_pais.pais_reportado_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_inversion_directa_pais.pais_reportado_id IS 'País, región o agregado como lo nombra el BCE (dim_pais_reportado).';


--
-- Name: COLUMN fact_inversion_directa_pais.agrupacion_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_inversion_directa_pais.agrupacion_id IS 'Región o agregado inmediato que contiene la fila en el cuadro (p. ej. COMUNIDAD ANDINA para Colombia, AMÉRICA para COMUNIDAD ANDINA, TOTAL para las regiones). TOTAL apunta a sí mismo. La regla IED_J1 verifica que cada agrupación sea la suma de sus miembros.';


--
-- Name: COLUMN fact_inversion_directa_pais.flujo_neto_musd; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_inversion_directa_pais.flujo_neto_musd IS 'Flujo neto en millones de USD.';


--
-- Name: COLUMN fact_inversion_directa_pais.fecha_publicacion; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_inversion_directa_pais.fecha_publicacion IS 'Fecha de publicación del archivo (Last-Modified del servidor).';


--
-- Name: COLUMN fact_inversion_directa_pais.source_file; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_inversion_directa_pais.source_file IS 'Archivo de origen en data/raw.';


--
-- Name: COLUMN fact_inversion_directa_pais.fecha_carga; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_inversion_directa_pais.fecha_carga IS 'Momento de la carga.';


--
-- Name: fact_inversion_directa_rama; Type: TABLE; Schema: banco_central; Owner: -
--

CREATE TABLE banco_central.fact_inversion_directa_rama (
    fecha_id integer NOT NULL,
    periodicidad text NOT NULL,
    rama_bce_id integer NOT NULL,
    flujo_neto_musd numeric(18,6) NOT NULL,
    fecha_publicacion date NOT NULL,
    source_file text NOT NULL,
    fecha_carga timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT fact_inversion_directa_rama_periodicidad_check CHECK ((periodicidad = ANY (ARRAY['TRIMESTRAL'::text, 'ANUAL'::text])))
);


--
-- Name: TABLE fact_inversion_directa_rama; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON TABLE banco_central.fact_inversion_directa_rama IS 'Flujo neto de inversión directa en el Ecuador por rama de actividad del BCE, por trimestre y año, en millones de USD (la fuente publica miles: valor / 1000). Negativo = desinversión neta. Último valor publicado.';


--
-- Name: COLUMN fact_inversion_directa_rama.fecha_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_inversion_directa_rama.fecha_id IS 'Fin de trimestre, o 31-dic para el anual (AAAAMMDD).';


--
-- Name: COLUMN fact_inversion_directa_rama.periodicidad; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_inversion_directa_rama.periodicidad IS 'TRIMESTRAL o ANUAL; los cuatro trimestres suman el año (regla IED_T2).';


--
-- Name: COLUMN fact_inversion_directa_rama.rama_bce_id; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_inversion_directa_rama.rama_bce_id IS 'Rama (dim_rama_bce); TOTAL = suma de las 9 ramas.';


--
-- Name: COLUMN fact_inversion_directa_rama.flujo_neto_musd; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_inversion_directa_rama.flujo_neto_musd IS 'Flujo neto en millones de USD.';


--
-- Name: COLUMN fact_inversion_directa_rama.fecha_publicacion; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_inversion_directa_rama.fecha_publicacion IS 'Fecha de publicación del archivo (Last-Modified del servidor).';


--
-- Name: COLUMN fact_inversion_directa_rama.source_file; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_inversion_directa_rama.source_file IS 'Archivo de origen en data/raw.';


--
-- Name: COLUMN fact_inversion_directa_rama.fecha_carga; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.fact_inversion_directa_rama.fecha_carga IS 'Momento de la carga.';


--
-- Name: puente_rama_bce_ciiu; Type: TABLE; Schema: banco_central; Owner: -
--

CREATE TABLE banco_central.puente_rama_bce_ciiu (
    rama_bce text NOT NULL,
    rama_bce_norm text NOT NULL,
    ciiu_seccion text NOT NULL,
    correspondencia text NOT NULL,
    nota text NOT NULL,
    CONSTRAINT puente_rama_bce_ciiu_correspondencia_check CHECK ((correspondencia = ANY (ARRAY['EXACTA'::text, 'APROXIMADA'::text])))
);


--
-- Name: TABLE puente_rama_bce_ciiu; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON TABLE banco_central.puente_rama_bce_ciiu IS 'Ramas de actividad propias del BCE (inversión directa por rama) → sección CIIU 4. Una fila por par rama × sección. EXACTA: la sección corresponde a la rama; APROXIMADA: la sección cubre solo parte de la rama o incluye más actividades (ver nota).';


--
-- Name: COLUMN puente_rama_bce_ciiu.rama_bce; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.puente_rama_bce_ciiu.rama_bce IS 'Nombre de la rama como la publica el BCE, con ortografía correcta.';


--
-- Name: COLUMN puente_rama_bce_ciiu.rama_bce_norm; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.puente_rama_bce_ciiu.rama_bce_norm IS 'Nombre de la rama normalizado (nucleo_ecuador.texto.normalizar_nombre), para unir con dim_rama_bce.';


--
-- Name: COLUMN puente_rama_bce_ciiu.ciiu_seccion; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.puente_rama_bce_ciiu.ciiu_seccion IS 'Sección CIIU 4 (fila de nivel 1 de ref.dim_actividad).';


--
-- Name: COLUMN puente_rama_bce_ciiu.correspondencia; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.puente_rama_bce_ciiu.correspondencia IS 'EXACTA o APROXIMADA.';


--
-- Name: COLUMN puente_rama_bce_ciiu.nota; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON COLUMN banco_central.puente_rama_bce_ciiu.nota IS 'Qué cubre la sección respecto de la rama.';


--
-- Name: vw_balanza_pagos_trimestre; Type: VIEW; Schema: banco_central; Owner: -
--

CREATE VIEW banco_central.vw_balanza_pagos_trimestre AS
 SELECT f.fecha_id,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'CC'::text)) AS cuenta_corriente_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'B'::text)) AS bienes_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'S'::text)) AS servicios_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'CC.IP'::text)) AS ingreso_primario_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'CC.IS'::text)) AS ingreso_secundario_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'CK'::text)) AS cuenta_capital_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'PN'::text)) AS prestamo_neto_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'CF'::text)) AS cuenta_financiera_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'CF.RES'::text)) AS activos_reserva_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'EO'::text)) AS errores_omisiones_musd
   FROM ((banco_central.fact_cuadro_periodo f
     JOIN banco_central.dim_rubro r USING (rubro_id))
     JOIN banco_central.dim_cuadro c USING (cuadro_id))
  WHERE ((c.codigo_cuadro = 'BDP_NORMALIZADA'::text) AND (f.periodicidad = 'TRIMESTRAL'::text))
  GROUP BY f.fecha_id;


--
-- Name: VIEW vw_balanza_pagos_trimestre; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON VIEW banco_central.vw_balanza_pagos_trimestre IS 'Grandes cuentas de la balanza de pagos por trimestre (fecha_id = fin de trimestre), en millones de USD, desde 2016. Fuente: BCE, boletín de balanza de pagos (BdP normalizada, MBP6). Cuenta corriente + cuenta de capital = préstamo neto; préstamo neto − cuenta financiera + errores y omisiones = 0. Último boletín publicado.';


--
-- Name: vw_comercio_pais; Type: VIEW; Schema: banco_central; Owner: -
--

CREATE VIEW banco_central.vw_comercio_pais AS
 SELECT d.fecha_id,
    d.fecha AS corte,
    f.flujo,
    f.grupo,
    p.nombre_reportado AS pais,
    p.tipo,
    rp.alfa3 AS pais_alfa3,
    rp.nombre AS pais_nombre_iso,
    f.fob_acum_musd,
    f.numero_publicacion
   FROM (((banco_central.fact_comercio_pais f
     JOIN banco_central.dim_pais_reportado p USING (pais_reportado_id))
     LEFT JOIN ref.dim_pais rp ON ((rp.pais_id = p.pais_id)))
     JOIN ref.dim_fecha d USING (fecha_id));


--
-- Name: VIEW vw_comercio_pais; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON VIEW banco_central.vw_comercio_pais IS 'Exportaciones por destino e importaciones por origen de bienes, FOB acumulado del año (enero–corte) en millones de USD, por país con su código ISO. Fuente: BCE, balanza comercial por países (mapas del informe).';


--
-- Name: vw_cuadro_valor; Type: VIEW; Schema: banco_central; Owner: -
--

CREATE VIEW banco_central.vw_cuadro_valor AS
 SELECT c.codigo_cuadro,
    c.titulo AS cuadro,
    r.codigo_rubro,
    r.etiqueta,
    r.nivel,
    p.codigo_rubro AS codigo_padre,
    f.fecha_id,
    d.fecha,
    f.periodicidad,
    f.valor_musd,
    f.estado_cifra,
    f.fecha_publicacion
   FROM ((((banco_central.fact_cuadro_periodo f
     JOIN banco_central.dim_rubro r USING (rubro_id))
     JOIN banco_central.dim_cuadro c USING (cuadro_id))
     LEFT JOIN banco_central.dim_rubro p ON ((p.rubro_id = r.rubro_padre_id)))
     JOIN ref.dim_fecha d USING (fecha_id));


--
-- Name: VIEW vw_cuadro_valor; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON VIEW banco_central.vw_cuadro_valor IS 'fact_cuadro_periodo con cuadro, rubro, padre y fecha legibles. Punto de partida para consultas ad hoc.';


--
-- Name: vw_deuda_externa_mes; Type: VIEW; Schema: banco_central; Owner: -
--

CREATE VIEW banco_central.vw_deuda_externa_mes AS
 SELECT f.fecha_id,
    max(f.valor_musd) FILTER (WHERE ((c.codigo_cuadro = 'DEUDA_EXTERNA_TOTAL'::text) AND (r.codigo_rubro = 'PUB'::text))) AS deuda_publica_musd,
    max(f.valor_musd) FILTER (WHERE ((c.codigo_cuadro = 'DEUDA_EXTERNA_TOTAL'::text) AND (r.codigo_rubro = 'PRIV'::text))) AS deuda_privada_musd,
    max(f.valor_musd) FILTER (WHERE ((c.codigo_cuadro = 'DEUDA_EXTERNA_TOTAL'::text) AND (r.codigo_rubro = 'TOTAL'::text))) AS deuda_total_musd,
    max(f.valor_musd) FILTER (WHERE ((c.codigo_cuadro = 'DEUDA_EXTERNA_PUBLICA'::text) AND (r.codigo_rubro = 'o'::text))) AS atrasos_intereses_publica_musd
   FROM ((banco_central.fact_cuadro_periodo f
     JOIN banco_central.dim_rubro r USING (rubro_id))
     JOIN banco_central.dim_cuadro c USING (cuadro_id))
  WHERE ((c.codigo_cuadro = ANY (ARRAY['DEUDA_EXTERNA_TOTAL'::text, 'DEUDA_EXTERNA_PUBLICA'::text])) AND (f.periodicidad = 'MENSUAL'::text))
  GROUP BY f.fecha_id;


--
-- Name: VIEW vw_deuda_externa_mes; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON VIEW banco_central.vw_deuda_externa_mes IS 'Saldo de la deuda externa pública, privada y total a fin de mes (desde 2008-01) y atrasos de intereses de la deuda pública (desde 2000-01), en millones de USD. Fuente: BCE, DeudaExternaTotalMensual.xlsx y DeudaExternaPublica.xlsx. Los flujos de la deuda pública (acumulados en el año) están en vw_cuadro_valor, cuadro DEUDA_EXTERNA_PUBLICA.';


--
-- Name: vw_deuda_instrumento; Type: VIEW; Schema: banco_central; Owner: -
--

CREATE VIEW banco_central.vw_deuda_instrumento AS
 SELECT d.fecha_id,
    d.fecha,
    f.periodicidad,
    i.seccion,
    i.agrupacion,
    i.instrumento,
    i.nivel,
    c.concepto,
    c.nombre AS nombre_concepto,
    f.valor_musd,
    f.numero_publicacion
   FROM (((banco_central.fact_deuda_instrumento f
     JOIN banco_central.dim_instrumento_deuda i USING (instrumento_deuda_id))
     JOIN banco_central.dim_concepto_deuda c USING (concepto_deuda_id))
     JOIN ref.dim_fecha d USING (fecha_id));


--
-- Name: VIEW vw_deuda_instrumento; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON VIEW banco_central.vw_deuda_instrumento IS 'Movimiento de la deuda externa pública por instrumento y deudor (millones de USD), en formato largo. Filtrar un solo nivel (INSTRUMENTO, SUBTOTAL, TOTAL_SECCION o TOTAL) para no sumar dos veces. Desde 2016, trimestral y anual.';


--
-- Name: vw_divisas_negociadas; Type: VIEW; Schema: banco_central; Owner: -
--

CREATE VIEW banco_central.vw_divisas_negociadas AS
 SELECT d.fecha_id,
    d.fecha,
    f.periodicidad,
    m.codigo_iso AS moneda,
    m.nombre AS nombre_moneda,
    f.operacion,
    f.valor_moneda,
    f.valor_usd
   FROM ((banco_central.fact_divisas_negociadas f
     JOIN banco_central.dim_moneda m USING (moneda_id))
     JOIN ref.dim_fecha d USING (fecha_id));


--
-- Name: VIEW vw_divisas_negociadas; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON VIEW banco_central.vw_divisas_negociadas IS 'Compras y ventas de divisas del sistema financiero privado por moneda (montos en la moneda y en USD, no en millones), mensual desde 2010 y trimestral y anual. Moneda TOTAL = total en USD. Fuente: BCE (EFI).';


--
-- Name: vw_indice_externo; Type: VIEW; Schema: banco_central; Owner: -
--

CREATE VIEW banco_central.vw_indice_externo AS
 SELECT i.codigo_indice,
    i.nombre AS indice,
    i.base,
    p.nombre_reportado AS pais_reportado,
    p.tipo AS tipo_pais,
    p.pais_id,
    p.estado_resolucion,
    f.fecha_id,
    d.fecha,
    f.periodicidad,
    f.valor_indice,
    f.fecha_publicacion,
    rp.alfa3 AS pais_alfa3,
    rp.nombre AS pais_nombre_iso
   FROM ((((banco_central.fact_indice_externo f
     JOIN banco_central.dim_indice_externo i USING (indice_externo_id))
     JOIN banco_central.dim_pais_reportado p USING (pais_reportado_id))
     JOIN ref.dim_fecha d USING (fecha_id))
     LEFT JOIN ref.dim_pais rp ON ((rp.pais_id = p.pais_id)));


--
-- Name: VIEW vw_indice_externo; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON VIEW banco_central.vw_indice_externo IS 'Índices externos del BCE (ITCER efectivo y bilateral, IPX, IPM, ITI) en formato largo, con el índice, su base, el país reportado y su país ISO (ref.dim_pais; NULL en TODOS). Mensual (fin de mes) y anual (31-dic) según la fuente.';


--
-- Name: vw_indices_externos_mes; Type: VIEW; Schema: banco_central; Owner: -
--

CREATE VIEW banco_central.vw_indices_externos_mes AS
 SELECT f.fecha_id,
    max(f.valor_indice) FILTER (WHERE (i.codigo_indice = 'ITCER_EFECTIVO'::text)) AS itcer_efectivo,
    max(f.valor_indice) FILTER (WHERE (i.codigo_indice = 'IPX'::text)) AS ipx,
    max(f.valor_indice) FILTER (WHERE (i.codigo_indice = 'IPM'::text)) AS ipm,
    max(f.valor_indice) FILTER (WHERE (i.codigo_indice = 'ITI'::text)) AS iti
   FROM (banco_central.fact_indice_externo f
     JOIN banco_central.dim_indice_externo i USING (indice_externo_id))
  WHERE ((f.periodicidad = 'MENSUAL'::text) AND (i.codigo_indice <> 'ITCER_BILATERAL'::text))
  GROUP BY f.fecha_id;


--
-- Name: VIEW vw_indices_externos_mes; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON VIEW banco_central.vw_indices_externos_mes IS 'Índices externos agregados por mes: ITCER efectivo (2018 = 100) e IPX, IPM e ITI (enero-diciembre 2024 = 100). Los bilaterales por socio están en vw_indice_externo.';


--
-- Name: vw_inversion_directa_pais; Type: VIEW; Schema: banco_central; Owner: -
--

CREATE VIEW banco_central.vw_inversion_directa_pais AS
 SELECT d.fecha_id,
    d.fecha,
    f.periodicidad,
    p.nombre_reportado AS pais_reportado,
    p.tipo,
    a.nombre_reportado AS agrupacion,
    rp.alfa3 AS pais_alfa3,
    rp.nombre AS pais_nombre_iso,
    f.flujo_neto_musd,
    (NOT (EXISTS ( SELECT 1
           FROM banco_central.fact_inversion_directa_pais m
          WHERE ((m.agrupacion_id = f.pais_reportado_id) AND (m.pais_reportado_id <> f.pais_reportado_id) AND (m.fecha_id = f.fecha_id) AND (m.periodicidad = f.periodicidad))))) AS es_hoja
   FROM ((((banco_central.fact_inversion_directa_pais f
     JOIN banco_central.dim_pais_reportado p ON ((p.pais_reportado_id = f.pais_reportado_id)))
     JOIN banco_central.dim_pais_reportado a ON ((a.pais_reportado_id = f.agrupacion_id)))
     LEFT JOIN ref.dim_pais rp ON ((rp.pais_id = p.pais_id)))
     JOIN ref.dim_fecha d ON ((d.fecha_id = f.fecha_id)));


--
-- Name: VIEW vw_inversion_directa_pais; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON VIEW banco_central.vw_inversion_directa_pais IS 'Flujo neto de inversión directa por país de origen (millones de USD), con su agrupación en el cuadro y el país ISO (ref.dim_pais). es_hoja = la fila no tiene miembros: sumar solo esas filas da el TOTAL sin contar dos veces. Venezuela aparece en la Comunidad Andina hasta 2006-I y luego en resto de América con otro nombre (nota de la fuente).';


--
-- Name: vw_inversion_directa_rama; Type: VIEW; Schema: banco_central; Owner: -
--

CREATE VIEW banco_central.vw_inversion_directa_rama AS
 SELECT d.fecha_id,
    d.fecha,
    f.periodicidad,
    r.rama_bce,
    r.tipo,
    f.flujo_neto_musd,
    p.ciiu_secciones,
    p.correspondencia
   FROM (((banco_central.fact_inversion_directa_rama f
     JOIN banco_central.dim_rama_bce r USING (rama_bce_id))
     JOIN ref.dim_fecha d USING (fecha_id))
     LEFT JOIN ( SELECT puente_rama_bce_ciiu.rama_bce_norm,
            string_agg(puente_rama_bce_ciiu.ciiu_seccion, ', '::text ORDER BY puente_rama_bce_ciiu.ciiu_seccion) AS ciiu_secciones,
                CASE
                    WHEN ((count(*) = 1) AND bool_and((puente_rama_bce_ciiu.correspondencia = 'EXACTA'::text))) THEN 'EXACTA'::text
                    ELSE 'APROXIMADA'::text
                END AS correspondencia
           FROM banco_central.puente_rama_bce_ciiu
          GROUP BY puente_rama_bce_ciiu.rama_bce_norm) p ON ((p.rama_bce_norm = r.rama_bce_norm)));


--
-- Name: VIEW vw_inversion_directa_rama; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON VIEW banco_central.vw_inversion_directa_rama IS 'Flujo neto de inversión directa por rama del BCE (millones de USD), con las secciones CIIU 4 que le corresponden según banco_central.puente_rama_bce_ciiu. correspondencia = EXACTA solo si la rama equivale a una única sección; las ramas que abarcan varias secciones no se reparten entre ellas (no se infiere la distribución).';


--
-- Name: vw_oferta_monetaria_mes; Type: VIEW; Schema: banco_central; Owner: -
--

CREATE VIEW banco_central.vw_oferta_monetaria_mes AS
 SELECT f.fecha_id,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'a'::text)) AS especies_monetarias_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'b'::text)) AS moneda_fraccionaria_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'c'::text)) AS dinero_electronico_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'd'::text)) AS depositos_vista_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'e'::text)) AS m1_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'f'::text)) AS cuasidinero_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'g'::text)) AS m2_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'h'::text)) AS reservas_bancarias_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'i'::text)) AS caja_bce_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'j'::text)) AS caja_osd_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'k'::text)) AS base_monetaria_musd
   FROM ((banco_central.fact_cuadro_periodo f
     JOIN banco_central.dim_rubro r USING (rubro_id))
     JOIN banco_central.dim_cuadro c USING (cuadro_id))
  WHERE ((c.codigo_cuadro = 'OFERTA_MONETARIA'::text) AND (f.periodicidad = 'MENSUAL'::text))
  GROUP BY f.fecha_id;


--
-- Name: VIEW vw_oferta_monetaria_mes; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON VIEW banco_central.vw_oferta_monetaria_mes IS 'Oferta monetaria (M1), liquidez total (M2), base monetaria y sus componentes a fin de mes, en millones de USD, desde 2010-01. Fuente: BCE, reporte monetario semanal (hoja IMS1.1). NULL = la fuente no publica el componente ese mes (dinero electrónico solo existió 2014-2018).';


--
-- Name: vw_reservas_mes; Type: VIEW; Schema: banco_central; Owner: -
--

CREATE VIEW banco_central.vw_reservas_mes AS
 SELECT f.fecha_id,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = 'RI'::text)) AS reservas_internacionales_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = '1'::text)) AS posicion_neta_divisas_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = '1.1'::text)) AS caja_divisas_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = '1.2'::text)) AS depositos_netos_exterior_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = '1.3'::text)) AS inversiones_exterior_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = '2'::text)) AS oro_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = '3'::text)) AS deg_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = '4'::text)) AS posicion_reserva_fmi_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = '5'::text)) AS posicion_aladi_musd,
    max(f.valor_musd) FILTER (WHERE (r.codigo_rubro = '6'::text)) AS posicion_sucre_musd
   FROM ((banco_central.fact_cuadro_periodo f
     JOIN banco_central.dim_rubro r USING (rubro_id))
     JOIN banco_central.dim_cuadro c USING (cuadro_id))
  WHERE ((c.codigo_cuadro = 'RESERVAS_INTERNACIONALES'::text) AND (f.periodicidad = 'MENSUAL'::text))
  GROUP BY f.fecha_id;


--
-- Name: VIEW vw_reservas_mes; Type: COMMENT; Schema: banco_central; Owner: -
--

COMMENT ON VIEW banco_central.vw_reservas_mes IS 'Reservas internacionales a fin de mes y su composición, en millones de USD, desde 2000-01. Fuente: BCE, ReservasInternacionales.xlsx. Antes de sep-2014 el total se llamaba RILD. NULL = la fuente no publica ese componente en el mes (ALADI hasta 2020; SUCRE 2013-2020).';


--
-- Name: calidad_resultado; Type: TABLE; Schema: meta_banco_central; Owner: -
--

CREATE TABLE meta_banco_central.calidad_resultado (
    corrida_id bigint NOT NULL,
    codigo text NOT NULL,
    filas_fallidas bigint NOT NULL,
    muestra jsonb,
    evaluada_en timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: TABLE calidad_resultado; Type: COMMENT; Schema: meta_banco_central; Owner: -
--

COMMENT ON TABLE meta_banco_central.calidad_resultado IS 'Resultado de cada regla en cada corrida.';


--
-- Name: corrida; Type: TABLE; Schema: meta_banco_central; Owner: -
--

CREATE TABLE meta_banco_central.corrida (
    corrida_id bigint NOT NULL,
    etapa text NOT NULL,
    fuentes text[] DEFAULT '{}'::text[] NOT NULL,
    inicio timestamp with time zone DEFAULT now() NOT NULL,
    fin timestamp with time zone,
    estado text DEFAULT 'EN CURSO'::text NOT NULL,
    codigo_salida smallint,
    CONSTRAINT corrida_estado_check CHECK ((estado = ANY (ARRAY['EN CURSO'::text, 'OK'::text, 'CON ERRORES'::text, 'FALLIDA'::text])))
);


--
-- Name: corrida_corrida_id_seq; Type: SEQUENCE; Schema: meta_banco_central; Owner: -
--

CREATE SEQUENCE meta_banco_central.corrida_corrida_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: corrida_corrida_id_seq; Type: SEQUENCE OWNED BY; Schema: meta_banco_central; Owner: -
--

ALTER SEQUENCE meta_banco_central.corrida_corrida_id_seq OWNED BY meta_banco_central.corrida.corrida_id;


--
-- Name: regla_calidad; Type: TABLE; Schema: meta_banco_central; Owner: -
--

CREATE TABLE meta_banco_central.regla_calidad (
    codigo text NOT NULL,
    descripcion text NOT NULL,
    tabla text NOT NULL,
    severidad text NOT NULL,
    consulta text NOT NULL,
    activa boolean DEFAULT true NOT NULL,
    CONSTRAINT regla_calidad_severidad_check CHECK ((severidad = ANY (ARRAY['ERROR'::text, 'WARN'::text])))
);


--
-- Name: TABLE regla_calidad; Type: COMMENT; Schema: meta_banco_central; Owner: -
--

COMMENT ON TABLE meta_banco_central.regla_calidad IS 'Catálogo de reglas de calidad: SQL que devuelve las filas que fallan. ERROR bloquea el refresco del esquema banco_central; WARN solo registra.';


--
-- Name: source_files; Type: TABLE; Schema: meta_banco_central; Owner: -
--

CREATE TABLE meta_banco_central.source_files (
    source_file text NOT NULL,
    source_hash text NOT NULL,
    fuente text NOT NULL,
    tipo_reporte text NOT NULL,
    fecha_corte date NOT NULL,
    filas bigint,
    corrida_id bigint,
    loaded_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: TABLE source_files; Type: COMMENT; Schema: meta_banco_central; Owner: -
--

COMMENT ON TABLE meta_banco_central.source_files IS 'Un registro por archivo descargado y cargado; el sha256 evita reprocesar.';


--
-- Name: COLUMN source_files.fecha_corte; Type: COMMENT; Schema: meta_banco_central; Owner: -
--

COMMENT ON COLUMN meta_banco_central.source_files.fecha_corte IS 'Fecha a la que corresponden los datos (último día del periodo publicado).';


--
-- Name: comercio_pais; Type: TABLE; Schema: staging_banco_central; Owner: -
--

CREATE TABLE staging_banco_central.comercio_pais (
    corte date NOT NULL,
    flujo text NOT NULL,
    grupo text NOT NULL,
    pais text NOT NULL,
    pais_norm text NOT NULL,
    tipo text NOT NULL,
    alfa3 text,
    fob_acum_musd numeric(18,6) NOT NULL,
    fecha_publicacion date NOT NULL,
    numero_publicacion text NOT NULL,
    source_file text NOT NULL,
    fecha_carga timestamp with time zone DEFAULT now() NOT NULL,
    fecha_actualizacion timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT comercio_pais_flujo_check CHECK ((flujo = ANY (ARRAY['EXPORTACION'::text, 'IMPORTACION'::text]))),
    CONSTRAINT comercio_pais_grupo_check CHECK ((grupo = ANY (ARRAY['TOTAL'::text, 'PETROLERA'::text, 'NO_PETROLERA'::text]))),
    CONSTRAINT comercio_pais_tipo_check CHECK ((tipo = ANY (ARRAY['PAIS'::text, 'AGREGADO'::text])))
);


--
-- Name: cuadro_rubro; Type: TABLE; Schema: staging_banco_central; Owner: -
--

CREATE TABLE staging_banco_central.cuadro_rubro (
    codigo_cuadro text NOT NULL,
    codigo_rubro text NOT NULL,
    etiqueta text NOT NULL,
    etiqueta_original text NOT NULL,
    nivel smallint NOT NULL,
    codigo_padre text,
    orden integer NOT NULL,
    signo smallint DEFAULT 1 NOT NULL,
    notas_pie text,
    source_file text NOT NULL,
    fecha_carga timestamp with time zone DEFAULT now() NOT NULL,
    fecha_actualizacion timestamp with time zone DEFAULT now() NOT NULL,
    cuadra_con_hijos boolean DEFAULT true NOT NULL,
    CONSTRAINT cuadro_rubro_nivel_check CHECK ((nivel >= 0)),
    CONSTRAINT cuadro_rubro_signo_check CHECK ((signo = ANY (ARRAY['-1'::integer, 1])))
);


--
-- Name: cuadro_valor; Type: TABLE; Schema: staging_banco_central; Owner: -
--

CREATE TABLE staging_banco_central.cuadro_valor (
    codigo_cuadro text NOT NULL,
    codigo_rubro text NOT NULL,
    fecha date NOT NULL,
    periodicidad text NOT NULL,
    valor_musd numeric(20,6) NOT NULL,
    estado_cifra text NOT NULL,
    fecha_publicacion date NOT NULL,
    numero_publicacion text,
    source_file text NOT NULL,
    fecha_carga timestamp with time zone DEFAULT now() NOT NULL,
    fecha_actualizacion timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT cuadro_valor_estado_cifra_check CHECK ((estado_cifra = ANY (ARRAY['provisional'::text, 'semidefinitiva'::text, 'definitiva'::text]))),
    CONSTRAINT cuadro_valor_periodicidad_check CHECK ((periodicidad = ANY (ARRAY['MENSUAL'::text, 'TRIMESTRAL'::text, 'ANUAL'::text])))
);


--
-- Name: deuda_instrumento; Type: TABLE; Schema: staging_banco_central; Owner: -
--

CREATE TABLE staging_banco_central.deuda_instrumento (
    fecha date NOT NULL,
    periodicidad text NOT NULL,
    seccion text NOT NULL,
    agrupacion text NOT NULL,
    instrumento text NOT NULL,
    nivel text NOT NULL,
    concepto text NOT NULL,
    nombre_concepto text NOT NULL,
    valor_miles_usd numeric(20,3) NOT NULL,
    fecha_publicacion date NOT NULL,
    numero_publicacion text,
    source_file text NOT NULL,
    fecha_carga timestamp with time zone DEFAULT now() NOT NULL,
    fecha_actualizacion timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT deuda_instrumento_nivel_check CHECK ((nivel = ANY (ARRAY['INSTRUMENTO'::text, 'SUBTOTAL'::text, 'TOTAL_SECCION'::text, 'TOTAL'::text]))),
    CONSTRAINT deuda_instrumento_periodicidad_check CHECK ((periodicidad = ANY (ARRAY['TRIMESTRAL'::text, 'ANUAL'::text])))
);


--
-- Name: divisas_negociadas; Type: TABLE; Schema: staging_banco_central; Owner: -
--

CREATE TABLE staging_banco_central.divisas_negociadas (
    fecha date NOT NULL,
    periodicidad text NOT NULL,
    moneda text NOT NULL,
    nombre_moneda text NOT NULL,
    operacion text NOT NULL,
    valor_moneda numeric(24,2),
    valor_usd numeric(20,2) NOT NULL,
    fecha_publicacion date NOT NULL,
    source_file text NOT NULL,
    fecha_carga timestamp with time zone DEFAULT now() NOT NULL,
    fecha_actualizacion timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT divisas_negociadas_operacion_check CHECK ((operacion = ANY (ARRAY['COMPRA'::text, 'VENTA'::text]))),
    CONSTRAINT divisas_negociadas_periodicidad_check CHECK ((periodicidad = ANY (ARRAY['MENSUAL'::text, 'TRIMESTRAL'::text, 'ANUAL'::text])))
);


--
-- Name: indice_externo; Type: TABLE; Schema: staging_banco_central; Owner: -
--

CREATE TABLE staging_banco_central.indice_externo (
    codigo_indice text NOT NULL,
    pais_reportado text NOT NULL,
    tipo_pais text NOT NULL,
    fecha date NOT NULL,
    periodicidad text NOT NULL,
    valor_indice numeric(14,6) NOT NULL,
    fecha_publicacion date NOT NULL,
    source_file text NOT NULL,
    fecha_carga timestamp with time zone DEFAULT now() NOT NULL,
    fecha_actualizacion timestamp with time zone DEFAULT now() NOT NULL,
    pais_reportado_norm text,
    CONSTRAINT indice_externo_periodicidad_check CHECK ((periodicidad = ANY (ARRAY['MENSUAL'::text, 'ANUAL'::text]))),
    CONSTRAINT indice_externo_tipo_pais_check CHECK ((tipo_pais = ANY (ARRAY['PAIS'::text, 'REGION'::text, 'AGREGADO'::text])))
);


--
-- Name: inversion_directa; Type: TABLE; Schema: staging_banco_central; Owner: -
--

CREATE TABLE staging_banco_central.inversion_directa (
    cuadro text NOT NULL,
    nombre_reportado text NOT NULL,
    nombre_norm text NOT NULL,
    tipo text NOT NULL,
    agrupacion text NOT NULL,
    fecha date NOT NULL,
    periodicidad text NOT NULL,
    flujo_neto_miles_usd numeric(18,3) NOT NULL,
    fecha_publicacion date NOT NULL,
    source_file text NOT NULL,
    fecha_carga timestamp with time zone DEFAULT now() NOT NULL,
    fecha_actualizacion timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT inversion_directa_cuadro_check CHECK ((cuadro = ANY (ARRAY['RAMA'::text, 'PAIS'::text]))),
    CONSTRAINT inversion_directa_periodicidad_check CHECK ((periodicidad = ANY (ARRAY['TRIMESTRAL'::text, 'ANUAL'::text]))),
    CONSTRAINT inversion_directa_tipo_check CHECK ((tipo = ANY (ARRAY['RAMA'::text, 'PAIS'::text, 'REGION'::text, 'AGREGADO'::text])))
);


--
-- Name: rechazo; Type: TABLE; Schema: staging_banco_central; Owner: -
--

CREATE TABLE staging_banco_central.rechazo (
    rechazo_id bigint NOT NULL,
    corrida_id bigint,
    fuente text NOT NULL,
    tipo_reporte text NOT NULL,
    source_file text NOT NULL,
    fila_num bigint NOT NULL,
    motivo text NOT NULL,
    detalle text,
    fila jsonb NOT NULL,
    fecha_carga timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: TABLE rechazo; Type: COMMENT; Schema: staging_banco_central; Owner: -
--

COMMENT ON TABLE staging_banco_central.rechazo IS 'Filas cuya llave no se pudo resolver, con la fila original. No llegan al esquema banco_central.';


--
-- Name: rechazo_rechazo_id_seq; Type: SEQUENCE; Schema: staging_banco_central; Owner: -
--

CREATE SEQUENCE staging_banco_central.rechazo_rechazo_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: rechazo_rechazo_id_seq; Type: SEQUENCE OWNED BY; Schema: staging_banco_central; Owner: -
--

ALTER SEQUENCE staging_banco_central.rechazo_rechazo_id_seq OWNED BY staging_banco_central.rechazo.rechazo_id;


--
-- Name: dim_concepto_deuda concepto_deuda_id; Type: DEFAULT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_concepto_deuda ALTER COLUMN concepto_deuda_id SET DEFAULT nextval('banco_central.dim_concepto_deuda_concepto_deuda_id_seq'::regclass);


--
-- Name: dim_cuadro cuadro_id; Type: DEFAULT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_cuadro ALTER COLUMN cuadro_id SET DEFAULT nextval('banco_central.dim_cuadro_cuadro_id_seq'::regclass);


--
-- Name: dim_indice_externo indice_externo_id; Type: DEFAULT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_indice_externo ALTER COLUMN indice_externo_id SET DEFAULT nextval('banco_central.dim_indice_externo_indice_externo_id_seq'::regclass);


--
-- Name: dim_instrumento_deuda instrumento_deuda_id; Type: DEFAULT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_instrumento_deuda ALTER COLUMN instrumento_deuda_id SET DEFAULT nextval('banco_central.dim_instrumento_deuda_instrumento_deuda_id_seq'::regclass);


--
-- Name: dim_moneda moneda_id; Type: DEFAULT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_moneda ALTER COLUMN moneda_id SET DEFAULT nextval('banco_central.dim_moneda_moneda_id_seq'::regclass);


--
-- Name: dim_pais_reportado pais_reportado_id; Type: DEFAULT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_pais_reportado ALTER COLUMN pais_reportado_id SET DEFAULT nextval('banco_central.dim_pais_reportado_pais_reportado_id_seq'::regclass);


--
-- Name: dim_rama_bce rama_bce_id; Type: DEFAULT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_rama_bce ALTER COLUMN rama_bce_id SET DEFAULT nextval('banco_central.dim_rama_bce_rama_bce_id_seq'::regclass);


--
-- Name: dim_rubro rubro_id; Type: DEFAULT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_rubro ALTER COLUMN rubro_id SET DEFAULT nextval('banco_central.dim_rubro_rubro_id_seq'::regclass);


--
-- Name: corrida corrida_id; Type: DEFAULT; Schema: meta_banco_central; Owner: -
--

ALTER TABLE ONLY meta_banco_central.corrida ALTER COLUMN corrida_id SET DEFAULT nextval('meta_banco_central.corrida_corrida_id_seq'::regclass);


--
-- Name: rechazo rechazo_id; Type: DEFAULT; Schema: staging_banco_central; Owner: -
--

ALTER TABLE ONLY staging_banco_central.rechazo ALTER COLUMN rechazo_id SET DEFAULT nextval('staging_banco_central.rechazo_rechazo_id_seq'::regclass);


--
-- Data for Name: dim_concepto_deuda; Type: TABLE DATA; Schema: banco_central; Owner: -
--



--
-- Data for Name: dim_cuadro; Type: TABLE DATA; Schema: banco_central; Owner: -
--

INSERT INTO banco_central.dim_cuadro VALUES (1, 'RESERVAS_INTERNACIONALES', 'Reservas Internacionales (RI): composición', 'reservas', 'ReservasInternacionales.xlsx', 'Mensual ene 2000-oct 2026; Anual 2000-2025', 'Código Orgánico Monetario y Financiero art. 137; resoluciones 076-2015-M, 635-2020-M y JPRM-2022-008-M', 'Millones de USD', 'MENSUAL, ANUAL', 'SALDO', 'Desde el COMyF (sep-2014) la RILD pasa a llamarse Reservas Internacionales (RI). La metodología de cálculo cambió el 1-ene-2021 (incluye oro monetario) y el 23-feb-2022. La posición con ALADI se publica hasta 2020 y la posición SUCRE de 2013 a 2020.');
INSERT INTO banco_central.dim_cuadro VALUES (2, 'RESERVA_MONETARIA_HISTORICA', 'Reserva Monetaria Internacional (RMI), 1927-1999', 'reservas', 'ReservasInternacionales.xlsx; RI.xlsx', 'Anual 1927-1999; RMI y RILD (columna RMI)', 'Definición de RMI cambiante: 1927, 1946, 1948, 1970 y 1976 (notas de la fuente)', 'Millones de USD', 'ANUAL, MENSUAL', 'SALDO', 'RMI neta = activos − pasivos internacionales. Anual 1927-1999 y mensual 1990-01 a 1999-12 (RI.xlsx). La RILD 2000-2014 de RI.xlsx no se carga: repite el total de RESERVAS_INTERNACIONALES. Antes de 2000 los valores quedan en staging hasta que ref.dim_fecha cubra esas fechas (regla BCE_F1).');
INSERT INTO banco_central.dim_cuadro VALUES (3, 'OFERTA_MONETARIA', 'Oferta monetaria (M1) y liquidez total (M2)', 'reporte_monetario', 'BMS_DDMMAAAA.xlsx', 'IMS1.1', 'Estadísticas monetarias y financieras del BCE', 'Millones de USD', 'MENSUAL', 'SALDO', 'Fin de periodo. M1 = especies monetarias + moneda fraccionaria + dinero electrónico + depósitos a la vista; M2 = M1 + cuasidinero; base monetaria = especies + fraccionaria + dinero electrónico + reservas bancarias + caja BCE + caja OSD. Los multiplicadores M1/BM y M2/BM no se cargan (derivados). Desde 2010-01.');
INSERT INTO banco_central.dim_cuadro VALUES (4, 'PANORAMA_BCE', 'Panorama del Banco Central del Ecuador', 'reporte_monetario', 'BMS_DDMMAAAA.xlsx', 'IMS3', 'Estadísticas monetarias y financieras del BCE', 'Millones de USD', 'MENSUAL', 'SALDO', 'Activos externos netos (I), activos internos netos (II) y pasivos monetarios y otras obligaciones del BCE (III). Cambios de presentación en ene-2009, ene-2014 y ago-2021 (notas de la fuente). Desde 2006-01; las columnas semanales no se cargan.');
INSERT INTO banco_central.dim_cuadro VALUES (5, 'PANORAMA_MONETARIO', 'Panorama monetario', 'reporte_monetario', 'BMS_DDMMAAAA.xlsx', 'IMS8', 'Estadísticas monetarias y financieras del BCE', 'Millones de USD', 'MENSUAL', 'SALDO', 'Consolida el BCE con las otras sociedades de depósito (excluye la banca pública según nota de la fuente). Reclasificación de sector en dic-2019. Desde 2006-01; las columnas semanales no se cargan.');
INSERT INTO banco_central.dim_cuadro VALUES (6, 'PANORAMA_FINANCIERO', 'Panorama financiero', 'reporte_monetario', 'BMS_DDMMAAAA.xlsx', 'IMS10', 'Estadísticas monetarias y financieras del BCE', 'Millones de USD', 'MENSUAL', 'SALDO', 'Consolida el panorama monetario con las otras sociedades financieras. Reclasificación de sector en dic-2019. Desde 2006-01; las columnas semanales no se cargan.');
INSERT INTO banco_central.dim_cuadro VALUES (7, 'BDP_NORMALIZADA', 'Balanza de pagos normalizada', 'balanza_pagos', 'boletin<NN>/1_BP_Normalizada.xlsx', 'BdP Anual-Trimestral', 'MBP6 (FMI)', 'Millones de USD', 'TRIMESTRAL, ANUAL', 'FLUJO', 'Cuenta corriente, cuenta de capital, préstamo neto, cuenta financiera y errores y omisiones. Códigos: CC (cuenta corriente), B y S (bloques de bienes y de servicios), CK (capital), PN (préstamo neto), CF (financiera; A activos, P pasivos, RES reservas), EO. Sectores institucionales como sufijo: BC, SCD, GG, OS. Desde 2016; cada boletín revisa trimestres anteriores.');
INSERT INTO banco_central.dim_cuadro VALUES (8, 'PII', 'Posición de inversión internacional', 'balanza_pagos', 'boletin<NN>/3_Posicion_Inversion_internacional.xlsx', 'PII', 'MBP6 (FMI)', 'Millones de USD', 'TRIMESTRAL, ANUAL', 'SALDO', 'Saldos a fin de periodo. PIIN = inversión directa (ID) + cartera (CAR) + otra inversión (OI) + activos de reserva (RES); cada categoría = activos (A) − pasivos (P). Los bonos de la deuda externa se valoran a precio nominal (nota de la fuente). Desde 2016.');
INSERT INTO banco_central.dim_cuadro VALUES (9, 'BIENES', 'Exportaciones e importaciones de bienes', 'balanza_pagos', 'boletin<NN>/4_Bienes.xlsx', 'Bienes-Anual-Trimestral', 'MBP6 (FMI)', 'Millones de USD', 'TRIMESTRAL, ANUAL', 'FLUJO', 'Exportaciones por producto (petroleras y no petroleras) e importaciones por uso o destino económico (CUODE), según la SENAE, más los ajustes de balanza de pagos. Las importaciones y los bienes de consumo no se explican completos con los componentes publicados (cuadra_con_hijos = false). Desde 2016.');
INSERT INTO banco_central.dim_cuadro VALUES (10, 'DEUDA_EXTERNA_TOTAL', 'Deuda externa total', 'deuda_externa', 'DeudaExternaTotalMensual.xlsx', 'Deuda Externa Total', NULL, 'Millones de USD', 'MENSUAL', 'SALDO', 'Saldo a fin de mes de la deuda externa pública (PUB), privada (PRIV) y total (TOTAL). PUB incluye los atrasos de intereses: es igual a p (saldo final más atrasos) de DEUDA_EXTERNA_PUBLICA. Las columnas de % del PIB y de variación no se cargan (derivadas). Desde 2008-01.');
INSERT INTO banco_central.dim_cuadro VALUES (11, 'DEUDA_EXTERNA_PUBLICA', 'Movimiento de la deuda externa pública', 'deuda_externa', 'DeudaExternaPublica.xlsx', 'Deuda Externa Pública', NULL, 'Millones de USD', 'MENSUAL, ANUAL', 'SALDO', 'Códigos = letras de fórmula de la fuente: n (saldo final) = a (saldo inicial del año) + f (desembolsos) − i (amortizaciones) + m (ajustes); p = n + o (atrasos de intereses). Desembolsos, amortizaciones, intereses y ajustes van ACUMULADOS EN EL AÑO: en el dato mensual, de enero a ese mes; en el anual, el año completo (por eso el anual es igual a diciembre). Anual desde 1996 (1996-1999 solo en staging, BC6) y mensual desde 2000-01.');
INSERT INTO banco_central.dim_cuadro VALUES (12, 'SERVICIOS', 'Balanza de servicios', 'balanza_pagos', 'boletin<NN>/5_Servicios.xlsx', 'Servicios-Anual-Trimestral', 'MBP6 (FMI)', 'Millones de USD', 'TRIMESTRAL, ANUAL', 'FLUJO', 'Doce categorías del MBP6 (transportes, viajes, financieros…) con su detalle. Cada concepto en tres rubros: saldo (código), crédito (.CR) y débito (.DB); saldo = crédito − débito (regla BDP_S1). La fila de transportes difiere de la suma de sus modos en hasta 1,5 musd y el total de servicios cuadra con los modos: ni transportes ni el total se marcan como suma de sus componentes. Desde 2016.');
INSERT INTO banco_central.dim_cuadro VALUES (13, 'INGRESO_PRIMARIO', 'Ingreso primario', 'balanza_pagos', 'boletin<NN>/6_Ingreso_primario.xlsx', 'IP-Anual-Trimestral', 'MBP6 (FMI)', 'Millones de USD', 'TRIMESTRAL, ANUAL', 'FLUJO', 'Remuneración de empleados y renta de la inversión (directa, de cartera, otra inversión, activos de reserva). Saldo (código), crédito (.CR) y débito (.DB). Los intereses de otra inversión excluyen los bonos (nota de la fuente). Desde 2016.');
INSERT INTO banco_central.dim_cuadro VALUES (14, 'INGRESO_SECUNDARIO', 'Ingreso secundario', 'balanza_pagos', 'boletin<NN>/7_Ingreso_secundario.xlsx', 'IS-Anual-Trimestral', 'MBP6 (FMI)', 'Millones de USD', 'TRIMESTRAL, ANUAL', 'FLUJO', 'Transferencias corrientes del gobierno general y de sociedades, hogares e ISFLSH, por crédito (.CR) y débito (.DB). Las remesas de trabajadores son "de las cuales" de las transferencias personales: estas no se marcan como su suma. Desde 2016.');
INSERT INTO banco_central.dim_cuadro VALUES (15, 'FINANCIAMIENTO_EXCEPCIONAL', 'Financiamiento excepcional', 'balanza_pagos', 'boletin<NN>/2_Financiamiento_Excepcional.xlsx', 'Finanexcep Anual-Trimestral', 'MBP6 (FMI)', 'Millones de USD', 'TRIMESTRAL, ANUAL', 'FLUJO', 'Partidas de memorando de la BdP: condonación de deudas, refinanciamiento, giros sobre préstamos de apoyo a la balanza de pagos y atrasos (acumulación, cancelación, refinanciamiento, condonación). En 2020 el anual reparte distinto que los trimestres entre amortizaciones e intereses (regla BCE_T2). Desde 2016.');
INSERT INTO banco_central.dim_cuadro VALUES (16, 'DEUDA_EXTERNA_PRIVADA', 'Movimiento de la deuda externa privada', 'deuda_externa', 'DeudaExternaPrivada.xlsx', 'Deuda Externa Privada', NULL, 'Millones de USD', 'MENSUAL, ANUAL', 'SALDO', 'Códigos = letras de fórmula de la fuente: m (saldo final) = a (saldo inicial del año) + d (desembolsos) − h (amortizaciones) + l (ajustes); k = intereses. Amortizaciones e intereses incluyen montos "no registrados". Desembolsos, amortizaciones, intereses y ajustes van ACUMULADOS EN EL AÑO (BC11): el anual es igual a diciembre. Anual desde 2007 y mensual desde 2008-01.');


--
-- Data for Name: dim_indice_externo; Type: TABLE DATA; Schema: banco_central; Owner: -
--

INSERT INTO banco_central.dim_indice_externo VALUES (1, 'ITCER_EFECTIVO', 'Índice de tipo de cambio efectivo real', '2018 = 100', 'tipo_cambio_real', 'IndicesTipoCambioReal-2018_100.xlsx, hoja Base 2018=100', 'Frente a una canasta de socios comerciales. Sube = depreciación real (el Ecuador gana competitividad). País reportado TODOS.');
INSERT INTO banco_central.dim_indice_externo VALUES (2, 'ITCER_BILATERAL', 'Índice de tipo de cambio real bilateral', '2018 = 100', 'tipo_cambio_real', 'IndicesTipoCambioReal-2018_100.xlsx, hoja Base 2018=100', 'Frente a cada socio (16 países). Sube = depreciación real frente a ese socio.');
INSERT INTO banco_central.dim_indice_externo VALUES (3, 'IPX', 'Índice general de precios de exportación', 'Enero - diciembre 2024 = 100', 'precios_comercio_exterior', 'sh_indices_precios_ce_ti.xlsx, hoja IPX', 'País reportado TODOS.');
INSERT INTO banco_central.dim_indice_externo VALUES (4, 'IPM', 'Índice general de precios de importación', 'Enero - diciembre 2024 = 100', 'precios_comercio_exterior', 'sh_indices_precios_ce_ti.xlsx, hoja IPM', 'País reportado TODOS.');
INSERT INTO banco_central.dim_indice_externo VALUES (5, 'ITI', 'Índice de términos de intercambio', 'Enero - diciembre 2024 = 100', 'precios_comercio_exterior', 'sh_indices_precios_ce_ti.xlsx, hoja ITI', 'ITI = IPX / IPM × 100 (regla ITI_C1). Sube = las exportaciones compran más importaciones. País reportado TODOS.');


--
-- Data for Name: dim_instrumento_deuda; Type: TABLE DATA; Schema: banco_central; Owner: -
--



--
-- Data for Name: dim_moneda; Type: TABLE DATA; Schema: banco_central; Owner: -
--



--
-- Data for Name: dim_pais_reportado; Type: TABLE DATA; Schema: banco_central; Owner: -
--



--
-- Data for Name: dim_rama_bce; Type: TABLE DATA; Schema: banco_central; Owner: -
--



--
-- Data for Name: dim_rubro; Type: TABLE DATA; Schema: banco_central; Owner: -
--



--
-- Data for Name: fact_comercio_pais; Type: TABLE DATA; Schema: banco_central; Owner: -
--



--
-- Data for Name: fact_cuadro_periodo; Type: TABLE DATA; Schema: banco_central; Owner: -
--



--
-- Data for Name: fact_deuda_instrumento; Type: TABLE DATA; Schema: banco_central; Owner: -
--



--
-- Data for Name: fact_divisas_negociadas; Type: TABLE DATA; Schema: banco_central; Owner: -
--



--
-- Data for Name: fact_indice_externo; Type: TABLE DATA; Schema: banco_central; Owner: -
--



--
-- Data for Name: fact_inversion_directa_pais; Type: TABLE DATA; Schema: banco_central; Owner: -
--



--
-- Data for Name: fact_inversion_directa_rama; Type: TABLE DATA; Schema: banco_central; Owner: -
--



--
-- Data for Name: puente_rama_bce_ciiu; Type: TABLE DATA; Schema: banco_central; Owner: -
--

INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Agricultura, silvicultura, caza y pesca', 'AGRICULTURA SILVICULTURA CAZA Y PESCA', 'A', 'EXACTA', 'Sección A (agricultura, ganadería, silvicultura y pesca)');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Explotación de minas y canteras', 'EXPLOTACION DE MINAS Y CANTERAS', 'B', 'EXACTA', 'Sección B');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Industria manufacturera', 'INDUSTRIA MANUFACTURERA', 'C', 'EXACTA', 'Sección C');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Electricidad, gas y agua', 'ELECTRICIDAD GAS Y AGUA', 'D', 'EXACTA', 'La sección D cubre electricidad y gas');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Electricidad, gas y agua', 'ELECTRICIDAD GAS Y AGUA', 'E', 'APROXIMADA', 'La sección E incluye el suministro de agua, pero también alcantarillado, desechos y descontaminación');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Construcción', 'CONSTRUCCION', 'F', 'EXACTA', 'Sección F');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Comercio', 'COMERCIO', 'G', 'EXACTA', 'Sección G (comercio al por mayor y al por menor; reparación de vehículos)');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Transporte, almacenamiento y comunicaciones', 'TRANSPORTE ALMACENAMIENTO Y COMUNICACIONES', 'H', 'EXACTA', 'La sección H cubre transporte y almacenamiento');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Transporte, almacenamiento y comunicaciones', 'TRANSPORTE ALMACENAMIENTO Y COMUNICACIONES', 'J', 'APROXIMADA', 'La sección J incluye las telecomunicaciones (división 61), pero también edición, audiovisual e informática');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Servicios prestados a las empresas', 'SERVICIOS PRESTADOS A LAS EMPRESAS', 'K', 'APROXIMADA', 'Actividades financieras y de seguros: el BCE las incluye en esta rama (nota 2 de ID_Rama.xlsx)');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Servicios prestados a las empresas', 'SERVICIOS PRESTADOS A LAS EMPRESAS', 'M', 'APROXIMADA', 'Actividades profesionales, científicas y técnicas: parte de los servicios a empresas');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Servicios prestados a las empresas', 'SERVICIOS PRESTADOS A LAS EMPRESAS', 'N', 'APROXIMADA', 'Actividades de servicios administrativos y de apoyo: parte de los servicios a empresas');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Servicios comunales, sociales y personales', 'SERVICIOS COMUNALES SOCIALES Y PERSONALES', 'O', 'APROXIMADA', 'Administración pública y defensa (en la CIIU rev. 2, gran división 9: servicios comunales, sociales y personales)');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Servicios comunales, sociales y personales', 'SERVICIOS COMUNALES SOCIALES Y PERSONALES', 'P', 'APROXIMADA', 'Enseñanza (en la CIIU rev. 2, gran división 9: servicios comunales, sociales y personales)');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Servicios comunales, sociales y personales', 'SERVICIOS COMUNALES SOCIALES Y PERSONALES', 'Q', 'APROXIMADA', 'Salud y asistencia social (en la CIIU rev. 2, gran división 9: servicios comunales, sociales y personales)');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Servicios comunales, sociales y personales', 'SERVICIOS COMUNALES SOCIALES Y PERSONALES', 'R', 'APROXIMADA', 'Artes, entretenimiento y recreación (en la CIIU rev. 2, gran división 9: servicios comunales, sociales y personales)');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Servicios comunales, sociales y personales', 'SERVICIOS COMUNALES SOCIALES Y PERSONALES', 'S', 'APROXIMADA', 'Otras actividades de servicios (en la CIIU rev. 2, gran división 9: servicios comunales, sociales y personales)');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Servicios comunales, sociales y personales', 'SERVICIOS COMUNALES SOCIALES Y PERSONALES', 'T', 'APROXIMADA', 'Hogares como empleadores (en la CIIU rev. 2, gran división 9: servicios comunales, sociales y personales)');
INSERT INTO banco_central.puente_rama_bce_ciiu VALUES ('Servicios comunales, sociales y personales', 'SERVICIOS COMUNALES SOCIALES Y PERSONALES', 'U', 'APROXIMADA', 'Organizaciones extraterritoriales (en la CIIU rev. 2, gran división 9: servicios comunales, sociales y personales)');


--
-- Data for Name: calidad_resultado; Type: TABLE DATA; Schema: meta_banco_central; Owner: -
--



--
-- Data for Name: corrida; Type: TABLE DATA; Schema: meta_banco_central; Owner: -
--



--
-- Data for Name: regla_calidad; Type: TABLE DATA; Schema: meta_banco_central; Owner: -
--

INSERT INTO meta_banco_central.regla_calidad VALUES ('BCE_T1', 'Saldos: el valor anual es igual al de diciembre (o al IV trimestre), ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT c.codigo_cuadro, r.codigo_rubro, a.fecha_id, a.valor_musd AS anual, s.valor_musd AS cierre, s.periodicidad
    FROM banco_central.fact_cuadro_periodo a
    JOIN banco_central.dim_rubro r ON r.rubro_id = a.rubro_id
    JOIN banco_central.dim_cuadro c ON c.cuadro_id = r.cuadro_id AND c.naturaleza = ''SALDO''
    JOIN banco_central.fact_cuadro_periodo s
      ON s.rubro_id = a.rubro_id AND s.fecha_id = a.fecha_id AND s.periodicidad IN (''MENSUAL'', ''TRIMESTRAL'')
    WHERE a.periodicidad = ''ANUAL'' AND abs(a.valor_musd - s.valor_musd) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('BCE_T2', 'Flujos: los cuatro trimestres suman el anual, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT c.codigo_cuadro, r.codigo_rubro, a.fecha_id, a.valor_musd AS anual, sum(t.valor_musd) AS trimestres
    FROM banco_central.fact_cuadro_periodo a
    JOIN banco_central.dim_rubro r ON r.rubro_id = a.rubro_id
    JOIN banco_central.dim_cuadro c ON c.cuadro_id = r.cuadro_id AND c.naturaleza = ''FLUJO''
    JOIN banco_central.fact_cuadro_periodo t
      ON t.rubro_id = a.rubro_id AND t.periodicidad = ''TRIMESTRAL'' AND t.fecha_id / 10000 = a.fecha_id / 10000
    WHERE a.periodicidad = ''ANUAL''
    GROUP BY c.codigo_cuadro, r.codigo_rubro, a.fecha_id, a.valor_musd
    HAVING count(*) = 4 AND abs(a.valor_musd - sum(t.valor_musd)) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('BCE_F1', 'Valores en staging sin fecha en ref.dim_fecha (no llegan a consumo hasta que empresas-ecuador extienda ref.dim_fecha)', 'staging_banco_central.cuadro_valor', 'WARN', 'SELECT s.codigo_cuadro, s.periodicidad, min(s.fecha) AS desde, max(s.fecha) AS hasta, count(*) AS valores
    FROM staging_banco_central.cuadro_valor s
    LEFT JOIN ref.dim_fecha d ON d.fecha = s.fecha
    WHERE d.fecha_id IS NULL
    GROUP BY s.codigo_cuadro, s.periodicidad', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('BCE_F2', 'Todo valor de staging con fecha válida llegó a fact_cuadro_periodo', 'banco_central.fact_cuadro_periodo', 'ERROR', 'SELECT s.codigo_cuadro, s.codigo_rubro, s.fecha, s.periodicidad
    FROM staging_banco_central.cuadro_valor s
    JOIN ref.dim_fecha d ON d.fecha = s.fecha
    JOIN banco_central.dim_cuadro c ON c.codigo_cuadro = s.codigo_cuadro
    LEFT JOIN banco_central.dim_rubro r ON r.cuadro_id = c.cuadro_id AND r.codigo_rubro = s.codigo_rubro
    LEFT JOIN banco_central.fact_cuadro_periodo f
      ON f.rubro_id = r.rubro_id AND f.fecha_id = d.fecha_id AND f.periodicidad = s.periodicidad
    WHERE f.rubro_id IS NULL', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('BCE_F3', 'Todo cuadro de staging está registrado en dim_cuadro', 'banco_central.dim_cuadro', 'ERROR', 'SELECT DISTINCT s.codigo_cuadro FROM staging_banco_central.cuadro_rubro s
    LEFT JOIN banco_central.dim_cuadro c USING (codigo_cuadro) WHERE c.cuadro_id IS NULL', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('RES_F1', 'Frescura: el último mes de reservas tiene menos de 75 días', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT max(d.fecha) AS ultimo_mes
    FROM banco_central.fact_cuadro_periodo f
    JOIN banco_central.dim_rubro r USING (rubro_id)
    JOIN banco_central.dim_cuadro c USING (cuadro_id)
    JOIN ref.dim_fecha d USING (fecha_id)
    WHERE c.codigo_cuadro = ''RESERVAS_INTERNACIONALES'' AND f.periodicidad = ''MENSUAL''
    HAVING max(d.fecha) < current_date - 75', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('RES_K1', 'Cada mes publicado tiene el total RI', 'banco_central.fact_cuadro_periodo', 'ERROR', 'SELECT DISTINCT f.fecha_id
    FROM banco_central.fact_cuadro_periodo f
    JOIN banco_central.dim_rubro r USING (rubro_id)
    JOIN banco_central.dim_cuadro c USING (cuadro_id)
    WHERE c.codigo_cuadro = ''RESERVAS_INTERNACIONALES'' AND f.periodicidad = ''MENSUAL''
    EXCEPT
    SELECT f.fecha_id
    FROM banco_central.fact_cuadro_periodo f
    JOIN banco_central.dim_rubro r USING (rubro_id)
    JOIN banco_central.dim_cuadro c USING (cuadro_id)
    WHERE c.codigo_cuadro = ''RESERVAS_INTERNACIONALES'' AND f.periodicidad = ''MENSUAL''
      AND r.codigo_rubro = ''RI''', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('BCE_J1', 'En cada periodo, los componentes (con su signo) suman al rubro padre, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT c.codigo_cuadro, p.codigo_rubro, f.fecha_id, f.periodicidad, f.valor_musd AS padre,
           sum(h.signo * fh.valor_musd) AS suma_componentes
    FROM banco_central.fact_cuadro_periodo f
    JOIN banco_central.dim_rubro p ON p.rubro_id = f.rubro_id AND p.cuadra_con_hijos
    JOIN banco_central.dim_cuadro c ON c.cuadro_id = p.cuadro_id
    JOIN banco_central.dim_rubro h ON h.rubro_padre_id = p.rubro_id
    JOIN banco_central.fact_cuadro_periodo fh
      ON fh.rubro_id = h.rubro_id AND fh.fecha_id = f.fecha_id AND fh.periodicidad = f.periodicidad
    GROUP BY c.codigo_cuadro, p.codigo_rubro, f.fecha_id, f.periodicidad, f.valor_musd
    HAVING abs(f.valor_musd - sum(h.signo * fh.valor_musd)) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('RI_C1', 'Las reservas del panorama del BCE a fin de mes coinciden con el total de RESERVAS_INTERNACIONALES, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT p.fecha_id, p.valor_musd AS panorama_bce, r.valor_musd AS reservas
    FROM banco_central.vw_cuadro_valor p
    JOIN banco_central.vw_cuadro_valor r
      ON r.fecha_id = p.fecha_id AND r.codigo_cuadro = ''RESERVAS_INTERNACIONALES''
     AND r.codigo_rubro = ''RI'' AND r.periodicidad = ''MENSUAL''
    WHERE p.codigo_cuadro = ''PANORAMA_BCE'' AND p.codigo_rubro = ''a'' AND p.periodicidad = ''MENSUAL''
      AND abs(p.valor_musd - r.valor_musd) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('RM_F1', 'Frescura: el último mes del reporte monetario tiene menos de 75 días', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT max(fecha) AS ultimo_mes FROM banco_central.vw_cuadro_valor
    WHERE codigo_cuadro = ''OFERTA_MONETARIA'' AND periodicidad = ''MENSUAL''
    HAVING max(fecha) < current_date - 75', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('RM_K1', 'Cada mes de los panoramas tiene sus tres grandes rubros (I, II, III)', 'banco_central.fact_cuadro_periodo', 'ERROR', 'SELECT codigo_cuadro, fecha_id, count(*) AS rubros
    FROM banco_central.vw_cuadro_valor
    WHERE codigo_cuadro LIKE ''PANORAMA%'' AND codigo_rubro IN (''I'', ''II'', ''III'') AND periodicidad = ''MENSUAL''
    GROUP BY codigo_cuadro, fecha_id HAVING count(*) < 3', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('RM_I1', 'Panoramas: I + II = III en cada mes, ±1 musd', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT codigo_cuadro, fecha_id, i, ii, iii, i + ii - iii AS diferencia FROM (
      SELECT codigo_cuadro, fecha_id,
             max(valor_musd) FILTER (WHERE codigo_rubro = ''I'')   AS i,
             max(valor_musd) FILTER (WHERE codigo_rubro = ''II'')  AS ii,
             max(valor_musd) FILTER (WHERE codigo_rubro = ''III'') AS iii
      FROM banco_central.vw_cuadro_valor
      WHERE codigo_cuadro LIKE ''PANORAMA%'' AND periodicidad = ''MENSUAL''
      GROUP BY codigo_cuadro, fecha_id) x
    WHERE abs(i + ii - iii) > 1', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('BDP_K1', 'Cada periodo de la BdP normalizada tiene cuenta corriente, de capital, financiera y errores y omisiones', 'banco_central.fact_cuadro_periodo', 'ERROR', 'SELECT fecha_id, periodicidad, count(*) AS cuentas
    FROM banco_central.vw_cuadro_valor
    WHERE codigo_cuadro = ''BDP_NORMALIZADA'' AND codigo_rubro IN (''CC'', ''CK'', ''CF'', ''EO'')
    GROUP BY fecha_id, periodicidad
    HAVING count(*) < 4', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('BDP_I1', 'BdP: cuenta corriente + cuenta de capital − cuenta financiera + errores y omisiones = 0, ±1 musd', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT fecha_id, periodicidad, cc + ck - cf + eo AS diferencia FROM (
      SELECT fecha_id, periodicidad,
             max(valor_musd) FILTER (WHERE codigo_rubro = ''CC'') AS cc,
             max(valor_musd) FILTER (WHERE codigo_rubro = ''CK'') AS ck,
             max(valor_musd) FILTER (WHERE codigo_rubro = ''CF'') AS cf,
             max(valor_musd) FILTER (WHERE codigo_rubro = ''EO'') AS eo
      FROM banco_central.vw_cuadro_valor
      WHERE codigo_cuadro = ''BDP_NORMALIZADA''
      GROUP BY fecha_id, periodicidad) x
    WHERE abs(cc + ck - cf + eo) > 1', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('BDP_I2', 'BdP: bienes + servicios = bienes y servicios, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT fecha_id, periodicidad, b + s - bys AS diferencia FROM (
      SELECT fecha_id, periodicidad,
             max(valor_musd) FILTER (WHERE codigo_rubro = ''B'')      AS b,
             max(valor_musd) FILTER (WHERE codigo_rubro = ''S'')      AS s,
             max(valor_musd) FILTER (WHERE codigo_rubro = ''CC.BYS'') AS bys
      FROM banco_central.vw_cuadro_valor
      WHERE codigo_cuadro = ''BDP_NORMALIZADA''
      GROUP BY fecha_id, periodicidad) x
    WHERE abs(b + s - bys) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('BDP_C1', 'Exportaciones, importaciones y saldo del cuadro de bienes coinciden con los de la BdP normalizada, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT b.codigo_rubro, b.fecha_id, b.periodicidad, b.valor_musd AS bienes, n.valor_musd AS bdp
    FROM banco_central.vw_cuadro_valor b
    JOIN banco_central.vw_cuadro_valor n
      ON n.codigo_cuadro = ''BDP_NORMALIZADA'' AND n.fecha_id = b.fecha_id
     AND n.periodicidad = b.periodicidad
     AND n.codigo_rubro = CASE b.codigo_rubro WHEN ''X'' THEN ''B.X'' WHEN ''M'' THEN ''B.M'' ELSE ''B'' END
    WHERE b.codigo_cuadro = ''BIENES'' AND b.codigo_rubro IN (''X'', ''M'', ''SALDO'')
      AND abs(b.valor_musd - n.valor_musd) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('REM_X1', 'Remesas de trabajadores de la BdP (crédito y débito) = suma de los 3 meses del trimestre en hogares.fact_remesas_mes (RECIBIDAS y ENVIADAS), ±0,5 musd. Solo desde 2025-T1 y trimestres completos; solo lectura sobre hogares', 'banco_central.fact_cuadro_periodo', 'WARN', 'WITH h AS (
      SELECT d.anio, d.trimestre, r.tipo_transaccion, sum(r.monto_usd) / 1e6 AS musd
      FROM hogares.fact_remesas_mes r
      JOIN ref.dim_fecha d USING (fecha_id)
      GROUP BY d.anio, d.trimestre, r.tipo_transaccion
      HAVING count(DISTINCT d.mes) = 3)
    SELECT v.fecha_id, v.codigo_rubro, v.valor_musd AS bdp, h.musd AS hogares
    FROM banco_central.vw_cuadro_valor v
    JOIN ref.dim_fecha d USING (fecha_id)
    JOIN h ON h.anio = d.anio AND h.trimestre = d.trimestre
     AND h.tipo_transaccion = CASE v.codigo_rubro WHEN ''CC.IS.CR.SOC.REM'' THEN ''RECIBIDAS'' ELSE ''ENVIADAS'' END
    WHERE v.codigo_cuadro = ''BDP_NORMALIZADA'' AND v.periodicidad = ''TRIMESTRAL''
      AND v.codigo_rubro IN (''CC.IS.CR.SOC.REM'', ''CC.IS.DB.SOC.REM'')
      AND v.fecha >= DATE ''2025-03-31''
      AND abs(v.valor_musd - h.musd) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('BDP_F1', 'Frescura: el último trimestre de la BdP tiene menos de 200 días (el BCE publica con unos 5 meses de rezago)', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT max(fecha) AS ultimo_trimestre FROM banco_central.vw_cuadro_valor
    WHERE codigo_cuadro = ''BDP_NORMALIZADA'' AND periodicidad = ''TRIMESTRAL''
    HAVING max(fecha) < current_date - 200', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('DEU_K1', 'Cada mes de la deuda externa total tiene pública, privada y total, y cada periodo de la deuda pública tiene su saldo final', 'banco_central.fact_cuadro_periodo', 'ERROR', 'SELECT codigo_cuadro, fecha_id, periodicidad, count(*) AS rubros
    FROM banco_central.vw_cuadro_valor
    WHERE (codigo_cuadro = ''DEUDA_EXTERNA_TOTAL'' AND codigo_rubro IN (''PUB'', ''PRIV'', ''TOTAL''))
       OR (codigo_cuadro = ''DEUDA_EXTERNA_PUBLICA'' AND codigo_rubro = ''n'')
    GROUP BY codigo_cuadro, fecha_id, periodicidad
    HAVING count(*) < CASE codigo_cuadro WHEN ''DEUDA_EXTERNA_TOTAL'' THEN 3 ELSE 1 END', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('DEU_I2', 'Deuda pública: el saldo inicial de cada año es el saldo final del año anterior, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT i.fecha_id, i.valor_musd AS saldo_inicial, f.valor_musd AS saldo_final_anterior
    FROM banco_central.vw_cuadro_valor i
    JOIN banco_central.vw_cuadro_valor f
      ON f.codigo_cuadro = i.codigo_cuadro AND f.codigo_rubro = ''n'' AND f.periodicidad = ''ANUAL''
     AND f.fecha = (i.fecha - INTERVAL ''1 year'')::date
    WHERE i.codigo_cuadro = ''DEUDA_EXTERNA_PUBLICA'' AND i.codigo_rubro = ''a'' AND i.periodicidad = ''ANUAL''
      AND abs(i.valor_musd - f.valor_musd) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('DEU_C1', 'La deuda pública de la deuda externa total coincide con el saldo final más atrasos de intereses (p) del movimiento de la deuda pública, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT t.fecha_id, t.valor_musd AS total_publica, p.valor_musd AS movimiento
    FROM banco_central.vw_cuadro_valor t
    JOIN banco_central.vw_cuadro_valor p
      ON p.codigo_cuadro = ''DEUDA_EXTERNA_PUBLICA'' AND p.codigo_rubro = ''p''
     AND p.fecha_id = t.fecha_id AND p.periodicidad = ''MENSUAL''
    WHERE t.codigo_cuadro = ''DEUDA_EXTERNA_TOTAL'' AND t.codigo_rubro = ''PUB'' AND t.periodicidad = ''MENSUAL''
      AND abs(t.valor_musd - p.valor_musd) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('DEU_F1', 'Frescura: el último mes de la deuda externa total tiene menos de 100 días', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT max(fecha) AS ultimo_mes FROM banco_central.vw_cuadro_valor
    WHERE codigo_cuadro = ''DEUDA_EXTERNA_TOTAL'' AND periodicidad = ''MENSUAL''
    HAVING max(fecha) < current_date - 100', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('IDX_F1', 'Valores de índices en staging sin fecha en ref.dim_fecha (anteriores a 2000; no llegan a consumo hasta que empresas-ecuador extienda ref.dim_fecha)', 'staging_banco_central.indice_externo', 'WARN', 'SELECT s.codigo_indice, s.periodicidad, min(s.fecha) AS desde, max(s.fecha) AS hasta, count(*) AS valores
    FROM staging_banco_central.indice_externo s
    LEFT JOIN ref.dim_fecha d ON d.fecha = s.fecha
    WHERE d.fecha_id IS NULL
    GROUP BY s.codigo_indice, s.periodicidad', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('IDX_F2', 'Todo valor de índice en staging con fecha válida llegó a fact_indice_externo', 'banco_central.fact_indice_externo', 'ERROR', 'SELECT s.codigo_indice, s.pais_reportado, s.fecha, s.periodicidad
    FROM staging_banco_central.indice_externo s
    JOIN ref.dim_fecha d ON d.fecha = s.fecha
    LEFT JOIN banco_central.dim_indice_externo i ON i.codigo_indice = s.codigo_indice
    LEFT JOIN banco_central.dim_pais_reportado p ON p.nombre_reportado = s.pais_reportado
    LEFT JOIN banco_central.fact_indice_externo f
      ON f.fecha_id = d.fecha_id AND f.indice_externo_id = i.indice_externo_id
     AND f.pais_reportado_id = p.pais_reportado_id AND f.periodicidad = s.periodicidad
    WHERE f.fecha_id IS NULL', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('ITI_C1', 'Términos de intercambio: ITI = IPX / IPM × 100, ±0,5 puntos', 'banco_central.fact_indice_externo', 'WARN', 'SELECT fecha_id, ipx, ipm, iti, round(ipx / ipm * 100, 2) AS iti_calculado
    FROM banco_central.vw_indices_externos_mes
    WHERE abs(iti - ipx / ipm * 100) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('IDX_K1', 'Cada mes de precios de comercio exterior tiene IPX, IPM e ITI, y cada mes del ITCER tiene el efectivo', 'banco_central.fact_indice_externo', 'ERROR', 'SELECT fecha_id, itcer_efectivo, ipx, ipm, iti
    FROM banco_central.vw_indices_externos_mes
    WHERE (num_nonnulls(ipx, ipm, iti) BETWEEN 1 AND 2)
       OR (itcer_efectivo IS NULL AND fecha_id BETWEEN (SELECT min(fecha_id) FROM banco_central.vw_indices_externos_mes WHERE itcer_efectivo IS NOT NULL)
                                                  AND (SELECT max(fecha_id) FROM banco_central.vw_indices_externos_mes WHERE itcer_efectivo IS NOT NULL))', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('IDX_F3', 'Frescura: el último mes de cada índice externo tiene menos de 100 días', 'banco_central.fact_indice_externo', 'WARN', 'SELECT codigo_indice, max(fecha) AS ultimo_mes FROM banco_central.vw_indice_externo
    WHERE periodicidad = ''MENSUAL''
    GROUP BY codigo_indice
    HAVING max(fecha) < current_date - 100', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('GEO_P1', 'Todo país reportado (tipo PAIS) está resuelto contra ref.dim_pais; si no, pedir el alias a empresas-ecuador', 'banco_central.dim_pais_reportado', 'WARN', 'SELECT nombre_reportado, nombre_norm, estado_resolucion
    FROM banco_central.dim_pais_reportado
    WHERE tipo = ''PAIS'' AND estado_resolucion <> ''RESUELTA''', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('IED_K1', 'Cada periodo de la inversión directa tiene el TOTAL por rama y por país', 'banco_central.fact_inversion_directa_pais', 'ERROR', 'SELECT coalesce(r.fecha_id, p.fecha_id) AS fecha_id, coalesce(r.periodicidad, p.periodicidad) AS periodicidad
    FROM (SELECT f.fecha_id, f.periodicidad FROM banco_central.fact_inversion_directa_rama f
          JOIN banco_central.dim_rama_bce d USING (rama_bce_id) WHERE d.rama_bce = ''TOTAL'') r
    FULL JOIN (SELECT f.fecha_id, f.periodicidad FROM banco_central.fact_inversion_directa_pais f
               JOIN banco_central.dim_pais_reportado d USING (pais_reportado_id) WHERE d.nombre_reportado = ''TOTAL'') p
      USING (fecha_id, periodicidad)
    WHERE r.fecha_id IS NULL OR p.fecha_id IS NULL', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('IED_J1', 'Inversión directa: cada agrupación (región, TOTAL) es la suma de sus miembros, y el TOTAL por rama la de las 9 ramas, ±0,5 musd', 'banco_central.fact_inversion_directa_pais', 'WARN', 'SELECT ''PAIS'' AS cuadro, g.fecha_id, g.periodicidad, a.nombre_reportado AS agrupacion, g.flujo_neto_musd AS valor, sum(m.flujo_neto_musd) AS suma
    FROM banco_central.fact_inversion_directa_pais g
    JOIN banco_central.dim_pais_reportado a ON a.pais_reportado_id = g.pais_reportado_id
    JOIN banco_central.fact_inversion_directa_pais m
      ON m.agrupacion_id = g.pais_reportado_id AND m.pais_reportado_id <> g.pais_reportado_id
     AND m.fecha_id = g.fecha_id AND m.periodicidad = g.periodicidad
    GROUP BY g.fecha_id, g.periodicidad, a.nombre_reportado, g.flujo_neto_musd
    HAVING abs(g.flujo_neto_musd - sum(m.flujo_neto_musd)) > 0.5
    UNION ALL
    SELECT ''RAMA'', t.fecha_id, t.periodicidad, ''TOTAL'', t.flujo_neto_musd, sum(f.flujo_neto_musd)
    FROM banco_central.fact_inversion_directa_rama t
    JOIN banco_central.dim_rama_bce dt ON dt.rama_bce_id = t.rama_bce_id AND dt.tipo = ''AGREGADO''
    JOIN banco_central.fact_inversion_directa_rama f ON f.fecha_id = t.fecha_id AND f.periodicidad = t.periodicidad
    JOIN banco_central.dim_rama_bce df ON df.rama_bce_id = f.rama_bce_id AND df.tipo = ''RAMA''
    GROUP BY t.fecha_id, t.periodicidad, t.flujo_neto_musd
    HAVING abs(t.flujo_neto_musd - sum(f.flujo_neto_musd)) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('IED_T2', 'Inversión directa: los cuatro trimestres suman el año, ±0,5 musd', 'banco_central.fact_inversion_directa_pais', 'WARN', 'SELECT ''PAIS'' AS cuadro, a.pais_reportado_id AS id, a.fecha_id, a.flujo_neto_musd AS anual, sum(t.flujo_neto_musd) AS trimestres
    FROM banco_central.fact_inversion_directa_pais a
    JOIN ref.dim_fecha da ON da.fecha_id = a.fecha_id
    JOIN banco_central.fact_inversion_directa_pais t ON t.pais_reportado_id = a.pais_reportado_id AND t.periodicidad = ''TRIMESTRAL''
    JOIN ref.dim_fecha dt ON dt.fecha_id = t.fecha_id AND dt.anio = da.anio
    WHERE a.periodicidad = ''ANUAL''
    GROUP BY a.pais_reportado_id, a.fecha_id, a.flujo_neto_musd
    HAVING count(*) = 4 AND abs(a.flujo_neto_musd - sum(t.flujo_neto_musd)) > 0.5
    UNION ALL
    SELECT ''RAMA'', a.rama_bce_id, a.fecha_id, a.flujo_neto_musd, sum(t.flujo_neto_musd)
    FROM banco_central.fact_inversion_directa_rama a
    JOIN ref.dim_fecha da ON da.fecha_id = a.fecha_id
    JOIN banco_central.fact_inversion_directa_rama t ON t.rama_bce_id = a.rama_bce_id AND t.periodicidad = ''TRIMESTRAL''
    JOIN ref.dim_fecha dt ON dt.fecha_id = t.fecha_id AND dt.anio = da.anio
    WHERE a.periodicidad = ''ANUAL''
    GROUP BY a.rama_bce_id, a.fecha_id, a.flujo_neto_musd
    HAVING count(*) = 4 AND abs(a.flujo_neto_musd - sum(t.flujo_neto_musd)) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('IED_C1', 'El TOTAL de inversión directa por rama, el TOTAL por país y la inversión directa (pasivos) de la BdP normalizada coinciden, ±0,5 musd', 'banco_central.fact_inversion_directa_pais', 'WARN', 'SELECT p.fecha_id, p.periodicidad, p.flujo_neto_musd AS total_pais, r.flujo_neto_musd AS total_rama, b.valor_musd AS bdp
    FROM banco_central.fact_inversion_directa_pais p
    JOIN banco_central.dim_pais_reportado dp ON dp.pais_reportado_id = p.pais_reportado_id AND dp.nombre_reportado = ''TOTAL''
    JOIN banco_central.fact_inversion_directa_rama r ON r.fecha_id = p.fecha_id AND r.periodicidad = p.periodicidad
    JOIN banco_central.dim_rama_bce dr ON dr.rama_bce_id = r.rama_bce_id AND dr.tipo = ''AGREGADO''
    LEFT JOIN banco_central.vw_cuadro_valor b
      ON b.codigo_cuadro = ''BDP_NORMALIZADA'' AND b.codigo_rubro = ''CF.P.ID''
     AND b.fecha_id = p.fecha_id AND b.periodicidad = p.periodicidad
    WHERE abs(p.flujo_neto_musd - r.flujo_neto_musd) > 0.5
       OR abs(p.flujo_neto_musd - b.valor_musd) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('IED_F1', 'Frescura: el último trimestre de inversión directa tiene menos de 200 días', 'banco_central.fact_inversion_directa_pais', 'WARN', 'SELECT max(d.fecha) AS ultimo_trimestre
    FROM banco_central.fact_inversion_directa_pais f JOIN ref.dim_fecha d USING (fecha_id)
    WHERE f.periodicidad = ''TRIMESTRAL''
    HAVING max(d.fecha) < current_date - 200', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('BDP_S1', 'Detalle de la BdP (servicios, ingreso primario y secundario): saldo = crédito − débito en cada concepto, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT s.codigo_cuadro, s.codigo_rubro, s.fecha_id, s.periodicidad, s.valor_musd AS saldo,
           cr.valor_musd - db.valor_musd AS credito_menos_debito
    FROM banco_central.vw_cuadro_valor s
    JOIN banco_central.vw_cuadro_valor cr
      ON cr.codigo_cuadro = s.codigo_cuadro AND cr.codigo_rubro = s.codigo_rubro || ''.CR''
     AND cr.fecha_id = s.fecha_id AND cr.periodicidad = s.periodicidad
    JOIN banco_central.vw_cuadro_valor db
      ON db.codigo_cuadro = s.codigo_cuadro AND db.codigo_rubro = s.codigo_rubro || ''.DB''
     AND db.fecha_id = s.fecha_id AND db.periodicidad = s.periodicidad
    WHERE s.codigo_cuadro IN (''SERVICIOS'', ''INGRESO_PRIMARIO'', ''INGRESO_SECUNDARIO'')
      AND abs(s.valor_musd - (cr.valor_musd - db.valor_musd)) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('IED_R1', 'Toda rama del BCE tiene correspondencia en banco_central.puente_rama_bce_ciiu; si no, agregarla con una migración', 'banco_central.dim_rama_bce', 'WARN', 'SELECT r.rama_bce, r.rama_bce_norm FROM banco_central.dim_rama_bce r
    WHERE r.tipo = ''RAMA''
      AND NOT EXISTS (SELECT 1 FROM banco_central.puente_rama_bce_ciiu p WHERE p.rama_bce_norm = r.rama_bce_norm)', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('BDP_C2', 'Totales de servicios, ingreso primario e ingreso secundario (saldo, crédito y débito) = los de la BdP normalizada, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN', 'WITH m(codigo_cuadro, codigo_rubro, rubro_bdp) AS (VALUES
      (''SERVICIOS'', ''S'', ''S''), (''SERVICIOS'', ''S.CR'', ''S.X''), (''SERVICIOS'', ''S.DB'', ''S.M''),
      (''INGRESO_PRIMARIO'', ''IP'', ''CC.IP''), (''INGRESO_PRIMARIO'', ''IP.CR'', ''CC.IP.CR''), (''INGRESO_PRIMARIO'', ''IP.DB'', ''CC.IP.DB''),
      (''INGRESO_SECUNDARIO'', ''IS'', ''CC.IS''), (''INGRESO_SECUNDARIO'', ''IS.CR'', ''CC.IS.CR''), (''INGRESO_SECUNDARIO'', ''IS.DB'', ''CC.IS.DB''))
    SELECT d.codigo_cuadro, d.codigo_rubro, d.fecha_id, d.periodicidad, d.valor_musd AS detalle, n.valor_musd AS bdp
    FROM m
    JOIN banco_central.vw_cuadro_valor d ON d.codigo_cuadro = m.codigo_cuadro AND d.codigo_rubro = m.codigo_rubro
    JOIN banco_central.vw_cuadro_valor n
      ON n.codigo_cuadro = ''BDP_NORMALIZADA'' AND n.codigo_rubro = m.rubro_bdp
     AND n.fecha_id = d.fecha_id AND n.periodicidad = d.periodicidad
    WHERE abs(d.valor_musd - n.valor_musd) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('DEU_C2', 'La deuda privada de la deuda externa total coincide con el saldo final (m) del movimiento de la deuda privada, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT t.fecha_id, t.valor_musd AS total_privada, p.valor_musd AS movimiento
    FROM banco_central.vw_cuadro_valor t
    JOIN banco_central.vw_cuadro_valor p
      ON p.codigo_cuadro = ''DEUDA_EXTERNA_PRIVADA'' AND p.codigo_rubro = ''m''
     AND p.fecha_id = t.fecha_id AND p.periodicidad = ''MENSUAL''
    WHERE t.codigo_cuadro = ''DEUDA_EXTERNA_TOTAL'' AND t.codigo_rubro = ''PRIV'' AND t.periodicidad = ''MENSUAL''
      AND abs(t.valor_musd - p.valor_musd) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('DEU_I3', 'Deuda privada: el saldo inicial de cada año es el saldo final del año anterior, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN', 'SELECT i.fecha_id, i.valor_musd AS saldo_inicial, f.valor_musd AS saldo_final_anterior
    FROM banco_central.vw_cuadro_valor i
    JOIN banco_central.vw_cuadro_valor f
      ON f.codigo_cuadro = i.codigo_cuadro AND f.codigo_rubro = ''m'' AND f.periodicidad = ''ANUAL''
     AND f.fecha = (i.fecha - INTERVAL ''1 year'')::date
    WHERE i.codigo_cuadro = ''DEUDA_EXTERNA_PRIVADA'' AND i.codigo_rubro = ''a'' AND i.periodicidad = ''ANUAL''
      AND abs(i.valor_musd - f.valor_musd) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('MDE_K1', 'Cada periodo del movimiento de la deuda tiene el total I + II + III con saldo final', 'banco_central.fact_deuda_instrumento', 'ERROR', 'SELECT DISTINCT f.fecha_id, f.periodicidad
    FROM banco_central.fact_deuda_instrumento f
    WHERE NOT EXISTS (SELECT 1 FROM banco_central.vw_deuda_instrumento t
                      WHERE t.fecha_id = f.fecha_id AND t.periodicidad = f.periodicidad
                        AND t.nivel = ''TOTAL'' AND t.concepto = ''SALDO_FINAL'')', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('MDE_J1', 'Movimiento de la deuda: cada subtotal es la suma de sus instrumentos, cada total de sección la de sus subtotales y filas sueltas, y el total la de las secciones, ±0,002 musd', 'banco_central.fact_deuda_instrumento', 'WARN', 'WITH v AS (
      SELECT f.fecha_id, f.periodicidad, i.seccion, i.agrupacion, i.instrumento, i.nivel, f.concepto_deuda_id, f.valor_musd
      FROM banco_central.fact_deuda_instrumento f
      JOIN banco_central.dim_instrumento_deuda i USING (instrumento_deuda_id)),
    subtotales AS (SELECT DISTINCT fecha_id, periodicidad, seccion, instrumento AS grupo FROM v WHERE nivel = ''SUBTOTAL''),
    -- Miembro: a qué fila suma cada fila (subtotal de su sector, total de su sección o total general).
    miembro AS (
      SELECT v.fecha_id, v.periodicidad, v.concepto_deuda_id, v.valor_musd,
             CASE WHEN s.grupo IS NOT NULL THEN ''SUBTOTAL'' ELSE ''TOTAL_SECCION'' END AS nivel_padre,
             CASE WHEN s.grupo IS NOT NULL THEN v.seccion ELSE v.seccion END AS seccion_padre,
             s.grupo AS grupo_padre
      FROM v LEFT JOIN subtotales s
        ON s.fecha_id = v.fecha_id AND s.periodicidad = v.periodicidad AND s.seccion = v.seccion AND s.grupo = v.agrupacion
      WHERE v.nivel = ''INSTRUMENTO''
      UNION ALL
      SELECT fecha_id, periodicidad, concepto_deuda_id, valor_musd, ''TOTAL_SECCION'', seccion, NULL FROM v WHERE nivel = ''SUBTOTAL''
      UNION ALL
      SELECT fecha_id, periodicidad, concepto_deuda_id, valor_musd, ''TOTAL'', NULL, NULL FROM v WHERE nivel = ''TOTAL_SECCION''),
    suma AS (
      SELECT fecha_id, periodicidad, concepto_deuda_id, nivel_padre, seccion_padre, grupo_padre, sum(valor_musd) AS suma
      FROM miembro GROUP BY 1, 2, 3, 4, 5, 6)
    SELECT p.fecha_id, p.periodicidad, p.nivel, p.seccion, p.instrumento, c.concepto, p.valor_musd, s.suma
    FROM v p
    JOIN suma s ON s.fecha_id = p.fecha_id AND s.periodicidad = p.periodicidad
     AND s.concepto_deuda_id = p.concepto_deuda_id AND s.nivel_padre = p.nivel
     AND (p.nivel = ''TOTAL'' OR s.seccion_padre = p.seccion)
     AND (p.nivel <> ''SUBTOTAL'' OR s.grupo_padre = p.instrumento)
    JOIN banco_central.dim_concepto_deuda c ON c.concepto_deuda_id = p.concepto_deuda_id
    WHERE p.nivel IN (''SUBTOTAL'', ''TOTAL_SECCION'', ''TOTAL'')
      AND abs(p.valor_musd - s.suma) > 0.002', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('MDE_T1', 'Movimiento de la deuda: el saldo final de la hoja anual es igual al de la hoja del IV trimestre, por sección, ±0,5 musd', 'banco_central.fact_deuda_instrumento', 'WARN', 'SELECT a.fecha_id, a.seccion, a.instrumento, a.valor_musd AS anual, q.valor_musd AS iv_trimestre
    FROM banco_central.vw_deuda_instrumento a
    JOIN banco_central.vw_deuda_instrumento q
      ON q.fecha_id = a.fecha_id AND q.periodicidad = ''TRIMESTRAL'' AND q.seccion = a.seccion
     AND q.agrupacion = a.agrupacion AND q.instrumento = a.instrumento AND q.concepto = a.concepto
    WHERE a.periodicidad = ''ANUAL'' AND a.concepto = ''SALDO_FINAL'' AND a.nivel IN (''TOTAL_SECCION'', ''TOTAL'')
      AND abs(a.valor_musd - q.valor_musd) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('DIV_K1', 'Cada periodo de divisas negociadas tiene el TOTAL de compras y de ventas', 'banco_central.fact_divisas_negociadas', 'ERROR', 'SELECT fecha_id, periodicidad
    FROM banco_central.vw_divisas_negociadas
    GROUP BY fecha_id, periodicidad
    HAVING count(*) FILTER (WHERE moneda = ''TOTAL'') <> 2', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('DIV_J1', 'Divisas: la suma de las monedas en USD es el TOTAL, ±10 USD', 'banco_central.fact_divisas_negociadas', 'WARN', 'SELECT fecha_id, periodicidad, operacion,
           max(valor_usd) FILTER (WHERE moneda = ''TOTAL'') AS total,
           sum(valor_usd) FILTER (WHERE moneda <> ''TOTAL'') AS suma
    FROM banco_central.vw_divisas_negociadas
    GROUP BY fecha_id, periodicidad, operacion
    HAVING abs(max(valor_usd) FILTER (WHERE moneda = ''TOTAL'') - sum(valor_usd) FILTER (WHERE moneda <> ''TOTAL'')) > 10', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('DIV_T1', 'Divisas: el TOTAL de los tres meses es el del trimestre y el de los cuatro trimestres el del año, ±1.000 USD', 'banco_central.fact_divisas_negociadas', 'WARN', 'WITH t AS (
      SELECT v.fecha_id, v.periodicidad, v.operacion, v.valor_usd, d.anio, d.trimestre
      FROM banco_central.vw_divisas_negociadas v JOIN ref.dim_fecha d USING (fecha_id)
      WHERE v.moneda = ''TOTAL'')
    SELECT q.fecha_id, q.periodicidad, q.operacion, q.valor_usd, sum(s.valor_usd) AS suma, count(*) AS partes
    FROM t q
    JOIN t s ON s.operacion = q.operacion AND s.anio = q.anio
     AND ((q.periodicidad = ''TRIMESTRAL'' AND s.periodicidad = ''MENSUAL'' AND s.trimestre = q.trimestre)
       OR (q.periodicidad = ''ANUAL'' AND s.periodicidad = ''TRIMESTRAL''))
    GROUP BY q.fecha_id, q.periodicidad, q.operacion, q.valor_usd
    HAVING count(*) = CASE q.periodicidad WHEN ''TRIMESTRAL'' THEN 3 ELSE 4 END
       AND abs(q.valor_usd - sum(s.valor_usd)) > 1000', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('DIV_F1', 'Frescura: el último mes de divisas negociadas tiene menos de 100 días', 'banco_central.fact_divisas_negociadas', 'WARN', 'SELECT max(fecha) AS ultimo_mes FROM banco_central.vw_divisas_negociadas
    WHERE periodicidad = ''MENSUAL''
    HAVING max(fecha) < current_date - 100', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('COM_J1', 'Comercio por países: petroleras + no petroleras = total, por corte y flujo, ±0,5 musd', 'banco_central.fact_comercio_pais', 'WARN', 'SELECT fecha_id, flujo,
           sum(fob_acum_musd) FILTER (WHERE grupo = ''TOTAL'') AS total,
           sum(fob_acum_musd) FILTER (WHERE grupo <> ''TOTAL'') AS petroleras_mas_no_petroleras
    FROM banco_central.fact_comercio_pais
    GROUP BY fecha_id, flujo
    HAVING count(DISTINCT grupo) = 3
       AND abs(sum(fob_acum_musd) FILTER (WHERE grupo = ''TOTAL'') - sum(fob_acum_musd) FILTER (WHERE grupo <> ''TOTAL'')) > 0.5', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('COM_C1', 'Comercio por países: exportaciones e importaciones totales acumuladas a fin de trimestre = mercancías según la SENAE del cuadro BIENES (suma de los trimestres del año), ±1 musd', 'banco_central.fact_comercio_pais', 'WARN', 'WITH c AS (
      SELECT f.fecha_id, d.fecha, d.anio, f.flujo, sum(f.fob_acum_musd) AS comercio
      FROM banco_central.fact_comercio_pais f JOIN ref.dim_fecha d USING (fecha_id)
      WHERE f.grupo = ''TOTAL'' AND d.mes IN (3, 6, 9, 12)
      GROUP BY f.fecha_id, d.fecha, d.anio, f.flujo),
    b AS (
      SELECT d.anio, v.fecha, CASE v.codigo_rubro WHEN ''X.SENAE'' THEN ''EXPORTACION'' ELSE ''IMPORTACION'' END AS flujo, v.valor_musd
      FROM banco_central.vw_cuadro_valor v JOIN ref.dim_fecha d USING (fecha_id)
      WHERE v.codigo_cuadro = ''BIENES'' AND v.codigo_rubro IN (''X.SENAE'', ''M.SENAE'') AND v.periodicidad = ''TRIMESTRAL'')
    SELECT c.fecha_id, c.flujo, c.comercio, sum(b.valor_musd) AS bienes_senae
    FROM c JOIN b ON b.anio = c.anio AND b.flujo = c.flujo AND b.fecha <= c.fecha
    GROUP BY c.fecha_id, c.flujo, c.comercio
    HAVING count(*) = extract(month FROM max(c.fecha))::int / 3
       AND abs(c.comercio - sum(b.valor_musd)) > 1', true);
INSERT INTO meta_banco_central.regla_calidad VALUES ('COM_F1', 'Frescura: el último corte del comercio por países tiene menos de 120 días', 'banco_central.fact_comercio_pais', 'WARN', 'SELECT max(d.fecha) AS ultimo_corte
    FROM banco_central.fact_comercio_pais f JOIN ref.dim_fecha d USING (fecha_id)
    HAVING max(d.fecha) < current_date - 120', true);


--
-- Data for Name: source_files; Type: TABLE DATA; Schema: meta_banco_central; Owner: -
--



--
-- Data for Name: comercio_pais; Type: TABLE DATA; Schema: staging_banco_central; Owner: -
--



--
-- Data for Name: cuadro_rubro; Type: TABLE DATA; Schema: staging_banco_central; Owner: -
--



--
-- Data for Name: cuadro_valor; Type: TABLE DATA; Schema: staging_banco_central; Owner: -
--



--
-- Data for Name: deuda_instrumento; Type: TABLE DATA; Schema: staging_banco_central; Owner: -
--



--
-- Data for Name: divisas_negociadas; Type: TABLE DATA; Schema: staging_banco_central; Owner: -
--



--
-- Data for Name: indice_externo; Type: TABLE DATA; Schema: staging_banco_central; Owner: -
--



--
-- Data for Name: inversion_directa; Type: TABLE DATA; Schema: staging_banco_central; Owner: -
--



--
-- Data for Name: rechazo; Type: TABLE DATA; Schema: staging_banco_central; Owner: -
--



--
-- Name: dim_concepto_deuda_concepto_deuda_id_seq; Type: SEQUENCE SET; Schema: banco_central; Owner: -
--

SELECT pg_catalog.setval('banco_central.dim_concepto_deuda_concepto_deuda_id_seq', 1, false);


--
-- Name: dim_cuadro_cuadro_id_seq; Type: SEQUENCE SET; Schema: banco_central; Owner: -
--

SELECT pg_catalog.setval('banco_central.dim_cuadro_cuadro_id_seq', 16, true);


--
-- Name: dim_indice_externo_indice_externo_id_seq; Type: SEQUENCE SET; Schema: banco_central; Owner: -
--

SELECT pg_catalog.setval('banco_central.dim_indice_externo_indice_externo_id_seq', 5, true);


--
-- Name: dim_instrumento_deuda_instrumento_deuda_id_seq; Type: SEQUENCE SET; Schema: banco_central; Owner: -
--

SELECT pg_catalog.setval('banco_central.dim_instrumento_deuda_instrumento_deuda_id_seq', 1, false);


--
-- Name: dim_moneda_moneda_id_seq; Type: SEQUENCE SET; Schema: banco_central; Owner: -
--

SELECT pg_catalog.setval('banco_central.dim_moneda_moneda_id_seq', 1, false);


--
-- Name: dim_pais_reportado_pais_reportado_id_seq; Type: SEQUENCE SET; Schema: banco_central; Owner: -
--

SELECT pg_catalog.setval('banco_central.dim_pais_reportado_pais_reportado_id_seq', 1, false);


--
-- Name: dim_rama_bce_rama_bce_id_seq; Type: SEQUENCE SET; Schema: banco_central; Owner: -
--

SELECT pg_catalog.setval('banco_central.dim_rama_bce_rama_bce_id_seq', 1, false);


--
-- Name: dim_rubro_rubro_id_seq; Type: SEQUENCE SET; Schema: banco_central; Owner: -
--

SELECT pg_catalog.setval('banco_central.dim_rubro_rubro_id_seq', 1, false);


--
-- Name: corrida_corrida_id_seq; Type: SEQUENCE SET; Schema: meta_banco_central; Owner: -
--

SELECT pg_catalog.setval('meta_banco_central.corrida_corrida_id_seq', 1, false);


--
-- Name: rechazo_rechazo_id_seq; Type: SEQUENCE SET; Schema: staging_banco_central; Owner: -
--

SELECT pg_catalog.setval('staging_banco_central.rechazo_rechazo_id_seq', 1, false);


--
-- Name: dim_concepto_deuda dim_concepto_deuda_concepto_key; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_concepto_deuda
    ADD CONSTRAINT dim_concepto_deuda_concepto_key UNIQUE (concepto);


--
-- Name: dim_concepto_deuda dim_concepto_deuda_pkey; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_concepto_deuda
    ADD CONSTRAINT dim_concepto_deuda_pkey PRIMARY KEY (concepto_deuda_id);


--
-- Name: dim_cuadro dim_cuadro_codigo_cuadro_key; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_cuadro
    ADD CONSTRAINT dim_cuadro_codigo_cuadro_key UNIQUE (codigo_cuadro);


--
-- Name: dim_cuadro dim_cuadro_pkey; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_cuadro
    ADD CONSTRAINT dim_cuadro_pkey PRIMARY KEY (cuadro_id);


--
-- Name: dim_indice_externo dim_indice_externo_codigo_indice_key; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_indice_externo
    ADD CONSTRAINT dim_indice_externo_codigo_indice_key UNIQUE (codigo_indice);


--
-- Name: dim_indice_externo dim_indice_externo_pkey; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_indice_externo
    ADD CONSTRAINT dim_indice_externo_pkey PRIMARY KEY (indice_externo_id);


--
-- Name: dim_instrumento_deuda dim_instrumento_deuda_pkey; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_instrumento_deuda
    ADD CONSTRAINT dim_instrumento_deuda_pkey PRIMARY KEY (instrumento_deuda_id);


--
-- Name: dim_instrumento_deuda dim_instrumento_deuda_seccion_agrupacion_instrumento_key; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_instrumento_deuda
    ADD CONSTRAINT dim_instrumento_deuda_seccion_agrupacion_instrumento_key UNIQUE (seccion, agrupacion, instrumento);


--
-- Name: dim_moneda dim_moneda_codigo_iso_key; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_moneda
    ADD CONSTRAINT dim_moneda_codigo_iso_key UNIQUE (codigo_iso);


--
-- Name: dim_moneda dim_moneda_pkey; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_moneda
    ADD CONSTRAINT dim_moneda_pkey PRIMARY KEY (moneda_id);


--
-- Name: dim_pais_reportado dim_pais_reportado_nombre_reportado_key; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_pais_reportado
    ADD CONSTRAINT dim_pais_reportado_nombre_reportado_key UNIQUE (nombre_reportado);


--
-- Name: dim_pais_reportado dim_pais_reportado_pkey; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_pais_reportado
    ADD CONSTRAINT dim_pais_reportado_pkey PRIMARY KEY (pais_reportado_id);


--
-- Name: dim_rama_bce dim_rama_bce_pkey; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_rama_bce
    ADD CONSTRAINT dim_rama_bce_pkey PRIMARY KEY (rama_bce_id);


--
-- Name: dim_rama_bce dim_rama_bce_rama_bce_key; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_rama_bce
    ADD CONSTRAINT dim_rama_bce_rama_bce_key UNIQUE (rama_bce);


--
-- Name: dim_rama_bce dim_rama_bce_rama_bce_norm_key; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_rama_bce
    ADD CONSTRAINT dim_rama_bce_rama_bce_norm_key UNIQUE (rama_bce_norm);


--
-- Name: dim_rubro dim_rubro_cuadro_id_codigo_rubro_key; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_rubro
    ADD CONSTRAINT dim_rubro_cuadro_id_codigo_rubro_key UNIQUE (cuadro_id, codigo_rubro);


--
-- Name: dim_rubro dim_rubro_pkey; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_rubro
    ADD CONSTRAINT dim_rubro_pkey PRIMARY KEY (rubro_id);


--
-- Name: fact_comercio_pais fact_comercio_pais_pkey; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_comercio_pais
    ADD CONSTRAINT fact_comercio_pais_pkey PRIMARY KEY (fecha_id, flujo, grupo, pais_reportado_id);


--
-- Name: fact_cuadro_periodo fact_cuadro_periodo_pkey; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_cuadro_periodo
    ADD CONSTRAINT fact_cuadro_periodo_pkey PRIMARY KEY (fecha_id, rubro_id, periodicidad);


--
-- Name: fact_deuda_instrumento fact_deuda_instrumento_pkey; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_deuda_instrumento
    ADD CONSTRAINT fact_deuda_instrumento_pkey PRIMARY KEY (fecha_id, periodicidad, instrumento_deuda_id, concepto_deuda_id);


--
-- Name: fact_divisas_negociadas fact_divisas_negociadas_pkey; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_divisas_negociadas
    ADD CONSTRAINT fact_divisas_negociadas_pkey PRIMARY KEY (fecha_id, periodicidad, moneda_id, operacion);


--
-- Name: fact_indice_externo fact_indice_externo_pkey; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_indice_externo
    ADD CONSTRAINT fact_indice_externo_pkey PRIMARY KEY (fecha_id, indice_externo_id, pais_reportado_id, periodicidad);


--
-- Name: fact_inversion_directa_pais fact_inversion_directa_pais_pkey; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_inversion_directa_pais
    ADD CONSTRAINT fact_inversion_directa_pais_pkey PRIMARY KEY (fecha_id, periodicidad, pais_reportado_id);


--
-- Name: fact_inversion_directa_rama fact_inversion_directa_rama_pkey; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_inversion_directa_rama
    ADD CONSTRAINT fact_inversion_directa_rama_pkey PRIMARY KEY (fecha_id, periodicidad, rama_bce_id);


--
-- Name: puente_rama_bce_ciiu puente_rama_bce_ciiu_pkey; Type: CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.puente_rama_bce_ciiu
    ADD CONSTRAINT puente_rama_bce_ciiu_pkey PRIMARY KEY (rama_bce_norm, ciiu_seccion);


--
-- Name: calidad_resultado calidad_resultado_pkey; Type: CONSTRAINT; Schema: meta_banco_central; Owner: -
--

ALTER TABLE ONLY meta_banco_central.calidad_resultado
    ADD CONSTRAINT calidad_resultado_pkey PRIMARY KEY (corrida_id, codigo);


--
-- Name: corrida corrida_pkey; Type: CONSTRAINT; Schema: meta_banco_central; Owner: -
--

ALTER TABLE ONLY meta_banco_central.corrida
    ADD CONSTRAINT corrida_pkey PRIMARY KEY (corrida_id);


--
-- Name: regla_calidad regla_calidad_pkey; Type: CONSTRAINT; Schema: meta_banco_central; Owner: -
--

ALTER TABLE ONLY meta_banco_central.regla_calidad
    ADD CONSTRAINT regla_calidad_pkey PRIMARY KEY (codigo);


--
-- Name: source_files source_files_pkey; Type: CONSTRAINT; Schema: meta_banco_central; Owner: -
--

ALTER TABLE ONLY meta_banco_central.source_files
    ADD CONSTRAINT source_files_pkey PRIMARY KEY (source_file);


--
-- Name: comercio_pais comercio_pais_pkey; Type: CONSTRAINT; Schema: staging_banco_central; Owner: -
--

ALTER TABLE ONLY staging_banco_central.comercio_pais
    ADD CONSTRAINT comercio_pais_pkey PRIMARY KEY (corte, flujo, grupo, pais);


--
-- Name: cuadro_rubro cuadro_rubro_pkey; Type: CONSTRAINT; Schema: staging_banco_central; Owner: -
--

ALTER TABLE ONLY staging_banco_central.cuadro_rubro
    ADD CONSTRAINT cuadro_rubro_pkey PRIMARY KEY (codigo_cuadro, codigo_rubro);


--
-- Name: cuadro_valor cuadro_valor_pkey; Type: CONSTRAINT; Schema: staging_banco_central; Owner: -
--

ALTER TABLE ONLY staging_banco_central.cuadro_valor
    ADD CONSTRAINT cuadro_valor_pkey PRIMARY KEY (codigo_cuadro, codigo_rubro, fecha, periodicidad);


--
-- Name: deuda_instrumento deuda_instrumento_pkey; Type: CONSTRAINT; Schema: staging_banco_central; Owner: -
--

ALTER TABLE ONLY staging_banco_central.deuda_instrumento
    ADD CONSTRAINT deuda_instrumento_pkey PRIMARY KEY (fecha, periodicidad, seccion, agrupacion, instrumento, concepto);


--
-- Name: divisas_negociadas divisas_negociadas_pkey; Type: CONSTRAINT; Schema: staging_banco_central; Owner: -
--

ALTER TABLE ONLY staging_banco_central.divisas_negociadas
    ADD CONSTRAINT divisas_negociadas_pkey PRIMARY KEY (fecha, periodicidad, moneda, operacion);


--
-- Name: indice_externo indice_externo_pkey; Type: CONSTRAINT; Schema: staging_banco_central; Owner: -
--

ALTER TABLE ONLY staging_banco_central.indice_externo
    ADD CONSTRAINT indice_externo_pkey PRIMARY KEY (codigo_indice, pais_reportado, fecha, periodicidad);


--
-- Name: inversion_directa inversion_directa_pkey; Type: CONSTRAINT; Schema: staging_banco_central; Owner: -
--

ALTER TABLE ONLY staging_banco_central.inversion_directa
    ADD CONSTRAINT inversion_directa_pkey PRIMARY KEY (cuadro, nombre_reportado, fecha, periodicidad);


--
-- Name: rechazo rechazo_pkey; Type: CONSTRAINT; Schema: staging_banco_central; Owner: -
--

ALTER TABLE ONLY staging_banco_central.rechazo
    ADD CONSTRAINT rechazo_pkey PRIMARY KEY (rechazo_id);


--
-- Name: fact_cuadro_periodo_rubro_idx; Type: INDEX; Schema: banco_central; Owner: -
--

CREATE INDEX fact_cuadro_periodo_rubro_idx ON banco_central.fact_cuadro_periodo USING btree (rubro_id, periodicidad, fecha_id);


--
-- Name: source_files_fuente_idx; Type: INDEX; Schema: meta_banco_central; Owner: -
--

CREATE INDEX source_files_fuente_idx ON meta_banco_central.source_files USING btree (fuente, tipo_reporte, fecha_corte);


--
-- Name: rechazo_fuente_idx; Type: INDEX; Schema: staging_banco_central; Owner: -
--

CREATE INDEX rechazo_fuente_idx ON staging_banco_central.rechazo USING btree (fuente, motivo);


--
-- Name: dim_pais_reportado dim_pais_reportado_pais_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_pais_reportado
    ADD CONSTRAINT dim_pais_reportado_pais_id_fkey FOREIGN KEY (pais_id) REFERENCES ref.dim_pais(pais_id);


--
-- Name: dim_rubro dim_rubro_cuadro_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_rubro
    ADD CONSTRAINT dim_rubro_cuadro_id_fkey FOREIGN KEY (cuadro_id) REFERENCES banco_central.dim_cuadro(cuadro_id);


--
-- Name: dim_rubro dim_rubro_rubro_padre_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.dim_rubro
    ADD CONSTRAINT dim_rubro_rubro_padre_id_fkey FOREIGN KEY (rubro_padre_id) REFERENCES banco_central.dim_rubro(rubro_id);


--
-- Name: fact_comercio_pais fact_comercio_pais_fecha_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_comercio_pais
    ADD CONSTRAINT fact_comercio_pais_fecha_id_fkey FOREIGN KEY (fecha_id) REFERENCES ref.dim_fecha(fecha_id);


--
-- Name: fact_comercio_pais fact_comercio_pais_pais_reportado_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_comercio_pais
    ADD CONSTRAINT fact_comercio_pais_pais_reportado_id_fkey FOREIGN KEY (pais_reportado_id) REFERENCES banco_central.dim_pais_reportado(pais_reportado_id);


--
-- Name: fact_cuadro_periodo fact_cuadro_periodo_fecha_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_cuadro_periodo
    ADD CONSTRAINT fact_cuadro_periodo_fecha_id_fkey FOREIGN KEY (fecha_id) REFERENCES ref.dim_fecha(fecha_id);


--
-- Name: fact_cuadro_periodo fact_cuadro_periodo_rubro_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_cuadro_periodo
    ADD CONSTRAINT fact_cuadro_periodo_rubro_id_fkey FOREIGN KEY (rubro_id) REFERENCES banco_central.dim_rubro(rubro_id);


--
-- Name: fact_deuda_instrumento fact_deuda_instrumento_concepto_deuda_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_deuda_instrumento
    ADD CONSTRAINT fact_deuda_instrumento_concepto_deuda_id_fkey FOREIGN KEY (concepto_deuda_id) REFERENCES banco_central.dim_concepto_deuda(concepto_deuda_id);


--
-- Name: fact_deuda_instrumento fact_deuda_instrumento_fecha_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_deuda_instrumento
    ADD CONSTRAINT fact_deuda_instrumento_fecha_id_fkey FOREIGN KEY (fecha_id) REFERENCES ref.dim_fecha(fecha_id);


--
-- Name: fact_deuda_instrumento fact_deuda_instrumento_instrumento_deuda_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_deuda_instrumento
    ADD CONSTRAINT fact_deuda_instrumento_instrumento_deuda_id_fkey FOREIGN KEY (instrumento_deuda_id) REFERENCES banco_central.dim_instrumento_deuda(instrumento_deuda_id);


--
-- Name: fact_divisas_negociadas fact_divisas_negociadas_fecha_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_divisas_negociadas
    ADD CONSTRAINT fact_divisas_negociadas_fecha_id_fkey FOREIGN KEY (fecha_id) REFERENCES ref.dim_fecha(fecha_id);


--
-- Name: fact_divisas_negociadas fact_divisas_negociadas_moneda_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_divisas_negociadas
    ADD CONSTRAINT fact_divisas_negociadas_moneda_id_fkey FOREIGN KEY (moneda_id) REFERENCES banco_central.dim_moneda(moneda_id);


--
-- Name: fact_indice_externo fact_indice_externo_fecha_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_indice_externo
    ADD CONSTRAINT fact_indice_externo_fecha_id_fkey FOREIGN KEY (fecha_id) REFERENCES ref.dim_fecha(fecha_id);


--
-- Name: fact_indice_externo fact_indice_externo_indice_externo_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_indice_externo
    ADD CONSTRAINT fact_indice_externo_indice_externo_id_fkey FOREIGN KEY (indice_externo_id) REFERENCES banco_central.dim_indice_externo(indice_externo_id);


--
-- Name: fact_indice_externo fact_indice_externo_pais_reportado_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_indice_externo
    ADD CONSTRAINT fact_indice_externo_pais_reportado_id_fkey FOREIGN KEY (pais_reportado_id) REFERENCES banco_central.dim_pais_reportado(pais_reportado_id);


--
-- Name: fact_inversion_directa_pais fact_inversion_directa_pais_agrupacion_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_inversion_directa_pais
    ADD CONSTRAINT fact_inversion_directa_pais_agrupacion_id_fkey FOREIGN KEY (agrupacion_id) REFERENCES banco_central.dim_pais_reportado(pais_reportado_id);


--
-- Name: fact_inversion_directa_pais fact_inversion_directa_pais_fecha_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_inversion_directa_pais
    ADD CONSTRAINT fact_inversion_directa_pais_fecha_id_fkey FOREIGN KEY (fecha_id) REFERENCES ref.dim_fecha(fecha_id);


--
-- Name: fact_inversion_directa_pais fact_inversion_directa_pais_pais_reportado_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_inversion_directa_pais
    ADD CONSTRAINT fact_inversion_directa_pais_pais_reportado_id_fkey FOREIGN KEY (pais_reportado_id) REFERENCES banco_central.dim_pais_reportado(pais_reportado_id);


--
-- Name: fact_inversion_directa_rama fact_inversion_directa_rama_fecha_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_inversion_directa_rama
    ADD CONSTRAINT fact_inversion_directa_rama_fecha_id_fkey FOREIGN KEY (fecha_id) REFERENCES ref.dim_fecha(fecha_id);


--
-- Name: fact_inversion_directa_rama fact_inversion_directa_rama_rama_bce_id_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.fact_inversion_directa_rama
    ADD CONSTRAINT fact_inversion_directa_rama_rama_bce_id_fkey FOREIGN KEY (rama_bce_id) REFERENCES banco_central.dim_rama_bce(rama_bce_id);


--
-- Name: puente_rama_bce_ciiu puente_rama_bce_ciiu_ciiu_seccion_fkey; Type: FK CONSTRAINT; Schema: banco_central; Owner: -
--

ALTER TABLE ONLY banco_central.puente_rama_bce_ciiu
    ADD CONSTRAINT puente_rama_bce_ciiu_ciiu_seccion_fkey FOREIGN KEY (ciiu_seccion) REFERENCES ref.dim_actividad(ciiu_codigo);


--
-- Name: calidad_resultado calidad_resultado_codigo_fkey; Type: FK CONSTRAINT; Schema: meta_banco_central; Owner: -
--

ALTER TABLE ONLY meta_banco_central.calidad_resultado
    ADD CONSTRAINT calidad_resultado_codigo_fkey FOREIGN KEY (codigo) REFERENCES meta_banco_central.regla_calidad(codigo);


--
-- Name: calidad_resultado calidad_resultado_corrida_id_fkey; Type: FK CONSTRAINT; Schema: meta_banco_central; Owner: -
--

ALTER TABLE ONLY meta_banco_central.calidad_resultado
    ADD CONSTRAINT calidad_resultado_corrida_id_fkey FOREIGN KEY (corrida_id) REFERENCES meta_banco_central.corrida(corrida_id);


--
-- Name: source_files source_files_corrida_id_fkey; Type: FK CONSTRAINT; Schema: meta_banco_central; Owner: -
--

ALTER TABLE ONLY meta_banco_central.source_files
    ADD CONSTRAINT source_files_corrida_id_fkey FOREIGN KEY (corrida_id) REFERENCES meta_banco_central.corrida(corrida_id);


--
-- Name: cuadro_valor cuadro_valor_codigo_cuadro_codigo_rubro_fkey; Type: FK CONSTRAINT; Schema: staging_banco_central; Owner: -
--

ALTER TABLE ONLY staging_banco_central.cuadro_valor
    ADD CONSTRAINT cuadro_valor_codigo_cuadro_codigo_rubro_fkey FOREIGN KEY (codigo_cuadro, codigo_rubro) REFERENCES staging_banco_central.cuadro_rubro(codigo_cuadro, codigo_rubro);


--
-- Name: rechazo rechazo_corrida_id_fkey; Type: FK CONSTRAINT; Schema: staging_banco_central; Owner: -
--

ALTER TABLE ONLY staging_banco_central.rechazo
    ADD CONSTRAINT rechazo_corrida_id_fkey FOREIGN KEY (corrida_id) REFERENCES meta_banco_central.corrida(corrida_id);


--
-- PostgreSQL database dump complete
--

-- Consumo: el grupo marts_lectura ve solo el esquema banco_central. Si no existe todavía, lo
-- otorga sql/admin/rol_consumo.sql.
DO $$
BEGIN
    IF EXISTS (SELECT FROM pg_roles WHERE rolname = 'marts_lectura') THEN
        GRANT USAGE ON SCHEMA banco_central TO marts_lectura;
        GRANT SELECT ON ALL TABLES IN SCHEMA banco_central TO marts_lectura;
        ALTER DEFAULT PRIVILEGES IN SCHEMA banco_central GRANT SELECT ON TABLES TO marts_lectura;
    END IF;
END $$;
