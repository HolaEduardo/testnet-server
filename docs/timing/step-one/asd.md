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
- **Paso 4 (Infraestructura Automática):** El usuario otorga permisos administrativos a Eva en **al menos 4 nubes (Amazon, etc.)**. Eva levanta automáticamente las instancias de signers y guardianes institucionales, solicita las wallets a los servidores y despliega los contratos core.
- **Seguridad JWT (Memory Burning):** Eva crea las wallets de deploy guardando en memoria un token JWT (Nombre Institución + Aleatorio + Nombre IA + UID). Tras el deploy, el estado del JWT se limpia, perdiéndose para siempre y "quemando" la wallet. Físicamente existirá, pero requeriría un ataque de fuerza bruta en un sistema protegido, y su única autorización es sobre el contrato de deploy (no puede alterar lo existente).

---

## II. ARQUITECTURA DE CAPAS Y NIVELES DE CONSENSO

### Layer 0: Capa Master Humana (Recuperación y Deploy Permanente)
Es la autoridad final de recuperación. Si se pierden estas claves, se pierde la recuperación del sistema.
- **Participantes:** 3 Guardianes Humanos (Recovery Master). Consenso **3/3**.
- **Permisos:** Restauración de guardianes digitales y signers, inicio/pausa de sistema, destrucción o creación de instancias.
- **Mecanismo Físico de Recuperación ("The Vault Protocol"):**
    1. **Script de Desencriptación:** Instalado en un computador dentro de una **bóveda bancaria sin internet (Air-gapped)**. El computador debe estar sellado al ser implementado.
    2. **Auditoría:** Se verifica la procedencia del fabricante y el hash del sistema operativo. El proceso y el código son auditados por comités técnicos de Qorum y de la institución.
    3. **Generación de Secreto:** El programa crea un secreto aleatorio. Los encargados escanean un QR que guarda el secreto encriptado en un hardware especializado (offline).
    4. **Custodia en Bóvedas Únicas:** El dispositivo de hardware se guarda en una bóveda única y especializada. Se registra la huella digital y/o sistema biométrico de los 3 custodios.
    5. **Mecanismo de Re-autenticación:** Para desencriptar e iniciar la recuperación, los 3 deben firmar biométricamente. El sistema genera un QR que se escanea con la app móvil para re-logear al usuario afectado (vía Biometría + SMS/Email OTP).

### Layer 1: Logs y Alertas Offchain (Lógica de Aviación)
- **Participantes:** 3 Servidores de monitoreo con acceso a llaves SSL. Consenso **3/3**.
- **Seguridad:** Desencriptan información entre servidores, filtran tráfico de red para detectar patrones de hackeo y fallas de sistema.
- **Acción (El Disparador):** Al confirmar una incidencia mediante lógica de computadores de a bordo, disparan automáticamente alertas que miden el ratio de peligro y avisan a los Guardianes Digitales (Layer 2.2).

### Layer 2: Infraestructura Digital (Signers y Guardianes)

#### 2.1 Evas (Deployer)
- **Consenso:** 3/3 para el deploy autónomo de infraestructura.

#### 2.2 Capa de Recuperación Automática (Guardianes Digitales)
- **Participantes:** 6 Servidores (3 Sublayer Institucional + 3 Qorum).
- **Consenso:** **6 de 6** (3/3 por cada sub-layer de guardianes para garantizar el umbral mínimo).
- **Flujo de Acción:** Verifican la información proveniente de los 3 servidores de logs de Layer 1 antes de ejecutar recoverys automáticos y/o despliegue de nuevas instancias.
- **Propósito:** Recuperar el sistema de fallas de forma autónoma y rotar signers en emergencia.

#### 2.3 Signers Digitales (Transaccionales Root)
- **Participantes:** 8 Servidores autorizados:
    - **Sublayer Qorum:** 4 Signers (Consenso 3/4).
    - **Sublayer Institucional:** 4 Signers (Consenso 3/4).
- **Consenso Total:** 6 de 8.

---

## III. PROTOCOLO DINÁMICO DE TRANSACCIONES (18/24 VOLUNTADES)

Las transacciones críticas (> $50,000 USD) se gestionan mediante contratos **Factory** que instancian procesos dinámicos de firma.

### 1. Capa Humana Total (6 de 8)
- **Sublayer Solicitud (3/4):** 1 publica, firma y firman otros 2 signers (Pool de 4). Billeteras rotativas con permisos por transacción.
- **Sublayer Autorización (3/4):** 3 autorizan el cierre (Pool de 4). Billeteras rotativas independientes.

### 2. El Ciclo de 18 Firmas (Maker-Checker)
Cada movimiento de fondos se divide en dos bloques de firmas vinculados al "Root Multisig" digital:

- **Etapa de Creación / Proposición (9/12):**
    - 6 Signers Digitales (Layer 2.3).
    - 3 Humanos de Solicitud (Pool de 4).
- **Etapa de Autorización / Cierre (9/12):**
    - 6 Signers Digitales (Layer 2.3 - Re-confirmación).
    - 3 Humanos de Autorización (Pool de 4).

---

## IV. PROTOCOLOS DE ESTADO DE EXCEPCIÓN (CONSENSO EXTREMO)

### 1. Protocolo de Bloqueo Preventivo (Trigger Layer 1)
- **Caso:** Cuando los 3 servidores de logs detectan una discrepancia de consenso o un patrón de ataque biológico/digital.
- **Acción:** Inhabilitan automáticamente todas las Factorys Transaccionales. El capital queda "congelado en el tiempo".
- **Restauración:** Requiere Consenso 11/11 o Consenso 3/3 Físico.

### 2. Protocolo 11/11: Restauración Remota Digital
- **Caso:** Falla crítica de servidores o necesidad de resetear infraestructura sin acceso a la bóveda física.
- **Participantes:** 8 Signers Digitales (Root) + 3 Guardianes Humanos (Layer 0).
- **Consenso:** 11 de 11 (Tolerancia Cero).
- **Poder:** Permite re-instanciar las capas 2 y 3, moviendo el estado soberano a nuevos servidores.

### 3. Protocolo de Destrucción (Root Delete)
- **Caso:** Cierre de relación institucional o migración mayor.
- **Protocolo:** Consenso 11/11 para ejecutar la auto-destrucción de las factorys y el sellado final del ReserveBank.

---

## V. LÓGICA DE PROGRAMACIÓN (CLASES CORE)

### Clase `EvaDeploy`
Responsable del despliegue inicial. Valida el umbral mínimo (3) para evitar errores 500 y despliega la `DeployFactory`.

### Clase `DeployRecuperación`
Hereda de la Factory de Eva. 
- **Validación:** Su constructor valida múltiples arrays de signers: `guardian_human_signers` (3/3) y `guardian_digital_signers` (6/6).
- **Habilitación:** Incluye el flujo donde Eva, tras verificar que las personas del cliente pasan el KYC/AML, entrega los permisos a estos contratos de recuperación.

### Clase `CapadeCreaciondeTransaccion`
Gestiona la lógica dinámica por transacción. Verifica que cada capa cumpla con el `min_threshold = 3` antes de permitir cualquier operación. Bloquea automáticamente transacciones > 50,000 que no cumplan el ratio de los 18 firmantes.

---

**"La seguridad no reside en una llave, sino en la imposibilidad matemática de alinear 18 voluntades sin la legitimidad del protocolo."**
