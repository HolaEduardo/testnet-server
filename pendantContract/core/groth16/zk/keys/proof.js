const snarkjs = require("snarkjs");
const { buildPoseidon } = require("circomlibjs");

const P = 21888242871839275222246405745257275088548364400416034343698204186575808495617n;

async function generarPrueba({ secret, txHash, contractAddress, signerAddress, chainId }) {
  // txHash: bytes32 del contrato (_computeActionHash), reducido al campo
  const txHashField = BigInt(txHash) % P;

  const poseidon = await buildPoseidon();
  const commitment = poseidon.F.toString(poseidon([BigInt(secret)]));

  const input = {
    secret:          BigInt(secret).toString(),
    commitment:      commitment,
    txHash:          txHashField.toString(),
    contractAddress: BigInt(contractAddress).toString(),
    chainId:         chainId.toString(),
    signerAddress:   BigInt(signerAddress).toString(),
  };

  const { proof, publicSignals } = await snarkjs.groth16.fullProve(
    input,
    "core/bin/secret_js/secret.wasm",
    "groth16/zk/keys/secret_final.zkey"
  );

  // snarkjs ya aplica el swap de pi_b y formatea todo
  const raw = await snarkjs.groth16.exportSolidityCallData(proof, publicSignals);
  const [pA, pB, pC, pubSignals] = JSON.parse("[" + raw + "]");

  return { pA, pB, pC, pubSignals };   // = struct ZKProof
}

generarPrueba();