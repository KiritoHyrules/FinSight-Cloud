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

Comparar una regla simple de signo del ahorro observado con un agrupamiento sencillo sobre la misma población, escala aprendida en entrenamiento y configuración fijada en validación. Registrar tamaño y perfil de los grupos y un criterio de separación aplicable. Evaluar estabilidad de perfiles y tamaños en una cohorte posterior reservada cuando se habilite. La estabilidad de perfiles entre cohortes es una comparación de poblaciones, porque la clave de entidad cambia entre cohortes. Mantener `use_status = EXPERIMENTAL` y `score = NULL` mientras la puntuación no tenga una interpretación aprobada.

## Instante ordinal propuesto para G1

Usar un discriminador de instante con dos representaciones excluyentes. Para un instante acreditado, `prediction_at` contiene el timestamp UTC y los campos ordinales quedan vacíos. Para un instante ordinal, `prediction_at` queda en NULL y el instante se expresa con `cohort_id` y `relative_month`. Mantener `generated_at` como timestamp real de ejecución. Para M2, el horizonte de asignación es `ASSIGN`. Para M1 ordinal, el horizonte debe identificar el siguiente paso de negocio con semántica propia.

Incorporar a la clave lógica y a la huella canónica el discriminador, el valor de su representación y el horizonte. Conservar la versión de dataset y el corte como condiciones de compatibilidad. Una publicación ordinal se presenta como cohorte y mes relativo, con etiqueta Experimental. La vista debe mantener predicción no disponible cuando una selección pida un instante UTC o un corte incompatible. I1 consolida la propuesta en COMMON.md tras acordarla con I2 e I3. La proyección actual de G1 exige `prediction_at`, por lo que la extensión requiere ratificación antes de publicar una salida real ordinal.
