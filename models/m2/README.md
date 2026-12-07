# m2

I3 · M2/F3. **Segmentación descriptiva experimental congelada** sobre
`EXAMEN_G9.DEV_I1.V_M2_SAVINGS_INPUT_V1`. Estado de uso: `EXPERIMENTAL`;
`score = NULL`; no es una predicción operativa ni se publica en el puntero v0.1.

## Artefacto congelado

- `model_version`: `m2-savings-segmentation-v1`; `dataset_version`: `m1-liab-v1`;
  `input_cut`: `m2-savings-ordinal-v1`; horizonte `ASSIGN`.
- Ventana `[m-2, m-1, m]` consecutiva; cero observado cuenta, ausencia no se
  imputa. Instante de asignación fijado en `m = 11` para train y validación,
  porque la cohorte de validación solo expone los meses 9–11.
- Índice candidato `COMPOSITE`: nivel y cambio estandarizados sumados, menos el
  rango estandarizado; cortes por terciles de entrenamiento.
- Referencia `SIGN_REFERENCE`: signo de `savings_index` en `m`.
- Configuración inmutable en [`frozen_artifact_v1.json`](frozen_artifact_v1.json).
- SQL reproducible de solo lectura: [`frozen_fit_v1.sql`](frozen_fit_v1.sql) y
  [`frozen_validate_v1.sql`](frozen_validate_v1.sql).
- `config_hash` (SHA-256 del subconjunto canónico de configuración):
  `bbd2d79298cd1b7a3a6e39523ac80d95c11f87be241c762e8b5938dab3fc198a`.

## Métrica, elegibilidad y guardas

- Métrica: separación = suma de cuadrados entre grupos en las tres dimensiones
  estandarizadas (nivel, cambio, rango) dividida por la suma total de cuadrados
  (eta²), en la escala de entrenamiento congelada; se reportan cuota por
  segmento y cobertura = elegibles / entidades esperadas de la cohorte.
- Criterio: candidato con separación estrictamente mayor que la referencia de
  signo y tres segmentos con al menos 5 % de las filas elegibles.
- Elegibilidad: entidad × cohorte × mes de asignación con ahorro observado en
  `m-2`, `m-1` y `m` consecutivos; cero observado cuenta, ausencia no se imputa,
  y ventanas incompletas o inválidas se excluyen y se cuentan.
- `period_9` **quedó fuera de BUILD y VALIDATION**: solo se leyó cohortes 1–5 (BUILD) y
  cohorte 7 (VALIDATION); la interfaz `m2-savings-ordinal-v1` excluye las
  cohortes 6, 8 y 9.

### Canonicalización de `config_hash`

La proyección `m2-frozen-config-v1` toma estos campos raíz del artefacto:
`model_task`, `model_version`, `dataset_version`, `input_cut`, `result_kind`,
`use_status`, `horizon`, `anchor_month`, `window`, `eligibility`, `reference`,
`candidate`, `scale`, `cuts`, `metric` y `selection_criterion`. Conserva el
orden de los arreglos y los tipos JSON, incluidas las cadenas decimales de
`scale` y `cuts`. Usa claves ordenadas en todos los objetos, separadores
`,` y `:` sin espacios, Unicode sin escape ASCII y ningún salto de línea final.
La huella es el SHA-256 de esos bytes UTF-8 en hexadecimal minúsculo.
Los resultados y los metadatos de ejecución quedan fuera de la proyección.

`python models/m2/frozen_config.py` reproduce el hash declarado y verifica la
integridad contra el [manifiesto](frozen_config_manifest_v1.json).
`--canonical-json` emite los bytes de la proyección y `--reserved-sql` genera
la consulta con los decimales congelados. V1 identifica el corte de ajuste y
V2 identifica la entrada de la evaluación reservada.

## Resultado observado

| Fase | Cohorte(s) | n elegible | Cobertura | Separación |
|---|---|---|---|---|
| BUILD (fit) | 1–5 | 417 208 | 95.98 % | — |
| VALIDATION | 7 | 84 220 | 95.58 % | COMPOSITE 0.286669 · signo 0.088372 |

Candidato `COMPOSITE`: `INDEX_LOW` 34.9 %, `INDEX_MID` 32.0 %, `INDEX_HIGH`
33.1 %. Supera la referencia en separación y los tres segmentos superan el 5 %
del criterio pre-registrado, por lo que se selecciona como experimental; la
referencia se conserva para comparación. En validación la referencia de signo
solo tiene dos grupos no vacíos (positivo 97.0 %, cero 2.9 %).

Ejecución real con `R_AUDITOR` en `WH_PC4` (X-Small, `auto_suspend = 60s`,
sesiones cerradas). Los QID quedan pendientes de registrar en la evidencia
privada; este directorio guarda solo el artefacto, el SQL y el resumen agregado.

## Cohorte reservada

La evaluación única de V2 quedó registrada en el informe de M2 y las
contribuciones B3/B5 de I3. El criterio congelado obtuvo `PASS`.
