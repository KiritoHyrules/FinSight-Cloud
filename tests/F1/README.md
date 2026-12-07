# F1 — artefactos de conciliación

Rescatados del PR #9 al cierre, porque la aceptación de F1 en `main` se apoya en capturas y CSV privados y estos dos archivos son el método reproducible que faltaba. No son código de aplicación: no se ejecutan en el tablero.

- `oraculo_ambito_completo.sql` — recálculo independiente de K03 y K04 desde el hecho de ahorro, solo lectura, con el corte y `period_1`. Es la referencia contra la que se compara el tablero y el CSV.
- `conciliar.py` — compara extractos privados de una selección sin imprimir valores; trabaja con `Decimal` y tolerancia absoluta.

Uso: ejecutar el oráculo con el rol y warehouse autorizados, guardar sus componentes y el resultado de la consulta del tablero para cada corte, y comparar con `conciliar.py`. La aceptación integrada registró una diferencia máxima de 2.93e-9 frente a la tolerancia de 1e-6; los QID, capturas y CSV originales viven en la evidencia restringida de I3, no en el repositorio.

Nota: el documento `app/F1_CONCILIACION.md` del PR #9 describía una app de conciliación que ya no existe —la reemplazó `app/finsight_dashboard.py`— y por eso **no** se rescató: habría introducido una referencia obsoleta.
