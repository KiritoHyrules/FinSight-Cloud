# Examen final SI807-U · Grupo 9 — Kanban maestro y acuerdo de ejecución

**Versión:** 1.1 · 06/12/2026 · Dirección técnica consolidada tras dos revisiones; arranque autorizado sujeto a G0/G1.  
**Cierre interno inamovible:** lunes 07/12/2026, 18:00 PET (UTC−5). **Fecha oficial consignada:** 14/12/2026; conservar accesos y recursos para esa fecha, no utilizarla para ampliar el desarrollo.  
**Equipo:** I1 (coordinación técnica), I2 (responsable de la subsanación PC4), I3 (tercer integrante). Confirmar alias y cuentas GitHub/Snowflake por canal privado. Tres humanos, tres OpenCode independientes.  
**Presupuesto:** S/0 de desembolso, sin activar facturación ni contratar servicios.  
**Alcance:** Operación de BI y analítica predictiva en la nube. PC3 y PC4 cerradas; extensión para examen, no nueva remediación.  
**Fuente normativa:** Examen_Final_SI807U_En_La_Nube_2026B(1).pdf, pp. 1–10. Antecedentes: ZIP de handoff R20261206T160021, propuesta colaborativa y revisión del equipo. Las decisiones técnicas de este documento no son requisitos adicionales del profesor.

## 1. Acuerdos ratificables y metodología

Kanban ligero (una tarjeta activa principal por integrante), GitHub Flow (rama por tarjeta o lote coherente, PR corto, revisión cruzada), contratos mínimos antes de integrar, desarrollo contra aceptación F1–F9. No Scrum, MLOps independiente ni metodología analítica adicional formal. Cada agente puede explorar, diseñar e implementar dentro de su alcance; no necesita aprobación para cada cambio local. Los humanos son responsables de permisos, resultados, revisión y aceptación.

Se incorpora la revisión: F1 liderado por I3, F7 repartido con un responsable final, integración de control temprana, documentación distribuida. I2 mantiene la operación y el acceso; I1 consolida informe; I3 verifica el tablero y el acceso de evaluación. No se reabre PC4. No se extiende el plazo. No se sustituye la historia real con datos inventados: datos sintéticos solo para pruebas controladas autorizadas; cualquier uso distinto requeriría justificación y confirmación de admisibilidad, sin mezclar sus métricas con las del caso real.

### Fuentes de verdad y estados

- El PDF manda sobre alcance, el handoff sobre antecedentes, Snowflake sobre hechos de ejecución, `contracts/COMMON.md` sobre interfaces aprobadas, GitHub `main` sobre código integrado y **este archivo** sobre tareas y responsables. No usar otro tablero paralelo. No asumir que la aprobación de esta propuesta equivale a pruebas aprobadas.
- Estados: `Ready`, `In progress`, `Review`, `Blocked`, `Done`; `Backlog` para dependencias no satisfechas. `Done` significa revisión, integración y evidencia real cuando aplica. Registrar resultado `PASS/PARTIAL/FAIL/BLOCKED` aparte, sin confundir con estado de trabajo. Una tarjeta cerrada administrativamente con requisito parcial no convierte este en PASS.
- WIP = 3; un frente activo por humano, subtareas internas libres. Si hay bloqueo, anotar causa, recurso, siguiente acción, quién desbloquea; cambiar a otra tarjeta Ready. No esperar más de 15 min sin comunicar un bloqueo material. I1 coordina la tabla de estados para evitar conflictos; cada responsable actualiza en PR su evidencia propia y avisa el cambio de estado. Sin reuniones largas.
- PR con revisión por otro integrante, cambios focalizados, sin push directo a main ni reescritura de historia. Revisión cruzada I1↔I2↔I3 según disponibilidad, sin autorrevisión. No exigir protección de rama de pago ni CI cloud con secretos. Una sola persona ejecuta cambios de esquema compartido en cada momento (I2 o delegado explícito); Git no aísla DDL remoto.

## 2. Orden de arranque para el agente de I1 — repositorio público

**Mandato de bootstrap, no ejecución íntegra del examen:** preparar repositorio, publicar material seguro, dejar a los tres listos para comenzar G0/G1. Aprovechar conexión GitHub existente. No aprovisionar Snowflake, invitar terceros no confirmados ni asignar roles administrativos. I2 coordina Snowflake. Si existe un repo del examen, inventariar y reutilizar; no crear duplicados. Destino acordado: `KiritoHyrules/finsight-cloud`. Comprobar con GitHub si existe y si está vacío; reutilizarlo, no crear duplicados ni sobrescribir historia. Si el nombre real difiere, confirmar con I1 antes de publicar. Confirmar propietario mediante `gh auth status` o herramienta equivalente. Repo público por decisión del equipo; no imprimir tokens. El PDF académico y el ZIP original permanecen como material de acceso autorizado; no subirlos íntegros a público ni publicar capturas, QID o enlaces que revelen información no autorizada.

1. Inspeccionar el árbol y fuentes existentes, estado Git y autorización de publicación. Crear una carpeta de trabajo separada; no reutilizar una rama con secretos o historial sensible. Copiar selectivamente código y contratos heredados auditados (SQL, Python, documentación técnica sanitizada) solo si su publicación está autorizada. No inventar código base si falta; registrar ruta privada y hash. Mantener inventario de componentes heredados y cambios con referencia al ZIP y su manifest. No incluir datos crudos bancarios, secretos, credenciales, nombres de clientes, IDs reales de clientes, conexiones, account locators, datos personales, logs íntegros ni outputs sensibles. Seudonimización por sí sola no garantiza que se puedan publicar. Mantener evidencia íntegra en almacenamiento cloud de acceso restringido; en repo público, índices y resúmenes sanitizados.
2. Crear árbol mínimo siguiente. No llenar con archivos duplicados ni fingir resultados; placeholders explícitos solo donde sean necesarios. Copiar este documento como `KANBAN.md` sin cambiar su contenido normativo. `AGENTS.md` debe ser breve y mandar leer la tarjeta asignada, contratos y reglas de §3; no duplicar todo el Kanban. README de incorporación con instalación/uso, estado pendiente y conexión individual. `contracts/COMMON.md` inicialmente DRAFT; no aprobar nombres de objetos ni ventanas sin evidencia. Añadir `.gitignore` y, si útil, `.env.example` solo con claves de variables y valores vacíos. No versionar configuración personal OpenCode.
3. Revisar staged diff y contenido completo antes del primer push; revisar también historial si se reutiliza Git. Si se encuentra un secreto, no publicar; retirar de staging, reportar sin mostrarlo y rotar si fue expuesto. No considerar que `.gitignore` borra secretos de commits previos. Crear repo público solo después de revisión. Si se detecta contenido no autorizado, dejarlo fuera, no cambiar la decisión de seguridad por el plazo. Invitar a los dos usuarios GitHub solo si están confirmados y existe autorización; si faltan handles, dejar instrucciones y registrar pendiente, no bloquear el resto.
4. Push inicial a main (solo bootstrap); a partir de allí ramas por tarjeta y PR. Comunicar URL, SHA, árbol, qué se copió/omitió, permisos pendientes y comandos de incorporación. Confirmar que `main` contiene `KANBAN.md`, `AGENTS.md`, README y borrador de contrato. No marcar G0 Done hasta que los tres puedan clonar, hacer push de rama de prueba o verificar permiso, y el acceso cloud esté comprobado. Cada uno configura su propia conexión local.

```text
README.md
AGENTS.md
KANBAN.md
.gitignore
contracts/COMMON.md
baseline/README.md         # índice, versión, hash y referencias autorizadas, no ZIP
sql/                       # preparación temporal y continuidad
models/m1/                 # I1
models/m2/                 # I3
pipeline/                  # I2, incluyendo migraciones/control e inferencia
app/                       # I3
tests/                     # F1–F9, propiedad según tarjeta
evidence/README.md         # índice público sanitizado, no resultados sensibles
docs/                     # secciones del informe, matrices y arquitectura
```

El agente puede ajustar estructura mínima al código heredado, sin duplicar implementaciones y documentando equivalencias. GitHub no necesita ejecutar el pipeline de Snowflake ni guardar sus credenciales. No añadir GitHub Actions, Docker, IaC, licencias o servicios externos como requisito de arranque; una comprobación local de sintaxis/contratos es suficiente para revisión de código, no evidencia cloud.

## 3. Reglas comunes para AGENTS.md

- Al inicio leer `KANBAN.md` (tarjeta, dependencias, DoD), `contracts/COMMON.md`, README, archivos afectados; comprobar `git status`, rama y contexto remoto. No cargar repetidamente el ZIP ni todo el historial. Consultar archivos y resultados puntuales; resumir evidencia grande por scripts. No inferir existencia de recursos.
- No editar otras áreas sin coordinar. No editar a mano resultados de pruebas, ni fabricar QID, capturas, métricas, permisos o fechas. Guardar primer fallo y reintento. No declarar cloud si se ejecutó localmente. Registrar versión/hash, input, output, entorno, identidad, fecha, ID y evidencia autorizada.
- Cero gasto real. Si la cuenta expira, no hay saldo o un servicio podría cobrar, detener esa actividad y escalar. No usar ACCOUNTADMIN para trabajo ordinario. No copiar secretos a repositorio, prompts, logs ni chats. No debilitar permisos para que una prueba pase.
- Prohibido modificar PC3_G9, PC3_E, PC4_G9_TEST, PC4_G9_SUB_R20261130T164948, PC4_G9_R20261206T160021 u otras bases heredadas; no ejecutar `99_limpieza_pc4.sql`. Crear objetos solo en área propia autorizada. Usar nombres totalmente calificados; tras cambiar rol, reestablecer contexto. Pruebas de fallo sobre objetos de control aislados.
- No reentrenar usando prueba reservada; no mezclar observaciones futuras ni declarar etiquetas maduras sin evidencia. No confundir fixtures con evaluación final. No optimizar más de lo necesario. Si un modelo no supera referencia, declararlo experimental de acuerdo con protocolo y conservar referencia; eso no exime pruebas temporales.
- Antes de terminar: ejecutar verificaciones pertinentes, comprobar diff, aportar evidencia y limitaciones, PR y handoff breve (qué cambió, cómo reproducir, entradas/salidas, estado, dependencia siguiente). Guardar checkpoint persistente en rama/bitácora ante compactación de contexto; no subir datos sensibles. Ningún agente modifica reglas, contratos ratificados o la línea base unilateralmente.

## 4. Snowflake compartido y control de costo

### G0 — comprobar, no asumir

Se informa que se configuraron dos usuarios adicionales sobre `PC4_G9_TEST.ANALYTICS`. Es una pista del equipo, no una comprobación de que ambos puedan leer la PC4 subsanada. No publicar nombres reales ni la correspondencia de roles en el repo público. I2 verifica los tres usuarios (incluido el suyo) de forma privada. No pedir sus credenciales. Cada integrante ejecuta con su conexión y rol asignado:

```sql
SELECT CURRENT_ACCOUNT(), CURRENT_REGION(), CURRENT_USER(), CURRENT_ROLE(), CURRENT_WAREHOUSE();
SHOW WAREHOUSES LIKE 'WH_PC4';
SHOW DATABASES LIKE 'PC4_G9_R20261206T160021';
```

Comparar cuenta/región, tres identidades distintas. I2 verifica saldo y vencimiento del trial, facturación no activa y presupuesto gratuito disponible con margen hasta 14/12; los 0.992772497 créditos históricos del warehouse no son saldo. Verificar warehouse XSMALL y auto-suspend adecuado, sin aumentar tamaño ni contratar servicios. Registrar límite acordado y consumo antes de ejecutar, en integración y cierre. Si no hay saldo verificado o existe exposición monetaria, detener consumo; no prometer costo cero basándose solo en resource monitor. No serverless, compute pools, GPU ni servicios adicionales por defecto.

Una vez autorizado el uso del warehouse, validar acceso a la vista del clon cerrado con `COUNT(*)` y conteo distinto de CLIENTE_ID/PERIOD. Referencia del handoff: 495 filas/unidades, 492 objetivos no nulos, 489 con m10. Ejecutar un CREATE/INSERT/SELECT/DROP de tabla de control en cada espacio propio, verificar imposibilidad de escribir fuera mediante grants y objeto protegido de control, nunca intentar DML/DDL destructivo en baseline. I2 concede lectura mínima a fuentes aprobadas y escritura propia; no roles secundarios que eludan aislamiento. G0 también prueba creación/apertura de aplicación cloud mínima con cuenta y runtime disponibles, permisos de consumo, paquetes Python remotos y registro de ejecución; verificar presupuesto antes de crear. Si Streamlit no está disponible, priorizar diagnóstico y alternativa cloud compatible y gratuita que satisfaga la misma consigna; no sustituir por localhost ni abrir datos al público.

### Topología mínima (propuesta de nombres, ajustar a recursos reales)

Una cuenta, warehouse existente `WH_PC4`, base nueva `EXAMEN_G9`, esquemas `DEV_I1`, `DEV_I2`, `DEV_I3`, `INTEGRACION`. I2 prepara grants mínimos y espacio de pruebas `TEST_*` aislado; aprovechar roles existentes si son equivalentes. Solo I2 o delegado autorizado promueve objetos compartidos desde scripts revisados. No clonar todo si basta lectura de vistas y materialización selectiva. No modificar el clon de PC4. Las identidades de desarrollo no equivalen a perfiles de negocio de F6: verificar perfil autorizado y restringido en consultas, totales, exportaciones y dashboard real, considerando derechos efectivos de la app y no solo `CURRENT_ROLE()`. El repositorio público no implica datos, tablero o evidencias públicas. Compartir con evaluador por acceso autorizado y vigencia hasta el 14/12.

## 5. Contrato común G1 (freeze temprano, no más de una sesión breve)

I1 consolida, I2 valida publicación, I3 valida consumo. Cada uno ratifica en PR. Congelar el mínimo necesario para simular interfaces incluso antes del dataset real; las ventanas, etiquetas y población se completan tras D1, antes de entrenamiento/prueba. No confundir un contrato DRAFT con uno ratificado. Si cambia un campo, versión y ajuste de consumidores antes de integrar.

| Bloque | Contenido mínimo que debe completarse |
|---|---|
| Fuentes y grano | Objetos reales, claves y tipos, dos hechos, dimensiones, seis KPI, corte y versión; lectura de baseline |
| Datos PIT | unidad, clave, instante, ventana, horizonte, fecha de evento, fecha de disponibilidad, corte, features allowlist, tratamiento de nulos, etiqueta y madurez, dataset_id/hash y partición |
| Evaluación | split cronológico y exclusión de etiquetas inmaduras, métrica principal, criterio, segmento crítico, referencia y decisión por modelo; freeze antes de abrir prueba |
| Modelos | task M1/M2, model_version, dataset_version, dependencias, parámetros, artefacto cloud, ejecución y estado de uso |
| Inferencia | run_id, model_task/version, entity_key, prediction_at, horizon (o ventana/asignación), input_cut, dataset_version, generated_at, valor/clase/segmento, estado, huella entrada; tipos, nulabilidad, grano y clave lógica |
| Publicación | candidato vs publicado, validación de esquema/unicidad/cobertura/corte, reenvío, restauración, vigencia, visibilidad por perfil; estado experimental/no disponible, puntero predictivo separado del descriptivo |
| Evidencias | test_id, run_id/QID, intento, versión, servicio/recurso/identidad, fecha, entrada/esperado/observado/estado y enlace autorizado; índice público sanitizado |

Propuesta de separación: `INTEGRACION` contiene datasets congelados, artefactos cloud o sus registros, candidatos, bitácora, puntero y vistas publicadas; los nombres reales se ratifican. Modelos comparten preparación si la unidad es compatible; M2 no está obligado a usar exactamente las mismas features. Candidatos simples para el caso: M1 predicción del índice de ahorro siguiente período, baseline persistencia; M2 caída del índice (clasificación) o segmentación si se justifica con datos/decisión. No fijar algoritmos o umbral antes de D1. Preferir un estimador sencillo reproducible y referencia simple; no búsqueda extensa. La consigna permite segmentación descriptiva con estabilidad posterior y no exige ML sofisticado.

## 6. Tablero maestro — tarjetas ejecutables

Estados iniciales propuestos; actualizar después de bootstrap. `R=Ready`, `B=Backlog`. Dependencias separan arranque de aceptación: preparar código y fixtures compatibles antes de tener salidas finales, sin fingir que ya están integradas. G0 tiene tres comprobaciones personales en paralelo como parte de un solo arranque. Cada responsable puede delegar subtareas a su agente local, no propiedad humana. I1 administra actualizaciones de estado de esta tabla; evidencia y resultados pertenecen al responsable.

| ID | Responsable | Estado | Depende para iniciar / cerrar | Resultado y pruebas |
|---|---|---|---|---|
| G0 | I2; I1 repo; I3 app | D | — | Identidades, saldo, grants, conexión, smoke cloud, repo |
| G1 | I1 | D | Borrador durante G0; freeze tras acceso y runtime verificados | Contrato común ratificado (v0.1 integrado en `aa57d3f`) |
| D1 | I1 | P | Auditoría de solo lectura tras autorización de saldo/acceso G0; G1 para freeze | Integrado en `main` (`7accac1`) como diagnóstico de solo lectura. Ingesta/linaje, PIT, particiones y caso testigo acreditados; **F2 PARTIAL** y el SQL genérico no acreditado en Snowflake |
| O1 | I2 | P | G0 | Continuidad y oráculo C2 integrados (`ab42519`); F1 no se cierra hasta integrar U2 (PR #9) |
| U1 | I3 | D | Acceso y presupuesto G0; puede iniciar smoke durante G0, G1 para contrato | Smoke PASS en ambos perfiles; integrado en `main` (`abca80f`) |
| P1 | I2 | P | G1 | Pipeline base, coexistencia por tarea y publicaciones reales M1/M2 (170 736 filas), manifiesto gobernado y F4/F5/F9 documentados sobre datos reales. P2 no se cierra |
| X0 | I2 | D | P1 mínimo + U1 + G1 | Ejecutado y reconciliado: cuatro `publication_id` de X0 con su `run_id`, `operation_id` estable y evidencia por fila (§8 de `O2_aceptacion_I2`). Una vigente en la vista de control |
| M1 | I1 | D | D1 + G1 | Cerrado e integrado en `main` (`86a4d74`): ajuste, congelación y una evaluación reservada; decisión `EXPERIMENTAL_BASELINE_PREFERRED` sostenida. Interfaz de scoring desplegada y autorizada. F3-M1 no se presenta como modelo operativo |
| M2 | I3 | P | D1 + G1 | V1 y V2 integradas; freeze y evaluación reservada única (`cc6b966`), `config_hash` recomputable y F3-M2 PASS sobre el criterio congelado. Publicación real de M2 V1 con 84 220 entidades. Segmentación descriptiva `EXPERIMENTAL`. Pendiente: F5 visible y aceptación del tablero (I3) |
| P2 | I2 | P | P1 + X0 + M1/M2 para cierre | Publicaciones reales y F4/F5/F9 documentados; F5 visible acreditado en el tablero. Falta la aceptación final de I2 sobre el conjunto |
| U2 | I3 | D | U1 + G1; P2/O1 para cierre | Tablero cerrado en `182579b`: ámbitos gobernados antes de agregar y exportar, F1 conciliado a 2.93e-9, F6 con dos sesiones reales y exclusión de V, F8 sobre `cb5c889` con la aceptación previa conservada como histórica |
| A1 | I1 | P | D1; G1 | Contrato canónico en `docs/monitoreo/A1_definicion.md` e implementación de I2 con cobertura y deriva cumplidas. Auditoría R4: hash 170736/0 mismatches, control negativo PASS, zona de `published_at` auditada (LA; frescura real 7991 min >1440) y cobertura verificada. T1: guarda de hash previa implementada, probada en aislamiento y desplegada; publicaciones reales intactas. T2: cálculo real y código del tablero listos; visual `BLOCKED` por permisos de la app |
| A2 | I2 | P | A1 + P1 | Registro de alertas y caso controlado de frescura ejecutado; A1 sigue parcial por las guardas no acreditadas |
| A3 | I3 | P | A2 + U1 | Alerta mostrada en el tablero (1500 vs 1440 min, acción y responsable). Parcial mientras A1 no se complete |
| E1 | I1 | R | Desde inicio; cerrar M1/D1 | Informe, B2/B3, portada, rúbrica; B3 y §3 M1 cargados con resultados reales |
| E2 | I2 | P | Desde inicio; cerrar P2 | README reproducible y B1/B4/B7 consolidados e integrados (`246f051`). Remediación EF: B1/B5/B7, rúbrica y `docs/evidencias/REMEDIACION_EF_G09.md` actualizados; T1 (guarda previa) y T2 (frescura real) documentados. Parcial porque P2 no se cierra; la visualización T2 queda `BLOCKED` por permisos de la app |
| E3 | I3 | R | Desde inicio; cerrar U2/M2/A3 | Tablero, B5/B6, checklist A y acceso |
| Z1 | I1; los tres | B | Resultados anteriores | Integración final, 20 indicadores, defensa |

Estados verificados contra la evidencia publicada: `D`=Done con criterios cumplidos e integrado en `main`; `P`=parcial o integrado sin acreditar el resultado completo; `R`=ready/en curso; `B`=backlog. Vigente: `M1` `D` como cierre experimental, no como modelo operativo; `M2` `P` con evaluación reservada y publicación real, pendiente de tablero; `P1` `P` con publicaciones reales y manifiesto, sin cerrar P2; `X0` `P` hasta reconciliar sus `publication_id`; `D1` `P` con F2 parcial.

### G0 — acceso y arranque (I2 coordina; los tres ejecutan)
**Acción:** §2 y §4. I1 publica repo seguro y, cuando I2 autorice cómputo, inicia diagnóstico de disponibilidad temporal D1; I3 prueba app cloud real mínima con dos identidades en paralelo (subtarea U1, no esperar G0 Done); I2 verifica saldo, roles y espacios. Primer bloque 30–60 min: registrar estado de los tres riesgos; G1 borrador en paralelo, freeze de interfaz en sesión objetivo de 20–30 min, no ratificar campos sin verificar. **Aceptación:** tres conexiones independientes, acceso a misma baseline cerrada, escritura aislada, presupuesto y vigencia verificados, repo accesible y capacidad de ramas, ejecución remota mínima identificada, app de prueba abierta y control de acceso mínimo acreditado. Un bloqueo específico se registra BLOCKED/PARTIAL, no satisface G0; otros frentes seguros pueden avanzar sin declarar G0 completo. Registrar evidencia privada con identidad y QID/ID; publicar resumen sanitizado. Si faltan grants, I2 resuelve; no otorgar ACCOUNTADMIN a los agentes.

### G1 — contrato compartido (I1, revisión I2/I3)
**Acción:** acordar §5. Publicar versión mínima para que P1/U1 avancen con controles sintéticos remotos. D1 completa protocolo de ventanas y etiquetas antes de M1/M2. **Aceptación:** claves, tipos, schemas, lectura/escritura, run_id, estados y roles compatibles, contrato ratificado por los tres; decisiones pendientes explícitas y sin afectar consumidores. No esperar resultados finales para congelar interfaces.

### D1 — ingesta registrada, datos históricos y F2 (I1)
**Acción:** vincular carga heredada verificable con snapshot autorizado y versionado del examen: identificador/manifiesto, fuente/versión, ubicación, controles de calidad, conteos y linaje. Si no existe registro suficiente, materializar selectivamente el snapshot en cloud con ID y controles; no repetir cargas completas. En G0 iniciar tabla de factibilidad por instante: corte accesible, fecha de disponibilidad, horizonte, madurez y n elegible por train/val/test; no entrenar antes de resolverla. Revisar `11_pit_v2.sql`, `S08_pit_v2.json` y fuentes históricas. Vista V2 usa C1 m10/m11 y objetivo C2 m12; 495 filas no acreditan tres fechas de predicción. Verificar período y disponibilidad real de cada campo y etiqueta. Alinear predictor/target por entidad, período objetivo e horizonte (y versión/instante según grano); comprobar cardinalidad antes/después. V2 une target solo por cliente, excluye valores no positivos y puede convertir m10 ausente en 0. En la extensión, distinguir ausencia (NULL + indicador si procede), cero observado y negativo; justificar exclusiones de población y cobertura. Separar físicamente etiquetas de las features que consume scoring; permitir unión solo en ajuste/evaluación con madurez comprobada. No asumir que fecha del evento equivale a disponibilidad. Construir dataset reproducible en examen usando historia autorizada, separar etiquetas y disponibilidad; particiones cronológicas con madurez al ajuste/validación/prueba, sin split aleatorio. Contar filas, fechas, nulos, duplicados, cobertura y distribución por partición. No usar identificadores como features sin justificación. Conservar prueba reservada separada hasta congelar protocolo. Si faltan ventanas, comunicar temprano y registrar alcance parcial; no falsificar disponibilidad histórica ni aprobar F2 por conteo de filas. **Aceptación:** versión/hash, SQL/QID, contrato de datos, informe de calidad, evidencia de predictor oportuno y corrección tardía excluida en una instantánea e incluida cuando disponible en otra; protocolo de splits/madurez y B2, decisión sobre suficiencia. F2 conforme a p.4 y p.7.

### O1 — continuidad PC3/PC4 (I2; I3 consume)
**Acción:** fijar versiones y corte válido con consulta remota, registrando B_C3 (referencia PC3), C1/C2 (históricos PC4) y el puntero vigente consultado remotamente como referencias distintas. Usar el recómputo corregido del handoff `expected/R20261206T160021/oraculo_recompute_c0_c2.json` como antecedente (oráculo anterior omitía un par válido y afectaba K03/K04/K06); recalcular independientemente para corte y filtros reales, no copiar resultados como evidencia. Identificar dos hechos, granularidad, dimensiones, seis KPI y objetos de publicación. Reproducir corrección histórica, cortes previo y corregido, construir cálculo independiente de dos KPI con mismo período/unidad/filtro/tolerancia y control de segmento. Entregar insumos a I3, no cambiar baseline. Diagrama real de servicios, identidades, zonas, entrenamiento e inferencia, dos trazas completas junto con I1/I3. **Aceptación:** inventario B1, consultas/QID y valores esperados, oráculo independiente de la vista, evidencia histórica antes/después, agregado y detalle listos para U2. F1 se cierra por I3 al verificar dashboard; O1 no se adjudica F1 completo.

### U1 — viabilidad de dashboard y permisos (I3)
**Acción:** partir del código Streamlit existente sanitizado o app mínima; verificar runtime, apertura remota y consulta real con dos identidades humanas distintas, una autorizada y otra restringida. En warehouse runtime Streamlit opera con derechos del propietario; no usar CURRENT_ROLE() como identidad del visitante ni asumir restricted caller’s rights. Validar mecanismo efectivo de identidad (p. ej. CURRENT_USER() en app con privilegios requeridos), denegar por defecto, filtrar antes de agregar/exportar y evitar caché compartida de resultados sensibles. Confirmar pruebas negativas y límites de acceso; si falla, bloquear consumo real. `SHOW STREAMLITS = 0` fue reportado en PC4, no asumir que está desplegada. Trabajar en DEV_I3; usar vistas de control según contrato mientras espera modelos. Diseñar seis KPI y sección M1/M2, filtros, disponibilidad y exportación, no rediseño visual innecesario. **Aceptación:** app cloud mínima abierta, QID o registro verificable, patrón de autorización efectivo validado y plan de consumo por contrato. Si no es posible, bloquear con causa y comunicar a I2/I1 inmediatamente.

### P1 — flujo y publicación (I2)
**Acción:** flujo remoto parametrizado preparación→inferencia→validación→publicación con run_id común. Separar candidato y vigente, claves lógicas, huella de entrada y reenvíos, validaciones esquema/unicidad/cobertura/corte; guardar versiones y puntero separado de BI. No confiar en constraints declarativos sin comprobar unicidad. Aislar pruebas y serializar promoción; preparar dos versiones predictivas válidas en TEST aislado con punteros verificables y validar recuperación efectiva anterior sin revertir descriptivo. Clave lógica e identidad de operación son distintas; reenvío idéntico retorna salida previa sin mutación, nueva huella requiere nueva operación y validación, nunca sobrescribir la versión histórica. Comprobar duplicados en SQL; un solo publicador serializado. Preparar mecanismo de alerta en colaboración A2. **Aceptación:** código versionado, objetos aislados, contrato aplicado, pruebas unitarias útiles y ejecución de control lista para X0; no afirmar F4/F5/F9 final hasta P2.

### X0 — integración temprana remota (I2; I3/I1 colaboran)
**Acción:** en cuanto permisos, contrato y mínimo P1/U1 estén listos, generar en Snowflake datos de control identificados como sintéticos, ejecutar preparación, candidato, validación, publicación aislada y consumo cloud mediante la interfaz exacta ratificada G1, incluyendo scoring de control y vista consumidora con el esquema real, acceso con dos identidades. No publicar fixtures como predicción real ni usar sus métricas como evaluación de modelos. **Aceptación:** un run_id, ejecución remota por etapa, vista de control visible y fallos de interfaz resueltos o registrados. La corrida evaluable posterior tiene ID propio y artefactos reales. Objetivo: detectar incompatibilidades antes de mañana a media mañana.

### M1 — predicción cuantitativa (I1)
**Acción:** definir decisión, unidad, horizonte, objetivo maduro y segmento; seleccionar baseline pertinente (p. ej. persistencia) y estimador sencillo con evidencia. Ejecutar ajuste/evaluación en Snowflake (procedimiento Python o notebook cloud soportado por G0), no en laptop. Freeze métrica principal MAE o RMSE, criterio, segmento crítico y configuración antes de prueba. Ajustar transformaciones solo en train; validar configuración; prueba reservada una vez; si se reutiliza para elegir, nueva ventana reservada o reportar limitación. Comparar referencia/modelo en misma población/ventana; reportar n, cobertura, general y segmento, dos errores explicados. **Aceptación:** B3-M1, código y artefacto versionado en cloud, seed/dep/config, ID remoto, entradas/salidas, resultados reproducibles y decisión de uso/experimental justificada; interfaz de inferencia acordada entregada a I2. F3-M1.

### M2 — clasificación o segmentación (I3)
**Acción:** justificar elección por decisión y datos de D1. Si clasificación, target observable/maduro, baseline operativa, métrica principal acorde al costo de error, umbral elegido en validación y matriz de confusión en prueba; cobertura y segmento. Si segmentación, referencia más simple, perfiles/tamaños, medida separación cuando aplica, estabilidad ventana posterior; distinguir descriptivo de predictivo. Registrar criterios antes de prueba, comparación misma población/ventana, dos errores/inestabilidades. No inventar clases ni elegir umbral mirando holdout. Ejecutar ajuste y evaluación cloud; modelo sencillo y reproducible. **Aceptación:** B3-M2, artefacto cloud, configuración, seed/dependencias, ejecución y resultados verificables, decisión justificada y contrato de inferencia entregado a I2. F3-M2. I1 consolida F3 conjunto.

### P2 — inferencia, reenvío, recuperación y ejecución integral (I2)
**Acción:** corrida posterior al ajuste de los modelos, nuevas observaciones/horizonte y cortes compatibles, versionar outputs. F4: mismo input/huella y operación reenviada conserva unicidad, salida válida y puntero; registrar intentos y distinguir nueva versión. F5: salida incompleta/inválida bloqueada, último estado válido preservado, restauración efectiva de versión previa en prueba (dos versiones válidas verificadas, puntero antes/después), antigüedad y BI descriptivo sin rollback; I3 verifica dashboard. F9: un run_id enlaza etapas remotas y referencias a recursos de ajuste, almacenamiento, tablero. **Aceptación:** registros, IDs cloud, B4/B7/B5, salida real publicada, tests negativos y recuperación con entradas/esperado/observado, primer fallo/reintento preservados. F5 no se declara completo hasta comprobación visual de U2. No mock como resultado evaluable.

### U2 — tablero final y F1/F6/F8 (I3)
**Acción:** integrar seis KPI heredados, M1 y M2 con filtros consistentes; observado vs estimado/segmento/experimental, fecha, horizonte, versión, cobertura, corte y antigüedad. F1: dos KPI cálculo independiente de O1, SQL y dashboard mismo corte/filtros/periodo/unidad/tolerancia, segmento control, agregado→detalle, regresión histórica. F6: identidades/perfiles autorizados y restringidos, consultas, totales y exportaciones; probar control negativo sin exponer datos. F5: verificar puntero restaurado, corte BI conservado, selección incompatible muestra «Predicción no disponible» y descriptivo sigue visible. F8: humano del equipo en rol académico simulado realiza dos selecciones reproducibles, justifica acción con KPI y modelo; exportación estática del mismo corte/filtros, no presentar a participante como trabajador real del banco. **Aceptación:** app cloud publicada accesible al evaluador autorizado, evidencia remota y de UI, exportación protegida, B5/B6, dos trazas de decisión (con O1 y modelos). No confiar únicamente en capturas o permisos del propietario de app.

### A1–A3 — monitoreo y F7 (I3 dueño de aceptación; I1 e I2 contribuyen)
- A1 I1: definir métrica medible (frescura/cobertura y cambios de distribución o desempeño al madurar etiquetas), umbral justificado, datos requeridos y acción/responsable. Aceptación: contrato, criterio y escenario de control acordados antes de prueba.
- A2 I2: conectar métrica y alerta al flujo, registro persistente con run_id, sin añadir servicios de pago. Aceptación: ejecución remota, estado, evidencia de condición normal y mecanismo para disparar umbral.
- A3 I3: disparar caso controlado aislado en cloud, verificar que supera umbral y produce alerta verificable vinculada a acción y responsable; registrar observado/esperado, ID y resultado en B5. No cerrar F7 si solo existe definición de alerta.

### E1–E3 — documentación en paralelo, no al final
- E1 I1: portada (equipo, nombres y códigos UNI, sección, caso, plataforma y servicios), capítulo 2, parte M1 capítulo 3, consolidación capítulo 3 y 5, B2, B3 conjunto, índice de 20 indicadores; integrar resultados sin editar cifras de otros. Conservar limitaciones y decisión de uso. Revisar la rúbrica.
- E2 I2: inventario y arquitectura para capítulo 1, capítulo 4 (publicación), B1/B4/B7, README con servicios/permisos/dependencias/parámetros/orden/limpieza segura; mantener registro cloud, entregar formato de ejecución y evidencias a I1/I3. No ejecutar limpieza de recursos necesarios para defensa.
- E3 I3: capítulo 1 continuidad/decisión, parte M2 capítulo 3, capítulo 4 tablero, B5 consolidada y B6, checklist A, enlaces y permisos de evaluación, exportación, decisión y guion de defensa. Los tres entregan filas propias de B5 y evidencias, I3 consolida sin inferir PASS.

### Z1 — cierre (I1 dirige; revisión conjunta)
**Acción:** ensamblar informe desde `docs/informe/` en orden 00–05 (capítulos 03 y 04 unen ambas contribuciones), anexar matrices consolidadas, exportar PDF con herramienta disponible sin costo y alojarlo junto con evidencias completas en servicio cloud autorizado existente; comprobar enlace de evaluación con acceso real antes de las 16:00 y de nuevo al cierre. Si falta acceso, registrar bloqueo, no publicar datos sensibles. Verificar F1–F9, 20 indicadores, matrices B1–B7 y dos formatos adicionales de Anexo B, README reproducible, informe de cinco secciones, acceso y vigencia 14/12, defensa 10 minutos. Congelar versión Git identificable (tag de entrega opcional), identificar versiones cloud y enlaces, preservar evidencia original y sanitizar repo público. **Aceptación:** informe integrado y publicado en servicio cloud con acceso autorizado, repo, dashboard, artefactos y evidencia de ejecuciones; acta de resultados con PASS/PARTIAL/FAIL/BLOCKED y riesgos. Si algo no se logra antes de las 18:00, entregar lo verificable y registrar faltante; no ampliar alcance ni falsear resultados.

## 7. Dependencias y tiempo (PET)

Hoy domingo: en paralelo G0 (I2 accesos, I1 repo, I3 smoke app), G1 y arranque D1/O1/U1. Después del contrato mínimo, P1 y U1 pueden preparar integración de control; D1 es la ruta crítica para ajuste. No esperar hasta mañana para detectar permisos ni para iniciar X0.

| Límite interno | I1 | I2 | I3 |
|---|---|---|---|
| Hoy, primer bloque de 30–60 min desde inicio | Repo, G1, inicio D1 | G0 saldo/grants | G0/U1 cloud app |
| Hoy, siguiente bloque disponible | D1 suficiencia, freeze protocolo | O1/P1 y X0 mínimo | U1 y X0, contrato M2 |
| Lun 07/12 hasta 09:30 | Dataset validado o bloqueo explícito; M1 | X0 completada o causa; P1/O1 | U1 y M2 iniciado según D1 |
| 09:30–11:30 | M1/F3-M1 y A1 | P1/A2, preparar P2 | M2/F3-M2 y U2 |
| 11:30–14:00 | Handoff modelos/datos, reproducir F3 | P2 corrida real/F4/F5/F9 | U2 consumo, F1/F6 |
| 14:00–16:00 | F2/F3, rúbrica y soporte | F4/F5/F9, B4/B7 | F5 visible/F6/F7/F8, exportación |
| 16:00–17:00 | E1 consolidar informe | E2 README y reproducibilidad | E3 checklist y enlaces |
| 17:00–18:00 | Z1 y revisión | Z1 y revisión | Z1 y revisión |

Los horarios son objetivos de coordinación, no estimaciones garantizadas. E1–E3 avanzan como subtareas de documentación del frente activo al cerrar cada componente, no únicamente en su franja. Si D1 no acredita suficiencia temporal, comunicar antes del primer ajuste; I2/I3 avanzan control/publicación y dashboard sin fingir evaluación. Si un servicio no es gratuito o no funciona, usar alternativa compatible autorizada o documentar bloqueo; no convertirlo en gasto. Priorizar integración funcional sobre refinamiento visual. No abrir nuevas características tras las 16:00.

## 8. Matriz de aceptación y rúbrica (sin resultados precargados)

| Prueba | Dueño | Apoyo | Tarjetas | Estado inicial |
|---|---|---|---|---|
| F1 | I3 | I2 | O1,U2 | No ejecutada para examen |
| F2 | I1 | I2 | D1 | No ejecutada para examen |
| F3 | I1 consolida | I3 M2 | M1,M2 | No ejecutada |
| F4 | I2 | I1/I3 | P2 | No ejecutada |
| F5 | I2 | I3 verifica UI | P2,U2 | No ejecutada |
| F6 | I3 | I2 grants | U2 | No ejecutada |
| F7 | I3 | I1 umbral, I2 conexión | A1,A2,A3 | No ejecutada |
| F8 | I3 | Humano del equipo | U2 | No ejecutada |
| F9 | I2 | I1/I3 | P2 | No ejecutada |

| Indicador Anexo C (1 punto cada uno) | Dueño | Tarjeta/evidencia |
|---|---|---|
| C1.1 Versiones/corte PC3-PC4-examen | I2 | O1 B1 |
| C1.2 Dos KPI y exploración multidimensional | I3 | U2 F1 |
| C1.3 Corrección histórica y perfiles heredados | I3 | O1/U2 F1/F6 |
| C2.1 Unidad/instante/horizonte/objetivo | I1 | G1/D1/M1/M2 |
| C2.2 Datos versionados, calidad, fuentes, linaje | I1 | D1 B2 |
| C2.3 Inclusión/exclusión temporal | I1 | D1 F2 |
| C2.4 Particiones temporales | I1 | D1 F2/F3 |
| C3.1 M1 entrenado cloud | I1 | M1 |
| C3.2 M2 ajustado cloud y elección | I3 | M2 |
| C3.3 Referencias equivalentes | I1 | M1/M2 F3 |
| C3.4 Métricas, cobertura, errores por segmento | I1 | M1/M2 B3 |
| C3.5 Decisiones de uso verificables | I3 | M1/M2/U2 B6 |
| C4.1 Inferencia versionada, reenvío e integral | I2 | P2 F4/F9 |
| C4.2 Bloqueo y recuperación | I2 | P2/U2 F5 |
| C4.3 Permisos efectivos | I3 | U2 F6 |
| C4.4 Monitoreo y alerta | I3 | A1/A2/A3 F7 |
| C5.1 Tablero observado y modelos diferenciados | I3 | U2 |
| C5.2 Decisión reproducible | I3 | U2 F8 |
| C5.3 Repositorio y evidencias F1–F9 | I1 | E1/E2/E3/Z1 |
| C5.4 Defensa, límites y condiciones | I1 | Z1, los tres |

El resultado propuesto de PC4 (19/20) no se transfiere a esta rúbrica. Cada indicador nuevo requiere su propia evidencia. Puntuar 1/0.5/0 según consigna y observación real, no según porcentaje de avance.

## 9. Matrices y entregables de la consigna

| Matriz | Dueño de consolidación | Campos mínimos (según p.9) |
|---|---|---|
| B1 Continuidad | I2 | Entregable, versión, corte, cambio, criterio, resultado, evidencia |
| B2 Disponibilidad temporal | I1 | Campo, fuente, unidad, fecha negocio/disponible, instante, corte, inclusión |
| B3 Comparación | I1 (I3 aporta M2) | Modelo/referencia, ventana, población, métrica, umbral, valor, segmento, n, ejecución, decisión |
| B4 Publicación | I2 | Operación, corte, versión modelo, candidato/publicado, ejecución, acción, evidencia |
| B5 Aceptación | I3 (todos aportan) | F1–F9, entorno/recurso, entradas, esperado, observado, estado, intento, enlace |
| B6 Decisión | I3 | Usuario, KPI, resultado modelo, corte, filtros, umbral/regla, acción, responsable, límite |
| B7 Trazabilidad cloud | I2 | Etapa, servicio/recurso, identidad, ID, versión entrada/salida, estado, evidencia |

Seis etapas de p.2: ingesta/almacenamiento I1; ETL/ELT y capa analítica I2 (I1 prepara PIT); datos modelado I1; entrenamiento/evaluación I1 M1 e I3 M2; inferencia/publicación I2; tablero/pruebas/entrega I3 con los tres. Registrar formato de informe (artefacto o prueba, corte/versión, resultado/estado, evidencia) y formato ejecución cloud (etapa, servicio/recurso, ID, corte/versión, enlace autorizado). I1 e I2 consolidan respectivamente. E3 verifica Anexo A. Las contribuciones individuales son insumo temporal, no un segundo registro oficial. Dueños consolidan una única matriz final por tipo y verifican duplicados/conflictos; B5 distingue prueba/intento/entorno, B7 etapa/ejecución. I1/I2/I3 aportan todas las filas necesarias a los dueños aunque no exista plantilla individual específica. Antes del cierre verificar que no falten filas ni discrepancias; no editar consolidados en paralelo. No duplicar evidencia si un índice único exportable cubre campos y permite localizar cada prueba.

Defensa máxima 10 minutos (p.8): continuidad/trazabilidad 2 min (I2/I3); disponibilidad temporal y ambos modelos 3 min (I1/I3); inferencia/fallo/recuperación 3 min (I2); tablero/decisión/límites 2 min (I3). Evidencias grabadas o registradas para operaciones lentas, enlaces verificables y credenciales protegidas. Los tres conocen la solución integrada.

## 10. Cierre y handoff por tarjeta

```text
ID / propietario / rama / PR / SHA:
Estado de trabajo / resultado de aceptación:
Cambios y contrato usado:
Comandos o consultas reproducibles:
Recurso cloud / rol / run_id o QID / fecha / corte / versiones:
Entrada / esperado / observado / primer fallo y reintentos:
Evidencia autorizada (índice sanitizado en repo):
Consumo observado / presupuesto restante verificado por I2 si aplica:
Limitaciones y siguiente dependencia:
Revisor / fecha:
```

No añadir campos inventados. No publicar enlaces de acceso sensible o QID si el propietario no autoriza; guardar referencias completas en cloud restringido. Todos los resultados inicialmente pendientes de ejecución. En caso de discrepancia, prevalece la evidencia real y el PDF; actualizar contrato o tarjeta con revisión, no cambiar el criterio para maquillar un resultado.
