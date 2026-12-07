# 5. Resultados y limitaciones

I1 consolida: F1 a F9, rúbrica, decisión de uso o experimental, restricciones, evidencias faltantes y próximos pasos. No se oculta ningún fallo.

## Resultados verificados

### M1 — predicción cuantitativa (experimental, cerrado)

| Fase | n | Modelo (MAE) | Persistencia (MAE) | Cobertura |
|---|---|---|---|---|
| VALIDATION (cohorte 7, m11→m12) | 86 194 | 0.310363 | **0.284464** | 1.000000 |
| TEST reservada (cohorte 9, m11→m12) | 88 047 | 0.335440 | **0.311903** | 0.992582 |
| TEST · POSITIVE_SAVINGS | 85 361 | 0.334498 | **0.320023** | 0.992466 |
| TEST · ZERO_SAVINGS | 2 686 | 0.365371 | **0.053834** | 0.996291 |

Decisión `EXPERIMENTAL_BASELINE_PREFERRED`, declarada sobre VALIDATION y sostenida en la prueba reservada. La persistencia gana en las dos fases y en los dos segmentos. El segmento de ceros explica la brecha: el modelo predice la media condicional alrededor de 0.325 donde el observado es cero exacto.

La prueba reservada se abrió una sola vez. `M1_HOLDOUT_EVALS` conserva una reserva y `M1_HOLDOUT_REPORTS` un informe.

### M2 — segmentación ordinal (en curso)

La interfaz de ahorro está desplegada y verificada: cuatro columnas, grano entidad × cohorte × mes, seis cohortes con población coincidente con el manifiesto, sin duplicados ni nulos, y alcance en cero. El ajuste real depende de que I2 complete el `USAGE` de esquema para el rol consumidor.

### D1 — disponibilidad temporal (parcial)

Se acreditó el comportamiento histórico de los cortes para el caso testigo: el corte anterior excluye las correcciones tardías y el posterior recupera la versión corregida. No se acredita disponibilidad original, madurez de etiquetas ni tres ventanas cronológicas independientes. F2 no se ejecutó para el examen y no se aprueba por conteo de filas.

## Limitaciones que se conservan

1. **No hay calendario.** Cohorte y mes son ordinales. Ninguna fecha de negocio se inventa y la disponibilidad histórica no está probada por fuente.
2. **Madurez de etiqueta no acreditada.** La ventana ordinal es el supuesto declarado del protocolo, no una medición de madurez.
3. **El modelo pierde contra su referencia.** Publicarlo como operativo sería elegir un resultado peor. Queda como artefacto experimental reproducible y como referencia negativa del caso.
4. **La persistencia tampoco es un modelo operativo acreditado temporalmente.** Es la referencia de comparación, no una alternativa validada en el tiempo.
5. **Provenance del ajuste histórico.** El artefacto de `m1-fit-2` no registró la huella de entrada en su momento; la congelación la verificó después y lo declara como `VERIFIED_AT_FREEZE_ONLY`. No se le atribuye un control que no tuvo.
6. **Una sola apertura de prueba.** No hay una segunda ventana reservada para M1. Cualquier métrica posterior requiere etiquetas maduras acreditadas, que hoy no existen.
7. **M2 no está ajustado todavía.** Su evaluación descriptiva no acredita seguimiento individual ni etiquetas de abandono.

## Estado de M2 (parcial)

Calibración y validación reales sobre `m2-savings-ordinal-v1`: BUILD 417 208 entidades, VALIDATION 84 220 con cobertura 95.58 %, separación COMPOSITE 0.286669 frente a SIGN_REFERENCE 0.088372, y los tres segmentos por encima del 5 %. Decisión preliminar favorable al candidato, tal como exige el criterio pre-registrado.

**F3-M2 queda PARTIAL sobre el criterio congelado.** La prueba reservada se ejecutó una sola vez sobre la interfaz V2: 86 420 de 89 361 entidades elegibles (96.708855 %), separación 0.285327 frente a 0.086912 y tres segmentos sobre el 5 %. El `config_hash` es recomputable con `models/m2/frozen_config.py` y el artefacto verifica por SHA-256. M2 sigue `EXPERIMENTAL`: es segmentación descriptiva y no acredita estabilidad temporal futura ni seguimiento individual.

## Pendientes efectivos

1. ~~Canonicalización del `config_hash` de M2~~ — cumplida: `frozen_config.py` reproduce `bbd2d792…`.
2. Evaluación reservada de M2 — I3.
3. Manifiesto del pipeline real con ambas publicaciones — I2.
4. Reconciliación de los `publication_id` de X0 — I2 e I3.
5. Aceptación del dashboard — I3.
6. Monitoreo integrado: incorporación (I2) y demostración de la alerta (I3).

Detalle y mapa de inserción en `docs/evidencias/CIERRE_Z1.md`.

## F8 — dos decisiones con trazabilidad numérica

Ejecutadas por el participante autorizado en su sesión de Snowsight del 2026-12-07, con el tablero `210a05f` y CSV descargado por selección. Los valores provienen de esas selecciones; no se recalcularon.

**Selección C1** — corte BI `period_1`, predicción ordinal cohorte 7 mes 11, ámbito completo: K03 = 0.530488, K04 = 0.04119201, M1 con índice medio estimado **3.221559** sobre **86 516** entidades. Decisión: revisión diagnóstica del comportamiento del ahorro, con M1 como experimental y la persistencia como referencia. CSV coincidente con la pantalla.

**Selección C2** — mismo corte y filtros: K03 = 0.530488, K04 = 0.04095644, y M2 V1 con `INDEX_LOW` 29 408 (34.92 %), `INDEX_MID` 26 916 (31.96 %) e `INDEX_HIGH` 27 896 (33.12 %) sobre 84 220. Decisión: revisión exploratoria priorizando `INDEX_LOW`, sin equivalencia poblacional con el KPI descriptivo. CSV coincidente.

**Control de consistencia**: las tres participaciones suman 84 220 y sus porcentajes cierran. K03 de C2 y K04 de C2 coinciden con el oráculo de `sql/continuidad/README.md`; `INDEX_LOW` coincide con `docs/evidencias/O2_aceptacion_I2.md`. La leve diferencia entre K04 de C1 y C2 es la corrupción corregida entre cortes, no un cambio de método.

**Límite**: el corte BI y el eje ordinal se mantienen separados; no se afirma correspondencia de población entre ambos, y M1 y M2 siguen siendo experimentales.
