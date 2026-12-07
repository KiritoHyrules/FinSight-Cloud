# pipeline

I2 · P1/X0/P2/A2. Flujo parametrizado, preparación, inferencia, candidato, validación y publicación; run_id; reenvío, bloqueo, restauración, alerta y pruebas aisladas. Promoción controlada. Pendiente G1.

G1 define interfaz de scoring y consumidor; P1/X0 prueban el mismo esquema con datos de control. Validar explícitamente claves y cobertura; separar clave lógica de operation_id y run_id, serializar publicación, conservar histórico. Preparar dos publicaciones válidas en TEST aislado, bloquear una inválida y restaurar versión previa con punteros antes/después y descriptivo intacto. Reenvío idéntico no muta salida ni puntero.
