pragma circom 2.1.0;

include "circomlib/circuits/poseidon.circom";

/**
 * @title SecretVerifierGenesis
 * @notice Circuito ZK para GenesisZero — contrato one-shot de deploy.
 *
 * Diferencias vs SecretVerifier (LinealQorum):
 *   - Sin contractAddress: GenesisOne se deploya una sola vez,
 *     no existe riesgo de confusión entre instancias.
 *   - Nullifier = Poseidon(secret, txHash, chainId, signerAddress)
 *     en lugar de Poseidon(secret, txHash, contractAddress, chainId, signerAddress)
 *
 * Señales públicas en orden de declaración component main:
 *   snarkJS produce pubSignals en este orden exacto:
 *   [0] nullifier      ← output (siempre primero)
 *   [1] commitment     ← 1º input público
 *   [2] txHash         ← 2º input público
 *   [3] chainId        ← 3º input público
 *   [4] signerAddress  ← 4º input público
 *
 * El contrato GenesisZero valida en ese mismo orden.
 */
template SecretVerifierGenesis() {

    // ── Señales privadas ──────────────────────────────────────
    signal input secret;          // El secreto que nunca sale del proof

    // ── Señales públicas (inputs) ─────────────────────────────
    signal input commitment;      // Poseidon(secret) — registrado on-chain con setQuantumCommitment()
    signal input txHash;          // keccak256 de la acción — generado por GenesisOne._computeActionHash()
    signal input chainId;         // block.chainid — anti-replay en forks y testnets
    signal input signerAddress;   // msg.sender — binding de identidad, evita reutilización cross-signer

    // ── Señales públicas (outputs) ────────────────────────────
    signal output nullifier;      // Poseidon(secret, txHash, chainId, signerAddress)
                                  // Único por (acción × cadena × firmante) — quemado on-chain tras uso

    // ── Constraint 1: Conocimiento del secreto ────────────────
    // Prueba que el firmante conoce la preimagen de su commitment
    // sin revelar el secreto. Si secret es incorrecto → constraint falla.
    component h1 = Poseidon(1);
    h1.inputs[0] <== secret;
    h1.out === commitment;

    // ── Constraint 2: Nullifier con domain separation ─────────
    // Poseidon(secret, txHash, chainId, signerAddress)
    // Garantías:
    //   - secret    → solo el titular puede generarlo
    //   - txHash    → ligado a la acción concreta (bytecode + salt + nonce)
    //   - chainId   → no reutilizable en otra cadena o fork
    //   - signer    → no reutilizable por otro firmante
    component h2 = Poseidon(4);
    h2.inputs[0] <== secret;
    h2.inputs[1] <== txHash;
    h2.inputs[2] <== chainId;
    h2.inputs[3] <== signerAddress;
    nullifier <== h2.out;
}

// nullifier es output → va primero en pubSignals
// El orden de la lista determina pubSignals[1..4]
component main {public [commitment, txHash, chainId, signerAddress]} = SecretVerifierGenesis();