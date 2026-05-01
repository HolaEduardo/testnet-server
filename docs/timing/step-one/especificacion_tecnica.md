# ESPECIFICACIÓN TÉCNICA MAESTRA: PROTOCOLO LINEAR QUORUM (VERSIÓN INTEGRAL MATTER)

Esta especificación es el documento técnico definitivo de Linear Quorum. Integra la lógica de despliegue, la infraestructura de capas y la gobernanza transaccional, respetando cada detalle, validación y secuencia definida en el diseño original.

---

## I. GÉNESIS 0: EL PROTOCOLO DE NACIMIENTO AUTÓNOMO

El proceso de creación de una instancia institucional está diseñado para ser soberano y no depender de ninguna intervención humana externa una vez iniciado.

### 1. Eva Intelligence: El Consenso de las 3 Identidades
Para "validar o refutar" al cliente, Eva opera con **3 identidades distintas ("3 Yo")** que realizan validaciones cruzadas. Estas identidades (Eva <Nombre_Representativo>) aplican un criterio de consenso para depurar la información del cliente.
- **Filtro de Integridad:** Se analiza el historial de corrupción (dentro o fuera del sistema) y lavado de activos (AML). Si el cliente o sus signers no pasan este filtro, la solicitud es rechazada.
- **Consecuencia de Riesgo:** El cliente tiene hasta **3 oportunidades** para rotar a las personas designadas; si ninguna pasa el ratio de riesgo, la solicitud se cierra permanentemente **sin devolución del pago**.

### 2. Secuencia de Despliegue (Pasos 1 a 4)
- **Paso 1 (Solicitud):** El cliente elige un plan y proporciona **3 correos electrónicos** para invitaciones y **1 dominio**. Las Evas verifican el dominio y las reglas de contenido antes de autorizar el contrato "Deploy", instanciando el subdominio `institucion.qorum.cl` vía Cloudflare.
- **Paso 2 (KYC y Wallet):** Los signers reciben un OTP. El sistema asigna Smart Wallets. Se ejecuta el entrecruzamiento de información por lavado de activos.
- **Paso 3 (Parámetros):** Los usuarios definen los parámetros específicos de los contratos seleccionados.
- **Paso 4 (Infraestructura Automática y Designación de RRHH):** El usuario otorga permisos administrativos a Eva en **al menos 4 nubes (Amazon, etc.)**. 
    - Eva levanta las instancias de signers y guardianes institucionales.
    - **Designación de RRHH:** Eva asigna la **Wallet de Moderador de RRHH** institucional, otorgándole el **Power Multisig** para setear y moderar los contratos de roles (`RolesContract`).
    - Eva solicita las wallets a los servidores y despliega los contratos core.
- **Seguridad JWT (Memory Burning):** Eva crea las wallets de deploy guardando en memoria un token JWT (Nombre Institución + Aleatorio + Nombre IA + UID). Tras el deploy, el estado del JWT se limpia, perdiéndose para siempre y "quemando" la wallet.

---

## II. ARQUITECTURA DE CAPAS Y NIVELES DE CONSENSO

### Layer 0: Capa Master Humana (Recuperación y Deploy Permanente)
Es la autoridad final de recuperación. Si se pierden estas claves, se pierde la recuperación del sistema.
- **Participantes:** 3 Guardianes Humanos (Recovery Master). Consenso **3/3**.
- **Permisos:** Restauración de guardianes digitales y signers, inicio/pausa de sistema, destrucción o creación de instancias.
- **Mecanismo Físico de Recuperación ("The Vault Protocol"):**
    1. **Script de Desencriptación:** Instalado en un computador dentro de una **bóveda bancaria sin internet (Air-gapped)**.
    2. **Auditoría:** Se verifica el fabricante y el hash del SO. El proceso es auditado por comités técnicos de Qorum y de la institución.
    3. **Generación de Secreto:** El programa crea un secreto aleatorio guardado en hardware especializado offline.
    4. **Custodia Distribuida:** El hardware se guarda en bóvedas únicas. Se requiere firma biométrica de los 3 custodios para activar la recuperación.

### Layer 1: Logs y Alertas Offchain (Lógica de Aviación)
- **Participantes:** 3 Servidores de monitoreo con acceso a llaves SSL. Consenso **3/3**.
- **Acción (El Disparador):** Al confirmar una incidencia, disparan automáticamente alertas a los Guardianes Digitales (Layer 2.2).

### Layer 2: Infraestructura Digital (Signers y Guardianes)

#### 2.2 Capa de Recuperación Automática (Guardianes Digitales)
- **Participantes:** 6 Servidores (3 Sublayer Institucional + 3 Qorum).
- **Consenso:** **6 de 6** (3/3 por cada sub-layer).
- **Flujo de Acción:** Verifican los logs de Layer 1 antes de ejecutar recoverys automáticos y/o despliegue de nuevas instancias.

#### 2.3 Signers Digitales (Transaccionales Root)
- **Participantes:** 8 Servidores (4 Qorum + 4 Inst). Consenso **6/8**.

---

## III. GOBERNANZA EJECUTIVA Y SOBERANÍA INSTITUCIONAL

La institución es soberana y no depende de Linear Quorum para gestionar su personal administrativo a través del `RolesContract`.

### 1. La Wallet de Recursos Humanos (Moderador)
Recibe el poder moderador para setear y rotar roles operativos (Layer 3).
- **Acción Administrativa:** Cada cambio requiere un **Triple Consenso (3/3)**: Firma RRHH + Firma Red + Firma Presidente.

### 2. El Presidente (Wallet Admin Institucional)
Máxima autoridad de validación administrativa.
- **3er Autorizador:** Su firma es obligatoria para cambios de configuración en el `RolesContract`.
- **Contrapeso:** Indispensable para rotar la wallet de RRHH.

### 3. La Mesa Directiva (Board Role)
- **Función:** Único grupo con potestad de **Votación Delegada** para sustituir al Presidente. 
- **Soberanía Ejecutiva:** Permite a la institución renovar su alta dirección de forma interna y onchain.

---

## IV. PROTOCOLO OPERATIVO: TERCERIZACIÓN DE LA CONFIANZA

### 1. Estructura de Roles y Subroles (Layer 3)
- **Maker (Solicitante):** Pool de 4 humanos (Consenso 3/4). Crea la propuesta.
- **Checker (Autorizador):** Pool de 4 humanos (Consenso 3/4). Valida el cierre.

### 2. Lógica de Validación Pre-Autorización (Check Atómico)
Antes de procesar cualquier firma en un contrato de transferencia instanciado por la Factory, el sistema ejecuta:
1. **Verificación de Rol:** El contrato consulta el `RolesContract`: `checkRole(msg.sender, ROLE_NAME)`. Si no tiene el rol activo, la transacción se revierte.
2. **Regla de No-Colusión:** El sistema prohíbe por código que el Maker sea el mismo que el Checker en una misma transacción.
3. **Actualización en Tiempo Real:** Si RRHH revoca un rol, las firmas de esa wallet fallan instantáneamente en todas las transacciones dinámicas.

### 3. El Consenso de 18 de 24 Voluntades
- **Etapa Maker (9/12):** 6 Signers Digitales + 3 Humanos Solicitantes.
- **Etapa Checker (9/12):** 6 Signers Digitales + 3 Humanos Autorizadores.

---

## V. PROTOCOLOS DE ESTADO DE EXCEPCIÓN (CONSENSO EXTREMO)

### 1. Protocolo de Bloqueo Preventivo (Trigger Layer 1)
Inhabilita Factorys Transaccionales ante hackeo detectado por los logs. Restauración vía 11/11 o 3/3 Físico.

### 2. Protocolo 11/11: Restauración Remota Digital
- **Consenso:** 8 Signers Digitales + 3 Guardianes Humanos de Layer 0.
- **Poder:** Resetear o re-instanciar el sistema sin entrar a la bóveda.

### 3. Protocolo de Destrucción (Root Delete)
Consenso 11/11 para auto-destrucción y sellado final del ReserveBank.

---

## VI. LÓGICA DE PROGRAMACIÓN (CLASES CORE)

### Clase `EvaDeploy`
Valida el `min_threshold = 3` y despliega la `DeployFactory`.

### Clase `DeployRecuperación`
Hereda de Factory. Valida arrays de signers: Humanos (3/3) y Digitales (6/6). Habilita permisos tras el visto bueno de Eva (KYC/AML).

### Clase `CapadeCreaciondeTransaccion`
Check de rol pre-ejecución. Bloquea montos > 50,000 sin el ratio de 18 voluntades.

---

**"La soberanía institucional reside en la capacidad de la organización para auto-regular sus mandos sin intervención de terceros."**

MIN_CONSENSUS = 3
min_nodos_x_sublayer = (X < MIN_CONSENSUS) ? False : True
min_sublayers_x_layer = (X < MIN_CONSENSUS) ? False : True
min_layers = (X < MIN_CONSENSUS) ? False : True