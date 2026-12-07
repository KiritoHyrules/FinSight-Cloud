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
4. ~~Reconciliación X0~~ — **cumplida**: cuatro `publication_id` con `run_id`, `operation_id` y evidencia por fila en §8 de `O2_aceptacion_I2.md`.
5. **Aceptación del dashboard** — I3.
6. **Monitoreo integrado** — I2 (incorporación) e I3 (demostración).

## 4. Qué no se va a declarar

- F3-M2 completo: el criterio congelado pasó, pero la acreditación integral y el tablero no.
- F4/F5/F9 sobre modelos reales: documentados sobre las publicaciones reales; falta la verificación de F5 visible y la aceptación del tablero, que son de I3.
- X0: cerrado por la reconciliación integrada.
- F2 aprobada: no se ejecutó completa y no se acredita por conteo de filas.
- El modelo M1 como operativo: perdió contra persistencia y así quedó registrado.

## 5. PR #10 — cerrado por sustitución

`feat/M2-ordinal-input` se cerró sin fusionar: sus cuatro archivos exclusivos quedaron reemplazados por los entregables congelados de `88cbee7` y su historial sigue consultable. La evaluación reservada entró por su propio PR (`cc6b966`).


## 6. Auditoría: rúbrica ↔ pruebas obligatorias ↔ evidencia integrada

Estado a `6bb8b6c`, sin contar lo que está en PRs abiertos.

| Prueba | Qué exige | Evidencia integrada hoy | Falta | Dueño |
|---|---|---|---|---|
| F1 | Continuidad BI, dos KPI con cálculo independiente y misma población | O1, oráculo C2, tablero y conciliación a 2.93e-9 con desglose mensual (`182579b`) | — | I3 |
| F2 | Dos instantáneas sobre una corrección real | Caso testigo ejecutado y documentado en §2.10 | Protocolo genérico no ligado ni corrido | I1 |
| F3 | Modelo frente a referencia, métricas, cobertura, segmentos | M1 en B3 (12 filas) y M2 en B3 (4 filas), con evaluaciones reservadas | Nada de cálculo; falta consolidar el capítulo 3 conjunto | I1 |
| F4 | Reenvío idempotente | `IDEMPOTENT_NOOP` documentado sobre publicaciones reales | — | I2 |
| F5 | Restauración y corte BI conservado | Restauración gobernada y de dos versiones (sintética), «Predicción no disponible» y aceptación visual del 2026-12-07 (11→10→11, seis KPI de C2 invariantes) | — | I3 |
| F6 | Dos perfiles, filtros antes de agregar | Dos sesiones reales U+V y U; V excluido en pantalla, detalle y exportación (`182579b`) | — | I3 |
| F7 | Monitoreo y alerta | A1 definido y alerta mostrada en el tablero (1500 vs 1440 min, acción y responsable) | Guardas de A1 aún parciales por `payload_hash` sin recomposición acreditada | I2 e I3 |
| F8 | Decisión humana reproducible | Dos decisiones en C1 y C2 con KPI y modelo, CSV coincidente y trazabilidad numérica en el informe 5 | Exploración agregado→detalle, que es de U2 | I3 |
| F9 | Trazabilidad en cuatro etapas | Documentada sobre publicaciones reales | — | I2 |

Correspondencia con los 20 indicadores: `C1.1` depende de B1 (PR #24); `C1.2` y `C1.3` de U2 (PR #9); `C2.3` sigue sin evidencia por F2; `C3.1`–`C3.4` con evidencia; `C3.5` de B6; `C4.1` y `C4.2` parciales; `C4.3` sin F6; `C4.4` parcial; `C5.1` y `C5.2` sin tablero; `C5.3` parcial; `C5.4` de la defensa.

**Inconsistencias detectadas**, para resolver antes de exportar:

1. ~~Dos definiciones de A1~~ — resuelto: `docs/monitoreo/A1_definicion.md` es el contrato canónico y la de I2 es evidencia de implementación, con las brechas registradas como parciales.
2. `B5` consolidado sigue vacío y tiene aportes de los tres; lo consolida I3.
3. `C5.3` dice «parcial» aunque el repositorio y las evidencias ya están integrados; se revisa al cierre.
4. La portada sigue sin datos de los integrantes.

## 7. Sustentación — 10 minutos, tres integrantes

| Min | Quién | Contenido | Cómo se muestra |
|---|---|---|---|
| 0:00–3:30 | I1 | Problema y decisión; D1/F2 con lo ejecutado y lo no acreditado; M1: el modelo **pierde** contra persistencia y así se reporta; M2: congelamiento, evaluación reservada única y `config_hash` recomputable | Lámina con B3 y una frase de límite por modelo |
| 3:30–6:30 | I2 | Publicación real M1+M2, idempotencia, coexistencia por tarea, manifiesto gobernado, F4/F5/F9 y monitoreo | Lámina del manifiesto y la reconciliación de X0 |
| 6:30–10:00 | I3 | Tablero, F1/F6/F8, F5 visible y alerta F7; decisión reproducible y límites | Demostración en vivo con dos perfiles y exportación |

Regla de honestidad para la defensa: lo que no tenga evidencia integrada se dice «parcial» y se nombra qué falta. No se presentan PASS anticipados ni se lee un `published_at` como datos recientes.

## 8. Verificación final de acceso y reproducibilidad

1. `git status` limpio y `main` en el SHA del cierre.
2. `python -m unittest discover -s tests` → 89 OK; `python tests/check_sql_procedures.py` → 4 cuerpos compilan.
3. Artefactos: `python models/m2/frozen_config.py` reproduce `bbd2d792…`; SHA-256 del JSON con normalización LF `a2d5ac86…`; `M1_FREEZE` conserva `3d53685a…`.
4. Informe y evidencias: abrir el enlace con una identidad autorizada **distinta del propietario** y confirmar vigencia al 14/12.
5. Tablero: dos selecciones reproducibles, mismos filtros, exportación comparable contra B3.
6. Sanidad: sin credenciales, account locators, identificadores completos ni nombres personales.
7. Cierre: PDF exportado y enlace probado; registrar quién verificó y cuándo.

## 9. Portada — qué falta

Faltan solo datos que no se inventan: nombres completos y códigos UNI de los tres integrantes, sección y docente, título definitivo del informe, fecha oficial (14/12/2026) y los enlaces finales de repositorio, informe y demostración. La plataforma y los servicios ya están definidos: Snowflake, Streamlit in Snowflake y GitHub; el dataset es `jcrb22/data-banco-bbva` v1 bajo ODbL 1.0 y requiere atribución.

## 10. F2 con precisión

- **Ejecutado**: inventario de solo lectura sobre las vistas PIT autorizadas; un único instante de predicción acreditado; sin `mature_at`; caso testigo en el que el corte anterior excluye la corrección tardía y el posterior la recupera.
- **No ejecutado**: `d1_preflight.sql` con sus cinco adaptadores no está ligado a objetos autorizados ni se corrió en Snowflake. Sus resultados no son evidencia.
- **Estado**: F2 `PARTIAL`. No se aprueba por conteo de filas y no se declara disponibilidad histórica.

## 11. Limitaciones declaradas al cierre de I2

- **Zona de `published_at`.** El procedimiento asigna `CURRENT_TIMESTAMP()` a una columna `TIMESTAMP_NTZ` sin fijar la zona de sesión. Normalizar el instante de comparación no acredita que el valor **almacenado** esté en UTC; la evidencia histórica no alcanza para determinarlo y el tablero lo muestra como «zona sin consignar». Afecta a la métrica de frescura y queda declarado, no corregido.
- **`payload_hash`**: la recomposición canónica no se ejecutó. La guarda es parcial.
- **Matrices B1, B4 y B7**: consolidadas e integradas (`246f051`). La fila de monitoreo A1 en B7 queda `PARTIAL` por la zona de `published_at` y la recomposición de `payload_hash`.
- **F2**: parcial, con el caso testigo ejecutado y el protocolo genérico no acreditado.
- **M1 no supera la persistencia** y **M2 es experimental y descriptivo**; no hay equivalencia poblacional acreditada entre los KPI descriptivos y las salidas ordinales.
