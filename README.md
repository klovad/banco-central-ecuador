# Banco Central del Ecuador: datos abiertos

Toma las estadísticas que publica el Banco Central del Ecuador (BCE) en Excel y HTML y las
convierte en tablas de Postgres listas para consultar. Cubre dos temas: las cuentas del
propio BCE y la relación económica del país con el resto del mundo.

Es parte del proyecto [Datos económicos del Ecuador](https://github.com/klovad/economia-ecuador-docs),
que explica cómo se conecta con los demás temas.

## Qué contiene

| Tema | Qué hay | Desde |
|---|---|---|
| Reservas internacionales | Total y composición | 1927 (anual), 1990 (mensual) |
| Dinero | Oferta monetaria y panoramas del sistema | 2006 |
| Balanza de pagos | Cuentas principales, bienes, servicios, ingresos y posición de inversión | 2016 |
| Deuda externa | Pública, privada y por instrumento | 1996 |
| Inversión directa | Por rama de actividad y por país | 2000 |
| Precios y tipo de cambio | Tipo de cambio real, precios de exportación e importación | 1990 |
| Comercio por país | Exportaciones e importaciones acumuladas del año | 2025-11 |
| Divisas | Compra y venta de monedas extranjeras | 2010 |

No incluye tasas de interés ni datos por banco (están en
[benchmark-financiero](https://github.com/klovad/benchmark-financiero)), ni inflación,
salarios o remesas por parroquia (están en
[hogares-ecuador](https://github.com/klovad/hogares-ecuador)).

La lista completa, con el origen de cada archivo, está en
[`docs/fuentes_datos.md`](docs/fuentes_datos.md).

Una regla de calidad compara las remesas con las de `hogares-ecuador`, así que ese
repositorio se carga antes que este.

## Cómo funciona

1. **Descarga** el archivo oficial y lo guarda sin cambios en `data/raw/`.
2. **Limpia** los datos y los pasa a tablas internas. Lo que no se puede interpretar se
   aparta con su motivo; no se adivina.
3. **Revisa** con reglas de calidad: que los totales cuadren, que no falten periodos. Un
   error grave impide publicar.
4. **Publica** las tablas y vistas para consultar.

## Cómo usarlo

**Antes de empezar** necesitas [uv](https://docs.astral.sh/uv/) y la base compartida ya
creada, con las dimensiones comunes (`ref`). Los pasos y el orden están en la
[guía general](https://github.com/klovad/economia-ecuador-docs#3-cómo-ponerlo-en-marcha).

```powershell
# 1. Instalar
uv sync

# 2. Configurar: copia el ejemplo y pon en .env la contraseña de tu base
copy .env.example .env

# 3. Crear las tablas
uv run banco-central-ecuador migrate

# 4. Ver las fuentes disponibles
uv run banco-central-ecuador fuentes

# 5. Descargar y cargar todo, o solo una fuente
uv run banco-central-ecuador actualizar
uv run banco-central-ecuador actualizar --fuentes reservas
```

`actualizar` se puede repetir: solo carga lo nuevo.

**Primera consulta:**

```sql
SELECT * FROM banco_central.vw_reservas_mes ORDER BY fecha_id DESC LIMIT 12;
```

## Esquemas en la base

| Esquema | Para qué sirve |
|---|---|
| `banco_central` | **Datos para consultar** |
| `ref` | Dimensiones compartidas: fechas, territorio, actividades, países |
| `staging_banco_central` | Interno: datos limpios antes de publicar |
| `meta_banco_central` | Interno: registro de cargas y resultados de calidad |

## Documentación

| Si quieres… | Lee |
|---|---|
| entender las tablas y cómo se relacionan | [`docs/modelo.md`](docs/modelo.md) |
| conocer cada archivo del BCE y sus particularidades | [`docs/fuentes/`](docs/fuentes/) |
| ver las reglas de calidad y las diferencias conocidas | [`docs/calidad_datos.md`](docs/calidad_datos.md) |
| saber cómo está organizado el código | [`docs/architecture.md`](docs/architecture.md) |
| saber por qué se hizo así | [`docs/decisiones.md`](docs/decisiones.md) |
| ver lo hecho y lo que falta | [`docs/roadmap.md`](docs/roadmap.md) |

## Probar cambios

```powershell
uv run ruff check .
uv run ruff format --check .
uv run pytest -m "not integration"    # no necesita base ni internet
```
