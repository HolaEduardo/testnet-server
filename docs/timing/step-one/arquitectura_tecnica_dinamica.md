# ARQUITECTURA TÉCNICA DINÁMICA: PROTOCOLO LINEAR QUORUM

Esta especificación documenta el diseño sistémico de Linear Quorum, separando el **Ciclo Génesis (Raíz de Confianza)** del **Ciclo Operativo (Transacciones Dinámicas)** mediante un modelo de Fábricas (Factories) y Consenso de 18 Voluntades.

---

## I. CICLO GÉNESIS: CONSTRUCCIÓN DE LA RAÍZ (ROOT)

El Génesis es un proceso de habilitación jerárquica que ocurre una sola vez para establecer la infraestructura soberana.

### 1. El Disparador (Genesis Client)
- **Acto:** Una billetera EOA (Génesis) despliega el contrato `DeployFactory`.
- **Propósito:** Crear el punto de entrada para las IAs de validación.

### 2. Capa 1: El Filtro de Eva (IA Deployer)
- **Asignación:** Se registran 3 SmartWallets de Eva como los primeros signers de la `DeployFactory`.
- **Consenso:** 3 de 3.
- **Acción:** Eva realiza el KYC/AML del cliente y, tras la aprobación, autoriza el despliegue de los contratos Core.

### 3. Despliegue de Contratos Core (Root Infrastructure)
Bajo la autorización de Eva, se instancian los contratos permanentes:
- **GuardianCouncil (Layer 0/2.2):** Custodia de la lógica de recuperación (Humanos y Digitales).
- **RolesContract:** El diccionario central de identidades y permisos institucionales.
- **ReserveBank:** El contrato de custodia blindada para activos.
- **Sellado:** Una vez que estos contratos están vinculados a sus respectivos signers (Guardianes y Root Signers), las claves de Eva se eliminan de memoria ("Quema" de JWT).

---

## II. CICLO OPERATIVO: TRANSACCIONES DINÁMICAS (FACTORY PATTERN)

A diferencia de la infraestructura Core, las transacciones NO son estáticas. Se crean a demanda para evitar puntos únicos de fallo y asegurar la rotación de la confianza.

### 1. La Fábrica de Transacciones (TransferFactory)
Las transacciones críticas nacen de una Factory. Cada operación genera un contrato (o instancia) con su propio ID y su propio pool de autorizadores.

### 2. El Modelo de Multisig Híbrido (18 de 24)

Cada transacción dinámica debe ser validada por dos grupos de voluntad distintos en un proceso de dos etapas (Maker-Checker).

#### A. El "Multisig Root" (Estático Técnico)
- **Composición:** 8 Servidores Digitales (4 Qorum + 4 Institucionales).
- **Rol:** Validación técnica de integridad en **ambas etapas**. Asegura que el entorno de ejecución no ha sido comprometido.

#### B. El "Multisig Específico" (Dinámico Humano)
- **Maker (Etapa de Proposición):** El operador define 4 humanos solicitantes al crear la transacción. Se requieren **3 de 4** firmas.
- **Checker (Etapa de Autorización):** Se definen 4 humanos autorizadores (distintos a los anteriores). Se requieren **3 de 4** firmas.

### 3. Secuencia de Ejecución de la Transacción

| Fase | Acción | Consenso Requerido (9 Voluntades) | Resultado |
| :--- | :--- | :--- | :--- |
| **ETAPA 1** | **Maker** | 6 Signers Digitales (Root) + 3 Humanos (Solicitud). | Transacción "Propuesta" y bloqueada. |
| **ETAPA 2** | **Checker** | 6 Signers Digitales (Root) + 3 Humanos (Autorización). | Transacción "Ejecutada" y fondos movidos. |

**Total de Voluntades Activas:** 18 (9 + 9).

---

## III. RECUPERACIÓN Y SOBERANÍA (LAYERS 0 Y 1)

### Layer 0: Recuperación Maestra Física
- **Mecanismo:** 3/3 Humanos Offline (Bóveda).
- **Rol:** Fuerza bruta legal/física para restaurar la infraestructura Raíz (Root) si el sistema digital queda inaccesible.

### Layer 1: Vigilancia Offchain
- **Mecanismo:** 3 Servidores de Logs (3/3).
- **Rol:** Monitorean el tráfico SSL entre los 8 servidores de la Layer 2. Disparan alertas de emergencia a los Guardianes Digitales si detectan inconsistencia en los mensajes de consenso.

---

## IV. MATRIX DE RESPONSABILIDADES

| Concepto | Vida Útil | Signers | Poder |
| :--- | :--- | :--- | :--- |
| **Génesis** | Un solo uso | Evas (Layer 1) | Desplegar la base Core. |
| **Infraestructura (Root)** | Permanente | Guardianes y Signers de Red | Mantener y Recuperar el sistema. |
| **Transacción (Factory)** | Efímera | Root Signers + Humanos Dinámicos | Mover capital bajo demanda específica. |

---

**"La transacción no es el sistema; es una voluntad temporal validada por una infraestructura permanente."**
