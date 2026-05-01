# CLP Stablecoin - Stablecoin Regulada para Adopción Bancaria

## 🏦 Descripción General

La **CLP Stablecoin** es una stablecoin respaldada 1:1 con Pesos Chilenos (CLP) diseñada específicamente para cumplir con las regulaciones bancarias y financieras necesarias para su adopción por instituciones bancarias.

### Respaldo Fiat
- **1 CLP Token = 1 Peso Chileno** en reserva bancaria fiat
- **Mint**: Solo cuando se deposita CLP fiat verificado en cuenta bancaria
- **Burn**: Solo cuando se retira CLP fiat de la cuenta bancaria
- Todas las operaciones requieren validación multifirma y roles específicos

---

## 🔐 Características de Seguridad

### 1. **Resistencia Cuántica**
- Implementa **MultiSig Post-Cuántico** mediante secretos compartidos
- Todas las operaciones críticas requieren consenso de múltiples firmantes
- Protección contra ataques de computación cuántica

### 2. **Sistema de Roles**
- **ROLE_SETTLEMENT**: Único rol autorizado para mint/burn
- **ROLE_ADMIN**: Gestión de compliance y configuración
- **Signers**: Validación multifirma de todas las operaciones

---

## 📋 Cumplimiento Regulatorio (AML/KYC)

### **Whitelist Obligatoria (KYC)**
```solidity
function setWhitelist(address account, bool status, string memory _secret) external
```
- Solo direcciones verificadas con KYC pueden operar
- Requerido para recibir, enviar o mantener tokens CLP
- Gestión mediante multisig post-cuántico

### **Blacklist (Sanciones)**
```solidity
function setBlacklist(address account, bool status, string memory _secret) external
```
- Bloqueo inmediato de direcciones sancionadas o sospechosas
- Prevención de lavado de dinero y financiamiento del terrorismo
- Cumplimiento con listas de sanciones internacionales

### **Límites de Transacción Diarios**
```solidity
uint256 public dailyTransferLimit = 10_000_000 * 10**18;  // 10M CLP
uint256 public dailyMintLimit = 100_000_000 * 10**18;     // 100M CLP
uint256 public dailyBurnLimit = 100_000_000 * 10**18;     // 100M CLP
```
- Prevención de operaciones sospechosas de gran volumen
- Configurables mediante multisig
- Tracking automático de volumen diario por dirección

---

## 🚨 Controles de Emergencia

### **Pausabilidad**
```solidity
function pause(string memory _secret) external
function unpause(string memory _secret) external
```
- Pausa inmediata de todas las operaciones en caso de emergencia
- Útil para incidentes de seguridad o requerimientos regulatorios
- Requiere multisig post-cuántico

### **Recuperación de Fondos (Fraud Recovery)**
```solidity
function recoverFunds(
    address from,
    address to,
    uint256 amount,
    string memory reason,
    string memory _secret
) external
```
- Recuperación de fondos en casos de fraude comprobado
- Requiere documentación legal y multisig
- Destinatario debe estar en whitelist
- Trazabilidad completa con razón documentada

---

## 📊 Auditoría y Trazabilidad

### **Historial Completo de Mint**
```solidity
struct MintRecord {
    address to;
    uint256 amount;
    bytes32 depositReference;
    uint256 timestamp;
    address authorizedBy;
}
MintRecord[] public mintHistory;
```

### **Historial Completo de Burn**
```solidity
struct BurnRecord {
    address from;
    uint256 amount;
    bytes32 withdrawalReference;
    uint256 timestamp;
    address authorizedBy;
}
BurnRecord[] public burnHistory;
```

### **Eventos Detallados**
- `Minted`: Registro de cada acuñación con referencia bancaria
- `Burned`: Registro de cada quema con referencia de retiro
- `AddressWhitelisted`: Cambios en KYC
- `AddressBlacklisted`: Cambios en sanciones
- `FundsRecovered`: Recuperaciones por fraude
- `DailyLimitsUpdated`: Cambios en límites operacionales

---

## 🔍 Funciones de Consulta

### **Verificación de Compliance**
```solidity
function isWhitelisted(address account) external view returns (bool)
function isBlacklisted(address account) external view returns (bool)
```

### **Volúmenes Operacionales**
```solidity
function getDailyTransferVolume(address account) external view returns (uint256)
function getDailyMintBurnVolume() external view returns (uint256 minted, uint256 burned)
```

### **Auditoría**
```solidity
function getMintHistoryLength() external view returns (uint256)
function getBurnHistoryLength() external view returns (uint256)
function getCirculatingSupply() external view returns (uint256)
```

---

## 🏛️ Arquitectura de Gobernanza

### **MultiSig Post-Cuántico**
- Todas las operaciones críticas requieren múltiples firmas
- Secretos compartidos para resistencia cuántica
- Configurable el número de firmas requeridas

### **Separación de Responsabilidades**
1. **Signers**: Validación multifirma
2. **Settlement Role**: Ejecución de mint/burn
3. **Admin Role**: Gestión de compliance
4. **Reserve Bank**: Custodia de respaldo fiat

---

## 📝 Flujo de Operaciones

### **Mint (Emisión de Tokens)**
1. Cliente deposita CLP fiat en cuenta bancaria
2. Banco verifica el depósito
3. Settlement role inicia mint con referencia bancaria
4. Multisig valida la operación
5. Tokens se acuñan a dirección whitelisted
6. Registro en audit trail

### **Burn (Retiro de Tokens)**
1. Cliente solicita retiro de CLP fiat
2. Settlement role inicia burn
3. Multisig valida la operación
4. Tokens se queman
5. Banco transfiere CLP fiat al cliente
6. Registro en audit trail

### **Transfer (Transferencia)**
1. Verificación de whitelist (sender y receiver)
2. Verificación de blacklist
3. Verificación de límite diario
4. Ejecución de transferencia
5. Actualización de volumen diario

---

## ✅ Cumplimiento de Estándares

### **Regulaciones Financieras**
- ✅ KYC/AML obligatorio
- ✅ Prevención de lavado de dinero
- ✅ Cumplimiento de sanciones internacionales
- ✅ Límites de transacción
- ✅ Auditoría completa

### **Estándares Técnicos**
- ✅ ERC-20 compatible
- ✅ Pausable (OpenZeppelin)
- ✅ ReentrancyGuard
- ✅ Resistencia cuántica
- ✅ Multisig avanzado

### **Seguridad**
- ✅ Auditoría de código
- ✅ Trazabilidad completa
- ✅ Recuperación de fondos
- ✅ Controles de emergencia
- ✅ Separación de roles

---

## 🚀 Deployment

### **Requisitos Previos**
1. Desplegar `RolesContract`
2. Configurar signers para multisig
3. Definir guardian
4. Preparar documentación legal

### **Pasos de Deployment**
```javascript
const CLPStablecoin = await ethers.getContractFactory("CLPStablecoin");
const clp = await CLPStablecoin.deploy(
    signers,           // Array de direcciones firmantes
    requiredSignatures, // Número de firmas requeridas
    guardian,          // Dirección del guardian
    rolesContract      // Dirección del RolesContract
);
```

### **Configuración Post-Deployment**
1. Configurar ReserveBank
2. Whitelist de direcciones iniciales
3. Configurar límites diarios
4. Asignar roles de settlement
5. Documentar procedimientos operacionales

---

## 📞 Contacto y Soporte

Para más información sobre la implementación y adopción de CLP Stablecoin, contactar al equipo de desarrollo.

---

## ⚖️ Licencia

MIT License - Ver archivo LICENSE para más detalles.

---

**Nota**: Esta stablecoin está diseñada para cumplir con regulaciones bancarias. Antes de su uso en producción, se recomienda:
1. Auditoría de seguridad profesional
2. Revisión legal por expertos en regulación financiera
3. Aprobación de autoridades regulatorias competentes
4. Documentación completa de procedimientos operacionales
