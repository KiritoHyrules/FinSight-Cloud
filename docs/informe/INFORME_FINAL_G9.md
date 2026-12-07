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

**Dos errores explicados**: con observado 0 el modelo estima ≈0.325 (predice la media); con observado 4.6355 también estima ≈0.325 (recorta extremos). La persistencia acierta el cero y falla el salto. Eso explica por qué el segmento de ceros (2 686 casos, 3 %) arrastra el MAE global.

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

### 3.3 Qué no se comparó

No se comparó M1 contra M2: son tareas distintas con poblaciones y horizontes distintos. La rúbrica pide cada modelo contra su referencia, y eso es lo que se hizo.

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

**Cobertura**: M1 publica 86 516 de 86 516 elegibles (100 % de publicación) y 86 516 de 88 113 entidades esperadas de la cohorte (98.19 %). M2 publica 84 220 de 84 220 (100 %) y 84 220 de 88 113 (95.5818 %). Son dos coberturas distintas y se reportan separadas.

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

**Limitaciones de A1**: la recomposición de `payload_hash` no se ejecutó (guarda parcial) y la zona original de `published_at` no está consignada, porque el procedimiento asigna `CURRENT_TIMESTAMP()` a una columna `TIMESTAMP_NTZ` sin fijar la zona de sesión. Normalizar el instante de comparación no acredita el valor almacenado.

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
| F7 · Monitoreo | **Acreditada con A1 parcial** | Alerta 1500/1440 mostrada; guardas de A1 parciales |
| F8 · Uso decisional | **Acreditada** | Dos decisiones B6 con CSV coincidente y trazabilidad numérica |
| F9 · Ejecución integral cloud | **Acreditada** | `run_id` único enlaza candidato, publicado, auditoría y vista |

### 5.2 Matrices

- **B1 Continuidad**: `docs/matrices/B1_continuidad.csv` (10 filas).
- **B2 Disponibilidad temporal**: `docs/matrices/B2_disponibilidad_temporal.csv`.
- **B3 Comparación de modelos**: `docs/matrices/B3_comparacion_modelos.csv` (12 filas de M1 y **4 de M2**).
- **B4 Publicación**: `docs/matrices/B4_publicacion.csv` (12 filas).
- **B5 Aceptación**: `docs/matrices/B5_aceptacion.csv` (9 filas, con la aceptación previa de F8 como histórica).
- **B6 Decisión**: `docs/matrices/B6_decision.csv` (4 filas: 2 vigentes y 2 históricas).
- **B7 Trazabilidad cloud**: `docs/matrices/B7_trazabilidad_cloud.csv` (10 filas).
- **Rúbrica de 20 indicadores**: `docs/matrices/rubrica_20.csv`.
- **Checklist A**: `docs/CHECKLIST_A.md`.

### 5.3 Limitaciones definitivas

1. **F2 parcialmente acreditada.** Hay caso testigo y un único instante PIT; no hay tres ventanas cronológicas ni disponibilidad histórica probada. Impacto: la separación temporal se sostiene en cohortes, no en calendario.
2. **Recomposición de `payload_hash` no ejecutada.** Impacto: la integridad se acredita por conteos y unicidad, no por recálculo del hash de cada fila publicada.
3. **Zona original de `published_at` no consignada.** Impacto: la frescura se mide, pero su exactitud absoluta depende de una zona no probada. El tablero lo declara.
4. **M1 no supera a la persistencia.** Impacto: no debe usarse para decisión operativa; se conserva como referencia negativa reproducible.
5. **M2 es experimental y descriptivo.** Impacto: describe agrupamientos del comportamiento reciente; no predice un resultado futuro ni acredita seguimiento individual.
6. **Sin equivalencia poblacional acreditada** entre los KPI descriptivos (6 claves en `period_1`) y los modelos ordinales (cohorte 7). Impacto: los valores del tablero no se suman ni se comparan entre sí.
7. **Rendimiento no monitoreado.** Sin etiquetas maduras fuera de la ventana reservada, no se puede medir deriva de desempeño; A1 mide el flujo, no el modelo.

### 5.4 Conclusión

FinSight Cloud demuestra una cadena completa y verificable: datos versionados y medidos, protocolo temporal congelado antes de la prueba, dos modelos evaluados contra referencias en la nube, publicación gobernada con reenvío y recuperación, consumo con ámbitos aplicados antes de agregar, y monitoreo con alerta demostrada. La evidencia respalda **capacidad implementada** en toda la cadena y **capacidad acreditada** en F1, F3–F9, con F2 parcial y guardas de A1 incompletas.

El resultado más valioso no es un modelo ganador: es que el proyecto **puede demostrar cuándo un modelo pierde** y sostener esa decisión con evidencia.

---

## 6. Anexo — Registro de ejecución cloud (resumen)

| Etapa | Servicio y recurso | ID de ejecución (prefijo) | Corte o versión |
|---|---|---|---|
| Guardas finales M1 | Snowflake `EXAMEN_G9.DEV_I1`, `WH_PC4` | `01c8e7f8…` | `m1-fit-3` |
| Gate de calidad | Snowflake | `01c8e7fc…` | `m1-gate-2` |
| Congelación M1 | Snowflake | `01c8e7fd…` | `3d53685a…` |
| Prueba reservada M1 | Snowflake | `01c8e7fe…` | `39b49fbf…` |
| Publicación real M1/M2 | Snowflake `DEV_I2` | `01c8ea1d…` | `RUN-M1/M2-REAL-EXPORD-20261207` |
| Evaluación reservada M2 | Snowflake, `R_AUDITOR` | `FIN-M2-RESERVED-V2-I3-` | `bbd2d792…` |

Los identificadores completos y los QID viven en la evidencia privada autorizada; el repositorio publica solo prefijos.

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
| Exportación | I1 | PDF/Word del informe y alojamiento en el servicio autorizado |
| Evidencias visuales | I3 | Capturas sanitizadas o referencia a la evidencia restringida |

**Z1 no se declara terminado** mientras estos seis puntos dependan de terceros o de datos administrativos.

---

### Referencias normativas y del proyecto

- Universidad Nacional de Ingeniería. (2026). *Examen final SI 807-U — Operación de BI y analítica predictiva en la nube* [Consigna]. Facultad de Ingeniería Industrial y de Sistemas. `REFERENCIAS_PRIVADAS/Examen_Final_SI807U_En_La_Nube_2026B(1).pdf`.
- `contracts/COMMON.md` v0.1 y `contracts/ORDINAL_EXTENSION.md` (extensión ratificada).
- `KANBAN.md`, `README.md`, `docs/evidencias/CIERRE_Z1.md`, `docs/matrices/`.
- `sql/m1/`, `sql/m2/`, `sql/publicacion/`, `sql/continuidad/`, `models/m2/`, `app/`.
