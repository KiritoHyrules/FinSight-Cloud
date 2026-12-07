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
| Frescura de la publicación vigente | antigüedad > **1440 min** (24 h) | alerta de publicación obsoleta |
| Cobertura de entidades elegibles | cobertura < **95 %** | alerta de cobertura insuficiente |
| Deriva de distribución de segmentos | participación de un segmento **> 10 pp** respecto de su referencia | alerta de deriva de distribución |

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

## Señales sobre la publicación real M1 + M2 V1

La corrida real del 2026-12-07 dejó vigentes M1 (86 516 filas) y M2 V1 (84 220 filas)
bajo `EXPERIMENTAL_ORDINAL` (`axis_version='ordinal-cohort-month/v1'`, cohorte 7, mes 11).
Las tres señales de `A1` se calcularon sobre esa publicación real, sin escribir en
`DEV_I3` y sin consultar `V2` ni `period_9`.

| Señal | Umbral | Observado | Estado esperado |
|---|---|---|---|
| Frescura | antigüedad > 1440 min | 5 min al momento de la verificación (`published_at=2026-12-07 08:24:38.466`, `TIMESTAMP_NTZ`) | sin alerta |
| Cobertura M1 | cobertura < 95 % | 86 516 / 88 113 = **0.981876** (98.19 %) | sin alerta |
| Cobertura M2 | cobertura < 95 % | 84 220 / 88 113 = **0.955818** (95.58 %) | sin alerta; margen estrecho |
| Deriva `INDEX_LOW` | > 10 pp vs 0.3492 | 0.349181; diferencia 0.000019 (0.0019 pp) | sin alerta |
| Deriva `INDEX_MID` | > 10 pp vs 0.3196 | 0.319592; diferencia 0.000008 (0.0008 pp) | sin alerta |
| Deriva `INDEX_HIGH` | > 10 pp vs 0.3312 | 0.331228; diferencia 0.000028 (0.0028 pp) | sin alerta |

El denominador de cobertura es `EXPECTED_COHORT_ENTITIES=88 113` de
`V_M2_SAVINGS_METADATA_V1` para la cohorte 7. No se mide error predictivo: siguen sin
existir etiquetas maduras acreditadas fuera de la ventana reservada. QID de la
verificación A1: `01c8ea1d…`.

## Estado y límites

- **Estado:** `PARTIAL`. El contrato de métrica, los umbrales, el aislamiento del sumidero
  y las señales sobre la publicación real quedan registrados por `I2`; la ejecución remota
  de la alerta en `DEV_I3.A2_MONITOR_ALERTS` no se ejecutó aquí para respetar la
  restricción de no tocar `DEV_I3`. No se declara `F7` como cerrado.
- **Aislamiento verificado en la corrida real:** `V_O2_PUBLISHED_OPERATIVE` en 0 filas;
  `V_O2_PUBLISHED_CONTROL` con únicamente `X0` (`14724a1a…`); M1 y M2 vigentes en
  `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` con 170 736 filas; verificación final `PASS` ·
  QID `01c8ea1d…`.
- **Pendiente de coordinación:** `I3` ejecuta el caso controlado en
  `DEV_I3.A2_MONITOR_ALERTS` y registra observado/esperado e ID en `B5`; `I1` consolida la
  definición y la evidencia en `B5`/`B7`.

## Referencias

- Definición de monitoreo de `I1` (A1): `docs/monitoreo/A1_definicion.md` (PR #3).
- Valores de referencia por segmento: `docs/matrices/B3_comparacion_modelos.csv`
  (consolidado por `I1`, con aporte de `I3` para M2).
- Evidencia de publicación y aislamiento: `docs/evidencias/O2_aceptacion_I2.md`.
