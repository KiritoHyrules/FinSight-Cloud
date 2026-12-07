# A1 · Monitoreo mínimo del flujo de publicación

Sin infraestructura nueva: todo se calcula con consultas de solo lectura sobre objetos que ya existen en `DEV_I2` (`O2_PREDICTIVE_POINTER`, `O2_SCORING_PUBLISHED`, `O2_OPERATION_AUDIT`). No se crean tareas, alertas ni servicios.

## Métricas, umbral, responsable y acción

| Métrica | Cómo se mide | Umbral | Por qué ese umbral | Responsable | Acción ante incumplimiento |
|---|---|---|---|---|---|
| **Cobertura de la publicación** | filas publicadas vigentes ÷ población elegible declarada para esa tarea, corte y horizonte | ≥ 0,95 | La cobertura observada fue 0,992582 en la prueba reservada de M1 y 1,0 en validación; caer por debajo de 0,95 implica que la población elegible o el ACL cambiaron, no que el modelo empeoró | I2 (publicación) | Bloquear la promoción y conservar el puntero anterior; reportar la diferencia por corte |
| **Antigüedad del corte publicado** | horas entre `published_at` de la publicación vigente y el instante de consulta | ≤ 24 h | La cadencia del examen es diaria; pasadas 24 h la publicación no representa el corte que el tablero muestra | I3 (consumo) | Mostrar «Predicción no disponible por antigüedad» en la tarea afectada; el descriptivo sigue visible |
| **Integridad de la publicación** | filas cuyo `payload_hash` no coincide con el recómputo canónico, más claves lógicas duplicadas | = 0 | Es integridad, no estadística: una sola fila alterada o duplicada invalida el consumo | I1 (contrato) / I2 (ejecución) | Retirar la publicación del puntero y auditar; no se sirve una publicación con integridad rota |
| **Cumplimiento del tipo de resultado** | para `QUANTITATIVE`, filas con `result_num` nulo; para `CLASS`/`SEGMENT`, filas con `result_label` vacío | = 0 | El contrato G1 prohíbe ambos casos; un valor nulo se mostraría como cero o como etiqueta vacía | I1 | Bloquear la publicación; reportar el corte y la operación |
| **Sin resultados servidos a rol no autorizado** | intentos con resultado distinto de éxito en `O2_OPERATION_AUDIT` para el rol consumidor | = 0 | Un solo acceso indebido es un incidente de seguridad, no una tasa | I2 | Revocar, revisar el ACL y registrar el intento en la evidencia privada |

## Cómo se conecta con el examen

- **F7 (escenario y acción)**: la acción no es un texto aspiracional; cada métrica tiene un efecto observable en el tablero o en la publicación (bloquear, marcar no disponible, retirar).
- **A2 (registro y alerta)**: la incorporación al flujo es de I2; la demostración de la alerta, de I3. Esta definición no crea infraestructura: usa las tablas de publicación que ya existen y una consulta de verificación.
- **A1 no mide desempeño del modelo.** El modelo M1 quedó `EXPERIMENTAL_BASELINE_PREFERRED`; monitorear su MAE fuera de la ventana reservada requeriría etiquetas maduras que no están acreditadas. Se monitorea el flujo que publica, que es lo que el examen puede exigir con evidencia.
