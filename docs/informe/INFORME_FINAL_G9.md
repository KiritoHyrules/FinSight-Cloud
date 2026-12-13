# FinSight Cloud — Informe final del examen integrador

**Curso:** Sistema de Inteligencia de Negocios · SI 807-U · Ciclo 2026-B
**Evaluación:** Examen final integrador — Operación de BI y analítica predictiva en la nube
**Docente:** Dr. Ing. Hilario Aradiel Castañeda
**Fecha oficial de entrega:** 14 de diciembre de 2026

| Campo de portada | Valor |
|---|---|
| Equipo | Grupo 9 |
| Integrantes | **PENDIENTE** (nombres completos de los tres) |
| Códigos UNI | **PENDIENTE** (uno por integrante) |
| Sección | **PENDIENTE** |
| Caso | Continuidad del caso PC3/PC4: comportamiento de ahorro sobre `liabilities.product_1` del dataset BBVA (Kaggle v1) |
| Plataforma | Snowflake (`EXAMEN_G9`), Streamlit in Snowflake, GitHub |
| Servicios de BI y modelado | Vistas y procedimientos Snowflake, Snowpark Python, Streamlit, oráculo SQL de continuidad |

> Los campos marcados **PENDIENTE** no se inventan: dependen de datos administrativos de los integrantes y se incorporan antes de la exportación final. El inventario exacto está en §8.

---

## Resumen ejecutivo

FinSight Cloud integra la continuidad analítica de PC3/PC4 con dos modelos construidos, evaluados y publicados en la nube. El resultado central es honesto y verificable:

- **M1** (predicción cuantitativa del índice de ahorro, horizonte `P1M`) se ajustó y evaluó en Snowflake, se congeló antes de abrir la prueba reservada y se puntuó **una sola vez** sobre 88 047 entidades. **No supera a la persistencia** (MAE 0.335440 contra 0.311903). Se conserva como resultado experimental metodológicamente válido y **no se recomienda para uso operativo**.
- **M2** (segmentación descriptiva, `ASSIGN`) se congeló y evaluó sobre cohortes separadas; cumplió el criterio pre-registrado de separación (0.285327 contra 0.086912 en la prueba reservada) y se publica como **segmentación experimental descriptiva**, no como predicción supervisada de un resultado futuro.
- Ambos resultados se publicaron en un canal experimental gobernado (170 736 filas) y se consumen desde un tablero que separa lo descriptivo de lo experimental, con ámbitos de acceso aplicados **antes** de agregar y exportar.

---

## 1. Continuidad y decisión

### 1.1 Línea base PC3/PC4 y qué hereda el examen

La solución parte de los entregables de PC3 (fuentes, ETL/ELT, modelo dimensional, seis KPI y tablero) y PC4 (cortes auditables, controles de publicación, perfiles y vista histórica). El examen **no reconstruye** lo heredado: lo conserva y lo extiende.

| Componente heredado | Tratamiento en el examen | Evidencia |
|---|---|---|
| Corte vigente y cortes históricos PC4 | Se conserva la referencia; C1 histórico y C2 corregido se leen desde la capa publicada | `docs/matrices/B1_continuidad.csv`; `docs/informe/01_continuidad_y_decision.md` |
| Seis KPI descriptivos | Se preservan y se leen desde la vista gobernada por ámbito | `docs/informe/05_resultados_limitaciones.md` §F8 |
| Tablero PC3 | Se reemplaza por la app `app/finsight_dashboard.py` sobre la capa publicada | `app/DASHBOARD_F5_A3.md` |
| Perfiles de acceso PC4 | Se extienden a las salidas analíticas con ámbitos `full` y `segment` | `docs/handoff/M1_scoring_handoff.md`; verificadores en `sql/m2/20_verify_savings_interface.sql` |
| Prueba reservada | Se mantiene separada hasta congelar protocolo | `docs/informe/03_comparacion_m1.md`; `sql/m1/41_freeze.sql` |
| Entrega PC3 y manifiesto | Se identifica la entrega PC3 del 2026-11-29 (paquete de reproducibilidad SHA-256 `9A3AAC5D…`; `B_C3` intento `L3` en estado `PUBLISHED`) y se verifican 18/18 hashes del manifiesto. No hay commit ni tag Git en las fuentes recibidas. | `evidencia/PC3_baseline/MANIFEST.md`; `P8_current_publication_b_c3.csv`; `P8_summary.json`; `baseline/README.md` |

La versión exacta de PC3 se acredita por el paquete de entrega, su manifiesto y la marca de publicación de `B_C3`, no por un SHA de Git: un hash de archivo no es un commit. La lectura directa de `PC3_G9`/`PC3_E` sigue sin estar disponible para `R_DEV_I2`; por eso B1 mantiene `PARTIAL` en ese punto aunque el paquete quede verificado. El paquete de handoff PC4 también se verificó íntegro (146/146 hashes).

### 1.2 Los seis KPI descriptivos vigentes

Versión vigente del tablero: **`cb5c889`**. Ámbito gobernado **U+V**, `period_1`.

| KPI | Significado | C1 (histórico) | C2 (corregido) |
|---|---|---:|---:|
| K01 | Claves distintas entidad × período × mes | 6 | 6 |
| K02 | Índice de ahorro medio | 4.33672222 | 4.38461111 |
| K03 | Proporción de pares con caída del ahorro | 0.5 | 0.5 |
| K04 | Variación relativa media (negativa = caída) | -0.01708536 | -0.07503620 |
| K05 | Índice digital medio | 1.80159091 | 2.24127273 |
| K06 | Caída con hábito digital alto | 0 | 0 |

**Lectura**: la corrección entre cortes no cambia la proporción de caídas (K03 = 0.5 en ambos) pero profundiza la caída media (K04 pasa de -0.0171 a -0.0750). Eso es exactamente lo que una corrección de datos debe mostrar: la misma dirección, magnitud distinta.

**Advertencia de población**: el universo descriptivo de `period_1` tiene **6 claves**. **No** es la población de los modelos (cohorte 7). No se atribuye ningún resultado de M1/M2 a esas seis entidades.

### 1.3 Conciliación F1

F1 exige conciliar dos KPI entre cálculo independiente, SQL y tablero, y reproducir el corte previo y el corregido conservando la salida histórica.

- Oráculo independiente: `sql/continuidad/02_oraculo_kpi_c2.sql` (`baseline/README.md` registra K01–K06 del corte C2).
- Conciliación de K03/K04 entre oráculo, SQL y tablero: diferencia absoluta máxima **2.93e-9** frente a tolerancia **1e-6**, en ambos cortes y con desglose mensual.
- Artefactos reproducibles rescatados: `tests/F1/oraculo_ambito_completo.sql` y `tests/F1/conciliar.py`.
- Evidencia de aceptación: filas F1 de `docs/matrices/B5_aceptacion.csv`; capturas y QID en la evidencia restringida de I3 (`F6-restricted-cb5c889`, `FIN-I3-U2-LIVE-`).

**Estado: F1 acreditada.** No se declara más de lo medido: la conciliación cubre K03/K04 y los seis KPI contra SQL; no cubre una validación estadística de los KPI.

### 1.4 La decisión que estructura el resto

Se decidió **no reajustar** contra la prueba reservada y **no promover** un modelo que pierde contra su referencia. Esa decisión, tomada antes de abrir TEST, es la que da valor metodológico al resultado negativo de M1.

### 1.5 Dos cadenas completas de trazabilidad

El enunciado exige dos cadenas desde la fuente y su versión hasta el KPI o la predicción y la acción esperada. Son dos cadenas **distintas** y no comparten población.

**Cadena A — descriptiva (PC3/PC4 → KPI → acción).**

| Eslabón | Artefacto y versión |
|---|---|
| Fuente | Hechos de ahorro y digital de PC3/PC4 en `PC4_G9_R20261206T160021.ANALYTICS`; entrega PC3 del 2026-11-29 (paquete de reproducibilidad SHA-256 `9A3AAC5D…`; sin commit/tag Git en las fuentes) |
| Cortes | `B_C3` de PC3 (intento `L3`, `PUBLISHED`, 2026-11-22 22:17:17.320000, zona no declarada en el CSV); `C1` histórico y `C2` corregido de PC4, identificados en SQL por `CUT_ID` y en el tablero por el selector «Corte BI» |
| Capa analítica | `V_PC4_KPI_CORTE_ACL` con ámbito gobernado U+V y `period_1` |
| KPI | Los seis KPI de §1.2, conciliados a 2.93e-9 |
| Acción | Revisión diagnóstica del comportamiento del ahorro, registrada en B6 |

**Cadena B — predictiva (fuente → modelo → publicación → acción).**

| Eslabón | Artefacto y versión |
|---|---|
| Fuente | `liabilities.csv`, Kaggle `jcrb22/data-banco-bbva` v1 (ODbL 1.0) |
| Ingesta | Manifiesto `m1-liab-v1`, SHA-256 `81070218…`, 8 876 560 filas en `M1_STG_SAVINGS` |
| Modelo | M1 congelado `m1-ols-m1-liab-v1-3d53685af1f9-m1-fit-2`, `config_hash 3d53685a…` |
| Publicación | `EXPERIMENTAL_ORDINAL`, 86 516 resultados, `publication_id 75cb6f85…` |
| Consumo | `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` → tablero, sección «Publicaciones experimentales» |
| Acción | Decisión de C1 en B6, con M1 como experimental y la persistencia como referencia |

**Período y segmento de control.** El enunciado pide verificar un período o segmento de control. Lo acreditado es: **control de segmento** por la comparación entre el perfil restringido (U) y el completo (U+V), que excluye V en pantalla, detalle y exportación (F6); y **control de período** por el desglose de los meses 11 y 12 dentro de `period_1` (figuras 5 y 6). **No** hay un período de control independiente del corte acreditado, y no se declara.

---

## 2. Preparación temporal

### 2.1 Unidad, instante, ventana y horizonte

| Elemento | M1 | M2 |
|---|---|---|
| Unidad de análisis | Entidad × cohorte × mes de predicción | Entidad × cohorte × mes de asignación |
| Clave lógica | `(model_task, model_version, entity_key, axis_version, prediction_cohort, prediction_month, horizon)` | Igual |
| Instante | Ordinal: cohorte y mes; `prediction_at = NULL` | Ordinal; `prediction_at = NULL` |
| Ventana de observación | Mes `m` (índice de ahorro) | `[m−2, m−1, m]` consecutivos |
| Horizonte | `P1M` (mes siguiente de la misma cohorte) | `ASSIGN` (asignación descriptiva) |
| Corte de datos | `m1-liab-v1`, corte `m1-scoring-ordinal-cohort7-month11-v1` | `m2-savings-ordinal-v1` |
| Objetivo | Índice de ahorro del mes siguiente | Segmento descriptivo (`SEGMENT`) |

**Por qué ordinal y no calendario**: las fuentes no acreditan fecha de negocio ni disponibilidad histórica verificable. Inventar una fecha habría convertido una limitación en un dato falso. El eje ordinal es explícito, versionado (`axis_version = 'ordinal-cohort-month/v1'`) y entra en la clave y en la huella.

### 2.2 Dataset, linaje y calidad

| Elemento | Valor |
|---|---|
| Fuente | `liabilities.csv`, Kaggle `jcrb22/data-banco-bbva` v1 (ODbL 1.0, atribución) |
| Columna derivada | `product_1` = saldo mensual promedio de ahorros, escalado 0–5 |
| Extracción | `period_1…9` × `month_1…12`; proyección a `period`, `month`, `ID`, `product_1` |
| Filas cargadas | **8 876 560** |
| Entidades | **790 580** |
| Nulos de ahorro | **0** |
| Ceros observados | **286 679** |
| Suma de control | **27 878 375.5445** |
| Identificadores repetidos entre cohortes | **0** |
| Manifiesto | `m1-liab-v1`, SHA-256 `81070218…56d1` |

La puerta de calidad (gate-2) verificó estructura, conteos por período, unicidad de clave, nulos, ceros, negativos y correspondencia con el manifiesto: **0 fallas**. La huella de contenido se recalculó contra la tabla viva, no solo contra el hash registrado, porque un hash de manifiesto no prueba el contenido de una tabla mutable.

**Por qué importa**: distinguir ausencia (sin fila), nulo y cero observado es lo que evita que un modelo aprenda que "no tener cuenta" es "tener saldo cero". El diseño conserva el cero y excluye la ausencia, contándola.

### 2.3 Particiones y madurez

| Fase | Cohorte(s) | Meses | Uso |
|---|---|---|---|
| TRAIN | 1–5 | 1–11 | Ajuste de parámetros |
| VALIDATION | 7 | 11 | Elección de configuración y criterio |
| TEST reservada | 9 | 11 | Evaluación final, una sola vez |

La separación es **por cohortes**, no por calendario. Es una prueba fuera de muestra de población, no una prueba de generalización temporal: los meses de calendario se solapan entre cohortes y la disponibilidad histórica no está acreditada. Este límite se declara, no se disimula.

### 2.4 F2 — integridad temporal, estado parcial

- **Ejecutado**: inventario de solo lectura sobre las vistas PIT autorizadas; se acreditó **un único instante de predicción**, sin `mature_at`, y un **caso testigo** de corrección: el corte anterior excluye la corrección tardía y el posterior la recupera.
- **No ejecutado**: `sql/datasets/diagnostics/d1_preflight.sql` con sus cinco adaptadores no está ligado a objetos autorizados ni se corrió en Snowflake. Sus resultados **no** son evidencia.
- **Estado: F2 parcialmente acreditada.** No se aprueba por conteo de filas y no se declara disponibilidad histórica.

---

## 3. Comparación de modelos

### 3.1 M1 — predicción cuantitativa (experimental)

| Elemento | Valor |
|---|---|
| Modelo | OLS univariado sobre `SAVINGS_LAG0`: `0.9011248169137838 · x + 0.3252297923311551` |
| Referencia | Persistencia (`lag0`), misma población y ventana |
| Criterio congelado | MAE del modelo estrictamente menor que la persistencia en VALIDATION |
| Artefacto | `m1-ols-m1-liab-v1-3d53685af1f9-m1-fit-2`, `config_hash 3d53685a…` |
| Provenance | `VERIFIED_AT_FREEZE_ONLY` (el ajuste histórico no registró huella de entrada; se verificó al congelar) |

| Fase | n | Modelo (MAE) | Persistencia (MAE) | Cobertura |
|---|---:|---:|---:|---:|
| VALIDATION | 86 194 | 0.310363 | **0.284464** | 1.000000 |
| TEST reservada (cohorte 9) | 88 047 | 0.335440 | **0.311903** | 0.992582 |
| TEST · POSITIVE_SAVINGS | 85 361 | 0.334498 | **0.320023** | 0.992466 |
| TEST · ZERO_SAVINGS | 2 686 | 0.365371 | **0.053834** | 0.996291 |

**Decisión**: `EXPERIMENTAL_BASELINE_PREFERRED`, declarada en VALIDATION y sostenida en la prueba reservada.

**Por qué es un resultado válido aunque pierda**: porque el criterio se fijó antes de mirar TEST, la prueba se abrió una sola vez y el resultado se reporta completo, incluido el segmento que más duele. Un modelo que pierde contra su referencia, medido con un protocolo honesto, es información útil: evita desplegar una predicción peor que no hacer nada.

**Dos errores con las variables explícitas.** Para cada fila de TEST: `x` = `SAVINGS_LAG0` (índice de ahorro observado en el mes de predicción), `y` = objetivo observado en el mes siguiente, `ŷ = 0.9011248169137838·x + 0.3252297923311551` y error absoluto `e = |ŷ − y|`. La persistencia estima `x`, con error `|x − y|`.

| Caso | `x` (SAVINGS_LAG0) | `y` (observado) | `ŷ` (M1) | `e` M1 | `e` persistencia |
|---|---:|---:|---:|---:|---:|
| A | 0 | 0.0 | 0.3252298 | 0.3252298 | 0.0 |
| B | 0 | 4.6355 | 0.3252298 | 4.3102702 | 4.6355 |

Ambos casos son del segmento `ZERO_SAVINGS`, donde `x = 0` por definición; por eso `ŷ` coincide con el **intercepto** en los dos. No es que el modelo "prediga la media": cuando el predictor es cero, la estimación queda fijada en 0.3252 y no se ajusta a la altura del objetivo. El caso A muestra el costo de ese piso (la persistencia acierta el cero); el caso B muestra que la persistencia también falla cuando el objetivo salta. El segmento de ceros (2 686 casos, 3 %) concentra el error de M1 y explica la brecha del MAE global: 0.365371 contra 0.053834.

**Uso**: experimental, como referencia negativa y como base reproducible. **No** se recomienda para decisión operativa.

### 3.2 M2 — segmentación descriptiva (experimental)

| Elemento | Valor |
|---|---|
| Modelo | Segmentación por índice COMPOSITE: `z(nivel) + z(cambio) − z(rango)` con escala congelada |
| Referencia | `SIGN_REFERENCE` (signo del ahorro en `m`) |
| Métrica | Separación η² en tres dimensiones estandarizadas |
| Criterio congelado | COMPOSITE > SIGN_REFERENCE **y** tres segmentos ≥ 5 % |
| Artefacto | `m2-savings-segmentation-v1`, `config_hash bbd2d792…`, recomputable con `models/m2/frozen_config.py` |
| Escala | `level_mean 3.201352133`, `change_mean 0.01573919292`, `range_mean 0.4693991381`; pesos `0.892597158 / 1.86407524 / 1.654288295`; cortes `-0.1845396022 / 0.9375271839` |

| Fase | n | COMPOSITE | SIGN_REFERENCE | Distribución |
|---|---:|---:|---:|---|
| VALIDATION (cohorte 7) | 84 220 | 0.286669 | 0.088372 | 34.92 / 31.96 / 33.12 % |
| TEST reservada (cohorte 9) | 86 420 de 89 361 | 0.285327 | 0.086912 | 35.62 / 33.14 / 31.23 % |

Cobertura de la reservada: **96.708855 %** (2 941 ventanas incompletas excluidas y contadas; cero filas fuera de alcance, cero claves nulas).

**Decisión**: candidato seleccionado bajo el criterio pre-registrado. **M2 queda experimental y descriptivo**: agrupa entidades por comportamiento reciente, no predice un resultado futuro ni acredita seguimiento individual.

**Comparación con la referencia**: la referencia de signo concentra ~97 % en un solo grupo, así que su separación es baja por construcción. La comparación es válida porque usa la misma población elegible y la misma ventana, pero **no** convierte a M2 en un modelo predictivo.

**Perfiles de segmento — qué está acreditado**. Lo único persistido en los artefactos es la **participación** de cada segmento (34.92 / 31.96 / 33.12 % en VALIDATION y 35.62 / 33.14 / 31.23 % en la reservada) junto con la separación η². Los perfiles cuantitativos por segmento —media de nivel, cambio y rango dentro de cada tramo— los calcula el SQL reservado (`models/m2/frozen_test_v2.sql`, CTE `profiles`) pero **no quedaron persistidos** en ningún artefacto ni en la evidencia integrada. Por eso **no se reportan**: inventarlos sería reconstruir un resultado que no está acreditado.

**Ejemplo de asignación inestable — no acreditado**. El enunciado pide dos ejemplos de error o asignación inestable. M1 aporta sus dos errores (§3.1). Para M2 **no hay un ejemplo por entidad persistido**: los artefactos solo guardan participaciones por segmento. Lo observable es el desplazamiento de participaciones entre cohortes al mismo mes relativo —`INDEX_LOW` 34.92 % → 35.62 % y `INDEX_HIGH` 33.12 % → 31.23 %—, que mide estabilidad descriptiva entre cohortes y **no** una reasignación individual. Se declara como brecha.

**Estabilidad: dos cosas distintas**. La comparación entre cohortes 7 y 9 al mismo mes relativo muestra que la separación se mantiene (0.286669 → 0.285327) y que las participaciones cambian de orden entre LOW y HIGH. Eso es **estabilidad descriptiva entre cohortes**, no estabilidad temporal posterior: no hay ventana posterior a la reservada ni etiquetas maduras que permitan medirla.

### 3.3 Qué no se comparó

No se comparó M1 contra M2: son tareas distintas con poblaciones y horizontes distintos. La rúbrica pide cada modelo contra su referencia, y eso es lo que se hizo.

**Ventanas y cronología (R3).** La comparación equivalente se sostiene dentro del régimen ordinal, no de un calendario acreditado:

- **Instantes con fecha verificada:** 1 (C1 del caso PC4). **Ventanas calendáricas reales para el dataset:** 0. **Etiquetas con `mature_at` verificado:** 0.
- **TRAIN** usa cohortes 1–5, meses 1–11; **VALIDATION** cohorte 7, `m11→m12`; **TEST** cohorte 9, `m11→m12` para M1. La distancia ordinal `+1` descansa en que los vintages sean mensuales consecutivos: es una inferencia, no una fecha.
- **M1 vs persistencia** se comparan sobre la misma lista elegible y ventana; **M2 vs `SIGN_REFERENCE`** sobre la misma población y ventana. **M1 no se compara con M2.**
- El TEST original (cohorte 9) ya fue observado; no se recorta, no se reutiliza como ciego y no existe una ventana reservada nueva. Un split aleatorio, fechas artificiales o una asignación `1..9` no resolverían la insuficiencia.
- **Qué faltaría para cerrar C2.4/C3.3:** tres ventanas reales con cutoff y no solapamiento indebido, etiquetas maduras al cutoff, una ventana posterior realmente no consultada y autorización explícita de I1. Sin eso, la decisión es **PARTIAL** con la limitación documentada; no se reentrena ni se abre otra prueba en este trabajo.
- **Valores históricos de control (no metas de mejora):** M1 MAE TEST 0.335440 vs persistencia 0.311903 (88 047); M2 η² 0.285327 vs 0.086912 (86 420 de 89 361).

---

## 4. Publicación y tablero

### 4.1 Flujo de publicación

```mermaid
flowchart LR
  A[Vistas de scoring M1 en DEV_I1] -->|artefacto congelado| B[O2 registro candidato]
  C[Vistas M2 V1 en DEV_I1] -->|artefacto congelado| B
  B --> D[O2 publicación por conjunto]
  D --> E[Puntero EXPERIMENTAL_ORDINAL por model_task]
  E --> F[V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL]
  F --> G[Tablero Streamlit owner-rights]
  D --> H[O2_OPERATION_AUDIT]
```

**Separación de estados**: candidato y publicado son objetos distintos. La promoción valida esquema, unicidad, cobertura, `use_status` y correspondencia de corte antes de mover el puntero. Reenviar la misma operación devuelve `IDEMPOTENT_NOOP` sin mutar nada; una operación inexistente devuelve `CANDIDATE_NOT_FOUND`; un objetivo de restauración inválido devuelve `RESTORE_BLOCKED`.

**Aislamiento de alcances**: `CONSUMER` (v0.1 operativo), `CONTROL` (fixture X0) y `EXPERIMENTAL_ORDINAL` (resultados de M1/M2) son punteros independientes. Un resultado ordinal no puede satisfacer el filtro de la vista operativa.

### 4.2 Resultados publicados

| Publicación | Entidades | `run_id` | `publication_id` |
|---|---:|---|---|
| M1 experimental | 86 516 | `RUN-M1-REAL-EXPORD-20261207` | `75cb6f85…` |
| M2 V1 experimental | 84 220 | `RUN-M2-REAL-EXPORD-20261207` | `0d08fa8b…` |
| **Total experimental** | **170 736** | — | — |

**Cobertura, con sus denominadores originales**: M1 publica 86 516 de 86 516 elegibles (100 % de publicación) y 86 516 de 88 113 entidades esperadas de la cohorte (98.19 %). M2 publica 84 220 de 84 220 (100 %) y 84 220 de 88 113 (95.5818 %). Son dos coberturas distintas —publicación frente a población esperada— y se reportan separadas.

**Qué son las 170 736 filas**: es la **suma de dos salidas de tarea** (86 516 de M1 y 84 220 de M2), no un conteo de personas. Ambas salen de la cohorte 7 y del mismo mes ordinal; M1 cubre la población completa del mes 11 de esa cohorte y M2 el subconjunto con tres meses consecutivos observados. No se afirma que sean conjuntos disjuntos ni se suman como si fueran entidades únicas: los identificadores son seudónimos por cohorte y no enlazan personas entre cohortes.

### 4.3 Tablero y ámbitos

El tablero (`app/finsight_dashboard.py`, versión `cb5c889`) corre con **derechos del propietario**: el visitante no necesita `SELECT` sobre las vistas, solo estar habilitado en `dashboard_access.json`, un archivo privado fuera de Git. Si falta o no coincide, **deniega antes de consultar**.

```mermaid
flowchart TD
  V[Identidad del visitante] --> J{dashboard_access.json}
  J -->|scope full + dos claves U,V| F[Ámbito U+V]
  J -->|scope segment + una clave| S[Ámbito U]
  J -->|sin coincidencia| X[Acceso denegado]
  F --> K[KPI gobernados desde V_PC4_KPI_CORTE_ACL con guardas]
  S --> KS[K03/K04 de su segmento, meses 11-12]
  F --> P[Publicaciones experimentales M1/M2]
```

Las consultas parten de vistas ACL y exigen, antes de agregar, que el hecho contenga **exactamente dos ámbitos** (U+V) y **cero filas ajenas**; el perfil restringido exige un solo ámbito. El detalle mensual y el CSV usan el mismo conjunto de claves.

**Separación en pantalla**: «KPIs descriptivos» (observado, por corte) y «Publicaciones experimentales» (modelos, con versión, horizonte y fecha). Cuando no hay publicación compatible, cada tarea muestra **«Predicción no disponible»** y el descriptivo sigue visible.

### 4.4 Seguridad y permisos efectivos

| Frontera | Estado |
|---|---|
| Consumidor de scoring → vistas M1 | `SELECT` sobre `V_M1_SCORING_INPUT` y `V_M1_FROZEN_COEFFICIENTS`; `period_9` inalcanzable por lista blanca |
| Consumidor de M2 → V1 | `SELECT` sobre `V_M2_SAVINGS_INPUT_V1` y metadata; V2 cerrada a ese rol |
| `R_AUDITOR` → V2 | Solo para la evaluación reservada; excluido de las tablas internas |
| Internos de M1 | Sin acceso a `M1_FEATURES`, `M1_LABELS`, métricas ni resultados reservados |

Los verificadores comparan el **conjunto exacto de pares rol-privilegio**, no un conteo de filas, y detectan privilegios de más, ausentes, duplicados y capacidad de delegación.

### 4.5 Decisiones reproducibles (B6)

Dos decisiones vigentes sobre `cb5c889`, ámbito U+V, `period_1`, cohorte 7 mes 11:

1. **C1** — K03 = 0.5, K04 = -0.01708536, M1 con índice medio estimado **3.221559** sobre 86 516. Acción: revisión diagnóstica del comportamiento del ahorro, con M1 experimental y persistencia como referencia.
2. **C2** — K03 = 0.5, K04 = -0.07503620, M2 con `INDEX_LOW` 29 408, `INDEX_MID` 26 916, `INDEX_HIGH` 27 896 sobre 84 220. Acción: revisión exploratoria priorizando `INDEX_LOW`, sin equivalencia poblacional con el KPI descriptivo.

Los CSV de ambas selecciones coincidieron con la pantalla. `B6` conserva además las decisiones anteriores sobre `210a05f` como registro histórico, claramente distinguibles por versión.

### 4.6 Monitoreo

A1 mide tres señales: **frescura** de la publicación vigente (umbral 1440 min), **cobertura** con denominador independiente (umbral 95 %) y **deriva de distribución de segmentos** (umbral 10 pp frente a participaciones de referencia). **No** mide desempeño predictivo: no hay etiquetas maduras fuera de la ventana reservada.

A2/F7 se demostró con un caso controlado de 1500 min contra el umbral de 1440: la alerta se persistió y el tablero la muestra con acción y responsable.

**Auditoría R4 y cierre T1/T2 (2026-12-12/13)**: la recomposición de `payload_hash` cubrió 170 736 filas con 0 mismatches y control negativo PASS (QID `01c9091f…`). La guarda **previa** a la promoción se implementó en el procedimiento por lote: recompone con `CANDIDATE/EXPERIMENTAL`, bloquea hash nulo o discrepante y deja publicación y puntero intactos. Se probó en aislamiento (`O2_T1_*`: válido `PUBLISHED`; discrepante/nulo `VALIDATION_BLOCKED`), se desplegó en `DEV_I2` y las publicaciones reales M1/M2 siguen intactas (QID `01c90946…`, `01c90948…`, `01c9094c…`). La zona de `published_at` se acreditó como sesión de Los Ángeles: la marca del 07/12 08:24:38.466 `TIMESTAMP_NTZ` acumula 7 991 min al 12/12 (u 8 471 min si se interpretara UTC), por encima de 1 440 min. La frescura real se calcula y muestra en el código del tablero; la verificación visual queda `BLOCKED` porque la app es propiedad de `R_AUDITOR` y `R_DEV_I2` solo tiene `USAGE`. Cobertura verificada: M1 86 516/86 516 = 100 %; M2 84 220/88 113 = 95.5818 % y 84 220/84 220 = 100 % sobre elegibles (QID `01c90920…`, `01c90921…`, `01c9094f…`).

---

## 5. Resultados, validación y limitaciones

### 5.1 Pruebas obligatorias F1–F9

| Prueba | Estado | Evidencia |
|---|---|---|
| F1 · Continuidad | **Acreditada** | Conciliación a 2.93e-9; `sql/continuidad/`; `tests/F1/` |
| F2 · Integridad temporal | **Parcial** | Caso testigo ejecutado; protocolo genérico no acreditado |
| F3 · Evaluación reproducible | **Acreditada** | `docs/informe/03_comparacion_m1.md` y `03_comparacion_m2.md`; `B3` |
| F4 · Inferencia y reenvío | **Acreditada** | `IDEMPOTENT_NOOP` sobre publicaciones reales; `O2_aceptacion_I2.md` §7 |
| F5 · Fallo y recuperación | **Acreditada** | Restauración gobernada, bloqueo y aceptación visual 11→10→11 |
| F6 · Seguridad | **Acreditada** | Dos sesiones reales U+V y U; V excluido en pantalla, detalle y exportación |
| F7 · Monitoreo | **Acreditada con T2 visual BLOCKED** | Alerta 1500/1440 mostrada; hash 170 736/0 mismatches y reloj auditado; guarda previa implementada/probada/desplegada; alerta real en código, visual pendiente de I3 |
| F8 · Uso decisional | **Acreditada** | Dos decisiones B6 con CSV coincidente y trazabilidad numérica |
| F9 · Ejecución integral cloud | **Acreditada** | `run_id` único enlaza candidato, publicado, auditoría y vista |

### 5.2 Matrices

- **B1 Continuidad**: `docs/matrices/B1_continuidad.csv` (10 filas).
- **B2 Disponibilidad temporal**: `docs/matrices/B2_disponibilidad_temporal.csv`.
- **B3 Comparación de modelos**: `docs/matrices/B3_comparacion_modelos.csv` (12 filas de M1 y **4 de M2**).
- **B4 Publicación**: `docs/matrices/B4_publicacion.csv` (12 filas).
- **B5 Aceptación**: `docs/matrices/B5_aceptacion.csv` (15 filas). Cubre las nueve pruebas F1–F9: F2 queda `PARTIAL`, F7 con T2 visual `BLOCKED`, y el resto acreditadas; conserva las filas históricas e intentos reales, incluida la aceptación previa de F8 sobre `210a05f`, la auditoría R4 y la guarda T1.
- **B6 Decisión**: `docs/matrices/B6_decision.csv` (4 filas: 2 vigentes y 2 históricas).
- **B7 Trazabilidad cloud**: `docs/matrices/B7_trazabilidad_cloud.csv` (13 filas).
- **Rúbrica de 20 indicadores**: `docs/matrices/rubrica_20.csv`.
- **Checklist A**: `docs/CHECKLIST_A.md`.

### 5.3 Limitaciones definitivas

1. **F2 parcialmente acreditada.** Hay caso testigo y un único instante PIT; no hay tres ventanas cronológicas ni disponibilidad histórica probada. Impacto: la separación temporal se sostiene en cohortes, no en calendario.
2. **Recomposición de `payload_hash` verificada** (170 736 filas, 0 mismatches, control negativo PASS). La guarda **previa** a la promoción quedó implementada en el procedimiento por lote, probada en aislamiento (válido publica; discrepante/nulo bloquea con puntero intacto) y desplegada; las publicaciones reales no cambiaron.
3. **Zona de `published_at` auditada** (sesión de Los Ángeles, UTC−8). Impacto: la publicación del 07/12 supera 1 440 min al 12/12 (7 991 min bajo la interpretación soportada; 8 471 si el NTZ se leyera como UTC), por lo que la frescura actual es una violación real; no se refresca el timestamp.
4. **M1 no supera a la persistencia.** Impacto: no debe usarse para decisión operativa; se conserva como referencia negativa reproducible.
5. **M2 es experimental y descriptivo.** Impacto: describe agrupamientos del comportamiento reciente; no predice un resultado futuro ni acredita seguimiento individual.
6. **Sin equivalencia poblacional acreditada** entre los KPI descriptivos (6 claves en `period_1`) y los modelos ordinales (cohorte 7). Impacto: los valores del tablero no se suman ni se comparan entre sí.
7. **Rendimiento no monitoreado.** Sin etiquetas maduras fuera de la ventana reservada, no se puede medir deriva de desempeño; A1 mide el flujo, no el modelo.
8. **T2 visual BLOCKED.** El cálculo real de frescura y el código del tablero están listos; la app `FINSIGHT_DASHBOARD` es propiedad de `R_AUDITOR` y `R_DEV_I2` solo tiene `USAGE`, así que la verificación visual corresponde a I3. No se cambió el timestamp ni se republicó para ocultar la alerta.

### 5.4 Conclusión

FinSight Cloud demuestra una cadena completa y verificable: datos versionados y medidos, protocolo temporal congelado antes de la prueba, dos modelos evaluados contra referencias en la nube, publicación gobernada con reenvío, guarda de integridad previa y recuperación, consumo con ámbitos aplicados antes de agregar, y monitoreo con alerta demostrada. La evidencia respalda **capacidad implementada** en toda la cadena y **capacidad acreditada** en F1, F3–F9, con F2 parcial y la verificación visual del T2 pendiente de permisos.

El resultado más valioso no es un modelo ganador: es que el proyecto **puede demostrar cuándo un modelo pierde** y sostener esa decisión con evidencia.

---

## 6. Anexo — Registro de ejecución cloud (seis etapas obligatorias)

Contrastado con las evidencias integradas. «Acreditada» significa que existe ejecución remota con identificador y artefacto; «parcial» que solo hay parte de la cadena.

| Etapa obligatoria | Servicio y recurso | Entorno | Identidad ejecutora | Identificador (prefijo) | Estado | Evidencia |
|---|---|---|---|---|---|---|
| 1. Ingesta y almacenamiento | Snowflake `EXAMEN_G9.DEV_I1`, `WH_PC4` | `DEV_I1` | rol de I1 | `01c8e7f8…` | **Acreditada**: 8 876 560 filas, manifiesto y gate-2 en 0 fallas | `docs/matrices/B2_disponibilidad_temporal.csv`; `sql/m1/10_ingest.sql` |
| 2. ETL/ELT y capa analítica | Snowflake | `DEV_I1` y capa PC4 | rol de I1 | `01c8e7fc…` | **Acreditada**: dataset construido y gate-2; capa analítica en `V_PC4_KPI_CORTE_ACL` | `sql/m1/20_dataset.sql`, `sql/m1/30_gate.sql`; `baseline/README.md` |
| 3. Datos para modelado | Snowflake | `DEV_I1` | rol de I1 | — | **Parcial**: particiones y madurez declaradas; F2 sin protocolo completo | Informe §2.3–2.4; `B2` |
| 4. Entrenamiento y evaluación | Snowflake | `DEV_I1` | rol de I1 (M1) y `R_AUDITOR` (M2) | `01c8e7fd…`, `01c8e7fe…`, `FIN-M2-RESERVED-V2-I3-` | **Acreditada**: M1 congelado y una reservada; M2 congelado y reservada única | `docs/informe/03_comparacion_m1.md` y `03_comparacion_m2.md`; `B3` |
| 5. Inferencia y publicación | Snowflake `DEV_I2` | `DEV_I2` | rol de I2 | `01c8ea1d…` | **Acreditada**: 170 736 filas, `IDEMPOTENT_NOOP`, bloqueo y restauración | `docs/evidencias/O2_aceptacion_I2.md` §7; `B4`, `B7` |
| 6. Tablero, pruebas y entrega | Snowflake / Snowsight | `DEV_I3` | propietario de la app y `R_AUDITOR` | `FIN-I3-U2-LIVE-` | **Parcial**: tablero y F1/F5/F6/F7/F8 aceptados; entrega y acceso del evaluador pendientes | `B5`; `app/DASHBOARD_F5_A3.md`; §8 |

## 7. Anexo — Figuras

Las capturas originales son evidencia privada de la dirección y **no** se publican en el repositorio. Este informe usa diagramas construidos a partir de la implementación (Mermaid) y referencias a la evidencia autorizada.

| Figura | Qué acredita | Dónde |
|---|---|---|
| 1. Arquitectura y flujo (Mermaid, §4.1) | Cadena publicación → puntero → vista → tablero | Este documento |
| 2. Ámbitos de acceso (Mermaid, §4.3) | Denegación por defecto y separación U+V / U | Este documento |
| 3. Capturas de tablero (privadas) | F1, F5, F6, F7 y F8 observados | Evidencia restringida `F6-restricted-cb5c889` y `F6-full-F8-cb5c889` |
| 4. CSV originales de F8 (privados) | Paridad pantalla/exportación | ZIP de CSV de la dirección |

## 8. Anexo — Pendientes para la entrega

| Pendiente | Responsable | Qué falta exactamente |
|---|---|---|
| Datos de portada | Los tres | Nombres completos, códigos UNI, sección, título definitivo y fecha |
| Enlaces finales | I1/I2 | Repositorio, informe alojado y demostración, con permisos verificables |
| Acceso del evaluador | I3 | Identidad habilitada y comprobación efectiva; vigencia al 14/12 |
| Exportación | I1 | DOCX corregido y PDF generados; alojamiento y enlaces finales pendientes |
| Evidencias visuales | I3 | Capturas sanitizadas o referencia a la evidencia restringida; el inventario de figuras está en §7 y §10 |
| Exportación DOCX | I1 | `INFORME_FINAL_G9_CORREGIDO.docx` generado desde el DOCX evaluado; portada, figuras, anexos y formato conservados |
| Exportación PDF | — | `INFORME_FINAL_G9_CORREGIDO.pdf` generado con Word (39 páginas) y verificado; pendiente alojamiento y enlace autorizado |

**Z1 no se declara terminado** mientras estos puntos dependan de terceros o de datos administrativos.

## 9. Anexo — Matrices B1 a B7 (entregables)

Las siete matrices se incluyen aquí además de sus CSV canónicos, para que el evaluador las lea sin salir del informe. El CSV es la fuente de verdad; estas tablas son su traslado literal.

### B1 · Continuidad

Fuente: `docs/matrices/B1_continuidad.csv` (archivo canónico; esta tabla es su traslado literal).

| entregable | version | corte | cambio_examen | criterio | resultado | evidencia_autorizada |
|---|---|---|---|---|---|---|
| Inventario y puntero de cortes PC4 | PC4 subsanada R20261206T160021 | C0/C1/C2 (vigente C2) | Solo lectura; sin promoción | Secuencia y publicación de cortes; puntero vigente | Verificado | sql/continuidad/01_inventario_cortes.sql; baseline/README.md; evidencia privada |
| Referencia PC3 (B_C3) | PC3 G9 entrega 2026-11-29 (paquete reproducibilidad SHA-256 9A3AAC5D…; sin commit/tag Git en las fuentes recibidas) | B_C3 | Sin promoción | Contraste B_C3->C0 vía C0_MANIFEST; manifiesto PC3 verificado 18/18 hashes | Verificado el paquete; PARTIAL la lectura directa (PC3_G9/PC3_E no visibles para R_DEV_I2) | evidencia/PC3_baseline/MANIFEST.md; P8_current_publication_b_c3.csv; P8_summary.json; informes PC3/PC4 en expediente privado; baseline/README.md |
| Oráculo KPI corte C2 | V_PC4_KPI_CORTE | C2 | Cálculo SQL independiente K01-K06 | Conciliación con tolerancia flotante y control de grano | Verificado | sql/continuidad/02_oraculo_kpi_c2.sql; QID en registro privado |
| Regresión PIT V1->V2 | V_PC4_PIT_EXAMEN vs V_PC4_PIT_EXAMEN_V2 | C1 predictores / C2 etiqueta | Reemplazo de vista histórica por V2 | V1 3591 filas/495 clientes; V2 495 filas; 20 targets distintos; V1 sobrecuenta | Verificado | sql/continuidad/03_regresion_pit_v1_v2.sql; baseline/README.md |
| Vista histórica y contrato PC4 | v2 | C1 predictores / C2 etiqueta | Sin promoción de SQL ni YAML | Verificar disponibilidad temporal y separación de etiquetas | Pendiente de verificación cloud | baseline/README.md; evidencia privada |
| Publicación y tablero PC4 | PC4 subsanada | Puntero vigente por confirmar | Sin promoción de procedimientos ni aplicaciones | Confirmar puntero vigente y acceso efectivo por perfil | Pendiente de verificación cloud | baseline/README.md; evidencia privada |
| Puente explicativo C0->C1->C2 | V_PC4_PUENTE_EXPLICATIVO | C0-C2 | Sin promoción | Deltas de ingesta y revisión histórica | Verificado | sql/continuidad/04_puente_explicativo.sql; evidencia privada |
| Publicación real M1+M2 V1 en EXPERIMENTAL_ORDINAL | m1-liab-v1; m2-savings-ordinal-v1 | Cohorte 7 / mes 11 | Sin tocar V2 ni period_9; coexistencia por model_task | Versionado y puntero por tarea; 170 736 filas publicadas | Verificado | docs/evidencias/O2_aceptacion_I2.md §7; sql/publicacion/10_publicacion_real_experimental_m1_m2.sql |
| Reconciliación de publication_id de X0 | RUN-X0-CONTROL-I3-20261207 (vigente) y RUN-X0-M1-T1-20261206 (inicial v0.1) | CONTROL | Reemisión por O2_RESET_CONTROL_X0; no confundir con predicción real | Un único publication_id vigente por run_id; IDs previos documentados y supersedidos | Reconciliado | docs/evidencias/O2_aceptacion_I2.md §8; .private/o2/RESUMEN_QIDS.md |
| Guardas de integridad de publicación | m1-liab-v1; m2-savings-ordinal-v1 | Cohorte 7 / mes 11 | Sin tocar V2 ni period_9 | Duplicados, nulos y conciliación; recomposición canónica de payload_hash (CANDIDATE/EXPERIMENTAL); guarda previa a la promoción | Verificado: 170736 filas, 0 mismatches, 0 nulos, 2 publicaciones, control negativo detecta cambio; guarda previa implementada y probada en aislamiento (válido PUBLISHED; discrepante/nulo bloqueado; puntero intacto) y desplegada | sql/publicacion/04_procedimiento_publicacion.sql; sql/publicacion/11_auditoria_payload_hash_ordinal.sql; tests/test_publish_guard.py; QID 01c9091f…, 01c90946…, 01c90948…, 01c9094c…; docs/evidencias/A1_A2_monitoreo_I2.md §Revalidación 2026-12-12 y §T1 |

### B2 · Disponibilidad temporal

Fuente: `docs/matrices/B2_disponibilidad_temporal.csv` (archivo canónico; esta tabla es su traslado literal).

| campo | fuente | unidad | fecha_negocio | available_at | cut_access_at | mature_at | instante_prediccion | corte | regla_inclusion | fuente_acredita |
|---|---|---|---|---|---|---|---|---|---|---|
| savings_index (mes m) | liabilities.csv, KaggleHub v1 (ODbL 1.0) | entidad x cohorte x mes; saldo mensual promedio escalado 0-5 | mes m de la cohorte (ordinal month 1..12; 12 = t-0) | desconocido (vintage de la cohorte, mes 12; sin fecha calendario) | desconocido (solo publicacion C0/C1/C2 del clon PC4) | no aplica (feature) | cierre del mes m (ordinal; asumido, no acreditado) | m1-liab-v1 | month <= m; nulo excluido y contado; cero observado se conserva | diccionario Kaggle; FAQ Q9/Q16; CUT_KNOWLEDGE PC4 |
| target_savings (mes m+1) | liabilities.csv, KaggleHub v1 | entidad x cohorte x mes | mes m+1 de la cohorte | desconocido (mismo vintage; existencia demostrable m+1 <= 12) | desconocido | desconocido (existencia si; madurez al ajuste no demostrable) | no aplica: es etiqueta | m1-liab-v1 | solo en ajuste/evaluacion; tabla M1_LABELS separada de features | diccionario; FAQ Q16; S08_pit_v2.json |
| period | liabilities.csv, KaggleHub v1 | cohorte | mes del listado del segmento objetivo (ordinal, sin fecha calendario) | no aplica | no aplica | no aplica | no aplica | m1-liab-v1 | clave de particion; nunca feature | FAQ Q9 |
| month | liabilities.csv, KaggleHub v1 | offset temporal | 1 = t-11 ... 12 = t-0 | no aplica | no aplica | no aplica | no aplica | m1-liab-v1 | eje temporal intra-entidad; nunca feature | FAQ Q16 |
| ID | liabilities.csv y customers.csv, KaggleHub v1 | cliente-cohorte | no aplica | no aplica | no aplica | no aplica | no aplica | m1-liab-v1 | clave tecnica; distinto por cohorte; nunca feature | FAQ Q17 |
| attrition | universe_train.csv, KaggleHub v1 | cliente | evento futuro t+n | desconocido | no aplica | no demostrable | no aplica | no aplica | excluida de M1; cohortes 7..9 sin etiqueta | FAQ Q15 |
| clientes sin fila de ahorro | customers.csv, KaggleHub v1 | cliente | t-0 | no aplica | no aplica | no aplica | no aplica | m1-liab-v1 | excluidos de la poblacion de M1: 18999 de 809579 (2.347%); ausencia, no cero | customers.csv; conteo PC4 |
| atributos estaticos de customers | customers.csv, KaggleHub v1 | cliente | t-0 | desconocido para un instante m < 12 | no aplica | no aplica | no aplica | no aplica | excluidos del regimen retrospectivo de M1 | customers.csv; diccionario |
| caso testigo PC4 · INDICE_AHORRO | PC4_G9_R20261206T160021.ANALYTICS.V_FACT_AHORRO_SELECCION | cliente x periodo x mes x producto (PRODUCT_1) | mes 11 ordinal | 2026-11-29 14:27:31.531 | 2026-11-29 14:27:31.531 | no aplica (feature) | 2026-11-29 14:27:31.531 | C0/C1/C2 | seleccion C1 = 3.1606; correccion C2 = 3.5916 no es predictor | CUT_KNOWLEDGE; consulta R2 2026-12-12; QID 01c90929… |

### B3 · Comparación de modelos

Fuente: `docs/matrices/B3_comparacion_modelos.csv` (archivo canónico; esta tabla es su traslado literal).

| modelo_o_referencia | ventana | poblacion | metrica | umbral | valor | segmento | n | ejecucion | decision | cobertura | limite_cronologico |
|---|---|---|---|---|---|---|---|---|---|---|---|
| M1 OLS SAVINGS_LAG0 | ORDINAL_B VALIDATION cohorte 7 m11->m12 | entidades con etiqueta madura; misma poblacion para modelo y referencia | MAE | modelo estrictamente menor que persistencia | 0.310363 | (todas) | 86194 | run 480791d8… | EXPERIMENTAL_BASELINE_PREFERRED | 1.000000 | ORDINAL_B: separacion por cohortes; sin fecha calendario ni madurez acreditada |
| M1 persistencia lag0 | ORDINAL_B VALIDATION cohorte 7 m11->m12 | entidades con etiqueta madura; misma poblacion para modelo y referencia | MAE | referencia de comparacion | 0.284464 | (todas) | 86194 | run 480791d8… | EXPERIMENTAL_BASELINE_PREFERRED | 1.000000 | ORDINAL_B: separacion por cohortes; sin fecha calendario ni madurez acreditada |
| M1 OLS SAVINGS_LAG0 | ORDINAL_B VALIDATION cohorte 7 m11->m12 | segmento POSITIVE_SAVINGS | MAE | modelo estrictamente menor que persistencia | 0.308819 | POSITIVE_SAVINGS | 83694 | run 480791d8… | EXPERIMENTAL_BASELINE_PREFERRED | 1.000000 | ORDINAL_B: separacion por cohortes; sin fecha calendario ni madurez acreditada |
| M1 persistencia lag0 | ORDINAL_B VALIDATION cohorte 7 m11->m12 | segmento POSITIVE_SAVINGS | MAE | referencia de comparacion | 0.291456 | POSITIVE_SAVINGS | 83694 | run 480791d8… | EXPERIMENTAL_BASELINE_PREFERRED | 1.000000 | ORDINAL_B: separacion por cohortes; sin fecha calendario ni madurez acreditada |
| M1 OLS SAVINGS_LAG0 | ORDINAL_B VALIDATION cohorte 7 m11->m12 | segmento ZERO_SAVINGS | MAE | modelo estrictamente menor que persistencia | 0.362053 | ZERO_SAVINGS | 2500 | run 480791d8… | EXPERIMENTAL_BASELINE_PREFERRED | 1.000000 | ORDINAL_B: separacion por cohortes; sin fecha calendario ni madurez acreditada |
| M1 persistencia lag0 | ORDINAL_B VALIDATION cohorte 7 m11->m12 | segmento ZERO_SAVINGS | MAE | referencia de comparacion | 0.050375 | ZERO_SAVINGS | 2500 | run 480791d8… | EXPERIMENTAL_BASELINE_PREFERRED | 1.000000 | ORDINAL_B: separacion por cohortes; sin fecha calendario ni madurez acreditada |
| M1 OLS SAVINGS_LAG0 | ORDINAL_B TEST RESERVADA cohorte 9 m11->m12 | entidades con etiqueta madura; misma poblacion para modelo y referencia | MAE | modelo estrictamente menor que persistencia | 0.335440 | (todas) | 88047 | run 39b49fbf… QID 01c8e7fe… | EXPERIMENTAL_BASELINE_PREFERRED | 0.992582 | ORDINAL_B: separacion por cohortes; sin fecha calendario ni madurez acreditada |
| M1 persistencia lag0 | ORDINAL_B TEST RESERVADA cohorte 9 m11->m12 | entidades con etiqueta madura; misma poblacion para modelo y referencia | MAE | referencia de comparacion | 0.311903 | (todas) | 88047 | run 39b49fbf… QID 01c8e7fe… | EXPERIMENTAL_BASELINE_PREFERRED | 0.992582 | ORDINAL_B: separacion por cohortes; sin fecha calendario ni madurez acreditada |
| M1 OLS SAVINGS_LAG0 | ORDINAL_B TEST RESERVADA cohorte 9 m11->m12 | segmento POSITIVE_SAVINGS | MAE | modelo estrictamente menor que persistencia | 0.334498 | POSITIVE_SAVINGS | 85361 | run 39b49fbf… QID 01c8e7fe… | EXPERIMENTAL_BASELINE_PREFERRED | 0.992466 | ORDINAL_B: separacion por cohortes; sin fecha calendario ni madurez acreditada |
| M1 persistencia lag0 | ORDINAL_B TEST RESERVADA cohorte 9 m11->m12 | segmento POSITIVE_SAVINGS | MAE | referencia de comparacion | 0.320023 | POSITIVE_SAVINGS | 85361 | run 39b49fbf… QID 01c8e7fe… | EXPERIMENTAL_BASELINE_PREFERRED | 0.992466 | ORDINAL_B: separacion por cohortes; sin fecha calendario ni madurez acreditada |
| M1 OLS SAVINGS_LAG0 | ORDINAL_B TEST RESERVADA cohorte 9 m11->m12 | segmento ZERO_SAVINGS | MAE | modelo estrictamente menor que persistencia | 0.365371 | ZERO_SAVINGS | 2686 | run 39b49fbf… QID 01c8e7fe… | EXPERIMENTAL_BASELINE_PREFERRED | 0.996291 | ORDINAL_B: separacion por cohortes; sin fecha calendario ni madurez acreditada |
| M1 persistencia lag0 | ORDINAL_B TEST RESERVADA cohorte 9 m11->m12 | segmento ZERO_SAVINGS | MAE | referencia de comparacion | 0.053834 | ZERO_SAVINGS | 2686 | run 39b49fbf… QID 01c8e7fe… | EXPERIMENTAL_BASELINE_PREFERRED | 0.996291 | ORDINAL_B: separacion por cohortes; sin fecha calendario ni madurez acreditada |
| M2 COMPOSITE (candidato) | VALIDATION cohorte 7, m=11 (ventana 9-11) | Entidades con m-2..m observados | Separación (eta², escala de entrenamiento) | Mayor que referencia y 3 segmentos >=5% | 0.286669 | INDEX_LOW 34.9%; INDEX_MID 32.0%; INDEX_HIGH 33.1% | 84220 | Snowflake WH_PC4, R_AUDITOR; QID pendiente | Seleccionado (EXPERIMENTAL) | 95.58% (84220/88113) | cohortes con ventana de 3 meses; asignacion descriptiva; sin fecha calendario |
| M2 SIGN_REFERENCE (referencia) | VALIDATION cohorte 7, m=11 (ventana 9-11) | Entidades con m-2..m observados | Separación (eta², escala de entrenamiento) | — | 0.088372 | POSITIVE_SAVINGS 97.0%; ZERO_SAVINGS 2.9% | 84220 | Snowflake WH_PC4, R_AUDITOR; QID pendiente | Referencia conservada | 95.58% (84220/88113) | cohortes con ventana de 3 meses; asignacion descriptiva; sin fecha calendario |
| M2 COMPOSITE (candidato) | RESERVED_FINAL_EVALUATION cohorte 9, m=11 (ventana 9-11) | Entidades con 3 meses consecutivos observados | Separación (eta², escala congelada) | Mayor que referencia y 3 segmentos >=5% | 0.285327 | INDEX_LOW 35.6249%; INDEX_MID 33.1439%; INDEX_HIGH 31.2312% | 86420 | Snowflake WH_PC4, R_AUDITOR; 2026-12-07 16:08:32 UTC | PASS del criterio; EXPERIMENTAL | 96.708855% (86420/89361) | cohortes con ventana de 3 meses; asignacion descriptiva; sin fecha calendario |
| M2 SIGN_REFERENCE (referencia) | RESERVED_FINAL_EVALUATION cohorte 9, m=11 (ventana 9-11) | Mismas entidades elegibles del candidato | Separación (eta², escala congelada) | — | 0.086912 | POSITIVE 97.0319%; ZERO 2.9681%; NEGATIVE 0% | 86420 | Snowflake WH_PC4, R_AUDITOR; 2026-12-07 16:08:32 UTC | Referencia conservada | 96.708855% (86420/89361) | cohortes con ventana de 3 meses; asignacion descriptiva; sin fecha calendario |

### B4 · Publicación

Fuente: `docs/matrices/B4_publicacion.csv` (archivo canónico; esta tabla es su traslado literal).

| operacion | corte_entrada | version_modelo | estado_candidato_o_publicado | id_ejecucion | accion | evidencia |
|---|---|---|---|---|---|---|
| X0 M1 control | TEST-C1 | demo-v1 | publicado | RUN-X0-CONTROL-I3-20261207 | publicacion control vigente | QID 01c8e9d4…; publication 14724a1a… |
| M1-A | EXP-M1-C1 | m1-liab-v1 | publicado (prueba) | RUN-EXP-COEX-M1A-20261207 | publish candidate | QID 01c8e9d1…; publication 2b9b513d… |
| M2-A | EXP-M2-C1 | m2-savings-ordinal-v1 | publicado (prueba) | RUN-EXP-COEX-M2-20261207 | publish publication (2 entidades) | QID 01c8e9d1…; publication 6924fbd0… |
| M1-B | EXP-M1-C2 | m1-liab-v1 | publicado (prueba) | RUN-EXP-COEX-M1B-20261207 | publish candidate (nueva version) | QID 01c8e9d1…; publication 8f5adc28… |
| M1-A restaurado | EXP-M1-C1 | m1-liab-v1 | puntero restaurado | RUN-EXP-COEX-M1A-20261207 | restore por modelo | QID 01c8e9d1… |
| M1 real ordinal | m1-scoring-ordinal-cohort7-month11-v1 | m1-ols-m1-liab-v1-3d53685af1f9-m1-fit-2 | publicado | RUN-M1-REAL-EXPORD-20261207 | publicacion real experimental 86516 filas | publication 75cb6f85…; operation op-e78d9538…; input_hash 1400263c…; QID 01c8ea18… |
| M2 V1 real ordinal | m2-savings-ordinal-v1 | m2-savings-segmentation-v1 | publicado | RUN-M2-REAL-EXPORD-20261207 | publicacion real experimental 84220 filas | publication 0d08fa8b…; operation op-7eb191bb…; input_hash f46028c4…; QID 01c8ea18… |
| M1 real reenvio | m1-scoring-ordinal-cohort7-month11-v1 | m1-ols-m1-liab-v1-3d53685af1f9-m1-fit-2 | no-op | RUN-M1-REAL-EXPORD-20261207 | resend idempotente | IDEMPOTENT_NOOP; puntero y lock sin cambio; QID 01c8ea1d… |
| M2 V1 real reenvio | m2-savings-ordinal-v1 | m2-savings-segmentation-v1 | no-op | RUN-M2-REAL-EXPORD-20261207 | resend idempotente | IDEMPOTENT_NOOP; puntero y lock sin cambio; QID 01c8ea1d… |
| X0 M1 inicial v0.1 | TEST-C1 | demo-v1 | publicado (historico) | RUN-X0-M1-T1-20261206 | publicacion inicial supersedida | publication 8a5ba7fb-b837-4193-b4eb-a418e70e48ed; QID 01c8e71a…; evidencia en .private/o2/RESUMEN_QIDS.md |
| X0 M1 reset intermedio | TEST-C1 | demo-v1 | publicado (historico) | RUN-X0-CONTROL-I3-20261207 | reset/republicacion intermedia | publication 5f5c1ba3…; QID 01c8e7f6…; docs/evidencias/O2_aceptacion_I2.md §8.2 |
| X0 M1 consumido por I3 | TEST-C1 | demo-v1 | publicado (historico) | RUN-X0-CONTROL-I3-20261207 | republicacion consumida | publication 1be659d7…; QID 01c8e826…; evidence/X0_consumo_i3.md; docs/evidencias/O2_aceptacion_I2.md §8.2 |

### B5 · Aceptación F1–F9

Fuente: `docs/matrices/B5_aceptacion.csv` (archivo canónico; esta tabla es su traslado literal).

| prueba | entorno | recurso_cloud | entradas | esperado | observado | estado | intento | enlace_autorizado |
|---|---|---|---|---|---|---|---|---|
| F7 | Snowflake | Monitoreo de frescura de I3 | Casos controlados de 0 min y 1500 min; umbral de 1440 min | Cero alertas en el caso normal y una alerta por exceso de umbral con acción y responsable | Cero alertas en el caso normal y una alerta persistida para 1500 min con acción correctiva y responsable I2 | PASS | Tercer intento · 2026-12-07 | tests/F7/README.md; intentos y referencias restringidas en contribuciones/I3/B5_aceptacion.csv. |
| F8 | Snowflake / Snowsight | FinSight Cloud · 210a05f | Sesión autorizada de ámbito completo; C1 y C2, period_1; cohorte 7, mes ordinal 11 | Dos selecciones, decisiones sustentadas en KPI y modelo, y un CSV coincidente por selección | El participante ejecutó ambas selecciones y confirmó que cada CSV coincidió con la pantalla. C1 sustentó una revisión diagnóstica con M1 y persistencia como referencia. C2 sustentó la revisión exploratoria de INDEX_LOW con M2 V1. Ambos modelos se mantuvieron como experimentales. | PASS | Sesión del participante · 2026-12-07 | B6_decision.csv; testimonio del participante en el hilo de coordinación. CSV descargados por el participante. |
| A3 visual en tablero | Snowflake / Snowsight | FinSight Cloud · 210a05f | Alerta de frescura persistida del caso controlado F7 | Mostrar edad observada, umbral, acción y responsable | El participante confirmó en el tablero 1500 min frente a 1440 min, acción correctiva visible y responsable I2. Se reutilizó la alerta existente. | PASS | Observación del participante · 2026-12-07 | Testimonio del participante en el hilo de coordinación; evidencia técnica previa de F7 en tests/F7/README.md. |
| F5 | Snowflake / Snowsight | FinSight Cloud y publicación gobernada O2 | C2, period_1, ámbito completo; cohorte 7; mes ordinal 11 → 10 → 11 | M1/M2 visibles en mes 11; predicción no disponible en mes 10 con seis KPI descriptivos estables; valores originales al volver al mes 11. Bloqueo, aislamiento y restauración respaldados por PR #22. | El participante confirmó M1/M2 en el mes 11, «Predicción no disponible» en el mes 10 con los seis KPI de C2 sin cambios, y el retorno de ambos modelos con sus valores originales. PR #22 documenta el bloqueo, la conservación de publicaciones reales y la restauración aislada de dos versiones. | PASS | Sesión autorizada · 2026-12-07 14:36, hora reportada por el participante | Capturas referidas por el participante en el hilo de coordinación (mes 10 y retorno al 11); https://github.com/KiritoHyrules/FinSight-Cloud/pull/22; docs/evidencias/O2_aceptacion_I2.md §§3,4,7,8; docs/evidencias/MANIFIESTO_GOBERNADO_P2.md. |
| F1 ámbito U | Snowflake / Snowsight | FINSIGHT_DASHBOARD · cb5c889 | Perfil restringido; C1/C2, period_1, meses 11–12 | Conciliar K03/K04 de oráculo, SQL, pantalla y CSV a 1e-6; desglose mensual consistente | Ambos cortes y cuatro desgloses conciliados. Máxima diferencia absoluta 2.93e-9. | PASS | Sesión restringida efectiva · 2026-12-07 | app/DASHBOARD_F5_A3.md; capturas, CSV y QID en evidencia restringida F6-restricted-cb5c889. |
| F1 | Snowflake / Snowsight | FINSIGHT_DASHBOARD · cb5c889 | C1 histórico y C2 corregido; period_1; ámbitos U y U+V | K03/K04 concilian con el oráculo independiente y el SQL; agregado y detalle concilian en cada ámbito | Las capturas de ambos cortes confirman los seis KPI del perfil completo. Los seis concilian con SQL, y K03/K04 con el oráculo. Desglose mensual conciliado en ambos perfiles. | PASS | Sesiones reales · 2026-12-07 | app/DASHBOARD_F5_A3.md; capturas de la sesión completa en evidencia restringida; QID en FIN-I3-U2-LIVE-. |
| F6 perfil restringido | Snowflake / Snowsight | FINSIGHT_DASHBOARD · cb5c889 | Identidad restringida; C1/C2, period_1, meses 11–12 | Totales y detalle de U; CSV con auth_segment_id de U y exclusión de V | Cuatro capturas y dos CSV verificados; pantalla, detalle y descarga coinciden con U; V excluido en ambos cortes. | PASS | Sesión restringida efectiva · 2026-12-07 | app/DASHBOARD_F5_A3.md; evidencia restringida F6-restricted-cb5c889. |
| F6 | Snowflake / Snowsight | FINSIGHT_DASHBOARD · cb5c889 | Sesiones de ámbito completo U+V y restringido U; C1/C2 | Perfil completo accede a U+V; restringido solo a U en pantalla, detalle y exportación | Pantalla, detalle y CSV de U+V concilian con SQL. Los artefactos del perfil restringido confirman acceso a U y exclusión de V en ambos cortes. | PASS | Dos sesiones reales · 2026-12-07 | app/DASHBOARD_F5_A3.md; capturas y CSV originales verificados para ambos perfiles. |
| F8 | Snowflake / Snowsight | FINSIGHT_DASHBOARD · cb5c889 | U+V, C1/C2, period_1, cohorte 7, mes ordinal 11 | Dos selecciones con KPI gobernados, modelos, decisiones en B6 y evidencia de exportación estática | Los dos CSV originales coinciden con los KPI gobernados, los filtros y los modelos experimentales de la sesión. Ambas decisiones quedaron registradas en B6. | PASS | Sesión completa efectiva · 15:22–15:32 PET, 2026-12-07 | B6_decision.csv; capturas, CSV originales y cotejo SQL en evidencia restringida F6-full-F8-cb5c889. |
| F2 | Snowflake (solo lectura) | Vistas PIT autorizadas y extracto medido | Instante de predicción acreditado; caso testigo de corrección tardía | Predictor oportuno conservado y corrección tardía excluida de la observación anterior | Un único instante PIT acreditado; el corte previo excluye la corrección y el posterior la recupera. Falta el protocolo genérico con sus cinco adaptadores, que no está ligado ni corrido | PARTIAL | Primera corrida · 2026-12-07 | docs/informe/02_preparacion_temporal.md §2.10; sql/datasets/diagnostics/README.md |
| F3 | Snowflake | EXAMEN_G9.DEV_I1 · ventanas reservadas de M1 y M2 | Artefactos congelados; cohorte 9 (M1) y cohorte 9 (M2); referencias congeladas | Reproducir las métricas de M1 y M2 y compararlas con sus referencias en la misma población | M1: 0.335440 frente a 0.311903 con cobertura 0.992582. M2: 0.285327 frente a 0.086912 con tres segmentos sobre el 5 % y 86 420 de 89 361 elegibles | PASS | Una evaluación reservada por modelo · 2026-12-07 | docs/informe/03_comparacion_m1.md; docs/informe/03_comparacion_m2.md; B3_comparacion_modelos.csv |
| F4 | Snowflake | EXAMEN_G9.DEV_I2 · O2_SCORING_PUBLISHED y puntero | Reenvío de la misma operación de M1 y de M2 V1 | Conservar unicidad, resultado válido y corte visible sin mutar la publicación | IDEMPOTENT_NOOP en ambos reenvíos; una publicación por tarea; puntero y lock_version sin cambio | PASS | Corrida real · 2026-12-07 | docs/evidencias/O2_aceptacion_I2.md §7; B4_publicacion.csv |
| F9 | Snowflake | Preparación, candidato, publicado, auditoría y vista | RUN-M1-REAL-EXPORD-20261207 y RUN-M2-REAL-EXPORD-20261207 | Un identificador enlaza las etapas remotas de preparación, inferencia, validación y publicación | Cada run_id enlaza las cuatro etapas con 86 516 y 84 220 filas respectivamente; un publication_id y un operation_id por tarea | PASS | Corrida real · 2026-12-07 | docs/evidencias/O2_aceptacion_I2.md §7; B7_trazabilidad_cloud.csv |
| F7 · A1 auditoría R4 | Snowflake | EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL; interfaces DEV_I1 | Publicaciones vigentes M1/M2; payload_hash; reloj UTC vs sesión LA; cobertura independiente; guarda previa | Hash 0 mismatches; control negativo detecta cambio; frescura actual >1440 min con acción I2; cobertura M1 100% y M2 95.5818% (84220/88113) / 100% elegible; guarda previa bloquea discrepante/nulo | Hash 170736 filas, 0 mismatches; M1/M2 presentes; control negativo PASS; frescura 7991 min (>1440) bajo zona LA acreditada; cobertura y shares verificados; guarda previa probada en aislamiento y desplegada; publicaciones reales intactas | PASS | Auditoría R4 + T1 · 2026-12-12/13; QID 01c9091f…, 01c90920…, 01c90921…, 01c90946…, 01c90948…, 01c9094c… | docs/evidencias/A1_A2_monitoreo_I2.md §Revalidación 2026-12-12 y §T1; sql/publicacion/04_procedimiento_publicacion.sql; sql/publicacion/11_auditoria_payload_hash_ordinal.sql; sql/publicacion/12_auditoria_reloj_publicacion.sql; sql/publicacion/13_auditoria_cobertura_a1.sql |
| T2 · frescura real en tablero | Snowflake / Streamlit in Snowflake | EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL; EXAMEN_G9.DEV_I3.FINSIGHT_DASHBOARD | Publicación vigente 2026-12-07 08:24:38.466 NTZ; sesión actual; umbral 1440 min | La alerta real se calcula y muestra edad, umbral, acción y responsable; zona histórica y actual separadas | AGE_MIN_PST 7991; AGE_MIN_UTC 8471; sesión America/Los_Angeles; código del tablero actualizado; no se pudo verificar visualmente | BLOCKED | T2 · 2026-12-13; QID 01c9094f… | app/finsight_dashboard.py; tests/test_dashboard_freshness.py; docs/evidencias/A1_A2_monitoreo_I2.md §T2; app propiedad de R_AUDITOR, R_DEV_I2 solo USAGE |

### B6 · Decisión

Fuente: `docs/matrices/B6_decision.csv` (archivo canónico; esta tabla es su traslado literal).

| usuario_perfil | KPI | salida_modelo | corte | filtros | umbral_o_regla | accion | responsable | limite_uso |
|---|---|---|---|---|---|---|---|---|
| Participante autorizado · ámbito completo | K03 y K04 de ahorro | M1 · índice medio estimado · experimental | C1 | BI period_1; predicción ordinal cohorte 7, mes 11 | Contrastar el comportamiento observado con la estimación y conservar persistencia como referencia predictiva | Iniciar una revisión diagnóstica del comportamiento del ahorro | Participante autorizado · rol académico | M1 para evaluación experimental; sin uso operativo |
| Participante autorizado · ámbito completo | K03 y K04 de ahorro | M2 V1 · distribución INDEX_LOW, INDEX_MID e INDEX_HIGH · experimental | C2 | BI period_1; predicción ordinal cohorte 7, mes 11 | Usar la distribución de M2 para orientar la revisión exploratoria; mantener separados los universos descriptivo y predictivo | Priorizar la revisión exploratoria de INDEX_LOW | Participante autorizado · rol académico | Sin automatización de decisiones comerciales ni equivalencia poblacional con el KPI descriptivo |
| Participante autorizado · ámbito U+V | K03 y K04 gobernados; K04 negativo | M1 · índice medio estimado 3.221559 · 86 516 entidades · experimental | C1 | cb5c889; BI period_1; cohorte 7, mes ordinal 11 | K04 negativo refuerza la necesidad de revisión; persistencia se conserva como referencia predictiva | Realizar una revisión diagnóstica del comportamiento del ahorro | Participante autorizado · rol académico | M1 solo para evaluación experimental |
| Participante autorizado · ámbito U+V | K03 y K04 gobernados | M2 V1 · INDEX_LOW 29 408, INDEX_MID 26 916, INDEX_HIGH 27 896; total 84 220 · experimental | C2 | cb5c889; BI period_1; cohorte 7, mes ordinal 11 | Usar la distribución M2 para orientar la exploración con los KPI gobernados visibles | Priorizar la revisión exploratoria de INDEX_LOW | Participante autorizado · rol académico | Sin automatización comercial ni equivalencia poblacional entre KPI descriptivos y salida experimental |

### B7 · Trazabilidad cloud

Fuente: `docs/matrices/B7_trazabilidad_cloud.csv` (archivo canónico; esta tabla es su traslado literal).

| etapa | servicio | recurso | identidad | id_ejecucion | version_entrada | version_salida | estado | evidencia |
|---|---|---|---|---|---|---|---|---|
| Acceso a fuentes DEV_I1 | Snowflake | EXAMEN_G9.DEV_I1.V_M1_SCORING_INPUT; V_M1_FROZEN_COEFFICIENTS; V_M2_SAVINGS_INPUT_V1; V_M2_SAVINGS_METADATA_V1 | R_DEV_I2 | RUN-M1-REAL-EXPORD-20261207; RUN-M2-REAL-EXPORD-20261207 | m1-liab-v1; m2-savings-ordinal-v1 | lectura verificada 86516 y 84220 | PASS | docs/evidencias/O2_aceptacion_I2.md §7; QID 01c8ea12… |
| Registro candidato M1 | Snowflake | EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE | R_DEV_I2 | RUN-M1-REAL-EXPORD-20261207 | m1-scoring-ordinal-cohort7-month11-v1; m1-ols-m1-liab-v1-3d53685af1f9-m1-fit-2 | 86516 candidatos; op-e78d9538… | PASS | docs/evidencias/O2_aceptacion_I2.md §7; QID 01c8ea18… |
| Registro candidato M2 V1 | Snowflake | EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE | R_DEV_I2 | RUN-M2-REAL-EXPORD-20261207 | m2-savings-ordinal-v1; m2-savings-segmentation-v1 | 84220 candidatos; op-7eb191bb… | PASS | docs/evidencias/O2_aceptacion_I2.md §7; QID 01c8ea18… |
| Publicación M1 EXPERIMENTAL_ORDINAL | Snowflake | EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED; V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL | R_DEV_I2 | RUN-M1-REAL-EXPORD-20261207 | 86516 candidatos | 86516 publicados; publication 75cb6f85…; lock 1 | PASS | docs/evidencias/O2_aceptacion_I2.md §7; QID 01c8ea18… |
| Publicación M2 V1 EXPERIMENTAL_ORDINAL | Snowflake | EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED; V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL | R_DEV_I2 | RUN-M2-REAL-EXPORD-20261207 | 84220 candidatos | 84220 publicados; publication 0d08fa8b…; lock 1 | PASS | docs/evidencias/O2_aceptacion_I2.md §7; QID 01c8ea18… |
| Validación F4/F5/F9 | Snowflake | EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED; O2_OPERATION_AUDIT; V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL | R_DEV_I2 | RUN-M1-REAL-EXPORD-20261207; RUN-M2-REAL-EXPORD-20261207 | publicaciones vigentes | IDEMPOTENT_NOOP; CANDIDATE_NOT_FOUND; RESTORE_BLOCKED; F9 86516/84220 | PASS | docs/evidencias/O2_aceptacion_I2.md §7; QID 01c8ea1d… |
| Monitoreo A1 | Snowflake | EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL; O2_OPERATION_AUDIT | R_DEV_I2 | RUN-M1-REAL-EXPORD-20261207; RUN-M2-REAL-EXPORD-20261207 | publicacion vigente 2026-12-07 08:24:38.466 NTZ (medicion historica) | frescura 57 min en la medicion del 2026-12-07; cobertura M1 100.0000%; M2 95.5818%; shares 0.349181/0.319592/0.331228 | PARTIAL (historico 2026-12-07; ver auditoria R4 2026-12-12) | Cobertura y deriva medidas; la auditoria posterior recompone hash y audita reloj/cobertura. docs/evidencias/A1_A2_monitoreo_I2.md §Verificación real 2026-12-07 y §Revalidación 2026-12-12; docs/monitoreo/A1_definicion.md |
| Verificación R_AUDITOR | Snowflake | EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL; V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL | R_AUDITOR | RUN-X0-CONTROL-I3-20261207 | CONTROL vigente | CONTROL=1; OPERATIVE=0; experimental legible | PASS | evidence/X0_consumo_i3.md; docs/evidencias/O2_aceptacion_I2.md §5 |
| Reconciliación publication_id X0 | Snowflake | EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED; O2_PREDICTIVE_POINTER | R_DEV_I2 | RUN-X0-CONTROL-I3-20261207; RUN-X0-M1-T1-20261206 | CONTROL inicial v0.1 y resets | un publication_id vigente 14724a1a…; previos 8a5ba7fb…/5f5c1ba3…/1be659d7… supersedidos | Reconciliado | docs/evidencias/O2_aceptacion_I2.md §8; .private/o2/RESUMEN_QIDS.md |
| Guardas de integridad de publicación | Snowflake | EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL | R_DEV_I2 | RUN-M1-REAL-EXPORD-20261207; RUN-M2-REAL-EXPORD-20261207 | m1-liab-v1; m2-savings-ordinal-v1 | 0 duplicados; 0 nulos; recomposición 170736/170736; 0 mismatches; control negativo PASS; transición PUBLISHED/EXPERIMENTAL válida | Verificado | docs/evidencias/A1_A2_monitoreo_I2.md §Revalidación 2026-12-12; sql/publicacion/11_auditoria_payload_hash_ordinal.sql; QID 01c9091f… |
| Guarda T1 previa a la promoci?n | Snowflake | EXAMEN_G9.DEV_I2.O2_PUBLISH_PUBLICATION; test aislado O2_T1_* | R_DEV_I2 | T1-setup/valid/invalid/teardown 2026-12-13 | O2_CANONICAL_PAYLOAD_HASH_ORDINAL con CANDIDATE/EXPERIMENTAL | v?lido PUBLISHED; discrepante/nulo VALIDATION_BLOCKED; puntero y publicaci?n intactos; procedimiento desplegado; O2_T1_* eliminados | Verificado | tests/test_publish_guard.py; QID 01c90946?, 01c90948?, 01c9094c?; docs/evidencias/A1_A2_monitoreo_I2.md ?T1 |
| T2 frescura real | Snowflake / Streamlit | EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL; EXAMEN_G9.DEV_I3.FINSIGHT_DASHBOARD | R_DEV_I2 | T2-consulta 2026-12-13 | published_at 2026-12-07 08:24:38.466 NTZ | AGE_MIN_PST 7991; AGE_MIN_UTC 8471; sesión America/Los_Angeles; código actualizado; visual no verificada | BLOCKED (permisos de app) | app/finsight_dashboard.py; tests/test_dashboard_freshness.py; QID 01c9094f…; app propiedad de R_AUDITOR |
| Auditor?a A1 R4 ? reloj y cobertura (hist?rico) | Snowflake | EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL; DEV_I1.V_M1_SCORING_INPUT; V_M2_SAVINGS_METADATA_V1; V_M2_SAVINGS_INPUT_V1 | R_DEV_I2 | Auditor?a 2026-12-12 | publicaciones vigentes | published_at 2026-12-07 08:24:38.466 NTZ; frescura 7944 min en la medici?n 2026-12-12 (>1440, zona LA; T2 la actualiza a 7991); M1 86516/86516=100%; M2 84220/88113=95.5818% y 84220/84220=100%; shares 0.349181/0.319592/0.331228 | Verificado (hist?rico; T1/T2 cierran la brecha) | docs/evidencias/A1_A2_monitoreo_I2.md ?Revalidaci?n 2026-12-12 y ?T1/?T2; sql/publicacion/12_auditoria_reloj_publicacion.sql; sql/publicacion/13_auditoria_cobertura_a1.sql; QID 01c90920?; 01c90921? |

---

### Referencias normativas y del proyecto

- Universidad Nacional de Ingeniería. (2026). *Examen final SI 807-U — Operación de BI y analítica predictiva en la nube* [Consigna]. Facultad de Ingeniería Industrial y de Sistemas. `REFERENCIAS_PRIVADAS/Examen_Final_SI807U_En_La_Nube_2026B(1).pdf`.
- `contracts/COMMON.md` v0.1 y `contracts/ORDINAL_EXTENSION.md` (extensión ratificada).
- `KANBAN.md`, `README.md`, `docs/evidencias/CIERRE_Z1.md`, `docs/matrices/`.
- `sql/m1/`, `sql/m2/`, `sql/publicacion/`, `sql/continuidad/`, `models/m2/`, `app/`.

---

## 10. Anexo — Evidencia visual de aceptación

Capturas del tablero en su sesión de aceptación, sanitizadas: se recortó la franja inferior que exponía la ruta del account. Los originales permanecen fuera del repositorio, en la zona privada autorizada. Cada figura indica qué acredita.

**Figura 3.** App FinSight Cloud desplegada en Snowsight. Acredita el despliegue del tablero en la nube (etapa 6). Fuente: captura privada sanitizada, 2026-12-07.

**Figura 4.** Aceptación del ámbito gobernado en C1. Seis KPI, publicaciones M1 y M2 del mes ordinal 11 y alerta de frescura 1500/1440. Acredita F1, la vista de F5, F7 y la decisión de F8 sobre C1. Fuente: captura privada sanitizada, 15:22.

**Figura 5.** Exploración agregado→detalle en C1, mes 11. `PRODUCT_1` con 2 filas (suma 8.1606) y `PRODUCT_2` con 1 fila (5.0000). Acredita el descenso a mayor detalle de F1. Fuente: captura privada sanitizada, 15:24.

**Figura 6.** Exploración agregado→detalle en C2, mes 12. Mismo control en el corte corregido y en el segundo mes. Acredita que la exploración no depende de un solo corte. Fuente: captura privada sanitizada, 15:32.

**Figura 7.** «Predicción no disponible» con el descriptivo visible. Con el mes ordinal 10 no hay publicación compatible; los KPI descriptivos de C2 siguen visibles. Acredita la regla de disponibilidad de F5. Fuente: captura privada sanitizada, versión 210a05f.

**Figura 8.** Retorno al mes 11 con los modelos originales. Al volver al mes 11 reaparecen M1 y M2 con sus valores, sin restaurar el puntero. Acredita la conservación de la salida vigente en F5. Fuente: captura privada sanitizada, versión 210a05f.
