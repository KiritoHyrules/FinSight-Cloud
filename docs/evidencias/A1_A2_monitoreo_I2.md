# A1/A2 · monitoreo y alerta — contribución de I2

Evidencia de la contribución de `I2` a `A1` (umbral, definido por `I1`) y `A2` (conexión
de métrica y alerta al flujo). Identidades funcionales `I1`, `I2`, `I3`; sin nombres
personales. Entorno de publicación: `EXAMEN_G9.DEV_I2` sobre `WH_PC4`. QID completos en
`.private/o2/RESUMEN_QIDS.md`; aquí se citan con prefijo de ocho caracteres.

## Contrato de umbrales

| Señal | Umbral | Acción esperada |
|---|---|---|
| Frescura de la publicación vigente | antigüedad > **1440 min** (24 h) | alerta de publicación obsoleta |
| Cobertura de entidades elegibles | cobertura < **95 %** | alerta de cobertura insuficiente |
| Deriva de desempeño por segmento | MAE del segmento **> 10 pp** sobre su referencia | alerta de deriva de modelo |

Referencias de segmento acordadas para la comparación: **LOW `0.3492`**, **MID `0.3196`**,
**HIGH `0.3312`**. El umbral de deriva se interpreta como 10 puntos porcentuales
(`0.10`) por encima del valor de referencia del segmento.

## Punto de conexión en el flujo de publicación

- `I2` expone la frescura (`generated_at`/`published_at`), la cobertura y las métricas por
  segmento en la publicación vigente (vista y metadatos de publicación).
- La alerta aislada vive en **`DEV_I3.A2_MONITOR_ALERTS`**, propiedad de `I3`.
  `I2` **no** crea ni escribe esa tabla, y **no** escribe filas de alerta en `DEV_I2`.
- El disparo controlado del umbral (`A3`) y la verificación visual de la alerta son de
  `I3`; `I1` mantiene la definición de `A1`.

## Estado y límites

- **Estado:** `PARTIAL`. El contrato de métrica, los umbrales y el aislamiento del sumidero
  quedan registrados por `I2`; la ejecución remota de la alerta en
  `DEV_I3.A2_MONITOR_ALERTS` no se ejecutó aquí para respetar la restricción de no tocar
  `DEV_I3`. No se declara `F7` como cerrado.
- **Aislamiento verificado en la corrida O2:** `V_O2_PUBLISHED_OPERATIVE` en 0 filas y
  `V_O2_PUBLISHED_CONTROL` con únicamente `X0`; 2 punteros experimentales
  `GOVERNED_EMPTY`; verificación final `PASS` · QID `01c8e9d4…`.
- **Pendiente de coordinación:** `I3` ejecuta el caso controlado en
  `DEV_I3.A2_MONITOR_ALERTS` y registra observado/esperado e ID en `B5`; `I1` consolida la
  definición y la evidencia en `B5`/`B7`.

## Referencias

- Definición de monitoreo de `I1` (A1): `docs/monitoreo/A1_definicion.md` (PR #3).
- Valores de referencia por segmento: `docs/matrices/B3_comparacion_modelos.csv`
  (consolidado por `I1`, con aporte de `I3` para M2).
- Evidencia de publicación y aislamiento: `docs/evidencias/O2_aceptacion_I2.md`.
