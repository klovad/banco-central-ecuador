# banco-central-ecuador

Dominio **Banco Central** del ecosistema de datos económicos públicos del Ecuador. Modela
al BCE como agente económico y la relación del país con el resto del mundo que el BCE mide:

- **El BCE como agente:** reservas internacionales (RMI y RILD), panorama del BCE,
  panoramas monetario y financiero, oferta monetaria (M1, M2).
- **El país frente al resto del mundo:** balanza de pagos (MBP6), posición de inversión
  internacional, inversión directa por rama y país, deuda externa pública y privada, tipo
  de cambio real e índices de precios de comercio exterior.

No carga lo que ya tiene dueño: tasas de interés y sistema financiero (benchmark-bancos),
remesas por parroquia, IPC y salarios (hogares-ecuador), cuentas nacionales (produccion).
El reparto está en [`../economia-ecuador-docs/dominios/banco_central.md`](../economia-ecuador-docs/dominios/banco_central.md)
y en la decisión global G14.

Comparte la base Postgres del ecosistema (`benchmark_cartera_depositos`). Lo global
(contrato de integración, decisiones globales, arquitectura) está en
[`../economia-ecuador-docs/`](../economia-ecuador-docs/).

| Esquema | Capa | Quién lo ve |
|---|---|---|
| `meta_banco_central` | control: migraciones, archivos, corridas, calidad | ETL |
| `staging_banco_central` | datos tipados por fuente + cuarentena (`rechazo`) | ETL |
| `banco_central` | esquema estrella (consumo) | `marts_lectura` |
| `ref` | dimensiones comunes (fecha, CIIU, país); dueño: empresas-ecuador | `marts_lectura` |

## Uso

```powershell
uv sync
uv run banco-central-ecuador migrate          # aplica sql/ pendientes
uv run banco-central-ecuador fuentes          # lista las fuentes registradas
uv run banco-central-ecuador actualizar       # descarga lo nuevo y carga
```

El `.env` apunta a la base compartida y al rol del ETL (ver `.env.example`).

## Documentación

| Tema | Documento |
|---|---|
| Modelo de datos aprobado | [`docs/modelo.md`](docs/modelo.md) |
| Fuentes, prioridad y estado | [`docs/fuentes_datos.md`](docs/fuentes_datos.md) |
| Perfil real de cada fuente | [`docs/fuentes/`](docs/fuentes/) |
| Decisiones propias del repo | [`docs/decisiones.md`](docs/decisiones.md) |
| Hoja de ruta | [`docs/roadmap.md`](docs/roadmap.md) |

Antes de commitear:

```powershell
uv run ruff check . ; uv run ruff format --check . ; uv run pytest -m "not integration"
```
