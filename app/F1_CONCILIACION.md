# Conciliación F1 de K03 y K04

El tablero de conciliación lee `V_PC4_KPI_CORTE` para C1 y C2 y comprueba primero que el hecho de ahorro del corte contiene únicamente `period_1`. El comparativo inicial usa el ámbito completo autorizado, con el mismo corte, período y unidad en el recálculo independiente de I2, la consulta del tablero y el CSV. Usar los valores sin redondear y tolerancia absoluta `1e-6`. Si falta un agregado único, se detiene la comparación.

1. Configurar en la copia privada al visitante autorizado para ver el agregado completo. Desplegar en el esquema propio de I3 con el entorno de warehouse validado en U1 y con autorización de I2.
2. Ejecutar el oráculo independiente de I2 para C1 y C2 con `period_1`, usando el mismo ámbito. Registrar numeradores, denominadores, observado, esperado, QID y primer fallo por corte.
3. Abrir el tablero, seleccionar cada corte y descargar su CSV. La pantalla muestra ocho decimales y el CSV conserva el valor original de Snowflake. Conciliar las tres fuentes y documentar la corrección histórica.
4. Para el caso segmentado y el detalle de F1, acordar con I2 el segmento autorizado, su clave en el corte y la relación que aplica el permiso antes de calcular los KPI. Este tablero de conciliación solo expone el agregado completo a su visitante autorizado.

En la revisión local se recalcularon las referencias privadas de C1 y C2 desde sus componentes. El resultado C2 ya reportado por I2 coincide con la referencia privada de ambos KPI. I3 ejecutó en Snowflake la consulta del tablero para C1 y C2. K03 y K04 coincidieron con el oráculo dentro de la tolerancia en ambos cortes. Los QID y las diferencias están en evidencia privada. El tablero privado de conciliación se desplegó en runtime de warehouse y se verificó su versión activa. La aceptación F1 requiere comprobar la pantalla, el CSV y el caso segmentado.

I3 confirmó los dos KPI en la primera revisión de pantalla. K03 concilió y K04 coincidió al redondear a cuatro decimales, una resolución insuficiente para la tolerancia de F1. Queda pendiente confirmar la presentación a ocho decimales y los valores del CSV en ambos cortes.
