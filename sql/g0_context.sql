-- G0: inspección de contexto. Ejecutar individualmente con identidad propia.
-- Mantener resultados privados. No habilita ni modifica recursos.
SELECT CURRENT_ACCOUNT(), CURRENT_REGION(), CURRENT_USER(), CURRENT_ROLE(), CURRENT_WAREHOUSE();
SHOW WAREHOUSES LIKE 'WH_PC4';
SHOW DATABASES LIKE 'PC4_G9_R20261206T160021';
-- I2 valida saldo, vigencia, facturación y grants antes de autorizar cómputo.
-- Pruebas de lectura y escritura aislada se redactan con nombres reales tras G0; nunca sobre baseline.
