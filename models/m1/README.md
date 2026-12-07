# m1

I1 · M1/F3. Predicción cuantitativa. **Sin entrenamiento ni fechas fijadas:** D1 debe demostrar la disponibilidad y madurez, y G1 debe quedar ratificado.

| Etapa | Interfaz preparada |
|---|---|
| Ajuste | Validar con `validate_windows` el orden de negocio documentado y los cortes UTC evidenciados. Ajustar transformaciones y estimador solo en entrenamiento; versionar el manifiesto y artefacto en cloud. La validación de ventanas no demuestra la disponibilidad de cada fila. |
| Evaluación | Seleccionar en validación; congelar modelo, horizonte y métrica antes de abrir prueba. Comparar con persistencia en las mismas claves elegibles y con etiquetas maduras. Reportar cobertura y errores por segmento. |
| Scoring | Proyectar únicamente las features de la lista aprobada, en el orden del manifiesto (`feature_vector`). Mantener NULL distinto de cero. Publicar por la interfaz G1; no incluir etiquetas ni invocar scoring si el corte no es compatible. |

Candidato sujeto a D1: último índice de ahorro observado como referencia para el índice del siguiente paso de negocio. No convertir el ordinal de negocio en una fecha real.
