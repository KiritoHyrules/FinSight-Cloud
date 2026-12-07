# Línea base heredada (solo lectura)

Handoff de referencia: `pc4_handoff_kanban_examen_R20261206T160021.zip` (SHA-256 `0f7bed20ed78234aa0dc245df21898bf34c90dfac4b802d0d35a71629d1ec75c`). Consultar copia privada autorizada fuera del repo. El PDF oficial se mantiene igualmente fuera de Git. Este índice no es evidencia de ejecución del examen.

## Decisión del bootstrap I1 (starter v1.1)

Se consultaron la consigna y el handoff local. No se incorporó código, contratos ni artefactos heredados: no se confirmó autorización de publicación. La copia extraída del handoff y su `MANIFEST_SHA256.json` se conservan fuera de Git para cotejar versiones y huellas. Las rutas relativas de la tabla son referencias, no archivos publicados.

El [aporte de I1 a B1](../docs/matrices/contribuciones/I1/B1_continuidad.csv) registra el inventario preliminar. I2 conserva la consolidación de B1 y debe verificar el puntero vigente y la continuidad con evidencia autorizada. El bootstrap no verificó cortes, datos ni permisos en la nube.

## Inventario de referencia

| Componente local de referencia | Uso previsto | Destino si se autoriza y adapta |
|---|---|---|
| `subsanacion/R20261206T160021/HANDOFF_KANBAN_Y_EXAMEN_FINAL.md`, `CIERRE.md`, `ESTADO.md` | Contexto y limitaciones | índice sanitizado / B1 |
| `ddl_y_consultas/01_verificar_baseline.sql`, `04_modelo_bitemporal.sql`, `07_vistas_semanticas_y_rbac_pc4.sql`, `10_puente_abc_v2.sql` | Continuidad y oráculo | `sql/continuidad/` |
| `ddl_y_consultas/11_pit_v2.sql`, contrato YAML y diff | Disponibilidad temporal | `sql/datasets/`, `contracts/` |
| `ddl_y_consultas/06_control_publicacion_cas.sql`, scripts de publicación/pruebas | Patrón operativo (no ejecutar tal cual) | `pipeline/` |
| `app/streamlit_app_pc4.py`, `app/streamlit_sis_pc4.py`, `app/streamlit_app_base.py` | Tablero y filtros | `app/` |
| `input/`, `expected/`, `evidencia/`, inventarios y registros | Fuentes/evidencia restringida | NO publicar; acceso autorizado |
| `ddl_y_consultas/99_limpieza_pc4.sql` | Fuera de alcance | NO ejecutar ni promover |

I1/I2 registran en B1 versión, corte, decisión de reutilización, archivo adaptado y verificación antes/después. Código heredado no promovido automáticamente: primero verificar autorización y sanitización. PC3 y PC4 cerradas; no modificar recursos heredados. Las cifras heredadas no son resultados del examen.

Registrar B_C3 como referencia PC3, C1/C2 como cortes históricos PC4 y el puntero vigente consultado remotamente por separado. Usar `expected/R20261206T160021/oraculo_recompute_c0_c2.json` como antecedente corregido y recalcular independientemente con filtros reales. PC3_G9, PC3_E (si existe) y PC4 cerrada son solo lectura; nuevos objetos únicamente en espacios del examen autorizados por I2. El ZIP original se conserva por el equipo fuera de esta distribución; aquí está su extracción privada.
