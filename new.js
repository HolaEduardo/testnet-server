const { buildPoseidon } = require("circomlibjs");
const fs = require("fs");

async function main() {
    const poseidon = await buildPoseidon();
    const F = poseidon.F;

    // Tu secreto (privado) — cámbialo por uno real/aleatorio
    const secret = 123456789n;

    // Poseidon(secret) → esto es lo que registrarías on-chain con setQuantumCommitment()
    const commitmentField = poseidon([secret]);
    const commitment = F.toObject(commitmentField);

    // Valores públicos de ejemplo — reemplaza por los reales de tu transacción
    const txHash = 111111111n;          // debería ser tu bytes32 txHash como entero
    const contractAddress = 222222222n; // uint160 de address(this)
    const chainId = 1n;                 // block.chainid real
    const signerAddress = 333333333n;   // uint160 de msg.sender

    const input = {
        secret: secret.toString(),
        commitment: commitment.toString(),
        txHash: txHash.toString(),
        contractAddress: contractAddress.toString(),
        chainId: chainId.toString(),
        signerAddress: signerAddress.toString()
    };

    fs.writeFileSync("input.json", JSON.stringify(input, null, 2));
    console.log("input.json generado:", input);
}

main();