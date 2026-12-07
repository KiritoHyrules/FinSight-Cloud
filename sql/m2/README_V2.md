# Interfaz reservada M2 — versión 2

Independiente de la V1. **No reemplaza ni amplía** `V_M2_SAVINGS_INPUT_V1` ni
`V_M2_SAVINGS_METADATA_V1`: un consumidor de V1 no ve ningún cambio.

## Qué expone

`V_M2_SAVINGS_INPUT_V2` — exactamente cuatro columnas al grano entidad × cohorte ×
mes: `entity_key`, `cohort_id`, `relative_month`, `savings_index`. Solo `period_9`
(cohorte 9), meses 9–11. El mes 12 queda fuera por construcción y las otras
cohortes no están en la lista blanca.

`V_M2_SAVINGS_METADATA_V2` — versión del dataset, corte `m2-savings-ordinal-v2`,
fase `RESERVED_FINAL_EVALUATION`, rango de meses, y población esperada: 89 361
entidades, 1 016 010 filas fuente de la cohorte, 263 939 filas visibles en la
ventana. Si el manifiesto no coincide con `m1-liab-v1` (hash `81070218…56d1`), las
dos vistas devuelven cero filas.

Las cifras de población salen del extracto ya medido: `period_9` meses 9–11 tiene
263 939 filas, 89 361 entidades distintas, 0 nulos, 7 871 ceros y suma
837 433.9945.

## Condiciones de despliegue

Este archivo **no se despliega** hasta que existan las dos cosas, en este orden:

1. **Congelamiento de M2 por I3**: `config_hash`, identidad del artefacto,
   parámetros, referencia y criterio de evaluación fijados antes de TEST.
2. **Autorización explícita de I2 para nuestro despliegue y cómputo S/0.** La
   autorización de evaluación que I3 tenga no sustituye la autorización de
   despliegue de I1.

Si falta cualquiera de las dos, el cambio queda preparado y sin desplegar.

## Verificación

`31_verify_savings_interface_v2.sql`, en este orden: estructura (4 columnas, orden
y tipos), `IS_SECURE` de las dos vistas V2, población y correspondencia con el
manifiesto, huella de contenido de staging, auditoría de grants efectivos y
alcance (cero filas fuera de cohorte 9 / meses 9–11, con `NULL` contado como
violación).

Sobre las vistas V2 solo puede figurar el rol propietario antes de habilitar
consumo; después, exactamente `SELECT` para `R_AUDITOR`. Cualquier otro otorgante
detiene la publicación y lo revoca I2. Este directorio no emite `GRANT`.

## Qué no se expone

Etiquetas, `M1_STG_SAVINGS`, resultados reservados de M1, evidencias de
evaluación, y cualquier cohorte distinta de 9 o mes fuera de 9–11. Tampoco se
abre nada de V1: la evaluación final de M2 corre una sola vez con el artefacto
congelado por I3, y esa ejecución es de I3, no de I1.

## Estado

**Desplegada y verificada como interfaz** el 2026-12-07, con la autorización de I2 registrada
en Issue #4: `period_9` meses 9–11, 263 939 filas visibles y 89 361 entidades, ambas vistas
`SECURE`, unicidad y alcance en cero, huella de contenido idéntica al manifiesto, y `SELECT`
exclusivo al rol consumidor con auditoría que muestra solo ese grant más el `OWNERSHIP` del
propietario. `V1` quedó intacta.

El congelamiento de M2 está verificado en lo que se puede verificar: los dos `code_sha256` de
`frozen_fit_v1.sql` y `frozen_validate_v1.sql` coinciden exactamente, y la identidad, el
criterio, la referencia, la métrica y el `period_9_guard` son consistentes. El `config_hash`
declarado (`bbd2d792…`) **no es recomponible** desde el JSON publicado porque la regla de
canonicalización no está publicada; se solicita a I3 y se conserva el JSON con su SHA-256
como evidencia complementaria de integridad. No se regenera el hash ni se tocan parámetros.

La **evaluación final reservada no se ejecutó**. Es de I3, con el artefacto congelado, una
sola vez y sin recalibrar.
