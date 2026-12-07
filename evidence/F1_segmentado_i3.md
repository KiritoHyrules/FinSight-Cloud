# F1 segmentado · comprobación efectiva de I3

El 2026-12-07 a las 16:24:36 UTC, I3 ejecutó una comprobación de solo lectura
con `R_AUDITOR`, roles secundarios desactivados y `WH_PC4`. Se consultó
`V_AG_AHORRO_CORTE_ACL` en el esquema analítico de PC4 para C1/C2,
`period_1`, meses 11–12 y el segmento de control
`SIM_SEG_type_2_category_2`. El recálculo condicionó la población **antes**
de agregar el ahorro, por corte, período, mes, segmento y `AUTH_SEGMENT_ID`.

| Observación | C1 | C2 |
|---|---:|---:|
| Meses visibles para el segmento, de 2 esperados | 0 | 0 |
| Ámbitos autorizados del segmento, de 1 esperado | 0 | 0 |
| Pares elegibles en la ejecución ACL | 0 | 0 |

Resultado `BLOCKED`. Los KPI quedaron nulos. El diagnóstico posterior
encontró cero filas visibles en `V_AG_AHORRO_CORTE_ACL` antes de filtrar el
segmento y cero cortes C1/C2 en `V_PC4_KPI_CORTE_ACL`. La sesión pudo consultar
ambas vistas. El siguiente paso requiere que
I2 confirme qué identidad o relación efectiva debe habilitar el segmento para
el consumidor, y después conciliar K03/K04 con el oráculo, la pantalla y el
CSV en ese mismo ámbito. Se preserva el resultado histórico de F1 para
ámbito completo. La consulta e identidad son localizables por fecha y
etiqueta `FIN-F1-SEGMENTED-ACL-I3` en el historial restringido de Snowflake.

## Reintento con el rol de PC4

El 2026-12-07 a las 17:07:00 UTC, I3 activó `R_BI_ANALYST` como rol primario,
con roles secundarios deshabilitados en `WH_PC4`. Las vistas de PC4 aplican
la ACL de segmento según `CURRENT_ROLE()`. La clave gobernada de V habilitó
los meses 11 y 12 en C1 y C2 y se mostró como `SIN_SEGMENTO`. El recálculo
filtró esa clave en `V_DETALLE_AHORRO_ACL` antes de agrupar y formar pares.

En cada corte conciliaron los dos agregados mensuales con el detalle
protegido, y K03/K04 coincidieron entre el emparejamiento mensual y el
oráculo por agregación condicional, con tolerancia absoluta `1e-6`.
La verificación SQL de V dio `PASS`. Los valores precisos, los denominadores
pequeños, la identidad y el QID quedan en el historial restringido con
la etiqueta `FIN-F1-V-ACL-I3`.

Los agregados de `V_PC4_KPI_CORTE_ACL` bajo `R_BI_ANALYST` difirieron de la
referencia global sin ACL en ambos cortes. Cada referencia queda vinculada
a su población. F1 segmentado se registra como `PARTIAL`: quedan por
conciliar la pantalla y el CSV con el mismo corte, período y ámbito V.
`F1_KPI_RECON` está documentado como consumidor de ámbito completo.
