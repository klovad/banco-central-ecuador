# Hoja de ruta

Alcance: el BCE como agente y el país frente al resto del mundo. Lo global está en
`../economia-ecuador-docs/`.

## Fase 0: esqueleto

- [x] Esqueleto desde hogares-ecuador (plantilla empresas-ecuador): `uv`, ruff, pytest, CLI (`fuentes`, `migrate`, `actualizar`) y `nucleo/` (2026-11-30).
- [x] `sql/01`: esquemas `meta_banco_central`, `staging_banco_central` y `banco_central`, con la cuarentena `staging_banco_central.rechazo`, aplicado en la base compartida. `marts_lectura` solo ve `banco_central` (2026-11-30).
- [x] Tests: ninguna migración escribe en `ref` ni en los esquemas de bancos.
- [ ] CI (lint + test).

## Fase 1: fuentes P1

- [x] Perfil real de las fuentes P1 y P2 en `docs/fuentes/` (2026-11-30).
- [x] Dominio aprobado (G14) y modelo en `docs/modelo.md`.
- [ ] Decisiones BC-D2 a BC-D4.
- [ ] Pedidos a empresas-ecuador: `ref.dim_pais` + `ref.alias_pais` (conjunto con hogares), `ref.puente_rama_bce_ciiu` y `ref.dim_fecha` desde 1927.
- [x] `nucleo/cuadro.py`: lector de cuadros jerárquicos, con tests (2026-11-30).
- [x] `sql/02`: `dim_cuadro`, `dim_rubro`, `fact_cuadro_periodo`, staging genérico y reglas comunes (2026-11-30).
- [x] **Reservas** (`sql/03`, `fuentes/reservas/`): cargada; `vw_reservas_mes` (2026-11-30).
- [x] **Reporte monetario** (`sql/04`, `sql/05`, `fuentes/reporte_monetario/`): oferta monetaria y tres panoramas; `vw_oferta_monetaria_mes` (2026-11-30).
- [x] **Balanza de pagos** (`sql/06`, `fuentes/balanza_pagos/`, `nucleo/estructura.py`): BdP normalizada, PII y bienes; `vw_balanza_pagos_trimestre` (2026-12-01).
- [x] **Deuda externa** (`sql/07`, `fuentes/deuda_externa/`, `nucleo/largo.py`): total mensual y movimiento de la deuda pública; `vw_deuda_externa_mes` (2026-12-02).
- [ ] Inversión directa.

## Fase 2

- [ ] Tipo de cambio real y precios de comercio exterior.
- [ ] Resto del boletín de BdP (servicios, ingreso primario y secundario, financiamiento excepcional, movimiento de deuda) y deuda externa privada.
- [ ] Divisas negociadas y balanza comercial por países (HTML).
- [ ] Vistas `llm.*` para el asistente.
