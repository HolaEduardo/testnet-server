const snarkjs = require("snarkjs");

// 1. Preparar inputs públicos (txHash y actionName)
const input = {
    actionHash: "0x" + txHash.toString("hex"),
    actionName: "0x" + Buffer.from("mintProfile").toString("hex")
};

// 2. Generar prueba
const { proof, publicSignals } = await snarkjs.groth16.fullProve(
    input,
    "circuit.wasm",
    "circuit_final.zkey"
);

// 3. Formatear para Solidity
const solidityProof = {
    a: [proof.pi_a[0], proof.pi_a[1]],
    b: [[proof.pi_b[0][0], proof.pi_b[0][1]], [proof.pi_b[1][0], proof.pi_b[1][1]]],
    c: [proof.pi_c[0], proof.pi_c[1]]
};
