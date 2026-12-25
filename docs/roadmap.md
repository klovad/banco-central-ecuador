# Hoja de ruta

Alcance: el BCE como agente y el país frente al resto del mundo. Lo global está en
`../economia-ecuador-docs/`.

## Fase 0: esqueleto

- [x] Esqueleto desde hogares-ecuador (plantilla empresas-ecuador): `uv`, ruff, pytest, CLI (`fuentes`, `migrate`, `actualizar`) y `nucleo/` (2026-11-30).
- [x] `sql/01`: esquemas `meta_banco_central`, `staging_banco_central` y `banco_central`, con la cuarentena `staging_banco_central.rechazo`, aplicado en la base compartida. `marts_lectura` solo ve `banco_central` (2026-11-30).
- [x] Tests: ninguna migración escribe en `ref` ni en los esquemas de bancos.
- [x] CI (`.github/workflows/lint.yml` y `test.yml`): ruff y `pytest -m "not integration"`, sin base ni red, igual que benchmark-bancos (2026-12-19). Sin job de integración: necesitaría el esquema `ref` de empresas-ecuador. El repo aún no tiene remoto, así que no ha corrido en GitHub.

## Fase 1: fuentes P1

- [x] Perfil real de las fuentes P1 y P2 en `docs/fuentes/` (2026-11-30).
- [x] Dominio aprobado (G14) y modelo en `docs/modelo.md`.
- [ ] Decisiones BC-D2 y BC-D3 (BC-D4 resuelta).
- [x] Pedidos a empresas-ecuador, aplicados el 2026-12-02 (su migración 17): `ref.dim_pais` + `ref.alias_pais` (conjunto con hogares), `ref.puente_rama_bce_ciiu` y `ref.dim_fecha` desde 1927.
- [x] `nucleo/cuadro.py`: lector de cuadros jerárquicos, con tests (2026-11-30).
- [x] `sql/02`: `dim_cuadro`, `dim_rubro`, `fact_cuadro_periodo`, staging genérico y reglas comunes (2026-11-30).
- [x] **Reservas** (`sql/03`, `fuentes/reservas/`): cargada; `vw_reservas_mes` (2026-11-30).
- [x] **Reporte monetario** (`sql/04`, `sql/05`, `fuentes/reporte_monetario/`): oferta monetaria y tres panoramas; `vw_oferta_monetaria_mes` (2026-11-30).
- [x] **Balanza de pagos** (`sql/06`, `fuentes/balanza_pagos/`, `nucleo/estructura.py`): BdP normalizada, PII y bienes; `vw_balanza_pagos_trimestre` (2026-12-01).
- [x] **Deuda externa** (`sql/07`, `fuentes/deuda_externa/`, `nucleo/largo.py`): total mensual y movimiento de la deuda pública; `vw_deuda_externa_mes` (2026-12-02).
- [x] **Inversión directa** (`sql/10`, `fuentes/inversion_directa/`): por rama y por país, resueltos contra `ref`; `vw_inversion_directa_rama`, `vw_inversion_directa_pais` (2026-12-02).
- [x] Países resueltos contra `ref.dim_pais` (`sql/09`, regla `GEO_P1`) y comando `refrescar` (BC14) (2026-12-02).

## Fase 2

- [x] **Tipo de cambio real y precios de comercio exterior** (`sql/08`, `fuentes/tipo_cambio_real/`, `fuentes/precios_comercio_exterior/`): `dim_indice_externo`, `dim_pais_reportado`, `fact_indice_externo`; vistas `vw_indice_externo` y `vw_indices_externos_mes` (2026-12-02).
- [x] Detalle del boletín de BdP: servicios, ingreso primario y secundario, financiamiento excepcional (`sql/11`, 2026-12-06).
- [x] Deuda externa privada (`sql/12`, 2026-12-12).
- [x] **Movimiento de la deuda por instrumento** (`sql/13`, `fuentes/movimiento_deuda/`): `fact_deuda_instrumento`, `vw_deuda_instrumento` (BC15, 2026-12-16).
- [x] **Divisas negociadas** (`sql/14`, BC16) y **balanza comercial por países** (`sql/15`, BC17), desde las páginas HTML (2026-12-16).
- ~~Vistas `llm.*` para el asistente~~: descartado (G16). Las vistas de consulta son las
  `banco_central.vw_*`.
- [ ] Recibir `puente_rama_bce_ciiu` desde `ref` (G18), coordinado con el dueño de `ref`.
