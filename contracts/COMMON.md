# Contrato común G1 — DRAFT

Estado: **NO RATIFICADO**. I1 consolida; I2 valida productor/publicación; I3 valida consumidor. Confirmar en PR por los tres. Los nombres abajo son semánticos, no DDL aprobado. G1 congela interfaz mínima; D1 completa protocolo temporal antes de ajuste y prueba. No incluir datos de conexión privados aquí.

| Bloque | Decisión que debe cerrarse | Responsable / estado |
|---|---|---|
| Fuentes | objetos reales autorizados, versiones, dos hechos, grano, dimensiones, seis KPI, corte | I2/I1 · pendiente |
| Dataset | unidad, claves, tipos, nulabilidad, instante, ventana, horizonte, fechas negocio/disponible, features, nulos, etiqueta/madurez, dataset_id/hash, partición | I1 · pendiente D1 |
| Evaluación | train/val/test cronológicos, etiquetas maduras, referencia, métrica, umbral, criterio, segmento crítico y decisión por modelo | I1/I3 · pendiente |
| Modelos | tarea, versión, dataset, dependencias/seed/config, artefacto cloud, ejecución, estado de uso | I1/I3 · pendiente |
| Inferencia | campos semánticos de abajo, tipos, claves, grano, idempotencia, interfaz de scoring | I2/I1/I3 · pendiente |
| Publicación | candidato/vigente, validaciones, reenvío, restauración, antigüedad, puntero predictivo separado, no disponible/experimental | I2/I3 · pendiente |
| Seguridad | identidades separadas, escritura propia, promoción, ACL efectiva, filtros/totales/exportación | I2/I3 · pendiente |
| Evidencia | run_id, QID, versiones, fecha, recurso, esperado/observado, estado, intento, ubicación autorizada | todos · pendiente |

## Interfaz mínima propuesta v0.1 — ratificar en G1 (no DDL desplegado)

Contrato lógico de salida de scoring y vista consumidora. Los tipos siguientes son decisiones propuestas, no introspección del entorno. Ajustar una sola vez en G1 según unidades reales; registrar nombres físicos y versión. Normalizar tiempos a UTC con TIMESTAMP_NTZ (conversión explícita, no descartar zona); período/horizonte con representación inequívoca acordada. M1 y M2 usan el mismo formato de salida aunque sus datasets difieran.

| Campo | Tipo Snowflake propuesto | Nulabilidad / regla |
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

La propuesta v0.1 sigue siendo lógica. Revisar el recorrido `entrada versionada → scoring → candidato → publicación → vista consumidora` con un caso de control X0, sin adaptar cada consumidor a un formato distinto.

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
- I3: pendiente
- Versión aprobada / PR / fecha: pendiente
- Pendientes D1 y decisiones que no bloquean interfaces: pendiente
