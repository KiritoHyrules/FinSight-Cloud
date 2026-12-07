# app

I3 · U1/U2/F1/F6/F8. Verificar runtime cloud temprano. Reutilizar app heredada solo después de auditar. Seis KPI, salidas de M1/M2, filtros, corte, horizonte, cobertura, antigüedad, permisos efectivos, exportaciones y decisiones. Pendiente G0/G1.

En G0/U1 probar dos identidades reales con el runtime disponible. Warehouse runtime opera con derechos del propietario: validar identidad del visitante y autorización efectiva (no confiar solo en CURRENT_ROLE), denegar por defecto, filtrar antes de agregación/exportación, evitar caché cruzada. X0 consume el contrato real con datos de control; F6 final verifica vistas, totales y exportación con perfil autorizado/restringido. Probar selección incompatible y mostrar «Predicción no disponible» sin ocultar KPI.

- [Prueba cloud G0/U1](U1_SMOKE.md)
- [Consumo de M1 y M2 en G1](G1_CONSUMO.md)
- [Continuidad BI y control X0](CONTINUIDAD_X0.md)
