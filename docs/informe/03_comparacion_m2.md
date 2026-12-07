# 3. Comparación — aporte M2

I3 · M2/F3. Segmentación descriptiva experimental del ahorro. No es una
predicción operativa: `use_status = EXPERIMENTAL` y `score = NULL`.

## Decisión y protocolo congelado

- Asignación descriptiva por entidad, cohorte y mes de asignación
  (`horizon = ASSIGN`).
- Ventana `[m-2, m-1, m]` consecutiva; el cero observado cuenta y la ausencia no
  se imputa.
- Instante de asignación fijado en `m = 11` para entrenamiento y validación,
  porque la cohorte de validación solo expone los meses 9–11.
- Candidato `COMPOSITE`: nivel y cambio estandarizados sumados, menos el rango
  estandarizado; cortes por terciles de entrenamiento.
- Referencia `SIGN_REFERENCE`: signo del ahorro observado en `m`.
- Criterio pre-registrado antes de leer validación: separación del candidato
  estrictamente mayor que la referencia y tres segmentos con al menos 5 % de la
  población elegible.

## Datos y ejecución

- `dataset_version = m1-liab-v1`, `input_cut = m2-savings-ordinal-v1`; lectura
  exclusiva de `V_M2_SAVINGS_INPUT_V1` y `V_M2_SAVINGS_METADATA_V1`.
- Ejecución real en Snowflake con `R_AUDITOR` en `WH_PC4` (X-Small,
  `auto_suspend = 60s`, sesiones cerradas).
- Fit: cohortes 1–5, `train_n = 417 208`, cobertura 95.98 %.
- Validación: cohorte 7, `n = 84 220`, cobertura 95.58 % (84 220 / 88 113).

## Resultado

| Método | Separación | Segmentos |
|---|---|---|
| COMPOSITE (candidato) | 0.286669 | INDEX_LOW 34.9 %, INDEX_MID 32.0 %, INDEX_HIGH 33.1 % |
| SIGN_REFERENCE | 0.088372 | POSITIVE 97.0 %, ZERO 2.9 % |

El candidato supera la referencia en separación y mantiene tres segmentos por
encima del 5 %, por lo que se selecciona como experimental; la referencia se
conserva para comparación. En validación la referencia de signo solo tiene dos
grupos no vacíos.

## Evaluación reservada en V2

I3 ejecutó una vez la consulta de solo lectura en Snowflake el 2026-12-07 a las
16:08:32 UTC con `R_AUDITOR` y `WH_PC4`. Entrada `m1-liab-v1`,
`m2-savings-ordinal-v2`, cohorte 9, meses 9–11 y ancla 11. Se aplicaron el
artefacto, la referencia, la escala y el criterio congelados en V1.
`EXPLAIN` verificó la compilación y la evaluación completó el primer intento.
El registro íntegro es localizable por fecha, rol y prefijo de etiqueta
`FIN-M2-RESERVED-V2-I3-` en el historial restringido de Snowflake.

Las vistas V2 entregaron 263.939 filas y 89.361 entidades, conforme al
manifiesto. Se excluyeron 2.941 ventanas incompletas. Quedaron 86.420 elegibles
(96,708855 %). Hubo cero filas fuera de alcance, filas adicionales por clave
y grupos con clave de entidad nula.

| Método | Separación η² | Distribución |
|---|---:|---|
| COMPOSITE | 0,285327 | LOW 35,6249 %, MID 33,1439 %, HIGH 31,2312 % |
| SIGN_REFERENCE | 0,086912 | POSITIVE 97,0319 %, ZERO 2,9681 %, NEGATIVE 0 % |

El candidato superó la separación de la referencia y cada uno de sus tres
segmentos superó el mínimo congelado de 5 %. F3-M2 obtuvo `PASS` para este
criterio. Frente a VALIDATION, la separación varió de 0,286669 a 0,285327
y HIGH bajó de 33,1228 % a 31,2312 %. El segmento de ahorro negativo de la
referencia siguió vacío; esa referencia concentra al 97,03 % de la población
en un solo grupo. M2 queda como segmentación descriptiva `EXPERIMENTAL`.
La V2 se usó exclusivamente para la evaluación reservada.

## Límites

- El QID, run_id y la identidad ejecutora quedan en el historial restringido.
- El artefacto inmutable y el SQL reproducible están en `models/m2/`. El
  resultado describe estabilidad entre cohortes al mismo mes relativo.
