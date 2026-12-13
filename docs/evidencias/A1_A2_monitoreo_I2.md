# A1/A2 · monitoreo y alerta — contribución de I2

Evidencia de la contribución de `I2` a `A1` (umbral, definido por `I1`) y `A2` (conexión
de métrica y alerta al flujo). Identidades funcionales `I1`, `I2`, `I3`; sin nombres
personales. Entorno de publicación: `EXAMEN_G9.DEV_I2` sobre `WH_PC4`. QID completos en
`.private/o2/RESUMEN_QIDS.md`; aquí se citan con prefijo de ocho caracteres.

## Contrato de umbrales

`A1` monitorea exclusivamente tres señales del flujo de publicación: **frescura**,
**cobertura** y **deriva de distribución de segmentos**. No monitorea desempeño predictivo
ni error: no hay etiquetas maduras acreditadas fuera de la ventana reservada, así que un
`MAE` u otra métrica de error no forma parte de `A1`.

| Señal | Umbral | Acción esperada |
|---|---|---|
| Frescura de la publicación vigente | antigüedad > **1440 min** (24 h) | alerta de publicación obsoleta; responsable `I2` |
| Cobertura de entidades elegibles | cobertura < **95 %** | alerta de cobertura insuficiente; responsable `I2` |
| Deriva de distribución de segmentos | participación de un segmento **> 10 pp** respecto de su referencia | alerta de deriva de distribución; responsable `I2` |

Referencias de **participación de segmento** acordadas para la comparación: **LOW `0.3492`**,
**MID `0.3196`**, **HIGH `0.3312`**. Estos números son **participaciones de segmentos**
—la proporción (`share`) del total de filas de salida que cae en cada tramo de la
distribución—, **no** valores de `MAE` ni ninguna otra métrica de error. El umbral de
deriva se interpreta como 10 puntos porcentuales (`0.10`) de diferencia en la participación
de un segmento respecto de su referencia congelada.

### Frescura de publicación vs antigüedad real de los datos

No son la misma señal y no se sustituyen:

- **Frescura de publicación (`A1`):** tiempo transcurrido desde `published_at` de la
  publicación vigente en `EXAMEN_G9.DEV_I2` hasta `evaluated_at`. Es la señal que `A1`
  evalúa y la que dio **57 min ≤ 1440 min** en la corrida real.
- **Antigüedad real de los datos de origen: `no disponible`.** Bajo el corte ordinal
  (`axis_version='ordinal-cohort-month/v1'`, `prediction_cohort=7`,
  `prediction_month=11`, `prediction_at=NULL`), el contrato ordinal abstrae las fechas
  calendario reales y no permite calcular la antigüedad calendárica del dato crudo. Por
  tanto, `A1` acredita frescura de la **publicación**, no frescura del **dato de origen**;
  un `published_at` nuevo no demuestra que la fuente sea reciente.

## Punto de conexión en el flujo de publicación

- `I2` expone la frescura (`generated_at`/`published_at`), la cobertura y las métricas por
  segmento en la publicación vigente (vista y metadatos de publicación).
- La alerta aislada vive en **`DEV_I3.A2_MONITOR_ALERTS`**, propiedad de `I3`.
  `I2` **no** crea ni escribe esa tabla, y **no** escribe filas de alerta en `DEV_I2`.
- El disparo controlado del umbral (`A3`) y la verificación visual de la alerta son de
  `I3`; `I1` mantiene la definición de `A1`.

## Verificación real de A1 (2026-12-07, solo lectura)

Una única consulta de solo lectura sobre
`EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` y
`EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT`, con la identidad individual de I2 (`R_DEV_I2`) /
`WH_PC4` y un `SELECT` de contexto de identidad. Sin escritura, sin `V2`, sin `period_9`,
sin `DEV_I1`/`DEV_I3`/PC3/PC4. La sesión se cerró al terminar para que `WH_PC4` se suspenda
por `auto_suspend=60`.

- QID de la consulta de métricas: `01c8ea51…` (completo en el registro privado).
- Publicación vigente: M1 (86 516 filas) y M2 V1 (84 220 filas) bajo
  `EXPERIMENTAL_ORDINAL` (`axis_version='ordinal-cohort-month/v1'`, cohorte 7, mes 11),
  `published_at=2026-12-07 08:24:38.466` (`TIMESTAMP_NTZ`), total 170 736 filas y 2 tareas.

### Normalización temporal explícita

Todos los cálculos de frescura de `A1`/`A2` normalizan tanto `published_at` como
`evaluated_at` a **`TIMESTAMP_NTZ` en UTC** (sin offset de zona horaria) antes de evaluar
`DATEDIFF('minute', published_at, evaluated_at)`: `2026-12-07 08:24:38.466000` →
`2026-12-07 09:21:38.466000` = **57 min**. La normalización evita distorsiones entre la
zona de sesión de Snowflake (`-08:00`), la hora local (`-05:00`) y UTC, y separa
estrictamente este reloj operativo de auditoría del eje ordinal (`cohort`, `month`), que no
representa instantes calendáricos.

| Señal | Umbral | Observado | Estado |
|---|---|---|---|
| Frescura de publicación M1 | antigüedad > 1440 min | **57 min** al momento de la consulta (`published_at` vs `evaluated_at` en UTC) | sin alerta |
| Frescura de publicación M2 | antigüedad > 1440 min | **57 min** | sin alerta |
| Antigüedad real del dato de origen | — | **no disponible** bajo el corte ordinal | no evaluable |
| Cobertura M1 (publicado / elegible M1) | < 95 % | **86 516 / 86 516 = 100.0000 %** | sin alerta |
| Cobertura M2 (publicado / elegible expected) | < 95 % | **84 220 / 88 113 = 95.5818 %** | sin alerta; margen estrecho |
| Publicación M2 sobre publicadas | < 95 % | **84 220 / 84 220 = 100.0000 %** (0 duplicados de entidad) | sin alerta |
| Deriva `INDEX_LOW` | > 10 pp vs 0.3492 | 0.349181; delta −0.000019 (**0.0019 pp**); \|delta\| < 0.0001 | sin alerta |
| Deriva `INDEX_MID` | > 10 pp vs 0.3196 | 0.319592; delta −0.000008 (**0.0008 pp**); \|delta\| < 0.0001 | sin alerta |
| Deriva `INDEX_HIGH` | > 10 pp vs 0.3312 | 0.331228; delta +0.000028 (**0.0028 pp**); \|delta\| < 0.0001 | sin alerta |

Precisión de denominadores: el **88 113** es la población esperada de la cohorte 7 para
**M2** (`EXPECTED_COHORT_ENTITIES` de `V_M2_SAVINGS_METADATA_V1`). La cobertura de **M1**
se mide contra su propia población elegible (86 516), no contra el denominador de M2; por
eso M1 queda en 100 %. No se mide error predictivo: siguen sin existir etiquetas maduras
acreditadas fuera de la ventana reservada.

### Alcance de la comparación de deriva

La comparación de participaciones de segmento de `M2 V1` (`INDEX_LOW = 0.349181` vs
`0.3492`, `INDEX_MID = 0.319592` vs `0.3196`, `INDEX_HIGH = 0.331228` vs `0.3312`,
`|delta| <= 0.0028 pp`) evalúa la publicación real sobre **la misma cohorte congelada de
validación (`cohorte 7`, ventana `meses 9–11`)** frente a su propia referencia congelada.
Por tanto, acredita **reproducibilidad y ausencia de corrupción o sesgo de asignación en la
publicación**, pero **no constituye una medición de deriva poblacional inter-cohorte ni de
degradación temporal futura**: eso requerirá nuevas cohortes maduras y no se declara aquí.

### Revalidación 2026-12-12 (R4, solo lectura)

Contexto de la corrida: identidad individual de I2 con rol `R_DEV_I2`, warehouse `WH_PC4`, base `EXAMEN_G9`, esquema `DEV_I2`, Snowflake `10.44.101`; `SHOW PARAMETERS LIKE 'TIMEZONE' IN SESSION` devolvió `America/Los_Angeles`; `WH_PC4` estaba `SUSPENDED`, X-Small y `auto_suspend=60`. QID de contexto: `01c9091f…`.

**Payload hash.** La auditoría recompuso la huella de las dos publicaciones vigentes con la semántica real de candidato (`'CANDIDATE'`, `'EXPERIMENTAL'`) y validó la transición de estado por separado. Resultado: M1 `86 516` filas, M2 `84 220`, total `170 736`; `0` nulos, `0` mismatches, `0` estados inválidos, `2` publicaciones. La guarda de tareas confirmó M1/M2 presentes y totales no nulos. El control negativo aislado (mismo fixture con `result_num` 2.5 → 2.6) produjo dos huellas distintas y detectó el cambio. No se modificó ninguna fila real. QID: `01c9091f…`.

**T1 · guarda previa corregida.** El procedimiento por lote `O2_PUBLISH_PUBLICATION` ahora recompone la huella de cada candidato con `O2_CANONICAL_PAYLOAD_HASH_ORDINAL(..., 'CANDIDATE', 'EXPERIMENTAL')` antes de insertar la publicación o mover el puntero. Un hash nulo o discrepante produce `PUBLISH_BLOCKED` y `VALIDATION_BLOCKED` sin tocar la publicación ni el puntero. Se probó en un entorno aislado `O2_T1_*` dentro de `DEV_I2`: conjunto válido → `PUBLISHED` (2 filas, puntero nuevo, lock 6); hash discrepante y hash nulo → `VALIDATION_BLOCKED`, 0 filas publicadas, puntero sin cambios y auditoría `PUBLISH_BLOCKED`. Los objetos de prueba se eliminaron y las publicaciones reales M1/M2 permanecen intactas. El procedimiento se desplegó en `DEV_I2` (QID `01c90946…`, `01c90948…`, `01c9094c…`). Prueba local: `tests/test_publish_guard.py`.

**Reloj de publicación.** `published_at` almacenado: `2026-12-07 08:24:38.466` (`TIMESTAMP_NTZ`). La corrida real usó `SET P_PUB_AT = CURRENT_TIMESTAMP()` y el parámetro del procedimiento es `TIMESTAMP_NTZ`, por lo que la conversión descartó el offset con la zona de sesión. La zona contemporánea es Los Ángeles (UTC−8), coherente con el historial `-08:00` y con la línea base. Edad al `2026-12-13 04:48:47.648` UTC: **8 424 min** si el NTZ ya estuviera en UTC y **7 944 min** si es hora de pared de Los Ángeles (interpretación soportada). Ambas superan **1 440 min**: la publicación del 07/12 está vencida al 12/12 y A1 debe alertar. El valor histórico de 57 min fue una medición puntual del 2026-12-07 que asumió que el NTZ era UTC; no es el estado actual. No se actualizó `published_at`. QID: `01c90920…`.

**Cobertura y segmentos.** M1 publicado/elegible `86 516/86 516 = 100 %`; M2 publicado/cohorte esperada `84 220/88 113 = 95.5818 %`; M2 publicado/elegible con tres meses `84 220/84 220 = 100 %`; participaciones `INDEX_LOW 0.349181`, `INDEX_MID 0.319592`, `INDEX_HIGH 0.331228`, coincidentes con las referencias. No se usa el denominador de M2 para afirmar cobertura M1. QID: `01c90921…` y `01c90922…`.

**T2 · frescura real en el tablero (2026-12-13).** La consulta real devuelve `PUBLISHED_AT = 2026-12-07 08:24:38.466`, `AGE_MIN_PST = 7 991`, `AGE_MIN_UTC = 8 471` y `SESSION_TS = 2026-12-12 21:35:21.307 −08:00`; la zona de sesión es `America/Los_Angeles` (QID `01c9094f…`). Ambas lecturas superan el umbral de 1 440 min: la publicación está vencida. `app/finsight_dashboard.py` incorpora la consulta y la sección de frescura real, separada de la alerta controlada F7, y muestra la zona histórica soportada y la lectura alternativa. La app desplegada `EXAMEN_G9.DEV_I3.FINSIGHT_DASHBOARD` es propiedad de `R_AUDITOR`; `R_DEV_I2` solo tiene `USAGE` y no accede al stage, por lo que la verificación visual queda **BLOCKED** hasta que I3 despliegue el cambio. No se actualizó `published_at` ni se republicó.

## Guardas de integridad y de acceso indebido efectivo

Además de las tres señales monitoreadas, la corrida real se apoya en guardas verificadas
que no son métricas de desempeño.

### Guardas de integridad

- **Unicidad de la clave lógica ordinal:** `0` duplicados en `170 736` filas.
- **Nulos indebidos:** `0` (`entity_key`, `input_hash`, `payload_hash`, `operation_id` e
  identidad ordinal). Presencia no nula **no** acredita recomposición del hash.
- **Recomposición de `payload_hash`: verificada el 2026-12-12 para las publicaciones
  vigentes.** `170 736` filas, `0` mismatches, `0` nulos y control negativo que detecta un
  cambio de resultado (QID `01c9091f…`). La guarda **previa a la promoción** no está
  acreditada: el procedimiento copia la huella del candidato y la auditoría es posterior.
- **`prediction_at IS NULL` obligatorio** en `EXPERIMENTAL_ORDINAL`.
- **Conciliación exacta entrada–salida:** `86 516` filas en `M1` y `84 220` en `M2 V1`.
- **Inmutabilidad trazada:** `input_hash` y `config_hash` congelados por publicación.

### Guardas contra acceso indebido efectivo

- Lectura desde vistas **`SECURE`** en `EXAMEN_G9.DEV_I1`.
- Exposición gobernada únicamente por el **puntero activo** (`O2_CONTINUITY_POINTER`) en
  `V_O2_PUBLISHED_CONTROL` y `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL`.
- Aislamiento efectivo de `V_O2_PUBLISHED_OPERATIVE` (`0` filas y sin `GRANT SELECT` a
  `R_AUDITOR`).
- Denegación efectiva (`RBAC`) para `R_AUDITOR` sobre `V_O2_PUBLICATION_HISTORY`,
  `V_O2_CANDIDATO_CANONICO` y las tablas base de `DEV_I2`.
- `R_AUDITOR` **sí** conserva `SELECT` sobre `V_M2_SAVINGS_INPUT_V2` y su metadata: es el
  rol de la evaluación reservada. El rol excluido de `V2` y `period_9` es **`R_DEV_I2`**.

## A2/F7 · prueba controlada de antigüedad y payload para la demo con I3

- Condición normal: la publicación real tiene 57 min de antigüedad (`<= 1440`), por lo que
  **no** dispara alerta.
- Prueba controlada: `I3` ya verificó la alerta de **frescura > 1440 min** usando
  **1 500 min** y la dejó **persistida** en `DEV_I3.A2_MONITOR_ALERTS`. El estado
  persistido y su ID/QID los registra `I3` en `B5`; `I2` es el **responsable** de la
  acción. Es un caso controlado aislado, no una señal de la publicación real.
- Payload estructurado listo para consumir en `DEV_I3` / demo visual `A3`:

```json
{
  "signal": "freshness",
  "model_task": "M1|M2|X0",
  "run_id": "<run_id de la publicación evaluada>",
  "publication_id": "<uuid vigente>",
  "observed_value": "<minutos o porcentaje>",
  "threshold": "<=1440 min | >=95% | <=10 pp",
  "breached": true,
  "responsible": "I2",
  "action": "marcar obsoleta | bloquear promoción | reportar deriva",
  "evaluated_at": "<UTC>",
  "evidence_qid": "<prefijo de QID>"
}
```

`I2` entrega este contrato de campos; `I3` es quien escribe y demuestra la alerta en su
esquema. No se agregaron servicios ni tareas programadas.

## Primera falla y reintento

El primer intento de la consulta de métricas falló en compilación por usar `rows` como
nombre de CTE (palabra reservada de Snowflake): QID `01c8ea51…a93a`, sin lectura de datos.
Se renombró la CTE y el reintento devolvió las métricas de la tabla anterior (`01c8ea51…`).
El fallo queda registrado; no se reintentó ninguna publicación ni prueba F4/F5/F9.

## Estado y límites

- **A1:** `PASS` técnico en hash, reloj, cobertura y guarda previa. Hash `170 736/0`
  mismatches; cobertura M1 `100 %`, M2 `95.5818 %` (`84 220/88 113`) y `100 %` sobre
  elegibles; frescura actual `7 991 min` (> 1 440, breach bajo la zona de Los Ángeles);
  guarda previa probada en aislamiento y desplegada. La visualización del T2 en el tablero
  desplegado queda `BLOCKED` por permisos de la app (propiedad de `R_AUDITOR`).
- **Límites de interpretación:** la frescura acreditada es la de **publicación**; la
  antigüedad real del dato de origen queda **`no disponible`** bajo el corte ordinal. La
  deriva de segmentos se mide sobre la cohorte congelada 7, así que acredita
  reproducibilidad de la publicación, no deriva poblacional inter-cohorte ni degradación
  temporal futura.
- **A2:** `PARTIAL`/listo. Contrato de métrica, condición normal y payload quedan
  registrados por `I2`; la alerta controlada (1 500 min) ya está persistida por `I3` en
  `DEV_I3.A2_MONITOR_ALERTS`. `I2` no escribe en `DEV_I3`.
- **F7:** no se declara cerrado aquí; falta que `I3` registre el observado/esperado, el ID y
  la acción en `B5` como cierre de `A3`.
- **Aislamiento verificado en la corrida real:** `V_O2_PUBLISHED_OPERATIVE` en 0 filas;
  `V_O2_PUBLISHED_CONTROL` con únicamente `X0` (`14724a1a…`); M1 y M2 vigentes en
  `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` con 170 736 filas.
- **Sin consultas posteriores:** finalizada la consulta de A1 se cerró la conexión; no se
  enviaron consultas adicionales para no impedir la suspensión de `WH_PC4`.

## Referencias

- Definición de monitoreo de `I1` (A1): `docs/monitoreo/A1_definicion.md`.
- Valores de referencia por segmento: `docs/matrices/B3_comparacion_modelos.csv`
  (consolidado por `I1`, con aporte de `I3` para M2).
- Evidencia de publicación, aislamiento y reconciliación X0:
  `docs/evidencias/O2_aceptacion_I2.md`.
- Manifiesto gobernado de la corrida real: `docs/evidencias/MANIFIESTO_GOBERNADO_P2.md`.
