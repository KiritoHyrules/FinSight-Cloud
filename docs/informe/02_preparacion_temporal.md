# 2. Preparación temporal

**D1/F2 — diagnóstico estático; factibilidad temporal aún no demostrada.** La vista heredada aporta un ejemplo de reconstrucción para un solo instante, no tres ventanas evaluables. La evidencia de PC4 es un antecedente privado, no un resultado del examen.

## Hallazgos de la revisión local

| Observado en la revisión autorizada | Verificación que debe hacer D1 |
|---|---|
| La vista PIT V2 ancla el instante de predicción a la publicación de un corte. Resuelve los predictores en ese corte y el objetivo del período siguiente en otro. El registro heredado contiene controles de disponibilidad y fuga para ese caso. | Inventariar los instantes distintos, su cobertura y sus cortes accesibles. La fecha de negocio, la fecha de disponibilidad de la versión y la accesibilidad del corte son condiciones separadas. |
| Los predictores se agrupan por entidad y período, pero el objetivo se agrega y luego se une solo por entidad. | Resolver y comprobar la unicidad a grano entidad, período objetivo y horizonte; enlazar la versión elegible por instante. Comparar cardinalidad antes y después de la unión, incluidos objetivos sin coincidencia. No imputar objetivos faltantes. |
| El filtrado de valores no positivos cambia la población y la agregación puede representar como cero un predictor ausente. | Contar NULL, cero y negativo por separado; cuantificar exclusiones y acordar las que correspondan. Distinguir una ausencia de un cero observado. |
| La salida heredada mezcla columnas de predictores y objetivo en la misma vista. | Separar físicamente las etiquetas de la entrada de scoring. Auditar la lista de columnas de entrada; unir etiquetas únicamente en ajuste o evaluación cuando hayan madurado. |

## Primera comprobación autorizada

1. Identificar fuente, versión, grano, manifiesto o huella y cortes accesibles. Usar la fuente heredada solo en lectura; preservar el registro completo y sus identificadores en el espacio privado.
2. Registrar por campo en **B2**: unidad, fecha de negocio, disponibilidad de la versión, instante, corte y regla de inclusión. Excluir versiones posteriores al instante; si no se puede probar disponibilidad o accesibilidad, marcarla como no demostrada.
3. Para **F2**, comprobar dos instantáneas de la misma observación: la anterior conserva un predictor oportuno y excluye la corrección tardía; la posterior admite la corrección cuando ya está disponible y el corte es accesible. Anotar esperado y observado de cada una con evidencia remota.
4. Por instante y horizonte, contar observaciones elegibles y etiquetas maduras al corte de ajuste o evaluación correspondiente. Registrar también nulos, duplicados, cobertura, exclusiones y distribución del objetivo. Si faltan ventanas utilizables, informar el alcance parcial antes de ajustar.

| Ventana | Qué debe quedar probado antes de usarla | Estado |
|---|---|---|
| Entrenamiento | Solo información disponible en cada instante y etiquetas maduras al corte del ajuste. | Fechas y población no verificadas |
| Validación | Instantes posteriores al entrenamiento; etiquetas maduras al corte de validación; comparar modelo y referencia en la misma población. | Fechas y población no verificadas |
| Prueba reservada | Período posterior, sin ajustar transformaciones, modelo ni umbral con sus resultados. Registrar cobertura y métricas sobre etiquetas maduras. | Fechas y población no verificadas |

**Puerta a M1:** G1 ratificado, ventanas y madurez verificadas, protocolo congelado y prueba reservada separada. No seleccionar fechas ni entrenar con base en los conteos de PC4. Registrar el resultado de F2 y los límites de disponibilidad antes de declarar cerrada D1.
