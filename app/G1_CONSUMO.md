# Revisión de consumo G1 · I3

Propuesta basada en COMMON v0.1 y en los puntos de revisión de I1. Pendiente de ratificación conjunta y control remoto X0.

| Entrada del tablero | Conducta propuesta | Decisión pendiente |
| --- | --- | --- |
| Descriptivo | Seis KPI con filtros y paso de agregado a detalle. Conservar el corte BI cuando cambie la publicación predictiva. | I2/O1 confirma hechos, grano, dimensiones, nombres y unidad de los KPI, corte y regla de conciliación. |
| M1 cuantitativo | Mostrar estimación con su unidad junto al observado comparable y distinguir ambos. Una comparación usa la misma población autorizada, granularidad, período objetivo y filtro. | I1 define unidad y escala de result_num, horizonte, período objetivo y correspondencia con el observado. |
| M2 clasificación o segmentación | Mostrar result_label y su distribución autorizada. Mostrar score solo si se documentan semántica, rango y tratamiento de nulos. Identificar Experimental cuando corresponda y excluir de decisiones operativas. | I3 e I1 cierran tarea, catálogo, objetivo, semántica del score y regla de uso según D1/M2. |
| Publicación vigente | Consumir exclusivamente la vista publicada. Mostrar tarea, modelo, corte de entrada, versión de dataset, instante/horizonte, frescura, cobertura y estado de uso. | I2 confirma nombres físicos, tipos, claves, unicidad por clave vigente, semántica del puntero y fuente/grano de metadatos. Definir denominador de cobertura y fuente de elegibles, regla de antigüedad, UTC y zona de presentación. |
| Compatibilidad | Un filtro o corte sin publicación compatible muestra “Predicción no disponible” por tarea. Los KPI descriptivos siguen visibles. Solo tratar los ceros observados como valores. | I1/I2 definen correspondencia de cortes, perímetro y fechas objetivo para cada tarea, y criterio de disponibilidad. |
| Seguridad | Aplicar permisos antes de filtros de negocio, detalle, totales, cobertura y CSV. Excluir claves de entidad y metadatos con alcance más amplio que el perfil cuando corresponda. Evitar fanout en el cruce con dimensiones y no ingestar candidatos. | I2/I3 confirman la vista autorizada, propagación de filtros, cardinalidad por modelo y permisos efectivos de las dos identidades. |

X0 debe traer M1 cuantitativo y la salida M2 acordada con datos de control identificados. Revisar clave, nulabilidad y tipo de cada tarea, versiones compatibles e incompatibles, restauración aislada con descriptivo visible y consistencia entre filas, total y CSV con los dos perfiles. La interfaz puede acordarse antes de que D1 congele las ventanas. G1 requiere revisión de I1, I2 e I3.
