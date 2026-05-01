# Guía de Minteo Administrativo (Multisig Qorum)

Este documento describe el flujo de minteo de identidades NFT (QREP) en la infraestructura de Qorum. El proceso es estrictamente administrativo y requiere un consenso de 3 de 3 servidores (Demos, Kritos y Kratos).

## 🛡️ Arquitectura de Seguridad
*   **100% Abstracción de Cuenta (AA)**: No se utilizan EOAs para las firmas. Cada servidor firma utilizando su propia **Smart Account**.
*   **Consenso Multisig**: El contrato `LinealIdentity` hereda la lógica de `GenesisZero`, lo que significa que el minteo no se ejecuta hasta que se recibe la tercera firma administrativa.
*   **NFT Soulbound**: Los perfiles minteados son intransferibles y quedan vinculados permanentemente a la wallet del usuario.

## 🚀 Cómo Mintear un NFT

Para mintear un perfil, cada uno de los 3 servidores debe realizar una petición al endpoint de minteo.

### 1. Endpoint de Minteo
*   **URL**: `POST /reputation/mint`
*   **Autenticación**: `Authorization: Bearer <ADMIN_SESSION_TOKEN>`
*   **Cuerpo (JSON)**:
    ```json
    {
      "nickname": "NombreDeUsuario",
      "targetWallet": "0x... (Obligatorio)"
    }
    ```

### 2. Flujo de Firmas (3 Pasos)

#### Paso A: Primera Firma (Propuesta)
El primer servidor (ej. **Demos**) envía la petición.
*   El sistema calcula el `actionHash`.
*   Se envía un `UserOp` desde la Smart Account de Demos.
*   On-chain: El contador de confirmaciones para ese hash sube a **1/3**.

#### Paso B: Segunda Firma (Confirmación)
El segundo servidor (ej. **Kritos**) envía la misma petición (mismo nickname y wallet).
*   Se envía un `UserOp` desde la Smart Account de Kritos.
*   On-chain: El contador sube a **2/3**.

#### Paso C: Tercera Firma (Ejecución Automática)
El tercer servidor (ej. **Kratos**) envía la petición.
*   Se envía un `UserOp` desde la Smart Account de Kratos.
*   On-chain: Al recibir la 3ra firma, el contrato ejecuta la lógica de minteo **automáticamente** en esa misma transacción.
*   Resultado: El NFT se emite a la `targetWallet`.

## 📝 Notas Importantes
*   **Consistencia de Datos**: El `nickname` y la `targetWallet` deben ser idénticos en las 3 peticiones para que el `actionHash` coincida. Si los datos varían, se creará una acción diferente y no se alcanzará el quórum.
*   **Contrato de Identidad**: Por defecto, el sistema apunta al contrato `0x7D0b83BD08F7F88d825f55EDCCa2C155E839E3E3` en Base Sepolia.
*   **Verificación**: Puedes verificar si un usuario ya tiene el NFT consultando la función `walletToToken` en el explorador de bloques o usando el endpoint de consulta de perfil.

## 🔍 Cómo Consultar un Perfil (Metadata)

Una vez que el NFT ha sido minteado, puedes recuperar toda su información (nickname, reputación, etc.) formateada como metadata estándar de NFT.

*   **URL**: `GET /reputation/profile/:wallet`
*   **Parámetros**: `:wallet` (Dirección del usuario en formato Hex).
*   **Ejemplo de Respuesta**:
    ```json
    {
      "name": "Qorum Identity: MiNombre",
      "description": "Perfil de reputación oficial en la red Qorum...",
      "image": "https://api.qorum.network/identity/image/1",
      "attributes": [
        { "trait_type": "Nickname", "value": "MiNombre" },
        { "trait_type": "Overall Score", "value": 75.5 },
        { "trait_type": "Reputation: Empathy", "value": 80.0 }
      ],
      "raw_blockchain_data": {
        "tokenId": "1",
        "username": "MiNombre",
        "overallScore": 7550
      }
    }
    ```
