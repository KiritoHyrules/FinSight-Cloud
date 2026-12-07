# A1/A2 · monitoreo y alerta — contribución de I2

Evidencia de la contribución de `I2` a `A1` (umbral, definido por `I1`) y `A2` (conexión
de métrica y alerta al flujo). Identidades funcionales `I1`, `I2`, `I3`; sin nombres
personales. Entorno de publicación: `EXAMEN_G9.DEV_I2` sobre `WH_PC4`. QID completos en
`.private/o2/RESUMEN_QIDS.md`; aquí se citan con prefijo de ocho caracteres.

## Contrato de umbrales

`A1` monitorea exclusivamente tres señales del flujo de publicación: **frescura**,
**cobertura** y **deriva de distribución de segmentos**. No monitorea desempeño predictivo
ni error: no hay etiquetas maduras acreditadas fuera de la ventana reservada, así que un
`MAE` u otra métrica de error no forma parte de `A1`.

| Señal | Umbral | Acción esperada |
|---|---|---|
| Frescura de la publicación vigente | antigüedad > **1440 min** (24 h) | alerta de publicación obsoleta; responsable `I2` |
| Cobertura de entidades elegibles | cobertura < **95 %** | alerta de cobertura insuficiente; responsable `I2` |
| Deriva de distribución de segmentos | participación de un segmento **> 10 pp** respecto de su referencia | alerta de deriva de distribución; responsable `I2` |

Referencias de **participación de segmento** acordadas para la comparación: **LOW `0.3492`**,
**MID `0.3196`**, **HIGH `0.3312`**. Estos números son **participaciones de segmentos**
—la proporción (`share`) del total de filas de salida que cae en cada tramo de la
distribución—, **no** valores de `MAE` ni ninguna otra métrica de error. El umbral de
deriva se interpreta como 10 puntos porcentuales (`0.10`) de diferencia en la participación
de un segmento respecto de su referencia congelada.

## Punto de conexión en el flujo de publicación

- `I2` expone la frescura (`generated_at`/`published_at`), la cobertura y las métricas por
  segmento en la publicación vigente (vista y metadatos de publicación).
- La alerta aislada vive en **`DEV_I3.A2_MONITOR_ALERTS`**, propiedad de `I3`.
  `I2` **no** crea ni escribe esa tabla, y **no** escribe filas de alerta en `DEV_I2`.
- El disparo controlado del umbral (`A3`) y la verificación visual de la alerta son de
  `I3`; `I1` mantiene la definición de `A1`.

## Verificación real de A1 (2026-12-07, solo lectura)

Una única consulta de solo lectura sobre
`EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` y
`EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT`, con la identidad individual de I2 (`R_DEV_I2`) /
`WH_PC4` y un `SELECT` de contexto de identidad. Sin escritura, sin `V2`, sin `period_9`,
sin `DEV_I1`/`DEV_I3`/PC3/PC4. La sesión se cerró al terminar para que `WH_PC4` se suspenda
por `auto_suspend=60`.

- QID de la consulta de métricas: `01c8ea51…` (completo en el registro privado).
- Publicación vigente: M1 (86 516 filas) y M2 V1 (84 220 filas) bajo
  `EXPERIMENTAL_ORDINAL` (`axis_version='ordinal-cohort-month/v1'`, cohorte 7, mes 11),
  `published_at=2026-12-07 08:24:38.466` (`TIMESTAMP_NTZ`), total 170 736 filas y 2 tareas.

| Señal | Umbral | Observado | Estado |
|---|---|---|---|
| Frescura M1 | antigüedad > 1440 min | **57 min** al momento de la consulta (`published_at` vs `CURRENT_TIMESTAMP()`) | sin alerta |
| Frescura M2 | antigüedad > 1440 min | **57 min** | sin alerta |
| Cobertura M1 (publicado / elegible M1) | < 95 % | **86 516 / 86 516 = 100.0000 %** | sin alerta |
| Cobertura M2 (publicado / elegible expected) | < 95 % | **84 220 / 88 113 = 95.5818 %** | sin alerta; margen estrecho |
| Publicación M2 sobre publicadas | < 95 % | **84 220 / 84 220 = 100.0000 %** (0 duplicados de entidad) | sin alerta |
| Deriva `INDEX_LOW` | > 10 pp vs 0.3492 | 0.349181; delta −0.000019 (**0.0019 pp**); \|delta\| < 0.0001 | sin alerta |
| Deriva `INDEX_MID` | > 10 pp vs 0.3196 | 0.319592; delta −0.000008 (**0.0008 pp**); \|delta\| < 0.0001 | sin alerta |
| Deriva `INDEX_HIGH` | > 10 pp vs 0.3312 | 0.331228; delta +0.000028 (**0.0028 pp**); \|delta\| < 0.0001 | sin alerta |

Precisión de denominadores: el **88 113** es la población esperada de la cohorte 7 para
**M2** (`EXPECTED_COHORT_ENTITIES` de `V_M2_SAVINGS_METADATA_V1`). La cobertura de **M1**
se mide contra su propia población elegible (86 516), no contra el denominador de M2; por
eso M1 queda en 100 %. No se mide error predictivo: siguen sin existir etiquetas maduras
acreditadas fuera de la ventana reservada.

## A2/F7 · prueba controlada de antigüedad y payload para la demo con I3

- Condición normal: la publicación real tiene 57 min de antigüedad (`<= 1440`), por lo que
  **no** dispara alerta.
- Prueba controlada: `I3` ya verificó la alerta de **frescura > 1440 min** usando
  **1 500 min** y la dejó **persistida** en `DEV_I3.A2_MONITOR_ALERTS`. El estado
  persistido y su ID/QID los registra `I3` en `B5`; `I2` es el **responsable** de la
  acción. Es un caso controlado aislado, no una señal de la publicación real.
- Payload estructurado listo para consumir en `DEV_I3` / demo visual `A3`:

```json
{
  "signal": "freshness",
  "model_task": "M1|M2|X0",
  "run_id": "<run_id de la publicación evaluada>",
  "publication_id": "<uuid vigente>",
  "observed_value": "<minutos o porcentaje>",
  "threshold": "<=1440 min | >=95% | <=10 pp",
  "breached": true,
  "responsible": "I2",
  "action": "marcar obsoleta | bloquear promoción | reportar deriva",
  "evaluated_at": "<UTC>",
  "evidence_qid": "<prefijo de QID>"
}
```

`I2` entrega este contrato de campos; `I3` es quien escribe y demuestra la alerta en su
esquema. No se agregaron servicios ni tareas programadas.

## Primera falla y reintento

El primer intento de la consulta de métricas falló en compilación por usar `rows` como
nombre de CTE (palabra reservada de Snowflake): QID `01c8ea51…a93a`, sin lectura de datos.
Se renombró la CTE y el reintento devolvió las métricas de la tabla anterior (`01c8ea51…`).
El fallo queda registrado; no se reintentó ninguna publicación ni prueba F4/F5/F9.

## Estado y límites

- **A1:** `PASS` sobre la corrida real M1 + M2 V1 (frescura, cobertura y deriva de
  segmentos calculadas con denominadores independientes).
- **A2:** `PARTIAL`/listo. Contrato de métrica, condición normal y payload quedan
  registrados por `I2`; la alerta controlada (1 500 min) ya está persistida por `I3` en
  `DEV_I3.A2_MONITOR_ALERTS`. `I2` no escribe en `DEV_I3`.
- **F7:** no se declara cerrado aquí; falta que `I3` registre el observado/esperado, el ID y
  la acción en `B5` como cierre de `A3`.
- **Aislamiento verificado en la corrida real:** `V_O2_PUBLISHED_OPERATIVE` en 0 filas;
  `V_O2_PUBLISHED_CONTROL` con únicamente `X0` (`14724a1a…`); M1 y M2 vigentes en
  `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` con 170 736 filas.
- **Sin consultas posteriores:** finalizada la consulta de A1 se cerró la conexión; no se
  enviaron consultas adicionales para no impedir la suspensión de `WH_PC4`.

## Referencias

- Definición de monitoreo de `I1` (A1): `docs/monitoreo/A1_definicion.md`.
- Valores de referencia por segmento: `docs/matrices/B3_comparacion_modelos.csv`
  (consolidado por `I1`, con aporte de `I3` para M2).
- Evidencia de publicación, aislamiento y reconciliación X0:
  `docs/evidencias/O2_aceptacion_I2.md`.
- Manifiesto gobernado de la corrida real: `docs/evidencias/MANIFIESTO_GOBERNADO_P2.md`.
