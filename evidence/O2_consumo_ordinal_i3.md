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
la identidad consumidora. El resultado completo y su
QID se localizan con `FIN-O2-REAL-ORDINAL-I3` en el historial restringido.

## Cotejo del manifiesto gobernado

El 2026-12-07 a las 16:55:57 UTC se verificaron todas las filas de ambas
publicaciones en la vista vigente. Los `run_id`, `publication_id`,
`operation_id`, `input_hash` y versiones coincidieron con el manifiesto del
commit `7e411be`. Se confirmaron 170.736 filas y las participaciones M2
por conteo: LOW 29.408, MID 26.916, HIGH 27.896. El primer lote de consultas
se interrumpió por demora sin resultado verificable; el reintento de lectura
completó el cotejo. QID e identidad quedaron en el historial restringido con
la etiqueta `FIN-I3-P2-MANIFEST-DASHBOARD`.

## F5 y A3 en el tablero

- F5: el manifiesto P2 documenta el bloqueo y la restauración en SQL. La
  visibilidad del resultado restaurado, la conservación del corte descriptivo
  y el mensaje ante una selección incompatible quedan sin evidencia de UI.
- A3: se releyó la alerta controlada ya persistida en `DEV_I3.A2_MONITOR_ALERTS`.
  Coincidieron una fila, edad de 1500 min, umbral de 1440 min, acción y
  responsable I2. La lectura preservó la ejecución F7 original. Falta mostrar
  esa alerta en el tablero.
- El inventario de `EXAMEN_G9` consultado con `R_AUDITOR` devolvió
  `F1_KPI_RECON` y `U1_SMOKE`. La verificación visual requiere el tablero
  integrado y una sesión autorizada para abrirlo.
