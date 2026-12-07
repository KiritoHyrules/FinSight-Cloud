# SI807-U · Grupo 9 — Operación de BI y analítica predictiva en la nube

Repositorio de ejecución del examen final. **Estado inicial: bootstrap; no hay resultados del examen verificados.** Cierre interno 07/12/2026 18:00 PET; acceso de evaluación hasta 14/12/2026. Presupuesto S/0.

## Incorporación

- Instalar/usar Git y OpenCode con la configuración individual existente. No se requiere una configuración común de modelos. Usar la conexión Snowflake ya autenticada de cada integrante (CLI u otra herramienta autorizada); no guardar credenciales en Git. Para el chequeo auxiliar solo se necesita Python 3.
- I1 publica este árbol según §2 de `KANBAN.md`. I2/I3 clonan la URL confirmada, abren OpenCode desde el clon y consultan las referencias privadas autorizadas fuera del repositorio. No trabajar sobre una copia del ZIP desconectada de Git después del bootstrap.
- `git clone <URL_CONFIRMADA>`; `cd <DIRECTORIO_CLON>`; `git status`; `git switch main`; `git pull --ff-only`; `git switch -c feat/<ID>-<descripcion>` (crear rama solo para tarjeta asignada y habilitada). Revisar `AGENTS.md`, tarjeta y `contracts/COMMON.md`. Publicar rama y PR; nunca push directo a main después del arranque.
- I1 mantiene el estado de tarjetas en `KANBAN.md` (única fuente de verdad). Cada integrante escribe código de su área y entrega evidencia sanitizada por PR. Los tres ratifican G1.

## Responsables y orden

| Integrante | Frente | Rutas principales |
|---|---|---|
| I1 | Dirección, datos/PIT, M1 | `sql/datasets/`, `models/m1/`, `contracts/COMMON.md`, `docs/informe/` (sus secciones) |
| I2 | Acceso, continuidad, pipeline, publicación | `sql/continuidad/`, `pipeline/`, `baseline/README.md` |
| I3 | M2, dashboard, seguridad y decisiones | `models/m2/`, `app/` |

Todos: pruebas de sus tarjetas, evidencia e informe. Ver dependencias en `KANBAN.md` §6–7. G0 en paralelo → G1 mínimo → D1/O1/P1/U1 → X0 temprano con datos de control → M1/M2 y P2/U2 → F1–F9 y Z1. No reabrir PC4.

## Ejecución cloud (completar en G0/G1/E2)

| Dato | Estado inicial |
|---|---|
| Plataforma | Snowflake existente; confirmar cuenta, usuarios y saldo por canal privado |
| Warehouse | Reutilizar WH_PC4 si I2 confirma presupuesto y permisos |
| Baseline | Solo lectura; verificar objetos de PC3/PC4 conforme a O1 |
| Esquemas | DEV por integrante, integración y pruebas aisladas; nombres reales DRAFT |
| Runtime/paquetes | Pendiente smoke remoto; registrar versiones al validar |
| Parámetros | dataset_id, corte, model_version, run_id y parámetros de contrato G1 pendientes de ratificación |
| Ejecución | Preparación → inferencia → validación → publicación; comando remoto y versiones a documentar por I2 |
| Tablero | Publicación cloud y acceso de evaluación pendientes de U1/U2 |
| Limpieza | Solo objetos de prueba propios autorizados; no borrar recursos de defensa, no ejecutar limpieza heredada |

No activar facturación ni contratar servicios. No entrenar localmente y subir resultados como evidencia cloud. Las consultas de contexto en `sql/g0_context.sql` son para inspección; ejecutar consultas con cómputo solo tras autorización de I2. No imprimir salidas sensibles. No hay dependencias del proyecto instaladas todavía: se fijan tras comprobar runtime y paquetes disponibles.

Para G0, I2 confirma saldo gratuito, vigencia y autorización de la prueba antes de ejecutar. Confirmar lectura de la baseline cerrada y escritura aislada solo en el espacio de desarrollo asignado; una conexión exitosa no acredita esos permisos. Registrar identidad, contexto y evidencia completa en la ubicación privada autorizada.

Si la conexión OAuth individual requiere volver al navegador, mantener el flujo aprobado y agrupar las consultas ya autorizadas de una misma comprobación en una sola ejecución de la CLI. No compartir tokens, habilitar su almacenamiento para sortear un fallo ni cambiar los perfiles de otros integrantes.

## Reproducción de O2 extremo a extremo (publicación real + monitoreo + auditoría)

Precondiciones: identidad individual asignada a I2 / rol `R_DEV_I2` / warehouse
`WH_PC4` / base-esquema `EXAMEN_G9.DEV_I2`; `.env` local no versionado. No se escribe en
`PC3`, `PC4`, `PC4_G9_R20261206T160021`, `V2`, `period_9` ni `DEV_I3`; no se reentrena ni se
abre la prueba reservada. Costo `S/ 0`; cerrar la conexión al terminar para que `WH_PC4` se
suspenda por `auto_suspend=60`.

1. **Desplegar los objetos O2** (idempotente; solo `EXAMEN_G9.DEV_I2`), en orden:

   ```text
   snow sql -c <CONEXION_I2> -f sql/publicacion/01_objetos_base.sql
   snow sql -c <CONEXION_I2> -f sql/publicacion/02_funciones_idempotencia.sql
   snow sql -c <CONEXION_I2> -f sql/publicacion/03_procedimiento_registro_candidato.sql
   snow sql -c <CONEXION_I2> -f sql/publicacion/04_procedimiento_publicacion.sql
   snow sql -c <CONEXION_I2> -f sql/publicacion/05_vistas_consumo.sql
   snow sql -c <CONEXION_I2> -f sql/publicacion/06_fixtures_y_punteros.sql
   ```

2. **Publicar la corrida real `M1` + `M2 V1`** (lee `DEV_I1` en solo lectura; escribe solo
   `DEV_I2`; no toca `V2` ni `period_9`):

   ```text
   snow sql -c <CONEXION_I2> -f sql/publicacion/10_publicacion_real_experimental_m1_m2.sql
   ```

   Esperado: `M1` 86 516 filas / 86 516 entidades; `M2 V1` 84 220 filas / 84 220 entidades;
   total 170 736 en `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL`; `publication_id` M1
   `75cb6f85…` y M2 `0d08fa8b…`; `prediction_at NULL`; `use_status='EXPERIMENTAL'`.
   `V_O2_PUBLISHED_CONTROL` conserva solo `X0` (`14724a1a…`) y
   `V_O2_PUBLISHED_OPERATIVE` queda en 0 filas.

3. **Verificar F4/F5/F9** sobre esa publicación: reenvío exacto → `IDEMPOTENT_NOOP` sin
   mover publicación/puntero/`lock_version`; salida inexistente o restauración inválida →
   bloqueo fail-closed; cada `run_id` enlaza candidato, publicado, auditoría y vista. La
   evidencia y los QID están en `docs/evidencias/O2_aceptacion_I2.md` §7.

4. **Monitoreo A1/A2** (una sola consulta ligera de solo lectura sobre
   `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` y `O2_OPERATION_AUDIT`). Umbrales: frescura
   `> 1440 min`, cobertura `< 95 %`, deriva de segmento `> 10 pp`. La consulta, los
   denominadores independientes y los resultados reales están en
   `docs/evidencias/A1_A2_monitoreo_I2.md`. No se escribe en `DEV_I3`: la alerta controlada
   (`1 500 min > 1 440`) es de `I3` en `DEV_I3.A2_MONITOR_ALERTS`.

5. **Verificación `R_AUDITOR`** (consumo aislado, sin acceso a candidatos ni tablas
   internas):

   ```sql
   -- conectado con el rol R_AUDITOR
   SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL;              -- 1 (X0)
   SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL; -- 170 736
   -- V_O2_PUBLISHED_OPERATIVE no debe ser legible con R_AUDITOR
   ```

6. **Cierre:** no enviar consultas después de la verificación final; cerrar la sesión y
   dejar que `WH_PC4` se suspenda. Detalle operativo en `sql/publicacion/README.md`,
   matrices `B1`/`B4`/`B7` en `docs/matrices/` y manifiesto en
   `docs/evidencias/MANIFIESTO_GOBERNADO_P2.md`.

## Entrega y seguridad

`docs/matrices/` contiene formatos vacíos del Anexo B, `docs/informe/` los capítulos y `tests/` los criterios de aceptación. `evidence/README.md` explica el registro. Completar con ejecuciones reales, no plantillas simuladas. Los informes íntegros, evidencias y acceso al dashboard se comparten con evaluador autorizado en cloud. No publicar datos bancarios, IDs, credenciales, capturas o registros sensibles. Revisión manual obligatoria antes de cada push. `scripts/check_public_staging.py` es auxiliar. No subir el ZIP de distribución ni los antecedentes privados. El repo público no implica acceso público a Snowflake.

## Arranque acordado v1.1
Remoto previsto `KiritoHyrules/finsight-cloud` (verificar existencia/propietario antes de push). G0 en paralelo: I2 autoriza presupuesto/acceso; I1 inicia auditoría temporal apenas autorizado; I3 prueba app mínima con dos identidades sin esperar G0 Done. G1 congela interfaz mínima de `contracts/COMMON.md`, no fechas inventadas. PC3/PC4 solo lectura, extensión en espacios del examen. I1 coordina matrices finales según `docs/matrices/README.md`; informe y evidencia íntegra se alojan en servicio cloud autorizado existente, con acceso de evaluación comprobado. No publicar workspace padre.
