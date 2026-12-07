# Pruebas de aceptación F1–F9

Definiciones normativas: PDF p.7; criterios detallados y responsables: `KANBAN.md` §6/8. No hay pruebas ejecutadas para el examen. Crear scripts bajo `tests/F1/` ... `tests/F9/` solo al implementar. Cada ejecución debe guardar primer fallo y reintentos, entrada/esperado/observado e ID remoto. Registrar contribuciones en B5, con evidencia íntegra en cloud restringido. No usar esta tabla como tablero paralelo.

| Prueba | Dueño | Condición resumida |
|---|---|---|
| F1 | I3 + I2 | Dos KPI conciliados, cortes previo/corregido y salida histórica |
| F2 | I1 | Predictor oportuno, exclusión tardía y particiones temporales |
| F3 | I1 + I3 | Ambos modelos y referencias en evaluación reservada/posterior |
| F4 | I2 | Inferencia remota y reenvío idempotente |
| F5 | I2 + I3 | Bloqueo, recuperación y tablero preservado |
| F6 | I3 + I2 | Autorizado/restringido, totales/exportaciones |
| F7 | I3 + I1/I2 | Alerta controlada, acción y responsable |
| F8 | I3 | Usuario, filtros, KPI, modelo y acción |
| F9 | I2 + todos | Run_id y trazabilidad integral cloud |

## Chequeo local del bootstrap (no acredita F1–F9)

Ejecutar `python -B -m unittest discover -s tests` desde la raíz. Las pruebas usan repositorios temporales y verifican que el auxiliar inspecciona todo el índice aun desde un subdirectorio y rechaza enlaces simbólicos staged.
