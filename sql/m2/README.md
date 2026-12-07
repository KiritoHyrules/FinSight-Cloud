# Interfaz de ahorro para M2

La versión inicial reutiliza `m1-liab-v1` en `DEV_I1`. No carga ni copia datos.
`V_M2_SAVINGS_INPUT_V1` expone solo `entity_key`, `cohort_id`, `relative_month`
y `savings_index`, al grano entidad × cohorte × mes. La clave es el seudónimo
del origen: la puerta de ingesta verifica que no aparezca en más de una cohorte,
así que no permite enlazar un cliente entre cohortes. Un mes sin fila y un valor
nulo no equivalen a un cero observado.

| Fase habilitada | Cohortes | Meses visibles | Uso |
|---|---|---|---|
| `BUILD` | 1–5 | 1–11 | Construcción de ventanas y ajuste de la segmentación |
| `VALIDATION` | 7 | 9–11 | Validación retrospectiva sin reajustar una vez congelada la decisión |

El corte ordinal `m2-savings-ordinal-v1` se describe en
`V_M2_SAVINGS_METADATA_V1`: versión, alcance, población fuente esperada y filas
visibles esperadas por cohorte, tomadas de los agregados previos del extracto.
La población elegible de M2 no es el total fuente: depende de tener los tres
meses consecutivos de la ventana con valores observados, incluido el cero.
Las cohortes 6, 8 y 9 quedan fuera. `period_9` es el `TEST` reservado de M1 y no
se abre en esta versión. Abrirlo exige dos condiciones, en este orden: la
evaluación reservada de M1 completada y, después, el artefacto y el protocolo de
M2 congelados. No exige terminar la evaluación final de M2: esperar eso haría
circular la dependencia, porque M2 necesita esos datos para evaluarse. La
apertura se hace con una interfaz versionada e independiente
(`m2-savings-ordinal-v2`) y autorización explícita, nunca ampliando la vigente
por cambio in situ.

## Verificación y acceso

Antes de desplegar se ejecuta `00_preflight.sql`, que es de solo lectura y usa
solo metadatos: registra el rol efectivo y sus privilegios sobre `DEV_I1` para
no pedirle a I2 un `CREATE VIEW` que ya existe. Si faltara, el propio despliegue
falla con un error explícito. Ningún archivo de `sql/m2/` emite `GRANT`, crea
roles ni cambia privilegios.

I1 despliega `10_savings_interface.sql` y ejecuta
`20_verify_savings_interface.sql` solo tras confirmar alcance y costo cero.
No habilitar consumo si no coinciden la estructura, las seis poblaciones
esperadas, la unicidad, el alcance, la huella de contenido y la auditoría de
grants.

La huella de contenido compara los agregados que el manifiesto registró en la
carga (filas, entidades, nulos, ceros, suma) contra lo que la tabla contiene
hoy. Un `SHA256` registrado demuestra qué se registró, no que una tabla mutable
siga igual; por eso la correspondencia se mide sobre el contenido.

La auditoría de grants existe porque `COPY GRANTS` conserva todo permiso previo,
incluidos los que no queremos. La regla es explícita: sobre las dos vistas solo
puede figurar el rol propietario, y cualquier otro otorgante detiene la
publicación y va a I2 para que lo revoque. Este repositorio no revoca por su
cuenta.

El despliegue es idempotente y siempre gana: usa `OR REPLACE SECURE VIEW`, que
en Snowflake equivale a un `DROP` + `CREATE` atómico, con `COPY GRANTS` para no
revocar por accidente el `SELECT` que ya tenga el rol consumidor. Nunca se usa
`IF NOT EXISTS`: dejaría viva una vista previa permisiva y serviría filas fuera
del alcance autorizado. La auditoría de alcance cuenta `NULL` como violación
(`NOT COALESCE(...)`), no como incógnita.

I2 confirma el rol exacto de I3 y gestiona el mínimo indispensable:
`USAGE` en la base y el esquema `DEV_I1` y `SELECT` en **estas dos vistas**
exclusivamente. Nada de staging, etiquetas, métricas ni evidencias. I3 verifica
con su propia identidad el acceso positivo a las dos vistas y la ausencia de
privilegios nuevos sobre objetos internos.


## Protocolo por acordar con I3

Propuesta inicial: una asignación por entidad, cohorte y mes de asignación;
usar `[m−2, m−1, m]` para nivel, cambio y dispersión. Para la comparación
entre cohortes, proponer `m=11` como ancla común y justificar cualquier otra
selección antes de evaluar. Excluir y contar ventanas incompletas sin imputar.
La evaluación posterior debe usar el mismo artefacto, parámetros y reglas
versionadas. Mide estabilidad entre poblaciones, no seguimiento de clientes;
no requiere abandono ni una etiqueta supervisada.
