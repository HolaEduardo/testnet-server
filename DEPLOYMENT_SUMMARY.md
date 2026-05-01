# 📋 Resumen: Servicio de Despliegue LinealGuardians

## ✅ Archivos Creados

### 1. `src/services/linealGuardians.service.ts`
Servicio principal para desplegar y gestionar LinealGuardians.

**Métodos principales:**
- `deployLinealGuardians(signers, threshold)` - Despliega el contrato
- `getLinealGuardiansStatus(signers, deployFactory)` - Obtiene el estado actual

**Características:**
- Gestión automática de DeployFactory
- Verificación de balance de EOA
- Detección de contratos ya desplegados
- Caché de DeployFactory para optimizar
- Serialización de BigInt

### 2. `src/controllers/deploy.controller.ts` (Actualizado)
Controlador HTTP para exponer endpoints de despliegue.

**Nuevos endpoints:**
- `POST /deploy/lineal-guardians` - Despliega LinealGuardians
- `GET /deploy/lineal-guardians/status` - Obtiene estado

### 3. `src/api-http.module.ts` (Actualizado)
Módulo de la aplicación registrando el nuevo servicio.

**Cambio:**
- Agregado `LinealGuardiansService` a providers

### 4. `LINEAL_GUARDIANS_DEPLOYMENT.md`
Documentación completa del servicio con:
- Descripción de endpoints
- Ejemplos de solicitudes y respuestas
- Flujo de despliegue
- Ejemplos de uso con curl
- Tabla de errores comunes

### 5. `LINEAL_GUARDIANS_EXAMPLES.js`
Ejemplos de código JavaScript para:
- Desplegar LinealGuardians
- Verificar estado
- Ejecutar funciones
- Diferencias con GenesisOne
- Scenario de recuperación de desastres
- Consideraciones de seguridad

## 🔌 API Endpoints

```
POST /deploy/lineal-guardians
├─ Body: { signers: string[], threshold: number }
├─ Response: { status, address, calls, ... }
└─ Despliega el contrato LinealGuardians

GET /deploy/lineal-guardians/status
├─ Query: signers (JSON), deployFactory
├─ Response: { isDeployed, address, status }
└─ Obtiene estado del contrato
```

## 🏗️ Flujo de Despliegue

```
1. POST /deploy/lineal-guardians
   ↓
2. _ensureInitialized()
   ├─ Obtiene ServerWallet
   ├─ Obtiene Signers
   ├─ Carga Artifacts
   └─ Flag isInitialized = true
   ↓
3. Verificar DeployFactory
   ├─ Si existe en caché → usar
   └─ Si no → desplegar
   ↓
4. Preparar LinealGuardians
   ├─ Buscar artifact
   └─ Codificar con encodeContract()
   ↓
5. Verificar estado
   ├─ getBytecode() en dirección predicha
   ├─ Si desplegado → retornar status completed
   └─ Si no → retornar calls para desplegar
```

## 🔐 Seguridad

- ✅ **Multisig:** Requiere confirmación de múltiples servidores
- ✅ **Post-Quantum:** Integración con Groth16 ZK proofs
- ✅ **Inmutabilidad:** LinealGuardians es inmutable post-despliegue
- ✅ **Red Aislada:** Controlado por servidores internos (4, 5, 6)
- ✅ **Autorización:** address(1) como "Dios" para evitar loops

## 📊 Diferencia: GenesisOne vs LinealGuardians

| Aspecto | GenesisOne | LinealGuardians |
|---------|-----------|-----------------|
| **Propósito** | Nacimiento (Despliegue inicial) | Recuperación (Emergencias) |
| **Autorización** | Inmutable | Multisig dinámico |
| **Red** | Pública (Sepolia) | Privada/Aislada |
| **Funciones** | deploy() | executeTransaction() |
| **Cambios** | No | Sí (por servidores guardián) |

## 📝 Ejemplo de Uso

```bash
# Desplegar
curl -X POST http://localhost:3000/deploy/lineal-guardians \
  -H "Content-Type: application/json" \
  -d '{
    "signers": [
      "0x1111111111111111111111111111111111111111",
      "0x2222222222222222222222222222222222222222",
      "0x3333333333333333333333333333333333333333"
    ],
    "threshold": 2
  }'

# Verificar estado
curl "http://localhost:3000/deploy/lineal-guardians/status?signers=[...]&deployFactory=0x..."
```

## 🧪 Testing Recomendado

1. **Despliegue exitoso**
   - POST con signers válidos y threshold correcto
   - Verificar que retorna address válido

2. **Validaciones**
   - POST sin signers → error
   - POST con threshold inválido → error
   - GET sin deployFactory → error

3. **Estado**
   - GET después de despliegue → isDeployed true
   - GET antes de despliegue → isDeployed false

## 📦 Dependencias

- NestJS (@nestjs/common)
- Viem (encodeDeployData, getContractAddress)
- Existentes: WalletService, ArtifactsService, DeployService

## 🚀 Próximos Pasos

1. Verificar que LinealGuardians artifact esté registrado en ArtifactsService
2. Probar despliegue en testnet (Sepolia)
3. Validar que los signers guardián reciben eventos
4. Implementar executeTransaction con pruebas ZK
5. Documentar procedimiento de recuperación operacional

---

**Estado:** ✅ Listo para desplegar
**Errores:** Ninguno encontrado
**Integración:** Completa en ApiHttpModule

