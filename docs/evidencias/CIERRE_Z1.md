# Cierre E1 / preparación Z1

Estado del informe, matrices, rúbrica y trazabilidad con lo **ya integrado en `main`**, y los campos que esperan ejecuciones de otros. Nada de esto declara aprobado lo pendiente.

## 1. Qué está listo para el informe

| Sección | Estado | Fuente |
|---|---|---|
| 00 portada | pendiente de datos de los integrantes | no se inventan nombres ni códigos |
| 01 continuidad y decisión | base cargada; F1 en revisión de I2 | `docs/informe/01_continuidad_y_decision.md` |
| 02 preparación temporal | ejecutada y con límites declarados; F2 `PARTIAL` | D1 integrado (`7accac1`) |
| 03 comparación M1 | completa: VALIDATION y TEST, cobertura, segmentos, dos errores | `86a4d74` |
| 03 comparación M2 | completa: ajuste, validación y evaluación reservada única, con `config_hash` recomputable | `cc6b966` |
| 04 publicación y tablero | pipeline base y coexistencia integrados; tablero pendiente | `ab42519`, `02ad51a` |
| 05 resultados y limitaciones | consolidado | este documento lo extiende |
| Matrices B2, B3 (M1) | completas | `docs/matrices/` |
| Rúbrica de 20 indicadores | actualizada; `CON EVIDENCIA PARCIAL` donde corresponde | `docs/matrices/rubrica_20.csv` |

## 2. Dónde entra cada resultado pendiente (sin rehacer estructura)

| Resultado que falta | Sección que lo recibe | Campo exacto |
|---|---|---|
| Reconciliación X0 | B5 y B7 | qué `publication_id` corresponde a qué ejecución, con evidencia |
| Aceptación del tablero | 04 tablero y B5/B6 | dos perfiles, exportación, selección reproducible |
| Monitoreo integrado | `docs/monitoreo/A1_definicion.md` y B5 | alerta de cobertura demostrada; sin deriva de desempeño sin etiquetas maduras |

## 3. Pendientes efectivos y su dueño

1. ~~Canonicalización del `config_hash` de M2~~ — **cumplido**: `frozen_config.py` reproduce `bbd2d792…` y el artefacto verifica por SHA-256 con normalización LF.
2. ~~Evaluación reservada de M2~~ — **cumplido**: una sola ejecución, 86 420 de 89 361 elegibles (96.708855 %), 0.285327 frente a 0.086912, tres segmentos sobre el 5 %. M2 sigue `EXPERIMENTAL`.
3. ~~Manifiesto del pipeline real~~ — **cumplido**: `docs/evidencias/MANIFIESTO_GOBERNADO_P2.md` con identidad, versiones, huellas, población, `run_id`, `publication_id` y conteos por etapa (`f5a6b90`).
4. **Reconciliación X0** — I2 e I3, cada uno con su evidencia.
5. **Aceptación del dashboard** — I3.
6. **Monitoreo integrado** — I2 (incorporación) e I3 (demostración).

## 4. Qué no se va a declarar

- F3-M2 completo: el criterio congelado pasó, pero la acreditación integral y el tablero no.
- F4/F5/F9 sobre modelos reales: documentados sobre las publicaciones reales; falta la verificación de F5 visible y la aceptación del tablero, que son de I3.
- X0 cerrado: falta la reconciliación de publicaciones.
- F2 aprobada: no se ejecutó completa y no se acredita por conteo de filas.
- El modelo M1 como operativo: perdió contra persistencia y así quedó registrado.

## 5. Estado del PR #10 antes de proponer su cierre

`feat/M2-ordinal-input` conserva **cuatro archivos exclusivos** respecto de `main`:

- `models/m2/REAL_RESULTS.md` — narrativa de los resultados reales; su contenido ya está en el artefacto congelado y en `03_comparacion_m2.md`.
- `models/m2/features_ordinal.sql`, `fit_segmentacion.sql`, `validacion_segmentacion.sql` — versiones de trabajo **previas** al congelamiento, con hashes distintos de `frozen_fit_v1.sql` y `frozen_validate_v1.sql`.

No se pierde evidencia congelada si se cierra, porque la evidencia está en `88cbee7`. Pero **no se cierra sin preservar esos cuatro archivos** o sin que I3 los integre: son trabajo suyo y su eliminación no la decide I1. Propuesta: que I3 rebase el PR #10 y lo integre, o que autorice un PR de preservación con los cuatro archivos.
