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

**F3-M2 queda PARTIAL.** La prueba reservada de M2 no se ejecutó: es de I3, una sola vez, sobre la interfaz V2 y con el artefacto congelado. El `config_hash` declarado sigue pendiente de su regla de canonicalización, así que hoy vale como identificador y no como prueba recomputable.

## Pendientes efectivos

1. Canonicalización del `config_hash` de M2 — I3.
2. Evaluación reservada de M2 — I3.
3. Manifiesto del pipeline real con ambas publicaciones — I2.
4. Reconciliación de los `publication_id` de X0 — I2 e I3.
5. Aceptación del dashboard — I3.
6. Monitoreo integrado: incorporación (I2) y demostración de la alerta (I3).

Detalle y mapa de inserción en `docs/evidencias/CIERRE_Z1.md`.
