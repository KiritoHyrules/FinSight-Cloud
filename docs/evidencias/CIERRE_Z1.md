# Cierre E1 / preparación Z1

Estado del informe, matrices, rúbrica y trazabilidad con lo **ya integrado en `main`**, y los campos que esperan ejecuciones de otros. Nada de esto declara aprobado lo pendiente.

## 1. Qué está listo para el informe

| Sección | Estado | Fuente |
|---|---|---|
| 00 portada | pendiente de datos de los integrantes | no se inventan nombres ni códigos |
| 01 continuidad y decisión | base cargada; F1 en revisión de I2 | `docs/informe/01_continuidad_y_decision.md` |
| 02 preparación temporal | ejecutada y con límites declarados; F2 `PARTIAL` | D1 integrado (`7accac1`) |
| 03 comparación M1 | completa: VALIDATION y TEST, cobertura, segmentos, dos errores | `86a4d74` |
| 03 comparación M2 | calibración y validación reales; evaluación reservada pendiente | `88cbee7` |
| 04 publicación y tablero | pipeline base y coexistencia integrados; tablero pendiente | `ab42519`, `02ad51a` |
| 05 resultados y limitaciones | consolidado | este documento lo extiende |
| Matrices B2, B3 (M1) | completas | `docs/matrices/` |
| Rúbrica de 20 indicadores | actualizada; `CON EVIDENCIA PARCIAL` donde corresponde | `docs/matrices/rubrica_20.csv` |

## 2. Dónde entra cada resultado pendiente (sin rehacer estructura)

| Resultado que falta | Sección que lo recibe | Campo exacto |
|---|---|---|
| Evaluación reservada de M2 | 03 comparación M2, y B3 con fila de contribución de I3 | `n_test`, separación COMPOSITE vs SIGN_REFERENCE, cuotas por segmento, cobertura |
| Canonicalización del `config_hash` de M2 | 03 M2 y B5 | regla publicada + hash recomputado; hoy el hash es identificador, no prueba |
| Manifiesto del pipeline real | 04 publicación, B4 y B7 | `publication_id`, tarea, corte, versión, huellas, población esperada y filas observadas |
| Reconciliación X0 | B5 y B7 | qué `publication_id` corresponde a qué ejecución, con evidencia |
| Aceptación del tablero | 04 tablero y B5/B6 | dos perfiles, exportación, selección reproducible |
| Monitoreo integrado | `docs/monitoreo/A1_definicion.md` y B5 | alerta de cobertura demostrada; sin deriva de desempeño sin etiquetas maduras |

## 3. Pendientes efectivos y su dueño

1. **Canonicalización del `config_hash` de M2** — I3. Solicitud abierta en PR #11.
2. **Evaluación reservada de M2** — I3, una sola vez, con el artefacto congelado.
3. **Manifiesto del pipeline real** — I2.
4. **Reconciliación X0** — I2 e I3, cada uno con su evidencia.
5. **Aceptación del dashboard** — I3.
6. **Monitoreo integrado** — I2 (incorporación) e I3 (demostración).

## 4. Qué no se va a declarar

- F3-M2 completo ni elección final de M2: falta la prueba reservada.
- F4/F5/F9 sobre modelos reales: falta el manifiesto y la publicación real.
- X0 cerrado: falta la reconciliación de publicaciones.
- F2 aprobada: no se ejecutó completa y no se acredita por conteo de filas.
- El modelo M1 como operativo: perdió contra persistencia y así quedó registrado.

## 5. Estado del PR #10 antes de proponer su cierre

`feat/M2-ordinal-input` conserva **cuatro archivos exclusivos** respecto de `main`:

- `models/m2/REAL_RESULTS.md` — narrativa de los resultados reales; su contenido ya está en el artefacto congelado y en `03_comparacion_m2.md`.
- `models/m2/features_ordinal.sql`, `fit_segmentacion.sql`, `validacion_segmentacion.sql` — versiones de trabajo **previas** al congelamiento, con hashes distintos de `frozen_fit_v1.sql` y `frozen_validate_v1.sql`.

No se pierde evidencia congelada si se cierra, porque la evidencia está en `88cbee7`. Pero **no se cierra sin preservar esos cuatro archivos** o sin que I3 los integre: son trabajo suyo y su eliminación no la decide I1. Propuesta: que I3 rebase el PR #10 y lo integre, o que autorice un PR de preservación con los cuatro archivos.
