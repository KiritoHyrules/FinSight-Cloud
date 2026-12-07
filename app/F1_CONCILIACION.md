# Conciliación F1 de K03 y K04

El tablero de conciliación lee `V_PC4_KPI_CORTE` para C1 y C2 y comprueba primero que el hecho de ahorro del corte contiene únicamente `period_1`. El comparativo inicial usa el ámbito completo autorizado, con el mismo corte, período y unidad en el recálculo independiente de I2, la consulta del tablero y el CSV. Usar los valores sin redondear y tolerancia absoluta `1e-6`. Si falta un agregado único, se detiene la comparación.

1. Configurar en la copia privada al visitante autorizado para ver el agregado completo. Desplegar en el esquema propio de I3 con el entorno de warehouse validado en U1 y con autorización de I2.
2. Ejecutar [el recálculo independiente basado en O1](../tests/F1/oraculo_ambito_completo.sql) para C1 y C2 con `period_1`, usando el mismo ámbito. Guardar sus componentes y el resultado de ejecutar la consulta del tablero para cada corte. Registrar QID, fecha, versión, esperado, observado y primer fallo por corte.
3. Abrir la versión desplegada del tablero, seleccionar cada corte y descargar su CSV. La pantalla muestra ocho decimales y el CSV conserva el valor original de Snowflake. Transcribir la fila visible a un CSV de evidencia con encabezados `cut_id,period,k03,k04`. Guardar también la captura y el CSV original en la ubicación de evidencia autorizada.
4. Para el caso segmentado y el detalle de F1, acordar con I2 el segmento autorizado, su clave en el corte y la relación que aplica el permiso antes de calcular los KPI. Este tablero de conciliación solo expone el agregado completo a su visitante autorizado.

En la revisión local se recalcularon las referencias privadas de C1 y C2 desde sus componentes. El resultado C2 ya reportado por I2 coincide con la referencia privada de ambos KPI. I3 ejecutó en Snowflake la consulta del tablero para C1 y C2. K03 y K04 coincidieron con el oráculo dentro de la tolerancia en ambos cortes. Los QID y las diferencias están en evidencia privada. El tablero privado de conciliación se desplegó en runtime de warehouse y se verificó su versión activa. La aceptación F1 requiere comprobar la pantalla, el CSV y el caso segmentado.

I3 confirmó los dos KPI en la primera revisión de pantalla. K03 concilió y K04 coincidió al redondear a cuatro decimales, una resolución insuficiente para la tolerancia de F1. Queda pendiente confirmar la presentación a ocho decimales y los valores del CSV en ambos cortes.

## Verificación de los extractos

Guardar el resultado del oráculo, el resultado SQL del tablero, la transcripción de pantalla y la descarga original como cuatro archivos separados. Cada uno debe tener las columnas `cut_id,period,k03,k04`. La consulta del tablero ya fija el período. Si su resultado no lo incluye, añadirlo a una copia del extracto para el verificador y conservar el resultado original en la evidencia. El oráculo puede incluir ambos cortes. Los otros tres archivos deben corresponder a una sola selección.

```powershell
python -B tests/F1/conciliar.py --cut C1 oraculo.csv consulta_c1.csv pantalla_c1.csv f1_C1.csv
python -B tests/F1/conciliar.py --cut C2 oraculo.csv consulta_c2.csv pantalla_c2.csv f1_C2.csv
```

Para la selección segmentada, usar `--segment` con el código acordado y la columna `segment` en los cuatro extractos. Conciliar también el detalle autorizado con los componentes del oráculo: pares válidos, caídas y suma de variaciones. Guardar el detalle en evidencia privada. La ejecución del verificador compara archivos y se registra junto a la evidencia de Snowflake y Snowsight.
