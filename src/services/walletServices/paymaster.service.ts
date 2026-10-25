import { Body, Controller, Headers, HttpException, Injectable, Post } from '@nestjs/common';
import { timingSafeEqual } from 'crypto';
import {
  concat,
  createPublicClient,
  encodeAbiParameters,
  type Hex,
  http,
  pad,
  parseAbi,
  toHex,
} from 'viem';
import { privateKeyToAccount } from 'viem/accounts';

/**
 * Servicio ERC-7677 para el VerifyingPaymaster (eth-infinitism, EntryPoint 0.7+).
 *
 * Variables de entorno:
 *   PAYMASTER_ADDRESS      dirección del VerifyingPaymaster desplegado
 *   PAYMASTER_SIGNER_KEY   clave privada del firmante (la dirección debe ser `verifyingSigner` del contrato)
 *   PAYMASTER_RPC_URL      RPC de la red donde está el paymaster
 *   ENTRYPOINT_ADDRESS     tu EntryPoint (0xB778...)
 *   CHAIN_ID               id de la red (ej. 84532)
 *   PAYMASTER_API_KEY      secreto compartido con tu backend (cabecera x-paymaster-key)
 *   ALLOWED_SENDERS        (opcional) lista de smart accounts patrocinables, separadas por coma
 */

const GET_HASH_ABI = parseAbi([
  'function getHash((address sender, uint256 nonce, bytes initCode, bytes callData, bytes32 accountGasLimits, uint256 preVerificationGas, bytes32 gasFees, bytes paymasterAndData, bytes signature) userOp, uint48 validUntil, uint48 validAfter) view returns (bytes32)',
]);

@Injectable()
export class PaymasterService {
  // El VerifyingPaymaster no tiene postOp: el contexto es vacío, basta un valor mínimo.
  private readonly VERIFICATION_GAS = 100_000n;
  private readonly POSTOP_GAS = 1n;
  private readonly VALIDITY_SECONDS = 600; // el patrocinio caduca a los 10 minutos

  private readonly paymaster: Hex;
  private readonly signer;
  private readonly client;

  constructor() {
    const { PAYMASTER_ADDRESS, PAYMASTER_SIGNER_KEY, PAYMASTER_RPC_URL } = process.env;
    if (!PAYMASTER_ADDRESS || !PAYMASTER_SIGNER_KEY || !PAYMASTER_RPC_URL) {
      throw new Error('Faltan PAYMASTER_ADDRESS, PAYMASTER_SIGNER_KEY o PAYMASTER_RPC_URL');
    }
    this.paymaster = PAYMASTER_ADDRESS as Hex;
    this.signer = privateKeyToAccount(PAYMASTER_SIGNER_KEY as Hex);
    this.client = createPublicClient({ transport: http(PAYMASTER_RPC_URL) });
  }

  /** Política de patrocinio: aquí decides a quién le pagas el gas. */
  private assertSponsorable(op: any) {
    const allowed = process.env.ALLOWED_SENDERS?.split(',').map((a) => a.trim().toLowerCase());
    if (allowed && !allowed.includes(String(op.sender).toLowerCase())) {
      throw new Error('Sender no autorizado para patrocinio');
    }
  }

  /** paymaster (20 bytes) + verificationGasLimit (16) + postOpGasLimit (16) = 52 bytes */
  private paymasterHeader(): Hex {
    return concat([
      this.paymaster,
      pad(toHex(this.VERIFICATION_GAS), { size: 16 }),
      pad(toHex(this.POSTOP_GAS), { size: 16 }),
    ]);
  }

  /** Convierte la UserOperation (formato RPC desempaquetado) al formato PackedUserOperation. */
  private pack(op: any) {
    const initCode: Hex =
      op.factory && op.factory !== '0x' ? concat([op.factory, op.factoryData ?? '0x']) : '0x';
    return {
      sender: op.sender as Hex,
      nonce: BigInt(op.nonce),
      initCode,
      callData: op.callData as Hex,
      accountGasLimits: concat([
        pad(toHex(BigInt(op.verificationGasLimit)), { size: 16 }),
        pad(toHex(BigInt(op.callGasLimit)), { size: 16 }),
      ]),
      preVerificationGas: BigInt(op.preVerificationGas),
      gasFees: concat([
        pad(toHex(BigInt(op.maxPriorityFeePerGas)), { size: 16 }),
        pad(toHex(BigInt(op.maxFeePerGas)), { size: 16 }),
      ]),
      paymasterAndData: this.paymasterHeader(), // getHash solo lee los primeros 52 bytes
      signature: '0x' as Hex,
    };
  }

  /** paymasterData = abi.encode(validUntil, validAfter) (64 bytes) + firma (65 bytes) */
  private encodeData(validUntil: number, validAfter: number, signature: Hex): Hex {
    return concat([
      encodeAbiParameters([{ type: 'uint48' }, { type: 'uint48' }], [validUntil, validAfter]),
      signature,
    ]);
  }

  private gasFields() {
    return {
      paymaster: this.paymaster,
      paymasterVerificationGasLimit: toHex(this.VERIFICATION_GAS),
      paymasterPostOpGasLimit: toHex(this.POSTOP_GAS),
    };
  }

  /** Datos de relleno para estimar gas: firma con formato válido, pero que no corresponde a esta operación. */
  async getStubData(op: any) {
    this.assertSponsorable(op);
    const now = Math.floor(Date.now() / 1000);
    const stubSig = await this.signer.signMessage({ message: 'stub' });
    return {
      ...this.gasFields(),
      paymasterData: this.encodeData(now + this.VALIDITY_SECONDS, 0, stubSig),
      isFinal: false,
    };
  }

  /** Datos finales: firma el hash que el contrato calcula con getHash. */
  async getData(op: any) {
    this.assertSponsorable(op);
    const validUntil = Math.floor(Date.now() / 1000) + this.VALIDITY_SECONDS;
    const validAfter = 0;

    const hash = await this.client.readContract({
      address: this.paymaster,
      abi: GET_HASH_ABI,
      functionName: 'getHash',
      args: [this.pack(op), validUntil, validAfter],
    });

    // El contrato aplica toEthSignedMessageHash sobre el hash: equivale a firmar el hash crudo con EIP-191.
    const signature = await this.signer.signMessage({ message: { raw: hash } });

    return {
      ...this.gasFields(),
      paymasterData: this.encodeData(validUntil, validAfter, signature),
    };
  }
}
