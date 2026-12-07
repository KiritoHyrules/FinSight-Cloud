# Consumo ordinal de publicaciones reales · I3

El 2026-12-07 a las 16:29:27 UTC, `R_AUDITOR` consultó directamente
`EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` en `WH_PC4`.
Ambos modelos estaban visibles simultáneamente en VALIDATION, cohorte 7,
mes 11, con el eje `ordinal-cohort-month/v1`.

| Tarea | Filas esperadas según I2 | Filas observadas | Publicaciones | Claves inválidas o duplicadas | Filas fuera del contrato |
|---|---:|---:|---:|---:|---:|
| M1 · P1M · QUANTITATIVE | 86.516 | 86.516 | 1 | 0 | 0 |
| M2 V1 · ASSIGN · SEGMENT | 84.220 | 84.220 | 1 | 0 | 0 |

El primer sondeo, mientras seguía la publicación, observó cero filas por tarea.
La comprobación posterior de coexistencia y contrato dio `PASS` desde
la identidad consumidora. El cruce de los identificadores exactos con el
manifiesto de I2 queda pendiente de recibirlo. El resultado completo y su
QID se localizan con `FIN-O2-REAL-ORDINAL-I3` en el historial restringido.
