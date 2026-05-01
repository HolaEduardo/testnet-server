import { type Abi, type Hex } from 'viem';

/**
 * Estructura estándar para las llamadas (Calls)
 * que se envían al SignerService o a GenesisOne.
 */
export interface CallParams {
  to: Hex;
  abi: Abi | readonly any[];
  functionName: string;
  args?: unknown[];
  value?: string | number | bigint;
}

/**
 * Respuesta estándar de un servicio de Deploy (Core Contracts)
 * Retorna solo lo necesario para el orquestador: nombre, dirección y las calls (si faltan firmas).
 */
export interface DeployContractResponse {
  contract: string;
  address: Hex;
  calls: CallParams[];
}

/**
 * Respuesta estándar para cuando se guarda un Intent (Intención) en el servidor off-chain
 */
export interface UserIntentResponse {
  status: 'intent_saved' | string;
  message: string;
  intentPayload: {
    smartAccountAddress: Hex;
    operationName: string;
    signature: Hex;
    calls: CallParams[];
    timestamp: string;
  };
}
