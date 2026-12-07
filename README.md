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

## Entrega y seguridad

`docs/matrices/` contiene formatos vacíos del Anexo B, `docs/informe/` los capítulos y `tests/` los criterios de aceptación. `evidence/README.md` explica el registro. Completar con ejecuciones reales, no plantillas simuladas. Los informes íntegros, evidencias y acceso al dashboard se comparten con evaluador autorizado en cloud. No publicar datos bancarios, IDs, credenciales, capturas o registros sensibles. Revisión manual obligatoria antes de cada push. `scripts/check_public_staging.py` es auxiliar. No subir el ZIP de distribución ni los antecedentes privados. El repo público no implica acceso público a Snowflake.

## Arranque acordado v1.1
Remoto previsto `KiritoHyrules/finsight-cloud` (verificar existencia/propietario antes de push). G0 en paralelo: I2 autoriza presupuesto/acceso; I1 inicia auditoría temporal apenas autorizado; I3 prueba app mínima con dos identidades sin esperar G0 Done. G1 congela interfaz mínima de `contracts/COMMON.md`, no fechas inventadas. PC3/PC4 solo lectura, extensión en espacios del examen. I1 coordina matrices finales según `docs/matrices/README.md`; informe y evidencia íntegra se alojan en servicio cloud autorizado existente, con acceso de evaluación comprobado. No publicar workspace padre.
