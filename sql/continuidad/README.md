# continuidad

I2 · O1/F1. Inventario de cortes y objetos, oráculo independiente, regresión temporal y puente explicativo. **Solo lectura** de `PC4_G9_R20261206T160021`; sin DML/DDL ni cambios en PC3/PC4. Ejecutado el 2026-12-06 con la identidad de desarrollo de I2. QIDs y salidas completas en evidencia privada; este directorio solo conserva SQL reproducible y resumen sanitizado.

## Artefactos

| Archivo | Uso |
|---|---|
| `01_inventario_cortes.sql` | Contexto, puntero vigente, ciclo de publicación, `C0_MANIFEST`, periodos y filas por corte destino |
| `02_oraculo_kpi_c2.sql` | Oráculo independiente de K01–K06 para `C2`, con control de grano y sin doble conteo |
| `03_regresion_pit_v1_v2.sql` | Grano/repetición de `V_PC4_PIT_EXAMEN`, distribución de `V_PC4_PIT_EXAMEN_V2`, comparación cliente a cliente y consistencia del target |
| `04_puente_explicativo.sql` | Resumen y detalle del puente `C0 -> C1 -> C2` |

## Resultado verificado (resumen)

- Puntero vigente: `C2` / `ATT_SUB_CRASH`, `LOCK_VERSION=3`; publicación de `C2` con origen `C1`. Cortes `C0`, `C1`, `C2`.
- Periodos: solo `period_1` con `MONTH_NUMBER` 10, 11 y 12 en ambas selecciones; el snapshot `C0` (origen `B_C3`) reproduce los mismos meses. No se observan periodos auténticos adicionales en lo legible.
- Oráculo `C2`: K01=1483; K02=12.411815097493037; K03=0.530488; K04=0.040956436237127046; K05=2.4133725296442687; K06=0.062500. Concuerda con `V_PC4_KPI_CORTE` dentro de tolerancia flotante.
- Grano: ahorro 1795 filas y 1795 claves `(CLIENTE_ID, PERIOD, MONTH_NUMBER, PRODUCT_CODE)`; digital 1426 filas y 1426 claves `(CLIENTE_ID, PERIOD, MONTH_NUMBER)`. K01 usa `DISTINCT` cliente/período/mes para no contar productos múltiples.
- Regresión: `V_PC4_PIT_EXAMEN` tiene 3591 filas para 495 clientes (máximo 12 filas/cliente, promedio 7.25) y repite target por fila/producto; `V_PC4_PIT_EXAMEN_V2` tiene 495 filas y 495 clientes, 492 targets no nulos (489 con m10 positivo). Los 495 clientes difieren en ahorro entre V1 filtrado a C1 y V2; 20 clientes cambian el target. V2 es la vista utilizable.
- Puente: total `C0=22273.4898`, `C1=22278.7771`, `C2=22279.2081`; `m10` invariante; revisión histórica `m11=+0.431`; digital `+4.0`; reclasificación neta de segmento `0`.
- `PC3_G9`, `PC3_E` y `PC4_G9_SUB_R20261130T164948` no son visibles para `R_DEV_I2`; la referencia PC3 se contrasta por `C0_MANIFEST` (`B_C3 -> C0`) y queda como PARTIAL hasta verificación con acceso autorizado.

No incluir QIDs, credenciales, rutas privadas ni datos por cliente en este directorio.
