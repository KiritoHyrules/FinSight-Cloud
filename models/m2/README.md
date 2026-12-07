# m2

I3 · M2/F3. Propuesta de segmentación descriptiva experimental del comportamiento de ahorro. Su uso es explorar perfiles por nivel, cambio y dispersión reciente. La clasificación de abandono requiere una etiqueta con madurez demostrable. La preparación queda pendiente de una interfaz autorizada y de acordar el protocolo con I1 e I2 antes del ajuste cloud.

## Entrada solicitada a I1 e I2

Reutilizar el ahorro cargado en DEV_I1 a través de una vista de solo lectura. Una fila por entidad, cohorte y mes relativo observado.

| Campo lógico | Uso |
| --- | --- |
| `entity_key` | Clave estable dentro de la cohorte. Une observaciones para construir la ventana. |
| `cohort_id` | Código ordinal de cohorte de la extracción. Delimita cada ventana de observación. |
| `relative_month` | Índice de mes dentro de la cohorte. Fija el orden y el instante de asignación. |
| `savings_index` | Índice de ahorro observado. Preservar ceros, signos y ausencia conforme al manifiesto. |

Entregar por separado la versión de dataset, el corte de entrada, la población esperada por cohorte y la asignación de cohortes e instantes aprobados para cada fase. Durante preparación y ajuste, la vista autorizada debe limitarse a las fases habilitadas. Para la primera versión bastan estas cuatro columnas de la ingesta disponible. No solicitar una segunda carga ni leer tablas de etiquetas.

## Preparación reproducible

`features_ordinal.sql` implementa la proyección sobre la interfaz lógica `M2_INPUT_SAVINGS`. Vincular el nombre a la vista confirmada por I1 e I2 al desplegar. Seleccionar instantes de asignación fijados antes del ajuste. Cada fila elegible usa los meses consecutivos m−2, m−1 y m de la misma entidad y cohorte. Se deriva el nivel en m, el cambio desde m−1 y el rango máximo menos mínimo. La proyección descarta ventanas con ausencias, duplicados o valores inválidos. El informe de cobertura debe contar estas exclusiones y las entidades sin observaciones usando la población esperada de cada cohorte.

`fit_segmentacion.sql` calibra con entrenamiento un índice de ahorro reciente. Suma el nivel y el cambio estandarizados y resta el rango estandarizado, con pesos unitarios. Una variable constante en entrenamiento recibe peso cero. Los cortes son los primeros valores que acumulan un tercio y dos tercios de la población de entrenamiento. Se asignan tres segmentos de índice con la misma regla de borde para todas las fases.

`validacion_segmentacion.sql` compara el candidato con la regla de signo del ahorro observado en las mismas filas elegibles. Devuelve tamaño, proporción, perfil en unidades originales y separación como proporción de variación total explicada por los grupos en la escala de entrenamiento. Si la variación total es cero, la separación queda indefinida. Propuesta de selección antes de leer validación: exigir separación estrictamente mayor que la referencia y tres segmentos con al menos 5 % cada uno. Si el candidato no cumple, conservar la referencia y guardar la comparación experimental. Calcular cobertura con el denominador esperado del manifiesto de esa fase.

## Congelamiento y estabilidad

Antes de abrir la evaluación reservada, conservar un registro inmutable con versión y huella del dataset, corte, cohorte y mes de cada fase, regla de elegibilidad, SHA del código, configuración, escala, cortes, catálogo, criterio de selección, configuración elegida y regla de estabilidad. I1, I2 e I3 deben confirmar esos valores antes de usar la cohorte posterior. La consulta de validación solo recibe datos de esa fase.

Propuesta de estabilidad para la cohorte posterior, en relación con los perfiles congelados de validación: exigir que todos los segmentos estén presentes, que el mayor cambio de proporción sea de hasta 10 puntos porcentuales y que el mayor desplazamiento absoluto de una media de segmento en la escala de entrenamiento sea de hasta 1. Reportar los cambios observados, cobertura y grupos ausentes independientemente del resultado. La estabilidad compara poblaciones porque la clave de entidad cambia entre cohortes. Mantener `use_status = EXPERIMENTAL` y `score = NULL` mientras la puntuación no tenga interpretación aprobada.

## Instante ordinal propuesto para G1

Usar el discriminador del PR #7 con dos representaciones excluyentes. Para un instante ordinal, `prediction_at` queda en NULL y se mapean `cohort_id` a `prediction_cohort` y `relative_month` a `prediction_month`, ambos enteros, junto con `axis_version`. Mantener `generated_at` como timestamp real de ejecución y `ASSIGN` como horizonte de M2.

Incorporar a la clave lógica y a la huella canónica el discriminador, el valor de su representación y el horizonte. Conservar la versión de dataset y el corte como condiciones de compatibilidad. Una publicación ordinal se presenta como cohorte y mes relativo, con etiqueta Experimental. La vista debe mantener predicción no disponible cuando una selección pida un instante UTC o un corte incompatible. I1 consolida la propuesta en COMMON.md tras acordarla con I2 e I3. La proyección actual de G1 exige `prediction_at`, por lo que la extensión requiere ratificación antes de publicar una salida real ordinal.

El control de nueve filas sintéticas se ejecutó en Snowflake. El primer intento no reprodujo los tamaños esperados con límites fraccionarios. El reintento con rangos acumulados enteros produjo tres grupos de tres filas contra un grupo de nueve de la referencia. Los QID se guardaron en evidencia privada. Este control verifica el SQL; la ingesta real y la evaluación reservada quedan fuera del ensayo.
