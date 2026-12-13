# 2. Preparación temporal

**D1 — protocolo candidato, no ratificado.** Este documento separa dos cosas que no deben
confundirse: una **evaluación retrospectiva experimental por cohortes** (factible y
reproducible hoy) y una **evaluación temporal plenamente acreditada** (no demostrable con
las fuentes disponibles). Todo resultado de M1 bajo el régimen A se reporta como
diagnóstico, nunca como evidencia de madurez ni de generalización temporal.

La evidencia de PC4 es un antecedente privado, no un resultado del examen: la vista heredada
aporta un ejemplo de reconstrucción para un solo instante, no tres ventanas evaluables. F2 se
ejecutó parcialmente y su alcance está en §2.10; no se aprueba por conteo de filas.

## 2.1 Fuente, licencia y definición de ahorro

| Elemento | Valor |
|---|---|
| Fuente | `jcrb22/data-banco-bbva`, Kaggle, versión 1 (publicada 2024-11-23) |
| Licencia declarada | *Database: Open Database, Contents: Database Contents* (ODbL 1.0) |
| Obligación | Atribución; compartir-igual si se distribuye públicamente una base derivada. Aquí la base derivada permanece privada; solo se publican resultados agregados. |
| Naturaleza del dato | Identificadores seudonimizados y consistentes entre tablas (FAQ del reto Q14); valores escalados 0–5 antes de la publicación (Q8). No se reidentifica a nadie. |
| Definición de ahorro | `liabilities.product_1` = *saldo mensual promedio de cuentas de ahorros* (diccionario). Es la misma definición usada en el caso anterior (`INDICE_AHORRO`). |
| Columnas extraídas | `period`, `month`, `ID`, `product_1`. `product_2` (otros saldos) no lo requiere M1 y no se transfiere. |

La licencia se verificó contra el metadato del origen, no se asumió.

## 2.2 Semántica temporal — dos fuentes independientes que coinciden

| Hecho | Diccionario original | FAQ del reto (referencia secundaria) |
|---|---|---|
| `period` | Período de extracción de los datos (ancla t‑0) | Q9: meses distintos en que se obtuvo el listado del segmento objetivo |
| `month` | 1 = t‑11 … 12 = t‑0 | Q16: `Month` son los meses **previos** que terminan en el período; si `Period` es diciembre 2022, `Month` 1 = enero 2022 y 12 = diciembre 2022 |
| Orden de cohortes | No explícito | Q6: la partición de Kaggle fue **cronológica**, no aleatoria |
| Seguimiento de clientes | `ID` único | **Q17: cada cliente en cada período tiene un ID distinto** — el seguimiento entre períodos es imposible por diseño |
| Etiqueta `attrition` | Motivo de abandono | Q15: hace referencia a un tiempo **futuro** t+n, no a t‑0 |

Consecuencia estructural: dentro de un período el eje temporal es `month` 1→12
(creciente = más reciente) y `month` 12 es el mes de extracción. Entre períodos **no hay
panel longitudinal**: el mismo cliente puede reaparecer en otra cohorte, pero con otro `ID`,
de modo que el enlace es imposible. Esto se verificó en los datos (ningún `ID` aparece en
dos períodos), no solo en la documentación.

## 2.3 Cobertura y grano

| Archivo | Cobertura | Filas |
|---|---|---|
| `liabilities` | period_1…9 × month 1…12 | 8 876 560 |
| `balances` | period_1…9 × month 1…12 | 11 597 785 |
| `movements` | period_1…9 × month 1…12 | 3 697 738 |
| `digital` | period_1…9 × month 1…12 | 6 379 650 |
| `customers` | 1 fila por entidad, sin período | 809 579 |
| `universe_train` | period_1…6, con `attrition` | 535 943 |
| `universe_test` | period_7…9, sin etiqueta | 273 636 |

**Grano declarado de `liabilities`**: una fila por (`ID`, `period`, `month`); `product_1` y
`product_2` son medidas, no una dimensión de producto. Se verificó de forma exacta
—no por muestreo— comparando el número de filas con el número de claves distintas: ver
§2.9. La verificación del `ID` como clave de un solo período también fue exacta.

**El recorte de PC4 no es del dataset.** PC4 expone `period_1` con `MONTH_NUMBER` 10, 11 y
12 únicamente, y ~2 964 filas de ahorro. El origen tiene 9 períodos × 12 meses. La
limitación la introdujo la transformación de PC3/PC4, no la fuente.

## 2.4 Solapamiento de ventanas retrospectivas entre cohortes

Si las cohortes son meses consecutivos —inferencia razonable y consistente con Q9 y con el
orden creciente de filas por período, pero **no documentada explícitamente**—, cada período
`p` cubre los meses de calendario `[A_p−11, A_p]` y su vecino `p+1` cubre `[A_p−10, A_p+1]`.
El solapamiento entre cohortes contiguas es de **11 de 12 meses**.

Con TRAIN = period_1…6, VALIDATION = period_7…8 y TEST = period_9 (esto describe el
protocolo **A**; el **B** de §2.4.1 es más corto y su solapamiento es menor, ver ahí),
referido al ancla `A₁` de la primera cohorte:

| Partición | Ventana de calendario cubierta | Meses estrictamente posteriores a TRAIN |
|---|---|---|
| TRAIN | `[A₁−11, A₁+5]` | — |
| VALIDATION | `[A₁−4, A₁+7]` | 2 (`A₁+6`, `A₁+7`) |
| TEST | `[A₁−2, A₁+8]` | 1 (`A₁+8`) |

Los 108 meses‑período de las 9 cohortes colapsan en **20 meses de calendario distintos**.
Es decir: la redundancia temporal es alta y el avance real de calendario entre particiones
es mínimo.

**Lectura honesta de este hecho:**

- **A nivel de entidad no hay fuga**: cada `ID` vive en un solo período, así que ninguna
  entidad aparece en dos particiones. La separación de población es exacta.
- **A nivel de calendario la separación es marginal**: VALIDATION comparte 10 de sus 12
  meses con TRAIN y TEST comparte 8. Solo los meses de borde son estrictamente futuros.
- Por tanto el protocolo por cohortes es una **prueba fuera de muestra de población**, no
  una prueba de generalización temporal. No se presentará como lo segundo.
- Los mismos meses de calendario llegan desde **vintages de extracción distintos**: la
  misma entidad no es enlazable, pero el mismo mes sí es observable dos veces. Eso abre la
  puerta a una corrección por reexpresión… que **no se puede medir**, porque los `ID` no
  son enlazables entre cohortes. Se registra como límite, no como control.

No se convierten períodos ordinales en fechas UTC. No se asigna año ni mes a `A₁`: la FAQ
da un ejemplo ("si `Period` fuera diciembre 2022"), no un mapeo.

### 2.4.1 Dos protocolos candidatos, medidos

Ambos usan las mismas cohortes documentadas y la misma unidad de modelado; difieren en
cuáles entran y en cuánto avanza el instante ordinal entre fases. Instante ordinal de una
predicción hecha desde (`period` `p`, `month` `m`): `p + m − 13` (cohorte 1 mes 12 = 0,
cohorte 9 mes 12 = 8). El índice **no es una fecha**: solo el orden de cohortes está
documentado; el espaciado de un mes entre vintages es inferencia.

| Protocolo | TRAIN | VALIDATION | TEST | Pares TRAIN | Pares VALIDATION | Pares TEST |
|---|---|---|---|---|---|---|
| **A** (ancho) | period_1…6, m1‑11 | period_7…8, m1‑11 | period_9, m1‑11 | 5 351 169 | 1 799 343 | 923 985 |
| **B** (separado) | period_1…5, m1‑11 | period_7, **m11→m12** | period_9, **m11→m12** | 4 441 784 | 86 194 | 88 047 |

Separación ordinal medida:

| Medida | Protocolo A | Protocolo B |
|---|---|---|
| Instantes de VALIDATION en o antes del último de TRAIN | **10 de 11** | **0 de 1** |
| Instantes de TEST en o antes del último de VALIDATION | **10 de 11** | **0 de 1** |
| Distancia VALIDATION − última etiqueta TRAIN | **−10** | **+1** |
| Distancia TEST − última etiqueta VALIDATION | **−10** | **+1** |
| Cohortes excluidas | ninguna | period_6 (88 959 entidades, 909 385 pares) y period_8 (88 327, 900 668) |

**Recomendación: protocolo B.** Razón metodológica, no de tamaño: A conserva más filas pero
su VALIDATION y su TEST están, en instante ordinal, *antes* de donde termina el
entrenamiento. Un TEST cuyo instante precede a la última etiqueta de validación no es
prueba de nada fuera de muestra en el eje temporal, aunque la población sea disjunta. B
sacrifica 909 385 pares de entrenamiento y 900 668 de validación, y a cambio cada fase
empieza estrictamente después de las etiquetas de la anterior (+1 en ambos bordes). Con
~4.4 M de pares de entrenamiento y 86 k/88 k en las fases de evaluación, la precisión de un
MAE sigue siendo amplia.

Lo que B **no** compra: sigue sin haber fechas. La separación de +1 es ordinal y descansa en
que los vintages sean mensuales consecutivos; si esa inferencia fuera falsa, la distancia
real sería otra. B mejora el orden lógico, no acredita el régimen B de §2.7.

**Hecho documentado vs supuesto:** el orden de cohortes (split cronológico, FAQ Q6) es
documentado. La contigüidad mensual de los vintages es una inferencia. El código los separa:
`validate_ordinal_windows` exige el orden documentado y rechaza cohortes compartidas o el
mes 12 como predictor; `ordinal_separation` **reporta** las distancias inferidas sin
afirmarlas como hecho.

## 2.5 Instante de predicción, disponibilidad y PIT

Unidad de modelado M1: par (`ID`, `month m`) con horizonte `m+1` dentro de la misma
cohorte. El instante de predicción candidato es el cierre del mes `m`; el objetivo es el
ahorro del mes `m+1`.

| Pregunta | Estado | Evidencia |
|---|---|---|
| ¿El valor del mes `m` es un agregado mensual? | Sí | Diccionario: saldo mensual promedio |
| ¿Estaba disponible al cierre del mes `m`? | **Asumido, no acreditado** | Ninguna fuente documenta el instante de disponibilidad del agregado |
| ¿La etiqueta `m+1` **existe** dentro de la extracción? | Sí, demostrable | `m+1 ≤ 12` y el vintage del período es su mes 12 |
| ¿La etiqueta `m+1` estaba **madura** en el instante de ajuste? | **No demostrable** | Existir dentro del extracto no es lo mismo que haber estado disponible cuando se ajustó. La etiqueta observada acredita su existencia retrospectiva, no su madurez histórica |
| ¿Se puede fechar el cierre de cada cohorte? | No | No hay fecha de calendario ni evento de cierre |
| ¿`INGESTED_AT` sirve como fecha de disponibilidad? | **No** | En PC4, C0 tiene `INGESTED_AT` 2026‑11‑29 13:36 y `PUBLISHED_AT` 2026‑11‑22 22:17: la ingesta es posterior a la publicación. Es un instante de plataforma, no del negocio |

**Regla de disponibilidad de features.** `customers.csv` es un corte estático extraído en
t‑0. Usar `age`, `income`, `bureau_risk`, `product_*` u `ofert_*` como predictores de un
instante retrospectivo `m < 12` **no es demostrable**: no se puede afirmar que ese valor ya
existía en `m`. Por eso quedan **excluidas del protocolo retrospectivo**. Solo son
utilizables para una predicción anclada en t‑0, que en este diseño no tiene horizonte
futuro observado dentro de la cohorte. M1 usa exclusivamente la serie dinámica de ahorro
hasta `m`.

**Regla de features posteriores al instante.** Ninguna feature puede provenir de un mes
`> m`. La construcción de features se restringe a `month ≤ m` y la etiqueta se guarda en
una tabla física separada (§2.8).

## 2.6 Madurez de etiquetas

| Etiqueta | Naturaleza | Madurez demostrable |
|---|---|---|
| Ahorro del mes `m+1` (M1) | Observado dentro de la misma extracción | **Existencia: sí** (`m+1 ≤ 12`). **Madurez al instante de ajuste: no demostrable** — no hay evento de disponibilidad fechado |
| `attrition` (M2/I3) | Futuro t+n (FAQ Q15) | **No** desde datos de la cohorte |
| Cualquier etiqueta de period_7…9 | No existe en el origen | **No**: son universo de prueba, sin `attrition` |

La distinción importa: el ajuste es retrospectivo y legítimo porque las etiquetas existen
en el extracto. Lo que no se puede afirmar es que estuvieran disponibles en el momento en
que el modelo se habría usado. Por eso todo resultado es `EXPERIMENTAL` y el régimen B de
§2.7 queda no acreditado.

Por eso `attrition` queda prohibida para M1, y M2 no puede asumir etiquetas en las
cohortes 7–9. Esto se comunica a I3 explícitamente (§2.10).

## 2.7 Los dos regímenes de evaluación

| | **Régimen A — experimental ordinal** | **Régimen B — acreditado** |
|---|---|---|
| Qué se prueba | Desempeño fuera de muestra **de población** entre cohortes ordenadas | Generalización temporal con disponibilidad demostrada |
| Separación de entidad | Exacta (IDs disjuntos) | Exacta |
| Separación ordinal | Según variante: A −10/+1, B +1/+1 (§2.4.1) | Completa por ventana |
| Existencia de la etiqueta M1 | Demostrable | Demostrable |
| Madurez de la etiqueta al instante de uso | **No demostrable** | Demostrada |
| Disponibilidad del predictor | Asumida | Demostrada |
| Fechas verificadas | No | Requeridas |
| Estado | **Disponible** | **No disponible con estas fuentes** |
| Uso permitido | Diagnóstico, comparación modelo vs referencia, cobertura, errores por segmento | Afirmaciones de generalización temporal |

El régimen B no se declara cerrado ni se simula. Se documenta como no acreditado. Los
resultados de A se etiquetan `EXPERIMENTAL` en el artefacto y en B3.

## 2.8 Estructura física construida (etiquetas separadas)

| Objeto (DEV_I1) | Contenido | Uso |
|---|---|---|
| `M1_STG_SAVINGS` | `period, month, id, savings_index` (NULL = ausencia) | Carga fiel del extracto proyectado |
| `M1_FEATURES` | `id, period, prediction_month, savings_lag0, segment` | Entrada de scoring; nunca contiene el objetivo |
| `M1_LABELS` | `id, period, target_month, target_savings` | Se une **solo** en `M1_EVALUATION` |
| `M1_PHASES` | `protocol_variant → period → phase, month_from, month_to` | Congelada, versionada; el protocolo es dato, no código |
| `M1_EVALUATION` | Unión de features y etiquetas por horizonte `m+1` | Solo ajuste y evaluación |
| `M1_FIT_INPUT` | `M1_EVALUATION` restringida a TRAIN y VALIDATION | El ajuste **no puede** ver TEST: la vista lo excluye |
| `M1_QUALITY` / `M1_QUALITY_GATE` | Hechos crudos y puerta ejecutable que **lanza error** | Detiene el flujo ante cualquier incumplimiento |
| `M1_RUNS` / `M1_METRICS` / `M1_ARTIFACTS` | `run_id`, dataset, hash de config, hash de dataset, versión de código, MAE global y por segmento | Trazabilidad B7 |
| `M1_FREEZE` | Una fila por `dataset_version`, ligada a artefacto, dataset y código | Habilita la prueba reservada |
| `M1_HOLDOUT_EVALS` | Clave primaria `(config_hash, purpose, audit_id)` | Una sola pasada de selección; auditorías separadas |

Reglas de calidad que la puerta verifica **y bloquea**: filas cargadas = manifiesto, grano
exacto, sin duplicados, sin nulos ni no finitos, períodos y meses válidos, cardinalidad de
la unión de features y etiquetas, y pares elegibles por fase contra el manifiesto. La
ausencia de etiqueta es una exclusión cuantificada, no un error de integridad; un duplicado
o un nulo de feature sí lo son. Modelo y baseline de persistencia se puntúan sobre la
**misma** lista elegible.

## 2.9 Verificación exacta del extracto y población elegible

Todo medido sobre la fuente completa; el manifiesto reproducible guarda conteos y hashes
(`manifest.private.json`, `referential.private.json`).

| Control | Resultado |
|---|---|
| Filas extraídas vs claves distintas (`id`, `period`, `month`) | **8 876 560 = 8 876 560** → grano exacto |
| `ID` en más de un período | **0** → una entidad pertenece a una sola cohorte |
| `month` inválido | **0** |
| Valores no finitos | **0** |
| `savings_index` nulo | **0** |
| `savings_index` = 0 observado | **286 679** (3.23%) |
| `savings_index` negativo | **0** |
| `ID` de liabilities ausente en `customers` | **0** |
| `ID` de liabilities fuera de `universe_train ∪ test` | **0** |
| `universe_train ∩ universe_test` | **∅** (535 943 + 273 636 = 809 579 = `customers`) |

**Hueco de población declarado:** **18 999 clientes (2.347%)** no tienen ninguna fila de
ahorro en ninguna cohorte — 12 297 en TRAIN y 6 702 en TEST. No son ceros: no hay
observación. Se excluyen de la población de M1 y se cuentan como cobertura no elegible;
convertirlos en 0 sería inventar datos.

| Partición | Entidades | Con 12 meses | Meses‑entidad observados | Meses faltantes | Pares elegibles (`m`, `m+1`) |
|---|---|---|---|---|---|
| TRAIN (period_1…6) | 523 646 | 451 486 | 5 881 879 | 401 873 | **5 351 169** |
| VALIDATION (period_7…8) | 176 440 | 151 450 | 1 978 671 | 138 609 | **1 799 343** |
| TEST (period_9) | 90 494 | 77 445 | 1 016 010 | 69 918 | **923 985** |

Esta tabla describe el protocolo **A**. El protocolo **B** de §2.4.1 usa period_1…5 para
entrenar y un solo par (`m11 → m12`) en period_7 y period_9: **4 441 784 / 86 194 / 88 047**
pares elegibles, con 88 959 y 88 327 entidades en las cohortes excluidas 6 y 8.

Los pares elegibles exigen que existan `m` y `m+1` para la misma entidad; una entidad con
huecos aporta solo sus pares adyacentes reales. En las tres particiones **todos** los pares
elegibles tienen predictor y etiqueta presentes (`target_missing = 0`): la ausencia de
ahorro se manifiesta como fila inexistente, no como valor nulo, y el mes 12 nunca es origen
de par porque su `m+1` no existe en la cohorte.

El extracto proyectado asciende a **78.8 MB comprimidos** (`sha256 81070218…`), muy por
debajo de los 787 MB del CSV original, porque transmite solo cuatro columnas de un archivo.


## 2.10 F2 — dos instantáneas sobre una corrección real (evidencia obtenida)

Ejecutado con `finsight_i1_rsa` sobre las fuentes versionadas de PC4 autorizadas por I2
(`V_FACT_AHORRO_SELECCION`, `CUT_KNOWLEDGE`, `PUBLISH_ATTEMPTS`). QIDs privados en el
registro de evidencia.

**Cadena de versiones de una misma observación** (cliente enmascarado, `period_1`, mes 11,
`PRODUCT_1`):

| Versión | Corte | Valor | `PAYLOAD_HASH` (prefijo) | `INGESTED_AT` | `PUBLISHED_AT` | `SOURCE_CUT` |
|---|---|---|---|---|---|---|
| v1 | C0 | 2.8733 | `4a23e320` | 2026‑11‑29 13:36:34 | 2026‑11‑22 22:17:17 | B_C3 |
| v2 | C1 | 3.1606 | `02ff4844` | 2026‑11‑29 13:55:15 | 2026‑11‑29 14:27:31 | C0 |
| v3 | C2 | 3.5916 | `6cf3d7a6` | 2026‑11‑29 13:55:16 | 2026‑11‑29 14:27:36 | C1 |

**Qué queda acreditado:**

| Aspecto | Acreditado | Cómo |
|---|---|---|
| Predictor oportuno | Sí | Resolver en el corte C0 devuelve 2.8733 y **excluye** las correcciones de C1/C2, publicadas después |
| Corrección tardía | Sí | El mismo registro cambia dos veces de valor y de hash, con `PUBLISHED_AT` distintas |
| Versión conocida antes y después | Sí | `RECORD_VERSION` 1/2/3 y cadena `SOURCE_CUT` B_C3→C0→C1 |
| Disponibilidad | Parcial | Hay instante de publicación por corte; **no** hay fecha de disponibilidad del dato de negocio |
| Publicación y visibilidad | Sí | `CUT_KNOWLEDGE` ordena publicación; `PUBLISH_ATTEMPTS` muestra gobierno: 9 `PUBLISHED`, 10 `ABORTED_DQ`, 4 `ABORTED_CONFLICT`, 1 `ABORTED_CRASH`, 2 sin estado |

**Qué NO queda acreditado.** La existencia de una corrección prueba el gobierno de cortes
de la plataforma, **no** la integridad temporal de todas las observaciones del dataset
original. Tampoco se puede extrapolar la tasa de corrección: en la población de 2 966
claves, **1** cambió de valor y **2** no están en todos los cortes. Es un caso testigo, no
una distribución.

**Trazabilidad de la reconstrucción original.** El origen no permite el mismo control: los
`ID` son distintos por período, así que el mismo mes de calendario visto desde dos vintages
no es enlazable. Se registra como límite explícito de F2, no como aprobado por conteo de
filas.

## 2.11 Matriz B2 por campo

| Campo | Grano | Fecha de negocio | Disponibilidad de la versión | Instante de predicción | Inclusión |
|---|---|---|---|---|---|
| `savings_index` (mes `m`) | entidad, período, mes | mes `m` de la cohorte | Vintage del período (mes 12); disponibilidad intra‑mes **asumida** | Cierre del mes `m` | `month ≤ m`, no nulo |
| `savings_index` (mes `m+1`) | entidad, período, mes | mes `m+1` | Igual | — | Solo etiqueta, tabla separada |
| `period` | cohorte | mes del listado (ordinal) | — | — | Clave de partición |
| `month` | 1…12 | offset respecto del vintage | — | — | Eje temporal intra‑entidad |
| `ID` | cliente‑período | — | — | — | Clave técnica, nunca feature |

## 2.12 Criterio de aceptación, declarado antes del holdout

Se fija ahora, no después de ver la prueba:

| Elemento | Declaración |
|---|---|
| Métrica principal | **MAE** |
| Comparación | MAE del modelo **estrictamente menor** que MAE de persistencia sobre la **misma** lista elegible |
| Fase de la decisión | VALIDATION |
| Si se cumple | `EXPERIMENTAL_ADOPTED` |
| Si no se cumple | `EXPERIMENTAL_BASELINE_PREFERRED` — se reporta y **no** se reajusta contra TEST |
| Test | Se abre una sola vez, con el `config_hash` congelado; una segunda pasada de selección es un error, no un atajo |

**Por qué los segmentos son `ZERO_SAVINGS` y `POSITIVE_SAVINGS`.** El baseline de
persistencia acierta exactamente donde el ahorro es 0: predice 0 y el error es 0. Si el
3.23% de ceros observados se mezclara con el resto, el MAE agregado quedaría dominado por un
segmento donde el baseline es trivialmente perfecto y el modelo no puede mejorar. Separar
los segmentos evita que la comparación se decida por esa degeneración y muestra dónde el
modelo realmente aporta. El segmento se deriva solo del valor observado en `m`, que está
disponible en el instante de predicción.

**Condiciones de uso experimental:** todo artefacto bajo régimen A se marca
`use_status = EXPERIMENTAL`. Sus predicciones sirven para diagnóstico y para contrastar
contra persistencia; no se presentan como predicción operativa actual ni como evidencia de
generalización temporal. `DATE_VERIFIED` se rechaza en el motor mientras no existan fechas
verificables.

## 2.13 Estado de ejecución y bloqueos restantes

La ingesta y el cómputo **ya se ejecutaron** en `EXAMEN_G9.DEV_I1` con la autorización
`GH-ISSUE-4 / AUTH-I2-DEV_I1-20261206` de I2, bajo `WH_PC4` con auto-suspend. Lo que
falta no es permiso de ejecución:

1. **Ratificación de G1 por I3** (PR #1, revisión de I2 emitida como comentario, sin
   aprobación de I3). El contrato sigue en DRAFT.
2. **Representación de instantes ordinales en `COMMON.md`**, junto con I2 e I3. No se
   introducen fechas UTC ficticias para satisfacer el contrato.
3. **Pre-registro del siguiente modelo**, si se intenta uno mejor: ver §2.14.

No se tocó `PC3_G9`, `PC3_E` ni `PC4_G9_R20261206T160021`. Ningún objeto de M1 sale de
`DEV_I1`.

## 2.14 Resultado experimental de M1 (ejecutado)

Ejecución real, no simulada. `ORDINAL_B`, una sola característica (`SAVINGS_LAG0`).

| Etapa | Resultado observado |
|---|---|
| Carga `COPY INTO` | 8 876 560 filas; manifiesto 8 876 560 |
| Puerta de calidad | **0 fallos**: filas, grano, entidades (790 580), nulos, meses, período y huella de contenido (`SUM` 27 878 375.5445; 286 679 ceros; 781 206 filas del mes 12) |
| Construcción | 8 095 354 filas de features, 8 182 016 de etiquetas |
| Ajuste | TRAIN 4 441 784 · VALIDATION 86 194 · **TEST 0**: `M1_FIT_INPUT` no ve la prueba |
| Coeficientes | pendiente 0.9011248; intercepto 0.3252298 |
| `config_hash` | `3d53685af1f9644e34b39f649d0f89dd93e7dcb8e6e04d82f3cc9a22fe726433` |

Los conteos de TRAIN y VALIDATION coinciden **exactamente** con los medidos en §2.4.1 con
código independiente, lo que confirma que la selección por cohorte del SQL y la del
protocolo en Python son la misma población.

| Fase VALIDATION | N | MAE modelo | MAE persistencia |
|---|---|---|---|
| Global | 86 194 | **0.31036** | **0.28446** |
| `POSITIVE_SAVINGS` | 83 694 | 0.30882 | 0.29146 |
| `ZERO_SAVINGS` | 2 500 | 0.36205 | 0.05037 |

**Resultado: `EXPERIMENTAL_BASELINE_PREFERRED`.** El criterio declarado en §2.12 antes de
mirar nada no se cumplió: persistencia gana en el agregado y gana por mucho en el segmento
de ahorro cero. El modelo univariado comprime hacia la media (intercepto 0.325), de modo
que a una entidad con ahorro 0 le predice 0.33 cuando casi siempre sigue en ~0.

Consecuencia, aplicada y no negociada después de ver el número:

- **Primera corrida, antes del freeze.** En ese momento `M1_HOLDOUT_EVALS` y `M1_FREEZE` estaban vacías. El cierre posterior congeló el artefacto y abrió la prueba reservada una sola vez; el resultado está en `docs/informe/03_comparacion_m1.md`.
- No se reajustó contra TEST ni se cambiaron características después de ver VALIDATION.

Trazabilidad: 7 ejecuciones registradas en `M1_RUNS` con **un solo `config_hash`** y
coeficientes idénticos. Las seis primeras fueron repeticiones de recuperación por defectos
del cliente CLI (detallados en el PR), no variantes del experimento; una sola
(run `480791d8…`, `CALL_QUERY_ID` `01c8e79a…`) tiene además la evidencia del CALL en
`M1_CALL_EVIDENCE`. Se conservan todas: la tabla de evidencia es de sólo inserción.

**Lo que este resultado NO dice.** No dice que no se pueda predecir el ahorro: dice que
*esta* proyección univariada no le gana a persistencia. Mejorar el modelo es legítimo, pero
cualquier característica o familia nueva debe **pre-registrarse antes** de volver a tocar
VALIDATION; elegir el modelo mirando VALIDATION y reportarlo como si fuera a priori sería el
mismo error que abrir la prueba dos veces.

## 2.15 R2/R3 · inventario, insuficiencia y decisión metodológica

### Inventario antes de ejecutar (R2a)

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

No se sustituyen fechas desconocidas por `CURRENT_TIMESTAMP`, fecha de descarga, mes ordinal ni fecha de consulta. La matriz canónica actualizada es `docs/matrices/B2_disponibilidad_temporal.csv`.

### Adaptadores y F2 (R2b/R2c)

Los cinco adaptadores de `d1_preflight.sql` están definidos, pero no se ejecutan como prueba real: el adaptador de predicciones exige `prediction_at` no nulo y no existe una fecha de predicción acreditada para el dataset. Asignarle una fecha ordinal o de consulta sería inventar evidencia. Se conserva como diagnóstico preparado, no como resultado.

El caso testigo se re-verificó en lectura el 2026-12-12 (clave enmascarada; QID `01c90929…`):

| Versión | Corte | `INDICE_AHORRO` | `PAYLOAD_HASH` (prefijo) | Rol en el instante C1 |
|---|---|---:|---|---|
| v1 | C0 | 2.8733 | `4a23e320` | versión superada; excluida del predictor |
| v2 | C1 | 3.1606 | `02ff4844` | **predictor seleccionado** |
| v3 | C2 | 3.5916 | `6cf3d7a6` | corrección posterior; excluida del predictor |

`V_PC4_PIT_EXAMEN_V2`: 495 filas / 495 unidades; 3 targets nulos; 0 filas con `FECHA_DISPONIBLE > INSTANTE_PREDICCION`. Para el caso testigo: `AHORRO_DISPONIBLE = 3.1606`, `RESULTADO_FUTURO = 3.0526`, `TARGET_CAIDA_M12 = 1`, `FECHA_DISPONIBLE = INSTANTE_PREDICCION = 2026-11-29 14:27:31.531` (QID `01c90929…` / `01c9092a…`). F2 permanece **PARTIAL**: se acredita la exclusión de una corrección tardía en un instante real, pero no la disponibilidad de negocio ni la madurez de etiquetas para todo el dataset, ni tres particiones temporales reales.

No se repite la prueba sintética adicional: la evidencia existente cubre el caso con precisión y no se escribió en objetos heredados.

### Ventanas por fase y comparación equivalente (R3)

| Fase / modelo | Ventana de predicción o asignación | Ventana de features | Cutoff de ajuste | Disponibilidad efectiva | Madurez de etiqueta | Corte | Población | Exclusiones | Evidencia |
|---|---|---|---|---|---|---|---|---|---|
| M1 TRAIN | cohortes 1–5, meses 1–11 | `month <= m` | ordinal (cohortes 1–5) | asumida, no acreditada | no demostrable | `m1-liab-v1` | 4 441 784 pares | cohortes 6 y 8; mes 12 como origen | §2.4.1, §2.14 |
| M1 VALIDATION | cohorte 7, `m11→m12` | `m <= 11` | ordinal (cohorte 7) | asumida, no acreditada | existencia sí; madurez no | `m1-liab-v1` | 86 194 pares | 2 941 ventanas incompletas en la reservada | §2.14; `03_comparacion_m1.md` |
| M1 TEST reservada | cohorte 9, `m11→m12` | `m <= 11` | congelado antes de abrir | asumida, no acreditada | existencia sí; madurez no | `m1-liab-v1` | 88 047 pares | abierta una sola vez; sin reserva nueva | §2.12; `03_comparacion_m1.md` |
| Persistencia | misma que M1 | misma | no aplica | misma | misma | `m1-liab-v1` | misma lista elegible | mismas | `B3_comparacion_modelos.csv` |
| M2 VALIDATION | cohorte 7, ventana meses 9–11 | tres meses consecutivos | congelado | publicación descriptiva | no aplica (segmentación) | `m2-savings-ordinal-v1` | 84 220 entidades | sin etiqueta supervisada | `03_comparacion_m2.md` |
| M2 reservada | cohorte 9, ventana meses 9–11 | tres meses consecutivos | congelado antes de abrir | publicación descriptiva | no aplica (segmentación) | `m2-savings-ordinal-v1` | 86 420 de 89 361 elegibles | una sola evaluación | `03_comparacion_m2.md` |
| `SIGN_REFERENCE` | misma que M2 | misma | no aplica | misma | misma | `m2-savings-ordinal-v1` | misma población/ventana | mismas | `B3_comparacion_modelos.csv` |

M1 se compara con persistencia sobre la misma lista elegible y ventana ordinal; M2 se compara con `SIGN_REFERENCE` sobre la misma población/ventana. **M1 no se compara con M2.** La separación por cohortes es una prueba fuera de muestra de **población**, no una prueba de generalización temporal.

### Prueba de insuficiencia y decisión

- **Instantes con fecha verificada:** 1 (C1 del caso PC4). **Ventanas calendáricas reales para el dataset:** 0. **Etiquetas con `mature_at` verificado:** 0. **Campos sin fecha de negocio/disponibilidad:** `savings_index`, `target_savings`, `attrition` y atributos estáticos de `customers`.
- El TEST original (cohorte 9) ya fue observado; no se recorta ni se reutiliza como ciego. No existe una ventana reservada nueva.
- Un split aleatorio, fechas artificiales o una asignación `1..9` no resuelven la insuficiencia: cambiarían el régimen sin acreditar calendario ni madurez.
- **Decisión:** C2.4 y C3.3 permanecen **PARTIAL**. Se conserva la comparación equivalente dentro del régimen ordinal y se documenta el límite. Cerrarlas exigiría tres ventanas reales con cutoff y no solapamiento indebido, etiquetas maduras al cutoff, una ventana posterior realmente no consultada y autorización explícita de I1. No se reentrena ni se abre una nueva prueba en este trabajo.
- Valores históricos de control (no metas de mejora): M1 MAE TEST 0.335440 vs persistencia 0.311903 (88 047); M2 separación η² 0.285327 vs 0.086912 (86 420 de 89 361).
