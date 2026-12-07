# A1 y F7 en Snowflake

Ejecutar con la conexión individual, `R_AUDITOR`, roles secundarios desactivados
y `WH_PC4`. Fijar el contexto en `EXAMEN_G9.DEV_I3`, la zona horaria en UTC y
la etiqueta de consulta `FIN-X0-A1-F7-I3`. Usar una sesión nueva para F7.

1. Ejecutar `a1_monitor_readonly.sql`. La frescura mide los minutos transcurridos
   desde `GENERATED_AT` de la única publicación vigente de CONTROL. La cobertura
   divide las ventanas válidas por las entidades esperadas de la cohorte 7.
   La deriva es la mayor diferencia absoluta entre las proporciones por segmento
   y sus referencias congeladas. Las dos últimas métricas usan la ventana 9–11
   de VALIDATION de `m2-savings-ordinal-v1`.
2. Ejecutar `a3_freshness_control.sql`. Usa dos instantes sintéticos con edades
   de 0 y 1500 minutos y registra las infracciones en
   `EXAMEN_G9.DEV_I3.A2_MONITOR_ALERTS`. El caso espera cero alertas normales y
   una alerta de frescura con umbral de 1440 minutos, acción y responsable.
   La verificación vuelve a leer CONTROL y compara su huella con la obtenida
   antes de insertar la alerta.
3. Usar el historial de consultas de Snowflake, filtrado por la etiqueta de
   consulta y la hora de B5, para localizar cada intento y sus QID. El resultado
   de verificación devuelve el `run_id` y el QID de la inserción. Ambos quedan
   en el entorno autorizado.

| Condición de alerta | Acción | Responsable |
|---|---|---|
| Frescura > 1440 minutos | Verificar generación y revisar la publicación vigente antes de consumirla | I2 |
| Cobertura < 95% | Revisar disponibilidad de las ventanas y el denominador del manifiesto | I1 |
| Deriva > 10 pp frente a LOW 0.3492, MID 0.3196, HIGH 0.3312 | Revisar tamaños y composición por segmento frente al artefacto congelado | I3 con I1 |

A1 verifica la distribución de VALIDATION frente a su referencia congelada.
F7 comprueba el registro de alertas mediante un caso controlado ejecutado
manualmente. La conexión recurrente de A2 al flujo corresponde a I2.

## Ejecución del 7 de diciembre de 2026

- A1, 14:34:55 UTC. Una fila CONTROL coincidió con la publicación comunicada
  por I2. La antigüedad fue 822 minutos, la cobertura fue 95.581810%
  (84.220 de 88.113 entidades) y la deriva máxima fue 0.002800 pp.
  Estado `OK` en las tres métricas.
- F7, 14:40:44 UTC. El tercer intento produjo una alerta de frescura
  (1500 minutos frente al umbral de 1440) y cero en el caso normal.
  La alerta persistida contiene la acción operativa y a I2 como responsable.
  Se observó una fila CONTROL con la misma huella antes y después.
- I3 dejó las tres ejecuciones de F7 en su contribución de B5. El `PASS` de Snowflake cumple el
  criterio F7 del PDF oficial (p. 7): el caso controlado superó el umbral y
  produjo una alerta verificable con acción y responsable. La p. 6 también
  pide registrar las métricas y sus umbrales, documentados arriba para A1.
  Quedan pendientes la revisión cruzada y la integración de la rama
  `feat/i3-dashboard-evidence`.

## Coexistencia de publicaciones reales

Para verificar las publicaciones reales, I2 entrega el manifiesto O2 con los dos `publication_id` y los conteos esperados. Configurar `M1_PUBLICATION_ID`, `M2_PUBLICATION_ID` y `M1_EXPECTED_ROWS` en la misma sesión con `R_AUDITOR`. Ejecutar `real_ordinal_publications_readonly.sql`. El resultado debe mostrar ambas publicaciones, los conteos esperados, cero filas inválidas y cero claves duplicadas o incompletas. Los timestamps devueltos permiten revisar la frescura de cada publicación.

El PR #13 habilita un puntero por tarea. La consulta lee ambas publicaciones vigentes por sus identificadores en `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL`.

Para M2, el corte acordado para esta verificación es V1 VALIDATION, cohorte 7, ventana de meses 9–11 y ancla en el mes 11. Se esperan 84 220 entidades elegibles, una asignación por entidad, con el artefacto `m2-savings-segmentation-v1`, el dataset `m1-liab-v1` y el corte `m2-savings-ordinal-v1`. La cohorte 9 de V2 queda reservada a su evaluación.

La coexistencia y el cotejo del manifiesto están acreditados en [el resumen de I3](../../evidence/O2_consumo_ordinal_i3.md). Este SQL parametrizado queda como auxiliar de reproducción.
