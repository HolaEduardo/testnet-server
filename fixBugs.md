🔴 BLOQUE A — Unificar confirmación (obligatorio)
Eliminar uso directo de:
_confirmAction(...)
Todas las confirmaciones deben pasar por:
_confirmWithZKFor(...)
Las funciones sensibles ahora reciben:
ZKProof calldata proof
mibordacharb@gmail.com
🔴 BLOQUE B —` Binding de` identidad (crítico)
Extender pubSignals en el circuito:
[ nullifier, commitment, txHash, signerAddress ]
Cambiar struct:
uint[4] pubSignals;
Validar en contrato:
require(
signer == address(uint160(proof.pubSignals[3])),
"ZK: signer mismatch"
);
🔴 BLOQUE C — Hash robusto (anti colisión + anti replay)
Reemplazar TODOS los abi.encodePacked por:
abi.encode(...)
Nuevo patrón de hash:
bytes32 txHash = keccak256(
abi.encode(
keccak256(bytes(actionType)),
address(this),
block.chainid,
...params,
keccak256(data),
actionNonce[actionType]
)
);
🔴 BLOQUE D — Nullifier fuerte
Definir regla en circuito:
nullifier = Poseidon(secret, txHash, contract, chainId)
Mantener:
usedNullifiers[nullifier] = true;
Asegurar:
require(!usedNullifiers[nullifier])
🔴 BLOQUE E — Forzar modo ZK-only
Evitar fallback sin ZK:
require(quantumCommitments[signer] != bytes32(0), "ZK required");
🔴 BLOQUE F — Separación de dominio
Incluir SIEMPRE en hash:
address(this)
block.chainid
Incluir también en circuito:
txHash completo
🔴 BLOQUE G — Protección ejecución
Asegurar antes de ejecutar:
require(!isExecuted[txHash])

(ya lo tienes, pero verificar orden)

🔴 BLOQUE H — Guardian sin bypass total
Revisar recoverSigners:
¿Debe usar ZK?
¿Debe requerir múltiples firmas internas?
Evitar que sea un “super admin silencioso”
🟠 BLOQUE I — Consistencia de actionType
No usar strings libres
Opcional:
bytes32 constant ACTION_EXECUTE = keccak256("executeTransaction");
🟠 BLOQUE J — Limpieza estructural
Confirmar que no existan caminos mixtos:
_confirmAction vs _confirmWithZK

👉 debe quedar uno solo

🔧 Orden recomendado para trabajar

Para que no se rompa todo:

👉 BLOQUE C (hash)
👉 BLOQUE B (pubSignals)
👉 BLOQUE D (nullifier)
👉 BLOQUE A (forzar ZK)
👉 BLOQUE E (ZK-only)
👉 BLOQUE F (domain separation)
👉 BLOQUE G (ejecución)
👉 BLOQUE H (guardian)
🧠 Regla de oro (mantén esto siempre)

Cada prueba debe garantizar:

1. Quién firma  → signerAddress
2. Qué firma    → txHash
3. Dónde firma  → contract + chain
4. Cuántas veces → nullifier único

Cuando quieras, mándame el primer bloque de código que quieras parchear y lo ajustamos directo, sin teoría extra.