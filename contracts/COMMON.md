# Contrato común G1 — interfaz lógica v0.1

Estado: **interfaz lógica v0.1 ratificada; integración pendiente**. El [PR #1] es la referencia de ratificación. La conformidad abarca la interfaz original; no aprueba nuevos campos ordinales, nombres físicos, permisos efectivos ni resultados de X0. D1 documenta el protocolo temporal por separado. No incluir datos de conexión privados aquí.

| Bloque | Decisión que debe cerrarse | Responsable / estado |
|---|---|---|
| Fuentes | objetos reales autorizados, versiones, dos hechos, grano, dimensiones, seis KPI, corte | I2/I1 · pendiente |
| Dataset | unidad, claves, tipos, nulabilidad, instante, ventana, horizonte, fechas negocio/disponible, features, nulos, etiqueta/madurez, dataset_id/hash, partición | I1 · pendiente D1 |
| Evaluación | train/val/test cronológicos, etiquetas maduras, referencia, métrica, umbral, criterio, segmento crítico y decisión por modelo | I1/I3 · pendiente |
| Modelos | tarea, versión, dataset, dependencias/seed/config, artefacto cloud, ejecución, estado de uso | I1/I3 · pendiente |
| Inferencia | campos semánticos de abajo, tipos, claves, grano, idempotencia, interfaz de scoring | I1/I2/I3 · interfaz lógica ratificada; implementación por verificar en X0 |
| Publicación | candidato/vigente, validaciones, reenvío, restauración, antigüedad, puntero predictivo separado, no disponible/experimental | I2/I3 · reglas lógicas ratificadas; implementación por verificar en X0 |
| Seguridad | identidades separadas, escritura propia, promoción, ACL efectiva, filtros/totales/exportación | I2/I3 · pendiente |
| Evidencia | run_id, QID, versiones, fecha, recurso, esperado/observado, estado, intento, ubicación autorizada | todos · pendiente |

## Interfaz lógica v0.1 (no acredita DDL desplegado)

Contrato lógico de salida de scoring y vista consumidora. Los tipos fijan la interfaz, no describen el entorno desplegado. Normalizar los instantes acreditados a UTC con TIMESTAMP_NTZ (conversión explícita, no descartar zona); usar una representación inequívoca del período y el horizonte. M1 y M2 usan el mismo formato de salida cuando sus resultados son compatibles con el contrato. No asignar fechas ficticias a resultados ordinales.

| Campo | Tipo Snowflake | Nulabilidad / regla |
|---|---|---|
| run_id | VARCHAR | NOT NULL; corrida integral, enlaza eventos |
| operation_id | VARCHAR | NOT NULL; huella de operación canónica, estable ante reenvío |
| model_task | VARCHAR | NOT NULL; M1 o M2 |
| model_version | VARCHAR | NOT NULL; versión inmutable |
| entity_key | VARCHAR | NOT NULL; unidad de análisis estable, no divulgar identidad real |
| prediction_at | TIMESTAMP_NTZ | NOT NULL; instante/asignación UTC |
| horizon | VARCHAR | NOT NULL; token normalizado acordado (p. ej. P1M o ASSIGN para segmentación; ventana en metadatos) |
| input_cut | VARCHAR | NOT NULL; corte accesible |
| dataset_version | VARCHAR | NOT NULL; versión del conjunto congelado |
| generated_at | TIMESTAMP_NTZ | NOT NULL; fecha UTC de generación |
| result_kind | VARCHAR | NOT NULL; QUANTITATIVE / CLASS / SEGMENT |
| result_num | FLOAT | NULL salvo QUANTITATIVE; finito |
| result_label | VARCHAR | NULL salvo CLASS/SEGMENT; etiqueta permitida |
| score | FLOAT | NULL; probabilidad/puntuación si aplica, semántica documentada |
| status | VARCHAR | NOT NULL; CANDIDATE/PUBLISHED/REJECTED en registro de publicación |
| use_status | VARCHAR | NOT NULL; OPERATIVE/EXPERIMENTAL; no equiparar a status de publicación |
| input_hash | VARCHAR | NOT NULL; SHA-256 de entrada canónica/versionada |

- Clave lógica de predicción = (model_task, model_version, entity_key, prediction_at, horizon). Historial de candidatos/publicaciones conserva operation_id además de la clave; la vista vigente expone solo una publicación compatible por clave. No confiar en PK/UNIQUE de tablas estándar: verificar GROUP BY/HAVING COUNT(*) > 1, cobertura, nulos, tipos, corte, resultado y coherencia explícitamente antes de promover.
- operation_id deriva de tarea, versión de modelo, versión de dataset, corte, instante/horizonte o ventana de scoring, huella de entrada y parámetros canónicos de scoring; excluir run_id, hora de ejecución e intento. Ratificar algoritmo de serialización (orden estable, UTC, null explícito, sin concatenaciones ambiguas) en G1. run_id identifica ejecución, intento se registra aparte. Mismo operation_id + misma huella: no cambiar resultados ni puntero; registrar reenvío. Misma clave lógica con huella diferente: nueva operación/version candidata, mantener historial y publicar solo tras validación por I2; nunca mutar silenciosamente la versión previa. Colisión o misma operación con salida distinta: bloquear y auditar.
- I1/I3 exponen cada uno una invocación remota de scoring con entrada versionada sin etiquetas: `score_<task>(dataset_version, input_cut, model_version, prediction_at, horizon, run_id)` como interfaz lógica, no nombre físico obligatorio. G1 fija procedimiento/comando real, parámetros, objeto de entrada y salida, mecanismo de retorno e identidad ejecutora. P1 llama a ambos; la app lee exclusivamente la vista publicada con esquema ratificado, no candidatos ni artefactos directos. Registrar cobertura, versión, horizonte, frescura y corte a nivel de publicación. Si incompatibles, no mostrar predicción (no confundir con cero). ACL previa a agregación/exportación y denegación por defecto.
- Ejemplo exclusivamente sintético de control X0: tarea M1, versión demo-v1, entidad TEST-001, instante 2026-01-01T00:00:00 UTC, horizonte P1M, corte TEST-C1, result_kind QUANTITATIVE, result_num 2.5, result_label NULL, score NULL, status CANDIDATE, use_status EXPERIMENTAL. Para M2 clasificación/segmentación: mismo esquema, result_num NULL, result_label de catálogo aprobado; score solo si aplica. Completar run_id, operation_id, dataset_version, generated_at e input_hash desde la corrida de control; no convertir ejemplo en resultado real.
- Dataset: clave de observación definida por unidad, instante, horizonte y período objetivo; definir features permitidas, nulos, fechas disponibles y etiqueta madura. Etiquetas separadas físicamente del scoring, sin columnas futuras en inputs de inferencia. D1 congela ventanas, calidad, población, elegibilidad y protocolo antes de abrir holdout; G1 no inventa fechas.

Fuentes técnicas: [constraints de Snowflake](https://docs.snowflake.com/en/sql-reference/constraints-overview), [seguridad Streamlit](https://docs.snowflake.com/en/developer-guide/streamlit/object-management/security), [restricted caller’s rights](https://docs.snowflake.com/en/developer-guide/streamlit/features/restricted-callers-rights).

## Puntos de revisión para I2 e I3

La ratificación de v0.1 es lógica. En X0 se verifica el recorrido `entrada versionada → scoring → candidato → publicación → vista consumidora`, sin adaptar cada consumidor a un formato distinto.

| Revisor | Decisión necesaria para ratificar | Evidencia esperada |
|---|---|---|
| I2 · productor y publicación | Invocación y retorno de scoring; objeto de entrada sin etiquetas; objetos candidato y publicado; identidad ejecutora; grano y esquema; serialización de huellas y publicación por un solo responsable. | Una salida candidata comprobable y un reenvío que conserva resultado y puntero; salida inválida retenida sin alterar lo publicado. |
| I3 · consumo | Vista y columnas que leerá la app; unidades, zona horaria y horizonte; comportamiento ante corte incompatible o salida experimental; filtros aplicados antes de agregaciones y exportación. | El control X0 se consume desde la interfaz acordada; dos perfiles ven solo su ámbito. |
| I1 · datos y scoring | Alinear claves y tipos entre dataset y scoring; conservar versiones y cortes; entregar a P2 solo features disponibles para inferencia. | El contrato distingue las entradas de scoring de las etiquetas y del protocolo de evaluación; [D1](../docs/informe/02_preparacion_temporal.md) documenta las decisiones temporales aún abiertas. |

Para revisar **antes** de X0, basta acordar la interfaz y el esperado de cada control. El PR de ratificación debe dejar explícito qué se aprobó, qué falta verificar en cloud y quién lo verifica. No bloquear el acuerdo lógico por fechas de particiones aún desconocidas; no declarar resueltos los nombres físicos, permisos, runtime o evidencia X0 sin verificarlos.

### Decisiones de I1 para el scoring

- Vincular cada ejecución a una versión inmutable del dataset y su manifiesto de entrada: corte, grano, esquema ordenado de predictores y huella. Seleccionar por lista permitida de columnas; el objetivo, su madurez y los valores de períodos futuros quedan fuera de la entrada de scoring.
- Mantener el período objetivo en el grano del dataset. Al proyectar a la interfaz común, verificar que el horizonte y el instante identifican un solo período objetivo por clave lógica; si no, bloquear la proyección y resolver el grano con I2 e I3 antes de ratificar.
- Conservar ausencia como NULL, distinta de cero o un valor negativo observado. D1 decidirá exclusiones y elegibilidad con evidencia; la falta de histórico no se sustituye con fechas inferidas ni modifica los estados de publicación.

## Ratificación

- I1: conformidad con la interfaz lógica y las reglas de entrada anteriores; sin congelar población, ventanas ni nombres físicos.
- I2: conformidad registrada en el [PR #1](https://github.com/KiritoHyrules/FinSight-Cloud/pull/1) para invocación y retorno, entrada sin etiquetas, separación candidato/publicado, huellas, publicador único y punteros de continuidad y predicción separados. Los permisos efectivos y nombres físicos se validarán en X0.
- I3: conformidad con la interfaz lógica consumidora comunicada por I3 por canal interno y [registrada por I2](https://github.com/KiritoHyrules/FinSight-Cloud/pull/1#issuecomment-7472111289) el 2026-12-07. No se presenta como una aprobación directa de I3 en GitHub.
- Versión aprobada: **v0.1**, interfaz lógica original. Referencia: hilo de ratificación del [PR #1]. La integración se identifica por separado mediante el SHA de squash.
- Fuera de esta aprobación: extensión ordinal, evidencias de D1, nombres físicos, permisos efectivos y ejecución de X0. Hasta ratificar la extensión, los resultados ordinales quedan en el entorno experimental autorizado y no se publican como predicciones operativas actuales.

[PR #1]: https://github.com/KiritoHyrules/FinSight-Cloud/pull/1

## Extensión ordinal compatible (ratificada)

Aditiva. No cambia nada de lo anterior: v0.1 sigue siendo la interfaz operativa y sus consumidores no se tocan. Esta sección solo agrega una representación separada para resultados experimentales sin fecha acreditada.

- **Identidad.** `(model_task, model_version, entity_key, axis_version, prediction_cohort, prediction_month, horizon)`. Cohorte y mes son enteros; `(2, 11)` y `(1, 12)` son instantes distintos aunque compartan índice derivado. `prediction_at` es `NULL` en esta ruta y no se rellena con una fecha inventada.
- **`axis_version`** versiona la definición del eje y entra en la clave y en la huella; cambiarla exige un valor nuevo. **`input_cut`** nombra un manifiesto versionado y su alcance de eje, cohorte y mes; no es una fecha.
- **Horizonte por tarea.** M1 usa `P1M`; M2 usa `ASSIGN`. No son intercambiables ni generalizables a toda la ruta.
- **Nombres físicos implementados** (verificados contra `2878d05`): `instant_kind = 'ORDINAL_EXPERIMENTAL'`, `pointer_scope = 'EXPERIMENTAL_ORDINAL'`, vista `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL`, historial `V_O2_PUBLICATION_HISTORY`, `prediction_at` nullable.
- **Estado.** `use_status = 'EXPERIMENTAL'`. Un resultado ordinal no puede satisfacer el filtro de la vista operativa, que exige `pointer_scope = 'CONSUMER'` y `use_status = 'OPERATIVE'`. Se consume por la vista experimental separada.
- **Compatibilidad.** No se recalculan los `operation_id` ni las huellas ya emitidas por v0.1. La extensión se ratificó sobre la versión `65facfc` por I2 e I3, por canal interno.

Detalle completo en `contracts/ORDINAL_EXTENSION.md`.
