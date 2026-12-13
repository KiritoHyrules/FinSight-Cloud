# Línea base heredada (solo lectura)

Handoff de referencia: `pc4_handoff_kanban_examen_R20261206T160021.zip` (SHA-256 `0f7bed20ed78234aa0dc245df21898bf34c90dfac4b802d0d35a71629d1ec75c`). Consultar copia privada autorizada fuera del repo. El PDF oficial se mantiene igualmente fuera de Git. Este índice no es evidencia de ejecución del examen.

## Decisión del bootstrap I1 (starter v1.1)

Se consultaron la consigna y el handoff local. No se incorporó código, contratos ni artefactos heredados: no se confirmó autorización de publicación. La copia extraída del handoff y su `MANIFEST_SHA256.json` se conservan fuera de Git para cotejar versiones y huellas. Las rutas relativas de la tabla son referencias, no archivos publicados.

El [aporte de I1 a B1](../docs/matrices/contribuciones/I1/B1_continuidad.csv) registra el inventario preliminar. I2 conserva la consolidación de B1 y debe verificar el puntero vigente y la continuidad con evidencia autorizada. El bootstrap no verificó cortes, datos ni permisos en la nube.

## Inventario de referencia

| Componente local de referencia | Uso previsto | Destino si se autoriza y adapta |
|---|---|---|
| `subsanacion/R20261206T160021/HANDOFF_KANBAN_Y_EXAMEN_FINAL.md`, `CIERRE.md`, `ESTADO.md` | Contexto y limitaciones | índice sanitizado / B1 |
| `ddl_y_consultas/01_verificar_baseline.sql`, `04_modelo_bitemporal.sql`, `07_vistas_semanticas_y_rbac_pc4.sql`, `10_puente_abc_v2.sql` | Continuidad y oráculo | `sql/continuidad/` |
| `ddl_y_consultas/11_pit_v2.sql`, contrato YAML y diff | Disponibilidad temporal | `sql/datasets/`, `contracts/` |
| `ddl_y_consultas/06_control_publicacion_cas.sql`, scripts de publicación/pruebas | Patrón operativo (no ejecutar tal cual) | `pipeline/` |
| `app/streamlit_app_pc4.py`, `app/streamlit_sis_pc4.py`, `app/streamlit_app_base.py` | Tablero y filtros | `app/` |
| `input/`, `expected/`, `evidencia/`, inventarios y registros | Fuentes/evidencia restringida | NO publicar; acceso autorizado |
| `ddl_y_consultas/99_limpieza_pc4.sql` | Fuera de alcance | NO ejecutar ni promover |

I1/I2 registran en B1 versión, corte, decisión de reutilización, archivo adaptado y verificación antes/después. Código heredado no promovido automáticamente: primero verificar autorización y sanitización. PC3 y PC4 cerradas; no modificar recursos heredados. Las cifras heredadas no son resultados del examen.

Registrar B_C3 como referencia PC3, C1/C2 como cortes históricos PC4 y el puntero vigente consultado remotamente por separado. Usar `expected/R20261206T160021/oraculo_recompute_c0_c2.json` como antecedente corregido y recalcular independientemente con filtros reales. PC3_G9, PC3_E (si existe) y PC4 cerrada son solo lectura; nuevos objetos únicamente en espacios del examen autorizados por I2. El ZIP original se conserva por el equipo fuera de esta distribución; aquí está su extracción privada.

## Verificación O1 de solo lectura (2026-12-06)

Ejecutada con la identidad de desarrollo de I2 sobre `WH_PC4`; solo `SELECT`/`SHOW`/`DESCRIBE`, sin DML/DDL en PC4/PC3. QIDs y salidas completas en evidencia privada; este índice solo conserva el resumen sanitizado.

- **Cortes y puntero:** `C0`, `C1`, `C2`; puntero vigente `C2` / `ATT_SUB_CRASH`, `LOCK_VERSION=3`. Publicaciones observadas en hora de sesión PST (UTC-8): `C0` 2026-11-22 22:17:17, `C1` 2026-11-29 14:27:31, `C2` 2026-11-29 14:27:36. `C2` tiene origen `C1`.
- **Linaje:** `C0_MANIFEST` registra `B_C3 -> C0` clonado el 2026-11-29 13:15:43 PST, con 2964 filas de ahorro, 1425 digitales y 1002 de segmento. Es un evento de clonación distinto de la fecha de publicación de `C0`.
- **Periodos:** solo `period_1` con `MONTH_NUMBER` 10, 11 y 12 en `V_FACT_AHORRO_SELECCION` y `V_FACT_DIGITAL_SELECCION`; el snapshot `C0` (origen `B_C3`) reproduce los mismos meses. No se observan periodos auténticos adicionales en lo legible. `PC3_G9` y `PC3_E` no son visibles para `R_DEV_I2`.
- **Oráculo `C2`:** K01=1483; K02=12.411815097493037; K03=0.530488; K04=0.040956436237127046; K05=2.4133725296442687; K06=0.062500. Coincide con `V_PC4_KPI_CORTE` dentro de tolerancia flotante.
- **Grano:** ahorro 1795 filas y 1795 claves `(CLIENTE_ID, PERIOD, MONTH_NUMBER, PRODUCT_CODE)`; digital 1426 filas y 1426 claves `(CLIENTE_ID, PERIOD, MONTH_NUMBER)`. K01 usa `DISTINCT` cliente/período/mes para evitar doble conteo por producto.
- **Regresión PIT:** `V_PC4_PIT_EXAMEN` tiene 3591 filas para 495 clientes (máximo 12 filas/cliente, promedio 7.25) y repite target por fila/producto; `V_PC4_PIT_EXAMEN_V2` tiene 495 filas y 495 clientes, 492 targets no nulos y 489 con m10 positivo. Los 495 clientes difieren en ahorro entre V1 filtrado a `C1` y V2; 20 clientes cambian el target. V2 es la vista utilizable para el dataset del examen.
- **Puente `C0 -> C1 -> C2`:** total 22273.4898 -> 22278.7771 -> 22279.2081; `m10` invariante; revisión histórica `m11=+0.431`; digital `+4.0`; reclasificación neta de segmento `0`.
- **Artefactos:** `sql/continuidad/01_inventario_cortes.sql`, `02_oraculo_kpi_c2.sql`, `03_regresion_pit_v1_v2.sql` y `04_puente_explicativo.sql`. La contribución I2 a B1 está en `docs/matrices/contribuciones/I2/B1_continuidad.csv`.

La referencia PC3 queda **PARTIAL** en B1: se contrasta por `C0_MANIFEST` y conteos, pero no hay lectura directa de `PC3_G9`/`PC3_E` con este rol. La versión exacta se identifica con la entrega PC3 del 2026-11-29: paquete de reproducibilidad con SHA-256 `9A3AAC5D…` (registro completo en el expediente privado), `B_C3` intento `L3` en estado `PUBLISHED` con marca 2026-11-22 22:17:17.320000 y zona no declarada en el CSV. No existe commit ni tag Git en las fuentes recibidas; el manifiesto de artefactos PC3 se verificó íntegro (18/18 hashes) y el paquete de handoff PC4 (146/146 hashes).
