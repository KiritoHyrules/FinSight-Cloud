# M2 — resultados reales de BUILD y VALIDATION

Resumen congelado con datos reales. El artefacto inmutable y el SQL reproducible
viven en la rama `feat/i3-m2-closure` (`models/m2/frozen_artifact_v1.json`,
`frozen_fit_v1.sql`, `frozen_validate_v1.sql`); este archivo deja los resultados
en el PR de M2 sin duplicar esos artefactos.

- `config_hash` (SHA-256 configuración canónica):
  `bbd2d79298cd1b7a3a6e39523ac80d95c11f87be241c762e8b5938dab3fc198a`
- `model_version`: `m2-savings-segmentation-v1`
- `dataset_version`: `m1-liab-v1` · `input_cut`: `m2-savings-ordinal-v1`
- `result_kind=SEGMENT`, `use_status=EXPERIMENTAL`, `horizon=ASSIGN`, `score=NULL`
- Ancla `m=11`; ventana `[m-2, m-1, m]` consecutiva; cero observado cuenta, la
  ausencia no se imputa; ventanas incompletas o inválidas se excluyen y se
  cuentan.

## Métrica y criterio

Separación = suma de cuadrados entre grupos en tres dimensiones estandarizadas
(nivel, cambio, rango) / suma total de cuadrados (eta²), en la escala de
entrenamiento congelada. Se reportan cuota por segmento y cobertura =
elegibles / entidades esperadas. Criterio pre-registrado: separación del
candidato estrictamente mayor que la referencia de signo y tres segmentos con al
menos 5 % de las filas elegibles.

## Resultados observados

| Fase | Cohorte(s) | n elegible | Cobertura | Separación |
|---|---|---|---|---|
| BUILD (fit) | 1–5 | 417 208 | 95.98 % | — |
| VALIDATION | 7 | 84 220 | 95.58 % | COMPOSITE 0.286669 · signo 0.088372 |

- Candidato `COMPOSITE`: `INDEX_LOW` 34.9 %, `INDEX_MID` 32.0 %, `INDEX_HIGH`
  33.1 %.
- Referencia `SIGN_REFERENCE`: positivo 97.0 %, cero 2.9 % (sin negativos en
  validación).
- Decisión: candidato seleccionado como experimental; referencia conservada.

## Guardas

- `period_9` **no se consultó**: solo se leyeron cohortes 1–5 (BUILD) y 7
  (VALIDATION); `m2-savings-ordinal-v1` excluye las cohortes 6, 8 y 9.
- La cohorte reservada requiere `m2-savings-ordinal-v2` y autorización explícita
  tras cerrar la evaluación `TEST` de M1.
- Ejecución real con `R_AUDITOR` en `WH_PC4` (X-Small, `auto_suspend = 60s`,
  sesiones cerradas). Los QID quedan en evidencia privada.
