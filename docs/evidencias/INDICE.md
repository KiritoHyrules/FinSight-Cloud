# Índice de evidencias, matrices e informe

Consolida el estado real de la entrega. Distingue lo verificado de lo pendiente, y lo público de lo privado. Última actualización: 2026-12-12.

## 1. Dónde vive cada evidencia

| Tipo | Dónde | Qué se publica |
|---|---|---|
| Identificadores completos (`run_id`, QID) | zona privada autorizada (`.private/`, fuera de Git) | prefijo de ocho caracteres en informe y matrices |
| Informes crudos de holdout y reportes | tablas de evidencia en `DEV_I1`, lectura solo I1 | resumen agregado y decisión |
| Artefacto congelado y snapshot | `M1_ARTIFACTS`, `M1_FREEZE` | `config_hash`, `model_version`, provenance |
| Pruebas | `tests/` en el repositorio | comando y resultado (`python -m unittest discover -s tests`) |
| Evidencia cloud | registros de ejecución y matrices | etapa, corte y resultado |
| Documento evaluado | `INFORME_FINAL_G9.docx` recibido del coordinador | se conserva privado; el Markdown del repo se sincroniza |

Regla aplicada: el repositorio público no lleva credenciales, account locators, identificadores completos, datos de entidad ni el DOCX original.

## 2. Evidencias verificadas

| Evidencia | Resultado | Dónde |
|---|---|---|
| Manifiesto y contenido de staging | 8 876 560 filas; 790 580 entidades; 0 nulos; 286 679 ceros; suma 27 878 375.5445 | `docs/matrices/B2_disponibilidad_temporal.csv`, informe §2 |
| Gate de calidad M1 | gate-2, 0 fallas | `DEV_I1.M1_GATE_PASSES`; registro de ejecución cloud |
| Congelación del artefacto | `config_hash 3d53685a…`, provenance `VERIFIED_AT_FREEZE_ONLY` | `M1_FREEZE`; registro de ejecución cloud |
| Evaluación reservada M1 | n=88 047, cobertura 0.992582, modelo 0.335440 vs persistencia 0.311903 | B3; informe §3 |
| Evaluación reservada M2 | 86 420 de 89 361; η² 0.285327 vs 0.086912; `config_hash bbd2d792…` | B3; `models/m2/frozen_config.py` |
| Publicaciones reales | M1 86 516 y M2 84 220 bajo `EXPERIMENTAL_ORDINAL`; 170 736 filas | B4/B7; informe §4 |
| PC3 · entrega y manifiesto | paquete 2026-11-29 SHA-256 `9A3AAC5D…`; `B_C3` `L3` `PUBLISHED`; manifiesto 18/18 | B1; informe §1.1/§1.5 |
| F2 · caso testigo | C0 2.8733, C1 3.1606, C2 3.5916; predictor C1; PIT V2 495/495, 3 nulos, 0 fugas | informe §2.10/§2.15; QID `01c90929…`, `01c9092a…` |
| A1 · auditoría R4 | hash 170 736/0 mismatches; control negativo PASS; frescura 7 991 min (>1 440, zona LA); cobertura M1 100 %, M2 95.5818 % y 100 % elegible | `docs/evidencias/A1_A2_monitoreo_I2.md`; QID `01c9091f…`, `01c90920…`, `01c90921…` |
| T1 · guarda previa | procedimiento por lote recompone `CANDIDATE/EXPERIMENTAL`; válido `PUBLISHED`; discrepante/nulo `VALIDATION_BLOCKED` con puntero intacto; desplegado en `DEV_I2` | `tests/test_publish_guard.py`; QID `01c90946…`, `01c90948…`, `01c9094c…` |
| T2 · frescura real | `AGE_MIN_PST 7 991`, `AGE_MIN_UTC 8 471`; código del tablero actualizado; visual `BLOCKED` por permisos de app | `app/finsight_dashboard.py`; `tests/test_dashboard_freshness.py`; QID `01c9094f…` |
| Pruebas del repositorio | 100 OK; 4 cuerpos de procedimiento compilan; M2 `bbd2d792…` | `tests/`, `tests/check_sql_procedures.py`, `models/m2/frozen_config.py` |

## 3. Matrices: estado y responsable

| Matriz | Responsable de consolidar | Estado |
|---|---|---|
| B1 continuidad | I2 | consolidada con entrega PC3 identificada; lectura directa PC3 `PARTIAL` |
| B2 disponibilidad temporal | I1 | actualizada con `available_at`, `cut_access_at`, `mature_at` y fuente que acredita |
| B3 comparación | I1 | 16 filas (12 de M1 y 4 de M2) con `limite_cronologico` |
| B4 publicación | I2 | consolidada; 12 filas |
| B5 aceptación | I3 | consolidada; 14 filas con F1–F9 y auditoría R4 |
| B6 decisión | I3 | consolidada; 4 filas (2 vigentes y 2 históricas) |
| B7 trazabilidad cloud | I2 | consolidada; 11 filas con auditoría R4 |
| Rúbrica de 20 indicadores | I1 | actualizada; marca solo lo que tiene evidencia |
| Registro de informe | I1 | consolidado en `docs/informe/INFORME_FINAL_G9.md` |
| Registro de ejecución cloud | I2 | consolidado en B7 y en el expediente privado |

## 4. Estructura del informe final

| Sección | Contenido | Estado |
|---|---|---|
| 00 portada | equipo, nombres, códigos UNI, sección, caso, plataforma, servicios | pendiente de datos de los integrantes; no se inventan |
| 01 continuidad y decisión | cadena de decisiones, corrección histórica, F1 y dos cadenas | consolidada |
| 02 preparación temporal | fuente, licencia, grano, cohortes, límites, inventario R2/R3 | consolidada con F2 `PARTIAL` |
| 03 comparación | M1 y M2, referencia, métricas, cobertura, errores, límite cronológico | consolidada |
| 04 publicación y tablero | pipeline, punteros, permisos, tablero y monitoreo | consolidada |
| 05 resultados y limitaciones | resultados, límites, evidencia faltante, próximos pasos | consolidada |
| Anexos | checklist A, registros B, r?brica y evidencia visual | consolidada; DOCX/PDF generados |

## 5. Qué falta y de quién depende

1. Portada con nombres, códigos UNI y sección — los tres integrantes.
2. Acceso efectivo del evaluador con una identidad distinta de la del propietario — I1/I3; hoy `BLOCKED`.
3. Alojamiento y enlace del `INFORME_FINAL_G9_CORREGIDO.pdf` (ya generado, 39 p?ginas) - I1.
4. F2 completa y disponibilidad histórica con fechas/madurez reales — depende de una fuente con `available_at`/`mature_at` y de I1.
5. C2.4/C3.3: tres ventanas calendáricas reales y una reserva nueva no consultada — requiere autorización de I1.
6. T2: despliegue y verificación visual de la frescura real en el tablero — I3; hoy `BLOCKED` porque la app es de `R_AUDITOR` y I2 solo tiene `USAGE`.

## 6. Cómo se verifica

```
python -m unittest discover -s tests
python tests/check_sql_procedures.py
python models/m2/frozen_config.py
```

El detalle de las siete observaciones del profesor, con estados técnicos y límites, está en `docs/evidencias/REMEDIACION_EF_G09.md`.
