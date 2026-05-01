# Flujo de Seguridad Cuántica (Quantum Commitment)

Este documento detalla el procedimiento técnico para operar con los contratos de gobernanza de **Linear Quorum**, asegurando la resistencia contra ataques de pre-imagen y computación cuántica.

## 1. Fase de Preparación (Off-chain)
Antes de interactuar con el contrato, cada firmante (**Signer**) debe generar su par de seguridad.

1. **Elegir un Secreto:** Una cadena de texto privada (ej: `Alpha_Quantum_2024_Secret`).
2. **Generar el Hash:** Calcular el `keccak256` de ese secreto.
   - En Remix/Ethers.js: `ethers.utils.keccak256(ethers.utils.toUtf8Bytes("tu_secreto"))`

## 2. Fase de Registro (On-chain)
El firmante debe registrar su compromiso en el contrato `MultiSigBase` (o el contrato que lo herede, como `RolesContract`).

- **Función:** `setQuantumCommitment(bytes32 _hash)`
- **Acción:** Envía el hash generado en la fase anterior.
- **Resultado:** Tu dirección de wallet queda vinculada a ese hash. Nadie conoce tu secreto todavía, solo su huella digital.

## 3. Fase de Operación (Transacción)
Cuando se desea ejecutar una acción protegida (Ejemplo: `setParticipant`).

- **Función:** `setParticipant(address _wallet, ..., string memory _secret)`
- **Acción:** Envías los datos de la transacción **junto con tu secreto en texto plano**.
- **Validación del Contrato:**
    1. El contrato recibe el `_secret`.
    2. Aplica `keccak256(_secret)`.
    3. Compara el resultado con el `quantumCommitment` registrado previamente para tu dirección.
    4. **Si coinciden:** Se procesa la firma y se suma al conteo del MultiSig.
    5. **Si NO coinciden:** La transacción revierte por "Quantum: Invalid Secret".

## 4. Diagrama de Lógica

```mermaid
sequenceDiagram
    participant Signer
    participant Contrato
    
    Note over Signer: Genera Secreto + Hash
    Signer->>Contrato: setQuantumCommitment(hash)
    Note right of Contrato: Almacena huella del secreto
    
    Signer->>Contrato: setParticipant(data, secreto_plano)
    Contrato->>Contrato: keccak256(secreto_plano) == commitment?
    alt Coincide
        Contrato-->>Signer: Acción Confirmada / Ejecutada
    else No Coincide
        Contrato-->>Signer: Revert: Invalid Secret
    end
```

---
**Seguridad:** Aunque un atacante obtenga tu clave privada, no podrá ejecutar acciones porque el contrato le exigirá el secreto original que solo tú conoces.
