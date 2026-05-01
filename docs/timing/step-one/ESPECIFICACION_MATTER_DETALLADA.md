# ESPECIFICACIÓN TÉCNICA MAESTRA: PROTOCOLO LINEAR QUORUM (VERSIÓN INTEGRAL MATTER)

Esta especificación documenta el diseño sistémico de Linear Quorum, integrando la arquitectura de capas, los flujos de despliegue (Génesis) y la lógica dinámica de transacciones sin simplificaciones, respetando cada detalle, validación y secuencia definida en el pseudocódigo original.

---

## I. GÉNESIS 0: EL PROTOCOLO DE NACIMIENTO AUTÓNOMO

El proceso de creación de una instancia institucional está diseñado para ser soberano y no depender de ninguna intervención humana externa una vez iniciado.

### 1. Eva Intelligence: El Consenso de las 3 Identidades
Para "validar o refutar" al cliente, Eva opera con **3 identidades distintas ("3 Yo")** que realizan validaciones cruzadas. Estas identidades (Eva <Nombre_Representativo>) aplican un criterio de consenso para depurar la información del cliente.
- **Filtro de Integridad:** Se analiza el historial de corrupción (dentro o fuera del sistema) y lavado de activos (AML). Si el cliente o sus signers no pasan este filtro, la solicitud es rechazada.
- **Consecuencia de Riesgo:** El cliente tiene hasta **3 oportunidades** para rotar a las personas designadas; si ninguna pasa el ratio de riesgo, la solicitud se cierra permanentemente **sin devolución del pago**.

### 2. Secuencia de Despliegue (Pasos 1 a 4)
- **Paso 1 (Solicitud):** El cliente elige un plan y proporciona **3 correos electrónicos** para invitaciones y/o avisos, más **1 dominio**. El sistema verifica la información, revisa las reglas del contenido (con las Evas) y autoriza el contrato "Deploy". Se agrega el DNS `institucion.qorum.cl` vía Cloudflare.
- **Paso 2 (KYC y Wallet):** Los signers designados reciben un correo. Si no están registrados, lo hacen mediante sistema OTP y se les asigna una wallet de usuario Smart Account. El sistema entrecruza información por lavado de activos para gestionar el riesgo. Si el cliente y sus 3 personas cumplen el filtro, se avanza al Paso 4.
- **Paso 3 (Parámetros):** Los usuarios definen los parámetros de los contratos seleccionados.
- **Paso 4 (Infraestructura Automática):** El usuario debe crear un usuario administrativo para EVA en **al menos 4 nubes** (ej. AWS) y darle autorización a la cuenta de Qorum con permisos para desplegar instancias. 
    - Eva crea y levanta las instancias automáticamente.
    - Crea los signers y los guardianes institucionales.
    - Solicita las wallets a los servidores y despliega los contratos core.
- **Seguridad JWT (Memory Burning):** Eva crea las wallets de deploy guardando en memoria un token JWT (Nombre Institución + Aleatorio + Nombre IA + UID). Tras el deploy, el estado del JWT se limpia por completo, perdiéndose para siempre y "quemando" la wallet. Físicamente existirá, pero requeriría un ataque de fuerza bruta en un sistema protegido, y su única autorización es sobre el contrato de deploy (no puede alterar lo existente).

---

## II. ARQUITECTURA DE CAPAS (LAYERS)

### Layer 0: Capa Master Humana (Recuperación y Deploy Permanente)
Es la autoridad final de recuperación. Si se pierden estas claves, se pierde la recuperación del sistema.
- **Participantes:** 3 Guardianes Humanos (Recovery Master de sistema). Consenso **3/3**.
- **Permisos:** Rotación de guardianes digitales, inicio/pausa de sistema, destrucción o creación de instancias.
- **Propósito:** Recuperar el sistema ante falla total o bloqueo automático de capitales por hackeo. Las wallets y contratos viven en la blockchain, no en las capas.
- **Mecanismo Físico de Recuperación ("The Vault Protocol"):**
    1. **Script de Desencriptación:** Instalado en un computador dentro de una **bóveda bancaria sin acceso a internet**. El computador debe estar sellado al ser implementado.
    2. **Auditoría:** Se verifica la procedencia del fabricante y el hash del sistema operativo. El proceso y el código son auditados por comités técnicos de Qorum y de la institución.
    3. **Generación de Secreto:** El programa crea un secreto aleatorio. Los encargados escanean un QR que guarda el secreto encriptado en un dispositivo de hardware especializado (offline).
    4. **Custodia en Bóvedas Únicas:** El dispositivo de hardware se guarda en una bóveda única y especializada. Se registra la huella digital y/o sistema biométrico de la persona y de las otras 2.
    5. **Mecanismo de Re-autenticación:** Para desencriptar e iniciar la recuperación, los 3 deben firmar biométricamente. El sistema genera un QR que se escanea con la app móvil para re-logear al usuario afectado (vía Biometría + SMS/Email OTP).

### Layer 1: Logs y Alertas Offchain (Lógica de Aviación)
- **Participantes:** 3 Servidores con acceso a las llaves SSL. Consenso **3/3**.
- **Seguridad:** Desencriptan información entre servidores, filtran tráfico de red para detectar patrones de hackeo y fallas de sistema.
- **Acción:** Comparan logs constantemente (Lógica de computadores de a bordo). Disparan alertas que miden el ratio de peligro y avisan a los Guardianes Digitales (Layer 2) para ejecutar recoverys automáticos o despliegue de nuevas instancias.

### Layer 2: Infraestructura Digital (Signers y Guardianes)

#### 2.1 Evas (Deployer)
- **Consenso:** 3/3 para el deploy autónomo de infraestructura.

#### 2.2 Capa de Recuperación Automática (Guardianes Digitales)
- **Participantes:** 6 Servidores autorizados en dos sub-layers:
    - **Sublayer 1:** 3 Institucionales.
    - **Sublayer 2:** 3 de Linear Qorum.
- **Consenso:** **6 de 6** (Tolerancia cero para garantizar el umbral mínimo de 3 por sub-capa).
- **Propósito:** Recuperar el sistema de fallas de forma autónoma y rotar signers en emergencia.

#### 2.3 Signers Digitales (Transaccionales Root)
- **Participantes:** 8 Servidores autorizados:
    - **Sublayer Qorum:** 4 Signers (Consenso 3/4).
    - **Sublayer Institucional:** 4 Signers (Consenso 3/4).
- **Consenso Total:** 6 de 8.

---

## III. PROTOCOLO DINÁMICO DE TRANSACCIONES (18/24 VOLUNTADES)

Las transacciones críticas (> $50,000 USD) se gestionan mediante contratos **Factory** que instancian procesos dinámicos de firma.

### 1. Capa Humana Total (6 de 6)
- **Sublayer Solicitud (Maker):** 4 personas (Consenso 3/4). 1 publica, 2 firman.
- **Sublayer Autorización (Checker):** 4 personas (Consenso 3/4). 3 autorizan el cierre.
- **Total Humano:** 6 firmas sobre 8 participantes humanos (3 por etapa).

### 2. El Ciclo de 18 Firmas (Maker-Checker)
Cada movimiento de fondos se divide en dos bloques de firmas vinculados al "Root Multisig" digital (6/8):

- **Etapa de Creación / Proposición (9/12):**
    - 6 Signers Digitales (Layer 2.3).
    - 3 Humanos de Solicitud (Layer 3).
- **Etapa de Autorización / Cierre (9/12):**
    - 6 Signers Digitales (Layer 2.3 - Re-confirmación).
    - 3 Humanos de Autorización (Layer 3).

**Consenso Final de Operación:** 18 voluntades confirmadas. Solo puede fallar 1 de cada 4 servidores por subcapa digital (1/4 de la red), pero los umbrales de consenso deben cumplirse estrictamente.

---

## IV. LÓGICA DE PROGRAMACIÓN (CLASES CORE)

### Clase `EvaDeploy`
Verifica el `min_threshold = 3` para los signers de Eva. Desplega la `DeployFactory` y gestiona las direcciones del contrato. Si el array de signers es menor a 3, retorna Error 500.

### Clase `DeployRecuperación`
Recibe los pools de guardianes e instancias de fábrica de Eva. Valida umbrales para signers de guardianes (humanos y digitales) y para los wallets de deploy del cliente. Ejecuta el deploy del `guardian_contract`.

### Clase `CapadeCreaciondeTransaccion`
Implementa bucles de verificación por capa. Si cualquier capa tiene menos del `min_threshold = 3`, bloquea la transacción. Para montos > 50,000 USD, valida el cumplimiento del ratio de 18 firmantes antes de permitir la ejecución.

---

**"La transacción no es el sistema; es una voluntad temporal validada por una infraestructura permanente de 18 voluntades."**
