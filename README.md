# FinSight Cloud — Grupo 9 · SI 807-U

Solución de inteligencia de negocios y analítica predictiva en la nube sobre el caso de comportamiento de ahorro (dataset BBVA de Kaggle v1). Integra la continuidad de PC3/PC4 con dos modelos entrenados, evaluados y publicados en Snowflake, un tablero con ámbitos gobernados y monitoreo con alerta demostrada.

**Estado: cierre técnico con límites declarados (F2 parcial; visual T2 pendiente de I3).** 100 pruebas automatizadas aprobadas. El informe académico consolidado es [`docs/informe/INFORME_FINAL_G9.md`](docs/informe/INFORME_FINAL_G9.md).

## Qué se implementó

| Frente | Resultado | Dónde |
|---|---|---|
| Dataset y calidad | `m1-liab-v1`: 8 876 560 filas, 790 580 entidades, 0 nulos, 286 679 ceros, manifiesto con SHA-256 y gate de calidad en 0 fallas | `sql/m1/` |
| M1 · predicción | OLS sobre `SAVINGS_LAG0`, congelado y evaluado una sola vez: **no supera a la persistencia** (TEST 0.335440 vs 0.311903) | `models/m1/`, `docs/informe/03_comparacion_m1.md` |
| M2 · segmentación | Segmentación descriptiva experimental: separación 0.285327 vs 0.086912 en la prueba reservada, tres segmentos sobre el 5 % | `models/m2/`, `docs/informe/03_comparacion_m2.md` |
| Publicación | Publicaciones reales M1 (86 516) y M2 V1 (84 220), 170 736 filas en el canal experimental; idempotencia, bloqueo y restauración | `sql/publicacion/` |
| Tablero | Streamlit owner-rights con ámbitos U+V y U, KPI gobernados, exploración agregado→detalle, exportación CSV y alerta | `app/` |
| Continuidad | Oráculo independiente de KPI y conciliación F1 a 2.93e-9 | `sql/continuidad/`, `tests/F1/` |
| Monitoreo | A1 con frescura, cobertura y deriva; A2/F7 con alerta demostrada | `docs/monitoreo/`, `docs/evidencias/A1_A2_monitoreo_I2.md` |

## Cómo está organizado

```
contracts/            Contrato común v0.1 y extensión ordinal ratificada
sql/m1/               Ingesta, dataset, gate, ajuste, congelación, holdout y scoring M1
sql/m2/               Interfaces de ahorro V1 y V2 con sus verificadores
sql/publicacion/      Registro, publicación, punteros y pruebas O2
sql/continuidad/      Oráculo de KPI y regresión PIT
models/m2/            Artefacto congelado, scripts y canonicalización del config_hash
app/                  Tablero y consumidor de publicación
tests/                Suite completa (100 pruebas) y conciliación F1
docs/informe/         Informe final y capítulos por sección
docs/matrices/        B1–B7, rúbrica de 20 indicadores y contribuciones
docs/evidencias/      Índice, cierre Z1 y evidencias de aceptación
evidence/             Evidencia sanitizada de consumo
```

## Cómo se usa

1. **Reproducir la verificación local** (no requiere Snowflake):

   ```
   python -m unittest discover -s tests
   python tests/check_sql_procedures.py
   ```

   Esperado: 100 pruebas OK y cuatro cuerpos de procedimiento que compilan.

2. **Verificar el artefacto congelado de M2**: `python models/m2/frozen_config.py` debe reproducir `bbd2d792…`.

3. **Operar en Snowflake**: cada archivo de `sql/` declara rol, warehouse y orden. El orden de M1 está en `sql/m1/README.md`; el de publicación, en `sql/publicacion/README.md`.

4. **Tablero**: `app/finsight_dashboard.py` corre en Streamlit in Snowflake con derechos del propietario. El visitante debe figurar en `dashboard_access.json`, archivo privado fuera de Git.

## Dónde están los resultados

- Informe académico consolidado: `docs/informe/INFORME_FINAL_G9.md`.
- Comparación de modelos: `docs/informe/03_comparacion_m1.md` y `03_comparacion_m2.md`; matriz `docs/matrices/B3_comparacion_modelos.csv`.
- Aceptación F1–F9: `docs/matrices/B5_aceptacion.csv`.
- Trazabilidad cloud: `docs/matrices/B7_trazabilidad_cloud.csv` y `docs/evidencias/CIERRE_Z1.md`.
- Remediación de las siete observaciones del profesor: `docs/evidencias/REMEDIACION_EF_G09.md`.
- Rúbrica de 20 indicadores: `docs/matrices/rubrica_20.csv`.

## Limitaciones

- **F2 parcialmente acreditada**: caso testigo y un único instante PIT; el protocolo genérico no está acreditado.
- **A1 técnico completo, T2 visual pendiente**: `payload_hash` recompuesto (170 736 filas, 0 mismatches), zona de `published_at` auditada (Los Ángeles) y guarda previa a la promoción implementada, probada en aislamiento y desplegada. La alerta real de frescura está en el código del tablero; su verificación visual queda bloqueada hasta que I3 despliegue el cambio (la app es de `R_AUDITOR`). La publicación del 07/12 supera las 24 h al 12/12.
- **M1 no supera a la persistencia**: se conserva como resultado experimental, no para uso operativo.
- **M2 es experimental y descriptivo**: no predice un resultado futuro.
- **Sin equivalencia poblacional** entre los KPI descriptivos y los modelos ordinales.

Ninguna de estas limitaciones se presenta como aprobación parcial encubierta: el impacto está explicado en el informe, §5.3.

## Acceso y evidencias

- El repositorio es público; las evidencias completas (QID, capturas, CSV originales) viven en la zona privada autorizada y **no** se publican.
- El acceso del evaluador y la vigencia de servicios se confirman con I2/I3; mientras falte esa comprobación, **no** se declara acceso habilitado.
- Los campos pendientes de portada y los enlaces finales están inventariados en el informe, §8.

## Orden de ejecución y limpieza

1. Bootstrap de definiciones, registro del manifiesto y carga verificada.
2. Dataset, gate de calidad y ajuste; `all` se detiene en VALIDATION.
3. Congelación explícita y una única evaluación reservada.
4. Publicación real y verificación de idempotencia, bloqueo y restauración.
5. Tablero y aceptación con dos perfiles.

`WH_PC4` opera en X-Small con `auto_suspend = 60s` y presupuesto `S/ 0`; las sesiones se cierran al terminar. No se ejecutan scripts heredados de PC4 ni se modifican sus objetos.
