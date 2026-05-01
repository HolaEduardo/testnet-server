# Guía de Despliegue de Infraestructura Institucional Qorum 🏛️

Esta guía describe el flujo de trabajo para desplegar la infraestructura base y core del ecosistema Qorum utilizando **Smart Accounts (ERC-4337)** y el orquestador de despliegue institucional.

## 🛡️ Regla de Oro: Consenso de 3 Servidores

Toda la infraestructura institucional (Factoría, Guardianes, Kernel, Banco e Identidad) **DEBE** ser desplegada bajo el consenso de 3 servidores firmantes (`qorumSigners`). El sistema no permite el despliegue mediante una sola firma EOA para garantizar la seguridad byzantina desde el bloque cero.

---

## 🔄 Flujo de Despliegue Secuencial

El despliegue se realiza a través de un único endpoint interactivo que guía el proceso paso a paso:
`POST /deploy/qorum-infrastructure`

### Fase 1: Infraestructura de Despliegue (Cimientos)

El sistema verifica secuencialmente la existencia de los contratos raíz. Si no existen, devuelve un estado `pending` con los datos generados por el `DeployService`.

#### Paso 1.1: Groth16Verifier
- **Acción**: Despliega el verificador de pruebas ZK.
- **Respuesta**: `status: "pending"`, `contract: "Groth16Verifier"`.
- **Ejecución**: Los 3 servidores firman el despliegue mediante la Factoría Raíz.

#### Paso 1.2: GenesisOne (Deploy Factory)
- **Acción**: Despliega la factoría multisig institucional.
- **Configuración**: Se inicializa con los 3 servidores (`qorumSigners`) y un **threshold de 3**.
- **Respuesta**: `status: "pending"`, `contract: "GenesisOne"`.
- **Ejecución**: Los 3 servidores firman el despliegue mediante la Factoría Raíz.

---

### Fase 2: Batch Core Institucional

Una vez que la factoría está operativa, el sistema genera un **Batch atómico** para desplegar el resto de los contratos mediante la función `deploy` de la factoría institucional.

---

## 📋 Endpoints del Sistema

### 1. Orquestador de Despliegue
`POST /deploy/qorum-infrastructure`
- **Uso**: Obtener los `calls` del siguiente paso del despliegue.
- **Payload**:
```json
{
  "signers": ["0xUser1...", "0xUser2...", "0xUser3..."],
  "threshold": 3,
  "qorumSigners": ["0xServer1...", "0xServer2...", "0xServer3..."]
}
```

### 2. Ejecutor de Firmas (Signer)
`POST /signer/multisig/send`
- **Uso**: Enviar los `calls` firmados por la Smart Account para su ejecución inmediata.
- **Headers**: `Authorization: Bearer <token_id>`

### 3. Persistencia de Intenciones (Mempool Privado)
`POST /signer/multisig/intent`
- **Uso**: Guardar la firma de un servidor para esperar el quórum de los otros antes de ejecutar.

---

## 📦 Ejemplo de Respuesta (Status: `pending`)

Cuando el servidor responde con `pending`, los `calls` están listos para el Signer:

```json
{
  "status": "pending",
  "contract": "Groth16Verifier",
  "calls": [
    {
      "to": "0xRootFactory...",
      "data": "0x...",
      "abi": [...],
      "functionName": "deploy",
      "args": [...]
    }
  ]
}
```

## 5. Finalización

Cuando el servidor detecte toda la infraestructura en la red, responderá con:
`status: "completed"`.

### Direcciones Deterministas
Gracias a `GenesisOne` (CREATE2), los contratos tendrán la misma dirección siempre que se usen los mismos firmantes y sales, permitiendo una sincronización perfecta entre el servidor y el cliente.
