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

## Límites y siguiente paso

- Se reportan cifras agregadas; los QID quedan en la evidencia privada.
- `period_9` no se abrió. La estabilidad en la cohorte reservada requiere la
  interfaz versionada `m2-savings-ordinal-v2` y autorización explícita, después
  de cerrar la evaluación `TEST` de M1.
- El artefacto inmutable y el SQL reproducible están en `models/m2/`.
