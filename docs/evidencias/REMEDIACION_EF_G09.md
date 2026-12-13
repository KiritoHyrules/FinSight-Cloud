# Remediación EF G9 · evidencia sanitarizada

**Rama:** `fix/ef-g09-remediacion-docente` · **Base:** `9da65d8` (main) · **Fecha de trabajo:** 2026-12-12/13 (PET).
**Alcance:** responder a las siete observaciones documentales del profesor con evidencia verificable o con la insuficiencia demostrada. No se reabre el holdout, no se reescriben resultados congelados y no se declara PASS por cambio de matriz.

> Este documento es el registro público sanitizado. Los QID completos, la clave del caso testigo, los hashes privados y las rutas de los insumos viven en el expediente privado autorizado (`.private/remediacion/`, ignorado por Git). No se incluyen credenciales, account locators, nombres de clientes ni resultados por entidad.

## 1. Estado por observación

| ID | Excel | Estado inicial docente | Acción | Esperado | Observado + versión | Estado técnico final | Evidencia verificable | Límite / siguiente acción |
|---|---|---:|---|---|---|---|---|---|
| C1.1 | G09!J2 | 0.5 | R1 | versión PC3 trazable | Entrega PC3 2026-11-29 identificada por paquete de reproducibilidad (SHA-256 `9A3AAC5D…`), `B_C3` intento `L3` `PUBLISHED` 2026-11-22 22:17:17.320000; manifiesto PC3 18/18 hashes y handoff PC4 146/146. No hay commit/tag Git en las fuentes recibidas. | **PARTIAL** | `baseline/README.md`; `docs/matrices/B1_continuidad.csv`; `docs/informe/INFORME_FINAL_G9.md` §1.1/§1.5; expediente privado | Falta lectura directa de `PC3_G9`/`PC3_E` con `R_DEV_I2`; el paquete queda verificado pero no se convierte en commit. |
| C2.2 | G09!J6 | 0.5 | R2 | disponibilidad histórica acreditada | Inventario por campo: `available_at`, `cut_access_at` y `mature_at` desconocidos o no aplicables en la fuente Kaggle; solo el caso PC4 tiene instantes de publicación C0/C1/C2. No se inventan fechas. | **PARTIAL** | `docs/matrices/B2_disponibilidad_temporal.csv`; `docs/informe/02_preparacion_temporal.md` §2.15; este documento §3 | La fuente no acredita fechas calendáricas de negocio, disponibilidad ni madurez. Se requiere evidencia externa o una fuente con `available_at`/`mature_at` reales. |
| C2.3 | G09!J7 | 0.5 | R2 | F2 real y diagnóstico | Caso testigo re-verificado en lectura: C0 `2.8733` (v1), C1 `3.1606` (v2), C2 `3.5916` (v3); el predictor seleccionado en C1 es `3.1606`, la corrección C2 no entra como predictor y el target sale de C2. PIT V2: 495/495 unidades, 3 targets nulos, 0 fugas. Los cinco adaptadores genéricos no se ejecutan como prueba real porque exigirían inventar `prediction_at`/ventanas. | **PARTIAL** | `docs/informe/02_preparacion_temporal.md` §§2.10, 2.15; `sql/datasets/diagnostics/README.md`; QID `01c90929…`, `01c9092a…` | F2 completo exige fechas de disponibilidad y particiones temporales demostradas; el caso testigo prueba la exclusión de una corrección, no la integridad temporal global. |
| C2.4 | G09!J8 | 0.5 | R3 | tres ventanas cronológicas válidas | Instantes con fecha verificada: 1 (C1 del caso PC4). Ventanas calendáricas posibles para el dataset Kaggle: 0. Etiquetas con `mature_at` verificado: 0. El protocolo `ORDINAL_B` separa cohortes 1–5 / 7 / 9 y es una prueba de población, no de calendario. | **PARTIAL** | `docs/informe/02_preparacion_temporal.md` §§2.4.1, 2.7, 2.15; `docs/informe/INFORME_FINAL_G9.md` §3.3 | No hay tres ventanas reales ni una reserva nueva. Cerrar exigiría fechas/versiones con disponibilidad y madurez y una ventana posterior no consultada, con autorización de I1. |
| C3.3 | G09!J11 | 0.5 | R3 | comparación equivalente y límite cronológico | M1 se compara con persistencia sobre la misma lista elegible y ventana ordinal; M2 se compara con `SIGN_REFERENCE` sobre la misma población/ventana. M1 no se compara contra M2. Persisten particiones no cronológicas. | **PARTIAL** | `docs/matrices/B3_comparacion_modelos.csv`; `docs/informe/03_comparacion_m1.md`; `docs/informe/03_comparacion_m2.md` | La equivalencia dentro del régimen ordinal está documentada; la generalización temporal no se acredita. Valores históricos de control: M1 MAE 0.335440 vs 0.311903 (88 047); M2 η² 0.285327 vs 0.086912 (86 420/89 361). |
| C4.4 | G09!J17 | 0.5 | R4/T1/T2 | guardas, reloj y alerta real | Hash: 170 736 filas, M1 86 516 / M2 84 220, 0 mismatches, 0 nulos, 0 estados inválidos, control negativo PASS. Guarda previa a la promoción implementada y probada en aislamiento: conjunto válido `PUBLISHED`; hash discrepante y hash nulo `VALIDATION_BLOCKED`, puntero y publicación intactos; procedimiento por lote desplegado en `DEV_I2`. Reloj: `published_at` 2026-12-07 08:24:38.466 NTZ; sesión Los Ángeles (UTC−8); 7 991 min actuales (>1 440) bajo la lectura soportada. Cobertura: M1 100 %; M2 95.5818 % (84 220/88 113) y 100 % sobre elegibles. Alerta real de frescura calculada y añadida al código del tablero. | **PASS técnico; T2 visual BLOCKED** | `sql/publicacion/04_procedimiento_publicacion.sql`; `tests/test_publish_guard.py`; `tests/test_dashboard_freshness.py`; `app/finsight_dashboard.py`; `docs/evidencias/A1_A2_monitoreo_I2.md`; QID `01c9091f…`, `01c90920…`, `01c90921…`, `01c9094c…`, `01c9094f…` | El tablero desplegado (`FINSIGHT_DASHBOARD`) es propiedad de `R_AUDITOR`; `R_DEV_I2` solo tiene `USAGE` y no puede alterar el stage. La verificación visual del T2 queda para I3. No se cambió `published_at` ni se republicó. |
| C5.3 | G09!J20 | 0.5 | R2/R5 | evidencia accesible y F1–F9 | Repositorio, matrices, informe y expediente privado disponibles; F2 sigue parcial. El acceso efectivo del evaluador no puede verificarse con una identidad distinta de la del propietario desde esta sesión. | **PARTIAL / acceso BLOCKED** | `docs/evidencias/INDICE.md`; este documento; `docs/informe/INFORME_FINAL_G9.md` §8 | Falta la identidad real del docente y una sesión autorizada distinta del propietario; no se simula acceso. |

## 2. R1 · continuidad exacta PC3 → PC4 → EF

- Paquete PC3 identificado: entrega del 2026-11-29; `paquete_reproducibilidad.zip` con SHA-256 `9A3AAC5D…` (registro completo en el expediente privado). No hay `.git`, commit ni tag en las fuentes recibidas; un hash de archivo no se presenta como commit.
- `evidencia/PC3_baseline/MANIFEST.md`: **18/18** hashes verificados contra los bytes extraídos. `MANIFEST_SHA256.json` del handoff PC4: **146/146** hashes verificados. Diferencias: ninguna.
- `P8_current_publication_b_c3.csv`: corte `B_C3`, intento `L3`, estado `PUBLISHED`, timestamp `2026-11-22 22:17:17.320000`, zona no declarada en ese CSV.
- `P8_summary.json`: `FACT_AHORRO` 2 964 filas / suma 22 273.4898; `FACT_DIGITAL` 1 425 / 3 437.469227272727; publicación atómica.
- Conciliación: se mantienen `B_C3` (PC3), `C0` heredado/clonado, `C1` histórico y `C2` corregido como referencias distintas. `C0_MANIFEST` enlaza `B_C3 → C0`. No se equiparan los KPI globales de PC3/PC4 con el ámbito gobernado U+V del tablero.
- Límite: `PC3_G9`/`PC3_E` no son visibles para `R_DEV_I2`; B1 mantiene `PARTIAL` en la lectura directa. No se recreó PC3 ni se modificó la línea base.

## 3. R2 · disponibilidad histórica y F2

### 3.1 Inventario antes de ejecutar

La fuente Kaggle expone meses ordinales, no fechas calendáricas. Para cada campo usado:

| Campo | Grano | Fecha de negocio | `available_at` | `cut_access_at` | `mature_at` | Instante de predicción | Fuente que acredita |
|---|---|---|---|---|---|---|---|
| `savings_index` (mes m) | entidad × cohorte × mes | mes ordinal m | desconocido | desconocido | no aplica (feature) | cierre del mes m (ordinal, asumido) | diccionario Kaggle; FAQ Q9/Q16; `CUT_KNOWLEDGE` PC4 |
| `target_savings` (mes m+1) | entidad × cohorte × mes | mes ordinal m+1 | desconocido | desconocido | **desconocido** (existencia sí; madurez no) | no aplica (etiqueta) | diccionario; FAQ Q16; `S08_pit_v2.json` |
| `period` | cohorte | mes del listado (ordinal) | no aplica | no aplica | no aplica | no aplica | FAQ Q9 |
| `month` | 1…12 | offset intra-cohorte | no aplica | no aplica | no aplica | no aplica | FAQ Q16 |
| `ID` | cliente-período | no aplica | no aplica | no aplica | no aplica | no aplica | FAQ Q17 |
| `attrition` | cliente | evento futuro t+n | desconocido | no aplica | no demostrable | no aplica | FAQ Q15 |
| atributos `customers` | cliente | t-0 | desconocido para m<12 | no aplica | no aplica | no aplica | `customers.csv`; diccionario |
| caso testigo PC4 | cliente × período × mes × producto | mes 11 ordinal | 2026-11-29 14:27:31.531 (C1) | 2026-11-29 14:27:31.531 (C1) | no aplica (feature) | 2026-11-29 14:27:31.531 (C1) | `CUT_KNOWLEDGE`; consulta R2 2026-12-12 |

No se sustituyen fechas desconocidas por `CURRENT_TIMESTAMP`, fecha de descarga, mes ordinal ni fecha de consulta.

### 3.2 Diagnóstico y F2

- Los cinco adaptadores de `d1_preflight.sql` están definidos, pero no se ejecutan como prueba real: el adaptador de predicciones exige `prediction_at` no nulo y no existe una fecha de predicción acreditada para el dataset. Asignarle una fecha ordinal o de consulta sería inventar evidencia. Se conserva como diagnóstico preparado, no como resultado.
- Caso testigo re-verificado (lectura, 2026-12-12): clave enmascarada; C0 versión 1 `2.8733` / hash `4a23e320`; C1 versión 2 `3.1606` / `02ff4844`; C2 versión 3 `3.5916` / `6cf3d7a6`. El predictor seleccionado en C1 es `3.1606`; la corrección C2 no entra como predictor. QID `01c90929…`.
- PIT V2: 495 filas / 495 unidades; 3 targets nulos; 0 filas con `FECHA_DISPONIBLE > INSTANTE_PREDICCION`. Para el caso testigo: `AHORRO_DISPONIBLE=3.1606`, `RESULTADO_FUTURO=3.0526`, `TARGET_CAIDA_M12=1`, `FECHA_DISPONIBLE = INSTANTE_PREDICCION = 2026-11-29 14:27:31.531`. QID `01c90929…` / `01c9092a…`.
- F2 permanece **PARTIAL**: se acredita la exclusión de una corrección tardía en un instante real, pero no la disponibilidad de negocio ni la madurez de etiquetas para todo el dataset, ni tres particiones temporales reales.
- No se accedió a la prueba reservada ni se expusieron etiquetas/valores TEST.

## 4. R3 · cronología y comparación equivalente

- **Instantes con fecha verificada:** 1 (C1 del caso PC4). **Ventanas calendáricas reales para Kaggle:** 0. **Etiquetas con `mature_at` verificado:** 0.
- Protocolo conservado: `ORDINAL_B` — TRAIN cohortes 1–5, meses 1–11; VALIDATION cohorte 7, `m11→m12`; TEST cohorte 9, `m11→m12` (M1). M2 usa ventanas de tres meses y asignación descriptiva. La separación es por cohortes; los IDs son seudónimos por cohorte y no enlazan personas entre cohortes.
- La distancia ordinal `+1` entre fases es una inferencia de contigüidad mensual, no una fecha acreditada. Un split aleatorio, fechas artificiales o una asignación 1..9 no resuelven la insuficiencia.
- Comparación equivalente documentada: M1 vs persistencia sobre la misma lista elegible; M2 vs `SIGN_REFERENCE` sobre la misma población/ventana. M1 no se compara con M2. Los valores históricos se conservan como control, no como meta de mejora: M1 MAE TEST 0.335440 vs 0.311903 (88 047); M2 η² 0.285327 vs 0.086912 (86 420/89 361).
- No se reentrenó, no se abrió una nueva prueba y no se recortó TEST. Cerrar C2.4/C3.3 requeriría tres ventanas reales con cutoff y madurez, una ventana reservada nueva y autorización explícita de I1.

## 5. R4 · guardas A1 y monitoreo

- **Recomposición de hash:** `170 736` filas; M1 `86 516`, M2 `84 220`; `0` nulos, `0` mismatches, `0` estados inválidos; `2` publicaciones; tareas M1/M2 presentes. Control negativo aislado: mismo fixture con `result_num` 2.5→2.6 produce dos huellas distintas y detecta el cambio. No se modificó ninguna fila real. QID `01c9091f…`.
- La recomposición usa `'CANDIDATE','EXPERIMENTAL'` porque la huella se generó al registrar el candidato y se copia al publicar; usar `'PUBLISHED'` sería semánticamente incorrecto.
- **T1 · guarda previa a la promoción (implementada y ejecutada).** `04_procedimiento_publicacion.sql` recompone la huella de cada candidato del lote antes de insertar la publicación o mover el puntero. Si hay hash nulo o discrepante, escribe auditoría `PUBLISH_BLOCKED` y devuelve `VALIDATION_BLOCKED` sin tocar la publicación ni el puntero. Prueba aislada en `DEV_I2` con objetos `O2_T1_*`: conjunto válido → `PUBLISHED` (2 filas, puntero `abf3bdab…`, lock 6); hash discrepante y hash nulo → `VALIDATION_BLOCKED`, 0 filas publicadas, puntero sin cambios y auditoría `PUBLISH_BLOCKED`. Los objetos de prueba se eliminaron; las publicaciones reales siguen en M1 `75cb6f85…` (86 516) y M2 `0d08fa8b…` (84 220), lock 1. El procedimiento por lote se desplegó en `EXAMEN_G9.DEV_I2` (QID `01c9094c…`). Prueba local: `tests/test_publish_guard.py`.
- **Reloj:** `published_at = 2026-12-07 08:24:38.466` NTZ; sesión `America/Los_Angeles` (UTC−8), warehouse X-Small con `auto_suspend=60` y estado `SUSPENDED` al verificar. Al `2026-12-12 21:35:21` PST: 8 471 min si el NTZ ya fuera UTC; **7 991 min** si es hora de pared de Los Ángeles (interpretación soportada). Ambas superan 1 440 min: la publicación del 07/12 está vencida y A1 debe alertar. El valor histórico de 57 min era una medición puntual del 2026-12-07 que asumió UTC; no es el estado actual. No se actualizó `published_at`. QID `01c90920…`, `01c9094f…`.
- **Cobertura:** M1 `86 516/86 516 = 100 %`; M2 `84 220/88 113 = 95.5818 %`; M2 `84 220/84 220 = 100 %` sobre elegibles con tres meses; participaciones `INDEX_LOW 0.349181`, `INDEX_MID 0.319592`, `INDEX_HIGH 0.331228`. No se usa el denominador de M2 para afirmar cobertura M1. QID `01c90921…` / `01c90922…`.
- **Acceso indebido efectivo:** se conserva la evidencia previa de `R_AUDITOR` (sin `SELECT` sobre tablas internas, candidatos u operativo; `V_O2_PUBLISHED_OPERATIVE` en 0 filas). No se intentó con `R_DEV_I2`.

### T2 · frescura real en el tablero

- La consulta de frescura real devuelve `PUBLISHED_AT = 2026-12-07 08:24:38.466`, `AGE_MIN_PST = 7 991`, `AGE_MIN_UTC = 8 471`, `SESSION_TS = 2026-12-12 21:35:21.307 −08:00`; la sesión actual es `America/Los_Angeles` (QID `01c9094f…`). El umbral es 1 440 min: **ambas lecturas son violación real**.
- `app/finsight_dashboard.py` incorpora `REAL_FRESHNESS_QUERY` y `show_real_freshness`: muestra la edad real, el umbral, la acción y el responsable; separa la zona histórica soportada (Los Ángeles) de la zona de la sesión actual y muestra la lectura alternativa si el NTZ se interpretara como UTC. La alerta controlada F7 (1 500 min) se conserva como sección separada. No se actualiza `published_at` ni se republica.
- **Bloqueo de despliegue/verificación visual:** `EXAMEN_G9.DEV_I3.FINSIGHT_DASHBOARD` es propiedad de `R_AUDITOR`; `R_DEV_I2` solo tiene `USAGE` y no accede al stage `FINSIGHT_DASHBOARD_SRC`. No se puede desplegar ni abrir el tablero con esta identidad. La verificación visual corresponde a I3; se registra como **BLOCKED por permisos**, no como fallo del cálculo.
- **Estado A1:** `PASS` técnico en hash, reloj, cobertura y guarda; la visualización desplegada del T2 queda `BLOCKED` hasta que I3 publique el cambio. F7 conserva su PASS histórico del caso controlado 1 500/1 440.

## 6. R5 · integración, accesos y reentrega

- **Regresión local:** `python -m unittest discover -s tests` → **100 OK**; `python tests/check_sql_procedures.py` → **4 cuerpos** compilan; `python models/m2/frozen_config.py` → `bbd2d792…`. Se actualizó `app/finsight_dashboard.py` con la frescura real; no se modificaron `models/` ni las publicaciones reales (M1 `75cb6f85…`, M2 `0d08fa8b…`, lock 1).
- **Documento efectivamente evaluado:** `INFORME_FINAL_G9.docx` recibido del coordinador; se conserva como original privado (hash en el expediente) y se usa para sincronizar el Markdown del repo. Se incorporaron al Markdown §1.5, el párrafo de asignación inestable de M2, la tabla de etapas con entorno/identidad y el anexo de evidencia visual. No se reemplaza silenciosamente el DOCX.
- **Acceso del evaluador:** **BLOCKED** hasta contar con la identidad real autorizada y una sesión distinta de la del propietario. No se simula acceso con otro rol. El repositorio público y el expediente privado están disponibles.
- **Informes individuales PC3/PC4:** se recibieron los informes grupales y el informe final del examen; los informes individuales por integrante no fueron provistos. Se registran como brecha del expediente.
- **PR de remediación:** https://github.com/KiritoHyrules/FinSight-Cloud/pull/41 (rama `fix/ef-g09-remediacion-docente`, base `main`). Queda sujeto a revisión de I1; no se hace auto-merge ni push directo a `main`.

## 6.1 Entregables finales

- `docs/informe/INFORME_FINAL_G9_CORREGIDO.docx`: generado desde el DOCX efectivamente entregado; portada, estructura, figuras, anexos y formato conservados; tablas B1/B2/B3/B5/B7 sincronizadas con los CSV canónicos; 39 páginas.
- `docs/informe/INFORME_FINAL_G9_CORREGIDO.pdf`: exportado con Word COM desde el DOCX corregido; 39 páginas; verificado por extracción de texto (T1/T2, `7 991`, `170 736` presentes).
- `.private/remediacion/EXPEDIENTE_EF_G09_20261213.zip`: 67 archivos, manifiesto `MANIFEST_SHA256.json`; SHA-256 del ZIP `70a4cee8…`; fuera de Git.
- `tests/test_publish_guard.py` y `tests/test_dashboard_freshness.py`: 3 + 2 pruebas nuevas; suite total **100 OK**.
- PR #41 actualizado con el SHA final y las pruebas registradas; sin merge ni auto-merge.
- El DOCX/PDF corregido queda ignorado por `.gitignore` (`*.docx`, `*.pdf`) y no se publica en GitHub.

## 7. Reproducción y límites

- Se escribió únicamente en el espacio propio `EXAMEN_G9.DEV_I2`: objetos de prueba `O2_T1_*` (creados y eliminados) y el procedimiento por lote `O2_PUBLISH_PUBLICATION` con la guarda. No se republicó, no se actualizaron timestamps y no se modificaron publicaciones reales, punteros, PC3/PC4 ni objetos heredados.
- El warehouse se suspendió por `auto_suspend=60`; no se aumentó tamaño ni se habilitó facturación. I2 confirmó saldo y vigencia del trial antes de las consultas de solo lectura.
- QID completos, SQL exacto/hash, parámetros, contexto y salidas completas están en `.private/remediacion/`; aquí solo se publican prefijos y agregados.
- Este documento no asigna nota ni declara aprobación del profesor. Los estados técnicos son conclusiones de evidencia, no la calificación oficial.
