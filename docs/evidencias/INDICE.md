# Índice de evidencias, matrices e informe — E1

Consolida el estado real de la entrega. Distingue lo verificado de lo pendiente, y lo público de lo privado.

## 1. Dónde vive cada evidencia

| Tipo | Dónde | Qué se publica |
|---|---|---|
| Identificadores completos (`run_id`, QID) | zona privada autorizada (`%LOCALAPPDATA%\FinSight-I1\...`) | prefijo de ocho caracteres en informe y matrices |
| Informes crudos de holdout y reportes | tablas de evidencia en `DEV_I1`, lectura solo I1 | resumen agregado y decisión |
| Artefacto congelado y snapshot | `M1_ARTIFACTS`, `M1_FREEZE` | `config_hash`, `model_version`, provenance |
| Pruebas | `tests/` en el repositorio | comando y resultado (`python -m unittest discover -s tests`) |
| Evidencia cloud | registros de ejecución y matrices | etapa, corte y resultado |

Regla aplicada: el repositorio público no lleva credenciales, account locators, identificadores completos ni datos de entidad.

## 2. Evidencias verificadas

| Evidencia | Resultado | Dónde |
|---|---|---|
| Manifiesto y contenido de staging | 8 876 560 filas; 790 580 entidades; 0 nulos; 286 679 ceros; suma 27 878 375.5445; coincide con el manifiesto | `docs/matrices/B2_disponibilidad_temporal.csv`, informe §2 |
| Gate de calidad M1 | gate-2, 0 fallas | `DEVI1.M1_GATE_PASSES`; registro de ejecución cloud |
| Congelación del artefacto | `config_hash 3d53685a…`, provenance `VERIFIED_AT_FREEZE_ONLY` | `M1_FREEZE`; registro de ejecución cloud |
| Evaluación reservada M1 | n=88 047, cobertura 0.992582, modelo 0.335440 vs persistencia 0.311903 | B3; informe §3 |
| Interfaz M2 desplegada | 4 columnas, `SECURE`, seis cohortes, unicidad y alcance en cero | `sql/m2/20_verify_savings_interface.sql`; PR #8 |
| Pruebas del repositorio | 72 OK; 4 cuerpos de procedimiento compilan | `tests/`, `tests/check_sql_procedures.py` |

## 3. Matrices: estado y responsable

| Matriz | Responsable de consolidar | Estado |
|---|---|---|
| B1 continuidad | I2 | aportes de I1 e I2; consolidación pendiente |
| B2 disponibilidad temporal | I1 | consolidada con la limitación temporal declarada |
| B3 comparación | I1 | M1 consolidado (12 filas); falta la parte de M2 |
| B4 publicación | I2 | pendiente |
| B5 aceptación | I3 | consolidado vacío; hay aportes de los tres |
| B6 decisión | I3 | pendiente |
| B7 trazabilidad cloud | I2 | pendiente |
| Rúbrica de 20 indicadores | I1 | actualizada; marca solo lo que tiene evidencia |
| Registro de informe | I1 | aporte cargado; falta consolidar el resto |
| Registro de ejecución cloud | I2 | aporte de I1 cargado; falta consolidar el resto |

Nadie edita el consolidado de otro. Cada aporte va en `docs/matrices/contribuciones/<integrante>/`.

## 4. Estructura del informe final

| Sección | Contenido | Estado |
|---|---|---|
| 00 portada | equipo, nombres, códigos UNI, sección, caso, plataforma, servicios | pendiente de datos de los integrantes; no se inventan |
| 01 continuidad y decisión | cadena de decisiones, corrección histórica, F1 | base cargada; F1 en revisión |
| 02 preparación temporal | fuente, licencia, grano, cohortes, límites | ejecutada; F2 parcial y declarada |
| 03 comparación | M1 y M2, referencia, métricas, cobertura, errores | M1 completo; M2 pendiente del ajuste |
| 04 publicación y tablero | pipeline, punteros, permisos, tablero | en revisión (PR #5, PR #9, PR #10) |
| 05 resultados y limitaciones | resultados, límites, evidencia faltante, próximos pasos | consolidado |
| Anexos | checklist A, registros B del anexo, rúbrica | parcial |

## 5. Qué falta y de quién depende

1. Congelamiento de M2 por I3 (`config_hash`, identidad del artefacto, parámetros, referencia y criterio antes de TEST).
2. Autorización explícita de I2 para desplegar la interfaz **V2** y su cómputo `S/0`. La de evaluación de I3 no la sustituye.
3. Revisión cruzada de M1 — I2 e I3.
4. Nombres físicos de la ruta ordinal y nulabilidad de `prediction_at` — I2.
5. Cierre de las brechas de PR #5 (multi-entidad, ruta ordinal) — I2.
6. Comprobación efectiva de acceso de `R_AUDITOR` desde la identidad de I3.
7. Portada con datos de los integrantes — los tres.

## 5.1 Resultados de M2 reportados, no verificados

I2 comunicó que I3 completó X0 y la calibración/validación real de M2 sobre `m2-savings-ordinal-v1`: cohorte 7, COMPOSITE 0.286669, referencia 0.088372, distribución 34.9 % / 32.0 % / 33.1 %, cobertura 95.6 %, `period_9` no consultado. **No los verifico ni los transcribo a B3**: van como fila de contribución de I3, con su evidencia y su criterio congelado. Lo único que registro acá es que fueron reportados y que la evaluación final reservada todavía no se ejecutó.

## 6. Cómo se verifica

```
python -m unittest discover -s tests
python tests/check_sql_procedures.py
```

Para la parte cloud, cada fila de `docs/matrices/contribuciones/I1/registro_ejecucion_cloud.csv` referencia la etapa y el corte; el identificador completo de cada ejecución está en la zona privada.
