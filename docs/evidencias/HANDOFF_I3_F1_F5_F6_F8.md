# Handoff a I3 — aceptación de F1, F5, F6 y F8

Regla: esto reutiliza evidencia ya integrada. No declara `PASS` de ninguna prueba, no reemplaza la aceptación de I3 y no crea un tablero nuevo. Cada paso indica qué archivo mirar y qué registrar.

## F1 — continuidad y dos KPI con cálculo independiente

**Qué hay integrado**: `sql/continuidad/01_inventario_cortes.sql` (inventario de cortes), `02_oraculo_kpi_c2.sql` (K01–K06 calculados de forma independiente para el corte C2), `03_regresion_pit_v1_v2.sql` (regresión histórica PIT V1→V2) y `04_puente_explicativo.sql`. Los valores e insumos están en `docs/matrices/contribuciones/I2/B1_continuidad.csv` y el relato en `docs/informe/01_continuidad_y_decision.md`.

**Qué falta**: la conciliación de I3 de K03 y K04 con tolerancia 1e-6 vive en el **PR #9, todavía en draft**; no está integrada. Hasta que se integre, F1 no se puede declarar aceptada.

**Pasos operativos**: elegir dos KPI que existan en las dos vías; fijar corte, período, filtros y perfil; calcular con el oráculo y con la vista SQL; comparar componente por componente y valor final con la tolerancia acordada; comprobar agregado→detalle en un segmento permitido; verificar que la referencia histórica sigue disponible. Registrar el primer fallo y el reintento.

## F5 — bloqueo, restauración gobernada y no interferencia

**Qué hay integrado**: `docs/evidencias/MANIFIESTO_GOBERNADO_P2.md` (fila F5 real) y `docs/evidencias/O2_aceptacion_I2.md` §7. Resultados: reenvío → `IDEMPOTENT_NOOP`; operación inexistente → `CANDIDATE_NOT_FOUND`; objetivo inválido → `RESTORE_BLOCKED`; publicación real intacta después de cada intento.

**Datos reales vs fixtures**: lo real son las **170 736 filas** de M1 y M2 V1 en `EXPERIMENTAL_ORDINAL`. La restauración de dos versiones se verificó con la prueba 08 sobre fixtures `ME-TEST` en alcance `CONSUMER` (`sql/publicacion/pruebas/08_prueba_multientidad_restauracion.sql`). No confundir una con otra: la primera acredita que no se alteró lo real; la segunda, la mecánica de restauración.

**Qué falta**: **F5 visible** en el tablero, que es tu parte: selección incompatible → «Predicción no disponible» y descriptivo visible.

## F6 — contrato de permisos y perfiles

**Contrato**: `docs/handoff/M1_scoring_handoff.md`, tabla «Consumo autorizado». Los verificadores que exigen el conjunto exacto de pares rol-privilegio están en `sql/m1/61_verify_scoring_interface.sql`, `sql/m2/20_verify_savings_interface.sql` y `sql/m2/31_verify_savings_interface_v2.sql`.

**Evidencia previa de U1**: `app/U1_SMOKE.md` y `app/u1_smoke.py`, integrados en `abca80f`. Es un control **sintético** con dos usuarios fijos, ACL antes de agregar y denegación por defecto. No es la aceptación del dashboard real: F6 exige la vista publicada, dos perfiles y exportación sobre datos reales.

**Qué falta**: la prueba sobre el tablero con la vista publicada y los dos perfiles.

## F8 — dos selecciones reproducibles

Protocolo concreto para que I1 actúe como usuario del tablero. No lo ejecuto yo: queda listo para ejecutarse cuando el tablero esté disponible y con el acceso resuelto.

**Selección A — compatible.** Corte `m1-liab-v1` con resultado experimental M1 publicado (corte de entrada `m1-scoring-ordinal-cohort7-month11-v1`) y M2 V1 (`m2-savings-ordinal-v1`). Filtros: cohorte 7, mes 11. KPI: los descriptivos del tablero más la estimación M1 frente a persistencia y la distribución de segmentos de M2. Decisión a justificar: adoptar la persistencia como referencia y el segmento como descriptivo experimental, sin decisión operativa. Exportación: CSV de esa misma selección. Evidencia: CSV, captura, estado del tablero, fecha, identidad y ubicación en zona privada.

**Selección B — incompatible.** Un corte sin resultado publicado compatible. Resultado esperado: «Predicción no disponible» en la tarea afectada y **descriptivo visible**. Evidencia: captura y CSV de la misma selección.

Se repite A una vez para comprobar reproducibilidad: mismos filtros, mismos valores, misma exportación.

## Prerrequisitos de acceso para I1 (no los otorgo yo)

1. Identidad de I1 habilitada como **visitante** en la app de Streamlit — la habilita I3, dueña de `DEV_I3`, agregándola al archivo privado `dashboard_access.json` del paquete desplegado.
2. **Nada más.** El tablero corre con **derechos del propietario** y consulta las vistas con ese rol, así que el visitante **no necesita `SELECT`** sobre `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` ni `USAGE` sobre `DEV_I2`. Pedirlos sería ampliar superficie sin necesidad.
3. Si en el futuro el tablero pasara a *caller-rights*, recién entonces haría falta otorgar lectura al rol visitante, y eso lo decide I2 con I3.
4. `R_AUDITOR` no es el rol de I1: es el consumidor de I3. No pedir prestado ese rol para la demostración.

I1 no concede ninguno de estos privilegios: se solicitan con el nombre exacto del rol y quedan registrados por quien los otorga.

## Lo que este handoff no hace

No desarrolla dashboard, no ejecuta consultas, no repite publicaciones ni evaluaciones, y no declara ninguna prueba aprobada. F1 depende del PR #9; F5, F6 y F8 dependen del tablero.
