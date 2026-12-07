# 2. Preparación temporal

**D1 — protocolo candidato, no ratificado.** Este documento separa dos cosas que no deben
confundirse: una **evaluación retrospectiva experimental por cohortes** (factible y
reproducible hoy) y una **evaluación temporal plenamente acreditada** (no demostrable con
las fuentes disponibles). Todo resultado de M1 bajo el régimen A se reporta como
diagnóstico, nunca como evidencia de madurez ni de generalización temporal.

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

Con TRAIN = period_1…6, VALIDATION = period_7…8 y TEST = period_9, referido al ancla
`A₁` de la primera cohorte:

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

## 2.5 Instante de predicción, disponibilidad y PIT

Unidad de modelado M1: par (`ID`, `month m`) con horizonte `m+1` dentro de la misma
cohorte. El instante de predicción candidato es el cierre del mes `m`; el objetivo es el
ahorro del mes `m+1`.

| Pregunta | Estado | Evidencia |
|---|---|---|
| ¿El valor del mes `m` es un agregado mensual? | Sí | Diccionario: saldo mensual promedio |
| ¿Estaba disponible al cierre del mes `m`? | **Asumido, no acreditado** | Ninguna fuente documenta el instante de disponibilidad del agregado |
| ¿La etiqueta `m+1` existe y es posterior al instante? | Sí, demostrable | `m+1 ≤ 12` pertenece a la misma extracción; el vintage es el mes del período |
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
| Ahorro del mes `m+1` (M1) | Observado dentro de la misma extracción | **Sí**: `m+1 ≤ 12` y el vintage del período es su mes 12 |
| `attrition` (M2/I3) | Futuro t+n (FAQ Q15) | **No** desde datos de la cohorte |
| Cualquier etiqueta de period_7…9 | No existe en el origen | **No**: son universo de prueba, sin `attrition` |

Por eso `attrition` queda prohibida para M1, y M2 no puede asumir etiquetas en las
cohortes 7–9. Esto se comunica a I3 explícitamente (§2.10).

## 2.7 Los dos regímenes de evaluación

| | **Régimen A — experimental ordinal** | **Régimen B — acreditado** |
|---|---|---|
| Qué se prueba | Desempeño fuera de muestra **de población** entre cohortes ordenadas | Generalización temporal con disponibilidad demostrada |
| Separación de entidad | Exacta (IDs disjuntos) | Exacta |
| Separación de calendario | Marginal (2 y 1 mes de borde) | Completa por ventana |
| Madurez de etiqueta M1 | Demostrable | Demostrable |
| Disponibilidad del predictor | Asumida | Demostrada |
| Fechas verificadas | No | Requeridas |
| Estado | **Disponible** | **No disponible con estas fuentes** |
| Uso permitido | Diagnóstico, comparación modelo vs referencia, cobertura, errores por segmento | Afirmaciones de generalización temporal |

El régimen B no se declara cerrado ni se simula. Se documenta como no acreditado. Los
resultados de A se etiquetan `EXPERIMENTAL` en el artefacto y en B3.

## 2.8 Estructura física prevista (etiquetas separadas)

| Objeto (DEV_I1, nombres a ratificar) | Contenido | Uso |
|---|---|---|
| `M1_STG_SAVINGS` | `period, month, id, savings_index` (NULL = ausencia) | Carga fiel del extracto proyectado |
| `M1_FEATURES` | `id, period, month, savings_lag0` + metadatos de instante | Entrada de scoring; nunca contiene el objetivo |
| `M1_LABELS` | `id, period, target_month, target_savings` | Se une **solo** en ajuste/evaluación |
| `M1_PARTITIONS` | `period → TRAIN/VALIDATION/TEST` | Congelada, versionada |
| `M1_RUNS` / `M1_METRICS` / `M1_ARTIFACTS` | `run_id`, versión de dataset, hash de código, config, MAE global y por segmento | Trazabilidad B7 |

Reglas de calidad que se validan antes de ajustar: etiqueta no nula, predictores numéricos
finitos, claves duplicadas = 0, y **la misma población** para modelo y baseline de
persistencia. Ausencia, cero observado y negativo se conservan por separado; no se imputa
el objetivo ni se convierte ausencia en 0.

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

## 2.12 Qué falta para cerrar D1

1. Autorización de ingesta persistente en `EXAMEN_G9.DEV_I1` por I2, con alcance y tamaño.
2. Ratificación del protocolo del régimen A como etiqueta de alcance, y aceptación explícita
   de que el régimen B no es acreditable con estas fuentes.
3. Freeze de métrica (MAE) y segmento crítico antes de tocar la prueba.
4. Confirmación de que el solapamiento de calendario se reporta como límite en B2/B3.

**Puerta a M1:** G1 ratificado, protocolo congelado, prueba reservada separada y
autorización de carga/cómputo. Con eso, M1 se ejecuta en Snowflake sin nueva aprobación
general, reportando `EXPERIMENTAL`.
