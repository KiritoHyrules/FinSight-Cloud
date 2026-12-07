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

## Ratificación

- I1: pendiente
- I2: pendiente
- I3: pendiente
- Versión aprobada / PR / fecha: pendiente
- Pendientes D1 y decisiones que no bloquean interfaces: pendiente
