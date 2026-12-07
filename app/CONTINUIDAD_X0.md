# Continuidad BI y control X0

I3 da conformidad al contrato lógico de consumo G1 revisado en el PR #1 (commit 8e51857). El tablero lee la vista vigente, identifica una publicación por tarea y conserva el corte descriptivo. Una selección sin publicación predictiva compatible muestra «Predicción no disponible». Un resultado experimental se identifica en pantalla. Los permisos se aplican en SQL antes del detalle, los agregados y la exportación. X0 debe verificar nombres físicos, permisos, cobertura y correspondencia de cortes e instantes con I2. D1 conserva la tarea de acreditar la madurez y las ventanas.

## Continuidad F1

El handoff identifica un oráculo corregido para C0, C1 y C2. Su huella coincide con el manifiesto del paquete privado. Se propone conciliar K03 y K04 por su sensibilidad a la corrección documentada. I2 confirma la consulta independiente, dos hechos, grano, dimensiones, filtros y tolerancias oficiales. Mantener los seis KPI y separar referencia PC3, cortes históricos PC4 y puntero vigente.

1. Fijar las dos selecciones con corte, período, filtros y perfil en la zona de evidencia autorizada. Una selección reproduce el antes y después de la corrección y la otra comprueba el paso de agregado a detalle para un segmento permitido.
2. Comparar componentes de ambos cocientes y valor final entre cálculo independiente, vista SQL y tablero. Calcular desde filas autorizadas antes de agregar. La reconciliación conserva el denominador y usa la tolerancia aprobada.
3. Verificar que cada referencia histórica sigue disponible en su contexto y que la exportación representa el mismo corte, filtros y perfil. Guardar el primer fallo, reintento y QID por consulta. La conciliación requiere ejecución nueva del examen.

## Integración X0 y seguridad

| Selección o acción | Resultado esperado |
| --- | --- |
| Publicación vigente compatible con la solicitud de cada tarea | M1 numérico y M2 con clase o segmento. El tablero distingue observado, resultado y estado de uso. |
| Candidato o resultado rechazado | El consumidor no lo muestra. |
| Corte, horizonte o versión incompatibles | «Predicción no disponible» en la tarea afectada. Descriptivo visible. |
| Clave vigente duplicada o resultado incompatible con su tipo | La tarea queda sin predicción visible y la publicación se revisa. |
| Visitante restringido solicita un segmento fuera de su ámbito | Ni detalles, ni contribuciones al total, ni filas exportables fuera del ámbito. |
| Se restaura una publicación predictiva de control | Cambia la salida predictiva visible y se conserva el corte BI. |

El módulo x0_consumer.py recibe filas ya autorizadas por la consulta Snowflake y la selección vigente compatible. Produce solo valores de presentación y estado de uso. El adaptador cloud, la disponibilidad de la vista y los metadatos de cobertura requieren la interfaz física de I2 y el smoke con dos sesiones. X0 usa una corrida propia con datos de control y guarda su run_id autorizado. Estado actual: preparada la verificación local; la ejecución remota está pendiente.
