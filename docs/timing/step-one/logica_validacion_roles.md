# LÓGICA DE VALIDACIÓN DE ROLES EN CONTRATO ESPECÍFICO

Este mecanismo asegura que ninguna firma sea válida si la wallet no posee el rol jerárquico correspondiente en el `RolesContract`.

---

## 1. DEPENDENCIA DE VALIDACIÓN
Cada contrato de transferencia instanciado por la Factory mantiene una referencia inmutable a la dirección del **RolesContract** de la institución. No puede actuar de forma aislada sin consultar la "fuente de verdad" de los roles.

## 2. SECUENCIA DE VERIFICACIÓN PRE-AUTORIZACIÓN

Cuando una wallet intenta realizar una acción en la instancia de transacción, el contrato ejecuta los siguientes pasos técnicos obligatorios:

### A. Validación Etapa Maker (Propuesta de Transacción)
1.  El usuario llama a la función de creación o proposición de la transferencia.
2.  **Consulta de Rol:** El contrato operativo consulta al `RolesContract` mediante la función `checkRole(msg.sender, ROLE_MAKER)`.
3.  **Resultado:** 
    - Si es **nulo o falso**, la transacción se revierte (`revert`) con error de permisos.
    - Si es **verdadero**, permite registrar la propuesta y el sistema comienza a recolectar el **consenso 3 de 3** inicial para habilitar la etapa de firma digital (Maker).

### B. Validación Etapa Checker (Autorización y Cierre)
1.  La transacción se encuentra en estado `PROPOSED` y bloqueada.
2.  El usuario autorizado intenta firmar la autorización final.
3.  **Check de Rol Jerárquico:** El contrato llama al `RolesContract`: `checkRole(msg.sender, ROLE_CHECKER)`.
4.  **Verificación de No-Colusión (Separación de Funciones):** El contrato verifica por código que la wallet del Autorizador no sea la misma wallet que inició la propuesta (Maker).
5.  **Resultado:** Solo si ambas validaciones pasan, el contrato suma la firma al pool de las **18 de 24 voluntades**.

---

## 3. BENEFIICOS DE LA SOBERANÍA TÉCNICA E INSTITUCIONAL

*   **Moderación Autónoma:** La institución no depende de Linear Quorum para asignar, rotar o revocar permisos. Lo hace a través de su propia **Wallet de RRHH (Moderadora)**.
*   **Actualización en Tiempo Real:** Si Recursos Humanos revoca un rol en el `RolesContract` central, todas las transacciones dinámicas (aunque ya estén creadas) dejarán de aceptar firmas de esa billetera de forma inmediata.
*   **Seguridad de Capa 3:** Asegura que solo el personal con la autoridad administrativa vigente pueda participar en el movimiento de capitales, independientemente de que posean una llave física en el multisig.

---

**"El rol es la identidad administrativa que precede a la firma técnica."**
