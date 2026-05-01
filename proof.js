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

const machines = ["0xAb8483F64d9C6d1EcF9b849Ae677dD3315835cb2", "0x4B20993Bc481177ec7E8f571ceCaE8A9e22C02db", "0x78731D3Ca6b7E34aC0F824c42a7cC18A495cabaB"]
const institutions = ["0x6c99Fbd115b79Af000d45c0D1d77217a986903Ea", "0xc5B99Bc09DfF30b803A66E74B3E6215eC6fa2BC3", "0xce9B8C91C5FC11aC360E54aA8C5D394a7308A470"]
const humans = ["0x2cC0d23B371b3F0cC2BA9c3EABbF30E66f005Be2", "0x14723A09ACff6D2A60DcdF7aA4AFf308FDDC160C", "0x4d5a7F339610240094FF6482cA726fb8c6D0cb1C"]
    [
    {
        "machines": [
            "0x9079852af60fbA5fC7d06eBd6b3A1b6163B24341",
            "0xd7f0662AefF9a1cd1FeB306aB65E913C5a4353C2",
            "0xc9e39B802dF61d1cfF0F4c92B7A50F2e50118b9f"
        ],
        "institutions": [
            "0x73A5e24106aEaD69837A51F2F4DF90980d576A50",
            "0x9c133F019e797112aE2455812c7b28533E7811D9",
            "0x76b3b844D93Fb4FDDAcc7BB1D9D7093B2365c2A4"
        ],
        "operators": [
            "0x3ae2a2749Ea23424F9F0DC33A04247b362c1D7F1",
            "0xfd182B34bB5F2C175899EA8bBC555f7eD8847526",
            "0x2Fd6b1a0f73E6327c64DF2f685Cf48f7034150d4"
        ]
    }
    ]