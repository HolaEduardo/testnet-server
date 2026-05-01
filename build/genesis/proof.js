const snarkjs = require("snarkjs");
const fs = require("fs");

/**
 * Genera una prueba ZK compatible con LinealQorum y LinealIdentity (6 señales).
 * @param {Object} inputs - { secret, txHash, commitment, contractAddress, chainId, signerAddress }
 */
async function generateLinealProof(inputs) {
    console.log("Generating Lineal ZK Proof...");

    // 1. Generar prueba usando Groth16
    const { proof, publicSignals } = await snarkjs.groth16.fullProve(
        inputs,
        "../../secret_js/secret.wasm",
        "../../secret_final.zkey"
    );

    // 2. Formatear para el struct ZKProof de Solidity
    // Nota: pB requiere inversión de índices para compatibilidad con el verifier de Solidity
    const solidityProof = {
        pA: [proof.pi_a[0], proof.pi_a[1]],
        pB: [
            [proof.pi_b[0][1], proof.pi_b[0][0]], 
            [proof.pi_b[1][1], proof.pi_b[1][0]]
        ],
        pC: [proof.pi_c[0], proof.pi_c[1]],
        pubSignals: publicSignals.map(s => s.toString())
    };

    return solidityProof;
}

module.exports = { generateLinealProof };